#!/usr/bin/env bash
#
# setup-sandbox.sh
# Turns a fresh Debian-based Proxmox LXC container into a general-purpose
# sandbox with networking, diagnostics and everyday CLI tools.
#
# Supported: Debian 12 (bookworm), Debian 13 (trixie). Run as root.
#
# Usage: ./setup-sandbox.sh [options]
#   -y, --yes            Do not ask for confirmation
#   --skip-upgrade       Do not run apt full-upgrade
#   --no-ookla           Do not install the official Ookla Speedtest CLI
#   --only <groups>      Install only these groups (comma separated)
#   --exclude <groups>   Skip these groups (comma separated)
#   --timezone <tz>      Set the timezone (e.g. Europe/Rome)
#   --list               Show the package groups and exit
#   -h, --help           Show this help
#
# Extra packages can be added with: EXTRA_PACKAGES="pkg1 pkg2" ./setup-sandbox.sh
#
# Licensed under the MIT License. See LICENSE.

set -Eeuo pipefail

SCRIPT_VERSION="1.0.0"
LOG_FILE="/var/log/setup-sandbox.log"
OOKLA_VERSION="1.2.0"

# --------------------------------------------------------------------------
# Package groups
# Packages missing from the current Debian release are skipped with a warning.
# --------------------------------------------------------------------------
declare -A GROUPS_PKGS=(
  [base]="ca-certificates gnupg apt-transport-https lsb-release locales tzdata sudo bash-completion less man-db file bc"
  [network]="net-tools iproute2 iputils-ping iputils-tracepath iputils-arping traceroute mtr-tiny bind9-dnsutils ldnsutils whois netcat-openbsd socat telnet ethtool ipcalc sipcalc nmap tcpdump tshark arp-scan fping hping3 ngrep"
  [bandwidth]="speedtest-cli iperf3 iperf nload iftop bmon nethogs vnstat"
  [web]="curl wget httpie aria2 openssl openssh-client lftp"
  [system]="htop btop atop sysstat lsof strace psmisc procps pciutils usbutils iotop ncdu tree"
  [tools]="vim nano tmux screen git jq rsync zip unzip p7zip-full xz-utils zstd"
  [dev]="python3 python3-pip python3-venv build-essential"
)
GROUP_ORDER=(base network bandwidth web system tools dev)

# --------------------------------------------------------------------------
# Output helpers
# --------------------------------------------------------------------------
if [[ -t 1 ]]; then
  C_RESET=$'\e[0m'; C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'; C_BLUE=$'\e[34m'
else
  C_RESET=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_BLUE=""
fi

log()   { echo "$(date '+%F %T') $*" >>"$LOG_FILE" 2>/dev/null || true; }
info()  { echo "${C_BLUE}[INFO]${C_RESET}  $*"; log "INFO  $*"; }
ok()    { echo "${C_GREEN}[ OK ]${C_RESET}  $*"; log "OK    $*"; }
warn()  { echo "${C_YELLOW}[WARN]${C_RESET}  $*"; log "WARN  $*"; }
die()   { echo "${C_RED}[FAIL]${C_RESET}  $*" >&2; log "FAIL  $*"; exit 1; }

trap 'die "Error on line $LINENO (exit code $?). See $LOG_FILE"' ERR

usage() {
  cat <<'EOF_USAGE'
setup-sandbox.sh - turn a Debian Proxmox LXC container into a sandbox

Usage: setup-sandbox.sh [options]
  -y, --yes            Do not ask for confirmation
  --skip-upgrade       Do not run apt full-upgrade
  --no-ookla           Do not install the official Ookla Speedtest CLI
  --only <groups>      Install only these groups (comma separated)
  --exclude <groups>   Skip these groups (comma separated)
  --timezone <tz>      Set the timezone (e.g. Europe/Rome)
  --list               Show the package groups and exit
  -h, --help           Show this help

Extra packages: EXTRA_PACKAGES="pkg1 pkg2" setup-sandbox.sh
EOF_USAGE
}

list_groups() {
  for g in "${GROUP_ORDER[@]}"; do
    printf '%s%-10s%s %s\n' "$C_GREEN" "$g" "$C_RESET" "${GROUPS_PKGS[$g]}"
  done
}

# --------------------------------------------------------------------------
# Arguments
# --------------------------------------------------------------------------
ASSUME_YES=0
DO_UPGRADE=1
DO_OOKLA=1
ONLY=""
EXCLUDE=""
TIMEZONE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    -y|--yes)       ASSUME_YES=1 ;;
    --skip-upgrade) DO_UPGRADE=0 ;;
    --no-ookla)     DO_OOKLA=0 ;;
    --only)         ONLY="${2:?--only needs a value}"; shift ;;
    --exclude)      EXCLUDE="${2:?--exclude needs a value}"; shift ;;
    --timezone)     TIMEZONE="${2:?--timezone needs a value}"; shift ;;
    --list)         list_groups; exit 0 ;;
    -h|--help)      usage; exit 0 ;;
    *)              usage; die "Unknown option: $1" ;;
  esac
  shift
done

# --------------------------------------------------------------------------
# Pre-flight checks
# --------------------------------------------------------------------------
[[ $EUID -eq 0 ]] || die "Run this script as root."
[[ -r /etc/os-release ]] || die "/etc/os-release not found."
# shellcheck disable=SC1091
. /etc/os-release
[[ "${ID:-}" == "debian" || "${ID_LIKE:-}" == *debian* ]] || die "This script supports Debian-based systems only (found: ${ID:-unknown})."
case "${VERSION_ID:-}" in
  12|13) ;;
  *) warn "Tested on Debian 12/13 only (found: ${PRETTY_NAME:-unknown}). Continuing anyway." ;;
esac

VIRT="$(systemd-detect-virt 2>/dev/null || echo unknown)"
[[ "$VIRT" == "lxc" ]] || warn "Not running inside LXC (detected: $VIRT). Continuing anyway."

: >"$LOG_FILE" 2>/dev/null || LOG_FILE=/dev/null

# Validate and resolve groups
for g in ${ONLY//,/ } ${EXCLUDE//,/ }; do
  [[ -n "${GROUPS_PKGS[$g]+x}" ]] || die "Unknown group: $g (use --list)."
done

SELECTED=()
for g in "${GROUP_ORDER[@]}"; do
  if [[ -n "$ONLY" && ",$ONLY," != *",$g,"* ]]; then continue; fi
  if [[ ",$EXCLUDE," == *",$g,"* ]]; then continue; fi
  SELECTED+=("$g")
done
# 'base' is always needed (certificates, gnupg, locales...)
[[ " ${SELECTED[*]} " == *" base "* ]] || SELECTED=(base "${SELECTED[@]}")

echo
info "setup-sandbox v$SCRIPT_VERSION on ${PRETTY_NAME:-Debian} ($VIRT)"
info "Groups: ${SELECTED[*]}"
[[ -n "${EXTRA_PACKAGES:-}" ]] && info "Extra packages: $EXTRA_PACKAGES"
if [[ $ASSUME_YES -eq 0 ]]; then
  # Read from the terminal, so confirmation also works with "curl ... | bash"
  if [[ -r /dev/tty ]]; then
    read -r -p "Proceed? [y/N] " answer </dev/tty || answer=""
  else
    die "No terminal available for confirmation: re-run with -y."
  fi
  [[ "$answer" =~ ^[YysS]$ ]] || { info "Aborted."; exit 0; }
fi

export DEBIAN_FRONTEND=noninteractive
APT_OPTS=(-y -q -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

# --------------------------------------------------------------------------
# 1. System update
# --------------------------------------------------------------------------
info "Updating package lists..."
apt-get update -q >>"$LOG_FILE" 2>&1
if [[ $DO_UPGRADE -eq 1 ]]; then
  info "Upgrading the system (this may take a while)..."
  apt-get full-upgrade "${APT_OPTS[@]}" >>"$LOG_FILE" 2>&1
  ok "System upgraded."
fi

# Answer interactive debconf questions in advance
debconf-set-selections <<'EOF' 2>/dev/null || true
iperf3 iperf3/start_daemon boolean false
wireshark-common wireshark-common/install-setuid boolean false
EOF

# --------------------------------------------------------------------------
# 2. Packages
# --------------------------------------------------------------------------
pkg_available() {
  local cand
  cand="$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2}')"
  [[ -n "$cand" && "$cand" != "(none)" ]]
}

TO_INSTALL=()
SKIPPED=()
for g in "${SELECTED[@]}"; do
  for p in ${GROUPS_PKGS[$g]}; do
    if pkg_available "$p"; then TO_INSTALL+=("$p"); else SKIPPED+=("$p"); fi
  done
done
for p in ${EXTRA_PACKAGES:-}; do
  if pkg_available "$p"; then TO_INSTALL+=("$p"); else SKIPPED+=("$p"); fi
done

info "Installing ${#TO_INSTALL[@]} packages..."
apt-get install "${APT_OPTS[@]}" --no-install-recommends "${TO_INSTALL[@]}" >>"$LOG_FILE" 2>&1
ok "Packages installed."
[[ ${#SKIPPED[@]} -gt 0 ]] && warn "Not available on this release, skipped: ${SKIPPED[*]}"

# --------------------------------------------------------------------------
# 3. Official Ookla Speedtest CLI (as 'speedtest-ookla', so it does not
#    clash with Debian's 'speedtest-cli')
# --------------------------------------------------------------------------
if [[ $DO_OOKLA -eq 1 && " ${SELECTED[*]} " == *" bandwidth "* ]]; then
  case "$(uname -m)" in
    x86_64)  OOKLA_ARCH="x86_64" ;;
    aarch64) OOKLA_ARCH="aarch64" ;;
    armv7l)  OOKLA_ARCH="armhf" ;;
    i686|i386) OOKLA_ARCH="i386" ;;
    *)       OOKLA_ARCH="" ;;
  esac
  if [[ -z "$OOKLA_ARCH" ]]; then
    warn "Ookla Speedtest: unsupported architecture $(uname -m), skipped."
  else
    info "Installing Ookla Speedtest CLI v$OOKLA_VERSION..."
    tmp="$(mktemp -d)"
    url="https://install.speedtest.net/app/cli/ookla-speedtest-${OOKLA_VERSION}-linux-${OOKLA_ARCH}.tgz"
    if curl -fsSL --retry 3 "$url" -o "$tmp/ookla.tgz" >>"$LOG_FILE" 2>&1 \
       && tar -xzf "$tmp/ookla.tgz" -C "$tmp" speedtest >>"$LOG_FILE" 2>&1; then
      install -m 0755 "$tmp/speedtest" /usr/local/bin/speedtest-ookla
      ok "Ookla Speedtest installed as 'speedtest-ookla'."
    else
      warn "Ookla Speedtest download failed, skipped (Debian's 'speedtest-cli' is still available)."
    fi
    rm -rf "$tmp"
  fi
fi

# --------------------------------------------------------------------------
# 4. Small system tweaks
# --------------------------------------------------------------------------
# Locale: make sure en_US.UTF-8 exists, keep any locale already configured
if [[ -f /etc/locale.gen ]] && ! locale -a 2>/dev/null | grep -qi '^en_US\.utf8$'; then
  sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
  locale-gen >>"$LOG_FILE" 2>&1 && ok "Locale en_US.UTF-8 generated."
fi

if [[ -n "$TIMEZONE" ]]; then
  if [[ -f "/usr/share/zoneinfo/$TIMEZONE" ]]; then
    ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
    echo "$TIMEZONE" >/etc/timezone
    ok "Timezone set to $TIMEZONE."
  else
    warn "Unknown timezone '$TIMEZONE', left unchanged."
  fi
fi

# vnStat: start collecting traffic stats if installed
if command -v vnstatd >/dev/null 2>&1 && command -v systemctl >/dev/null 2>&1; then
  systemctl enable --now vnstat >>"$LOG_FILE" 2>&1 || true
fi

# Helper command with a quick overview of the sandbox
cat >/usr/local/bin/sandbox-info <<'EOF'
#!/usr/bin/env bash
# Quick overview of this sandbox container.
. /etc/os-release
echo "Host:       $(hostname)"
echo "OS:         ${PRETTY_NAME}"
echo "Kernel:     $(uname -r)"
echo "Uptime:     $(uptime -p 2>/dev/null)"
echo "CPU / RAM:  $(nproc) vCPU / $(free -h | awk '/Mem:/ {print $3 " used of " $2}')"
echo "Disk (/):   $(df -h / | awk 'NR==2 {print $3 " used of " $2 " (" $5 ")"}')"
echo "IPv4:       $(ip -4 -o addr show scope global 2>/dev/null | awk '{print $2 ": " $4}' | paste -sd ' ')"
echo "Gateway:    $(ip route show default 2>/dev/null | awk '{print $3; exit}')"
echo "DNS:        $(awk '/^nameserver/ {print $2}' /etc/resolv.conf | paste -sd ' ')"
echo
echo "Try: speedtest-cli | speedtest-ookla | mtr 1.1.1.1 | iperf3 -c <server> | nmap -sn <subnet>"
EOF
chmod 0755 /usr/local/bin/sandbox-info

# --------------------------------------------------------------------------
# 5. Cleanup and summary
# --------------------------------------------------------------------------
apt-get autoremove -y -q >>"$LOG_FILE" 2>&1 || true
apt-get clean

echo
ok "Sandbox ready! Run 'sandbox-info' for an overview."
info "Full log: $LOG_FILE"
if [[ -f /var/run/reboot-required ]]; then
  warn "A reboot is recommended (pct reboot <CTID> from the Proxmox host)."
fi
