#!/usr/bin/env bash
#
# setup-sandbox.sh
# Turns a fresh Linux system into a general-purpose sandbox with networking,
# diagnostics and everyday CLI tools. It works the same way on a virtual
# machine (any hypervisor or cloud), an LXC/LXD/Incus container (Proxmox VE
# included), WSL, a Docker/Podman container or bare metal.
#
# Supported distributions and package managers:
#   Debian 12/13, Ubuntu 22.04/24.04/26.04  (apt)
#   Fedora 44/45                            (dnf)
#   Arch Linux                              (pacman)
#   Alpine Linux 3.24/3.25                  (apk; install bash first)
# Their derivatives usually work too, with a warning. Run as root.
# Run with --help for the available options.
#
# Licensed under the MIT License. See LICENSE.

# This script needs bash (Alpine ships only BusyBox sh by default)
if [ -z "${BASH_VERSION:-}" ]; then
  echo "This script needs bash. On Alpine: apk add bash, then run it with bash." >&2
  exit 1
fi

set -Eeuo pipefail

SCRIPT_VERSION="1.8.0"
LOG_FILE="/var/log/setup-sandbox.log"
OOKLA_VERSIONS=("1.3.0" "1.2.0")   # preferred first, the next one is the fallback
# SHA-256 of the official archives, "<version>:<architecture>". The archive is
# installed as root, so a version without a checksum here is never installed.
declare -A OOKLA_SHA256=(
  ["1.3.0:x86_64"]="e0ab79b62393c1d8950ac35cbf49385544b7bc515b6d2c354475dbccca055a7d"
  ["1.3.0:aarch64"]="ef97c6f3c3717744e71ea986452599251c2f66105b84186fe7a364ebcb2279a6"
  ["1.3.0:armhf"]="bc184230c0597b5c6c29c92d8087f517064697ee002d529143d6a65ed6fb373c"
  ["1.3.0:i386"]="97356b34b36f81a0bb943c199c138dc58f7b030dc7c5d0251ef7ef44c1e4b1a7"
  ["1.2.0:x86_64"]="5690596c54ff9bed63fa3732f818a05dbc2db19ad36ed68f21ca5f64d5cfeeb7"
  ["1.2.0:aarch64"]="3953d231da3783e2bf8904b6dd72767c5c6e533e163d3742fd0437affa431bd3"
  ["1.2.0:armhf"]="e45fcdebbd8a185553535533dd032d6b10bc8c64eee4139b1147b9c09835d08d"
  ["1.2.0:i386"]="9ff7e18dbae7ee0e03c66108445a2fb6ceea6c86f66482e1392f55881b772fe8"
)
HEARTBEAT_SECONDS=15   # status interval when no terminal is attached

# --------------------------------------------------------------------------
# Package groups, one list per package manager (same tools, different names).
# Packages missing from the current release are skipped with a warning.
# Names checked against the official repositories of Debian/Ubuntu, Fedora 45,
# Arch Linux (core, extra) and Alpine 3.24 (main, community).
# --------------------------------------------------------------------------
declare -A GROUPS_PKGS=()
set_groups() {
  case "$1" in
    apt) GROUPS_PKGS=(
      [base]="ca-certificates gnupg apt-transport-https lsb-release locales tzdata sudo bash-completion less man-db file bc whiptail"
      [network]="net-tools iproute2 iputils-ping iputils-tracepath iputils-arping traceroute mtr-tiny bind9-dnsutils ldnsutils whois netcat-openbsd socat telnet ethtool ipcalc sipcalc nmap tcpdump tshark arp-scan fping hping3 ngrep snmp wireguard-tools"
      [bandwidth]="speedtest-cli iperf3 iperf nload iftop bmon nethogs vnstat"
      [web]="curl wget httpie aria2 openssl openssh-client lftp"
      [system]="htop btop atop sysstat lsof strace psmisc procps pciutils usbutils iotop ncdu tree dmidecode lshw stress-ng"
      [storage]="smbclient cifs-utils smartmontools fio hdparm nvme-cli lsscsi parted util-linux rclone"
      [tools]="vim nano tmux screen git jq rsync zip unzip p7zip-full xz-utils zstd ripgrep fzf mc pv"
      [dev]="python3 python3-pip python3-venv build-essential"
    ) ;;
    dnf) GROUPS_PKGS=(
      [base]="ca-certificates gnupg2 glibc-langpack-en tzdata sudo bash-completion less man-db file bc newt which"
      [network]="net-tools iproute iputils traceroute mtr bind-utils ldns-utils whois netcat socat telnet ethtool ipcalc sipcalc nmap tcpdump wireshark-cli arp-scan fping hping3 ngrep net-snmp-utils wireguard-tools"
      [bandwidth]="speedtest-cli iperf3 iperf nload iftop bmon nethogs vnstat"
      [web]="curl wget httpie aria2 openssl openssh-clients lftp"
      [system]="htop btop atop sysstat lsof strace psmisc procps-ng pciutils usbutils iotop ncdu tree dmidecode lshw stress-ng"
      [storage]="samba-client cifs-utils smartmontools fio hdparm nvme-cli lsscsi parted util-linux rclone"
      [tools]="vim-enhanced nano tmux screen git jq rsync zip unzip 7zip xz zstd ripgrep fzf mc pv"
      [dev]="python3 python3-pip gcc gcc-c++ make"
    ) ;;
    pacman) GROUPS_PKGS=(
      [base]="ca-certificates gnupg tzdata sudo bash-completion less man-db file bc libnewt which"
      [network]="net-tools iproute2 iputils traceroute mtr bind ldns whois openbsd-netcat socat inetutils ethtool ipcalc nmap tcpdump wireshark-cli arp-scan fping hping ngrep net-snmp wireguard-tools"
      [bandwidth]="speedtest-cli iperf3 iperf nload iftop bmon nethogs vnstat"
      [web]="curl wget httpie aria2 openssl openssh lftp"
      [system]="htop btop atop sysstat lsof strace psmisc procps-ng pciutils usbutils iotop ncdu tree dmidecode lshw stress-ng"
      [storage]="smbclient cifs-utils smartmontools fio hdparm nvme-cli lsscsi parted util-linux rclone"
      [tools]="vim nano tmux screen git jq rsync zip unzip 7zip xz zstd ripgrep fzf mc pv"
      [dev]="python python-pip base-devel"
    ) ;;
    apk) GROUPS_PKGS=(
      [base]="ca-certificates gnupg tzdata sudo bash bash-completion less mandoc man-pages file bc newt ncurses"
      [network]="net-tools iproute2 iputils traceroute mtr bind-tools drill whois netcat-openbsd socat inetutils-telnet ethtool ipcalc sipcalc nmap tcpdump tshark arp-scan fping ngrep net-snmp-tools wireguard-tools"
      [bandwidth]="speedtest-cli iperf3 iperf nload iftop bmon nethogs vnstat"
      [web]="curl wget httpie aria2 openssl openssh-client-default lftp"
      [system]="htop btop atop sysstat lsof strace psmisc procps-ng pciutils usbutils iotop ncdu tree dmidecode lshw stress-ng"
      [storage]="samba-client cifs-utils smartmontools fio hdparm nvme-cli lsscsi parted util-linux rclone"
      [tools]="vim nano tmux screen git jq rsync zip unzip 7zip xz zstd ripgrep fzf mc pv"
      [dev]="python3 py3-pip build-base"
    ) ;;
  esac
}
# Packages renamed in newer releases: used when the usual name is not available
# (p7zip-full is gone from Ubuntu 26.04; on Debian 12 and Ubuntu 22.04 it is
# still needed, because there '7zip' has no '7z' command)
declare -A RENAMED_PKGS=([p7zip-full]=7zip)
GROUP_ORDER=(base network bandwidth web system storage tools dev)

# --------------------------------------------------------------------------
# Output helpers
# --------------------------------------------------------------------------
IS_TTY=0
[[ -t 1 ]] && IS_TTY=1

if [[ $IS_TTY -eq 1 ]]; then
  C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'
  C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'; C_BLUE=$'\e[34m'; C_CYAN=$'\e[36m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_BLUE=""; C_CYAN=""
fi

# Spinner and bar: Unicode if the locale supports it, ASCII otherwise
if [[ "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" =~ [Uu][Tt][Ff]-?8 ]]; then
  SPINNER=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏); BAR_FULL="█"; BAR_EMPTY="░"
else
  SPINNER=('|' '/' '-' "\\"); BAR_FULL="#"; BAR_EMPTY="."
fi

# Timestamps use the TZ variable, set below to the real local time zone
ts()     { date '+%Y-%m-%d %H:%M:%S'; }
stamp()  { printf '%s[%s]%s' "$C_DIM" "$(ts)" "$C_RESET"; }
strip_ansi() { sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g'; }
log()    { echo "$(date '+%F %T %Z') $*" | strip_ansi >>"$LOG_FILE" 2>/dev/null || true; }
info()   { echo "$(stamp) ${C_BLUE}[INFO]${C_RESET}  $*"; log "INFO  $*"; }
ok()     { echo "$(stamp) ${C_GREEN}[ OK ]${C_RESET}  $*"; log "OK    $*"; }
warn()   { echo "$(stamp) ${C_YELLOW}[WARN]${C_RESET}  $*"; log "WARN  $*"; }
detail() { echo "                              ${C_DIM}$*${C_RESET}"; log "      $*"; }
clear_line() { if [[ $IS_TTY -eq 1 ]]; then printf '\r\e[K'; fi; }
die()    { clear_line; echo "$(stamp) ${C_RED}[FAIL]${C_RESET}  $*" >&2; log "FAIL  $*"; exit 1; }

section() {
  CURRENT_STEP=$((CURRENT_STEP + 1))
  echo
  echo "$(stamp) ${C_BOLD}${C_CYAN}==> [$CURRENT_STEP/$TOTAL_STEPS] $*${C_RESET}"
  log "===== [$CURRENT_STEP/$TOTAL_STEPS] $*"
}

fmt_time() {
  local s=$1
  if (( s >= 3600 )); then printf '%dh%02dm%02ds' $((s / 3600)) $((s % 3600 / 60)) $((s % 60))
  elif (( s >= 60 )); then printf '%dm%02ds' $((s / 60)) $((s % 60))
  else printf '%ds' "$s"; fi
}

usage() {
  cat <<'EOF_USAGE'
setup-sandbox.sh - turn a Linux system (VM, container or bare metal) into a sandbox
Debian, Ubuntu, Fedora, Arch Linux and Alpine Linux.

Usage: setup-sandbox.sh [options]
  -y, --yes            Do not ask for confirmation
  -v, --verbose        Show the full package manager output instead of the
                       progress line
  --skip-upgrade       Do not upgrade the system (ignored on Arch Linux,
                       where partial upgrades are not supported)
  --no-ookla           Do not install the official Ookla Speedtest CLI
  --only <groups>      Install only these groups (comma separated)
  --exclude <groups>   Skip these groups (comma separated)
  --timezone <tz>      Set the time zone (e.g. Europe/Rome), or 'auto' to
                       detect it from the public IP address
  --keep-timezone      Keep the system time zone, no detection
  --list               Show the package groups of this distribution and exit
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
# Progress display for long-running commands
#
# run_step [--soft] "Description" command [args...]
#   - command output goes to the log file (or to the screen with --verbose)
#   - apt commands report their progress on file descriptor 3
#     (-o APT::Status-Fd=3): it is parsed to show a percentage and the
#     package being processed; otherwise the last log line is shown
#   - --soft: a failure is reported as a warning and the script continues
# --------------------------------------------------------------------------
STATUS_FILE=""
BG_PID=""
CURSOR_HIDDEN=0
STEP_TIMES=()
LAST_RC=0      # exit code of the last run_step
SOFT_FAILS=0   # steps that failed without stopping the script
LAST_ERRORS="" # error lines of the last failed run_step

cleanup() {
  if [[ -n "$BG_PID" ]]; then kill "$BG_PID" 2>/dev/null || true; fi
  if [[ $CURSOR_HIDDEN -eq 1 ]]; then printf '\e[?25h'; fi
  if [[ -n "$STATUS_FILE" ]]; then rm -f "$STATUS_FILE"; fi
}
trap cleanup EXIT
trap 'echo; die "Interrupted by user."' INT TERM
trap 'die "Error on line $LINENO (exit code $?). See $LOG_FILE"' ERR

# Prints "<percent>|<description>" for the running step
progress_info() {
  local line kind pct desc
  line="$(tail -n 1 "$STATUS_FILE" 2>/dev/null || true)"
  if [[ -n "$line" ]]; then
    IFS=: read -r kind _ pct desc <<<"$line" || true
    if [[ "$kind" == "pmstatus" || "$kind" == "dlstatus" ]]; then
      printf '%s|%s' "${pct%%.*}" "$desc"
      return 0
    fi
  fi
  line="$(tail -n 5 "$LOG_FILE" 2>/dev/null | tr -d '\r' | grep -v '^[[:space:]]*$' | tail -n 1 || true)"
  printf '|%s' "$line"
}

progress_bar() {
  local pct=$1 width=20 filled bar="" i
  (( pct > 100 )) && pct=100
  filled=$((pct * width / 100))
  for ((i = 0; i < width; i++)); do
    if (( i < filled )); then bar+="$BAR_FULL"; else bar+="$BAR_EMPTY"; fi
  done
  printf '%s %3d%%' "$bar" "$pct"
}

run_step() {
  local soft=0 quiet=0
  if [[ "$1" == "--soft" ]]; then soft=1; shift; fi
  if [[ "$1" == "--quiet-fail" ]]; then soft=1; quiet=1; shift; fi
  local msg="$1"; shift
  local start=$SECONDS rc=0 elapsed

  log "RUN   $*"
  : >"$STATUS_FILE"
  local log_start
  log_start=$(wc -l <"$LOG_FILE" 2>/dev/null || echo 0)

  if [[ $VERBOSE -eq 1 ]]; then
    info "$msg: running '$*'"
    "$@" 3>"$STATUS_FILE" 2>&1 | tee -a "$LOG_FILE" || rc=$?
  else
    if [[ $IS_TTY -eq 0 ]]; then info "$msg..."; fi
    # The subshell keeps bash's "Killed" notice out of the screen (it goes to the log)
    # (the ERR trap is reset there, so the command's own exit code, e.g. 137, is kept)
    ( trap - ERR; set +e; "$@" >>"$LOG_FILE" 2>&1 3>"$STATUS_FILE"; exit $? ) 2>>"$LOG_FILE" &
    BG_PID=$!

    local frame=0 last_beat=$SECONDS cols pi pct desc line
    if [[ $IS_TTY -eq 1 ]]; then printf '\e[?25l'; CURSOR_HIDDEN=1; fi

    while kill -0 "$BG_PID" 2>/dev/null; do
      elapsed=$(fmt_time $((SECONDS - start)))
      pi="$(progress_info)"
      pct="${pi%%|*}"; desc="${pi#*|}"

      if [[ $IS_TTY -eq 1 ]]; then
        cols=$(tput cols 2>/dev/null || echo 80)
        line="${SPINNER[frame % ${#SPINNER[@]}]} $msg [$elapsed]"
        if [[ "$pct" =~ ^[0-9]+$ ]]; then line+=" $(progress_bar "$pct")"; fi
        if [[ -n "$desc" ]]; then line+="  $desc"; fi
        printf '\r\e[K%s' "${line:0:$((cols - 1))}"
        frame=$((frame + 1))
        sleep 0.2
      else
        if (( SECONDS - last_beat >= HEARTBEAT_SECONDS )); then
          line="$(ts)        ... $msg, still working [$elapsed]"
          if [[ "$pct" =~ ^[0-9]+$ ]]; then line+=" ${pct}%"; fi
          if [[ -n "$desc" ]]; then line+=" - $desc"; fi
          echo "$line"
          last_beat=$SECONDS
        fi
        sleep 1
      fi
    done

    wait "$BG_PID" || rc=$?
    BG_PID=""
    clear_line
    if [[ $CURSOR_HIDDEN -eq 1 ]]; then printf '\e[?25h'; CURSOR_HIDDEN=0; fi
  fi

  elapsed=$(fmt_time $((SECONDS - start)))
  LAST_RC=$rc
  if [[ $rc -ne 0 ]]; then
    local reason="exit code $rc" errors
    [[ $rc -eq 124 ]] && reason="timed out"
    [[ $rc -eq 137 ]] && reason="killed, probably out of memory"
    # The error lines of this step (apt "E:" lines, dpkg errors, dnf/pacman/apk
    # "error:" lines), or its last lines
    errors="$(tail -n +"$((log_start + 1))" "$LOG_FILE" 2>/dev/null | tr '\r' '\n' | grep -v 'Reading database' \
      | grep -A1 -E '^(E:|W:)|^(Error|error|ERROR)[: ]|dpkg: (error|dependency problems)|[Ee]rrors were encountered|Sub-process .* returned an error|No space left|failed to write|cannot copy extracted data' \
      | grep -v '^--$' | awk '!seen[$0]++' | tail -n 16 || true)"
    [[ -n "$errors" ]] || errors="$(tail -n +"$((log_start + 1))" "$LOG_FILE" 2>/dev/null | tr '\r' '\n' \
      | grep -v -e 'Reading database' -e '^[[:space:]]*$' | tail -n 12 || true)"
    LAST_ERRORS="$errors"
    if [[ $quiet -eq 1 ]]; then
      detail "$msg: not completed yet ($reason), continuing."
      return 0
    fi
    if [[ $soft -eq 1 ]]; then
      warn "$msg: failed after $elapsed ($reason)."
    else
      clear_line
      echo "$(stamp) ${C_RED}[FAIL]${C_RESET}  $msg: failed after $elapsed ($reason)." >&2
    fi
    if [[ -n "$errors" ]]; then
      while IFS= read -r line; do echo "                              ${C_RED}|${C_RESET} $line" >&2; done <<<"$errors"
    fi
    if [[ $soft -eq 1 ]]; then
      STEP_TIMES+=("$(printf '%-34s %s' "$msg" "failed ($reason)")")
      SOFT_FAILS=$((SOFT_FAILS + 1))
      return 0
    fi
    die "Stopped. Full log: $LOG_FILE"
  fi
  ok "$msg: done ${C_DIM}($elapsed)${C_RESET}"
  STEP_TIMES+=("$(printf '%-34s %s' "$msg" "$elapsed")")
}

# --------------------------------------------------------------------------
# Arguments
# --------------------------------------------------------------------------
ASSUME_YES=0
VERBOSE=0
DO_UPGRADE=1
DO_OOKLA=1
ONLY=""
EXCLUDE=""
TIMEZONE=""
KEEP_TZ=0
DO_LIST=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -y|--yes)       ASSUME_YES=1 ;;
    -v|--verbose)   VERBOSE=1 ;;
    --skip-upgrade) DO_UPGRADE=0 ;;
    --no-ookla)     DO_OOKLA=0 ;;
    --only)         ONLY="${2:?--only needs a value}"; shift ;;
    --exclude)      EXCLUDE="${2:?--exclude needs a value}"; shift ;;
    --timezone)     TIMEZONE="${2:?--timezone needs a value}"; shift ;;
    --keep-timezone) KEEP_TZ=1 ;;
    --list)         DO_LIST=1 ;;
    -h|--help)      usage; exit 0 ;;
    *)              usage; die "Unknown option: $1" ;;
  esac
  shift
done

# --------------------------------------------------------------------------
# Time zone: all timestamps use the real local time zone
#   --timezone <tz>   use that zone
#   --timezone auto   detect it from the public IP address
#   --keep-timezone   keep the system zone
#   (default)         keep the system zone, or detect it when the system
#                     is still on UTC, as fresh templates and cloud images are
# --------------------------------------------------------------------------
current_timezone() {
  local tz=""
  if [[ -r /etc/timezone ]]; then tz="$(head -n 1 /etc/timezone)"; fi
  if [[ -z "$tz" && -L /etc/localtime ]]; then tz="$(readlink /etc/localtime | sed 's|.*/zoneinfo/||')"; fi
  echo "${tz:-UTC}"
}

detect_timezone() {
  local url tz
  for url in https://ipinfo.io/timezone https://ipapi.co/timezone; do
    if command -v curl >/dev/null 2>&1; then
      tz="$(curl -fsS --max-time 5 "$url" 2>/dev/null || true)"
    elif command -v wget >/dev/null 2>&1; then
      tz="$(wget -qO- -T 5 "$url" 2>/dev/null || true)"
    else
      return 1
    fi
    tz="$(echo "$tz" | tr -d '[:space:]')"
    if [[ "$tz" =~ ^[A-Za-z_]+(/[A-Za-z0-9_+-]+)+$ ]]; then echo "$tz"; return 0; fi
  done
  return 1
}

SYSTEM_TZ="$(current_timezone)"
TARGET_TZ="$SYSTEM_TZ"
TZ_SOURCE="system setting"
if [[ -n "$TIMEZONE" && "$TIMEZONE" != "auto" ]]; then
  TARGET_TZ="$TIMEZONE"; TZ_SOURCE="--timezone"
elif [[ $KEEP_TZ -eq 0 && ( "$TIMEZONE" == "auto" || "$SYSTEM_TZ" =~ ^(Etc/)?(UTC|UCT|Universal|Zulu|GMT)$ ) ]]; then
  if DETECTED_TZ="$(detect_timezone)"; then
    TARGET_TZ="$DETECTED_TZ"; TZ_SOURCE="detected from public IP"
  else
    TZ_SOURCE="system setting, detection failed"
  fi
fi
export TZ="$TARGET_TZ"

# --------------------------------------------------------------------------
# Environment: where the script runs (virtual machine, container, WSL or
# physical machine). It only changes the hints shown when something goes
# wrong (how to add memory or disk space): the installation is the same.
# --------------------------------------------------------------------------
detect_virt() {
  local v="" c=""
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    v="$(systemd-detect-virt 2>/dev/null || true)"
  fi
  if [[ -n "$v" ]]; then echo "$v"; return; fi
  # Without systemd (e.g. Docker images): look for the usual markers
  if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then echo wsl; return; fi
  if [[ -f /.dockerenv ]]; then echo docker; return; fi
  if [[ -f /run/.containerenv ]]; then echo podman; return; fi
  c="$(tr '\0' '\n' </proc/1/environ 2>/dev/null | sed -n 's/^container=//p' | head -n 1 || true)"
  if [[ -n "$c" ]]; then echo "$c"; return; fi
  if grep -qw hypervisor /proc/cpuinfo 2>/dev/null; then echo vm-other; return; fi
  echo unknown
}

VIRT="$(detect_virt)"
case "$VIRT" in
  lxc|lxc-libvirt)                 ENV_KIND=container; ENV_LABEL="LXC container (Proxmox VE, LXD, Incus or plain LXC)" ;;
  docker|podman|systemd-nspawn|openvz|rkt|proot|pouch|container-other)
                                   ENV_KIND=container; ENV_LABEL="$VIRT container" ;;
  wsl)                             ENV_KIND=wsl;       ENV_LABEL="Windows Subsystem for Linux (WSL)" ;;
  none)                            ENV_KIND=physical;  ENV_LABEL="physical machine (no virtualization detected)" ;;
  unknown)                         ENV_KIND=unknown;   ENV_LABEL="unknown environment" ;;
  *)                               ENV_KIND=vm;        ENV_LABEL="virtual machine ($VIRT)" ;;
esac

# Hints for the environment: hint_lines memory|disk|reboot
SWAPFILE_HINT="fallocate -l 1G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile"
hint_lines() {
  case "$1:$ENV_KIND:$VIRT" in
    memory:container:lxc*)
      detail "Proxmox VE host:  pct set <CTID> --memory 2048 --swap 1024   (no restart needed)"
      detail "LXD/Incus host:   incus config set <name> limits.memory 2GiB   (LXD: lxc config set ...)"
      detail "Plain LXC:        raise lxc.cgroup2.memory.max in the container config" ;;
    memory:container:*)
      detail "Recreate the container with more memory, e.g. docker run --memory 2g --memory-swap 3g ..."
      detail "(Docker Desktop: raise the memory limit in Settings > Resources)" ;;
    memory:vm:*)
      detail "Give the VM more RAM in the hypervisor settings (e.g. Proxmox VE: qm set <VMID> --memory 2048)"
      detail "or add 1 GB of swap inside the VM: $SWAPFILE_HINT" ;;
    memory:wsl:*)
      detail "On Windows, in %UserProfile%\\.wslconfig under [wsl2]: memory=4GB and swap=2GB, then: wsl --shutdown" ;;
    memory:*)
      detail "Add 1 GB of swap: $SWAPFILE_HINT" ;;

    disk:container:lxc*)
      detail "Proxmox VE host:  pct resize <CTID> rootfs +4G"
      detail "LXD/Incus host:   incus config device override <name> root size=16GiB"
      detail "                  (or 'device set' if the root disk is defined on the instance itself)" ;;
    disk:container:*)
      detail "Free space on the container host, e.g. with: docker system prune" ;;
    disk:vm:*)
      detail "Enlarge the virtual disk in the hypervisor (e.g. Proxmox VE: qm resize <VMID> scsi0 +4G),"
      detail "then grow partition and filesystem inside the VM, e.g.: growpart /dev/sda 1 && resize2fs /dev/sda1"
      detail "(check the names with lsblk; with LVM use lvextend -r -l +100%FREE on the logical volume)" ;;
    disk:wsl:*)
      detail "Free space on the Windows drive, or raise the WSL disk size: wsl --manage <distro> --resize <size>" ;;
    disk:*)
      detail "Free some space: ${PM_CLEAN_HINT:-clean the package cache}, journalctl --vacuum-size=100M, or remove unused files" ;;

    reboot:container:lxc*)
      detail "Proxmox VE host: pct reboot <CTID>  |  LXD/Incus host: incus restart <name>" ;;
    reboot:container:*)
      detail "From the host: docker restart <name> (or podman restart <name>)" ;;
  esac
  case "$1:$ENV_KIND:$VIRT" in
    memory:container:lxc*|disk:container:lxc*) detail "(replace <CTID> or <name> with this container's ID or name)" ;;
    memory:vm:*|disk:vm:*)                     detail "(replace <VMID> with this virtual machine's ID)" ;;
  esac
}

# Memory and swap in MB (inside LXC, lxcfs shows the container's own limits)
mem_mb()  { awk '/^MemTotal:/  {printf "%d", $2 / 1024}' /proc/meminfo; }
swap_mb() { awk '/^SwapTotal:/ {printf "%d", $2 / 1024}' /proc/meminfo; }

memory_help() {
  warn "RAM: $(mem_mb) MB, swap: $(swap_mb) MB. To add memory:"
  hint_lines memory
}

# A process killed by SIGKILL (exit code 137) while unpacking packages is almost
# always the out-of-memory killer. It also shows up in dpkg as
# "unexpected end of file or stream", because the decompressor is killed.
out_of_memory() { [[ $LAST_RC -eq 137 ]]; }

# --------------------------------------------------------------------------
# Pre-flight checks
# --------------------------------------------------------------------------
[[ -r /etc/os-release ]] || die "/etc/os-release not found."
# shellcheck disable=SC1091
. /etc/os-release

# Package manager, from the distribution ID (or the one it derives from)
PM=""
case " ${ID:-} ${ID_LIKE:-} " in
  *" debian "*|*" ubuntu "*)            PM=apt ;;
  *" fedora "*|*" rhel "*|*" centos "*) PM=dnf ;;
  *" arch "*|*" archlinux "*)           PM=pacman ;;
  *" alpine "*)                         PM=apk ;;
esac
[[ -n "$PM" ]] || die "Unsupported distribution: ${PRETTY_NAME:-${ID:-unknown}}. Supported: Debian, Ubuntu, Fedora, Arch Linux, Alpine Linux and their derivatives."
case "$PM" in
  apt)    PM_BIN=apt-get; PM_CLEAN_HINT="apt-get clean" ;;
  dnf)    PM_BIN=dnf;     PM_CLEAN_HINT="dnf clean all" ;;
  pacman) PM_BIN=pacman;  PM_CLEAN_HINT="pacman -Sc" ;;
  apk)    PM_BIN=apk;     PM_CLEAN_HINT="apk cache clean" ;;
esac
command -v "$PM_BIN" >/dev/null 2>&1 || die "$PM_BIN not found: ${PRETTY_NAME:-this system} is not supported."
set_groups "$PM"

if [[ $DO_LIST -eq 1 ]]; then
  echo "Package groups for ${PRETTY_NAME:-this system} ($PM):"
  list_groups
  exit 0
fi

[[ $EUID -eq 0 ]] || die "Run this script as root (e.g. with: sudo bash setup-sandbox.sh)."
case "${ID:-}:${VERSION_ID:-}" in
  debian:12|debian:13|ubuntu:22.04|ubuntu:24.04|ubuntu:26.04|fedora:44|fedora:45|arch:*|alpine:3.24|alpine:3.24.*|alpine:3.25|alpine:3.25.*) ;;
  *) warn "Supported: Debian 12/13, Ubuntu 22.04/24.04/26.04, Fedora 44/45, Arch Linux, Alpine 3.24/3.25 (found: ${PRETTY_NAME:-unknown}). Continuing anyway." ;;
esac
if [[ "$PM" == dnf && "${ID:-}" != fedora ]]; then
  warn "On RHEL-like systems many tools are only in EPEL: enable it first (e.g. dnf install epel-release)."
fi
# Arch Linux supports only full upgrades: installing packages after refreshing
# the package lists without upgrading ("partial upgrade") can break the system
if [[ "$PM" == pacman && $DO_UPGRADE -eq 0 ]]; then
  warn "--skip-upgrade is ignored on Arch Linux: partial upgrades are not supported, so the system is upgraded too."
  DO_UPGRADE=1
fi

# Large packages (e.g. libwireshark) can exhaust a small system while unpacking
MEM_TOTAL=$(( $(mem_mb) + $(swap_mb) ))
if (( MEM_TOTAL < 1024 )); then
  warn "Only $(mem_mb) MB of RAM and $(swap_mb) MB of swap: installing large packages may fail. 1 GB or more is recommended."
  hint_lines memory
fi

: >"$LOG_FILE" 2>/dev/null || LOG_FILE=/dev/null
STATUS_FILE="$(mktemp)"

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

INSTALL_OOKLA=0
if [[ $DO_OOKLA -eq 1 && " ${SELECTED[*]} " == *" bandwidth "* ]]; then INSTALL_OOKLA=1; fi

# Steps: lists, [upgrade], packages, [ookla], configuration, cleanup
TOTAL_STEPS=$((4 + DO_UPGRADE + INSTALL_OOKLA))
CURRENT_STEP=0
SCRIPT_START=$SECONDS

echo
echo "${C_BOLD}Linux Sandbox setup v$SCRIPT_VERSION${C_RESET}"
info "Started: $(date '+%A %Y-%m-%d %H:%M:%S %Z (UTC%z)')"
info "Time zone: $TARGET_TZ ($TZ_SOURCE)"
info "System:  ${PRETTY_NAME:-Linux} ($(uname -m), $PM)"
info "Runs on: $ENV_LABEL"
info "Groups:  ${SELECTED[*]}"
if [[ -n "${EXTRA_PACKAGES:-}" ]]; then info "Extra:   $EXTRA_PACKAGES"; fi
info "Upgrade: $([[ $DO_UPGRADE -eq 1 ]] && echo yes || echo no) | Ookla: $([[ $INSTALL_OOKLA -eq 1 ]] && echo yes || echo no) | Log: $LOG_FILE"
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
APT_LOCK=(-o DPkg::Lock::Timeout=300)   # wait up to 5 minutes if another apt is running
APT_OPTS=(-y -q -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold -o APT::Status-Fd=3 "${APT_LOCK[@]}")
DNF_OPTS=(-y --setopt=install_weak_deps=False)
PACMAN_OPTS=(--noconfirm --noprogressbar)
APK_OPTS=(--no-progress)

# --------------------------------------------------------------------------
# Package manager layer: the same operations for apt (Debian, Ubuntu),
# dnf (Fedora), pacman (Arch Linux) and apk (Alpine Linux).
#   pm_do refresh|upgrade|install <pkgs>|clean|autoremove
# --------------------------------------------------------------------------
pm_do() {
  local action="$1"; shift
  case "$PM:$action" in
    apt:refresh)       apt-get update -q -o APT::Status-Fd=3 "${APT_LOCK[@]}" ;;
    apt:upgrade)       apt-get full-upgrade "${APT_OPTS[@]}" ;;
    apt:install)       apt-get install "${APT_OPTS[@]}" --no-install-recommends "$@" ;;
    apt:clean)         apt-get clean ;;
    apt:autoremove)    apt-get autoremove "${APT_OPTS[@]}" ;;
    dnf:refresh)       dnf -y makecache ;;
    dnf:upgrade)       dnf "${DNF_OPTS[@]}" upgrade ;;
    dnf:install)       dnf "${DNF_OPTS[@]}" install "$@" ;;
    dnf:clean)         dnf clean packages ;;
    dnf:autoremove)    dnf -y autoremove ;;
    pacman:refresh)    pacman -Sy "${PACMAN_OPTS[@]}" ;;
    pacman:upgrade)    pacman -Su "${PACMAN_OPTS[@]}" ;;
    pacman:install)    pacman -S --needed "${PACMAN_OPTS[@]}" "$@" ;;
    pacman:clean)      pacman -Sc "${PACMAN_OPTS[@]}" ;;
    apk:refresh)       apk update ;;
    apk:upgrade)       apk upgrade "${APK_OPTS[@]}" ;;
    apk:install)       apk add "${APK_OPTS[@]}" "$@" ;;
    apk:clean)         apk cache clean ;;
    *:autoremove)      return 0 ;;   # pacman and apk: nothing to do
  esac
}

# Names, among the given packages, that can be installed (one per line)
pm_available() {
  local p
  case "$PM" in
    apt)
      apt-cache policy "$@" 2>/dev/null | awk '
        /^[^ ].*:$/   { name = substr($0, 1, length($0) - 1); sub(/:.*/, "", name) }
        /Candidate:/  { if ($2 != "(none)") print name }' || true ;;
    dnf)
      # By name first; then names that are only "provided" (e.g. wget, iotop)
      local found
      found="$( { dnf -q repoquery --qf '%{name}\n' "$@" 2>/dev/null; rpm -q --qf '%{NAME}\n' "$@" 2>/dev/null; } \
        | awk 'NF == 1' | sort -u || true)"
      for p in "$@"; do
        if grep -qxF "$p" <<<"$found"; then echo "$p"
        elif [[ -n "$(dnf -q repoquery --whatprovides "$p" 2>/dev/null || true)" ]]; then echo "$p"; fi
      done ;;
    pacman)
      { pacman -Slq 2>/dev/null; pacman -Qq 2>/dev/null; } | grep -xF -f <(printf '%s\n' "$@") | sort -u || true ;;
    apk)
      # "apk search -e" prints name-version-rN: strip the version
      { apk search -e "$@" 2>/dev/null | awk '{print $1}' | sed -E 's/-[0-9][^-]*-r[0-9]+$//'
        apk info -e "$@" 2>/dev/null; } | sort -u || true ;;
  esac
}

# How many of the given packages are not installed yet (dependencies excluded,
# except with apt, which counts them too)
pm_count_new() {
  local n=0 p
  case "$PM" in
    apt)
      n=$(apt-get -s install --no-install-recommends "$@" 2>/dev/null | grep -c '^Inst ' || true)
      # Also count packages present but not fully installed: dpkg state other
      # than "ii" (installed) or "un" (not installed, already counted above)
      n=$(( ${n:-0} + $(dpkg-query -W -f='${db:Status-Abbrev}\n' "$@" 2>/dev/null | grep -cvE '^(ii|un)' || true) )) ;;
    dnf)    for p in "$@"; do rpm -q --whatprovides "$p" >/dev/null 2>&1 || n=$((n + 1)); done ;;
    pacman) n=$(pacman -T "$@" 2>/dev/null | grep -c . || true) ;;
    apk)    for p in "$@"; do apk info -e "$p" >/dev/null 2>&1 || n=$((n + 1)); done ;;
  esac
  echo "${n:-0}"
}

# Free space on / in MB
free_mb() { df -Pm / | awk 'NR==2 {print $4}'; }

disk_full_help() {
  warn "Free space on /: $(free_mb) MB. To get more space:"
  hint_lines disk
}

# Space needed by an apt install/upgrade in MB (download + unpacked size),
# read from apt's own summary. Prints 0 if it cannot be determined.
# The other package managers check the space by themselves before installing.
apt_space_mb() {
  [[ "$PM" == apt ]] || { echo 0; return 0; }
  LC_ALL=C apt-get --assume-no -o APT::Get::Show-Upgraded=false "$@" 2>/dev/null | awk '
    function mb(v, u) { gsub(",", "", v); if (u ~ /^kB/) return v / 1024; if (u ~ /^GB/) return v * 1024; if (u ~ /^B/) return v / 1048576; return v }
    /^Need to get/            { total += mb($4, $5) }
    /^After this operation,/ && /used/ { total += mb($4, $5) }
    END { printf "%d", total + 0.5 }'
}

# Stops with a clear message if the operation needs more space than is free
check_space() {
  local what="$1"; shift
  local need free
  need=$(apt_space_mb "$@" || echo 0)
  free=$(free_mb)
  [[ "${need:-0}" -gt 0 ]] || return 0
  detail "Disk space: about $need MB needed, $free MB free"
  if (( need + 200 > free )); then
    disk_full_help
    die "Not enough disk space for $what: about $need MB needed (+200 MB margin), $free MB free."
  fi
}

# Runs a package manager step; if it fails, repairs the package database
# (apt) or clears the package cache (all), then retries once
pm_step() {
  local msg="$1"; shift
  run_step --soft "$msg" "$@"
  [[ $LAST_RC -eq 0 ]] && return 0
  if grep -qi 'No space left' <<<"$LAST_ERRORS"; then
    disk_full_help
    die "The disk is full. Free some space or enlarge the disk, then run the script again."
  fi
  if out_of_memory; then
    memory_help
    die "The system ran out of memory. Give it more memory, then run the script again: it will finish the interrupted installation."
  fi
  warn "Trying to repair the package system and retry..."
  # Damaged or truncated downloads ("unexpected end of file", hash or
  # checksum errors) are fixed by deleting the cached packages
  run_step --soft "Clearing the package cache" pm_do clean
  if [[ "$PM" == apt ]]; then
    run_step --quiet-fail "Configuring pending packages" dpkg --configure -a
    run_step --soft "Fixing broken dependencies" apt-get -f install "${APT_OPTS[@]}"
    if out_of_memory; then
      memory_help
      die "The system ran out of memory. Give it more memory, then run the script again: it will finish the interrupted installation."
    fi
  fi
  run_step "$msg (retry)" "$@"
}

# Package system health. apt: half-installed packages (dpkg --audit) or
# missing dependencies (apt-get check). The other package managers install
# each transaction as a whole, so there is nothing to check.
packages_healthy() {
  [[ "$PM" == apt ]] || return 0
  [[ -z "$(dpkg --audit 2>/dev/null)" ]] && apt-get check >/dev/null 2>&1
}

# --------------------------------------------------------------------------
# Distribution-specific preparation
# --------------------------------------------------------------------------
case "$PM" in
  pacman)
    # Fresh Arch containers and bootstrap images have no pacman keyring yet:
    # without it every package fails the signature check
    if [[ "$(pacman-key --list-keys 2>/dev/null | grep -c '^pub' || true)" -eq 0 ]]; then
      info "Initialising the pacman keyring..."
      run_step "Initialising the pacman keyring" pacman-key --init
      run_step "Loading the Arch Linux signing keys" pacman-key --populate archlinux
    fi ;;
  apk)
    # Most tools are in the "community" repository, often disabled in minimal installs
    if ! grep -qE '^[[:space:]]*[^#[:space:]].*/community/?[[:space:]]*$' /etc/apk/repositories 2>/dev/null; then
      warn "The Alpine 'community' repository is not enabled: most tools will be skipped."
      detail "Enable it by removing the '#' in front of the community line in /etc/apk/repositories"
    fi ;;
esac

# --------------------------------------------------------------------------
# 1. Package lists
# --------------------------------------------------------------------------
section "Updating package lists"
run_step "Updating package lists" pm_do refresh

if [[ "$PM" == pacman ]]; then
  # An outdated keyring rejects newer packages: update it first
  run_step --soft "Updating the Arch Linux keyring" pacman -S --needed "${PACMAN_OPTS[@]}" archlinux-keyring
fi

# Repair a package system left broken, e.g. by an interrupted or failed run
# (apt only). This runs after the update, because missing packages must be
# downloaded.
# Packages left in a broken state: half-installed, unpacked, half-configured
# or flagged "reinstall required" (dpkg status other than installed/config-files/not-installed)
broken_packages() {
  dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null \
    | awk '{ st = substr($1, 2, 1) } st !~ /[icn]/ || length($1) == 3 { print $2 }'
}

if ! packages_healthy; then
  warn "The package system has unfinished installations or missing dependencies, repairing it."
  # dpkg first (an interrupted dpkg blocks apt), then apt for missing dependencies
  run_step --quiet-fail "Configuring pending packages" dpkg --configure -a
  if ! packages_healthy; then
    pm_step "Repairing broken packages" apt-get -f install "${APT_OPTS[@]}"
  fi
  # Packages interrupted while unpacking can only be fixed by reinstalling them
  mapfile -t BROKEN < <(broken_packages)
  if [[ ${#BROKEN[@]} -gt 0 ]]; then
    detail "Damaged packages: ${BROKEN[*]}"
    pm_step "Reinstalling damaged packages" apt-get install --reinstall "${APT_OPTS[@]}" "${BROKEN[@]}"
  fi
  if packages_healthy; then
    ok "Package system repaired."
  else
    warn "The package system still reports problems, continuing anyway."
  fi
fi

# --------------------------------------------------------------------------
# 2. System upgrade
# --------------------------------------------------------------------------
if [[ $DO_UPGRADE -eq 1 ]]; then
  section "Upgrading the system"
  UPGRADABLE=-1   # unknown: the other package managers just run the upgrade
  if [[ "$PM" == apt ]]; then
    UPGRADABLE=$(apt-get -s full-upgrade 2>/dev/null | grep -c '^Inst ' || true)
  fi
  if [[ "${UPGRADABLE:-0}" -eq 0 ]]; then
    ok "System already up to date."
    STEP_TIMES+=("$(printf '%-34s %s' "System upgrade" "already up to date")")
  else
    if [[ "$UPGRADABLE" -gt 0 ]]; then detail "$UPGRADABLE packages to upgrade"; fi
    check_space "the upgrade" full-upgrade
    pm_step "Upgrading the system" pm_do upgrade
  fi
fi

# Answer interactive debconf questions in advance (apt only)
if [[ "$PM" == apt ]]; then
  debconf-set-selections <<'EOF' 2>/dev/null || true
iperf3 iperf3/start_daemon boolean false
wireshark-common wireshark-common/install-setuid boolean false
EOF
fi

# --------------------------------------------------------------------------
# 3. Packages
# --------------------------------------------------------------------------
section "Installing packages"

# Every package that can be installed, in as few package manager calls as possible
declare -A AVAILABLE=()
load_available() {
  local p
  while read -r p; do [[ -n "$p" ]] && AVAILABLE[$p]=1; done < <(pm_available "$@")
  # If the check itself did not work, let the package manager decide
  if [[ ${#AVAILABLE[@]} -eq 0 && $# -gt 0 ]]; then
    warn "Could not check which packages are available: trying to install all of them."
    for p in "$@"; do AVAILABLE[$p]=1; done
  fi
}
pkg_available() { [[ -n "${AVAILABLE[$1]+x}" ]]; }

TO_INSTALL=()
SKIPPED=()
check_group() {
  local name="$1"; shift
  local found=0 total=0 p
  for p in "$@"; do
    total=$((total + 1))
    if ! pkg_available "$p" && [[ -n "${RENAMED_PKGS[$p]:-}" ]]; then p="${RENAMED_PKGS[$p]}"; fi
    if pkg_available "$p"; then TO_INSTALL+=("$p"); found=$((found + 1)); else SKIPPED+=("$p"); fi
  done
  if (( found == total )); then
    detail "$(printf '%-10s %2d packages' "$name" "$total")"
  else
    detail "$(printf '%-10s %2d of %d packages available' "$name" "$found" "$total")"
  fi
}

info "Checking package availability..."
ALL_PKGS=()
for g in "${SELECTED[@]}"; do
  # shellcheck disable=SC2206
  ALL_PKGS+=(${GROUPS_PKGS[$g]})
done
# shellcheck disable=SC2206
ALL_PKGS+=(${EXTRA_PACKAGES:-})
load_available "${ALL_PKGS[@]}" "${RENAMED_PKGS[@]}"
for g in "${SELECTED[@]}"; do
  # shellcheck disable=SC2086
  check_group "$g" ${GROUPS_PKGS[$g]}
done
if [[ -n "${EXTRA_PACKAGES:-}" ]]; then
  # shellcheck disable=SC2086
  check_group "extra" $EXTRA_PACKAGES
fi
if [[ ${#SKIPPED[@]} -gt 0 ]]; then warn "Not available on this release, skipped: ${SKIPPED[*]}"; fi

NEW_PKGS=0
if [[ ${#TO_INSTALL[@]} -gt 0 ]]; then NEW_PKGS=$(pm_count_new "${TO_INSTALL[@]}"); fi
if [[ "${NEW_PKGS:-0}" -eq 0 ]]; then
  ok "All selected packages are already installed."
  STEP_TIMES+=("$(printf '%-34s %s' "Packages" "already installed")")
else
  if [[ "$PM" == apt ]]; then
    detail "$NEW_PKGS packages to install (dependencies included)"
  else
    detail "$NEW_PKGS packages to install (plus their dependencies)"
  fi
  check_space "the packages" install --no-install-recommends "${TO_INSTALL[@]}"
  pm_step "Installing packages" pm_do install "${TO_INSTALL[@]}"
fi

# --------------------------------------------------------------------------
# 4. Official Ookla Speedtest CLI, installed as 'speedtest-ookla' so it
#    does not clash with the distribution's 'speedtest-cli'
# --------------------------------------------------------------------------
if [[ $INSTALL_OOKLA -eq 1 ]]; then
  section "Installing Ookla Speedtest CLI"
  case "$(uname -m)" in
    x86_64)    OOKLA_ARCH="x86_64" ;;
    aarch64)   OOKLA_ARCH="aarch64" ;;
    armv7l)    OOKLA_ARCH="armhf" ;;
    i686|i386) OOKLA_ARCH="i386" ;;
    *)         OOKLA_ARCH="" ;;
  esac
  if [[ -z "$OOKLA_ARCH" ]]; then
    warn "Unsupported architecture $(uname -m), skipped."
  else
    OOKLA_TMP="$(mktemp -d)"
    # Try the versions in order: if one cannot be downloaded, verified or
    # unpacked (e.g. withdrawn, or not published for this architecture), use the next
    OOKLA_VERSION=""
    for v in "${OOKLA_VERSIONS[@]}"; do
      OOKLA_EXPECTED="${OOKLA_SHA256[$v:$OOKLA_ARCH]:-}"
      if [[ -z "$OOKLA_EXPECTED" ]]; then
        detail "Version $v: no known checksum for $OOKLA_ARCH, not used."
        continue
      fi
      OOKLA_URL="https://install.speedtest.net/app/cli/ookla-speedtest-${v}-linux-${OOKLA_ARCH}.tgz"
      detail "$OOKLA_URL"
      # Only the last version counts as a failed step: before it there is a fallback
      OOKLA_FAIL_MODE="--quiet-fail"
      if [[ "$v" == "${OOKLA_VERSIONS[-1]}" ]]; then OOKLA_FAIL_MODE="--soft"; fi
      rm -f "$OOKLA_TMP/ookla.tgz" "$OOKLA_TMP/speedtest"
      run_step "$OOKLA_FAIL_MODE" "Downloading Ookla Speedtest $v" \
        curl -fSL --retry 3 --connect-timeout 15 --max-time 300 "$OOKLA_URL" -o "$OOKLA_TMP/ookla.tgz"
      [[ $LAST_RC -eq 0 ]] || continue
      OOKLA_ACTUAL="$(sha256sum "$OOKLA_TMP/ookla.tgz" | cut -d' ' -f1)"
      if [[ "$OOKLA_ACTUAL" != "$OOKLA_EXPECTED" ]]; then
        warn "Ookla Speedtest $v: wrong checksum, the archive is discarded."
        detail "expected $OOKLA_EXPECTED"
        detail "found    $OOKLA_ACTUAL"
        SOFT_FAILS=$((SOFT_FAILS + 1))
        continue
      fi
      detail "Checksum verified (SHA-256)"
      if tar -xzf "$OOKLA_TMP/ookla.tgz" -C "$OOKLA_TMP" speedtest >>"$LOG_FILE" 2>&1; then
        OOKLA_VERSION="$v"
        break
      fi
    done
    if [[ -n "$OOKLA_VERSION" ]]; then
      # The binary goes in its own folder; 'speedtest-ookla' is a small wrapper
      # that sets HOME when it is missing (e.g. in a shell opened with
      # 'pct enter', 'lxc-attach' or a bare 'docker exec'): without HOME,
      # Ookla's CLI crashes with
      # "basic_string::_M_construct null not valid"
      install -d /usr/local/lib/speedtest-ookla
      install -m 0755 "$OOKLA_TMP/speedtest" /usr/local/lib/speedtest-ookla/speedtest
      cat >/usr/local/bin/speedtest-ookla <<'EOF'
#!/bin/sh
# Wrapper for the official Ookla Speedtest CLI (installed by setup-sandbox.sh).
# Ookla's CLI keeps its settings in ~/.config/ookla and crashes when HOME is
# not set (e.g. shells opened with 'pct enter' or 'lxc-attach'): set it from the
# user database.
if [ -z "${HOME:-}" ]; then
  HOME="$(getent passwd "$(id -u)" | cut -d: -f6)"
  [ -n "$HOME" ] || HOME=/root
  export HOME
fi
exec /usr/local/lib/speedtest-ookla/speedtest "$@"
EOF
      chmod 0755 /usr/local/bin/speedtest-ookla
      ok "Installed as 'speedtest-ookla' (v$OOKLA_VERSION)."
    else
      warn "Ookla Speedtest not installed ('speedtest-cli' from the distribution is still available)."
    fi
    rm -rf "$OOKLA_TMP"
  fi
fi

# --------------------------------------------------------------------------
# 5. Configuration
#    Every command that could hang has a time limit, so the script
#    always moves on.
# --------------------------------------------------------------------------
section "Configuring the system"

# Locale: make sure en_US.UTF-8 exists, keep any locale already configured
info "Checking locale en_US.UTF-8..."
# (the list is read into a variable first: "locale -a | grep -q" fails
#  under pipefail when grep exits early and locale gets SIGPIPE)
LOCALES="$(locale -a 2>/dev/null || true)"
if [[ "$PM" == apk ]]; then
  # musl libc has no locale files to generate: C.UTF-8 is built in
  ok "Alpine (musl libc): no locales to generate, UTF-8 works out of the box."
elif grep -qi '^en_US\.utf-\?8$' <<<"$LOCALES"; then
  ok "Locale en_US.UTF-8 already available."
elif [[ "$PM" == dnf ]]; then
  # Fedora ships locales as packages (glibc-langpack-*), part of the 'base' group
  warn "Locale en_US.UTF-8 not available. Install it with: dnf install glibc-langpack-en"
elif ! command -v locale-gen >/dev/null 2>&1; then
  warn "locale-gen not found, locale en_US.UTF-8 not generated."
elif [[ -f /etc/locale.gen ]] && grep -q '^# *en_US.UTF-8 UTF-8' /etc/locale.gen; then
  # Debian, Arch Linux (and recent Ubuntu): enable the line in /etc/locale.gen
  sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
  run_step --soft "Generating locale en_US.UTF-8" timeout 180 locale-gen
elif [[ -f /etc/locale.gen ]] && grep -q '^en_US.UTF-8 UTF-8' /etc/locale.gen; then
  run_step --soft "Generating locale en_US.UTF-8" timeout 180 locale-gen
else
  # Ubuntu without the line in /etc/locale.gen: locale-gen takes the name
  run_step --soft "Generating locale en_US.UTF-8" timeout 180 locale-gen en_US.UTF-8
fi

if [[ "$TARGET_TZ" == "$SYSTEM_TZ" ]]; then
  ok "Time zone: $SYSTEM_TZ (unchanged)."
elif [[ -f "/usr/share/zoneinfo/$TARGET_TZ" ]]; then
  ln -sf "/usr/share/zoneinfo/$TARGET_TZ" /etc/localtime
  # /etc/timezone is read by Debian, Ubuntu and Alpine; elsewhere only /etc/localtime counts
  if [[ "$PM" == apt || "$PM" == apk || -f /etc/timezone ]]; then echo "$TARGET_TZ" >/etc/timezone; fi
  ok "Time zone set to $TARGET_TZ ($TZ_SOURCE)."
else
  warn "Unknown time zone '$TARGET_TZ', system left on $SYSTEM_TZ."
fi

# vnStat: start collecting traffic statistics. --no-block queues the start
# without waiting for it, so a slow service never blocks the script.
#   systemd (Debian, Ubuntu, Fedora, Arch): vnstat.service
#   OpenRC (Alpine): /etc/init.d/vnstatd (from vnstat-openrc, installed
#   automatically when OpenRC is present)
if command -v vnstatd >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
  info "Enabling vnStat traffic monitoring..."
  run_step --soft "Enabling vnStat service" timeout 30 systemctl enable vnstat
  run_step --soft "Starting vnStat service" timeout 30 systemctl restart --no-block vnstat
elif command -v vnstatd >/dev/null 2>&1 && [[ -x /etc/init.d/vnstatd ]] && command -v rc-update >/dev/null 2>&1; then
  info "Enabling vnStat traffic monitoring..."
  run_step --soft "Enabling vnStat service" timeout 30 rc-update add vnstatd default
  if [[ -d /run/openrc ]]; then
    run_step --soft "Starting vnStat service" timeout 30 rc-service vnstatd restart
  fi
elif command -v vnstatd >/dev/null 2>&1; then
  detail "No service manager running: start vnStat by hand with 'vnstatd -d' if you need it."
fi

# HOME: shells opened from the host of a container ('pct enter', 'lxc-attach',
# some 'docker exec' or 'incus exec' setups) may start without HOME, which breaks
# programs that keep settings in the home folder (e.g. Ookla's CLI).
# Set it in every new shell, only when it is missing:
#   - /etc/profile.d/sandbox-home.sh  -> login shells
#   - a marked block in the system bashrc -> interactive bash shells
#     (/etc/bash.bashrc on Debian, Ubuntu, Arch; /etc/bashrc on Fedora;
#      /etc/bash/bashrc on Alpine)
info "Making sure every shell has HOME set..."
# shellcheck disable=SC2016  # kept literal: it is expanded later, in each new shell
HOME_SNIPPET='if [ -z "${HOME:-}" ]; then HOME="$(getent passwd "$(id -u)" | cut -d: -f6)"; [ -n "$HOME" ] || HOME=/root; export HOME; fi'
printf '%s\n%s\n' "# Set HOME when missing (e.g. 'pct enter', 'lxc-attach'). Added by setup-sandbox.sh" "$HOME_SNIPPET" \
  >/etc/profile.d/sandbox-home.sh
BASHRC=""
for f in /etc/bash.bashrc /etc/bashrc /etc/bash/bashrc; do
  if [[ -f "$f" ]]; then BASHRC="$f"; break; fi
done
if [[ -n "$BASHRC" ]]; then
  # Versions before 1.5.0 used the 'proxmox-lxc-sandbox' markers: replace that block
  sed -i '/^# >>> proxmox-lxc-sandbox: HOME >>>$/,/^# <<< proxmox-lxc-sandbox: HOME <<<$/d' "$BASHRC"
  if ! grep -q '^# >>> sandbox: HOME >>>$' "$BASHRC"; then
    printf '\n%s\n%s\n%s\n' "# >>> sandbox: HOME >>>" "$HOME_SNIPPET" "# <<< sandbox: HOME <<<" \
      >>"$BASHRC"
  fi
fi
ok "HOME is set automatically in new shells (takes effect in the next shell)."

info "Installing helper command 'sandbox-info'..."
cat >/usr/local/bin/sandbox-info <<'EOF'
#!/usr/bin/env bash
# Quick overview of this sandbox (VM, container or physical machine).
. /etc/os-release
virt="$(systemd-detect-virt 2>/dev/null || true)"
if [[ -z "$virt" ]]; then
  if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then virt=wsl
  elif [[ -f /.dockerenv ]]; then virt=docker
  elif [[ -f /run/.containerenv ]]; then virt=podman
  elif grep -qw hypervisor /proc/cpuinfo 2>/dev/null; then virt=vm
  else virt=unknown; fi
fi
case "$virt" in
  lxc|lxc-libvirt|docker|podman|systemd-nspawn|openvz) env="container ($virt)" ;;
  wsl)     env="WSL" ;;
  none)    env="physical machine" ;;
  unknown) env="unknown" ;;
  *)       env="virtual machine ($virt)" ;;
esac
dns="$(awk '/^nameserver/ {print $2}' /etc/resolv.conf 2>/dev/null | paste -sd ' ')"
# With systemd-resolved, resolv.conf only shows the local stub (127.0.0.53)
if [[ "$dns" == "127.0.0.53" ]] && command -v resolvectl >/dev/null 2>&1; then
  up="$(resolvectl dns 2>/dev/null | awk -F': ' 'NF > 1 && $2 != "" {print $2}' | tr ' ' '\n' | awk 'NF && !seen[$0]++' | paste -sd ' ')"
  [[ -n "$up" ]] && dns="$up (via systemd-resolved)"
fi
echo "Host:       $(hostname)"
echo "OS:         ${PRETTY_NAME}"
echo "Runs on:    $env"
echo "Kernel:     $(uname -r)"
echo "Uptime:     $(uptime -p 2>/dev/null || uptime)"
echo "CPU / RAM:  $(nproc) vCPU / $(free -h | awk '/Mem:/ {print $3 " used of " $2}')"
echo "Disk (/):   $(df -h / | awk 'NR==2 {print $3 " used of " $2 " (" $5 ")"}')"
echo "IPv4:       $(ip -4 -o addr show scope global 2>/dev/null | awk '{print $2 ": " $4}' | paste -sd ' ')"
echo "Gateway:    $(ip route show default 2>/dev/null | awk '{print $3; exit}')"
echo "DNS:        $dns"
echo
echo "Try: speedtest-menu | speedtest-find <city> | mtr 1.1.1.1 | iperf3 -c <server> | nmap -sn <subnet>"
EOF
chmod 0755 /usr/local/bin/sandbox-info
ok "Helper command 'sandbox-info' installed."

if [[ " ${SELECTED[*]} " == *" bandwidth "* ]]; then
  info "Installing helper command 'speedtest-find'..."
  cat >/usr/local/bin/speedtest-find <<'EOF'
#!/usr/bin/env bash
# Search Speedtest (Ookla) servers anywhere in the world, by city or provider.
# Uses the public server search of speedtest.net, the same one its website uses.
set -euo pipefail

API="https://www.speedtest.net/api/js/servers"
LIMIT=20
RAW=0

usage() {
  cat <<'EOF_USAGE'
Usage: speedtest-find [-n <max>] [--json] <search term>

Search Speedtest servers by city or provider name, worldwide.

  -n <max>   Maximum number of results (default 20, max 100)
  --json     Print the raw JSON answer

Examples:
  speedtest-find Frankfurt
  speedtest-find -n 50 Tokyo
  speedtest-find Vodafone

Then test against a server with:  speedtest-ookla -s <ID>
EOF_USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -n)        LIMIT="${2:?-n needs a number}"; shift ;;
    --json)    RAW=1 ;;
    -h|--help) usage; exit 0 ;;
    --)        shift; break ;;
    -*)        usage; exit 1 ;;
    *)         break ;;
  esac
  shift
done
QUERY="$*"
[[ -n "$QUERY" ]] || { usage; exit 1; }
for cmd in curl jq; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "speedtest-find needs '$cmd': install it with the package manager." >&2; exit 1; }
done

if ! answer="$(curl -fsS --max-time 20 -G "${SPEEDTEST_FIND_API:-$API}" \
      --data-urlencode "engine=js" --data-urlencode "search=$QUERY" --data-urlencode "limit=$LIMIT")"; then
  echo "Could not reach speedtest.net. Check the connection and try again." >&2
  exit 1
fi
# Remove a JSONP wrapper, if the answer has one
answer="$(sed -E 's/^[^[{]*\(//; s/\);?[[:space:]]*$//' <<<"$answer")"

if [[ $RAW -eq 1 ]]; then echo "$answer" | jq .; exit 0; fi

if ! count="$(echo "$answer" | jq 'length' 2>/dev/null)"; then
  echo "Unexpected answer from speedtest.net (try --json to see it)." >&2
  exit 1
fi
if [[ "$count" -eq 0 ]]; then
  echo "No servers found for '$QUERY'. Try a city name in English (e.g. Munich, Rome) or a provider name."
  exit 0
fi

printf '%-7s %-30s %-24s %-18s %s\n' "ID" "PROVIDER" "LOCATION" "COUNTRY" "HOST"
echo "$answer" | jq -r '.[] | [(.id|tostring), (.sponsor // ""), (.name // ""), (.country // ""), (.host // "")] | @tsv' |
  awk -F'\t' '{ printf "%-7s %-30.30s %-24.24s %-18.18s %s\n", $1, $2, $3, $4, $5 }'
echo
echo "$count server(s). Test one with: speedtest-ookla -s <ID>"
EOF
  chmod 0755 /usr/local/bin/speedtest-find
  ok "Helper command 'speedtest-find' installed."

  # Interactive speed test: menus to choose a city and a server, no typing.
  # Re-running the setup script updates it.
  info "Installing interactive speed test 'speedtest-menu'..."
  cat >/usr/local/bin/speedtest-menu <<'SPEEDTEST_MENU_EOF'
#!/usr/bin/env bash
# speedtest-menu - interactive Speedtest by Ookla: pick a city and a server
# from menus and run the test, like on the website, without typing commands.
# Installed by setup-sandbox.sh (Linux Sandbox).
#
#   speedtest-menu                 main menu
#   speedtest-menu --city Milan    servers of one city (used by speedtest-<city>)
#   speedtest-menu --list-cities   cities with a speedtest-<city> command
set -uo pipefail

OOKLA="${SPEEDTEST_OOKLA_BIN:-/usr/local/bin/speedtest-ookla}"
API="${SPEEDTEST_FIND_API:-https://www.speedtest.net/api/js/servers}"
[ -n "${HOME:-}" ] || { HOME="$(getent passwd "$(id -u)" | cut -d: -f6)"; HOME="${HOME:-/root}"; export HOME; }
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/speedtest-menu"
HISTORY="$DATA_DIR/history.csv"
ACCEPTED="$DATA_DIR/license-accepted"
TITLE="Speedtest by Ookla"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --------------------------------------------------------------------------
# Cities: "Label|search terms (comma separated)|country"
# Several terms cover local and English names (Rome/Roma); the country
# filters out homonyms (Rome, Georgia, USA).
# --------------------------------------------------------------------------
CITIES_ITALY=(
  "Milan|Milan|Italy" "Rome|Rome,Roma|Italy" "Turin|Turin,Torino|Italy"
  "Bologna|Bologna|Italy" "Florence|Florence,Firenze|Italy" "Naples|Naples,Napoli|Italy"
  "Venice|Venice,Venezia|Italy" "Genoa|Genoa,Genova|Italy" "Padua|Padua,Padova|Italy"
  "Verona|Verona|Italy" "Bari|Bari|Italy" "Palermo|Palermo|Italy"
  "Catania|Catania|Italy" "Cagliari|Cagliari|Italy"
)
CITIES_EUROPE=(
  "Frankfurt|Frankfurt|Germany" "Munich|Munich,München|Germany" "Berlin|Berlin|Germany"
  "Amsterdam|Amsterdam|Netherlands" "Paris|Paris|France" "London|London|United Kingdom"
  "Madrid|Madrid|Spain" "Barcelona|Barcelona|Spain" "Zurich|Zurich,Zürich|Switzerland"
  "Vienna|Vienna,Wien|Austria" "Brussels|Brussels,Bruxelles|Belgium" "Warsaw|Warsaw,Warszawa|Poland"
  "Prague|Prague,Praha|" "Stockholm|Stockholm|Sweden" "Lisbon|Lisbon,Lisboa|Portugal"
)
CITIES_AMERICAS=(
  "New York|New York|United States" "Los Angeles|Los Angeles|United States"
  "Chicago|Chicago|United States" "Miami|Miami|United States" "Toronto|Toronto|Canada"
  "Sao Paulo|Sao Paulo,São Paulo|Brazil" "Mexico City|Mexico City|Mexico"
)
CITIES_ASIA=(
  "Tokyo|Tokyo|Japan" "Singapore|Singapore|Singapore" "Hong Kong|Hong Kong|"
  "Mumbai|Mumbai|India" "Dubai|Dubai|" "Sydney|Sydney|Australia"
  "Johannesburg|Johannesburg|South Africa"
)

slug() { echo "$1" | tr '[:upper:]' '[:lower:]' | tr ' ' '-'; }

# --------------------------------------------------------------------------
# User interface: whiptail when available, numbered menus otherwise
# --------------------------------------------------------------------------
USE_WHIPTAIL=0
if [ "${SPEEDTEST_MENU_UI:-}" != "plain" ] && command -v whiptail >/dev/null 2>&1 && [ -t 0 ] && [ -t 1 ]; then
  USE_WHIPTAIL=1
fi

term_size() {
  ROWS=$(tput lines 2>/dev/null || echo 24); COLS=$(tput cols 2>/dev/null || echo 80)
  H=$((ROWS - 4)); W=$((COLS - 6)); ((H > 30)) && H=30; ((W > 100)) && W=100; ((H < 12)) && H=12
}

# ui_menu "text" tag1 desc1 tag2 desc2 ... -> prints the chosen tag; fails on cancel
ui_menu() {
  local text="$1"; shift
  if [ $USE_WHIPTAIL -eq 1 ]; then
    term_size
    whiptail --title "$TITLE" --menu "$text" "$H" "$W" $((H - 8)) "$@" 3>&1 1>&2 2>&3
    return
  fi
  local i=1 tags=() choice
  echo >&2; echo "== $text" >&2
  while [ $# -gt 0 ]; do
    if [ "${PLAIN_TAGS:-0}" -eq 1 ]; then printf '  %2d) %-14s %s\n' "$i" "$1" "$2" >&2; else printf '  %2d) %s\n' "$i" "$2" >&2; fi
    tags+=("$1"); shift 2; i=$((i + 1))
  done
  printf '   0) Back / exit\n> ' >&2
  read -r choice || return 1
  [[ "$choice" =~ ^[0-9]+$ ]] && ((choice >= 1 && choice <= ${#tags[@]})) || return 1
  echo "${tags[choice - 1]}"
}

ui_msg() {
  if [ $USE_WHIPTAIL -eq 1 ]; then term_size; whiptail --title "$TITLE" --msgbox "$1" "$H" "$W"; else echo; echo "$1"; fi
}

ui_yesno() {
  if [ $USE_WHIPTAIL -eq 1 ]; then term_size; whiptail --title "$TITLE" --yesno "$1" "$H" "$W"; return; fi
  local a; echo; echo "$1"; printf '[y/N] '; read -r a || return 1; [[ "$a" =~ ^[YysS]$ ]]
}

ui_input() {
  if [ $USE_WHIPTAIL -eq 1 ]; then term_size; whiptail --title "$TITLE" --inputbox "$1" 10 "$W" 3>&1 1>&2 2>&3; return; fi
  local a; echo >&2; printf '%s ' "$1" >&2; read -r a || return 1; echo "$a"
}

ui_textfile() {
  if [ $USE_WHIPTAIL -eq 1 ]; then term_size; whiptail --title "$1" --scrolltext --textbox "$2" "$H" "$W"; else echo; cat "$2"; fi
}

pause() { echo; printf 'Press Enter to go back to the menu... '; read -r _ || true; }

# --------------------------------------------------------------------------
# Servers from the public search of speedtest.net
# Prints "id<TAB>provider<TAB>city<TAB>country" lines, nearest first
# --------------------------------------------------------------------------
fetch_servers() {
  local terms="$1" country="$2" term all="$TMP/all.json" out
  : >"$all"
  IFS=',' read -r -a list <<<"$terms"
  [ ${#list[@]} -gt 0 ] || list=("")
  for term in "${list[@]}"; do
    out="$(curl -fsS --max-time 20 -G "$API" --data-urlencode "engine=js" \
            --data-urlencode "search=$term" --data-urlencode "limit=100" 2>/dev/null)" || continue
    sed -E 's/^[^[{]*\(//; s/\);?[[:space:]]*$//' <<<"$out" >>"$all"
  done
  [ -s "$all" ] || return 1
  # Merge, remove duplicates, keep the requested country (all of them if none matches)
  jq -rs --arg c "$country" '
      (add // []) | unique_by(.id) | sort_by(.distance | tonumber? // 0)
      | (if $c == "" then . else (map(select(.country == $c)) as $f | if ($f | length) > 0 then $f else . end) end)
      | .[] | [(.id | tostring), (.sponsor // "?"), (.name // "?"), (.country // "?")] | @tsv' "$all" 2>/dev/null
}

# --------------------------------------------------------------------------
# License and test run
# --------------------------------------------------------------------------
ensure_license() {
  [ -f "$ACCEPTED" ] && return 0
  if ui_yesno "Ookla requires you to accept its license and privacy policy before running a test:

  https://www.speedtest.net/about/eula
  https://www.speedtest.net/about/privacy

Do you accept them?"; then
    mkdir -p "$DATA_DIR" && date '+%F %T' >"$ACCEPTED"
    return 0
  fi
  ui_msg "Without accepting the license the test cannot run."
  return 1
}

# Reads the CLI's JSON lines and shows one live line per phase
show_progress() {
  local kind value pct last=""
  jq --unbuffered -rR 'fromjson? | select(type == "object")
      | (.type // "") as $t
      | if $t == "testStart" then "server\t\(.server.name // "?") - \(.server.location // "?") (id \(.server.id // "?"))\t-"
        elif $t == "ping" then "Ping\t\((.ping.latency // 0) * 100 | round / 100) ms\t\((.ping.progress // 0) * 100 | floor)"
        elif $t == "download" or $t == "upload" then
          "\(if $t == "download" then "Download" else "Upload" end)\t\((.[$t].bandwidth // 0) * 8 / 10000 | round / 100) Mbps\t\((.[$t].progress // 0) * 100 | floor)"
        else empty end' 2>/dev/null |
  { while IFS=$'\t' read -r kind value pct; do
      if [ "$kind" = server ]; then echo "Server:    $value"; continue; fi
      [ -n "$last" ] && [ "$last" != "$kind" ] && echo
      last="$kind"
      printf '\r\033[K%-10s %-16s %3s%%' "$kind:" "$value" "$pct"
    done
    [ -n "$last" ] && echo; }
  return 0
}

# run_test [server-id] [provider] [city]
run_test() {
  local id="${1:-}" provider="${2:-automatic}" city="${3:-}" args=() out="$TMP/result.jsonl" err="$TMP/errors.txt"
  ensure_license || return
  [ -x "$OOKLA" ] || command -v "$OOKLA" >/dev/null 2>&1 || { ui_msg "speedtest-ookla is not installed. Run setup-sandbox.sh again."; return; }
  # jsonl: one JSON object per line, progress events first and the result last
  args=(--accept-license --accept-gdpr --format=jsonl --progress=yes)
  [ -n "$id" ] && args+=(-s "$id")
  clear 2>/dev/null || true
  echo "=== Speedtest by Ookla - $provider${city:+ ($city)}${id:+ - server $id} ==="
  echo
  echo "Connecting..."
  "$OOKLA" "${args[@]}" 2>"$err" | tee "$out" | show_progress
  local rc=${PIPESTATUS[0]}

  # Summary from the "result" line; speeds are in bytes per second
  local ping="" down="" up="" loss="" url="" srv_id="" srv_name="" srv_city=""
  { read -r ping; read -r down; read -r up; read -r loss; read -r url
    read -r srv_id; read -r srv_name; read -r srv_city; } < <(jq -rR '
      def r2: . * 100 | round / 100 | tostring;
      def mbps: if type == "number" then (. * 8 / 1000000 | r2) + " Mbps" else "" end;
      fromjson? | select(type == "object" and .type == "result")
      | (if .ping.latency then (.ping.latency | r2) + " ms" else "" end),
        (.download.bandwidth | mbps), (.upload.bandwidth | mbps),
        (if .packetLoss == null then "" else (.packetLoss | r2) + "%" end),
        (.result.url // ""), (.server.id // "" | tostring),
        (.server.name // ""), (.server.location // "")' "$out" 2>/dev/null)
  # Automatic choice: show and save the server that was actually used
  if [ -z "$id" ] && [ -n "$srv_name" ]; then id="$srv_id"; provider="$srv_name"; city="$srv_city"; fi

  echo
  if [ "$rc" -eq 0 ] && [ -n "$down" ]; then
    echo "+------------------------------------------------+"
    printf '| %-14s %-31s |\n' "Download" "$down" "Upload" "$up" "Ping (idle)" "$ping" "Packet loss" "${loss:-n/a}"
    echo "+------------------------------------------------+"
    mkdir -p "$DATA_DIR"
    [ -f "$HISTORY" ] || echo "date,server_id,provider,city,ping,download,upload,packet_loss,result_url" >"$HISTORY"
    printf '"%s","%s","%s","%s","%s","%s","%s","%s","%s"\n' "$(date '+%F %T')" "${id:-auto}" "$provider" "$city" \
      "$ping" "$down" "$up" "${loss:-}" "${url:-}" >>"$HISTORY"
    echo "Saved to the history ($HISTORY)."
  else
    # Error messages: plain text, or JSON lines of type "log"
    cat "$err" "$out" 2>/dev/null | jq -rR '. as $l | (try fromjson catch $l)
      | if type == "object" then (select(.type == "log") | .message // empty) else tostring end' 2>/dev/null |
      grep -v '^[[:space:]]*$' | tail -n 3
    echo "The test did not complete (exit code $rc). Try another server."
  fi
  pause
}

# --------------------------------------------------------------------------
# Menus
# --------------------------------------------------------------------------
# servers_menu "Label" "terms" "country"
servers_menu() {
  local label="$1" terms="$2" country="$3" lines=() items=() choice line id prov city ctry
  [ $USE_WHIPTAIL -eq 1 ] && { term_size; whiptail --title "$TITLE" --infobox "Looking for servers in $label..." 7 50; }
  mapfile -t lines < <(fetch_servers "$terms" "$country")
  if [ ${#lines[@]} -eq 0 ]; then
    ui_msg "No servers found for $label, or speedtest.net could not be reached."
    return
  fi
  for line in "${lines[@]}"; do
    IFS=$'\t' read -r id prov city ctry <<<"$line"
    items+=("$id" "$(printf '%-30.30s %s, %s' "$prov" "$city" "$ctry")")
  done
  while true; do
    choice="$(PLAIN_TAGS=1 ui_menu "$label: ${#lines[@]} servers. Choose one and press Enter (Esc = back)." "${items[@]}")" || return
    for line in "${lines[@]}"; do
      IFS=$'\t' read -r id prov city ctry <<<"$line"
      [ "$id" = "$choice" ] && { run_test "$id" "$prov" "$city"; break; }
    done
  done
}

cities_menu() {
  local region="$1"; shift
  local entries=("$@") items=() e label terms country choice
  for e in "${entries[@]}"; do IFS='|' read -r label terms country <<<"$e"; items+=("$label" "${country:-}"); done
  while true; do
    choice="$(PLAIN_TAGS=1 ui_menu "$region: choose a city" "${items[@]}")" || return
    for e in "${entries[@]}"; do
      IFS='|' read -r label terms country <<<"$e"
      [ "$label" = "$choice" ] && { servers_menu "$label" "$terms" "$country"; break; }
    done
  done
}

history_screen() {
  if [ ! -s "$HISTORY" ]; then ui_msg "No results yet: run a test first."; return; fi
  { echo "Last 30 results (full file: $HISTORY)"; echo
    printf '%-19s  %-22s  %-13s  %-13s  %s\n' "DATE" "SERVER" "DOWNLOAD" "UPLOAD" "PING"
    grep -v '^date,' "$HISTORY" | tail -n 30 | tac | awk -F'","' '{
        for (i = 1; i <= NF; i++) gsub(/"/, "", $i)
        printf "%-19s  %-22.22s  %-13s  %-13s  %s\n", $1, $3, $6, $7, $5 }'
  } >"$TMP/history.txt"
  ui_textfile "Results history" "$TMP/history.txt"
}

help_screen() {
  cat >"$TMP/help.txt" <<'EOF'
WHICH SERVER SHOULD I CHOOSE?

- Your own provider's server, in your city or the nearest one:
  shows whether you get the speed you pay for. This is the test your
  provider's support will ask for.

- Another provider's server, in the same city:
  shows how well your provider is connected to the rest of the internet,
  closer to everyday use.

- A server in a big European hub (Milan, Frankfurt, Amsterdam, Paris, London):
  shows international performance. Latency grows with distance.

- A server on another continent (New York, Tokyo...):
  useful to check long-distance routes; lower speeds there are normal.

TIPS
- Run at least three tests, at different times of day, and compare.
- Avoid using the network for other things during the test.
- A VM or container measures the whole path: host, virtual switch or bridge and router included.
  For the raw speed of your local network, use iperf3 instead.
- Every result is saved in the history (main menu).
EOF
  ui_textfile "Which server should I choose?" "$TMP/help.txt"
}

main_menu() {
  local choice q
  while true; do
    choice="$(ui_menu "Choose a test. Arrows to move, Enter to confirm, Esc to exit." \
      quick   "Quick test - best server chosen automatically" \
      nearby  "Nearby servers - pick one from the list" \
      italy   "Italy - choose a city" \
      europe  "Europe - choose a city" \
      americas "Americas - choose a city" \
      asia    "Asia, Oceania, Africa - choose a city" \
      search  "Search a city or provider (type its name)" \
      history "Results history" \
      help    "Which server should I choose?" \
      exit    "Exit")" || break
    case "$choice" in
      quick)    run_test ;;
      nearby)   servers_menu "Nearby servers" "" "" ;;
      italy)    cities_menu "Italy" "${CITIES_ITALY[@]}" ;;
      europe)   cities_menu "Europe" "${CITIES_EUROPE[@]}" ;;
      americas) cities_menu "Americas" "${CITIES_AMERICAS[@]}" ;;
      asia)     cities_menu "Asia, Oceania, Africa" "${CITIES_ASIA[@]}" ;;
      search)   q="$(ui_input "City or provider name (e.g. Munich, Vodafone):")" && [ -n "$q" ] && servers_menu "$q" "$q" "" ;;
      history)  history_screen ;;
      help)     help_screen ;;
      exit)     break ;;
    esac
  done
  clear 2>/dev/null || true
}

# --------------------------------------------------------------------------
need_tools() {
  local t
  for t in curl jq; do
    command -v "$t" >/dev/null 2>&1 || { echo "speedtest-menu needs $t: install it with the package manager." >&2; exit 1; }
  done
}

case "${1:-}" in
  --list-cities)
    for e in "${CITIES_ITALY[@]}" "${CITIES_EUROPE[@]}" "${CITIES_AMERICAS[@]}" "${CITIES_ASIA[@]}"; do
      IFS='|' read -r label _ _ <<<"$e"; echo "$(slug "$label")|$label"
    done ;;
  --city)
    target="${2:?--city needs a city name}"
    need_tools
    for e in "${CITIES_ITALY[@]}" "${CITIES_EUROPE[@]}" "${CITIES_AMERICAS[@]}" "${CITIES_ASIA[@]}"; do
      IFS='|' read -r label terms country <<<"$e"
      if [ "$(slug "$label")" = "$(slug "$target")" ]; then servers_menu "$label" "$terms" "$country"; clear 2>/dev/null || true; exit 0; fi
    done
    servers_menu "$target" "$target" ""; clear 2>/dev/null || true ;;
  -h|--help)
    sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' ;;
  *)
    need_tools
    main_menu ;;
esac
SPEEDTEST_MENU_EOF
  chmod 0755 /usr/local/bin/speedtest-menu

  # One command per city (speedtest-milan, speedtest-rome...), generated from
  # the city list of speedtest-menu. Old ones are removed first, so cities
  # dropped from the list disappear on the next run.
  LAUNCHER_MARK="# speedtest-menu city launcher (setup-sandbox.sh)"
  for f in /usr/local/bin/speedtest-*; do
    [[ -f "$f" ]] && grep -qF "$LAUNCHER_MARK" "$f" 2>/dev/null && rm -f "$f"
  done
  CITY_COUNT=0
  while IFS='|' read -r city_slug city_label; do
    [[ -n "$city_slug" ]] || continue
    printf '#!/bin/sh\n%s\n# Speed test against the servers of %s\nexec /usr/local/bin/speedtest-menu --city "%s"\n' \
      "$LAUNCHER_MARK" "$city_label" "$city_label" >"/usr/local/bin/speedtest-$city_slug"
    chmod 0755 "/usr/local/bin/speedtest-$city_slug"
    CITY_COUNT=$((CITY_COUNT + 1))
  done < <(/usr/local/bin/speedtest-menu --list-cities)
  ok "Interactive speed test installed: 'speedtest-menu' and $CITY_COUNT city commands (e.g. speedtest-milan)."
fi

# --------------------------------------------------------------------------
# 6. Cleanup and summary
# --------------------------------------------------------------------------
section "Cleaning up"
# ('timeout' runs programs, not shell functions: the commands are spelled out)
case "$PM" in
  apt)
    run_step --soft "Removing unused packages" timeout 600 apt-get autoremove "${APT_OPTS[@]}"
    run_step --soft "Cleaning package cache" timeout 120 apt-get clean ;;
  dnf)
    run_step --soft "Removing unused packages" timeout 600 dnf -y autoremove
    run_step --soft "Cleaning package cache" timeout 120 dnf clean packages ;;
  pacman)
    # Keeps the installed versions in the cache, removes the older ones
    run_step --soft "Cleaning package cache" timeout 120 pacman -Sc "${PACMAN_OPTS[@]}" ;;
  apk) ;;   # apk keeps no cache unless one is configured: nothing to clean
esac

if ! packages_healthy; then
  warn "The package system still reports problems. Try: apt-get -f install && dpkg --configure -a"
  SOFT_FAILS=$((SOFT_FAILS + 1))
fi

echo
if [[ $SOFT_FAILS -eq 0 ]]; then
  echo "$(stamp) ${C_BOLD}${C_GREEN}Sandbox ready!${C_RESET} Total time: $(fmt_time $((SECONDS - SCRIPT_START)))"
else
  echo "$(stamp) ${C_BOLD}${C_YELLOW}Sandbox ready, with warnings${C_RESET} ($SOFT_FAILS, see above). Total time: $(fmt_time $((SECONDS - SCRIPT_START)))"
fi
log "DONE  total $(fmt_time $((SECONDS - SCRIPT_START)))"
for t in "${STEP_TIMES[@]}"; do detail "$t"; done
echo
info "Finished: $(date '+%A %Y-%m-%d %H:%M:%S %Z (UTC%z)')"
info "Run 'sandbox-info' for an overview of the system."
info "Tools guide: https://github.com/KonjikiNoYami1991/Sandbox/blob/main/docs/TOOLS.md"
info "Full log: $LOG_FILE"
# A reboot is needed when apt says so, or when the running kernel's modules
# were removed by the upgrade (Arch, Alpine). Containers and WSL use the
# host's kernel, so only the apt flag counts there.
NEED_REBOOT=0
if [[ -f /var/run/reboot-required ]]; then NEED_REBOOT=1; fi
if [[ "$ENV_KIND" == vm || "$ENV_KIND" == physical ]] && [[ -d /lib/modules && ! -d "/lib/modules/$(uname -r)" ]]; then
  NEED_REBOOT=1
fi
if [[ $NEED_REBOOT -eq 1 ]]; then
  if [[ "$ENV_KIND" == "container" ]]; then
    warn "A restart of the container is recommended."
    hint_lines reboot
  else
    warn "A reboot is recommended: run 'reboot'."
  fi
fi
