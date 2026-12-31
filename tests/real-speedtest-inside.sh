#!/usr/bin/env bash
# Run inside a fresh Ubuntu container: installs the speed test tools and runs
# one real test through speedtest-menu (quick test, automatic server).
# Running it accepts Ookla's license and privacy policy for this one test.
set -euo pipefail
apt-get update -q >/dev/null && apt-get install -y -q curl ca-certificates >/dev/null
bash /src/setup-sandbox.sh -y --keep-timezone --skip-upgrade --only network,bandwidth,web,storage,tools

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

# Guided programs against the real network of the runner
echo; echo "=== Guided programs, for real"
GUIDED_FAILED=0
guided() {   # guided <text that must appear> <command...>
  local expected="$1" out; shift
  out="$("$@" 2>&1)" || true
  echo "$out"
  if grep -qF -- "$expected" <<<"$out"; then echo "ok    $*"; else echo "FAIL  $*: '$expected' not found"; GUIDED_FAILED=1; fi
}
guided "[ OK ] The website answers."      sandbox-internet -y
guided "[ OK ] Your DNS:"                 sandbox-dns -y example.com
guided "[ OK ] Certificate valid for"     sandbox-web -y https://example.com
guided "[ OK ] Port 443 is open"          sandbox-host -y example.com 443
guided "[ OK ] Write"                     sandbox-disk -y /tmp
guided "devices found."                   sandbox-lan -y
[[ $GUIDED_FAILED -eq 0 ]]

# Reference servers of the tools guide: is each ID still in Ookla's public
# server search for its city? (rows ending with a server ID in backticks)
# One search per city, with a pause: the search answers badly to bursts.
echo; echo "=== Reference servers of the tools guide"
MISSING=0
declare -A CITY_IDS=()
city_ids() {   # fills CITY_IDS[city] with " id id ... " or "error"
  local city="$1" term ids="" answer
  local terms=("$city")
  [[ "${city//ã/a}" == "$city" ]] || terms+=("${city//ã/a}")
  for term in "${terms[@]}"; do
    for _ in 1 2 3; do
      sleep 3
      if answer="$(speedtest-find --json -n 100 "$term" 2>/dev/null)" && jq -e 'type == "array"' <<<"$answer" >/dev/null 2>&1; then
        ids+=" $(jq -r '[.[].id | tostring] | join(" ")' <<<"$answer")"
        echo "         search '$term': $(jq 'length' <<<"$answer") servers"
        continue 2
      fi
    done
    CITY_IDS[$city]="error"; return
  done
  CITY_IDS[$city]="$ids "
}
while IFS='|' read -r city provider id; do
  city="${city% (*}"
  [[ -n "${CITY_IDS[$city]:-}" ]] || city_ids "$city"
  case "${CITY_IDS[$city]}" in
    error)       echo "ERROR    $id  $city - $provider (search failed)" ;;
    *" $id "*)   echo "ok       $id  $city - $provider" ;;
    *)           echo "MISSING  $id  $city - $provider"; MISSING=$((MISSING + 1)) ;;
  esac
done < <(awk -F' *[|] *' 'NF >= 5 && $(NF-1) ~ /^`[0-9]+`$/ { id = $(NF-1); gsub(/`/, "", id); p = $(NF-2); sub(/ ✓$/, "", p); print $(NF-3) "|" p "|" id }' /src/docs/TOOLS.md | sort -u)
echo "$MISSING reference server(s) not found"
