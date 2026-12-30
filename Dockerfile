FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
WORKDIR /opt/wyoming-hailo-whisper

COPY hailo_packages/hailort_5.3.0_arm64.deb /tmp/hailo/
COPY hailo_packages/hailort-5.3.0-cp313-cp313-linux_aarch64.whl /tmp/hailo/
COPY requirements.txt ./

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl software-properties-common ca-certificates /tmp/hailo/*.deb \
    && add-apt-repository -y ppa:deadsnakes/ppa \
    && apt-get install -y --no-install-recommends \
       python3.13 python3.13-dev python3.13-venv build-essential pkg-config ninja-build libusb-1.0-0 \
    && python3.13 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir --only-binary=:all -r requirements.txt /tmp/hailo/*.whl \
    && /opt/venv/bin/python -c 'from hailo_platform import __version__; from hailo_platform.genai import Speech2Text; assert __version__ == "5.3.0", __version__' \
    && rm -rf /tmp/hailo /var/lib/apt/lists/*

RUN mkdir -p models \
    && cd models \
    && curl --fail --fail-early --location --retry 3 --remote-name-all \
        'https://dev-public.hailo.ai/v5.3.0/blob/Whisper-{Base,Small}.hef' \
    && printf '%s\n' \
        'd85e0ba12eb8c46d6f6a7dd49125ef8497f5959289a5d1e23cba88e1d9ace372  Whisper-Base.hef' \
        '48161d62f788329a200eb6a94f6a241623f49267f20d749f5c3495949a8b4470  Whisper-Small.hef' \
        | sha256sum -c -

COPY wyoming_hailo_whisper/*.py wyoming_hailo_whisper/VERSION ./wyoming_hailo_whisper/
COPY run.sh ./
RUN chmod +x run.sh

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1

EXPOSE 10600/tcp
ENTRYPOINT ["/opt/wyoming-hailo-whisper/run.sh"]
