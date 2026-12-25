#!/usr/bin/env bash
# Tests speedtest-menu, extracted from setup-sandbox.sh, with a fake Ookla CLI:
# no network and no real speed test.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
sed -n "/^  cat >\/usr\/local\/bin\/speedtest-menu <<'SPEEDTEST_MENU_EOF'$/,/^SPEEDTEST_MENU_EOF$/p" setup-sandbox.sh |
  sed '1d;$d' >"$WORK/speedtest-menu"
bash -n "$WORK/speedtest-menu"

cat >"$WORK/ookla" <<'FAKE'
#!/usr/bin/env bash
[[ " $* " == *" --format=jsonl "* ]] || { echo "expected --format=jsonl" >&2; exit 9; }
case "$FAKE_MODE" in
  ok)
    echo '{"type":"testStart","isp":"Test ISP","server":{"id":4302,"name":"Test Provider","location":"Milan","country":"Italy"}}'
    echo '{"type":"ping","ping":{"jitter":0.1,"latency":11.861,"progress":1}}'
    echo '{"type":"download","download":{"bandwidth":100000000,"bytes":1,"elapsed":1,"progress":0.5}}'
    echo '{"type":"upload","upload":{"bandwidth":25000000,"bytes":1,"elapsed":1,"progress":1}}'
    echo '{"type":"result","ping":{"jitter":0.1,"latency":11.861},"download":{"bandwidth":117531250},"upload":{"bandwidth":25000000},"packetLoss":0,"server":{"id":4302,"name":"Test Provider","location":"Milan"},"result":{"url":"https://example.com/r/1"}}' ;;
  noloss)
    echo '{"type":"result","ping":{"latency":5},"download":{"bandwidth":1250000},"upload":{"bandwidth":1250000},"server":{"id":1,"name":"P","location":"C"}}' ;;
  fail)
    echo '{"type":"log","level":"error","message":"Cannot reach the server"}' >&2
    exit 2 ;;
esac
FAKE
chmod +x "$WORK/ookla"

FAILED=0
run_menu() {   # run_menu <mode>: quick test, then back to the menu and exit
  export HOME="$WORK/home-$1"
  mkdir -p "$HOME/.local/share/speedtest-menu"
  touch "$HOME/.local/share/speedtest-menu/license-accepted"
  HISTORY="$HOME/.local/share/speedtest-menu/history.csv"
  OUTPUT="$(printf '1\n\n0\n' | env -u XDG_DATA_HOME TERM=dumb SPEEDTEST_MENU_UI=plain FAKE_MODE="$1" \
    SPEEDTEST_OOKLA_BIN="$WORK/ookla" bash "$WORK/speedtest-menu" 2>&1)"
}
check() {   # check <description> <text> <expected part>
  if grep -qF -- "$3" <<<"$2"; then echo "ok    $1"
  else echo "FAIL  $1: '$3' not found in:"; echo "$2"; FAILED=1; fi
}

run_menu ok
check "server shown"       "$OUTPUT" "Server:    Test Provider - Milan (id 4302)"
check "live download"      "$OUTPUT" "800 Mbps"
check "download summary"   "$OUTPUT" "940.25 Mbps"
check "packet loss"        "$OUTPUT" "0%"
check "history line"       "$(cat "$HISTORY")" '"4302","Test Provider","Milan","11.86 ms","940.25 Mbps","200 Mbps","0%","https://example.com/r/1"'

run_menu noloss
check "missing packet loss" "$OUTPUT" "n/a"
check "history without loss" "$(cat "$HISTORY")" '"5 ms","10 Mbps","10 Mbps","",""'

run_menu fail
check "error message"      "$OUTPUT" "Cannot reach the server"
check "failure reported"   "$OUTPUT" "did not complete (exit code 2)"
if [[ -e "$HISTORY" ]]; then echo "FAIL  a failed test was saved to the history"; FAILED=1; else echo "ok    failed test not saved"; fi

exit "$FAILED"
