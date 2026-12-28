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
# The same server once more with the plain client, to compare the speeds by eye
LAST_ID="$(tail -n 1 "$DATA/history.csv" | cut -d'"' -f4)"
echo; echo "=== Same server, plain output of the client"
speedtest-ookla -s "$LAST_ID" -p no || true

# One result line with server, ping, download and upload filled in
tail -n 1 "$DATA/history.csv" | grep -qE '^"[^"]+","[0-9]+","[^"]+","[^"]*","[0-9.]+ ms","[0-9.]+ Mbps","[0-9.]+ Mbps",'
echo "ok    real result parsed and saved"

# Reference servers of the tools guide: is each ID still in Ookla's public
# server search for its city? (rows ending with a server ID in backticks)
echo; echo "=== Reference servers of the tools guide"
MISSING=0
while IFS='|' read -r city provider id; do
  city="${city% (*}"
  found=0
  # By city (also without accents), then by provider name
  for search in "$city" "${city//ã/a}" "${provider% (*}"; do
    if speedtest-find --json -n 100 "$search" 2>/dev/null | jq -e --arg id "$id" 'any(.[]; (.id | tostring) == $id)' >/dev/null; then
      found=1; break
    fi
    sleep 1
  done
  if [[ $found -eq 1 ]]; then echo "ok       $id  $city - $provider"
  else echo "MISSING  $id  $city - $provider"; MISSING=$((MISSING + 1)); fi
done < <(awk -F' *[|] *' 'NF >= 5 && $(NF-1) ~ /^`[0-9]+`$/ { id = $(NF-1); gsub(/`/, "", id); p = $(NF-2); sub(/ ✓$/, "", p); print $(NF-3) "|" p "|" id }' /src/docs/TOOLS.md | sort -u)
echo "$MISSING reference server(s) not found"
