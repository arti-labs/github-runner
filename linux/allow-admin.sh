#!/usr/bin/env bash
# Creates the account that the management runner signs in to over SSH. setup.ps1 runs it once.
#   sudo bash allow-admin.sh PUBLIC_KEY_FILE CLIENT_ADDRESS
# The account has no password and full sudo: installing services and accounts needs root.
set -euo pipefail
[[ $EUID == 0 ]] || { echo "Run with sudo" >&2; exit 1; }
key="$(tr -d '\r\n' < "${1:?public key file}")"
from="${2:?client address}"
[[ "$key" =~ ^ssh-ed25519\ [A-Za-z0-9+/=]+(\ [A-Za-z0-9._@-]+)?$ ]] || { echo "Not an ed25519 public key" >&2; exit 1; }
[[ "$from" =~ ^[0-9a-fA-F.:]+$ ]] || { echo "Invalid client address" >&2; exit 1; }
account=runner-admin
id "$account" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$account" >/dev/null
home="$(getent passwd "$account" | cut -d: -f6)"
install -d -m 0700 -o "$account" -g "$account" "$home/.ssh"
# Only this key, only from the Windows host, no tunnels
printf 'from="%s",restrict %s\n' "$from" "$key" > "$home/.ssh/authorized_keys"
chown "$account:$account" "$home/.ssh/authorized_keys"
chmod 0600 "$home/.ssh/authorized_keys"
tmp="$(mktemp)"
echo "$account ALL=(root) NOPASSWD: ALL" > "$tmp"
visudo -cqf "$tmp"
install -m 0440 "$tmp" "/etc/sudoers.d/$account"
rm -f "$tmp"
echo "$account is ready"
