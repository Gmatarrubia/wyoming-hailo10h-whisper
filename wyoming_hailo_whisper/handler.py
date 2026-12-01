"""Wyoming event handler for HailoRT Speech2Text."""

import asyncio
import logging
from concurrent.futures import ThreadPoolExecutor
from functools import partial
from typing import TYPE_CHECKING

import numpy as np
from wyoming.asr import Transcribe, Transcript
from wyoming.audio import AudioChunk, AudioChunkConverter, AudioStop
from wyoming.event import Event
from wyoming.info import Describe, Info
from wyoming.server import AsyncEventHandler

if TYPE_CHECKING:
    from hailo_platform.genai import Speech2Text

_LOGGER = logging.getLogger(__name__)


def language_code(language: str) -> str:
    """Convert a Wyoming locale such as es-MX to a Whisper language code."""
    return language.replace("_", "-").split("-", 1)[0].lower()


class HailoWhisperEventHandler(AsyncEventHandler):
    """Handle one client's audio stream and transcription request."""

    def __init__(
        self,
        wyoming_info: Info,
        language: str,
        model: "Speech2Text",
        inference_executor: ThreadPoolExecutor,
        *args,
        **kwargs,
    ) -> None:
        super().__init__(*args, **kwargs)
        self.wyoming_info_event = wyoming_info.event()
        self.model = model
        self.inference_executor = inference_executor
        self.audio = bytearray()
        self.audio_converter = AudioChunkConverter(rate=16000, width=2, channels=1)
        self.language = language

    async def handle_event(self, event: Event) -> bool:
        if AudioChunk.is_type(event.type):
            chunk = self.audio_converter.convert(AudioChunk.from_event(event))
            self.audio.extend(chunk.audio)

        elif AudioStop.is_type(event.type):
            text = ""
            if self.audio:
                samples = np.frombuffer(self.audio, dtype="<i2").astype(np.float32)
                samples /= 32768.0
                text = await asyncio.get_running_loop().run_in_executor(
                    self.inference_executor,
                    partial(
                        self.model.generate_all_text,
                        audio_data=samples,
                        language=self.language,
                    ),
                )

            await self.write_event(Transcript(text=text.strip()).event())
            _LOGGER.debug("Completed transcription (%s)", self.language)
            return False

        elif Transcribe.is_type(event.type):
            transcribe = Transcribe.from_event(event)
            if transcribe.language:
                self.language = language_code(transcribe.language)

        elif Describe.is_type(event.type):
            await self.write_event(self.wyoming_info_event)

        return True

    async def disconnect(self) -> None:
        self.writer.close()
