#!/usr/bin/env bash
set -euo pipefail
name=${1:-arti-linux-01}
[[ $name =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
systemctl status "actions.runner.arti-labs.$name.service"
