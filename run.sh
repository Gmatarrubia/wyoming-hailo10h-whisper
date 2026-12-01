#!/bin/sh
set -eu

exec python3 -m wyoming_hailo_whisper \
    --uri "${WYOMING_URI:-tcp://0.0.0.0:10600}" \
    --model "${WYOMING_MODEL:-models/Whisper-Base.hef}" \
    --language "${WYOMING_LANGUAGE:-en}" \
    "$@"
