#!/bin/sh
set -eu

model=${WYOMING_MODEL:-base}
case "$model" in
    base) model=models/Whisper-Base.hef ;;
    small) model=models/Whisper-Small.hef ;;
    medium) model=models/Whisper-Medium.hef ;;
esac

exec python3 -m wyoming_hailo_whisper \
    --uri "${WYOMING_URI:-tcp://0.0.0.0:10600}" \
    --model "$model" \
    --language "${WYOMING_LANGUAGE:-en}" \
    "$@"
