#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]] || { echo "Run with sudo" >&2; exit 1; }
[[ $(uname -m) == x86_64 ]] || { echo "x64 required" >&2; exit 1; }
. /etc/os-release
[[ "$ID" == ubuntu && "$VERSION_ID" == 24.04 ]] || { echo "Ubuntu 24.04 required" >&2; exit 1; }
for tool in curl tar sha256sum python3 runuser systemctl git node npm pwsh cmake ninja ffmpeg ffprobe xvfb-run; do
    command -v "$tool" >/dev/null || { echo "Missing dependency: $tool" >&2; exit 1; }
done
[[ "$(ps -p 1 -o comm=)" == systemd ]] || { echo "systemd required" >&2; exit 1; }
