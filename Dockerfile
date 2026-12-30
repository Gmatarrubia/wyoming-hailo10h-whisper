FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
WORKDIR /opt/wyoming-hailo-whisper

COPY hailo_packages/hailort_5.5.0_arm64.deb /tmp/hailo/
COPY hailo_packages/hailort-5.5.0-cp313-cp313-linux_aarch64.whl /tmp/hailo/
COPY requirements.txt ./

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl software-properties-common ca-certificates /tmp/hailo/*.deb \
    && add-apt-repository -y ppa:deadsnakes/ppa \
    && apt-get install -y --no-install-recommends \
       python3.13 python3.13-dev python3.13-venv build-essential pkg-config ninja-build libusb-1.0-0 \
    && python3.13 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir --only-binary=:all -r requirements.txt /tmp/hailo/*.whl \
    && /opt/venv/bin/python -c 'from hailo_platform import __version__; from hailo_platform.genai import Speech2Text; assert __version__ == "5.5.0", __version__' \
    && rm -rf /tmp/hailo /var/lib/apt/lists/*

RUN mkdir -p models \
    && cd models \
    && curl --fail --fail-early --location --retry 3 --remote-name-all \
        'https://dev-public.hailo.ai/v5.5.0/blob/Whisper-{Base,Small,Medium}.hef' \
    && printf '%s\n' \
        '90d8fbf2830f14230a6a4d9d73bcf6a43cb9b39c8c850eb28fb73331476403a7  Whisper-Base.hef' \
        '0a2db66e8d496f9520a3caec43696629b7b3d0c41f33dc0fcd03ff9fa2746d33  Whisper-Small.hef' \
        '64423764f8138995eb51ef64478ead2ddebeffdf3eec50fe68b8abca0f1613de  Whisper-Medium.hef' \
        | sha256sum -c -

COPY wyoming_hailo_whisper/*.py wyoming_hailo_whisper/VERSION ./wyoming_hailo_whisper/
COPY run.sh ./
RUN chmod +x run.sh

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1

EXPOSE 10600/tcp
ENTRYPOINT ["/opt/wyoming-hailo-whisper/run.sh"]
