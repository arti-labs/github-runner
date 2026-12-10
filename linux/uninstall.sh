#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]] || exit 1
name=${1:-arti-linux-01}
[[ $name =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
cd "/opt/arti-labs/runners/$name"
read -rsp "Removal token: " token; echo
[[ -n $token ]] || exit 2
./svc.sh stop
./svc.sh uninstall
runuser -u arti-runner -- ./config.sh remove --token "$token"
unset token
echo "Directory retained."
