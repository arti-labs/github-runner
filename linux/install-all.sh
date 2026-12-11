#!/usr/bin/env bash
set -euo pipefail
script_dir="$(cd -- "$(dirname -- "$0")" && pwd)"
probe="${1:?Absolute read-only deployment capability probe required}"
for name in arti-linux-01 arti-linux-02; do
    bash "$script_dir/install.sh" "" "" "$name" "$probe"
done
