# Wyoming Whisper for Hailo-10H

Run offline speech-to-text for Home Assistant Container on a Raspberry Pi 5 with the Raspberry Pi AI HAT+ 2 (Hailo-10H). The image uses HailoRT 5.3.0's GenAI `Speech2Text` API and bundles Whisper Base and Small. It is not a Home Assistant OS add-on and does not support Hailo-8/8L. The old split encoder/decoder demo is not used by this image.

## Prerequisites

- A 64-bit OS (`uname -m` should report `aarch64`) and Podman on the Pi. The image is ARM64; its userspace is Ubuntu 24.04 with Python 3.13 regardless of the host Python version.
- The Hailo-10H PCIe driver and device firmware compatible with HailoRT 5.3.0, installed **on the host**. After reboot, verify that `/dev/h1x-0` exists and that the host's matching `hailortcli fw-control identify` reports `HAILO10H`. If the Pi's packages only provide an older HailoRT release, upgrade the host stack first; building this image does not upgrade the driver or firmware.
- Run `./script/download-hailort` before building. It uses `curl` and `sha256sum` to download and verify the HailoRT 5.3.0 ARM64 runtime `.deb` and AArch64 Python 3.13 wheel in `hailo_packages/`. It does not install anything or modify the host driver.

## Build and smoke-test on the Pi

```sh
podman build --platform linux/arm64 -t localhost/wyoming-hailo10h-whisper:5.3.0 .

podman run --rm --device /dev/h1x-0:/dev/h1x-0 \
  --entrypoint hailortcli localhost/wyoming-hailo10h-whisper:5.3.0 fw-control identify

podman run --rm --name wyoming-hailo-whisper \
  --device /dev/h1x-0:/dev/h1x-0 \
  -p 127.0.0.1:10600:10600 \
  -e WYOMING_LANGUAGE=en \
  localhost/wyoming-hailo10h-whisper:5.3.0
```

The build downloads and verifies the official 5.3.0 [Whisper Base](https://dev-public.hailo.ai/v5.3.0/blob/Whisper-Base.hef) and [Whisper Small](https://dev-public.hailo.ai/v5.3.0/blob/Whisper-Small.hef) HEFs. No models are downloaded at startup. Keep the build and run under the same Podman user (rootless and rootful image stores are separate).

If rootless Podman cannot open `/dev/h1x-0`, check that your user has access on the host. If access is granted through a supplementary group, add `--group-add keep-groups` to `podman run` with the `crun` runtime. Pass only the Hailo device; there is no need to run `--privileged` or mount the host's `/dev`, `/lib/modules`, or `/lib/firmware`.

## Home Assistant Compose

Stop the smoke-test container, then copy the service from [compose.yaml](./compose.yaml) into your Home Assistant Compose file. You can also start it separately with `podman compose up -d` if you have a Compose provider installed.

Set `WYOMING_MODEL=base` (default) or `WYOMING_MODEL=small` in your Compose project's `.env` file, or set it directly in the service environment. Then run `podman compose up -d wyoming-hailo-whisper` to recreate the service. Switching models does not require a rebuild.

To select `medium`, supply your own HailoRT 5.3.0-compatible Hailo-10H GenAI HEF named `Whisper-Medium.hef` next to your Compose file, uncomment the read-only model mount, and set `WYOMING_MODEL=medium`. Medium is not bundled or downloaded. Hailo's published 5.5.0 Medium HEF has not been verified with 5.3.0.

- If Home Assistant uses `network_mode: host` on the same Pi, use **`127.0.0.1`** and port **`10600`** in Home Assistant.
- If both services share a Compose bridge network, use **`wyoming-hailo-whisper`** and port **`10600`**. You can remove the published `ports:` entry in that case.
- In Home Assistant, add **Wyoming Protocol**, then choose the new speech-to-text provider in your Assist pipeline. Set `WYOMING_LANGUAGE` to the language you want shown in Assist (for example `es` for Spanish). The model uses that language by default unless the Wyoming request specifies one.

Wyoming TCP has no authentication; keep it on loopback or a trusted private network. To override the bundled model, mount a compatible Hailo-10H GenAI HEF into the container and set `WYOMING_MODEL` to its container path. `WYOMING_URI` defaults to `tcp://0.0.0.0:10600` inside the container.
