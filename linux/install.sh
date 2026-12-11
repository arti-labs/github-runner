#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]] || { echo "Run with sudo" >&2; exit 1; }
script_dir="$(cd -- "$(dirname -- "$0")" && pwd)"
# Preserve VERSION SHA NAME positional overrides; defaults come from inventory.
requested_version="${1:-}"
requested_sha="${2:-}"
requested_name="${3:-arti-linux-01}"
deploy_check="${4:-}"
set -- "$requested_name"
source "$script_dir/common.sh"
if [[ -n "$requested_version" ]]; then
    [[ "$requested_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$requested_sha" =~ ^[a-fA-F0-9]{64}$ ]] || exit 2
    version="$requested_version"; sha="$requested_sha"
elif [[ -n "$requested_sha" ]]; then
    echo "Checksum override requires version" >&2; exit 2
fi
[[ ! -e "$dir" ]] || { echo "Existing directory; inspect registration or partial install. No overwrite." >&2; exit 1; }
bash "$script_dir/preflight.sh"
id "$account" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$account"
if [[ ",$labels," == *,docker,* ]]; then
    # Provision membership deliberately; do not silently grant root-equivalent access.
    runuser -u "$account" -- docker info >/dev/null
fi
if [[ ",$labels," == *,deploy,* ]]; then
    [[ "$deploy_check" == /* && -f "$deploy_check" && -x "$deploy_check" ]] || {
        echo "deploy requires an absolute executable read-only capability probe as argument 4." >&2; exit 2;
    }
    runuser -u "$account" -- "$deploy_check"
fi
tmp="$(mktemp -d)"
trap 'unset token; rm -rf -- "$tmp"' EXIT
curl -fL --retry 3 --retry-delay 3 "https://github.com/actions/runner/releases/download/v$version/actions-runner-linux-x64-$version.tar.gz" -o "$tmp/runner.tar.gz"
echo "$sha  $tmp/runner.tar.gz" | sha256sum -c -
tar -xzf "$tmp/runner.tar.gz" -C "$tmp" --no-same-owner
bash "$tmp/bin/installdependencies.sh"
install -d -m 0750 "$dir"
rm "$tmp/runner.tar.gz"
cp -a "$tmp/." "$dir/"
chown -R "$account:$account" "$dir"
cd "$dir"
read -rsp "Registration token: " token; echo
[[ -n "$token" ]] || exit 2
runuser -u "$account" -- ./config.sh --url "$url" --token "$token" --name "$name" --runnergroup "$group" --labels "$labels" --work _work --unattended
unset token
./svc.sh install "$account"
./svc.sh start
service="$(service_name)"
systemctl is-active --quiet "$service"
systemctl is-enabled --quiet "$service"
[[ "$(systemctl show "$service" -p User --value)" == "$account" ]] || exit 1
echo "Local service checks passed. Verify GitHub labels and Idle before enabling jobs."
