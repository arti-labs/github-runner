#!/usr/bin/env bash
# Pure metadata/guard tests; no systemctl, Docker or service mutation.
set -euo pipefail
python_binary="${1:?Python executable required}"
python3() { "$python_binary" "$@"; }
set -- arti-linux-01
source "$(cd -- "$(dirname -- "$0")" && pwd)/../linux/common.sh"
[[ "$name" == arti-linux-01 && ",$labels," == *,ci-server,* ]]
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
dir="$tmp"
printf '%s\n' actions.runner.arti-labs.arti-linux-01.service > "$dir/.service"
[[ "$(service_name)" == actions.runner.arti-labs.arti-linux-01.service ]]
printf '%s\n' actions.runner.other.service > "$dir/.service"
if (service_name >/dev/null 2>&1); then echo 'Wrong service identity accepted' >&2; exit 1; fi
if (require_drained arti-linux-01 >/dev/null 2>&1); then echo 'Missing drain accepted' >&2; exit 1; fi
require_drained arti-linux-01 --drained
echo 'Linux metadata and drain guard tests passed.'
