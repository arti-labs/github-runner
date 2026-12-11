#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]] || exit 1
source "$(cd -- "$(dirname -- "$0")" && pwd)/common.sh"
require_drained "$@"
cd "$dir"
read -rsp "Removal token: " token; echo
trap 'unset token' EXIT
[[ -n "$token" ]] || exit 2
./svc.sh stop
./svc.sh uninstall
runuser -u "$account" -- ./config.sh remove --token "$token"
echo "Registration removed; directory retained."
