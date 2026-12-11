#!/usr/bin/env bash
set -euo pipefail
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
config_path="${ARTI_RUNNER_CONFIG:-$script_dir/../config/runners.json}"
# The exporter validates and shell-quotes all values. Never source user-provided text.
config_values="$(python3 "$script_dir/config.py" "$config_path")"
eval "$config_values"
unset config_values
name="${1:-arti-linux-01}"
[[ "$name" == arti-linux-01 || "$name" == arti-linux-02 ]] || { echo "Runner not in inventory" >&2; exit 2; }
dir="$root/$name"
service_name() {
    local service
    service="$(cat "$dir/.service")"
    [[ "$service" == "actions.runner.arti-labs.$name.service" ]] || { echo "Unexpected service identity" >&2; return 1; }
    printf '%s\n' "$service"
}
require_drained() {
    [[ "${2:-}" == --drained ]] || { echo "Drain scheduling and verify Idle on GitHub, then pass --drained as second argument." >&2; exit 2; }
}
