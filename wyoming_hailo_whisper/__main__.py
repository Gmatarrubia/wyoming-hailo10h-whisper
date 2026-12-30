#!/usr/bin/env python3
import argparse
import asyncio
import logging
import os
from concurrent.futures import ThreadPoolExecutor
from functools import partial
from pathlib import Path

from wyoming.info import AsrModel, AsrProgram, Attribution, Info
from wyoming.server import AsyncServer

from . import __version__
from .handler import HailoWhisperEventHandler, language_code

_LOGGER = logging.getLogger(__name__)


async def main() -> None:
    """Main entry point."""
    parser = argparse.ArgumentParser()
    parser.add_argument("--uri", required=True, help="unix:// or tcp://")
    parser.add_argument(
        "--model",
        type=Path,
        default=Path("models/Whisper-Base.hef"),
        help="Path to a Hailo-10H GenAI Whisper HEF",
    )
    parser.add_argument(
        "--language",
        default="en",
        type=language_code,
        help="Language advertised to Wyoming clients and used by default (e.g. en or es)",
    )
    parser.add_argument("--debug", action="store_true", help="Log DEBUG messages")
    parser.add_argument(
        "--log-format", default=logging.BASIC_FORMAT, help="Format for log messages"
    )
    parser.add_argument(
        "--version",
        action="version",
        version=__version__,
        help="Print version and exit",
    )
    args = parser.parse_args()
    if not args.model.is_file():
        parser.error(f"Whisper HEF not found: {args.model}")

    from hailo_platform import HailoSchedulingAlgorithm, VDevice
    from hailo_platform.genai import Speech2Text

    logging.basicConfig(
        level=logging.DEBUG if args.debug else logging.INFO, format=args.log_format
    )
    _LOGGER.debug(args)

    model_name = args.model.stem

    wyoming_info = Info(
        asr=[
            AsrProgram(
                name="hailo-whisper",
                description="Hailo-10H accelerated Whisper",
                attribution=Attribution(
                    name="gmatarrubia",
                    url="https://github.com/Gmatarrubia/rpi5-virtual-hailo-yocto",
                ),
                installed=True,
                version=__version__,
                models=[
                    AsrModel(
                        name=model_name,
                        description=model_name,
                        attribution=Attribution(
                            name="hailo.ai",
                            url="https://hailo.ai",
                        ),
                        installed=True,
                        languages=[args.language],
                        version=__version__,
                    )
                ],
            )
        ],
    )

    # Create of group_id for the VDevice in order to share the Hailo device with other containers/processes
    params = VDevice.create_params()
    params.group_id = os.getenv("HAILO_VDEVICE_GROUP_ID", "SHARED")
    params.scheduling_algorithm = HailoSchedulingAlgorithm.ROUND_ROBIN

    _LOGGER.info("Loading Hailo-10H model %s (language: %s)", args.model, args.language)
    with (
        VDevice(params) as vdevice,
        Speech2Text(vdevice, str(args.model)) as model,
        ThreadPoolExecutor(max_workers=1) as inference_executor,
    ):
        server = AsyncServer.from_uri(args.uri)
        _LOGGER.info("Starting Wyoming server on %s", args.uri)
        await server.run(
            partial(
                HailoWhisperEventHandler,
                wyoming_info,
                args.language,
                model,
                inference_executor,
            )
        )


def run() -> None:
    asyncio.run(main())


if __name__ == "__main__":
    try:
        run()
    except KeyboardInterrupt:
        pass
