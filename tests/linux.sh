#!/usr/bin/env bash
# Runs linux/runner.sh against a fake runner package inside a throwaway container or VM. Needs root.
# Refuses to run without I_AM_DISPOSABLE=1, because it creates an account and folders under /opt.
set -euo pipefail
[[ "${I_AM_DISPOSABLE:-}" == 1 && $EUID == 0 ]] || { echo "Only for a disposable machine, as root, with I_AM_DISPOSABLE=1" >&2; exit 1; }
here="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"; bin="$tmp/bin"; pkg="$tmp/pkg"; mkdir -p "$bin" "$pkg/bin"
trap 'rm -rf "$tmp" /opt/test-org; userdel -r tst-runner 2>/dev/null || true' EXIT
echo 'exit 0' > "$pkg/bin/installdependencies.sh"
cat > "$pkg/config.sh" <<'X'
#!/usr/bin/env bash
echo "$(id -un) $*" >> config.log
if [[ "$1" == remove ]]; then rm -f .runner; exit 0; fi
[[ "$*" != *BADTOKEN* ]] || exit 1
echo "{ \"agentName\": \"x\", \"gitHubUrl\": \"$2\" }" > .runner
X
cat > "$pkg/svc.sh" <<'X'
#!/usr/bin/env bash
echo "$*" >> svc.log
[[ "$1" != install ]] || echo "actions.runner.test-org.$(basename "$PWD").service" > .service
X
chmod +x "$pkg"/*.sh; tar -czf "$tmp/p.tgz" -C "$pkg" .; sha="$(sha256sum "$tmp/p.tgz" | cut -d' ' -f1)"
printf '#!/bin/bash\nwhile [[ $1 != -o ]]; do shift; done; cp %s "$2"\n' "$tmp/p.tgz" > "$bin/curl"
for t in docker systemctl; do printf '#!/bin/bash\nexit 0\n' > "$bin/$t"; done
getent group docker >/dev/null || groupadd docker
chmod -R a+rx "$tmp"; export PATH="$bin:$PATH"
run() { bash "$here/linux/runner.sh" "$@"; }
d=/opt/test-org/runners/tst-linux-01
refused() { local want="$1"; shift; local out; if out="$("$@" 2>&1)"; then echo "accepted: $*" >&2; exit 1; fi; [[ "$out" == *"$want"* ]] || { echo "unexpected: $out" >&2; exit 1; }; }
make() { printf '%s\r\n' "${token:-GOOD}" | run create test-org "${1}" "${2:-ci,docker}" 1.2.3 "${3:-$sha}"; }

refused "invalid runner name" make '../x-y'
refused "invalid labels" make tst-linux-01 'a;id'
refused "checksum mismatch" make tst-linux-01 ci "${sha//[0-9]/0}"; [[ ! -e $d ]]
token=BADTOKEN refused "registration failed" make tst-linux-01; [[ ! -e $d ]]
make tst-linux-01 >/dev/null
grep -q '^tst-runner --url https://github.com/test-org --token GOOD --name tst-linux-01 .*--labels ci,docker ' $d/config.log
grep -qx 'install tst-runner' $d/svc.log; id -nG tst-runner | grep -qw docker
refused "already exists" make tst-linux-01
refused "not a registered runner" run remove test-org tst-linux-02 <<< GOOD
run remove test-org tst-linux-01 <<< GOOD >/dev/null
[[ ! -e $d ]] && grep -q '^tst-runner remove --token GOOD$' $d.removed-*/config.log && grep -qx uninstall $d.removed-*/svc.log
echo "runner.sh: checks passed"
