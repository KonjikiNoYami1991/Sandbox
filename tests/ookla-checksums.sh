#!/usr/bin/env bash
# Downloads every Ookla archive the setup script may install and compares its
# SHA-256 with the one written in setup-sandbox.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck disable=SC1090
source <(sed -n '/^OOKLA_VERSIONS=/p; /^declare -A OOKLA_SHA256=(/,/^)/p' setup-sandbox.sh)

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
FAILED=0
for v in "${OOKLA_VERSIONS[@]}"; do
  for arch in x86_64 aarch64 armhf i386; do
    url="https://install.speedtest.net/app/cli/ookla-speedtest-$v-linux-$arch.tgz"
    expected="${OOKLA_SHA256[$v:$arch]:-none}"
    if ! curl -fsSL --retry 3 --max-time 120 "$url" -o "$TMP"; then
      echo "FAIL  $v $arch: cannot download $url"; FAILED=1; continue
    fi
    actual="$(sha256sum "$TMP" | cut -d' ' -f1)"
    if [[ "$actual" == "$expected" ]]; then echo "ok    $v $arch $actual"
    else echo "FAIL  $v $arch: expected $expected, found $actual"; FAILED=1; fi
  done
done
exit "$FAILED"
