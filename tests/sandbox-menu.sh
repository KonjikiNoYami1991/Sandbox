#!/usr/bin/env bash
# Tests the guided programs (sandbox-menu), extracted from setup-sandbox.sh,
# with fake network tools: no network is needed and nothing is scanned.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin" "$WORK/fake" "$WORK/home"
sed -n "/^cat >\/usr\/local\/bin\/sandbox-menu <<'SANDBOX_MENU_EOF'$/,/^SANDBOX_MENU_EOF$/p" setup-sandbox.sh |
  sed '1d;$d' >"$WORK/bin/sandbox-menu"
bash -n "$WORK/bin/sandbox-menu"
chmod +x "$WORK/bin/sandbox-menu"
for name in internet host dns web lan nas disk traffic; do ln -s sandbox-menu "$WORK/bin/sandbox-$name"; done

# Fake tools, driven by the FAKE_* variables
fake() { cat >"$WORK/fake/$1"; chmod +x "$WORK/fake/$1"; }
fake ip <<'F'
#!/usr/bin/env bash
case "$*" in
  "route show default") [ "${FAKE_ROUTE:-ok}" = ok ] && echo "default via 192.168.1.1 dev eth0" ;;
  "route get "*)        if [[ "$3" == 192.168.1.* ]]; then echo "$3 dev eth0 src 192.168.1.5"; else echo "$3 via 192.168.1.1 dev eth0 src 192.168.1.5"; fi ;;
  *"addr show"*)        echo "2: eth0    inet 192.168.1.5/24 brd 192.168.1.255 scope global eth0" ;;
esac
F
fake ping <<'F'
#!/usr/bin/env bash
target="${*: -1}"
state=ok
[ "$target" = 192.168.1.1 ] && state="${FAKE_GW:-ok}"
[ "$target" = 1.1.1.1 ] && state="${FAKE_NET:-ok}"
[ "$target" = 192.168.1.99 ] && state=down
case "$state" in
  ok)   printf '5 packets transmitted, 5 received, 0%% packet loss, time 4005ms\nrtt min/avg/max/mdev = 0.9/1.2/1.5/0.2 ms\n' ;;
  loss) printf '5 packets transmitted, 3 received, 40%% packet loss, time 4005ms\nrtt min/avg/max/mdev = 0.9/1.2/1.5/0.2 ms\n' ;;
  slow) printf '5 packets transmitted, 5 received, 0%% packet loss, time 4005ms\nrtt min/avg/max/mdev = 190.1/250.4/300.2/9.1 ms\n' ;;
  down) printf '5 packets transmitted, 0 received, 100%% packet loss, time 4005ms\n'; exit 1 ;;
esac
F
fake dig <<'F'
#!/usr/bin/env bash
server=system
for a in "$@"; do [[ "$a" == @* ]] && server="${a#@}"; done
[ "$server" = system ] && [ "${FAKE_DNS:-ok}" != ok ] && exit 9
if [[ " $* " == *" +short "* ]]; then echo 93.184.215.14
else printf 'example.com.\t300\tIN\tA\t93.184.215.14\n;; Query time: 12 msec\n'; fi
F
fake curl <<'F'
#!/usr/bin/env bash
[ "${FAKE_WEB:-ok}" = ok ] || { echo "curl: (28) timed out" >&2; exit 28; }
echo "http 200 | dns 0.01s | connect 0.02s | tls 0.05s | first byte 0.08s | total 0.09s"
F
fake nc <<'F'
#!/usr/bin/env bash
case "${FAKE_PORT:-open}" in
  open)    echo "Connection to host port [tcp/*] succeeded!" >&2 ;;
  refused) echo "nc: connect to host port (tcp) failed: Connection refused" >&2; exit 1 ;;
  *)       echo "nc: connect to host port (tcp) timed out: Operation now in progress" >&2; exit 1 ;;
esac
F
fake arping <<'F'
#!/usr/bin/env bash
echo "Unicast reply from 192.168.1.99 [AA:BB:CC:DD:EE:FF]  0.7ms"
F
fake traceroute <<'F'
#!/usr/bin/env bash
echo " 1  192.168.1.1  0.5 ms"; echo " 2  *"
F

FAILED=0
OUTPUT=""
# menu <command...>: runs a guided program with the fake tools first in PATH
menu() {
  OUTPUT="$(env -u XDG_CONFIG_HOME HOME="$WORK/home" TERM=dumb SANDBOX_LANG="${LANG_UI:-en}" \
    PATH="$WORK/fake:$WORK/bin:$PATH" "$@" </dev/null 2>&1)" || true
}
check() {   # check <description> <expected part>
  if grep -qF -- "$2" <<<"$OUTPUT"; then echo "ok    $1"
  else echo "FAIL  $1: '$2' not found in:"; echo "$OUTPUT"; FAILED=1; fi
}
absent() {  # absent <description> <unexpected part>
  if grep -qF -- "$2" <<<"$OUTPUT"; then echo "FAIL  $1: '$2' found in:"; echo "$OUTPUT"; FAILED=1
  else echo "ok    $1"; fi
}

menu sandbox-internet -y
check  "internet: healthy line"            "[ OK ] The website answers."
check  "internet: shows the commands"      "\$ ping -c 5 -W 2 192.168.1.1"
check  "internet: recap of the commands"   "Commands used"
absent "internet: no failure when healthy" "[FAIL]"

FAKE_DNS=broken menu sandbox-internet -y
check  "internet: broken DNS found"        "[FAIL] The system's DNS does not answer."
check  "internet: blames the local DNS"    "A public DNS works"

FAKE_NET=down FAKE_PORT=filtered menu sandbox-internet -y
check  "internet: line down, LAN fine"     "the problem is the router's connection or the provider"

FAKE_NET=down FAKE_GW=down menu sandbox-internet -y
check  "internet: ping blocked, line fine" "this network blocks ping, but connections work"
absent "internet: blocked ping is no fault" "[FAIL]"

FAKE_GW=loss menu sandbox-internet -y
check  "internet: packet loss reported"    "40% of the packets are lost"

FAKE_ROUTE=none menu sandbox-internet -y
check  "internet: no default route"        "There is no default route"

LANG_UI=it menu sandbox-internet -y
check  "internet: Italian"                 "[ OK ] Il sito risponde."

FAKE_PORT=refused menu sandbox-host -y 192.168.1.10 22
check  "host: refused port explained"      "no service listens on that port"
FAKE_PORT=filtered menu sandbox-host -y 10.9.9.9 443
check  "host: filtered port explained"     "a firewall drops the packets"
check  "host: path shown when filtered"    "\$ traceroute -n -w 2 -q 1 -m 15 -T -p 443 10.9.9.9"
menu sandbox-host -y 192.168.1.99 80
check  "host: on but ignores ping (ARP)"   "it answers ARP"
check  "host: open port"                   "Port 80 is open"
menu sandbox-host -y 192.168.1.10 99999
check  "host: bad port refused"            "The port must be a number"

menu sandbox-dns -y example.com
check  "dns: your DNS answers"             "[ OK ] Your DNS: 93.184.215.14 (12 ms)"
FAKE_DNS=broken menu sandbox-dns -y example.com
check  "dns: only yours is broken"         "The public DNS servers work and yours does not"

FAKE_WEB=down menu sandbox-web -y http://example.com
check  "web: timeout explained"            "Timeout: the server is too slow"

for name in internet host dns web lan nas disk traffic; do
  menu "sandbox-$name" --dry-run 192.168.1.20
  check  "$name: dry run runs nothing"     "(dry run: not executed)"
  absent "$name: dry run has no verdict"   "[FAIL]"
done
menu sandbox-menu disk --dry-run /tmp
check  "menu: program as first argument"   "fio --name=write"
menu sandbox-menu --help
check  "help"                              "sandbox-host <host> [port]"

exit "$FAILED"
