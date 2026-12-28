#!/usr/bin/env bash
# Run inside a fresh Ubuntu container: installs the speed test tools and runs
# one real test through speedtest-menu (quick test, automatic server).
# Running it accepts Ookla's license and privacy policy for this one test.
set -euo pipefail
apt-get update -q >/dev/null && apt-get install -y -q curl ca-certificates >/dev/null
bash /src/setup-sandbox.sh -y --keep-timezone --skip-upgrade --only bandwidth,web,tools

echo; echo "=== Options of the installed clients"
speedtest-ookla --version | head -n 1
speedtest-ookla --help || true
speedtest-cli --help || true

echo; echo "=== Real test"
export HOME=/root
DATA="$HOME/.local/share/speedtest-menu"
mkdir -p "$DATA" && touch "$DATA/license-accepted"
OUTPUT="$(printf '1\n\n0\n' | TERM=dumb SPEEDTEST_MENU_UI=plain speedtest-menu 2>&1 | tr '\r' '\n')"
echo "$OUTPUT"
echo; echo "=== History"
cat "$DATA/history.csv"
# One result line with server, ping, download and upload filled in
tail -n 1 "$DATA/history.csv" | grep -qE '^"[^"]+","[0-9]+","[^"]+","[^"]*","[0-9.]+ ms","[0-9.]+ Mbps","[0-9.]+ Mbps",'
echo "ok    real result parsed and saved"
