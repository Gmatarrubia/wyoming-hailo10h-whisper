FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
WORKDIR /opt/wyoming-hailo-whisper

COPY hailo_packages/*hailort_5.3.0_arm64.deb /tmp/hailo/
COPY hailo_packages/hailort-5.3.0-cp312-cp312-*aarch64.whl /tmp/hailo/
COPY requirements.txt ./

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl python3-venv /tmp/hailo/*.deb \
    && python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir -r requirements.txt /tmp/hailo/*.whl \
    && /opt/venv/bin/python -c 'from hailo_platform import __version__; from hailo_platform.genai import Speech2Text; assert __version__ == "5.3.0", __version__' \
    && rm -rf /tmp/hailo /var/lib/apt/lists/*

RUN mkdir -p models \
    && curl --fail --location --retry 3 \
        https://dev-public.hailo.ai/v5.3.0/blob/Whisper-Base.hef \
        --output models/Whisper-Base.hef \
    && echo 'd85e0ba12eb8c46d6f6a7dd49125ef8497f5959289a5d1e23cba88e1d9ace372  models/Whisper-Base.hef' | sha256sum -c -

COPY wyoming_hailo_whisper/*.py wyoming_hailo_whisper/VERSION ./wyoming_hailo_whisper/
COPY run.sh ./
RUN chmod +x run.sh

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    WYOMING_MODEL=/opt/wyoming-hailo-whisper/models/Whisper-Base.hef

EXPOSE 10600/tcp
ENTRYPOINT ["/opt/wyoming-hailo-whisper/run.sh"]
