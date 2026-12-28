#!/usr/bin/env bash
# Creates, removes or lists GitHub runners on this Ubuntu machine. Run as root; manage.ps1 calls it over SSH.
#   runner.sh list
#   runner.sh create ORG NAME LABELS VERSION SHA256   (registration token on standard input)
#   runner.sh remove ORG NAME                         (removal token on standard input)
set -euo pipefail
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 ]] || fail "run as root"

action="${1:-}"
if [[ "$action" == list ]]; then
    for unit in /etc/systemd/system/actions.runner.*.service; do
        [[ -e "$unit" ]] || continue
        service="$(basename "$unit")"
        echo "${service#actions.runner.} | $(systemctl is-active "$service" || true) | $(systemctl show "$service" -p User --value) | $(systemctl show "$service" -p WorkingDirectory --value)"
    done
    exit 0
fi

org="${2:-}"; name="${3:-}"
[[ "$org" =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,37}[A-Za-z0-9])?$ ]] || fail "invalid organization"
[[ "$name" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)+$ && ${#name} -le 40 ]] || fail "invalid runner name"
account="${name%%-*}-runner"
dir="/opt/$org/runners/$name"
service="actions.runner.$org.$name.service"

read_token() {
    # Windows PowerShell ends the piped line with CRLF
    IFS= read -r token || true
    token="${token%$'\r'}"
    [[ "$token" =~ ^[A-Za-z0-9_-]+$ ]] || fail "missing or malformed token"
}

case "$action" in
create)
    labels="${4:-}"; version="${5:-}"; sha="${6:-}"
    [[ "$labels" =~ ^[A-Za-z0-9_-]+(,[A-Za-z0-9_-]+)*$ ]] || fail "invalid labels"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$sha" =~ ^[a-f0-9]{64}$ ]] || fail "invalid version or checksum"
    [[ ! -e "$dir" ]] || fail "$dir already exists, nothing was changed"
    [[ "$(uname -m)" == x86_64 ]] || fail "x64 required"
    for tool in curl tar sha256sum git systemctl runuser; do
        command -v "$tool" >/dev/null || fail "missing tool: $tool"
    done
    for tool in node npm python3 pwsh cmake ninja ffmpeg xvfb-run; do
        command -v "$tool" >/dev/null || echo "WARNING: $tool is not installed, builds may need it"
    done
    read_token

    id "$account" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$account" >/dev/null
    if [[ ",$labels," == *,docker,* ]]; then
        # The docker group is root-equivalent on this machine; builds need it
        usermod -aG docker "$account"
        runuser -u "$account" -- docker info >/dev/null || fail "$account cannot use Docker"
    fi

    tmp="$(mktemp -d)"
    trap 'rm -rf -- "$tmp"' EXIT
    curl -fsSL --retry 3 --retry-delay 3 -o "$tmp/runner.tar.gz" \
        "https://github.com/actions/runner/releases/download/v$version/actions-runner-linux-x64-$version.tar.gz"
    echo "$sha  $tmp/runner.tar.gz" | sha256sum -c - >/dev/null || fail "checksum mismatch"
    mkdir "$tmp/runner"
    tar -xzf "$tmp/runner.tar.gz" -C "$tmp/runner" --no-same-owner
    bash "$tmp/runner/bin/installdependencies.sh" >/dev/null || fail "could not install the runner's system packages"

    mkdir -p "$(dirname "$dir")"
    mv "$tmp/runner" "$dir"
    chmod 0750 "$dir"
    chown -R "$account:$account" "$dir"
    cd "$dir"
    if ! runuser -u "$account" -- ./config.sh --url "https://github.com/$org" --token "$token" --name "$name" \
        --runnergroup Default --labels "$labels" --work _work --unattended </dev/null; then
        # Nothing was registered: leave no half-installed folder behind
        [[ -e .runner ]] || { cd /; rm -rf -- "$dir"; }
        fail "registration failed"
    fi
    unset token
    ./svc.sh install "$account"
    ./svc.sh start
    systemctl is-active --quiet "$service" || fail "the service did not start"
    systemctl is-enabled --quiet "$service" || fail "the service does not start with the machine"
    echo "$name is running as $account"
    ;;
remove)
    [[ -e "$dir/.runner" ]] || fail "$dir is not a registered runner"
    grep -q "\"gitHubUrl\": *\"https://github.com/$org/\?\"" "$dir/.runner" || fail "$name is not registered with $org"
    read_token
    cd "$dir"
    if [[ -e .service ]]; then
        [[ "$(cat .service)" == "$service" ]] || fail "unexpected service"
        ./svc.sh stop
        ./svc.sh uninstall
    fi
    runuser -u "$account" -- ./config.sh remove --token "$token" </dev/null
    unset token
    cd /
    # Keep the folder: logs and work files stay until someone deletes them
    kept="$dir.removed-$(date +%Y%m%d-%H%M%S)"
    mv "$dir" "$kept"
    echo "$name removed, folder kept at $kept"
    ;;
*) fail "usage: runner.sh list|create|remove" ;;
esac
