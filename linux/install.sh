#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]] || { echo "Run with sudo"; exit 1; }
version=${1:?Version required}
sha=${2:?Official SHA256 required}
name=${3:-arti-linux-01}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $sha =~ ^[a-fA-F0-9]{64}$ && $name =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
[[ $(uname -m) == x86_64 ]] || exit 2
id arti-runner >/dev/null 2>&1 || adduser --disabled-password --gecos "" arti-runner
dir="/opt/arti-labs/runners/$name"
[[ ! -e "$dir" ]] || { echo "Existing directory; inspect manually"; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://github.com/actions/runner/releases/download/v$version/actions-runner-linux-x64-$version.tar.gz" -o "$tmp/runner.tar.gz"
echo "$sha  $tmp/runner.tar.gz" | sha256sum -c -
tar -xzf "$tmp/runner.tar.gz" -C "$tmp" --no-same-owner
bash "$tmp/bin/installdependencies.sh"
install -d -m 0750 "$dir"
rm "$tmp/runner.tar.gz"
cp -a "$tmp/." "$dir/"
chown -R arti-runner:arti-runner "$dir"
cd "$dir"
read -rsp "Registration token: " token; echo
[[ -n $token ]] || exit 2
runuser -u arti-runner -- ./config.sh --url https://github.com/arti-labs --token "$token" --name "$name" --runnergroup Default --labels arti-labs,native,ci,integration,build --work _work --unattended
unset token
./svc.sh install arti-runner
./svc.sh start
./svc.sh status
