#!/usr/bin/env bash
#
# setup-sandbox.sh
# Turns a fresh Debian-based Proxmox LXC container into a general-purpose
# sandbox with networking, diagnostics and everyday CLI tools.
#
# Supported: Debian 12 (bookworm), Debian 13 (trixie). Run as root.
# Run with --help for the available options.
#
# Licensed under the MIT License. See LICENSE.

set -Eeuo pipefail

SCRIPT_VERSION="1.3.8"
LOG_FILE="/var/log/setup-sandbox.log"
OOKLA_VERSION="1.2.0"
HEARTBEAT_SECONDS=15   # status interval when no terminal is attached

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
setup-sandbox.sh - turn a Debian Proxmox LXC container into a sandbox

Usage: setup-sandbox.sh [options]
  -y, --yes            Do not ask for confirmation
  -v, --verbose        Show the full apt output instead of the progress line
  --skip-upgrade       Do not run apt full-upgrade
  --no-ookla           Do not install the official Ookla Speedtest CLI
  --only <groups>      Install only these groups (comma separated)
  --exclude <groups>   Skip these groups (comma separated)
  --timezone <tz>      Set the time zone (e.g. Europe/Rome), or 'auto' to
                       detect it from the public IP address
  --keep-timezone      Keep the system time zone, no detection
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
    # The error lines of this step (apt "E:" lines, dpkg errors), or its last lines
    errors="$(tail -n +"$((log_start + 1))" "$LOG_FILE" 2>/dev/null | tr '\r' '\n' | grep -v 'Reading database' \
      | grep -A1 -E '^(E:|W:)|dpkg: (error|dependency problems)|[Ee]rrors were encountered|Sub-process .* returned an error|No space left|failed to write|cannot copy extracted data' \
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
    --list)         list_groups; exit 0 ;;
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
#                     is still on UTC, as fresh LXC templates are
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

# Memory and swap of the container in MB (lxcfs shows the container's limits)
mem_mb()  { awk '/^MemTotal:/  {printf "%d", $2 / 1024}' /proc/meminfo; }
swap_mb() { awk '/^SwapTotal:/ {printf "%d", $2 / 1024}' /proc/meminfo; }

memory_help() {
  warn "RAM: $(mem_mb) MB, swap: $(swap_mb) MB. To give the container more memory, run on the Proxmox host:"
  detail "pct set <CTID> --memory 2048 --swap 1024"
  detail "(replace <CTID> with this container's ID; no restart needed)"
}

# A process killed by SIGKILL (exit code 137) while unpacking packages is almost
# always the out-of-memory killer. It also shows up in dpkg as
# "unexpected end of file or stream", because the decompressor is killed.
out_of_memory() { [[ $LAST_RC -eq 137 ]]; }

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

# Large packages (e.g. libwireshark) can exhaust a small container while unpacking
MEM_TOTAL=$(( $(mem_mb) + $(swap_mb) ))
if (( MEM_TOTAL < 1024 )); then
  warn "Only $(mem_mb) MB of RAM and $(swap_mb) MB of swap: installing large packages may fail. 1 GB or more is recommended."
  detail "On the Proxmox host: pct set <CTID> --memory 2048 --swap 1024"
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
echo "${C_BOLD}Proxmox LXC Sandbox setup v$SCRIPT_VERSION${C_RESET}"
info "Started: $(date '+%A %Y-%m-%d %H:%M:%S %Z (UTC%:z)')"
info "Time zone: $TARGET_TZ ($TZ_SOURCE)"
info "System:  ${PRETTY_NAME:-Debian} ($VIRT, $(uname -m))"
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

# Free space on / in MB
free_mb() { df -Pm / | awk 'NR==2 {print $4}'; }

disk_full_help() {
  warn "Free space on /: $(free_mb) MB. To enlarge the disk, run on the Proxmox host:"
  detail "pct resize <CTID> rootfs +4G"
  detail "(replace <CTID> with this container's ID)"
}

# Space needed by an apt install/upgrade in MB (download + unpacked size),
# read from apt's own summary. Prints 0 if it cannot be determined.
apt_space_mb() {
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

# Runs an apt step; if it fails, repairs the package database and retries once
apt_step() {
  local msg="$1"; shift
  run_step --soft "$msg" "$@"
  [[ $LAST_RC -eq 0 ]] && return 0
  if grep -q 'No space left' <<<"$LAST_ERRORS"; then
    disk_full_help
    die "The disk is full. Free some space or enlarge the container disk, then run the script again."
  fi
  if out_of_memory; then
    memory_help
    die "The container ran out of memory. Give it more memory, then run the script again: it will finish the interrupted installation."
  fi
  warn "Trying to repair the package system and retry..."
  # Damaged or truncated downloads ("unexpected end of file", hash errors)
  # are fixed by deleting the cached packages, so apt downloads them again
  run_step --soft "Clearing the package cache" apt-get clean
  run_step --quiet-fail "Configuring pending packages" dpkg --configure -a
  run_step --soft "Fixing broken dependencies" apt-get -f install "${APT_OPTS[@]}"
  if out_of_memory; then
    memory_help
    die "The container ran out of memory. Give it more memory, then run the script again: it will finish the interrupted installation."
  fi
  run_step "$msg (retry)" "$@"
}

# --------------------------------------------------------------------------
# 1. Package lists
# --------------------------------------------------------------------------
section "Updating package lists"
run_step "Updating package lists" apt-get update -q -o APT::Status-Fd=3 "${APT_LOCK[@]}"

# Repair a package system left broken, e.g. by an interrupted or failed run:
# half-installed packages (dpkg --audit) or missing dependencies (apt-get check).
# This runs after the update, because missing packages must be downloaded.
packages_healthy() { [[ -z "$(dpkg --audit 2>/dev/null)" ]] && apt-get check >/dev/null 2>&1; }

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
    apt_step "Repairing broken packages" apt-get -f install "${APT_OPTS[@]}"
  fi
  # Packages interrupted while unpacking can only be fixed by reinstalling them
  mapfile -t BROKEN < <(broken_packages)
  if [[ ${#BROKEN[@]} -gt 0 ]]; then
    detail "Damaged packages: ${BROKEN[*]}"
    apt_step "Reinstalling damaged packages" apt-get install --reinstall "${APT_OPTS[@]}" "${BROKEN[@]}"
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
  UPGRADABLE=$(apt-get -s full-upgrade 2>/dev/null | grep -c '^Inst ' || true)
  if [[ "${UPGRADABLE:-0}" -eq 0 ]]; then
    ok "System already up to date."
    STEP_TIMES+=("$(printf '%-34s %s' "System upgrade" "already up to date")")
  else
    detail "$UPGRADABLE packages to upgrade"
    check_space "the upgrade" full-upgrade
    apt_step "Upgrading the system" apt-get full-upgrade "${APT_OPTS[@]}"
  fi
fi

# Answer interactive debconf questions in advance
debconf-set-selections <<'EOF' 2>/dev/null || true
iperf3 iperf3/start_daemon boolean false
wireshark-common wireshark-common/install-setuid boolean false
EOF

# --------------------------------------------------------------------------
# 3. Packages
# --------------------------------------------------------------------------
section "Installing packages"

# Every package that has an installation candidate, in a single apt call
declare -A AVAILABLE=()
load_available() {
  local p
  while read -r p; do AVAILABLE[$p]=1; done < <(
    apt-cache policy "$@" 2>/dev/null | awk '
      /^[^ ].*:$/   { name = substr($0, 1, length($0) - 1); sub(/:.*/, "", name) }
      /Candidate:/  { if ($2 != "(none)") print name }'
  )
}
pkg_available() { [[ -n "${AVAILABLE[$1]+x}" ]]; }

TO_INSTALL=()
SKIPPED=()
check_group() {
  local name="$1"; shift
  local found=0 total=0 p
  for p in "$@"; do
    total=$((total + 1))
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
load_available "${ALL_PKGS[@]}"
for g in "${SELECTED[@]}"; do
  # shellcheck disable=SC2086
  check_group "$g" ${GROUPS_PKGS[$g]}
done
if [[ -n "${EXTRA_PACKAGES:-}" ]]; then
  # shellcheck disable=SC2086
  check_group "extra" $EXTRA_PACKAGES
fi
if [[ ${#SKIPPED[@]} -gt 0 ]]; then warn "Not available on this release, skipped: ${SKIPPED[*]}"; fi

NEW_PKGS=$(apt-get -s install --no-install-recommends "${TO_INSTALL[@]}" 2>/dev/null | grep -c '^Inst ' || true)
# Also count packages present but not fully installed: dpkg state other than
# "ii" (installed) or "un" (not installed, already counted above)
NOT_OK=$(dpkg-query -W -f='${db:Status-Abbrev}\n' "${TO_INSTALL[@]}" 2>/dev/null | grep -cvE '^(ii|un)' || true)
NEW_PKGS=$(( ${NEW_PKGS:-0} + NOT_OK ))
if [[ "${NEW_PKGS:-0}" -eq 0 ]]; then
  ok "All selected packages are already installed."
  STEP_TIMES+=("$(printf '%-34s %s' "Packages" "already installed")")
else
  detail "$NEW_PKGS packages to install (dependencies included)"
  check_space "the packages" install --no-install-recommends "${TO_INSTALL[@]}"
  apt_step "Installing packages" apt-get install "${APT_OPTS[@]}" --no-install-recommends "${TO_INSTALL[@]}"
fi

# --------------------------------------------------------------------------
# 4. Official Ookla Speedtest CLI, installed as 'speedtest-ookla' so it
#    does not clash with Debian's 'speedtest-cli'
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
    OOKLA_URL="https://install.speedtest.net/app/cli/ookla-speedtest-${OOKLA_VERSION}-linux-${OOKLA_ARCH}.tgz"
    detail "$OOKLA_URL"
    run_step --soft "Downloading Ookla Speedtest" \
      curl -fSL --retry 3 --connect-timeout 15 --max-time 300 "$OOKLA_URL" -o "$OOKLA_TMP/ookla.tgz"
    if [[ -s "$OOKLA_TMP/ookla.tgz" ]] && tar -xzf "$OOKLA_TMP/ookla.tgz" -C "$OOKLA_TMP" speedtest >>"$LOG_FILE" 2>&1; then
      # The binary goes in its own folder; 'speedtest-ookla' is a small wrapper
      # that sets HOME when it is missing (e.g. in a shell opened with
      # 'pct enter'): without HOME, Ookla's CLI crashes with
      # "basic_string::_M_construct null not valid"
      install -d /usr/local/lib/speedtest-ookla
      install -m 0755 "$OOKLA_TMP/speedtest" /usr/local/lib/speedtest-ookla/speedtest
      cat >/usr/local/bin/speedtest-ookla <<'EOF'
#!/bin/sh
# Wrapper for the official Ookla Speedtest CLI (installed by setup-sandbox.sh).
# Ookla's CLI keeps its settings in ~/.config/ookla and crashes when HOME is
# not set, as in shells opened with 'pct enter': set it from the user database.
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
      warn "Ookla Speedtest not installed (Debian's 'speedtest-cli' is still available)."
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
if [[ -f /etc/locale.gen ]] && ! grep -qi '^en_US\.utf-\?8$' <<<"$LOCALES"; then
  sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
  run_step --soft "Generating locale en_US.UTF-8" timeout 180 locale-gen
else
  ok "Locale en_US.UTF-8 already available."
fi

if [[ "$TARGET_TZ" == "$SYSTEM_TZ" ]]; then
  ok "Time zone: $SYSTEM_TZ (unchanged)."
elif [[ -f "/usr/share/zoneinfo/$TARGET_TZ" ]]; then
  ln -sf "/usr/share/zoneinfo/$TARGET_TZ" /etc/localtime
  echo "$TARGET_TZ" >/etc/timezone
  ok "Time zone set to $TARGET_TZ ($TZ_SOURCE)."
else
  warn "Unknown time zone '$TARGET_TZ', system left on $SYSTEM_TZ."
fi

# vnStat: start collecting traffic statistics. --no-block queues the start
# without waiting for it, so a slow service never blocks the script.
if command -v vnstatd >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
  info "Enabling vnStat traffic monitoring..."
  run_step --soft "Enabling vnStat service" timeout 30 systemctl enable vnstat
  run_step --soft "Starting vnStat service" timeout 30 systemctl restart --no-block vnstat
fi

# HOME: shells opened with 'pct enter' may start without HOME, which breaks
# programs that keep settings in the home folder (e.g. Ookla's CLI).
# Set it in every new shell, only when it is missing:
#   - /etc/profile.d/sandbox-home.sh  -> login shells
#   - a marked block in /etc/bash.bashrc -> interactive bash shells
info "Making sure every shell has HOME set..."
# shellcheck disable=SC2016  # kept literal: it is expanded later, in each new shell
HOME_SNIPPET='if [ -z "${HOME:-}" ]; then HOME="$(getent passwd "$(id -u)" | cut -d: -f6)"; [ -n "$HOME" ] || HOME=/root; export HOME; fi'
printf '%s\n%s\n' "# Set HOME when missing (e.g. 'pct enter'). Added by setup-sandbox.sh" "$HOME_SNIPPET" \
  >/etc/profile.d/sandbox-home.sh
if [[ -f /etc/bash.bashrc ]] && ! grep -q '>>> proxmox-lxc-sandbox: HOME >>>' /etc/bash.bashrc; then
  printf '\n%s\n%s\n%s\n' "# >>> proxmox-lxc-sandbox: HOME >>>" "$HOME_SNIPPET" "# <<< proxmox-lxc-sandbox: HOME <<<" \
    >>/etc/bash.bashrc
fi
ok "HOME is set automatically in new shells (takes effect in the next shell)."

info "Installing helper command 'sandbox-info'..."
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
echo "Try: speedtest-ookla | speedtest-find <city> | mtr 1.1.1.1 | iperf3 -c <server> | nmap -sn <subnet>"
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
  command -v "$cmd" >/dev/null 2>&1 || { echo "speedtest-find needs '$cmd': apt-get install -y $cmd" >&2; exit 1; }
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
fi

# --------------------------------------------------------------------------
# 6. Cleanup and summary
# --------------------------------------------------------------------------
section "Cleaning up"
run_step --soft "Removing unused packages" timeout 600 apt-get autoremove "${APT_OPTS[@]}"
run_step --soft "Cleaning APT cache" timeout 120 apt-get clean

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
info "Finished: $(date '+%A %Y-%m-%d %H:%M:%S %Z (UTC%:z)')"
info "Run 'sandbox-info' for an overview of the container."
info "Tools guide: https://github.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/blob/main/docs/TOOLS.md"
info "Full log: $LOG_FILE"
if [[ -f /var/run/reboot-required ]]; then
  warn "A reboot is recommended (pct reboot <CTID> from the Proxmox host)."
fi
