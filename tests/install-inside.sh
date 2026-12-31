#!/usr/bin/env bash
# Run by tests/install.sh inside the container.
set -euo pipefail
OUT=/tmp/setup-output.txt
bash /src/setup-sandbox.sh -y --keep-timezone 2>&1 | tee "$OUT"

echo; echo "=== Checks"
FAILED=0
check() { if "${@:2}" >/dev/null 2>&1; then echo "ok    $1"; else echo "FAIL  $1"; FAILED=1; fi; }
# shellcheck disable=SC2317,SC2329  # called through check
absent() { ! grep -qF -- "$1" "$OUT"; }

check "release is supported"         absent "Supported: Debian"
check "no package was skipped"       absent "Not available on this release"
check "no step failed"               grep -qF "Sandbox ready!" "$OUT"
check "Ookla checksum verified"      grep -qF "Checksum verified" "$OUT"
check "speedtest-ookla runs"         speedtest-ookla --version
check "speedtest-ookla has jsonl"    sh -c "speedtest-ookla --help 2>&1 | grep -qw jsonl"
check "sandbox-info runs"            sandbox-info
check "speedtest-menu lists cities"  speedtest-menu --list-cities
check "sandbox-menu shows its help"   sh -c "sandbox-menu --help | grep -q sandbox-host"
for name in internet host dns web lan nas disk traffic; do
  check "sandbox-$name runs (dry run)" sh -c "sandbox-$name --dry-run 192.168.1.20 | grep -q 'not executed'"
done
check "city command exists"          test -x /usr/local/bin/speedtest-milan
for cmd in curl jq nmap mtr dig iperf3 tcpdump tshark btop git python3 7z; do
  check "$cmd is installed" command -v "$cmd"
done

# Every command shown in the tools guide must exist, except the few that the
# guide itself says are missing on some systems
echo; echo "=== Commands of the tools guide"
# shellcheck disable=SC1091
. /etc/os-release
# shellcheck disable=SC2013,SC2016  # one command name per word; the backticks are literal
for cmd in $(grep -oE '^\| `[^`]+`' /src/docs/TOOLS.md | sed 's/^| `//; s/`$//' | awk '$1 !~ /^-/ {print $1}' | sort -u); do
  case "$ID:$cmd" in
    alpine:hping3|arch:sipcalc) echo "skip  $cmd (not packaged for $ID)"; continue ;;
    *:journalctl) [[ -d /run/systemd/system ]] || { echo "skip  $cmd (no systemd in this container)"; continue; } ;;
  esac
  check "$cmd exists" command -v "$cmd"
done
speedtest-ookla --version 2>/dev/null | head -n 1 || true
exit "$FAILED"
