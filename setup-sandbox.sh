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

SCRIPT_VERSION="1.9.0"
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
echo "Try: sandbox-menu (guided programs) | speedtest-menu | speedtest-find <city> | mtr 1.1.1.1 | iperf3 -c <server> | nmap -sn <subnet>"
EOF
chmod 0755 /usr/local/bin/sandbox-info
ok "Helper command 'sandbox-info' installed."

# Guided programs: one script, started under several names. Each program does
# a common job with the tools of the sandbox, shows every command it runs and
# explains the result, in English or Italian. Re-running the setup updates it.
info "Installing the guided programs ('sandbox-menu')..."
cat >/usr/local/bin/sandbox-menu <<'SANDBOX_MENU_EOF'
#!/usr/bin/env bash
# sandbox-menu - guided programs for the tools of this sandbox.
# Each one does a common job step by step: it says in plain words what it is
# about to check, shows the exact command it runs, and explains the result.
# Installed by setup-sandbox.sh (Linux Sandbox).
#
#   sandbox-menu                 menu with all the guided programs
#   sandbox-internet             is the internet connection healthy?
#   sandbox-host <host> [port]   why can't I reach this host or service?
#   sandbox-dns [name]           does name resolution work, and how fast?
#   sandbox-web [url]            does a website answer? timings and certificate
#   sandbox-lan                  which devices are on my network?
#   sandbox-nas [host] [folder]  is the NAS reachable, and how fast is it?
#   sandbox-disk [folder]        disks, their health and their speed
#   sandbox-traffic              who is using the network?
#
# Options (before the arguments):
#   -y, --yes        do not ask before the longer or heavier steps
#   -n, --dry-run    show the commands without running them
#   --lang en|it     language (default: saved choice, then the system's)
set -uo pipefail

[ -n "${HOME:-}" ] || { HOME="$(getent passwd "$(id -u)" | cut -d: -f6)"; HOME="${HOME:-/root}"; export HOME; }
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/sandbox-menu"
GUIDE="https://github.com/KonjikiNoYami1991/Sandbox/blob/main/docs/TOOLS.md"

# --------------------------------------------------------------------------
# Language: t "English" "Italiano"
# --------------------------------------------------------------------------
UI_LANG="${SANDBOX_LANG:-}"
[ -n "$UI_LANG" ] || UI_LANG="$(cat "$CONF_DIR/lang" 2>/dev/null || true)"
[ -n "$UI_LANG" ] || UI_LANG="${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}"
set_lang() { case "$1" in it*|IT*) UI_LANG=it ;; *) UI_LANG=en ;; esac; }
set_lang "$UI_LANG"
t() { if [ "$UI_LANG" = it ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }

# --------------------------------------------------------------------------
# Output
# --------------------------------------------------------------------------
if [ -t 1 ]; then
  B=$'\e[1m'; D=$'\e[2m'; R=$'\e[31m'; G=$'\e[32m'; Y=$'\e[33m'; C=$'\e[36m'; N=$'\e[0m'
else
  B=""; D=""; R=""; G=""; Y=""; C=""; N=""
fi
ASSUME_YES=0
DRY_RUN=0
STEP=0
USED=()        # commands that were run, for the final recap
FINDINGS=()    # verdicts, for the final recap
OUT=""         # output of the last command
RC=0           # exit code of the last command

title()   { echo; echo "${B}${C}=== $* ===${N}"; }
step()    { STEP=$((STEP + 1)); echo; echo "${B}[$STEP] $*${N}"; }
say()     { echo "    $*"; }
good()    { echo "    ${G}[ OK ]${N} $*"; FINDINGS+=("[ OK ] $*"); }
warn()    { echo "    ${Y}[ !! ]${N} $*"; FINDINGS+=("[ !! ] $*"); }
bad()     { echo "    ${R}[FAIL]${N} $*"; FINDINGS+=("[FAIL] $*"); }
hint()    { echo "    ${D}-> $*${N}"; }

# have <command> [group]: is the tool installed? Says how to get it if not
have() {
  command -v "$1" >/dev/null 2>&1 && return 0
  [ "$DRY_RUN" -eq 1 ] && return 0   # a dry run only shows the commands
  say "${Y}$(t "'$1' is not installed" "'$1' non è installato")${N}${2:+ $(t "(group '$2' of setup-sandbox.sh)" "(gruppo '$2' di setup-sandbox.sh)")}"
  return 1
}

# show_cmd <command...>: the command as you would type it (quotes only where needed)
show_cmd() {
  local a out=""
  for a in "$@"; do
    if [[ "$a" =~ ^[A-Za-z0-9_./:=@%+,-]+$ ]]; then out+="$a "
    else out+="'${a//\'/\'\\\'\'}' "; fi
  done
  printf '%s' "${out% }"
}

# run <command...>: show the command, run it, keep output and exit code.
# The output is shown indented. With --dry-run nothing is run.
run() {
  local shown
  shown="$(show_cmd "$@")"
  echo "    ${D}\$${N} ${B}$shown${N}"
  USED+=("$shown")
  OUT=""; RC=0
  if [ "$DRY_RUN" -eq 1 ]; then echo "      ${D}$(t "(dry run: not executed)" "(prova a vuoto: non eseguito)")${N}"; return 0; fi
  OUT="$("$@" 2>&1)" || RC=$?
  local line
  [ -z "$OUT" ] || while IFS= read -r line; do echo "      $line"; done <<<"$OUT"
  return 0
}

# run_live <command...>: same, for interactive or long programs (no capture)
run_live() {
  local shown
  shown="$(show_cmd "$@")"
  echo "    ${D}\$${N} ${B}$shown${N}"
  USED+=("$shown")
  RC=0
  [ "$DRY_RUN" -eq 1 ] && { echo "      ${D}$(t "(dry run: not executed)" "(prova a vuoto: non eseguito)")${N}"; return 0; }
  "$@" || RC=$?
  return 0
}

# ask "question" [default] -> answer on stdout
ask() {
  local a=""
  if [ "$ASSUME_YES" -eq 1 ] || [ -z "${SANDBOX_MENU_STDIN:-}" ]; then echo "${2:-}"; return 0; fi
  printf '    %s%s: ' "$1" "${2:+ [$2]}" >&2
  read -r a || a=""
  echo "${a:-${2:-}}"
}

# confirm "question" -> yes by default with -y
confirm() {
  local a=""
  [ "$ASSUME_YES" -eq 1 ] && return 0
  [ -n "${SANDBOX_MENU_STDIN:-}" ] || return 1
  printf '    %s %s ' "$1" "$(t "[y/N]" "[s/N]")" >&2
  read -r a || a=""
  [[ "$a" =~ ^[YySs]$ ]]
}

recap() {
  local f c
  echo
  echo "${B}$(t "Summary" "Riepilogo")${N}"
  if [ ${#FINDINGS[@]} -eq 0 ]; then say "$(t "Nothing to report." "Niente da segnalare.")"; fi
  for f in "${FINDINGS[@]}"; do
    case "$f" in "[ OK ]"*) c="$G" ;; "[ !! ]"*) c="$Y" ;; *) c="$R" ;; esac
    echo "    ${c}${f:0:6}${N}${f:6}"
  done
  if [ ${#USED[@]} -gt 0 ]; then
    echo
    echo "${B}$(t "Commands used (you can run them again by hand)" "Comandi usati (puoi rilanciarli a mano)")${N}"
    for c in "${USED[@]}"; do echo "    $c"; done
    echo "    ${D}$(t "More in the tools guide:" "Altro nella guida agli strumenti:") $(t "$GUIDE" "${GUIDE%.md}.it.md")${N}"
  fi
}

# --------------------------------------------------------------------------
# Small helpers on the network
# --------------------------------------------------------------------------
default_gw()    { ip route show default 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "via") {print $(i + 1); exit}}'; }
default_dev()   { ip route show default 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") {print $(i + 1); exit}}'; }
# "192.168.1.5/24" of the interface of the default route
local_cidr()    { ip -4 -o addr show dev "$1" scope global 2>/dev/null | awk '{print $4; exit}'; }
ping_loss()     { grep -oE '[0-9.]+% packet loss' <<<"$1" | head -n 1 | sed 's/%.*//'; }
ping_avg()      { awk -F'/' '/min\/avg\/max/ {print $5; exit}' <<<"$1"; }
is_int()        { [[ "$1" =~ ^[0-9]+$ ]]; }
# float_gt A B: is A greater than B?
float_gt()      { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 > b + 0) }'; }

# check_ping <target> <label> <slow-ms> [soft]: ping 5 times and judge.
# Returns 0 if it answers. With "soft", no answer is only noted, not counted
# as a failure: the caller decides, since many networks and hosts block ping.
check_ping() {
  local target="$1" label="$2" slow="$3" soft="${4:-}" loss avg
  have ping network || return 2
  run ping -c 5 -W 2 "$target"
  [ "$DRY_RUN" -eq 1 ] && return 0
  if grep -qiE 'not permitted|permission denied' <<<"$OUT"; then
    warn "$(t "ping is not allowed here (a container without the NET_RAW capability): this check is skipped." "qui ping non è permesso (container senza la capability NET_RAW): controllo saltato.")"
    return 2
  fi
  loss="$(ping_loss "$OUT")"; avg="$(ping_avg "$OUT")"
  if [ -z "$loss" ] || float_gt "$loss" 99; then
    if [ -n "$soft" ]; then say "${Y}$label: $(t "no answer to ping" "nessuna risposta al ping").${N}"
    else bad "$label: $(t "no answer" "nessuna risposta")."; fi
    return 1
  fi
  if float_gt "$loss" 0; then
    warn "$label: $(t "answers, but $loss% of the packets are lost" "risponde, ma il $loss% dei pacchetti va perso") (${avg:-?} ms)."
  elif [ -n "$avg" ] && float_gt "$avg" "$slow"; then
    warn "$label: $(t "answers, but slowly" "risponde, ma lentamente") ($avg ms, $(t "expected under" "attesi meno di") $slow ms)."
  else
    good "$label: $(t "answers, no loss" "risponde, nessuna perdita") (${avg:-?} ms)."
  fi
  return 0
}

# check_port <host> <port>: sets PORT_STATE to open|refused|filtered
PORT_STATE=""
check_port() {
  PORT_STATE=""
  have nc network || return 2
  run nc -z -v -w 3 "$1" "$2"
  [ "$DRY_RUN" -eq 1 ] && return 0
  if [ "$RC" -eq 0 ]; then PORT_STATE=open
  elif grep -qi refused <<<"$OUT"; then PORT_STATE=refused
  else PORT_STATE=filtered; fi
}

# --------------------------------------------------------------------------
# sandbox-internet
# --------------------------------------------------------------------------
do_internet() {
  title "$(t "Is the internet connection healthy?" "La connessione a internet è sana?")"
  say "$(t "Five checks, from the nearest thing (your router) to the farthest (a website)." "Cinque controlli, dalla cosa più vicina (il tuo router) alla più lontana (un sito web).")"
  say "$(t "The first one that fails tells you where the problem is." "Il primo che fallisce ti dice dov'è il problema.")"
  local gw dev lan_ok=0 net_ok=0 dns_ok=0 answer loss
  have ip network || return 1

  step "$(t "Which way out do I use? (default route)" "Da dove esco? (rotta predefinita)")"
  say "$(t "The default route says to which device (the gateway, usually your router) the traffic for the internet is sent." "La rotta predefinita dice a quale dispositivo (il gateway, di solito il tuo router) viene mandato il traffico per internet.")"
  run ip route show default
  gw="$(default_gw)"; dev="$(default_dev)"
  if [ "$DRY_RUN" -eq 1 ]; then gw="${gw:-192.168.1.1}"
  elif [ -z "$gw" ]; then
    bad "$(t "There is no default route: this system does not know how to reach the internet." "Non c'è una rotta predefinita: questo sistema non sa come raggiungere internet.")"
    hint "$(t "Check the network configuration (address, gateway) of this VM or container." "Controlla la configurazione di rete (indirizzo, gateway) di questa VM o container.")"
    recap; return 1
  else
    good "$(t "Gateway" "Gateway") $gw $(t "through the interface" "attraverso l'interfaccia") ${dev:-?}."
  fi

  step "$(t "Does the gateway answer? (local network)" "Il gateway risponde? (rete locale)")"
  say "$(t "ping sends 5 small packets and measures how long the answers take. On a local network: under 5 ms, no loss." "ping manda 5 piccoli pacchetti e misura quanto ci mettono le risposte. In rete locale: sotto i 5 ms, nessuna perdita.")"
  check_ping "$gw" "$(t "Gateway" "Gateway") $gw" 20 soft; case $? in 0) lan_ok=1 ;; 2) lan_ok=2 ;; esac
  [ "$lan_ok" -eq 0 ] && hint "$(t "Some routers ignore ping on purpose: the next step tells whether it matters." "Alcuni router ignorano il ping di proposito: il prossimo passo dice se conta.")"

  step "$(t "Does the internet answer? (by address, without DNS)" "Internet risponde? (per indirizzo, senza DNS)")"
  say "$(t "1.1.1.1 is a public server that is always on. Reaching it by number shows whether the line works, leaving names aside." "1.1.1.1 è un server pubblico sempre acceso. Raggiungerlo per numero mostra se la linea funziona, lasciando da parte i nomi.")"
  check_ping 1.1.1.1 "Internet (1.1.1.1)" 80 soft; case $? in 0) net_ok=1 ;; 2) net_ok=2 ;; esac
  if [ "$net_ok" -ne 1 ] && [ "$DRY_RUN" -eq 0 ] && command -v nc >/dev/null 2>&1; then
    say "$(t "Some networks block ping. Let's try a real connection to the same server (port 443, the one of websites)." "Alcune reti bloccano il ping. Proviamo una connessione vera allo stesso server (porta 443, quella dei siti web).")"
    check_port 1.1.1.1 443
    if [ "$PORT_STATE" = open ]; then
      good "$(t "Internet is reachable (this network blocks ping, but connections work)." "Internet è raggiungibile (questa rete blocca il ping, ma le connessioni funzionano).")"; net_ok=3
    elif [ "$net_ok" -eq 0 ]; then
      bad "Internet (1.1.1.1): $(t "no answer" "nessuna risposta")."
    fi
  elif [ "$net_ok" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    bad "Internet (1.1.1.1): $(t "no answer" "nessuna risposta")."
  fi
  if [ "$lan_ok" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    if [ "$net_ok" -eq 1 ] || [ "$net_ok" -eq 3 ]; then say "$(t "The gateway ignores ping but lets the traffic through: no problem there." "Il gateway ignora il ping ma lascia passare il traffico: lì nessun problema.")"
    else bad "$(t "Gateway" "Gateway") $gw: $(t "no answer" "nessuna risposta")."; fi
  fi
  if [ "$net_ok" -eq 0 ]; then
    if [ "$lan_ok" -eq 1 ]; then
      hint "$(t "The local network works but the internet does not answer: the problem is the router's connection or the provider." "La rete locale funziona ma internet non risponde: il problema è il collegamento del router o l'operatore.")"
    else
      hint "$(t "Neither the gateway nor the internet answer: look at this system's network, the cable or the Wi-Fi first." "Non rispondono né il gateway né internet: guarda prima la rete di questo sistema, il cavo o il Wi-Fi.")"
    fi
  fi

  step "$(t "Do names work? (DNS)" "I nomi funzionano? (DNS)")"
  say "$(t "DNS turns a name like example.com into an address. If it is broken, 'the internet does not work' even with a perfect line." "Il DNS trasforma un nome come example.com in un indirizzo. Se è rotto, 'internet non va' anche con una linea perfetta.")"
  if have dig network; then
    run dig +short +time=3 +tries=1 example.com
    answer="$(grep -E '^[0-9a-fA-F.:]+$' <<<"$OUT" | head -n 1)"
    if [ "$DRY_RUN" -eq 1 ]; then :
    elif [ -n "$answer" ]; then
      good "$(t "The system's DNS answers" "Il DNS del sistema risponde") (example.com = $answer)."; dns_ok=1
    else
      bad "$(t "The system's DNS does not answer." "Il DNS del sistema non risponde.")"
      say "$(t "Let's ask a public DNS server directly, to see whether the problem is only your DNS." "Chiediamo direttamente a un DNS pubblico, per capire se il problema è solo il tuo DNS.")"
      run dig +short +time=3 +tries=1 @1.1.1.1 example.com
      if grep -qE '^[0-9a-fA-F.:]+$' <<<"$OUT"; then
        hint "$(t "A public DNS works: the fault is the DNS server set on this system (see /etc/resolv.conf). Try 'sandbox-dns' for details." "Un DNS pubblico funziona: il guasto è il server DNS impostato su questo sistema (vedi /etc/resolv.conf). Prova 'sandbox-dns' per i dettagli.")"
      else
        hint "$(t "Not even a public DNS answers: DNS traffic is blocked, or the internet is down (see the step above)." "Non risponde nemmeno un DNS pubblico: il traffico DNS è bloccato, oppure internet è giù (vedi il passo sopra).")"
      fi
    fi
  fi

  step "$(t "Does a website open? (HTTPS)" "Un sito si apre? (HTTPS)")"
  say "$(t "The last link: a real request to a website. The numbers are the seconds spent in each phase." "L'ultimo anello: una richiesta vera a un sito. I numeri sono i secondi spesi in ogni fase.")"
  if have curl web; then
    run curl -sS -o /dev/null -m 15 -w 'http %{http_code} | dns %{time_namelookup}s | connect %{time_connect}s | tls %{time_appconnect}s | total %{time_total}s\n' https://example.com
    if [ "$DRY_RUN" -eq 1 ]; then :
    elif [ "$RC" -eq 0 ] && grep -q '^http [23]' <<<"$OUT"; then
      good "$(t "The website answers." "Il sito risponde.")"
    else
      bad "$(t "The website does not open" "Il sito non si apre") (curl: $RC)."
      [ "$dns_ok" -eq 1 ] && [ "$net_ok" -ne 0 ] && hint "$(t "Line and DNS work, so something blocks web traffic: a firewall or a proxy." "Linea e DNS funzionano, quindi qualcosa blocca il traffico web: un firewall o un proxy.")"
    fi
  fi

  if [ "$net_ok" -eq 1 ] && command -v mtr >/dev/null 2>&1 && confirm "$(t "Check the quality of the whole path too? (about 15 seconds)" "Controllo anche la qualità di tutto il percorso? (circa 15 secondi)")"; then
    step "$(t "Where do packets get lost along the way? (path)" "Dove si perdono i pacchetti lungo la strada? (percorso)")"
    say "$(t "mtr lists every router between you and the destination, with the loss at each one." "mtr elenca ogni router tra te e la destinazione, con la perdita su ciascuno.")"
    say "$(t "Only the loss on the LAST line matters: loss on a middle line that then disappears is a router that answers lazily, not a fault." "Conta solo la perdita sull'ULTIMA riga: una perdita a metà che poi sparisce è un router che risponde svogliato, non un guasto.")"
    run mtr -r -w -n -c 10 1.1.1.1
    loss="$(awk '/^ *[0-9]+\./ {l = $3} END {sub(/%/, "", l); print l}' <<<"$OUT")"
    if [ "$DRY_RUN" -eq 1 ]; then :
    elif [ -z "$loss" ]; then warn "$(t "mtr gave no result (it may not be allowed in this container)." "mtr non ha dato risultati (potrebbe non essere permesso in questo container).")"
    elif float_gt "$loss" 0; then warn "$(t "Loss up to the destination" "Perdita fino alla destinazione"): $loss%."
    else good "$(t "No loss up to the destination." "Nessuna perdita fino alla destinazione.")"; fi
  fi

  recap
  echo
  say "$(t "To measure the speed of the line: speedtest-menu" "Per misurare la velocità della linea: speedtest-menu")"
}

# --------------------------------------------------------------------------
# sandbox-host
# --------------------------------------------------------------------------
do_host() {
  local host="${1:-}" port="${2:-}" addr alive=0 route=""
  title "$(t "Why can't I reach this host or service?" "Perché non raggiungo questo host o servizio?")"
  [ -n "$host" ] || host="$(ask "$(t "Name or address of the host" "Nome o indirizzo dell'host")")"
  [ -n "$host" ] || { say "$(t "A host is needed, e.g.: sandbox-host 192.168.1.10 443" "Serve un host, es.: sandbox-host 192.168.1.10 443")"; return 1; }
  [ -n "$port" ] || port="$(ask "$(t "Port of the service (e.g. 22 ssh, 80 http, 443 https, 445 shares; empty = look for open ports)" "Porta del servizio (es. 22 ssh, 80 http, 443 https, 445 condivisioni; vuoto = cerco le porte aperte)")")"
  if [ -n "$port" ] && { ! is_int "$port" || [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; }; then
    say "$(t "The port must be a number from 1 to 65535." "La porta deve essere un numero da 1 a 65535.")"; return 1
  fi

  step "$(t "Does the name have an address?" "Il nome ha un indirizzo?")"
  say "$(t "If you typed a name, it must first be turned into an address." "Se hai scritto un nome, prima va trasformato in un indirizzo.")"
  run getent ahosts "$host"
  addr="$(awk 'NR == 1 {print $1}' <<<"$OUT")"
  if [ "$DRY_RUN" -eq 1 ]; then addr="$host"
  elif [ -z "$addr" ]; then
    bad "$(t "The name '$host' does not resolve: wrong name, or a DNS problem (try 'sandbox-dns $host')." "Il nome '$host' non si risolve: nome sbagliato, oppure un problema di DNS (prova 'sandbox-dns $host').")"
    recap; return 1
  else good "$host = $addr"; fi

  route=""
  if have ip network; then
    step "$(t "Which road leads there?" "Quale strada porta lì?")"
    say "$(t "'via' means the traffic passes through a router; without it, the host is on your own local network." "'via' vuol dire che il traffico passa da un router; senza, l'host è nella tua stessa rete locale.")"
    run ip route get "$addr"
    route="$OUT"
  fi

  step "$(t "Is the host on? (ping)" "L'host è acceso? (ping)")"
  check_ping "$addr" "$host" 150 soft && alive=1
  if [ "$alive" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    hint "$(t "No answer does not prove it is off: many hosts and firewalls ignore ping. The next steps tell more." "Nessuna risposta non prova che sia spento: molti host e firewall ignorano il ping. I prossimi passi dicono di più.")"
    if ! grep -q ' via ' <<<"$route" && command -v arping >/dev/null 2>&1; then
      say "$(t "It is on your local network, so let's ask at a lower level (ARP), which no firewall on the host can hide." "È nella tua rete locale, quindi chiediamo a un livello più basso (ARP), che nessun firewall sull'host può nascondere.")"
      run arping -c 3 -w 4 -I "$(awk '{for (i = 1; i < NF; i++) if ($i == "dev") {print $(i + 1); exit}}' <<<"$route")" "$addr"
      if grep -qiE 'reply from|bytes from' <<<"$OUT"; then
        good "$(t "The host is on (it answers ARP) but ignores ping: a firewall on the host." "L'host è acceso (risponde ad ARP) ma ignora il ping: un firewall sull'host.")"; alive=1
      else
        bad "$(t "No ARP answer either: the host is off, disconnected, or on another network/VLAN." "Nessuna risposta nemmeno ad ARP: l'host è spento, scollegato, o in un'altra rete/VLAN.")"
      fi
    fi
  fi

  if [ -n "$port" ]; then
    step "$(t "Is the port $port open? (the service)" "La porta $port è aperta? (il servizio)")"
    say "$(t "A host can be on while the service is not: here we try to open a connection to that port." "Un host può essere acceso e il servizio no: qui proviamo ad aprire una connessione su quella porta.")"
    check_port "$addr" "$port"
    case "$PORT_STATE" in
      open)     good "$(t "Port $port is open: the service accepts connections." "La porta $port è aperta: il servizio accetta connessioni.")"; alive=1
                hint "$(t "If the program still fails, the problem is above the network: login, certificate, configuration." "Se il programma fallisce lo stesso, il problema è sopra la rete: accesso, certificato, configurazione.")" ;;
      refused)  bad "$(t "Port $port refuses the connection: the host is on, but no service listens on that port (stopped, or on another port)." "La porta $port rifiuta la connessione: l'host è acceso, ma nessun servizio ascolta su quella porta (fermo, o su un'altra porta).")" ;;
      filtered) bad "$(t "Port $port does not answer (timeout): a firewall drops the packets, or the host is unreachable." "La porta $port non risponde (timeout): un firewall scarta i pacchetti, oppure l'host è irraggiungibile.")" ;;
    esac
  elif have nmap network; then
    step "$(t "Which common services answer?" "Quali servizi comuni rispondono?")"
    say "$(t "nmap tries the 20 most used ports (web, ssh, shares, mail...). 'open' = a service answers; 'closed' = nobody listens; 'filtered' = a firewall hides it." "nmap prova le 20 porte più usate (web, ssh, condivisioni, posta...). 'open' = un servizio risponde; 'closed' = nessuno ascolta; 'filtered' = un firewall la nasconde.")"
    run nmap -Pn -n --top-ports 20 "$addr"
    if [ "$DRY_RUN" -eq 1 ]; then :
    elif grep -qE '^[0-9]+/tcp +open' <<<"$OUT"; then
      good "$(t "Open ports:" "Porte aperte:") $(awk '/^[0-9]+\/tcp +open/ {printf "%s(%s) ", $1, $3}' <<<"$OUT")"; alive=1
    else
      warn "$(t "None of the 20 most common ports is open." "Nessuna delle 20 porte più comuni è aperta.")"
    fi
  fi

  if [ "$DRY_RUN" -eq 0 ] && grep -q ' via ' <<<"$route" && { [ "$alive" -eq 0 ] || [ "$PORT_STATE" = filtered ]; } && have traceroute network; then
    step "$(t "Where do the packets stop? (path)" "Dove si fermano i pacchetti? (percorso)")"
    say "$(t "Each line is a router on the way. Lines of '*' to the end show where the traffic is stopped." "Ogni riga è un router lungo la strada. Righe di '*' fino alla fine mostrano dove il traffico viene fermato.")"
    if [ -n "$port" ]; then run traceroute -n -w 2 -q 1 -m 15 -T -p "$port" "$addr"
    else run traceroute -n -w 2 -q 1 -m 15 "$addr"; fi
  fi
  if [ "$DRY_RUN" -eq 0 ] && [ "$alive" -eq 0 ] && [ -z "$PORT_STATE" ]; then
    warn "$(t "$host does not answer ping and shows no open service: it is off, unreachable, or behind a firewall." "$host non risponde al ping e non mostra servizi aperti: è spento, irraggiungibile o dietro un firewall.")"
  fi
  recap
}

# --------------------------------------------------------------------------
# sandbox-dns
# --------------------------------------------------------------------------
do_dns() {
  local name="${1:-}" server label ms answer first="" differ=0 sys_ok=0
  title "$(t "Does name resolution (DNS) work, and how fast?" "La risoluzione dei nomi (DNS) funziona, e quanto è veloce?")"
  have dig network || return 1
  [ -n "$name" ] || name="$(ask "$(t "Name to look up" "Nome da cercare")" example.com)"

  step "$(t "Which DNS servers does this system use?" "Quali server DNS usa questo sistema?")"
  say "$(t "They are listed in /etc/resolv.conf. 127.0.0.53 means a local helper (systemd-resolved) that forwards to the real ones." "Sono elencati in /etc/resolv.conf. 127.0.0.53 indica un aiutante locale (systemd-resolved) che inoltra a quelli veri.")"
  run grep -E '^(nameserver|search)' /etc/resolv.conf

  step "$(t "The same question to your DNS and to three public ones" "La stessa domanda al tuo DNS e a tre pubblici")"
  say "$(t "'Query time' is how long the answer took: under 50 ms is good. A repeated question is faster because the answer is remembered (cache)." "'Query time' è quanto ci ha messo la risposta: sotto i 50 ms va bene. Una domanda ripetuta è più veloce perché la risposta viene ricordata (cache).")"
  for server in system 1.1.1.1 8.8.8.8 9.9.9.9; do
    if [ "$server" = system ]; then label="$(t "Your DNS" "Il tuo DNS")"; run dig +time=3 +tries=1 +noall +answer +stats "$name"
    else label="DNS $server"; run dig +time=3 +tries=1 +noall +answer +stats "@$server" "$name"; fi
    [ "$DRY_RUN" -eq 1 ] && continue
    ms="$(awk '/Query time:/ {print $4}' <<<"$OUT")"
    answer="$(awk '$4 == "A" || $4 == "AAAA" {print $5}' <<<"$OUT" | sort | tr '\n' ' ')"
    if [ -z "$answer" ]; then
      if [ -n "$ms" ]; then warn "$label: $(t "answers, but has no address for '$name'" "risponde, ma non ha un indirizzo per '$name'") (${ms} ms)."
      else bad "$label: $(t "no answer" "nessuna risposta")."; fi
      continue
    fi
    [ "$server" = system ] && sys_ok=1
    if [ -n "$ms" ] && [ "$ms" -gt 200 ]; then warn "$label: ${answer}($ms ms, $(t "slow" "lento"))"
    else good "$label: ${answer}(${ms:-?} ms)"; fi
    if [ -z "$first" ]; then first="$answer"; elif [ "$answer" != "$first" ]; then differ=1; fi
  done
  if [ "$DRY_RUN" -eq 0 ]; then
    if [ "$sys_ok" -eq 0 ] && [ -n "$first" ]; then
      hint "$(t "The public DNS servers work and yours does not: change the DNS server of this system, or check the one on your router." "I DNS pubblici funzionano e il tuo no: cambia il server DNS di questo sistema, o controlla quello del router.")"
    elif [ -z "$first" ]; then
      hint "$(t "Nobody has an address for this name: check the spelling, or the name does not exist." "Nessuno ha un indirizzo per questo nome: controlla come è scritto, oppure il nome non esiste.")"
    fi
    [ "$differ" -eq 1 ] && hint "$(t "The servers give different addresses. It is normal for big sites (they answer with the nearest server); for your own names it means a record not yet updated everywhere, or a local override." "I server danno indirizzi diversi. È normale per i grandi siti (rispondono con il server più vicino); per i tuoi nomi indica un record non ancora aggiornato ovunque, o una regola locale.")"
  fi
  recap
}

# --------------------------------------------------------------------------
# sandbox-web
# --------------------------------------------------------------------------
do_web() {
  local url="${1:-}" hostport host port code end days
  title "$(t "Does a website answer? Timings and certificate" "Un sito risponde? Tempi e certificato")"
  have curl web || return 1
  [ -n "$url" ] || url="$(ask "$(t "Address of the site" "Indirizzo del sito")" https://example.com)"
  [[ "$url" == *://* ]] || url="https://$url"

  step "$(t "Request and time of each phase" "Richiesta e tempo di ogni fase")"
  say "$(t "dns = finding the address; connect = reaching the server; tls = setting up encryption; first byte = the server thinking; total = everything." "dns = trovare l'indirizzo; connect = raggiungere il server; tls = preparare la cifratura; first byte = il server che ragiona; total = tutto.")"
  say "$(t "The phase with the biggest jump is where the time goes." "La fase con il salto più grande è dove va il tempo.")"
  run curl -sS -o /dev/null -L -m 20 -w 'http %{http_code} | dns %{time_namelookup}s | connect %{time_connect}s | tls %{time_appconnect}s | first byte %{time_starttransfer}s | total %{time_total}s | %{size_download} bytes\n' "$url"
  code="$(sed -n 's/^http \([0-9]*\).*/\1/p' <<<"$OUT" | tail -n 1)"
  if [ "$DRY_RUN" -eq 1 ]; then :
  elif [ "$RC" -ne 0 ]; then
    bad "$(t "No answer" "Nessuna risposta") (curl: $RC)."
    case "$RC" in
      6)  hint "$(t "The name does not resolve: a DNS problem or a wrong address." "Il nome non si risolve: problema di DNS o indirizzo sbagliato.")" ;;
      7)  hint "$(t "Connection refused or unreachable: the server is down or the port is closed (try 'sandbox-host')." "Connessione rifiutata o irraggiungibile: il server è giù o la porta è chiusa (prova 'sandbox-host').")" ;;
      28) hint "$(t "Timeout: the server is too slow or a firewall drops the traffic." "Timeout: il server è troppo lento o un firewall scarta il traffico.")" ;;
      35|60) hint "$(t "Encryption or certificate problem: see the next step." "Problema di cifratura o di certificato: vedi il prossimo passo.")" ;;
    esac
  else
    case "$code" in
      2*) good "$(t "The site answers" "Il sito risponde") (HTTP $code)." ;;
      4*) warn "HTTP $code: $(t "the server answers, but refuses this page (not found, or access denied)." "il server risponde, ma rifiuta questa pagina (non trovata, o accesso negato).")" ;;
      5*) bad "HTTP $code: $(t "the server answers with an internal error: the fault is on the server, not on your network." "il server risponde con un errore interno: il guasto è sul server, non sulla tua rete.")" ;;
      *)  warn "HTTP ${code:-?}" ;;
    esac
  fi

  if [[ "$url" == https://* ]] && have openssl web; then
    hostport="${url#https://}"; hostport="${hostport%%/*}"; hostport="${hostport##*@}"
    host="${hostport%%:*}"; port=443; [[ "$hostport" == *:* ]] && port="${hostport##*:}"
    step "$(t "Is the certificate valid, and until when?" "Il certificato è valido, e fino a quando?")"
    say "$(t "The certificate proves the site is who it claims to be. When it expires, browsers show a warning." "Il certificato prova che il sito è chi dice di essere. Quando scade, i browser mostrano un avviso.")"
    run bash -c "echo | openssl s_client -connect '$host:$port' -servername '$host' 2>/dev/null | openssl x509 -noout -subject -issuer -enddate"
    end="$(sed -n 's/^notAfter=//p' <<<"$OUT")"
    if [ "$DRY_RUN" -eq 1 ]; then :
    elif [ -z "$end" ]; then warn "$(t "Could not read the certificate." "Non riesco a leggere il certificato.")"
    else
      days=$(( ($(date -d "$end" +%s 2>/dev/null || echo 0) - $(date +%s)) / 86400 ))
      if [ "$days" -lt 0 ]; then bad "$(t "The certificate has EXPIRED" "Il certificato è SCADUTO") ($end)."
      elif [ "$days" -lt 15 ]; then warn "$(t "The certificate expires in $days days" "Il certificato scade tra $days giorni") ($end)."
      else good "$(t "Certificate valid for $days more days" "Certificato valido per altri $days giorni") ($end)."; fi
    fi
  fi
  recap
}

# --------------------------------------------------------------------------
# sandbox-lan
# --------------------------------------------------------------------------
do_lan() {
  local dev cidr prefix count
  title "$(t "Which devices are on my network?" "Quali dispositivi ci sono nella mia rete?")"
  say "${Y}$(t "Scan only networks that are yours or that you are allowed to test." "Scansiona solo reti tue o che sei autorizzato a provare.")${N}"
  have ip network || return 1

  step "$(t "Which network am I on?" "In che rete sono?")"
  say "$(t "The address with '/24' (or similar) describes your network: /24 = 254 possible devices." "L'indirizzo con '/24' (o simile) descrive la tua rete: /24 = 254 dispositivi possibili.")"
  run ip -br -4 addr show scope global
  dev="$(default_dev)"; [ -n "$dev" ] || dev="$(awk 'NR == 1 {print $1}' <<<"$OUT")"; dev="${dev%%@*}"
  cidr="$(local_cidr "$dev")"
  if [ "$DRY_RUN" -eq 1 ]; then dev="${dev:-eth0}"; cidr="${cidr:-192.168.1.5/24}"
  elif [ -z "$cidr" ]; then bad "$(t "No network address found." "Nessun indirizzo di rete trovato.")"; recap; return 1; fi
  prefix="${cidr##*/}"
  good "$(t "Interface" "Interfaccia") $dev, $(t "network of" "rete di") $cidr."
  if [ "$prefix" -lt 22 ]; then
    warn "$(t "This network is large (/$prefix): the scan can take long." "Questa rete è grande (/$prefix): la scansione può durare a lungo.")"
    confirm "$(t "Scan it anyway?" "La scansiono lo stesso?")" || { recap; return 0; }
  fi

  step "$(t "Who answers?" "Chi risponde?")"
  if command -v arp-scan >/dev/null 2>&1 && [ "$(id -u)" -eq 0 ]; then
    say "$(t "arp-scan asks every address of the network 'who are you?' at the lowest level: devices cannot hide from it. For each: address, MAC (the card's serial) and maker." "arp-scan chiede a ogni indirizzo della rete 'chi sei?' al livello più basso: i dispositivi non possono nascondersi. Per ognuno: indirizzo, MAC (la matricola della scheda) e produttore.")"
    run arp-scan -I "$dev" --localnet
    count="$(grep -cE '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+[[:space:]]' <<<"$OUT" || true)"
  elif have nmap network; then
    say "$(t "nmap pings every address of the network and lists the ones that answer." "nmap fa un ping a ogni indirizzo della rete ed elenca quelli che rispondono.")"
    run nmap -sn -n "$cidr"
    count="$(grep -c 'Nmap scan report' <<<"$OUT" || true)"
  else recap; return 1; fi
  if [ "$DRY_RUN" -eq 0 ]; then
    if [ "${count:-0}" -gt 0 ]; then good "$count $(t "devices found." "dispositivi trovati.")"
    else warn "$(t "No device found: in a container or VM behind NAT you only see the virtual network, not your home or office one." "Nessun dispositivo trovato: in un container o una VM dietro NAT vedi solo la rete virtuale, non quella di casa o dell'ufficio.")"; fi
    hint "$(t "To see what a device offers: sandbox-host <address>" "Per vedere cosa offre un dispositivo: sandbox-host <indirizzo>")"
  fi
  recap
}

# --------------------------------------------------------------------------
# fio helper: speed_test <folder> -> prints MB/s of write and read
# --------------------------------------------------------------------------
fio_mbs() { awk -F'[=,(]' '/^ *(WRITE|READ): bw=/ {v = $2; if (v ~ /GiB\/s/) {sub(/GiB\/s.*/, "", v); v *= 1024} else if (v ~ /MiB\/s/) sub(/MiB\/s.*/, "", v); else if (v ~ /KiB\/s/) {sub(/KiB\/s.*/, "", v); v /= 1024} printf "%d", v; exit}' <<<"$1"; }
SPEED_W=""; SPEED_R=""
speed_test() {
  local dir="$1" file free
  SPEED_W=""; SPEED_R=""
  have fio storage || return 1
  if [ "$DRY_RUN" -eq 0 ]; then
    if [ ! -d "$dir" ] || [ ! -w "$dir" ]; then bad "$(t "'$dir' is not a folder I can write to." "'$dir' non è una cartella in cui posso scrivere.")"; return 1; fi
    free="$(df -Pm "$dir" | awk 'NR == 2 {print $4}')"
    [ "${free:-0}" -ge 600 ] || { warn "$(t "Less than 600 MB free in '$dir': speed test skipped." "Meno di 600 MB liberi in '$dir': test di velocità saltato.")"; return 1; }
  fi
  file="$dir/sandbox-speedtest.$$.tmp"
  say "$(t "fio writes a 256 MB test file and reads it back, bypassing the memory cache, then the file is deleted." "fio scrive un file di prova da 256 MB e lo rilegge, saltando la cache in memoria, poi il file viene eliminato.")"
  run fio --name=write --filename="$file" --size=256M --bs=1M --rw=write --direct=1 --end_fsync=1
  if [ "$DRY_RUN" -eq 0 ] && grep -qi 'invalid argument\|direct' <<<"$OUT" && [ -z "$(fio_mbs "$OUT")" ]; then
    say "$(t "This folder does not support direct access: repeating through the cache (less precise)." "Questa cartella non supporta l'accesso diretto: ripeto passando dalla cache (meno preciso).")"
    run fio --name=write --filename="$file" --size=256M --bs=1M --rw=write --end_fsync=1
    SPEED_W="$(fio_mbs "$OUT")"
    run fio --name=read --filename="$file" --size=256M --bs=1M --rw=read
  else
    SPEED_W="$(fio_mbs "$OUT")"
    run fio --name=read --filename="$file" --size=256M --bs=1M --rw=read --direct=1
  fi
  SPEED_R="$(fio_mbs "$OUT")"
  rm -f "$file"
  [ "$DRY_RUN" -eq 1 ] && return 0
  if [ -n "$SPEED_W" ] && [ -n "$SPEED_R" ]; then
    good "$(t "Write" "Scrittura") $SPEED_W MiB/s, $(t "read" "lettura") $SPEED_R MiB/s $(t "in" "in") $dir."
  else warn "$(t "The speed test gave no result." "Il test di velocità non ha dato risultati.")"; return 1; fi
}
speed_scale() {
  say "$(t "For comparison: a 1 Gbit/s network carries at most about 110 MiB/s, 2.5 Gbit/s about 280; a hard disk does 100-250, a SATA SSD about 500, an NVMe SSD thousands." "Per confronto: una rete a 1 Gbit/s porta al massimo circa 110 MiB/s, a 2,5 Gbit/s circa 280; un disco meccanico fa 100-250, un SSD SATA circa 500, un SSD NVMe migliaia.")"
}

# --------------------------------------------------------------------------
# sandbox-nas
# --------------------------------------------------------------------------
do_nas() {
  local host="${1:-}" dir="${2:-}" p names="" user net=""
  title "$(t "Is the NAS (or file server) reachable, and how fast is it?" "Il NAS (o file server) è raggiungibile, e quanto è veloce?")"
  [ -n "$host" ] || host="$(ask "$(t "Name or address of the NAS" "Nome o indirizzo del NAS")")"
  [ -n "$host" ] || { say "$(t "A host is needed, e.g.: sandbox-nas 192.168.1.20" "Serve un host, es.: sandbox-nas 192.168.1.20")"; return 1; }

  step "$(t "Is it on?" "È acceso?")"
  check_ping "$host" "$host" 20

  step "$(t "Which file services does it offer?" "Quali servizi per i file offre?")"
  say "$(t "445 = Windows/SMB shares; 2049 = NFS; 22 = SSH/SFTP; 5201 = iperf3 (speed measurement, if you started it)." "445 = condivisioni Windows/SMB; 2049 = NFS; 22 = SSH/SFTP; 5201 = iperf3 (misura della velocità, se lo hai avviato).")"
  for p in 445 2049 22 5201; do
    check_port "$host" "$p"
    [ "$PORT_STATE" = open ] && names+="$p "
  done
  if [ "$DRY_RUN" -eq 0 ]; then
    if [ -n "$names" ]; then good "$(t "Open ports:" "Porte aperte:") $names"
    else bad "$(t "No file service answers: the NAS is off, on another network, or its services are disabled." "Nessun servizio per i file risponde: il NAS è spento, in un'altra rete, o ha i servizi disattivati.")"; fi
  fi

  if { [ "$DRY_RUN" -eq 1 ] || [[ " $names" == *" 445 "* ]]; } && have smbclient storage; then
    step "$(t "Which shares does it have? (SMB)" "Quali condivisioni ha? (SMB)")"
    user="$(ask "$(t "User name for the shares (empty = guest access, no password)" "Nome utente per le condivisioni (vuoto = accesso ospite, senza password)")")"
    if [ -n "$user" ]; then
      say "$(t "smbclient will ask for the password of '$user'." "smbclient chiederà la password di '$user'.")"
      run_live smbclient -L "//$host" -U "$user"
      [ "$RC" -eq 0 ] && good "$(t "Login as '$user' accepted: the shares are listed above ('Disk' lines)." "Accesso come '$user' accettato: le condivisioni sono elencate sopra (righe 'Disk').")"
      [ "$RC" -ne 0 ] && [ "$DRY_RUN" -eq 0 ] && bad "$(t "Login refused or list not available: check user name, password and the NAS permissions." "Accesso rifiutato o elenco non disponibile: controlla nome utente, password e i permessi sul NAS.")"
    else
      run smbclient -L "//$host" -N
      if [ "$DRY_RUN" -eq 1 ]; then :
      elif [ "$RC" -eq 0 ] && grep -q 'Disk' <<<"$OUT"; then good "$(t "Guest access works: the 'Disk' lines are the shares." "L'accesso ospite funziona: le righe 'Disk' sono le condivisioni.")"
      else warn "$(t "The NAS does not show its shares to guests: run again and give a user name." "Il NAS non mostra le condivisioni agli ospiti: rilancia e indica un nome utente.")"; fi
    fi
  fi

  step "$(t "How fast is the network between here and the NAS?" "Quanto è veloce la rete tra qui e il NAS?")"
  if [ "$DRY_RUN" -eq 1 ] || [[ " $names" == *" 5201 "* ]]; then
    if have iperf3 bandwidth; then
      say "$(t "iperf3 sends data for 5 seconds, from memory to memory: it measures the network alone, without disks." "iperf3 manda dati per 5 secondi, da memoria a memoria: misura solo la rete, senza i dischi.")"
      run iperf3 -c "$host" -t 5
      net="$(awk '/receiver/ {for (i = 1; i <= NF; i++) if ($i ~ /bits\/sec/) {print $(i - 1) " " $i; exit}}' <<<"$OUT")"
      if [ "$DRY_RUN" -eq 1 ]; then :
      elif [ -n "$net" ]; then good "$(t "Network speed:" "Velocità della rete:") $net."
      else warn "$(t "iperf3 gave no result (the server may be busy: try again)." "iperf3 non ha dato risultati (il server potrebbe essere occupato: riprova).")"; fi
    fi
  else
    say "$(t "To measure it, start an iperf3 server on the NAS (over SSH, or as a container/package), then run this program again:" "Per misurarla, avvia un server iperf3 sul NAS (via SSH, o come container/pacchetto), poi rilancia questo programma:")"
    say "    iperf3 -s"
  fi

  [ -n "$dir" ] || dir="$(ask "$(t "Folder where a share of the NAS is mounted, to test its speed (empty = skip)" "Cartella in cui è montata una condivisione del NAS, per provarne la velocità (vuoto = salta)")")"
  if [ -n "$dir" ]; then
    step "$(t "How fast is the share itself?" "Quanto è veloce la condivisione?")"
    if speed_test "$dir"; then
      speed_scale
      hint "$(t "Fast network but slow share: the limit is the disks of the NAS or the sharing protocol. Both slow: look at cables, switch ports and link speed (ethtool)." "Rete veloce ma condivisione lenta: il limite sono i dischi del NAS o il protocollo di condivisione. Lente entrambe: guarda cavi, porte dello switch e velocità del collegamento (ethtool).")"
    fi
  else
    hint "$(t "To mount a share (VM, physical machine or privileged container): mount -t cifs //$host/<share> /mnt -o username=<user>" "Per montare una condivisione (VM, macchina fisica o container privilegiato): mount -t cifs //$host/<condivisione> /mnt -o username=<utente>")"
  fi
  recap
}

# --------------------------------------------------------------------------
# sandbox-disk
# --------------------------------------------------------------------------
do_disk() {
  local dir="${1:-}" d found=0 use
  title "$(t "Disks: what is there, is it healthy, how fast is it?" "Dischi: cosa c'è, è in salute, quanto è veloce?")"

  step "$(t "Which disks and partitions are there?" "Quali dischi e partizioni ci sono?")"
  say "$(t "'disk' lines are whole disks, 'part' lines are their partitions; MOUNTPOINT is the folder where each one appears." "Le righe 'disk' sono dischi interi, le righe 'part' le loro partizioni; MOUNTPOINT è la cartella in cui ognuna compare.")"
  if have lsblk storage; then run lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT; fi

  step "$(t "How full are they?" "Quanto sono pieni?")"
  say "$(t "Above 90% a disk slows down and programs start to fail." "Sopra il 90% un disco rallenta e i programmi cominciano a fallire.")"
  run df -h -x tmpfs -x devtmpfs -x overlay
  if [ "$DRY_RUN" -eq 0 ]; then
    use="$(awk 'NR > 1 {u = $5; sub(/%/, "", u); if (u + 0 >= 90) printf "%s (%s%%) ", $6, u}' <<<"$OUT")"
    if [ -n "$use" ]; then warn "$(t "Almost full:" "Quasi pieni:") $use"; else good "$(t "No filesystem above 90%." "Nessun filesystem sopra il 90%.")"; fi
  fi

  step "$(t "Are the disks healthy? (SMART)" "I dischi sono in salute? (SMART)")"
  say "$(t "Every disk keeps a diary of its own problems (SMART). PASSED = the disk considers itself healthy." "Ogni disco tiene un diario dei propri problemi (SMART). PASSED = il disco si considera sano.")"
  if have smartctl storage; then
    run smartctl --scan
    if [ "$DRY_RUN" -eq 0 ]; then
      while read -r d _; do
        [[ "$d" == /dev/* ]] || continue
        found=1
        run smartctl -H "$d"
        if grep -qiE 'PASSED|OK$' <<<"$OUT"; then good "$d: $(t "healthy" "sano")."
        elif grep -qi 'FAILED' <<<"$OUT"; then bad "$d: $(t "the disk reports a FAILURE: back up now and replace it." "il disco segnala un GUASTO: fai subito un backup e sostituiscilo.")"
        else warn "$d: $(t "no health verdict (virtual disk, or SMART not available)." "nessun verdetto (disco virtuale, o SMART non disponibile).")"; fi
      done <<<"$(grep '^/dev/' <<<"$OUT")"
      [ "$found" -eq 1 ] || warn "$(t "No disk with SMART found: normal in a container (run it on the host) and in a VM with virtual disks." "Nessun disco con SMART trovato: normale in un container (lancialo sull'host) e in una VM con dischi virtuali.")"
      hint "$(t "Full details of a disk (hours, temperature, errors): smartctl -a /dev/sda" "Tutti i dettagli di un disco (ore, temperatura, errori): smartctl -a /dev/sda")"
    fi
  fi

  [ -n "$dir" ] || { confirm "$(t "Measure the speed of a folder too? (writes a 256 MB temporary file)" "Misuro anche la velocità di una cartella? (scrive un file temporaneo da 256 MB)")" && dir="$(ask "$(t "Folder" "Cartella")" "$PWD")"; }
  if [ -n "$dir" ]; then
    step "$(t "How fast is it?" "Quanto è veloce?")"
    speed_test "$dir" && speed_scale
  fi
  recap
}

# --------------------------------------------------------------------------
# sandbox-traffic
# --------------------------------------------------------------------------
do_traffic() {
  local dev choice
  title "$(t "Who is using the network?" "Chi sta usando la rete?")"
  dev="$(default_dev)"; dev="${dev:-eth0}"

  step "$(t "How much traffic passed, over time?" "Quanto traffico è passato, nel tempo?")"
  say "$(t "vnStat counts the traffic in the background. rx = received, tx = sent. Just after the installation it has no data yet." "vnStat conta il traffico in sottofondo. rx = ricevuto, tx = inviato. Appena installato non ha ancora dati.")"
  if have vnstat bandwidth; then run vnstat -i "$dev"; fi

  step "$(t "Who is using it right now?" "Chi la sta usando adesso?")"
  say "$(t "Two live views. Both stay open until you press 'q'." "Due viste in diretta. Restano aperte finché non premi 'q'.")"
  say "  1) $(t "by connection: which addresses talk to which, and how fast (iftop)" "per connessione: quali indirizzi parlano con quali, e a che velocità (iftop)")"
  say "  2) $(t "by program: which process on this system uses the network (nethogs)" "per programma: quale processo di questo sistema usa la rete (nethogs)")"
  say "  0) $(t "none" "nessuna")"
  if [ "$DRY_RUN" -eq 1 ]; then run iftop -i "$dev" -n -P; run nethogs "$dev"; recap; return 0; fi
  choice="$(ask "$(t "Choice" "Scelta")" 0)"
  case "$choice" in
    1) have iftop bandwidth && { say "$(t "Columns on the right: average speed over the last 2, 10 and 40 seconds." "Colonne a destra: velocità media negli ultimi 2, 10 e 40 secondi.")"; run_live iftop -i "$dev" -n -P; } ;;
    2) have nethogs bandwidth && { say "$(t "It only sees the programs of this system, not the other devices of the network." "Vede solo i programmi di questo sistema, non gli altri dispositivi della rete.")"; run_live nethogs "$dev"; } ;;
  esac
  recap
}

# --------------------------------------------------------------------------
# Menu
# --------------------------------------------------------------------------
reset_state() { STEP=0; USED=(); FINDINGS=(); }
pause() { echo; printf '%s ' "$(t "Press Enter to go back to the menu..." "Premi Invio per tornare al menu...")"; read -r _ || true; }

main_menu() {
  local choice
  SANDBOX_MENU_STDIN=1
  while true; do
    echo
    echo "${B}${C}=== Linux Sandbox - $(t "guided programs" "programmi guidati") ===${N}"
    t "Each one explains what it does, shows the commands it runs and what the result means." "Ognuno spiega cosa fa, mostra i comandi che lancia e cosa significa il risultato."; echo
    echo
    echo "   1) $(t "Is the internet connection healthy?" "La connessione a internet è sana?")                    ${D}sandbox-internet${N}"
    echo "   2) $(t "Measure the speed of the line" "Misura la velocità della linea")                          ${D}speedtest-menu${N}"
    echo "   3) $(t "Why can't I reach a host or a service?" "Perché non raggiungo un host o un servizio?")                 ${D}sandbox-host${N}"
    echo "   4) $(t "Do names (DNS) work?" "I nomi (DNS) funzionano?")                                   ${D}sandbox-dns${N}"
    echo "   5) $(t "Does a website answer? Timings and certificate" "Un sito risponde? Tempi e certificato")         ${D}sandbox-web${N}"
    echo "   6) $(t "Which devices are on my network?" "Quali dispositivi ci sono nella mia rete?")                       ${D}sandbox-lan${N}"
    echo "   7) $(t "Is the NAS reachable, and how fast is it?" "Il NAS è raggiungibile, e quanto è veloce?")              ${D}sandbox-nas${N}"
    echo "   8) $(t "Disks: health and speed" "Dischi: salute e velocità")                                ${D}sandbox-disk${N}"
    echo "   9) $(t "Who is using the network?" "Chi sta usando la rete?")                              ${D}sandbox-traffic${N}"
    echo "  10) $(t "Overview of this system" "Riepilogo di questo sistema")                                ${D}sandbox-info${N}"
    echo "  11) $(t "Passa all'italiano" "Switch to English")"
    echo "   0) $(t "Exit" "Esci")"
    printf '> '
    read -r choice || break
    reset_state
    case "$choice" in
      1) do_internet; pause ;;
      2) if command -v speedtest-menu >/dev/null 2>&1; then speedtest-menu; else have speedtest-menu bandwidth; pause; fi ;;
      3) do_host; pause ;;
      4) do_dns; pause ;;
      5) do_web; pause ;;
      6) do_lan; pause ;;
      7) do_nas; pause ;;
      8) do_disk; pause ;;
      9) do_traffic; pause ;;
      10) if command -v sandbox-info >/dev/null 2>&1; then sandbox-info; else have sandbox-info; fi; pause ;;
      11) if [ "$UI_LANG" = it ]; then UI_LANG=en; else UI_LANG=it; fi
          if mkdir -p "$CONF_DIR" 2>/dev/null; then echo "$UI_LANG" >"$CONF_DIR/lang" 2>/dev/null || true; fi ;;
      0|q|Q) break ;;
    esac
  done
}

# --------------------------------------------------------------------------
# Entry point: the task comes from the name of the command (sandbox-host...)
# or from the first argument (sandbox-menu host ...)
# --------------------------------------------------------------------------
TASK="$(basename "$0")"; TASK="${TASK#sandbox-}"
ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -y|--yes)     ASSUME_YES=1 ;;
    -n|--dry-run) DRY_RUN=1; ASSUME_YES=1 ;;
    --lang)       set_lang "${2:-en}"; shift ;;
    --lang=*)     set_lang "${1#--lang=}" ;;
    -h|--help)    sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --)           shift; ARGS+=("$@"); break ;;
    -*)           echo "$(t "Unknown option" "Opzione sconosciuta"): $1 (--help)" >&2; exit 2 ;;
    *)            ARGS+=("$1") ;;
  esac
  shift
done
if [ "$TASK" = menu ] && [ ${#ARGS[@]} -gt 0 ]; then TASK="${ARGS[0]}"; ARGS=("${ARGS[@]:1}"); fi
# A terminal on stdin lets the programs ask questions; so does the menu
[ -t 0 ] && SANDBOX_MENU_STDIN=1
: "${SANDBOX_MENU_STDIN:=}"

case "$TASK" in
  menu)     main_menu ;;
  internet) do_internet ;;
  host)     do_host "${ARGS[@]}" ;;
  dns)      do_dns "${ARGS[@]}" ;;
  web)      do_web "${ARGS[@]}" ;;
  lan)      do_lan ;;
  nas)      do_nas "${ARGS[@]}" ;;
  disk)     do_disk "${ARGS[@]}" ;;
  traffic)  do_traffic ;;
  *)        echo "$(t "Unknown program" "Programma sconosciuto"): $TASK (--help)" >&2; exit 2 ;;
esac
SANDBOX_MENU_EOF
chmod 0755 /usr/local/bin/sandbox-menu
GUIDED_PROGRAMS=(internet host dns web lan nas disk traffic)
for name in "${GUIDED_PROGRAMS[@]}"; do
  ln -sf sandbox-menu "/usr/local/bin/sandbox-$name"
done
ok "Guided programs installed: 'sandbox-menu' and ${#GUIDED_PROGRAMS[@]} commands (e.g. sandbox-internet, sandbox-host)."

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
info "Run 'sandbox-menu' for the guided programs, 'sandbox-info' for an overview of the system."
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
