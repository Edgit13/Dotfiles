#!/usr/bin/env bash
#
# install.sh — повний бутстрап Dotfiles.
#
# Adaptive to the OS:
#   * NixOS                  -> native flake installer: live ISO (partition + nixos-install)
#                               or installed system (generate /etc/nixos/flake.nix + nixos-rebuild).
#   * Arch-based (Arch/EndeavourOS/Manjaro/CachyOS/...) -> pacman + yay + sync.sh.
#   * Debian/Ubuntu, Fedora, openSUSE, Gentoo -> generic path: packages are installed ONE BY ONE,
#     whatever is missing from the distro repos (quickshell, MangoWM, awww, matugen...) is listed
#     at the end as "install manually" instead of aborting.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/Edgit13/Dotfiles/master/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --quickstart
#   # or:
#   git clone https://github.com/Edgit13/Dotfiles.git ~/Dotfiles
#   cd ~/Dotfiles && ./install.sh
#
# Requires: x86_64 with 2 cores, 4 GB RAM and ~30 GB free disk. 2 GB works with
# swap/zram but builds of yay and matugen will swap; the installer warns and
# caps build jobs on low-RAM machines.
#
# Flags:
#   --auto|--quickstart no questions (NixOS disk erase still needs explicit consent)
#   --yes               alias of --auto
#   --minimal           skip optional apps (vlc, nautilus, dolphin, firefox, flatpak, ...)
#   --no-deps           skip packages, only deploy configs (sync.sh) and finishing steps
#   --dry-run           show what would happen, change nothing (not for NixOS)
#   --restore           undo: remove our symlinks and put back the latest ~/.config-backup-*
#   --hardware [--json] print the detected hardware profile and exit
#   --nvidia=open|proprietary|none   NVIDIA driver (default: ask, or open in --auto)
#   --no-tweaks         skip optional tuning (zram, sysctl, I/O scheduler, fstrim, PPD, bluetooth)
#   --with=a,b          enable optional groups, --without=a,b disable them
#                       (files browsers media terminals shell gaming flatpak bluetooth ocr ai)
#   --disk=<dev>        target disk for NixOS auto-install
#   --user=<name>       user to create (NixOS)
#   --password=<pass>   initial password (NixOS)
#
# Every run writes a log and a machine-readable report:
#   ~/.local/state/edots/install-<timestamp>.log
#   ~/.local/state/edots/install-report.json
#
set -uo pipefail

REPO_URL="https://github.com/Edgit13/Dotfiles.git"
REPO_DIR="${EDOTS_DIR:-$HOME/Dotfiles}"

# ── Flags ──
AUTO=0
DRY=0; MINIMAL=0; NODEPS=0; RESTORE=0; TWEAKS=1
SHOW_HW=0; JSON_OUT=0; NVIDIA_MODE="auto"
RUN_MODE=""
PICK_FM=""; PICK_BROWSER=""; PICK_TERM=""; PICK_IDE=""; PICK_MEDIA=""; PICK_BAR_STYLE=""
DISK_ARG=""
WITH_LIST=""; WITHOUT_LIST=""
USER_NAME="${USER:-user}"
USER_PASS=""
ERASE_DISK=0
for a in "$@"; do
  case "$a" in
    --auto|--quickstart|--yes|-y) AUTO=1 ;;
    --dry-run)    DRY=1 ;;
    --minimal)    MINIMAL=1 ;;
    --no-deps)    NODEPS=1 ;;
    --restore)    RESTORE=1 ;;
    --fix|--resume)   RUN_MODE="fix" ;;
    --update|--upgrade) RUN_MODE="update" ;;
    --reinstall)  RUN_MODE="install" ;;
    --fm=*)       PICK_FM="${a#--fm=}" ;;
    --browser=*)  PICK_BROWSER="${a#--browser=}" ;;
    --term=*)     PICK_TERM="${a#--term=}" ;;
    --ide=*)      PICK_IDE="${a#--ide=}" ;;
    --media=*)    PICK_MEDIA="${a#--media=}" ;;
    --bar-style=*) PICK_BAR_STYLE="${a#--bar-style=}" ;;
    --hardware)   SHOW_HW=1 ;;
    --json)       JSON_OUT=1 ;;
    --no-tweaks)  TWEAKS=0 ;;
    --nvidia=*)   NVIDIA_MODE="${a#--nvidia=}" ;;
    --no-nvidia)  NVIDIA_MODE="none" ;;
    --with=*)     WITH_LIST="${WITH_LIST:+$WITH_LIST,}${a#--with=}" ;;
    --without=*)  WITHOUT_LIST="${WITHOUT_LIST:+$WITHOUT_LIST,}${a#--without=}" ;;
    --disk=*)     DISK_ARG="${a#--disk=}" ;;
    --erase-disk) ERASE_DISK=1 ;;
    --user=*)     USER_NAME="${a#--user=}" ;;
    --password=*) USER_PASS="${a#--password=}" ;;
    -h|--help)
      cat <<EOF
Usage: $0 [--auto|--quickstart] [--fix|--update|--reinstall] [--minimal] [--no-deps]
          [--dry-run] [--restore] [--hardware [--json]] [--nvidia=open|proprietary|none]
          [--no-tweaks] [--disk=/dev/nvme0n1] [--erase-disk] [--user=name]
          [--password=pass]

  --auto           skip prompts; disk install still needs --disk and --erase-disk
  --fix, --resume  repair/resume: install missing/failed items and re-sync configs
  --update         pull latest Dotfiles, update system + AUR packages, re-sync configs
  --reinstall      run full fresh installation even if already installed
  --fm=<name>      file manager: nautilus, edots-files, dolphin, yazi, none
  --browser=<name> browser: firefox, zen, chromium, brave, none
  --term=<name>    terminal: kitty, ghostty, alacritty, none
  --ide=<name>     IDE / editor: neovim, vscode, zed, cursor, none
  --media=<name>   media player: vlc, mpv, none
  --bar-style=<s>  bar style: full, pill, islands, nothing, punktum
  --minimal        skip optional apps (vlc, alacritty, ghostty, flatpak, ...)
  --no-deps        do not install packages, only deploy configs
  --dry-run        print the plan, change nothing (not for NixOS)
  --restore        remove our symlinks and restore the latest ~/.config-backup-*
  --hardware       print CPU, GPU, memory, disk and tuning, then exit
  --json           with --hardware: emit JSON instead of text
  --nvidia=...     NVIDIA driver: open (Turing+), proprietary (older), none
  --no-tweaks      skip zram, sysctl, I/O scheduler, fstrim, power-profiles-daemon, bluetooth
  --with=a,b       enable optional groups: files browsers media terminals shell gaming
                   flatpak bluetooth ocr ai   (--without=a,b disables them)
  --disk=<dev>     target disk for NixOS guided install (for example /dev/nvme0n1)
  --erase-disk     allow --auto to erase the explicitly selected disk
  --user=<name>    initial user name (NixOS)
  --password=<p>   initial password (prefer hidden prompt or EDOTS_PASSWORD)

Env fallbacks:
  EDOTS_AUTO=1 EDOTS_MODE=install|fix|update EDOTS_DISK=/dev/sda EDOTS_USER=user $0
  EDOTS_ERASE_DISK=1 EDOTS_PASSWORD=... EDOTS_NVIDIA=open|proprietary|none
  EDOTS_NO_TWEAKS=1
EOF
      exit 0 ;;
  esac
done
[ "${EDOTS_AUTO:-0}" = "1" ]      && AUTO=1
[ -n "${EDOTS_MODE:-}" ]          && RUN_MODE="$EDOTS_MODE"
[ -n "${EDOTS_DISK:-}" ]          && DISK_ARG="$EDOTS_DISK"
[ "${EDOTS_ERASE_DISK:-0}" = "1" ] && ERASE_DISK=1
[ -n "${EDOTS_USER:-}" ]          && USER_NAME="$EDOTS_USER"
[ -n "${EDOTS_PASSWORD:-}" ]      && USER_PASS="$EDOTS_PASSWORD"
[ -n "${EDOTS_NVIDIA:-}" ]        && NVIDIA_MODE="$EDOTS_NVIDIA"
[ "${EDOTS_NO_TWEAKS:-0}" = "1" ] && TWEAKS=0
[ -n "${EDOTS_FM:-}" ]            && PICK_FM="$EDOTS_FM"
[ -n "${EDOTS_BROWSER:-}" ]       && PICK_BROWSER="$EDOTS_BROWSER"
[ -n "${EDOTS_TERM:-}" ]          && PICK_TERM="$EDOTS_TERM"
[ -n "${EDOTS_IDE:-}" ]           && PICK_IDE="$EDOTS_IDE"
[ -n "${EDOTS_MEDIA:-}" ]         && PICK_MEDIA="$EDOTS_MEDIA"
[ -n "${EDOTS_BAR_STYLE:-}" ]     && PICK_BAR_STYLE="$EDOTS_BAR_STYLE"

# ─────────────────────────── terminal UI ────────────────────────
UI_TTY=0; [ -t 1 ] && UI_TTY=1
case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
  *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) UI_UTF8=1 ;;
  *) UI_UTF8=0 ;;
esac
UI_COLS=76
if [ "$UI_TTY" = 1 ]; then
  UI_COLS=$(tput cols 2>/dev/null || echo 76)
  case "$UI_COLS" in ''|*[!0-9]*) UI_COLS=76 ;; esac
  [ "$UI_COLS" -gt 76 ] && UI_COLS=76
  [ "$UI_COLS" -lt 50 ] && UI_COLS=50
fi
if [ "$UI_TTY" = 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != "dumb" ]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'
  C_MAGENTA=$'\033[35m'; C_BLUE=$'\033[34m'
  case "${TERM:-}:${COLORTERM:-}" in
    *256color*|*:truecolor|*:24bit) C_ACCENT=$'\033[38;5;141m'; C_ACCENT2=$'\033[38;5;81m' ;;
    *) C_ACCENT=$C_MAGENTA; C_ACCENT2=$C_CYAN ;;
  esac
else
  C_RESET=''; C_BOLD=''; C_DIM=''; C_CYAN=''; C_GREEN=''; C_YELLOW=''; C_RED=''; C_MAGENTA=''; C_BLUE=''; C_ACCENT=''; C_ACCENT2=''
fi
if [ "$UI_UTF8" = 1 ]; then
  I_OK="✓"; I_WARN="!"; I_ERR="✗"; I_INFO="·"; I_STEP="▸"; I_ARROW="›"; I_LOGO="◆"; I_RULE="─"
  I_DOT="●"; I_EMPTY="○"
  B_TL="╭"; B_TR="╮"; B_BL="╰"; B_BR="╯"; B_V="│"
  B_FULL="█"; B_EMPTY="░"
  SPIN_FRAMES=("⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧" "⠇" "⠏")
else
  I_OK="+"; I_WARN="!"; I_ERR="x"; I_INFO="-"; I_STEP=">"; I_ARROW=">"; I_LOGO="*"; I_RULE="-"
  I_DOT="*"; I_EMPTY="o"
  B_TL="+"; B_TR="+"; B_BL="+"; B_BR="+"; B_V="|"
  B_FULL="#"; B_EMPTY="."
  SPIN_FRAMES=("|" "/" "-" "\\")
fi

# Everything on screen is mirrored to a log (colours/spinner frames are stripped on exit);
# a future assistant can read the log and the JSON reports back.
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/edots"
mkdir -p "$STATE_DIR" 2>/dev/null || STATE_DIR="${TMPDIR:-/tmp}"
LOG_FILE="$STATE_DIR/install-$(date +%Y%m%d-%H%M%S).log"
START_TS=$SECONDS; START_ISO="$(date -Is 2>/dev/null || date)"
REPORT_ON=0; SUDO_KA_PID=""
if [ "$SHOW_HW" -eq 0 ] && command -v tee >/dev/null 2>&1; then
  exec > >(tee -a "$LOG_FILE") 2>&1
  ln -sf "$LOG_FILE" "$STATE_DIR/latest.log" 2>/dev/null || true
else
  LOG_FILE=""
fi

c_info() { printf '%s%s%s %s\n' "$C_CYAN" "$I_INFO" "$C_RESET" "$*"; }
c_warn() { printf '%s%s%s %s\n' "$C_YELLOW" "$I_WARN" "$C_RESET" "$*"; }
c_err()  { printf '%s%s%s %s\n' "$C_RED" "$I_ERR" "$C_RESET" "$*"; }
c_ok()   { printf '%s%s%s %s\n' "$C_GREEN" "$I_OK" "$C_RESET" "$*"; }
c_dim()  { printf '%s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }

fmt_time() { printf '%dm%02ds' $(( $1 / 60 )) $(( $1 % 60 )); }
_rule() {
  local w="${1:-$((UI_COLS - 2))}" i s=""
  for ((i = 0; i < w; i++)); do s+="$I_RULE"; done
  printf '%s' "$s"
}
hr() { printf '%s  %s%s\n' "$C_DIM" "$(_rule $((UI_COLS - 2)))" "$C_RESET"; }
kv() { printf '  %s%s%s %s%-9s%s %s\n' "$C_DIM" "$B_V" "$C_RESET" "$C_DIM" "$1" "$C_RESET" "$2"; }

box_top() {
  local title="${1:-}"
  if [ -n "$title" ]; then
    local pad=$(( UI_COLS - 7 - ${#title} ))
    [ "$pad" -lt 2 ] && pad=2
    printf '  %s%s%s%s %s%s%s %s%s%s%s\n' \
      "$C_DIM" "$B_TL" "$I_RULE" "$C_RESET" \
      "$C_BOLD$C_ACCENT2" "$title" "$C_RESET" \
      "$C_DIM" "$(_rule "$pad")" "$B_TR" "$C_RESET"
  else
    printf '  %s%s%s%s%s\n' "$C_DIM" "$B_TL" "$(_rule $((UI_COLS - 4)))" "$B_TR" "$C_RESET"
  fi
}
box_kv()  { printf '  %s%s%s %s%-9s%s %s\n' "$C_DIM" "$B_V" "$C_RESET" "$C_DIM" "$1" "$C_RESET" "$2"; }
box_line(){ printf '  %s%s%s %s\n' "$C_DIM" "$B_V" "$C_RESET" "$*"; }
box_bot() { printf '  %s%s%s%s%s\n' "$C_DIM" "$B_BL" "$(_rule $((UI_COLS - 4)))" "$B_BR" "$C_RESET"; }

# ── Polished installer TUI (Ryoku / Omarchy-inspired) ──
tui_clear() {
  [ "$UI_TTY" = 1 ] && printf '\033[2J\033[H'
}

tui_header() {
  local title="$1" step="${2:-0}" total="${3:-0}"
  local status=""
  [ "$total" -gt 0 ] && status="$(printf '%02d/%02d' "$step" "$total")"
  [ "$UI_TTY" = 1 ] && printf '\033[2J\033[H'
  printf '\n  %s%sEDOTS%s  %s·  NIXOS INSTALLER%s\n' "$C_BOLD$C_ACCENT" "$I_LOGO" "$C_RESET" "$C_DIM" "$C_RESET"
  printf '  %s%s%s\n' "$C_DIM" "$(_rule $((UI_COLS - 4)))" "$C_RESET"
  printf '  %s%s%s%s\n\n' "$C_BOLD$C_ACCENT2" "$title" "$C_RESET" "${status:+  $C_DIM$status$C_RESET}"
}

tui_steps() {
  local current="$1"
  local labels=(Environment Apps Components Review)
  local i label mark
  printf '  '
  for i in "${!labels[@]}"; do
    label="${labels[$i]}"
    if [ "$i" -eq "$current" ]; then
      mark="${C_ACCENT2}${I_DOT}${C_RESET}"
      printf '%s %s%s%s' "$mark" "$C_BOLD" "$label" "$C_RESET"
    elif [ "$i" -lt "$current" ]; then
      printf '%s %s%s%s' "${C_GREEN}${I_OK}${C_RESET}" "$C_DIM" "$label" "$C_RESET"
    else
      printf '%s %s%s%s' "${C_DIM}${I_EMPTY}${C_RESET}" "$C_DIM" "$label" "$C_RESET"
    fi
    [ "$i" -lt $((${#labels[@]} - 1)) ] && printf '   '
  done
  printf '\n\n'
}

tui_footer() {
  printf '\n  %s↑/↓%s navigate   %sEnter%s confirm   %sEsc%s cancel\n' \
    "$C_ACCENT2" "$C_RESET" "$C_ACCENT2" "$C_RESET" "$C_DIM" "$C_RESET"
}

FAILED=(); PKG_INSTALLED=(); PKG_PRESENT=(); PKG_SKIPPED=()
STEP_NO=0; STEP_TOTAL=0
section() {
  STEP_NO=$((STEP_NO + 1))
  local n="$STEP_NO" t pad
  [ "$STEP_TOTAL" -gt 0 ] && n=$(printf '%02d/%02d' "$STEP_NO" "$STEP_TOTAL")
  t="$(fmt_time $(( SECONDS - START_TS )))"
  pad=$(( UI_COLS - 12 - ${#n} - ${#1} - ${#t} ))
  [ "$pad" -lt 2 ] && pad=2
  printf '\n  %s%s%s %s[%s]%s %s%s%s %s%s %s%s\n' \
    "$C_ACCENT" "$I_STEP" "$C_RESET" \
    "$C_DIM" "$n" "$C_RESET" \
    "$C_BOLD" "$1" "$C_RESET" \
    "$C_DIM" "$(_rule "$pad")" "$t" "$C_RESET"
}

# ── progress bar + spinner ──
_bar() {  # _bar <cur> <total> <width>
  local cur="$1" tot="$2" w="${3:-22}" f e i s=""
  [ "$tot" -gt 0 ] || tot=1
  f=$(( cur * w / tot )); [ "$f" -gt "$w" ] && f=$w
  e=$(( w - f ))
  for ((i = 0; i < f; i++)); do s+="$B_FULL"; done
  for ((i = 0; i < e; i++)); do s+="$B_EMPTY"; done
  printf '%s' "$s"
}

PKG_I=0; PKG_TOTAL=0
pkg_begin() { PKG_I=0; PKG_TOTAL="${1:-0}"; }
_pkg_draw() {  # _pkg_draw <label> <frame> <secs>
  local d=$(( PKG_I - 1 )) pct=0
  [ "$d" -lt 0 ] && d=0
  [ "$PKG_TOTAL" -gt 0 ] && pct=$(( d * 100 / PKG_TOTAL ))
  printf '\r\033[K  %s%s%s %s%3d%%%s %s%d/%d%s  %-26.26s %s%s %ds%s' \
    "$C_ACCENT" "$(_bar "$d" "$PKG_TOTAL" 22)" "$C_RESET" \
    "$C_BOLD" "$pct" "$C_RESET" "$C_DIM" "$PKG_I" "$PKG_TOTAL" "$C_RESET" \
    "$1" "$C_CYAN" "$2" "${3:-0}" "$C_RESET"
}
pkg_tick() {
  PKG_I=$((PKG_I + 1))
  if [ "$UI_TTY" = 1 ] && [ "$PKG_TOTAL" -gt 0 ]; then
    _pkg_draw "$1" "${SPIN_FRAMES[0]}" 0
  else
    printf '  [%d/%d] %s\n' "$PKG_I" "$PKG_TOTAL" "$1"
  fi
}
pkg_note() { [ "$UI_TTY" = 1 ] && printf '\r\033[K'; c_warn "$*"; }
pkg_end()  { [ "$UI_TTY" = 1 ] && printf '\r\033[K'; }

# Run noisy commands into the log; the screen only shows progress.
log_cmd() {
  if [ -n "${LOG_FILE:-}" ]; then "$@" >>"$LOG_FILE" 2>&1; else "$@" >/dev/null 2>&1; fi
}

# pkg_run <label> cmd...   (after pkg_tick: animates the same progress line)
pkg_run() {
  local label="$1"; shift
  if [ "$UI_TTY" != 1 ] || [ "$DRY" = 1 ]; then log_cmd "$@"; return $?; fi
  "$@" </dev/null >>"${LOG_FILE:-/dev/null}" 2>&1 &
  local pid=$! i=0 t0=$SECONDS rc
  while kill -0 "$pid" 2>/dev/null; do
    _pkg_draw "$label" "${SPIN_FRAMES[$(( i % ${#SPIN_FRAMES[@]} ))]}" "$(( SECONDS - t0 ))"
    i=$((i + 1)); sleep 0.1
  done
  wait "$pid"; rc=$?
  return $rc
}

# run_spin <label> cmd...   (single long command with a spinner and timer)
run_spin() {
  local label="$1"; shift
  if [ "$UI_TTY" != 1 ]; then c_info "$label..."; log_cmd "$@"; return $?; fi
  if [ "$DRY" = 1 ]; then "$@"; return $?; fi
  "$@" </dev/null >>"${LOG_FILE:-/dev/null}" 2>&1 &
  local pid=$! i=0 t0=$SECONDS rc
  while kill -0 "$pid" 2>/dev/null; do
    printf '\r\033[K  %s%s%s %s %s%s%s' "$C_CYAN" "${SPIN_FRAMES[$(( i % ${#SPIN_FRAMES[@]} ))]}" "$C_RESET" \
      "$label" "$C_DIM" "$(fmt_time $(( SECONDS - t0 )))" "$C_RESET"
    i=$((i + 1)); sleep 0.1
  done
  wait "$pid"; rc=$?
  printf '\r\033[K'
  [ "$rc" -eq 0 ] && c_ok "$label" || c_warn "$label — failed (see log)"
  return $rc
}

# ── read from the terminal even when the script itself comes through a pipe (curl | bash) ──
# ── read from the terminal even when the script itself comes through a pipe (curl | bash) ──
rd() {  # rd "prompt" VAR
  local _p="$1" _v="$2" _a=""
  if [ -t 0 ]; then read -r -p "$_p" _a || _a=""
  elif [ -r /dev/tty ]; then read -r -p "$_p" _a </dev/tty || _a=""
  fi
  printf -v "$_v" '%s' "$_a"
}

# ── dry-run: mutating commands become no-ops that only print what they would do ──
c_dry() { printf '%s  DRY: %s%s\n' "$C_DIM" "$*" "$C_RESET"; }
if [ "$DRY" = 1 ]; then
  for _c in sudo yay paru git curl wget fc-cache systemctl npm makepkg cc mkdir mv rm cp ln chmod cargo; do
    eval "$_c() { c_dry \"$_c \$*\"; return 0; }"
  done
  c_warn "dry-run: nothing will be changed"
fi

MANUAL=()   # пакети, яких нема в репозиторіях дистрибутива — користувач ставить вручну

# ── Conflict resolution: [S]kip / [A]ppend / [O]verwrite ──
ask_conflict() {
  local path="$1" default="${2:-skip}" a
  if [ "$AUTO" = "1" ]; then echo "$default"; return; fi
  while true; do
    rd "  '$path' exists — [S]kip / [A]ppend / [O]verwrite? [S/a/o]: " a
    case "$a" in
      [Aa]*)  echo "append";    return ;;
      [Oo]*)  echo "overwrite"; return ;;
      [Ss]*|"") echo "skip";    return ;;
      *) c_warn "Enter s, a or o." ;;
    esac
  done
}

# ─────────────────────────── hardware profile ───────────────────────────
HW_ARCH=""; HW_KERNEL=""; HW_DISTRO="Linux"
HW_CPU_VENDOR=""; HW_CPU_MODEL=""; HW_CORES=1; HW_THREADS=1
HW_RAM_MB=0; HW_SWAP_MB=0
HW_DISK_KIND="unknown"; HW_DISK_FREE_GB=0; HW_DISK_TOTAL_GB=0
HW_LAPTOP=0; HW_VM=0; HW_UEFI=0
HW_GPU_NAMES=""; hw_gpu_vendors=()
MICROCODE_PKG=""; GPU_PKG_SUMMARY=""; BUILD_JOBS=1
TWEAK_ZRAM=0; TWEAK_TRIM=0; TWEAK_PPD=0; TWEAK_BT=0
TWEAK_SYSCTL=0; TWEAK_IOSCHED=0; TWEAK_THERMAL=0; TWEAK_NVIDIA=0
HW_VM_KIND=""; HW_AVX2=0; HW_VRAM_MB=0; HW_TIER="mid"; HW_EFFECTS="balanced"
HW_LLM_MODEL=""; HW_LLM_SIZE=""; HW_LLM_BUDGET_MB=0; HW_LLM_ACCEL="cpu"
HW_ZRAM_MAX_RAM_MB=16500; HW_PKGS=(); HW_PKGS_GEN=(); MICROCODE_LABEL=""

detect_hardware() {
  HW_ARCH="$(uname -m 2>/dev/null || echo unknown)"
  HW_KERNEL="$(uname -r 2>/dev/null || echo unknown)"
  HW_DISTRO="$( . /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-${NAME:-Linux}}" )"

  local k v key
  while IFS=':' read -r k v; do
    key="${k//[[:space:]]/}"          # "model name\t" -> "modelname"
    case "$key" in
      vendor_id) [ -z "$HW_CPU_VENDOR" ] && HW_CPU_VENDOR="${v# }" ;;
      modelname) [ -z "$HW_CPU_MODEL" ]  && HW_CPU_MODEL="${v# }" ;;
    esac
  done < /proc/cpuinfo 2>/dev/null

  HW_THREADS=$(nproc --all 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)
  case "$HW_THREADS" in ''|*[!0-9]*) HW_THREADS=1 ;; esac
  HW_CORES="$HW_THREADS"
  if command -v lscpu >/dev/null 2>&1; then
    local cores
    cores=$(lscpu -p=CORE,SOCKET 2>/dev/null | grep -v '^#' | sort -u | wc -l)
    [ "${cores:-0}" -ge 1 ] 2>/dev/null && HW_CORES="$cores"
  fi

  HW_RAM_MB=$(awk '/^MemTotal:/ {printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)
  HW_SWAP_MB=$(awk '/^SwapTotal:/ {printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)
  case "$HW_RAM_MB" in ''|*[!0-9]*) HW_RAM_MB=0 ;; esac
  case "$HW_SWAP_MB" in ''|*[!0-9]*) HW_SWAP_MB=0 ;; esac

  hw_gpu_vendors=(); HW_GPU_NAMES=""
  local line
  if command -v lspci >/dev/null 2>&1; then
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      line="${line#*: }"
      HW_GPU_NAMES="${HW_GPU_NAMES:+$HW_GPU_NAMES · }${line}"
      case "$line" in
        *Intel*)    hw_gpu_vendors+=(intel) ;;
        *AMD*|*ATI*) hw_gpu_vendors+=(amd) ;;
        *NVIDIA*)   hw_gpu_vendors+=(nvidia) ;;
      esac
    done < <(lspci 2>/dev/null | grep -Ei 'VGA compatible|3D controller|Display controller')
  else
    local f
    for f in /sys/class/drm/card[0-9]/device/vendor; do
      [ -r "$f" ] || continue
      case "$(cat "$f" 2>/dev/null)" in
        0x8086)        hw_gpu_vendors+=(intel);  HW_GPU_NAMES="${HW_GPU_NAMES:+$HW_GPU_NAMES · }Intel" ;;
        0x1002|0x1022) hw_gpu_vendors+=(amd);    HW_GPU_NAMES="${HW_GPU_NAMES:+$HW_GPU_NAMES · }AMD" ;;
        0x10de)        hw_gpu_vendors+=(nvidia); HW_GPU_NAMES="${HW_GPU_NAMES:+$HW_GPU_NAMES · }NVIDIA" ;;
      esac
    done
  fi
  local out=() gfx
  for gfx in "${hw_gpu_vendors[@]}"; do
    case " ${out[*]} " in *" $gfx "*) ;; *) out+=("$gfx") ;; esac
  done
  hw_gpu_vendors=("${out[@]}")

  HW_LAPTOP=0
  compgen -G "/sys/class/power_supply/BAT*" >/dev/null 2>&1 && HW_LAPTOP=1
  if [ "$HW_LAPTOP" -eq 0 ] && [ -r /sys/class/dmi/id/chassis_type ]; then
    case "$(cat /sys/class/dmi/id/chassis_type 2>/dev/null)" in 8|9|10|14) HW_LAPTOP=1 ;; esac
  fi

  HW_VM=0
  command -v systemd-detect-virt >/dev/null 2>&1 \
    && systemd-detect-virt --vm --quiet >/dev/null 2>&1 && HW_VM=1

  HW_VM_KIND=""
  [ "$HW_VM" -eq 1 ] && HW_VM_KIND="$(systemd-detect-virt --vm 2>/dev/null || true)"

  HW_UEFI=0; [ -d /sys/firmware/efi ] && HW_UEFI=1

  local root_src root_base rot
  HW_DISK_KIND="unknown"
  root_src=$(findmnt -n -o SOURCE / 2>/dev/null || true)
  root_src="${root_src%%\[*}"
  root_base=$(lsblk -no PKNAME "$root_src" 2>/dev/null | head -1 || true)
  [ -n "$root_base" ] || root_base=$(basename "${root_src:-unknown}")
  if [[ "$root_base" == nvme* ]]; then
    HW_DISK_KIND="nvme"
  elif [ -r "/sys/block/$root_base/queue/rotational" ]; then
    rot=$(cat "/sys/block/$root_base/queue/rotational" 2>/dev/null || echo 1)
    [ "$rot" = 0 ] && HW_DISK_KIND="ssd" || HW_DISK_KIND="hdd"
  fi

  HW_DISK_FREE_GB=$(df -Pk "${HOME:-/}" 2>/dev/null | awk 'NR==2 {printf "%d", $4/1024/1024}')
  HW_DISK_TOTAL_GB=$(df -Pk "${HOME:-/}" 2>/dev/null | awk 'NR==2 {printf "%d", $2/1024/1024}')
  case "$HW_DISK_FREE_GB"  in ''|*[!0-9]*) HW_DISK_FREE_GB=0 ;;  esac
  case "$HW_DISK_TOTAL_GB" in ''|*[!0-9]*) HW_DISK_TOTAL_GB=0 ;; esac

  case "$HW_CPU_VENDOR" in
    GenuineIntel) MICROCODE_PKG="intel-ucode" ;;
    AuthenticAMD) MICROCODE_PKG="amd-ucode" ;;
    *)            MICROCODE_PKG="" ;;
  esac
  # Package name the current distro actually uses (arch keeps the plain name).
  MICROCODE_LABEL="$MICROCODE_PKG"
  if [ -n "$MICROCODE_PKG" ]; then
    case "$HW_CPU_VENDOR" in
      GenuineIntel) MICROCODE_LABEL="$(hw_pkgname microcode-intel)" ;;
      AuthenticAMD) MICROCODE_LABEL="$(hw_pkgname microcode-amd)" ;;
    esac
    [ -n "$MICROCODE_LABEL" ] || MICROCODE_LABEL="$MICROCODE_PKG"
  fi

  BUILD_JOBS=1
  if [ "$HW_RAM_MB" -ge 1536 ]; then BUILD_JOBS=$(( HW_RAM_MB / 1536 )); fi
  [ "$BUILD_JOBS" -gt "$HW_THREADS" ] && BUILD_JOBS=$HW_THREADS
  [ "$BUILD_JOBS" -gt 16 ] && BUILD_JOBS=16
  [ "$BUILD_JOBS" -lt 1 ] && BUILD_JOBS=1

  classify_profile
}

classify_profile() {
  local f b v budget
  HW_AVX2=0; grep -qw avx2 /proc/cpuinfo 2>/dev/null && HW_AVX2=1

  HW_VRAM_MB=0
  for f in /sys/class/drm/card[0-9]/device/mem_info_vram_total; do
    [ -r "$f" ] || continue
    read -r b < "$f" 2>/dev/null || continue
    case "$b" in ''|*[!0-9]*) continue ;; esac
    v=$(( b / 1048576 ))
    [ "$v" -gt "$HW_VRAM_MB" ] && HW_VRAM_MB=$v
  done
  if command -v nvidia-smi >/dev/null 2>&1; then
    v=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -dc '0-9')
    if [ -n "$v" ] && [ "$v" -gt "$HW_VRAM_MB" ]; then HW_VRAM_MB=$v; fi
  fi

  # Tier drives UI effects in the bar and the size of the local model.
  HW_TIER="mid"
  if [ "$HW_RAM_MB" -lt 6144 ] || [ "$HW_THREADS" -lt 4 ]; then HW_TIER="low"
  elif [ "$HW_RAM_MB" -ge 15000 ] && [ "$HW_THREADS" -ge 8 ]; then HW_TIER="high"
  fi
  case "$HW_TIER" in low) HW_EFFECTS="minimal" ;; mid) HW_EFFECTS="balanced" ;; *) HW_EFFECTS="full" ;; esac

  # Local LLM sizing (Q4 quantisation): GPU memory if there is enough, else half of RAM.
  HW_LLM_ACCEL="cpu"
  if [ "$HW_VRAM_MB" -ge 3000 ]; then HW_LLM_ACCEL="gpu"; budget=$(( HW_VRAM_MB - 768 ))
  else budget=$(( HW_RAM_MB / 2 - 1024 )); fi
  [ "$budget" -lt 0 ] && budget=0
  HW_LLM_BUDGET_MB=$budget
  HW_LLM_MODEL=""; HW_LLM_SIZE=""
  if   [ "$budget" -ge 6500 ] && [ "$HW_LLM_ACCEL" = gpu ]; then HW_LLM_MODEL="qwen2.5:7b";   HW_LLM_SIZE="4.7 GB"
  elif [ "$budget" -ge 3000 ]; then HW_LLM_MODEL="qwen2.5:3b";   HW_LLM_SIZE="1.9 GB"
  elif [ "$budget" -ge 1500 ]; then HW_LLM_MODEL="qwen2.5:1.5b"; HW_LLM_SIZE="1.0 GB"
  elif [ "$budget" -ge 700 ];  then HW_LLM_MODEL="qwen2.5:0.5b"; HW_LLM_SIZE="0.4 GB"
  fi
  # CPU without AVX2 is too slow for anything above 1.5B
  if [ "$HW_LLM_ACCEL" = cpu ] && [ "$HW_AVX2" -eq 0 ]; then
    case "$HW_LLM_MODEL" in qwen2.5:3b|qwen2.5:7b) HW_LLM_MODEL="qwen2.5:1.5b"; HW_LLM_SIZE="1.0 GB" ;; esac
  fi
}

hw_machine() {
  local mem_gb=$(( (HW_RAM_MB + 512) / 1024 ))
  printf '%s' "${HW_CPU_MODEL:-unknown CPU}"
  [ -n "$HW_GPU_NAMES" ] && printf ' · %s' "$HW_GPU_NAMES"
  printf ' · %s GB RAM' "$mem_gb"
  [ "$HW_LAPTOP" -eq 1 ] && printf ' · laptop'
  [ "$HW_VM" -eq 1 ] && printf ' · VM'
}

json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"; s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"; s="${s//$'\r'/}"; s="${s//$'\t'/\\t}"
  printf '%s' "$s"
}
json_string() { printf '"%s"' "$(json_escape "${1:-}")"; }
json_array() {
  local first=1 x
  printf '['
  for x in "$@"; do
    [ -n "$x" ] || continue
    [ "$first" -eq 1 ] || printf ', '
    first=0
    json_string "$x"
  done
  printf ']'
}
json_bool() { [ "${1:-0}" = 1 ] && printf true || printf false; }

print_hardware_text() {
  local mem_gb=$(( (HW_RAM_MB + 512) / 1024 )) swap_gb=$(( (HW_SWAP_MB + 512) / 1024 ))
  local gpu_hint="none" vram="" ai="none — not enough memory for a useful local model"
  [ "${#hw_gpu_vendors[@]}" -gt 0 ] && gpu_hint="$(IFS=,; echo "${hw_gpu_vendors[*]}")"
  [ "$HW_VRAM_MB" -gt 0 ] && vram=" · ${HW_VRAM_MB} MB VRAM"
  [ -n "$HW_LLM_MODEL" ] && ai="$HW_LLM_MODEL (~$HW_LLM_SIZE, $HW_LLM_ACCEL)"
  kv "System"  "$HW_DISTRO · $HW_KERNEL · $HW_ARCH"
  kv "CPU"     "${HW_CPU_MODEL:-unknown} · $HW_CORES cores / $HW_THREADS threads$([ "$HW_AVX2" -eq 1 ] && echo ' · AVX2')"
  kv "Memory"  "$mem_gb GB RAM · $swap_gb GB swap"
  kv "GPU"     "${HW_GPU_NAMES:-none detected}$vram"
  kv "Disk"    "$HW_DISK_KIND · $HW_DISK_FREE_GB GB free of $HW_DISK_TOTAL_GB GB"
  kv "Machine" "$([ "$HW_LAPTOP" -eq 1 ] && echo laptop || echo desktop) · $([ "$HW_UEFI" -eq 1 ] && echo UEFI || echo BIOS) · $([ "$HW_VM" -eq 1 ] && echo "virtual (${HW_VM_KIND:-vm})" || echo physical)"
  kv "Profile" "tier $HW_TIER · effects $HW_EFFECTS"
  kv "Local AI" "$ai"
  kv "Tuning"  "microcode ${MICROCODE_LABEL:-${MICROCODE_PKG:-unknown}} · GPUs $gpu_hint · build jobs $BUILD_JOBS"
}

print_hardware_json() {
  printf '{\n'
  printf '  "schema": 2,\n'
  printf '  "generated": %s,\n' "$(json_string "$(date -Is 2>/dev/null || date)")"
  printf '  "os": {"distro": %s, "kernel": %s, "arch": %s},\n' \
    "$(json_string "$HW_DISTRO")" "$(json_string "$HW_KERNEL")" "$(json_string "$HW_ARCH")"
  printf '  "cpu": {"vendor": %s, "model": %s, "cores": %d, "threads": %d, "avx2": %s},\n' \
    "$(json_string "$HW_CPU_VENDOR")" "$(json_string "$HW_CPU_MODEL")" "$HW_CORES" "$HW_THREADS" "$(json_bool "$HW_AVX2")"
  printf '  "memory": {"total_mb": %d, "swap_mb": %d},\n' "$HW_RAM_MB" "$HW_SWAP_MB"
  printf '  "gpu": {"names": %s, "vendors": %s, "vram_mb": %d},\n' \
    "$(json_string "$HW_GPU_NAMES")" "$(json_array "${hw_gpu_vendors[@]}")" "$HW_VRAM_MB"
  printf '  "disk": {"kind": %s, "free_gb": %d, "total_gb": %d},\n' \
    "$(json_string "$HW_DISK_KIND")" "$HW_DISK_FREE_GB" "$HW_DISK_TOTAL_GB"
  printf '  "machine": {"laptop": %s, "uefi": %s, "virtual": %s, "vm_kind": %s},\n' \
    "$(json_bool "$HW_LAPTOP")" "$(json_bool "$HW_UEFI")" "$(json_bool "$HW_VM")" "$(json_string "$HW_VM_KIND")"
  printf '  "tuning": {"microcode": %s, "build_jobs": %d},\n' "$(json_string "${MICROCODE_LABEL:-$MICROCODE_PKG}")" "$BUILD_JOBS"
  printf '  "profile": {"tier": %s, "effects": %s, "llm": {"model": %s, "size": %s, "budget_mb": %d, "accel": %s}}\n' \
    "$(json_string "$HW_TIER")" "$(json_string "$HW_EFFECTS")" "$(json_string "$HW_LLM_MODEL")" \
    "$(json_string "$HW_LLM_SIZE")" "$HW_LLM_BUDGET_MB" "$(json_string "$HW_LLM_ACCEL")"
  printf '}\n'
}

check_hardware() {
  [ "$HW_ARCH" = "x86_64" ] || c_warn "Architecture: $HW_ARCH — Edots targets x86_64; some pieces may be unavailable."
  [ "$HW_THREADS" -ge 2 ] || c_warn "CPU: $HW_THREADS thread(s) — builds will be slow (2 cores recommended)."
  if [ "$HW_RAM_MB" -lt 3800 ]; then
    c_warn "RAM: $(( (HW_RAM_MB + 512) / 1024 )) GB — 4 GB recommended; yay (Go) and matugen (Rust) build from source."
    c_warn "      Build jobs capped at $BUILD_JOBS; zram is configured unless --no-tweaks."
  elif [ "$OS" = arch ] && [ "$TWEAKS" -eq 1 ] && [ "$HW_RAM_MB" -le "$HW_ZRAM_MAX_RAM_MB" ]; then
    c_info "RAM: $(( (HW_RAM_MB + 512) / 1024 )) GB — enabling zram."
  fi
  [ "$HW_DISK_FREE_GB" -ge 25 ] \
    || c_warn "Disk: ${HW_DISK_FREE_GB} GB free in ${HOME} — 30 GB recommended (packages, AUR builds, wallpapers)."
  export MAKEFLAGS="${MAKEFLAGS:--j$BUILD_JOBS}"
  export NINJAFLAGS="${NINJAFLAGS:--j$BUILD_JOBS}"
  export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-$BUILD_JOBS}"
  c_info "Build jobs: $BUILD_JOBS (${HW_THREADS} threads, $(( (HW_RAM_MB + 512) / 1024 )) GB RAM)."
}

PREV_INSTALLED=0; PREV_FINISHED=""; PREV_FAILED_COUNT=0; PREV_FAILED_LIST=""; PREV_GROUPS_ON=""

detect_install_state() {
  local rep="$STATE_DIR/install-report.json"
  if [ -f "$rep" ]; then
    PREV_INSTALLED=1
    PREV_FINISHED=$(sed -n 's/^[[:space:]]*"finished":[[:space:]]*"\([^"]*\)".*/\1/p' "$rep" | head -n1)
    local fail_line
    fail_line=$(sed -n 's/^[[:space:]]*"failed":[[:space:]]*\[\(.*\)\].*/\1/p' "$rep" | head -n1)
    if [ -n "${fail_line//[[:space:]]/}" ]; then
      PREV_FAILED_LIST=$(printf '%s' "$fail_line" | sed 's/"//g; s/,[[:space:]]*/, /g')
      PREV_FAILED_COUNT=$(printf '%s' "$fail_line" | awk -F'"' '{print int((NF-1)/2)}')
    fi
    PREV_GROUPS_ON=$(sed -n 's/^[[:space:]]*"enabled":[[:space:]]*\[\([^]]*\)\].*/\1/p' "$rep" | head -n1 | sed 's/"//g; s/,/ /g')
  elif [ -d "$HOME/.config/quickshell/bar" ] || command -v edots >/dev/null 2>&1; then
    PREV_INSTALLED=1
  fi
}

pick_run_mode() {
  [ "$UI_TTY" = 1 ] && [ -r /dev/tty ] || { [ "$PREV_FAILED_COUNT" -gt 0 ] && RUN_MODE="fix" || RUN_MODE="update"; return 0; }
  local keys=("fix" "update" "install" "cancel")
  local names=("Fix & Resume" "Update" "Reinstall" "Cancel")
  local descs=(
    "Install missing/failed items, repair configs & services"
    "Pull latest Dotfiles, update packages & re-sync configs"
    "Run full fresh installation from scratch"
    "Exit without making changes"
  )
  local n=4 cur=0 i key frame line mark pre nm
  [ "$PREV_FAILED_COUNT" -eq 0 ] && cur=1
  printf '\n' >/dev/tty
  box_top "Existing installation detected" >/dev/tty
  if [ "$PREV_FAILED_COUNT" -gt 0 ]; then
    box_line "${C_YELLOW}${I_WARN} Previous run had ${PREV_FAILED_COUNT} failed item(s): ${PREV_FAILED_LIST}${C_RESET}" >/dev/tty
  elif [ -n "$PREV_FINISHED" ]; then
    box_line "${C_GREEN}${I_OK} Last completed: ${PREV_FINISHED}${C_RESET}" >/dev/tty
  else
    box_line "${C_CYAN}${I_INFO} Edots configs detected in ${HOME}/.config${C_RESET}" >/dev/tty
  fi
  box_line "${C_DIM}↑/↓ move · enter confirm${C_RESET}" >/dev/tty
  box_bot >/dev/tty
  printf '\n' >/dev/tty
  trap 'printf "\033[?25h" >/dev/tty; exit 130' INT
  printf '\033[?25l' >/dev/tty
  while true; do
    frame=""
    for ((i = 0; i < n; i++)); do
      if [ "$i" -eq "$cur" ]; then
        pre="${C_ACCENT}${I_ARROW}${C_RESET}"
        mark="${C_ACCENT2}${I_DOT}${C_RESET}"
        nm="$C_BOLD"
      else
        pre=" "
        mark="${C_DIM}${I_EMPTY}${C_RESET}"
        nm=""
      fi
      printf -v line '\r\033[K  %s %s %s%-13s%s %s%s%s\n' "$pre" "$mark" "$nm" "${names[$i]}" "$C_RESET" "$C_DIM" "${descs[$i]}" "$C_RESET"
      frame+="$line"
    done
    printf '%s' "$frame" >/dev/tty
    IFS= read -rsn1 key </dev/tty || break
    case "$key" in
      $'\x1b')
        IFS= read -rsn2 -t 0.1 key </dev/tty || key=""
        case "$key" in
          '[A') cur=$(( (cur - 1 + n) % n )) ;;
          '[B') cur=$(( (cur + 1) % n )) ;;
        esac ;;
      k) cur=$(( (cur - 1 + n) % n )) ;;
      j) cur=$(( (cur + 1) % n )) ;;
      ''|q) break ;;
    esac
    printf '\033[%dA' "$n" >/dev/tty
  done
  printf '\033[?25h\n' >/dev/tty
  trap - INT
  RUN_MODE="${keys[$cur]}"
  [ "$RUN_MODE" = "cancel" ] && { c_info "Cancelled."; exit 0; }
}

banner() {
  local mode="${RUN_MODE:-install}" flags="interactive" ai="local model: none fits" state_str="fresh install"
  local desktop_platform="Arch · Wayland · MangoWM · Quickshell"
  [ "$OS" = nixos ] && desktop_platform="NixOS · Wayland · MangoWM · Quickshell"
  [ "$AUTO" -eq 1 ] && flags="auto"
  [ "$DRY" -eq 1 ] && flags="$flags · dry-run"
  [ "$MINIMAL" -eq 1 ] && flags="$flags · minimal"
  [ -n "$HW_LLM_MODEL" ] && ai="local model: $HW_LLM_MODEL"
  if [ "$PREV_INSTALLED" = 1 ]; then
    if [ "$PREV_FAILED_COUNT" -gt 0 ]; then
      state_str="${C_YELLOW}installed · ${PREV_FAILED_COUNT} failed${C_RESET}"
    else
      state_str="${C_GREEN}installed${C_RESET}${PREV_FINISHED:+ · ${PREV_FINISHED%%T*}}"
    fi
  fi
  [ "$UI_TTY" = 1 ] && [ "$SHOW_HW" = 0 ] && printf '\033[2J\033[H'
  tui_header "Welcome to Edots" 1 4
  tui_steps 0
  printf '  %s%s%s\n\n' "$C_DIM" "$desktop_platform" "$C_RESET"
  printf '  %sOne desktop. One configuration. One guided setup.%s\n\n' "$C_DIM" "$C_RESET"
  box_top "Environment"
  box_kv "System"  "$HW_DISTRO · $HW_KERNEL · $HW_ARCH"
  box_kv "Machine" "$(hw_machine)"
  box_kv "Profile" "tier $HW_TIER · effects $HW_EFFECTS · $ai"
  box_kv "State"   "$state_str"
  box_kv "Mode"    "${C_BOLD}${mode}${C_RESET} (${flags})"
  [ -n "${LOG_FILE:-}" ] && box_kv "Log" "$LOG_FILE"
  box_bot
  echo
}

plan_item() { box_kv "$1" "$2"; }
print_plan() {
  local cpu="${MICROCODE_LABEL:-no microcode package}" mem disk
  [ "$HW_LAPTOP" -eq 1 ] && [ "$HW_CPU_VENDOR" = GenuineIntel ] && [ "$HW_VM" -eq 0 ] && cpu="$cpu + thermald"
  tui_header "Review setup" 4 4
  tui_steps 3
  box_top "Tuned for this machine"
  plan_item "CPU" "$cpu"
  plan_item "GPU" "$GPU_PKG_SUMMARY"
  if [ "$TWEAKS" -ne 1 ]; then
    plan_item "Tuning" "disabled (--no-tweaks)"
  else
    if [ "$HW_RAM_MB" -le "$HW_ZRAM_MAX_RAM_MB" ]; then
      case "$OS" in
        arch|fedora|suse|gentoo) mem="zram (zstd) · swappiness 150" ;;
        *) mem="swappiness tuning · zram via zram-tools" ;;
      esac
    else mem="$(( (HW_RAM_MB + 512) / 1024 )) GB — no zram needed · swappiness 10"; fi
    plan_item "Memory" "$mem"
    if [ "$HW_VM" -eq 1 ]; then disk="virtual disk — scheduler untouched"
    else
      case "$HW_DISK_KIND" in
        nvme) disk="NVMe · scheduler none · periodic TRIM" ;;
        ssd)  disk="SSD · mq-deadline · periodic TRIM" ;;
        hdd)  disk="HDD · bfq scheduler" ;;
        *)    disk="scheduler rules per device type" ;;
      esac
    fi
    plan_item "Disk" "$disk"
    [ "$HW_VM" -eq 0 ] && plan_item "Power" "power-profiles-daemon$([ "$HW_LAPTOP" -eq 1 ] && echo ' (laptop)')"
    [ "$HW_VM" -eq 1 ] && plan_item "Guest" "${HW_VM_KIND:-vm} guest tools"
    case " ${hw_gpu_vendors[*]} " in *" nvidia "*) [ "$NVIDIA_MODE" != none ] && plan_item "NVIDIA" "Wayland modeset + suspend/resume services" ;; esac
  fi
  plan_item "Build" "-j$BUILD_JOBS for makepkg / cargo"
  plan_item "Apps"  "FM: ${PICK_FM:-nautilus} · Browser: ${PICK_BROWSER:-firefox} · Term: ${PICK_TERM:-kitty}"
  plan_item "Tools" "IDE: ${PICK_IDE:-neovim} · Media: ${PICK_MEDIA:-vlc} · Bar: ${PICK_BAR_STYLE:-full}"
  box_bot
  echo
}

resolve_nvidia() {
  case " ${hw_gpu_vendors[*]} " in
    *" nvidia "*) ;;
    *) [ "$NVIDIA_MODE" = auto ] && NVIDIA_MODE=none; return 0 ;;
  esac
  case "$NVIDIA_MODE" in
    open|proprietary|none) ;;
    *) c_warn "Unknown --nvidia=$NVIDIA_MODE — using auto."; NVIDIA_MODE=auto ;;
  esac
  [ "$NVIDIA_MODE" = none ] && { c_info "NVIDIA: driver install skipped."; return 0; }
  if [ "$NVIDIA_MODE" = auto ]; then
    if [ "$AUTO" -eq 1 ] || [ "$UI_TTY" -ne 1 ]; then
      NVIDIA_MODE=open
      if [ "$OS" = arch ]; then
        c_warn "NVIDIA: installing nvidia-open-dkms (Turing or newer)."
        c_warn "         Older cards: --nvidia=proprietary; skip: --nvidia=none."
      else
        c_warn "NVIDIA: open driver selected (Turing or newer) — install it with your distro."
        c_warn "         Older cards: --nvidia=proprietary; skip: --nvidia=none."
      fi
    else
      local a
      rd "NVIDIA GPU detected — driver [O]pen (Turing+) / [P]roprietary / [S]kip? [O/p/s]: " a
      case "$a" in
        [Pp]*) NVIDIA_MODE=proprietary ;;
        [Ss]*) NVIDIA_MODE=none ;;
        *)     NVIDIA_MODE=open ;;
      esac
    fi
  fi
  [ "$NVIDIA_MODE" = open ]        && c_info "NVIDIA: open kernel modules + userspace."
  [ "$NVIDIA_MODE" = proprietary ] && c_info "NVIDIA: proprietary kernel modules + userspace."
}

choose_hw_pkgs() {
  HW_PKGS=()
  MICROCODE_LABEL=""
  [ -n "$MICROCODE_PKG" ] && [ "$HW_VM" -eq 0 ] && HW_PKGS+=("$MICROCODE_PKG")
  MICROCODE_LABEL="$MICROCODE_PKG"
  HW_PKGS+=(mesa vulkan-icd-loader)
  GPU_PKG_SUMMARY="mesa"
  local v dkms=0
  for v in "${hw_gpu_vendors[@]}"; do
    case "$v" in
      intel)
        HW_PKGS+=(vulkan-intel intel-media-driver libva-intel-driver)
        GPU_PKG_SUMMARY="$GPU_PKG_SUMMARY+vulkan-intel"
        ;;
      amd)
        HW_PKGS+=(vulkan-radeon libva-mesa-driver)
        GPU_PKG_SUMMARY="$GPU_PKG_SUMMARY+vulkan-radeon"
        ;;
      nvidia)
        case "$NVIDIA_MODE" in
          open)        HW_PKGS+=(nvidia-open-dkms nvidia-utils); dkms=1 ;;
          proprietary) HW_PKGS+=(nvidia-dkms nvidia-utils);      dkms=1 ;;
        esac
        GPU_PKG_SUMMARY="$GPU_PKG_SUMMARY+nvidia-$NVIDIA_MODE"
        ;;
    esac
  done
  if [ "$dkms" -eq 1 ]; then
    local kpkg
    kpkg=$(pacman -Qoq "/usr/lib/modules/$(uname -r)" 2>/dev/null | head -1 || true)
    [ -n "$kpkg" ] && HW_PKGS+=("${kpkg}-headers") || HW_PKGS+=(linux-headers)
  fi
  # hybrid graphics (iGPU + dGPU): per-app GPU switching
  [ "${#hw_gpu_vendors[@]}" -ge 2 ] && [ "$HW_VM" -eq 0 ] && HW_PKGS+=(switcheroo-control)
  # virtual machines: guest integration instead of laptop/power bits
  if [ "$HW_VM" -eq 1 ]; then
    case "$HW_VM_KIND" in
      kvm|qemu) HW_PKGS+=(qemu-guest-agent spice-vdagent) ;;
      oracle)   HW_PKGS+=(virtualbox-guest-utils) ;;
      vmware)   HW_PKGS+=(open-vm-tools) ;;
    esac
  fi
  if [ "$HW_LAPTOP" -eq 1 ]; then
    HW_PKGS+=(sof-firmware alsa-ucm-conf)
    [ "$HW_CPU_VENDOR" = GenuineIntel ] && [ "$HW_VM" -eq 0 ] && HW_PKGS+=(thermald)
  fi
  [ "$HW_RAM_MB" -le "$HW_ZRAM_MAX_RAM_MB" ] && [ "$TWEAKS" -eq 1 ] && HW_PKGS+=(zram-generator)
  command -v lspci >/dev/null 2>&1 || HW_PKGS+=(pciutils)

  local out=() p
  for p in "${HW_PKGS[@]}"; do
    case " ${out[*]} " in *" $p "*) ;; *) out+=("$p") ;; esac
  done
  HW_PKGS=("${out[@]}")
}

# Hardware logical name → distro package. Defined before the generic path's
# pkgname() because the plan is printed before that function exists.
hw_pkgname() {
  local k="$1"
  case "$OS:$k" in
    debian:microcode-intel) echo intel-microcode ;;        debian:microcode-amd) echo amd64-microcode ;;
    fedora:microcode-intel) echo microcode_ctl ;;          fedora:microcode-amd) echo linux-firmware ;;
    suse:microcode-intel) echo ucode-intel ;;              suse:microcode-amd) echo ucode-amd ;;
    gentoo:microcode-intel) echo sys-firmware/intel-microcode ;; gentoo:microcode-amd) echo sys-firmware/amd-ucode ;;
    debian:mesa) echo libgl1-mesa-dri ;;                   fedora:mesa) echo mesa-dri-drivers ;;
    suse:mesa) echo Mesa ;;                                gentoo:mesa) echo media-libs/mesa ;;
    debian:vulkan|suse:vulkan) echo libvulkan1 ;;          fedora:vulkan) echo vulkan-loader ;;
    gentoo:vulkan) echo media-libs/vulkan-loader ;;
    debian:vulkan-intel|fedora:vulkan-intel) echo mesa-vulkan-drivers ;;
    suse:vulkan-intel) echo libvulkan_intel ;;             gentoo:vulkan-intel) echo media-libs/mesa ;;
    debian:vulkan-amd|fedora:vulkan-amd) echo mesa-vulkan-drivers ;;
    suse:vulkan-amd) echo libvulkan_radeon ;;              gentoo:vulkan-amd) echo media-libs/mesa ;;
    debian:va-intel) echo "intel-media-va-driver|intel-media-va-driver-non-free" ;;
    fedora:va-intel) echo intel-media-driver ;;            suse:va-intel) echo libva-intel-media-driver ;;
    gentoo:va-intel) echo media-libs/libva-intel-media-driver ;;
    debian:va-intel-legacy) echo i965-va-driver ;;         fedora:va-intel-legacy) echo libva-intel-driver ;;
    suse:va-intel-legacy) echo libva-intel-driver ;;       gentoo:va-intel-legacy) echo media-libs/libva-intel-driver ;;
    debian:va-amd|fedora:va-amd) echo mesa-va-drivers ;;   suse:va-amd) echo Mesa-libva ;;
    gentoo:va-amd) echo media-libs/mesa ;;
    debian:sof-firmware) echo firmware-sof-signed ;;       gentoo:sof-firmware) echo sys-firmware/sof-firmware ;;
    gentoo:alsa-ucm-conf) echo media-libs/alsa-ucm-conf ;;
    gentoo:thermald) echo sys-power/thermald ;;            gentoo:switcheroo-control) echo sys-power/switcheroo-control ;;
    debian:zram) echo zram-tools ;;                        fedora:zram|suse:zram) echo zram-generator ;;
    gentoo:zram) echo sys-apps/zram-generator ;;
    gentoo:qemu-guest-agent) echo app-emulation/qemu-guest-agent ;;
    gentoo:spice-vdagent) echo app-emulation/spice-vdagent ;;
    gentoo:pciutils) echo sys-apps/pciutils ;;
  esac
}

choose_hw_pkgs_generic() {
  HW_PKGS_GEN=()
  MICROCODE_LABEL=""
  case "$HW_CPU_VENDOR" in
    GenuineIntel) [ "$HW_VM" -eq 0 ] && { HW_PKGS_GEN+=(microcode-intel); MICROCODE_LABEL="$(hw_pkgname microcode-intel)"; } ;;
    AuthenticAMD) [ "$HW_VM" -eq 0 ] && { HW_PKGS_GEN+=(microcode-amd);   MICROCODE_LABEL="$(hw_pkgname microcode-amd)"; } ;;
  esac
  HW_PKGS_GEN+=(mesa vulkan)
  GPU_PKG_SUMMARY="mesa+vulkan"
  local v
  for v in "${hw_gpu_vendors[@]}"; do
    case "$v" in
      intel)
        HW_PKGS_GEN+=(vulkan-intel va-intel va-intel-legacy)
        GPU_PKG_SUMMARY="$GPU_PKG_SUMMARY+vulkan-intel"
        ;;
      amd)
        HW_PKGS_GEN+=(vulkan-amd va-amd)
        GPU_PKG_SUMMARY="$GPU_PKG_SUMMARY+vulkan-amd"
        ;;
      nvidia)
        case "$NVIDIA_MODE" in
          open|proprietary) GPU_PKG_SUMMARY="$GPU_PKG_SUMMARY · nvidia: install manually" ;;
        esac
        ;;
    esac
  done
  [ "${#hw_gpu_vendors[@]}" -ge 2 ] && [ "$HW_VM" -eq 0 ] && HW_PKGS_GEN+=(switcheroo-control)
  if [ "$HW_VM" -eq 1 ]; then
    case "$HW_VM_KIND" in
      kvm|qemu) HW_PKGS_GEN+=(qemu-guest-agent spice-vdagent) ;;
    esac
  fi
  if [ "$HW_LAPTOP" -eq 1 ] && [ "$HW_VM" -eq 0 ]; then
    HW_PKGS_GEN+=(sof-firmware alsa-ucm-conf)
    [ "$HW_CPU_VENDOR" = GenuineIntel ] && HW_PKGS_GEN+=(thermald)
  fi
  [ "$HW_RAM_MB" -le "$HW_ZRAM_MAX_RAM_MB" ] && [ "$TWEAKS" -eq 1 ] && HW_PKGS_GEN+=(zram)
  command -v lspci >/dev/null 2>&1 || HW_PKGS_GEN+=(pciutils)

  local out=() p
  for p in "${HW_PKGS_GEN[@]}"; do
    case " ${out[*]} " in *" $p "*) ;; *) out+=("$p") ;; esac
  done
  HW_PKGS_GEN=("${out[@]}")
}

setup_tuning() {
  section "System tuning"
  if [ "$TWEAKS" -ne 1 ]; then c_info "Skipped (--no-tweaks)."; return 0; fi

  # ── memory: zram for machines up to ~16 GB, then matching sysctl ──
  if swapon --show=NAME --noheadings 2>/dev/null | grep -q 'zram'; then
    TWEAK_ZRAM=1; c_ok "zram swap already active"
  elif [ "$HW_RAM_MB" -le "$HW_ZRAM_MAX_RAM_MB" ]; then
    if [ "$OS" = debian ]; then
      # Debian/Ubuntu ship zram-tools; its defaults already use zstd.
      if pkg_installed zram-tools; then
        enable_unit zramswap.service && TWEAK_ZRAM=1
      else
        c_info "zram: install zram-tools to get compressed swap"
      fi
    elif [ -f /etc/systemd/zram-generator.conf ]; then
      c_info "zram config already exists — leaving it untouched"
    elif ! pkg_installed zram-generator && [ "$DRY" != 1 ]; then
      c_warn "zram-generator not installed — zram skipped"
    elif [ "$DRY" = 1 ]; then
      c_dry "write /etc/systemd/zram-generator.conf and start zram0"
      TWEAK_ZRAM=1
    else
      sudo mkdir -p /etc/systemd
      printf '[zram0]\nzram-size = min(ram / 2, 8192)\ncompression-algorithm = zstd\n' \
        | sudo tee /etc/systemd/zram-generator.conf >/dev/null
      sudo systemctl daemon-reload
      if sudo systemctl start systemd-zram-setup@zram0.service 2>/dev/null \
         && swapon --show=NAME --noheadings 2>/dev/null | grep -q 'zram'; then
        TWEAK_ZRAM=1; c_ok "zram swap enabled (up to 8 GB, zstd)"
      else
        c_warn "zram config written, but zram0 did not start — reboot to activate"
      fi
    fi
  fi
  local swp=10 sysctl_conf
  [ "$TWEAK_ZRAM" = 1 ] && swp=150
  sysctl_conf="# Managed by Edots — memory tuning (tier: $HW_TIER)"$'\n'"vm.swappiness = $swp"$'\n'"vm.vfs_cache_pressure = 50"
  [ "$TWEAK_ZRAM" = 1 ] && sysctl_conf+=$'\n'"vm.page-cluster = 0"
  if write_sys_file /etc/sysctl.d/99-edots.conf "$sysctl_conf" "sysctl: swappiness $swp"; then
    TWEAK_SYSCTL=1; log_cmd sudo sysctl -p /etc/sysctl.d/99-edots.conf
  fi

  # ── disk: I/O scheduler per device type + periodic TRIM ──
  if [ "$HW_VM" -eq 0 ]; then
    local rules
    rules='# Managed by Edots — I/O scheduler per device type
ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ATTR{queue/scheduler}="none"
ACTION=="add|change", KERNEL=="sd[a-z]|mmcblk[0-9]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"'
    if write_sys_file /etc/udev/rules.d/60-edots-ioscheduler.rules "$rules" "I/O scheduler rules"; then
      TWEAK_IOSCHED=1
      log_cmd sudo udevadm control --reload
      log_cmd sudo udevadm trigger --subsystem-match=block --action=change
    fi
  fi
  if [ "$HW_DISK_KIND" = "ssd" ] || [ "$HW_DISK_KIND" = "nvme" ]; then
    enable_unit fstrim.timer && TWEAK_TRIM=1
  fi
  [ "$OS" = arch ] && enable_unit paccache.timer "paccache.timer (package cache cleanup)" || true

  # ── power: tlp wins if the user already has it; skipped in VMs ──
  if [ "$HW_VM" -eq 1 ]; then
    c_info "Virtual machine — power management skipped"
  elif pkg_installed tlp; then
    c_info "tlp is installed — leaving power management to it"
  else
    enable_unit power-profiles-daemon.service && TWEAK_PPD=1
  fi
  if pkg_installed thermald; then
    enable_unit thermald.service && TWEAK_THERMAL=1
  fi

  # ── bluetooth only when the machine actually has an adapter ──
  if [ -d /sys/class/bluetooth/hci0 ]; then
    enable_unit bluetooth.service && TWEAK_BT=1
  else
    c_info "No Bluetooth adapter — service left alone"
  fi

  # ── hybrid graphics / VM guest services ──
  pkg_installed switcheroo-control && enable_unit switcheroo-control.service
  if [ "$HW_VM" -eq 1 ]; then
    local u
    for u in qemu-guest-agent.service spice-vdagentd.service vboxservice.service vmtoolsd.service; do
      if [ "$DRY" = 1 ] || systemctl list-unit-files --no-legend "$u" 2>/dev/null | grep -q "$u"; then
        enable_unit "$u" || true
      fi
    done
  fi

  # ── NVIDIA: Wayland modeset + suspend/resume hooks ──
  if [ "$NVIDIA_MODE" != "none" ] \
     && { [ "$OS" = arch ] || command -v nvidia-smi >/dev/null 2>&1 || modinfo nvidia >/dev/null 2>&1; }; then
    local nv_conf u
    nv_conf='# Managed by Edots — NVIDIA on Wayland
options nvidia_drm modeset=1 fbdev=1
options nvidia NVreg_PreserveVideoMemoryAllocations=1'
    if write_sys_file /etc/modprobe.d/nvidia-edots.conf "$nv_conf" "NVIDIA modprobe options (reboot to apply)"; then
      TWEAK_NVIDIA=1
    fi
    for u in nvidia-suspend nvidia-resume nvidia-hibernate; do
      if systemctl list-unit-files --no-legend "$u.service" 2>/dev/null | grep -q "$u.service"; then
        log_cmd sudo systemctl enable "$u.service" && c_ok "$u.service enabled"
      fi
    done
  elif [ "$NVIDIA_MODE" != "none" ]; then
    c_info "NVIDIA: driver not installed yet — modprobe options and suspend units skipped"
  fi

  # ── microcode needs to be in the initrd; the package only drops the image ──
  if [ -n "$MICROCODE_PKG" ] && [ "$HW_VM" -eq 0 ] && [ "$OS" = arch ] && [ -f "/boot/${MICROCODE_PKG}.img" ]; then
    c_ok "microcode image present: /boot/${MICROCODE_PKG}.img"
  elif [ -n "$MICROCODE_PKG" ] && [ "$HW_VM" -eq 0 ] && [ "$OS" = arch ] && pkg_installed "$MICROCODE_PKG"; then
    c_warn "$MICROCODE_PKG installed but /boot/${MICROCODE_PKG}.img is missing — check the bootloader initrd"
  elif [ -n "$MICROCODE_PKG" ] && [ "$HW_VM" -eq 0 ]; then
    c_info "microcode: make sure ${MICROCODE_LABEL:-$MICROCODE_PKG} lands in the initramfs (rebuild it once)"
  fi
}

# ───────────────────── sudo keep-alive (long AUR builds outlive the sudo timestamp) ─────────────────────
sudo_keepalive() {
  [ "$DRY" = 1 ] && return 0
  if [ "$EUID" -eq 0 ]; then return 0; fi
  sudo -v || { c_err "sudo is required."; exit 1; }
  ( while true; do sudo -n true 2>/dev/null; sleep 45; kill -0 "$$" 2>/dev/null || exit 0; done ) &
  SUDO_KA_PID=$!
}

# ───────────────────── optional component groups ─────────────────────
GRP_KEYS=(media terminals shell gaming flatpak bluetooth ocr ai)
GRP_NAME=("Media" "Extra terminals" "Shell extras" "Gaming" "Flatpak" "Bluetooth GUI" "OCR languages" "AI helper")
GRP_DESC=("VLC + codecs" "Alacritty, Ghostty" "starship, figlet, tree" "gamemode" "Flatpak runtime" "Blueman" "Ukrainian + Russian" "Ollama + local model")
GRP_SEL=()

init_groups() {
  local i k
  for i in "${!GRP_KEYS[@]}"; do
    k="${GRP_KEYS[$i]}"
    if [ "$PREV_INSTALLED" = 1 ] && [ -n "$PREV_GROUPS_ON" ]; then
      case " $PREV_GROUPS_ON " in *" $k "*) GRP_SEL[$i]=1 ;; *) GRP_SEL[$i]=0 ;; esac
      [ "$k" = ai ] && GRP_DESC[$i]="Ollama + ${HW_LLM_MODEL:-(no model fits this PC)}"
    else
      case "$k" in
        ai)        GRP_SEL[$i]=0; GRP_DESC[$i]="Ollama + ${HW_LLM_MODEL:-(no model fits this PC)}" ;;
        bluetooth) if [ -d /sys/class/bluetooth/hci0 ]; then GRP_SEL[$i]=1; else GRP_SEL[$i]=0; fi ;;
        *)         GRP_SEL[$i]=1 ;;
      esac
    fi
    [ "$MINIMAL" = 1 ] && GRP_SEL[$i]=0
    case ",$WITH_LIST," in *",$k,"*) GRP_SEL[$i]=1 ;; esac
    case ",$WITHOUT_LIST," in *",$k,"*) GRP_SEL[$i]=0 ;; esac
  done
}
group_on() {
  local i
  for i in "${!GRP_KEYS[@]}"; do
    [ "${GRP_KEYS[$i]}" = "$1" ] && [ "${GRP_SEL[$i]}" = 1 ] && return 0
  done
  return 1
}
grp_pacman() {
  case "$1" in
    media)     echo "vlc vlc-plugins-all" ;;
    terminals) echo "alacritty ghostty" ;;
    shell)     echo "starship figlet tree" ;;
    gaming)    echo "gamemode" ;;
    flatpak)   echo "flatpak" ;;
    bluetooth) echo "blueman" ;;
    ai)
      printf 'python-psutil python-requests ollama'
      case "$NVIDIA_MODE" in open|proprietary) printf ' ollama-cuda' ;; esac
      echo ;;
  esac
}
grp_aur() {
  case "$1" in
    ocr) echo "tesseract-data-ukr tesseract-data-rus" ;;
  esac
}

# Interactive single-select menu with Omarchy/Ryoku card header.
# Usage: pick_one <title> <out_var> <n> <keys...> <names...> <descs...>
pick_one() {
  local title="$1" outvar="$2" n="$3"; shift 3
  local keys=("${@:1:$n}"); shift "$n"
  local names=("${@:1:$n}"); shift "$n"
  local descs=("${@:1:$n}")
  [ "$UI_TTY" = 1 ] && [ -r /dev/tty ] || { printf -v "$outvar" '%s' "${keys[0]}"; return 0; }
  local cur=0 i key frame line mark pre nm
  trap 'printf "\033[?25h" >/dev/tty; exit 130' INT
  printf '\033[?25l' >/dev/tty
  while true; do
    tui_header "$title" 2 4 >/dev/tty
    tui_steps 1 >/dev/tty
    frame=""
    for ((i = 0; i < n; i++)); do
      if [ "$i" -eq "$cur" ]; then
        pre="${C_ACCENT2}${I_ARROW}${C_RESET}"
        mark="${C_ACCENT2}${I_DOT}${C_RESET}"
        nm="$C_BOLD$C_ACCENT2"
      else
        pre=" "
        mark="${C_DIM}${I_EMPTY}${C_RESET}"
        nm=""
      fi
      printf -v line '\r\033[K  %s %s %s%-18s%s  %s%s%s\n' \
        "$pre" "$mark" "$nm" "${names[$i]}" "$C_RESET" \
        "$C_DIM" "${descs[$i]}" "$C_RESET"
      frame+="$line"
    done
    printf '%s' "$frame" >/dev/tty
    tui_footer >/dev/tty
    IFS= read -rsn1 key </dev/tty || break
    case "$key" in
      $'\x1b')
        IFS= read -rsn2 -t 0.1 key </dev/tty || key=""
        case "$key" in
          '[A') cur=$(( (cur - 1 + n) % n )) ;;
          '[B') cur=$(( (cur + 1) % n )) ;;
        esac ;;
      k) cur=$(( (cur - 1 + n) % n )) ;;
      j) cur=$(( (cur + 1) % n )) ;;
      ''|q) break ;;
    esac
    printf '\033[%dA' "$n" >/dev/tty
  done
  printf '\033[?25h\n' >/dev/tty
  trap - INT
  printf -v "$outvar" '%s' "${keys[$cur]}"
}

pick_apps_and_style() {
  if [ -z "$PICK_FM" ]; then
    if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
      if [ "$OS" = nixos ]; then
        pick_one "File manager" PICK_FM 4 \
          "nautilus" "dolphin" "yazi" "none" \
          "Nautilus" "Dolphin" "Yazi" "Skip" \
          "GNOME Files" "KDE Files" "Terminal file manager" "Keep system default / skip"
      else
        pick_one "File manager" PICK_FM 5 \
          "nautilus" "edots-files" "dolphin" "yazi" "none" \
          "Nautilus" "Edots Files" "Dolphin" "Yazi" "Skip" \
          "GNOME Files (default)" \
          "Built-in Edots Rust/GTK4 file manager" \
          "KDE Files (feature-rich Qt)" \
          "Blazing fast terminal file manager" \
          "Keep system default / skip"
      fi
    else
      PICK_FM="nautilus"
    fi
  fi
  if [ -z "$PICK_BROWSER" ]; then
    if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
      if [ "$OS" = nixos ]; then
        pick_one "Browser" PICK_BROWSER 4 \
          "firefox" "chromium" "brave" "none" \
          "Firefox" "Chromium" "Brave" "Skip" \
          "Mozilla Firefox" "Open-source Chromium" "Brave Browser" "Keep system default / skip"
      else
        pick_one "Browser" PICK_BROWSER 5 \
          "firefox" "zen" "chromium" "brave" "none" \
          "Firefox" "Zen Browser" "Chromium" "Brave" "Skip" \
          "Mozilla Firefox (official repos, fast)" \
          "Privacy-focused Firefox fork (AUR)" \
          "Open-source Chromium (official repos)" \
          "Brave Browser (AUR)" \
          "Keep system default / skip"
      fi
    else
      PICK_BROWSER="firefox"
    fi
  fi
  if [ -z "$PICK_TERM" ]; then
    if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
      pick_one "Terminal" PICK_TERM 4 \
        "kitty" "ghostty" "alacritty" "none" \
        "Kitty" "Ghostty" "Alacritty" "Skip" \
        "Feature-rich GPU terminal (default)" \
        "Fast GPU-accelerated terminal" \
        "Minimalist Rust GPU terminal" \
        "Keep system default / skip"
    else
      PICK_TERM="kitty"
    fi
  fi
  if [ -z "$PICK_IDE" ]; then
    if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
      if [ "$OS" = nixos ]; then
        pick_one "IDE / Editor" PICK_IDE 4 \
          "neovim" "vscode" "zed" "none" \
          "Neovim" "VS Code" "Zed" "Skip" \
          "Terminal IDE with Edots config" "Visual Studio Code" "Zed editor" "Keep system default / skip"
      else
        pick_one "IDE / Editor" PICK_IDE 5 \
          "neovim" "vscode" "zed" "cursor" "none" \
          "Neovim" "VS Code" "Zed" "Cursor" "Skip" \
          "Terminal IDE with pre-configured Edots nvim/" \
          "Visual Studio Code" \
          "High-performance Rust GPU editor" \
          "AI-first code editor" \
          "Keep system default / skip"
      fi
    else
      PICK_IDE="neovim"
    fi
  fi
  if [ -z "$PICK_MEDIA" ]; then
    if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
      pick_one "Media player" PICK_MEDIA 3 \
        "vlc" "mpv" "none" \
        "VLC" "mpv" "Skip" \
        "Full-featured player + codecs (default)" \
        "Minimalist Wayland video player" \
        "Keep system default / skip"
    else
      PICK_MEDIA="vlc"
    fi
  fi
  if [ -z "$PICK_BAR_STYLE" ]; then
    if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
      pick_one "Bar style (Edots)" PICK_BAR_STYLE 5 \
        "full" "pill" "islands" "nothing" "punktum" \
        "Full Strip" "Pill Island" "Three Islands" "Nothing" "Punktum" \
        "Material edge-to-edge top bar (default)" \
        "Compact floating capsule with live activity" \
        "Three separated floating capsules" \
        "Monochrome dot-matrix + red accent (pill)" \
        "Dotted black / graphite aesthetic (islands)"
    else
      PICK_BAR_STYLE="full"
    fi
  fi
}

# Interactive checklist: ↑/↓ move, space toggle, a/n all/none, enter confirm.
pick_groups() {
  [ "$UI_TTY" = 1 ] && [ -r /dev/tty ] || return 0
  local n=${#GRP_KEYS[@]} cur=0 i key frame line mark pre nm
  trap 'printf "\033[?25h" >/dev/tty; exit 130' INT
  printf '\033[?25l' >/dev/tty
  while true; do
    tui_header "Optional components" 3 4 >/dev/tty
    tui_steps 2 >/dev/tty
    frame=""
    for ((i = 0; i < n; i++)); do
      if [ "${GRP_SEL[$i]}" = 1 ]; then mark="${C_GREEN}[${I_OK}]${C_RESET}"; else mark="${C_DIM}[ ]${C_RESET}"; fi
      if [ "$i" -eq "$cur" ]; then pre="${C_ACCENT}${I_ARROW}${C_RESET}"; nm="$C_BOLD"; else pre=" "; nm=""; fi
      printf -v line '\r\033[K  %s %s %s%-15s%s %s%-.38s%s\n' "$pre" "$mark" "$nm" "${GRP_NAME[$i]}" "$C_RESET" "$C_DIM" "${GRP_DESC[$i]}" "$C_RESET"
      frame+="$line"
    done
    printf '%s' "$frame" >/dev/tty
    printf '\n  %sSpace%s toggle   %sA%s all   %sN%s none   %sEnter%s continue\n' \
      "$C_ACCENT2" "$C_RESET" "$C_ACCENT2" "$C_RESET" "$C_DIM" "$C_RESET" "$C_ACCENT2" "$C_RESET" >/dev/tty
    IFS= read -rsn1 key </dev/tty || break
    case "$key" in
      $'\x1b')
        IFS= read -rsn2 -t 0.1 key </dev/tty || key=""
        case "$key" in
          '[A') cur=$(( (cur - 1 + n) % n )) ;;
          '[B') cur=$(( (cur + 1) % n )) ;;
        esac ;;
      k) cur=$(( (cur - 1 + n) % n )) ;;
      j) cur=$(( (cur + 1) % n )) ;;
      ' ') if [ "${GRP_SEL[$cur]}" = 1 ]; then GRP_SEL[$cur]=0; else GRP_SEL[$cur]=1; fi ;;
      a|A) for ((i = 0; i < n; i++)); do GRP_SEL[$i]=1; done ;;
      n|N) for ((i = 0; i < n; i++)); do GRP_SEL[$i]=0; done ;;
      ''|q) break ;;
    esac
    printf '\033[%dA' "$n" >/dev/tty
  done
  printf '\033[?25h\n' >/dev/tty
  trap - INT
}

# ───────────────────── privileged file / unit helpers ─────────────────────
# write_sys_file <path> <content> <label> — idempotent; never touches files that are not ours.
write_sys_file() {
  local path="$1" content="$2" label="${3:-$1}"
  if [ "$DRY" = 1 ]; then c_dry "write $path"; return 0; fi
  if [ -f "$path" ] && [ "$(cat "$path" 2>/dev/null)" = "$content" ]; then
    c_ok "$label already set"; return 0
  fi
  if [ -e "$path" ] && ! grep -q 'Managed by Edots' "$path" 2>/dev/null; then
    c_info "$path exists and is not ours — left untouched"; return 1
  fi
  if printf '%s\n' "$content" | sudo tee "$path" >/dev/null 2>&1; then
    c_ok "$label"; return 0
  fi
  c_warn "could not write $path"; return 1
}

# enable_unit <unit> [label]
enable_unit() {
  local u="$1" l="${2:-$1}"
  if [ "$DRY" = 1 ]; then c_dry "enable $u"; return 0; fi
  if systemctl is-enabled --quiet "$u" 2>/dev/null && systemctl is-active --quiet "$u" 2>/dev/null; then
    c_ok "$l already active"; return 0
  fi
  if log_cmd sudo systemctl enable --now "$u"; then c_ok "$l enabled"; return 0; fi
  c_warn "$l did not start"; return 1
}

# pkg_installed <name> — is a package already installed on this distro?
pkg_installed() {
  [ -n "${1:-}" ] || return 1
  case "$OS" in
    arch)        pacman -Qi "$1" >/dev/null 2>&1 ;;
    debian)      dpkg -s "$1" >/dev/null 2>&1 ;;
    fedora|suse) rpm -q "$1" >/dev/null 2>&1 ;;
    gentoo)      [ -d "/var/db/pkg/$1" ] || qlist -I "$1" >/dev/null 2>&1 ;;
    *)           return 1 ;;
  esac
}

tune_pacman() {
  [ "$TWEAKS" -eq 1 ] || return 0
  local changed=0
  if grep -qE '^#ParallelDownloads' /etc/pacman.conf 2>/dev/null; then
    sudo sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 5/' /etc/pacman.conf; changed=1
  fi
  if grep -qE '^#Color$' /etc/pacman.conf 2>/dev/null; then
    sudo sed -i 's/^#Color$/Color/' /etc/pacman.conf; changed=1
  fi
  [ "$changed" = 1 ] && c_ok "pacman.conf: parallel downloads + colour"
  return 0
}

# ───────────────────── hardware profile for the bar assistant ─────────────────────
write_hw_profile() {
  if [ "$DRY" = 1 ]; then c_dry "write $STATE_DIR/hardware.json"; return 0; fi
  classify_profile   # re-read VRAM etc.: the GPU driver may have just been installed
  if print_hardware_json > "$STATE_DIR/hardware.json" 2>/dev/null; then
    c_ok "hardware profile: $STATE_DIR/hardware.json (tier $HW_TIER)"
  else
    c_warn "could not write hardware.json"
  fi
}

write_report() {
  [ "$DRY" = 1 ] && return 0
  local f="$STATE_DIR/install-report.json" i g_on=() g_off=()
  for i in "${!GRP_KEYS[@]}"; do
    if [ "${GRP_SEL[$i]:-0}" = 1 ]; then g_on+=("${GRP_KEYS[$i]}"); else g_off+=("${GRP_KEYS[$i]}"); fi
  done
  {
    printf '{\n  "schema": 1,\n'
    printf '  "started": %s,\n'  "$(json_string "$START_ISO")"
    printf '  "finished": %s,\n' "$(json_string "$(date -Is 2>/dev/null || date)")"
    printf '  "duration_s": %d,\n' "$(( SECONDS - START_TS ))"
    printf '  "os": %s,\n' "$(json_string "$OS")"
    printf '  "run_mode": %s,\n' "$(json_string "${RUN_MODE:-install}")"
    printf '  "mode": {"auto": %s, "minimal": %s, "no_deps": %s, "tweaks": %s, "nvidia": %s},\n' \
      "$(json_bool "$AUTO")" "$(json_bool "$MINIMAL")" "$(json_bool "$NODEPS")" "$(json_bool "$TWEAKS")" "$(json_string "$NVIDIA_MODE")"
    printf '  "groups": {"enabled": %s, "disabled": %s},\n' "$(json_array "${g_on[@]}")" "$(json_array "${g_off[@]}")"
    printf '  "packages": {"installed": %s, "present": %s, "skipped": %s},\n' \
      "$(json_array "${PKG_INSTALLED[@]}")" "$(json_array "${PKG_PRESENT[@]}")" "$(json_array "${PKG_SKIPPED[@]}")"
    printf '  "failed": %s,\n' "$(json_array "${FAILED[@]}")"
    printf '  "tweaks": {"zram": %s, "fstrim": %s, "power_profiles": %s, "bluetooth": %s, "sysctl": %s, "io_scheduler": %s, "thermald": %s, "nvidia_modprobe": %s},\n' \
      "$(json_bool "$TWEAK_ZRAM")" "$(json_bool "$TWEAK_TRIM")" "$(json_bool "$TWEAK_PPD")" "$(json_bool "$TWEAK_BT")" \
      "$(json_bool "$TWEAK_SYSCTL")" "$(json_bool "$TWEAK_IOSCHED")" "$(json_bool "$TWEAK_THERMAL")" "$(json_bool "$TWEAK_NVIDIA")"
    printf '  "paths": {"log": %s, "hardware": %s, "repo": %s},\n' \
      "$(json_string "${LOG_FILE:-}")" "$(json_string "$STATE_DIR/hardware.json")" "$(json_string "$REPO_DIR")"
    printf '  "hardware": '
    print_hardware_json
    printf '}\n'
  } > "$f.tmp" 2>/dev/null && mv "$f.tmp" "$f"
}

on_exit() {
  [ -n "${SUDO_KA_PID:-}" ] && kill "$SUDO_KA_PID" 2>/dev/null
  [ "$UI_TTY" = 1 ] && printf '\033[?25h' >/dev/tty 2>/dev/null
  [ "${REPORT_ON:-0}" = 1 ] && write_report
  if [ -n "${LOG_FILE:-}" ] && [ -f "$LOG_FILE" ]; then
    exec >&- 2>&-
    sleep 0.3
    sed -i -E 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/.*\r//' "$LOG_FILE" 2>/dev/null
  fi
}
trap on_exit EXIT

# ───────────────────── AI helper (local model for the bar assistant) ─────────────────────
setup_ai() {
  group_on ai || return 0
  section "AI helper (local model)"
  if [ -z "$HW_LLM_MODEL" ]; then
    c_warn "Not enough memory for a useful local model ($(( (HW_RAM_MB + 512) / 1024 )) GB RAM, no GPU memory)."
    c_info "The assistant can still run rule-based, or call a remote API."
    return 0
  fi
  if [ "$DRY" != 1 ] && ! command -v ollama >/dev/null 2>&1; then
    c_warn "ollama is not installed — install it, then: ollama pull $HW_LLM_MODEL"
    FAILED+=("ai:ollama"); return 0
  fi
  enable_unit ollama.service "ollama.service" || FAILED+=("systemd:ollama")
  c_info "Recommended model for this machine: $HW_LLM_MODEL (~$HW_LLM_SIZE, runs on $HW_LLM_ACCEL)"
  local ans="n"
  if [ "$AUTO" -ne 1 ] && [ "$DRY" != 1 ]; then rd "Download $HW_LLM_MODEL now? [y/N]: " ans; fi
  case "${ans:-n}" in
    [Yy]*)
      sleep 2
      if run_spin "ollama pull $HW_LLM_MODEL" ollama pull "$HW_LLM_MODEL"; then :; else FAILED+=("ai:model"); fi ;;
    *) c_info "Later: ollama pull $HW_LLM_MODEL" ;;
  esac
  c_info "Assistant context: $STATE_DIR/hardware.json · install-report.json · latest.log"
}

# ───────────────────── login shell ─────────────────────
ensure_fish_shell() {
  [ "$DRY" = 1 ] && return 0
  command -v fish >/dev/null 2>&1 || return 0
  local fb; fb=$(command -v fish)

  if [ "$(id -u)" = 0 ]; then
    c_warn "running as root — leaving the login shell alone (use a normal user)"
    return 0
  fi
  if [ "${SHELL##*/}" = "fish" ]; then
    c_ok "fish is already the login shell"
    return 0
  fi

  # chsh refuses a shell that is not listed in /etc/shells
  grep -qxF "$fb" /etc/shells 2>/dev/null \
    || echo "$fb" | sudo tee -a /etc/shells >/dev/null 2>&1

  if sudo chsh -s "$fb" "$USER" >/dev/null 2>&1 || chsh -s "$fb" >/dev/null 2>&1; then
    c_ok "fish set as the login shell (takes effect after relogin)"
  else
    c_warn "could not set fish as the login shell — run: chsh -s $fb"
    FAILED+=("shell:fish")
  fi
}

# ───────────────────── OS detection ─────────────────────
detect_os() {
  local id="" like=""
  if [ -r /etc/os-release ]; then
    id="$(. /etc/os-release; echo "${ID:-}")"; like="$(. /etc/os-release; echo "${ID_LIKE:-}")"
  fi
  local all=" $id $like "
  if   [ "$id" = nixos ]; then echo nixos
  elif command -v pacman >/dev/null 2>&1 || [[ "$all" == *" arch "* ]]; then echo arch
  elif [[ "$all" == *" debian "* || "$all" == *" ubuntu "* ]]; then echo debian
  elif [[ "$all" == *" fedora "* || "$all" == *" rhel "* ]]; then echo fedora
  elif [[ "$all" == *" suse "* || "$all" == *" opensuse "* ]]; then echo suse
  elif [[ "$all" == *" gentoo "* ]]; then echo gentoo
  else echo unknown
  fi
}
OS="$(detect_os)"

if [ "$EUID" -eq 0 ] && [ "$OS" != nixos ]; then
  c_err "Do not run as root — the script will ask for sudo when it needs it."
  exit 1
fi

# ───────────────────── git helper (non-NixOS path) ─────────────────────
ensure_git() {
  command -v git >/dev/null 2>&1
}
git_run() { git "$@"; }

# ════════════════════════ NIXOS (declarative flake flow) ════════════════════════
# Always consume Edots via the remote flake. Local path: flakes + dirty trees
# caused the classic "git: No such file or directory" / dirty-tree lock failures.
# Style inspired by duxlabs DMS NixOS docs: inputs → modules → enable → rebuild.
EDOTS_FLAKE_URL="${EDOTS_FLAKE_URL:-github:Edgit13/Dotfiles?dir=nix}"
EDOTS_FLAKE_HOST="${EDOTS_FLAKE_HOST:-edots}"
NIX_CONFIG_BACKUP=""
NIX_FLAKE_BACKUP=""
NIX_FLAKE_CREATED=0
NIX_PASSWORD_HASH=""

nix_root() {
  if [ "${EDOTS_NIX_TEST_MODE:-0}" = "1" ]; then "$@"; return $?; fi
  if [ "$EUID" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

nix_arch() {
  case "$(uname -m)" in
    x86_64|amd64)  echo "x86_64-linux" ;;
    aarch64|arm64) echo "aarch64-linux" ;;
    *)             echo "$(uname -m)-linux" ;;
  esac
}

nix_prepare() {
  export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG
}extra-experimental-features = nix-command flakes"
}

nix_flake_command_help() {
  cat <<EOF
  sudo nix --extra-experimental-features 'nix-command flakes' \\
    flake update edots --flake /etc/nixos
  sudo nixos-rebuild switch --flake path:/etc/nixos#edots
EOF
}

nix_validate_choices() {
  local invalid=0
  case "${PICK_FM:-nautilus}" in
    nautilus|dolphin|yazi|none) ;; *) c_err "Unsupported NixOS file manager: $PICK_FM"; invalid=1 ;; esac
  case "${PICK_BROWSER:-firefox}" in
    firefox|chromium|brave|none) ;; *) c_err "Unsupported NixOS browser: $PICK_BROWSER (choose firefox, chromium, brave, or none)"; invalid=1 ;; esac
  case "${PICK_TERM:-kitty}" in
    kitty|ghostty|alacritty|none) ;; *) c_err "Invalid terminal: $PICK_TERM"; invalid=1 ;; esac
  case "${PICK_IDE:-neovim}" in
    neovim|vscode|zed|none) ;; *) c_err "Unsupported NixOS editor: $PICK_IDE (choose neovim, vscode, zed, or none)"; invalid=1 ;; esac
  case "${PICK_MEDIA:-vlc}" in
    vlc|mpv|none) ;; *) c_err "Invalid media player: $PICK_MEDIA"; invalid=1 ;; esac
  case "${PICK_BAR_STYLE:-full}" in
    full|pill|islands|nothing|punktum) ;; *) c_err "Invalid bar style: $PICK_BAR_STYLE"; invalid=1 ;; esac
  if [[ ! "${USER_NAME:-}" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    c_err "Choose a lowercase username beginning with a letter or '_' and using only letters, digits, '_' or '-'."
    invalid=1
  fi
  if [[ ! "${EDOTS_FLAKE_HOST:-edots}" =~ ^[a-zA-Z_][a-zA-Z0-9_-]*$ ]]; then
    c_err "Invalid NixOS flake host name: ${EDOTS_FLAKE_HOST:-}"
    invalid=1
  fi
  [ "$invalid" -eq 0 ] || return 1

  c_ok "Installer choices validated"
  return 0
}

nix_get_password_hash() {
  [ -n "$NIX_PASSWORD_HASH" ] && return 0
  local password="" confirmation=""

  if [ -n "$USER_PASS" ]; then
    password="$USER_PASS"
  elif [ "$AUTO" = 1 ] || [ "$UI_TTY" != 1 ] || [ ! -r /dev/tty ]; then
    c_err "A new account needs a password. Use the hidden prompt or set EDOTS_PASSWORD for --auto."
    return 1
  else
    IFS= read -r -s -p "New account password (8+ characters): " password </dev/tty || return 1
    printf '\n' >/dev/tty
    IFS= read -r -s -p "Confirm password: " confirmation </dev/tty || return 1
    printf '\n' >/dev/tty
    if [ "$password" != "$confirmation" ]; then
      unset password confirmation
      c_err "Passwords do not match."
      return 1
    fi
    unset confirmation
  fi

  if [ "${#password}" -lt 8 ]; then
    unset password USER_PASS
    c_err "Use a password with at least 8 characters."
    return 1
  fi
  if ! command -v openssl >/dev/null 2>&1; then
    unset password USER_PASS
    c_err "openssl is required to hash the new account password."
    return 1
  fi
  NIX_PASSWORD_HASH="$(printf '%s\n' "$password" | openssl passwd -6 -stdin)" || {
    unset password USER_PASS
    c_err "Could not hash the new account password."
    return 1
  }
  unset password USER_PASS
  case "$NIX_PASSWORD_HASH" in
    '$6$'*) return 0 ;;
    *) NIX_PASSWORD_HASH=""; c_err "Password hashing returned an unexpected result."; return 1 ;;
  esac
}

nix_write_password_hash() {
  local target_root="$1" tmp
  [ -n "$NIX_PASSWORD_HASH" ] || {
    c_err "No hashed password is available for the new account."
    return 1
  }
  tmp="$(mktemp)" || return 1
  (umask 077; printf '%s\n' "$NIX_PASSWORD_HASH" > "$tmp") || {
    rm -f "$tmp"
    c_err "Could not write the temporary password hash."
    return 1
  }
  if ! nix_root install -D -m 600 "$tmp" "$target_root/etc/edots-password-hash"; then
    rm -f "$tmp"
    c_err "Could not securely write the password hash to the target system."
    return 1
  fi
  rm -f "$tmp"
}

nix_refresh_edots_input() {
  local etc_dir="$1"

  c_info "Updating Edots flake input..."
  if [ -f "$etc_dir/flake.lock" ] \
     && nix_root nix --extra-experimental-features 'nix-command flakes' \
          flake update edots --flake "path:$etc_dir"; then
    c_ok "Edots flake input is up to date"
    return 0
  fi

  c_info "Creating the flake lock file..."
  if nix_root nix --extra-experimental-features 'nix-command flakes' \
      flake lock --flake "path:$etc_dir"; then
    c_ok "Flake inputs are locked"
    return 0
  fi

  c_err "Could not create or update the flake lock."
  return 1
}

# Evaluate the final system derivation before nixos-rebuild/nixos-install.
# This catches broken home-manager links and missing package/module attributes
# early, while the current system is still untouched.
nix_check_config() {
  local flake_ref="$1"
  local attr="nixosConfigurations.${EDOTS_FLAKE_HOST}.config.system.build.toplevel.drvPath"

  c_info "Checking NixOS configuration..."
  if nix --extra-experimental-features 'nix-command flakes' \
      eval --impure --raw "${flake_ref}#${attr}" >/dev/null 2>&1; then
    c_ok "NixOS configuration evaluates"
    return 0
  fi

  c_err "NixOS configuration failed to evaluate."
  nix --extra-experimental-features 'nix-command flakes' \
    eval --impure --raw --show-trace "${flake_ref}#${attr}"
  c_info "The current system was not changed."
  return 1
}

# ── help text for users who already manage their own flake ──
nix_flake_help() {
  cat <<EOF
─────────────────────────────────────────────────────────────
You already have a flake at /etc/nixos/flake.nix.

Keep your flake and add Edots as an input and module:

  # In inputs:
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.home-manager.url = "github:nix-community/home-manager";
  inputs.home-manager.inputs.nixpkgs.follows = "nixpkgs";
  inputs.mango.url = "github:mangowm/mango";
  inputs.mango.inputs.nixpkgs.follows = "nixpkgs";
  inputs.edots.url = "$EDOTS_FLAKE_URL";
  inputs.edots.inputs.nixpkgs.follows = "nixpkgs";
  inputs.edots.inputs.home-manager.follows = "home-manager";
  inputs.edots.inputs.mango.follows = "mango";

  # In nixosSystem.modules:
  inputs.home-manager.nixosModules.home-manager
  inputs.mango.nixosModules.mango
  inputs.edots.nixosModules.edots
  ({ ... }: {
    home-manager.sharedModules = [ inputs.edots.homeManagerModules.edots ];
  })

Then put these options in configuration.nix:

  edots.enable = true;
  edots.apps = {
    fileManager = "${PICK_FM:-nautilus}";
    browser = "${PICK_BROWSER:-firefox}";
    terminal = "${PICK_TERM:-kitty}";
    editor = "${PICK_IDE:-neovim}";
    media = "${PICK_MEDIA:-vlc}";
  };
  programs.mango.enable = true;
  home-manager.users."$USER_NAME" = { osConfig, lib, ... }: {
    edots.home.enable = true;
    edots.home.barStyle = "${PICK_BAR_STYLE:-full}";
    home.stateVersion = lib.mkDefault osConfig.system.stateVersion;
  };

Update and rebuild:
  sudo nix flake update edots --flake /etc/nixos
  sudo nixos-rebuild switch --flake path:/etc/nixos#YOUR_HOST

Docs: https://ekhub.pp.ua
─────────────────────────────────────────────────────────────
EOF
}

# Write the generated options into configuration.nix. The flake only wires inputs.
nix_write_configuration_edots() {
  local etc_dir="$1" mode="${2:-existing}" disk="${3:-}"
  local cfg="$etc_dir/configuration.nix" tmp clean closing backup
  local disk_block="" user_block=""
  NIX_CONFIG_BACKUP=""
  [ -f "$cfg" ] || return 1

  if [ "$mode" = "fresh" ]; then
    user_block="  users.users.\"$USER_NAME\" = {
    isNormalUser = true;
    hashedPasswordFile = \"/etc/edots-password-hash\";
    extraGroups = [ \"wheel\" \"networkmanager\" \"video\" \"audio\" \"input\" \"libvirtd\" ];
  };

"
  fi

  if [ -n "$disk" ]; then
    [[ "$disk" =~ ^/dev/[a-zA-Z0-9._/-]+$ ]] || {
      c_err "Invalid disk path for the generated NixOS configuration: $disk"
      return 1
    }
    disk_block="  disko.devices.disk.main = {
    type = \"disk\";
    device = \"$disk\";
    content = {
      type = \"gpt\";
      partitions = {
        ESP = {
          type = \"EF00\";
          size = \"1G\";
          content = {
            type = \"filesystem\";
            format = \"vfat\";
            mountpoint = \"/boot\";
            mountOptions = [ \"umask=0077\" ];
          };
        };
        root = {
          size = \"100%\";
          content = {
            type = \"filesystem\";
            format = \"ext4\";
            mountpoint = \"/\";
          };
        };
      };
    };
  };

"
  fi

  clean="$(mktemp)"
  if ! awk '
    BEGIN { skip=0; malformed=0 }
    /^# >>> EDOTS CONFIG BEGIN$/ { if (skip) malformed=1; skip=1; next }
    /^# <<< EDOTS CONFIG END$/ { if (!skip) malformed=1; skip=0; next }
    !skip { print }
    END { if (skip || malformed) exit 2 }
  ' "$cfg" > "$clean"; then
    rm -f "$clean"
    c_err "$cfg contains an incomplete Edots block; refusing to rewrite it."
    return 1
  fi

  if grep -Eq '^[[:space:]]*(edots\.|home-manager([.]|[[:space:]]*=)|programs\.mango\.enable[[:space:]]*=)' "$clean" \
     || { [ "$mode" = "fresh" ] \
          && grep -Eq "^[[:space:]]*users\\.users(\\.\"$USER_NAME\"|\\.$USER_NAME|[[:space:]]*=)" "$clean"; } \
     || { [ -n "$disk" ] \
          && grep -Eq '^[[:space:]]*disko\.devices([.]|[[:space:]]*=)' "$clean"; }; then
    rm -f "$clean"
    c_err "$cfg already defines options this installer needs to manage."
    c_info "No changes were made. Merge the Edots options into that configuration manually."
    return 1
  fi

  tmp="$(mktemp)"
  closing="$(awk 'NF { line=$0 } END { print line }' "$clean")"
  case "$closing" in
    '}'|'};') ;;
    *)
      rm -f "$clean" "$tmp"
      c_err "$cfg does not end with a plain NixOS module attrset; refusing to modify it."
      c_info "Keep your configuration unchanged and add Edots manually using the integration guide."
      return 1 ;;
  esac
  if ! awk '
    { lines[NR]=$0 }
    END {
      last=NR
      while (last > 0 && lines[last] ~ /^[[:space:]]*$/) last--
      if (last == 0) exit 2
      for (i=1; i<last; i++) print lines[i]
    }
  ' "$clean" > "$tmp"; then
    rm -f "$clean" "$tmp"
    c_err "Could not locate the end of $cfg."
    return 1
  fi

  cat >> "$tmp" <<EOF

# >>> EDOTS CONFIG BEGIN
  edots.enable = true;
  edots.apps = {
    fileManager = "${PICK_FM:-nautilus}";
    browser = "${PICK_BROWSER:-firefox}";
    terminal = "${PICK_TERM:-kitty}";
    editor = "${PICK_IDE:-neovim}";
    media = "${PICK_MEDIA:-vlc}";
  };
  edots.components.extraTerminals = $nix_extra_terminals;
  edots.components.shellExtras = $nix_shell_extras;
  edots.components.ai = $nix_ai;
  edots.components.gaming = $nix_gaming;
  edots.bluetooth.enable = $nix_bluetooth;
  edots.steam.enable = $nix_gaming;
  edots.printing.enable = true;
  edots.flatpak.enable = $nix_flatpak;

  programs.mango.enable = true;
  home-manager.useUserPackages = true;
  home-manager.useGlobalPkgs = true;
  home-manager.users."$USER_NAME" = { osConfig, lib, ... }: {
    edots.home.enable = true;
    edots.home.barStyle = "${PICK_BAR_STYLE:-full}";
    edots.home.applications = {
      fileManager = "${PICK_FM:-nautilus}";
      browser = "${PICK_BROWSER:-firefox}";
      terminal = "${PICK_TERM:-kitty}";
      editor = "${PICK_IDE:-neovim}";
      media = "${PICK_MEDIA:-vlc}";
    };
    home.stateVersion = lib.mkDefault osConfig.system.stateVersion;
  };

$disk_block$user_block
# <<< EDOTS CONFIG END
EOF

  printf '%s\n' "$closing" >> "$tmp"
  backup="${cfg}.bak.$(date +%Y%m%d-%H%M%S).$$"
  if ! nix_root cp -a "$cfg" "$backup"; then
    rm -f "$clean" "$tmp"
    c_err "Could not back up $cfg; leaving it untouched."
    return 1
  fi
  if ! nix_root install -m 644 "$tmp" "${cfg}.new.$$" \
      || ! nix_root mv "${cfg}.new.$$" "$cfg"; then
    nix_root rm -f "${cfg}.new.$$"
    rm -f "$clean" "$tmp"
    c_err "Could not safely update $cfg. Original backup: $backup"
    return 1
  fi
  NIX_CONFIG_BACKUP="$backup"
  NIX_FLAKE_BACKUP=""
  rm -f "$clean"
  rm -f "$tmp"
  c_ok "updated $cfg (canonical machine configuration)"
}

# Write a minimal flake that imports the canonical configuration.nix.
nix_write_flake() {
  local etc_dir="$1" mode="${2:-existing}" disk="${3:-}"
  local arch cfg tmp dest hw_import="" backup
  local nix_extra_terminals="false" nix_shell_extras="false"
  local nix_ai="false" nix_gaming="true" nix_flatpak="true" nix_bluetooth="true"
  arch="$(nix_arch)"
  cfg="$etc_dir/configuration.nix"
  dest="$etc_dir/flake.nix"
  NIX_FLAKE_BACKUP=""
  NIX_FLAKE_CREATED=0

  if [ -f "$etc_dir/hardware-configuration.nix" ] \
     && ! grep -q 'hardware-configuration\.nix' "$cfg" 2>/dev/null; then
    hw_import="        ./hardware-configuration.nix"$'\n'
  fi

  if [ -f "$dest" ] \
     && ! grep -Eq 'Generated by Edots install\.sh|github:Edgit13/Dotfiles\?dir=nix' "$dest"; then
    c_err "$dest is not an Edots-generated flake; it was left untouched."
    return 1
  fi

  group_on terminals && nix_extra_terminals="true"
  group_on shell && nix_shell_extras="true"
  group_on ai && nix_ai="true"
  group_on gaming && nix_gaming="true" || nix_gaming="false"
  group_on flatpak && nix_flatpak="true" || nix_flatpak="false"
  group_on bluetooth && nix_bluetooth="true" || nix_bluetooth="false"

  nix_write_configuration_edots "$etc_dir" "$mode" "$disk" || return 1

  tmp="$(mktemp)"
  cat > "$tmp" <<EOF
# Generated by Edots install.sh
# Flake only connects inputs/modules. Machine settings live in ./configuration.nix.
# Rebuild:  sudo nixos-rebuild switch --flake path:$etc_dir#$EDOTS_FLAKE_HOST
{
  description = "Edots NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mango = {
      url = "github:mangowm/mango";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    edots = {
      url = "$EDOTS_FLAKE_URL";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
      inputs.mango.follows = "mango";
    };
  };

  outputs = { self, nixpkgs, home-manager, mango, disko, edots, ... }:
  let
    system = "$arch";
  in {
    nixosConfigurations.$EDOTS_FLAKE_HOST = nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
${hw_import}        ./configuration.nix
        home-manager.nixosModules.home-manager
        mango.nixosModules.mango
        disko.nixosModules.disko
        edots.nixosModules.edots
        ({ ... }: {
          home-manager.sharedModules = [ edots.homeManagerModules.edots ];
        })
      ];
    };
  };
}
EOF

  if [ -f "$dest" ]; then
    backup="${dest}.bak.$(date +%Y%m%d-%H%M%S).$$"
    if ! nix_root cp -a "$dest" "$backup"; then
      rm -f "$tmp"
      c_err "Could not back up $dest; leaving it untouched."
      return 1
    fi
    NIX_FLAKE_BACKUP="$backup"
  else
    NIX_FLAKE_CREATED=1
  fi

  nix_root mkdir -p "$etc_dir"
  if ! nix_root install -m 644 "$tmp" "${dest}.new.$$" \
      || ! nix_root mv "${dest}.new.$$" "$dest"; then
    nix_root rm -f "${dest}.new.$$"
    rm -f "$tmp"
    c_err "Could not safely update $dest."
    return 1
  fi
  rm -f "$tmp"
  c_ok "wrote $dest (remote edots input)"
}

nix_manual_steps() {
  cat <<EOF
NixOS + Edots install choices:

  Guided install uses nix-community/disko with a GPT + EFI + ext4 layout.
  The selected disk is erased only after an exact-path confirmation.
  Use the mounted-target option for Btrfs, LUKS, swap, dual-boot, BIOS or
  any custom partition layout; mount the target at /mnt first.

  You can inspect disks with: lsblk -f
  Official NixOS guide: https://wiki.nixos.org/wiki/NixOS_Installation_Guide
  Disko templates: https://github.com/nix-community/disko-templates

Alternative (already running NixOS):
  Follow the flake snippet printed by the installer help, or see:
  Docs: https://ekhub.pp.ua
  Update an existing Edots flake with:
$(nix_flake_command_help)
EOF
}

nixos_install_target() {
  if ! mountpoint -q /mnt; then
    c_err "/mnt is not a mountpoint — mount the target root first."
    return 1
  fi
  command -v nixos-generate-config >/dev/null 2>&1 || {
    c_err "nixos-generate-config not found (run on the NixOS live ISO)."
    return 1
  }
  command -v nixos-install >/dev/null 2>&1 || {
    c_err "nixos-install not found (run on the NixOS live ISO)."
    return 1
  }

  local etc="/mnt/etc/nixos" disk="${1:-}"
  if [ ! -f "$etc/configuration.nix" ]; then
    c_info "Generating a base NixOS configuration under $etc..."
    if [ -n "$disk" ]; then
      nix_root nixos-generate-config --no-filesystems --root /mnt || {
        c_err "nixos-generate-config failed."
        return 1
      }
    else
      nix_root nixos-generate-config --root /mnt || {
        c_err "nixos-generate-config failed."
        return 1
      }
    fi
  fi
  if [ ! -f "$etc/hardware-configuration.nix" ]; then
    c_err "Missing $etc/hardware-configuration.nix."
    c_info "Generate hardware configuration for the mounted target, then re-run."
    return 1
  fi
  [ -f "$etc/configuration.nix" ] || {
    c_err "missing $etc/configuration.nix"
    return 1
  }

  if ! nix_get_password_hash || ! nix_write_password_hash /mnt; then
    return 1
  fi

  nix_write_flake "$etc" fresh "$disk" || {
    nix_restore_after_failure "$etc"
    return 1
  }
  nix_refresh_edots_input "$etc" || return 1
  nix_check_config "path:$etc" || return 1

  c_info "Installing NixOS with Edots..."
  c_dim "  config: path:$etc#$EDOTS_FLAKE_HOST"
  c_dim "  disk:   ${disk:-already mounted at /mnt}"
  c_dim "  flake:  $EDOTS_FLAKE_URL"

  if nix_root env NIX_CONFIG="$NIX_CONFIG" \
        nixos-install --flake "path:$etc#$EDOTS_FLAKE_HOST" --no-root-passwd; then
    c_ok "nixos-install: success"
    return 0
  fi
  c_err "nixos-install failed — see output above."
  c_info "The target system remains mounted at /mnt so you can inspect or retry."
  return 1
}

nixos_reboot_prompt() {
  echo
  c_ok "DONE. Reboot → SDDM → MangoWM session"
  c_info "Login: $USER_NAME"
  c_info "Updates: sudo nixos-rebuild switch --flake path:/etc/nixos#$EDOTS_FLAKE_HOST"
  c_dim "Update Edots: sudo nix --extra-experimental-features 'nix-command flakes' flake update edots --flake /etc/nixos"
  if [ "${EDOTS_NO_REBOOT:-0}" = "1" ]; then
    c_info "EDOTS_NO_REBOOT=1 — not rebooting."
    return 0
  fi
  if [ "$AUTO" = "1" ]; then
    c_warn "AUTO: rebooting in 5 s (Ctrl+C to cancel)..."
    sleep 5
    nix_root reboot
    return $?
  fi
  local rb=""
  rd "Reboot now? [y/N]: " rb
  case "$rb" in
    [Yy]*) nix_root reboot ;;
    *)     c_info "Reboot later: sudo reboot" ;;
  esac
}

nixos_auto_install() {
  echo
  c_warn "Guided install will erase every partition on the selected disk."

  if [ ! -d /sys/firmware/efi ]; then
    c_err "This guided layout requires UEFI. For BIOS or custom layouts, mount partitions under /mnt and use the mounted-target option."
    return 1
  fi
  if [ "$AUTO" = 1 ] && { [ -z "$DISK_ARG" ] || [ "$ERASE_DISK" != 1 ]; }; then
    c_err "--auto will not guess or erase a disk. Specify both --disk=/dev/... and --erase-disk."
    return 1
  fi

  local disk="${DISK_ARG:-}" disk_type mounted confirmation disk_config
  if [ -z "$disk" ]; then
    echo
    lsblk -dnpo NAME,TYPE,SIZE,MODEL | awk '$2=="disk"{printf "  %-22s %8s  %s\n",$1,$3,$4}'
    rd "Target disk (full path, e.g. /dev/nvme0n1): " disk
  fi
  case "$disk" in
    /dev/*) ;;
    *) disk="/dev/$disk" ;;
  esac
  case "$disk" in
    /dev/*) ;;
    *) c_err "Invalid disk path: $disk"; return 1 ;;
  esac
  [[ "$disk" =~ ^/dev/[a-zA-Z0-9._/-]+$ ]] || {
    c_err "Invalid characters in disk path: $disk"
    return 1
  }
  [ -b "$disk" ] || { c_err "$disk is not a block device."; return 1; }
  disk_type="$(lsblk -dnro TYPE "$disk" 2>/dev/null || true)"
  [ "$disk_type" = "disk" ] || { c_err "$disk is not a whole disk."; return 1; }

  mounted="$(lsblk -nrpo MOUNTPOINTS "$disk" 2>/dev/null | sed '/^[[:space:]]*$/d' || true)"
  if [ -n "$mounted" ]; then
    c_err "Refusing to erase a disk with mounted filesystems:"
    printf '%s\n' "$mounted" | sed 's/^/  /'
    return 1
  fi
  if mountpoint -q /mnt; then
    c_err "/mnt is already mounted. Unmount it or use the mounted-target install instead."
    return 1
  fi

  echo
  lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL "$disk"
  if [ "$AUTO" = 1 ]; then
    c_warn "Explicit --erase-disk authorization received for $disk."
  else
    rd "To erase this disk, type ERASE $disk: " confirmation
    [ "$confirmation" = "ERASE $disk" ] || {
      c_info "Cancelled; no disk changes were made."
      return 1
    }
  fi

  if ! nix_get_password_hash; then
    return 1
  fi
  command -v nix >/dev/null 2>&1 || { c_err "nix is not available."; return 1; }
  command -v nixos-generate-config >/dev/null 2>&1 || { c_err "nixos-generate-config is missing."; return 1; }
  command -v nixos-install >/dev/null 2>&1 || { c_err "nixos-install is missing."; return 1; }

  disk_config="$(mktemp)" || return 1
  cat > "$disk_config" <<EOF
{
  disko.devices.disk.main = {
    type = "disk";
    device = "$disk";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          type = "EF00";
          size = "1G";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
EOF

  c_info "Partitioning and formatting with nix-community/disko..."
  if ! nix_root env NIX_CONFIG="$NIX_CONFIG" \
      nix run github:nix-community/disko/latest -- \
        --mode destroy,format,mount "$disk_config"; then
    rm -f "$disk_config"
    c_err "Disko failed. Review the output before retrying."
    return 1
  fi
  rm -f "$disk_config"
  mountpoint -q /mnt || {
    c_err "Disko completed but /mnt is not mounted; refusing to continue."
    return 1
  }
  nixos_install_target "$disk" || return 1
  nixos_reboot_prompt
}

nixos_install_to_mnt() {
  nixos_install_target || return 1
  nixos_reboot_prompt
}

nix_restore_after_failure() {
  local etc_dir="$1"
  if [ -n "$NIX_CONFIG_BACKUP" ] && [ -f "$NIX_CONFIG_BACKUP" ]; then
    nix_root cp -a "$NIX_CONFIG_BACKUP" "$etc_dir/configuration.nix"
    c_warn "Restored configuration.nix; the backup is $NIX_CONFIG_BACKUP"
  fi
  if [ -n "$NIX_FLAKE_BACKUP" ] && [ -f "$NIX_FLAKE_BACKUP" ]; then
    nix_root cp -a "$NIX_FLAKE_BACKUP" "$etc_dir/flake.nix"
  elif [ "$NIX_FLAKE_CREATED" = 1 ]; then
    nix_root rm -f "$etc_dir/flake.nix"
  fi
}

# Integrate into an already-installed NixOS system.
nixos_rebuild_current() {
  command -v nixos-rebuild >/dev/null 2>&1 || {
    c_err "nixos-rebuild not found."
    return 1
  }
  [ -f /etc/nixos/configuration.nix ] || {
    c_err "No /etc/nixos/configuration.nix found; refusing to invent a system configuration."
    return 1
  }

  if [ -f /etc/nixos/flake.nix ] \
     && ! grep -q 'Generated by Edots install\.sh' /etc/nixos/flake.nix; then
    c_warn "/etc/nixos/flake.nix belongs to another configuration and will not be overwritten."
    nix_flake_help
    c_info "No files were changed; apply the integration snippet and rerun."
    return 2
  fi

  nix_write_flake /etc/nixos existing || {
    nix_restore_after_failure /etc/nixos
    return 1
  }
  nix_refresh_edots_input /etc/nixos || {
    nix_restore_after_failure /etc/nixos
    return 1
  }
  nix_check_config "path:/etc/nixos" || {
    nix_restore_after_failure /etc/nixos
    return 1
  }

  c_info "Building: nixos-rebuild switch --flake path:/etc/nixos#$EDOTS_FLAKE_HOST"
  if nix_root env NIX_CONFIG="$NIX_CONFIG" \
        nixos-rebuild switch --flake "path:/etc/nixos#$EDOTS_FLAKE_HOST"; then
    echo
    c_ok "nixos-rebuild: success"
    c_ok "MangoWM is the default session; the selected applications are in the system profile."
    c_info "Next updates: sudo nixos-rebuild switch --flake path:/etc/nixos#$EDOTS_FLAKE_HOST"
    c_info "Docs: https://ekhub.pp.ua"
    return 0
  fi

  c_err "nixos-rebuild failed; the running system was not switched."
  nix_restore_after_failure /etc/nixos
  return 1
}

install_nixos() {
  [ "$DRY" = 1 ] && {
    c_err "--dry-run is not supported on NixOS yet."
    exit 1
  }
  command -v nix >/dev/null 2>&1 || {
    c_err "nix not in PATH."
    exit 1
  }
  if [ "$AUTO" != 1 ] && [ "$UI_TTY" != 1 ]; then
    c_err "The NixOS installer needs a terminal. Re-run in a terminal or use --auto with explicit disk authorization."
    exit 1
  fi
  sudo_keepalive
  nix_prepare
  c_ok "flakes enabled for this installer run"

  local installed=0 mode="" selection="" rootfs=""
  rootfs="$(findmnt -n -o FSTYPE / 2>/dev/null || true)"
  case "$rootfs" in
    tmpfs|overlay|squashfs|ramfs|iso9660) installed=0 ;;
    *) [ -e /etc/NIXOS ] && installed=1 ;;
  esac

  if [ -z "${USER_NAME:-}" ] || [ "$USER_NAME" = "root" ]; then
    if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
      USER_NAME="$SUDO_USER"
    elif [ "$installed" = 1 ]; then
      USER_NAME="$(awk -F: '$3 >= 1000 && $3 < 65534 { print $1; exit }' /etc/passwd 2>/dev/null || true)"
      [ -n "$USER_NAME" ] || USER_NAME="user"
    elif [ "$AUTO" = 1 ]; then
      USER_NAME="${EDOTS_USER:-user}"
    else
      rd "New login username [user]: " USER_NAME
      USER_NAME="${USER_NAME:-user}"
    fi
  fi

  pick_apps_and_style
  nix_validate_choices || exit 1
  init_groups
  if [ "$AUTO" = 0 ] && [ "$UI_TTY" = 1 ]; then
    pick_groups
  fi

  if [ "$installed" = 1 ]; then
    if [ -n "$DISK_ARG" ] || [ "$RUN_MODE" = "install" ]; then
      mode="install"
    elif [ "$AUTO" = 1 ]; then
      mode="rebuild"
    else
      echo
      c_info "Installed NixOS detected."
      echo "  [r] Add Edots to this system and rebuild (default)"
      echo "  [i] Fresh install to a disk (requires exact erase confirmation)"
      echo "  [m] Show manual install steps"
      echo "  [q] Quit"
      rd "Choice [r/i/m/q]: " selection
      case "$selection" in
        [Ii]*) mode="install" ;;
        [Mm]*) nix_manual_steps; exit 0 ;;
        [Qq]*) c_info "Cancelled."; exit 0 ;;
        *)     mode="rebuild" ;;
      esac
    fi
  else
    if [ "$AUTO" = 1 ]; then
      mode="install"
    else
      echo
      c_info "NixOS installation media or unconfigured host detected."
      echo "  [a] Guided install (UEFI, erases one selected disk)"
      echo "  [i] Install into an already mounted /mnt"
      echo "  [m] Show manual/custom disk-layout steps"
      echo "  [q] Quit"
      rd "Choice [a/i/m/q]: " selection
      case "$selection" in
        [Ii]*) mode="target" ;;
        [Mm]*) nix_manual_steps; exit 0 ;;
        [Qq]*) c_info "Cancelled."; exit 0 ;;
        *)     mode="install" ;;
      esac
    fi
  fi

  case "$mode" in
    rebuild) nixos_rebuild_current || exit $? ;;
    install) nixos_auto_install   || exit $? ;;
    target)  nixos_install_to_mnt || exit $? ;;
  esac
  exit 0
}

if [ "${EDOTS_NIX_TEST_MODE:-0}" = "1" ]; then
  [ -n "${EDOTS_NIX_TEST_DIR:-}" ] || {
    c_err "EDOTS_NIX_TEST_DIR is required in Nix installer test mode."
    exit 2
  }
  USER_NAME="${EDOTS_USER:-testuser}"
  PICK_FM="${EDOTS_FM:-nautilus}"
  PICK_BROWSER="${EDOTS_BROWSER:-firefox}"
  PICK_TERM="${EDOTS_TERM:-kitty}"
  PICK_IDE="${EDOTS_IDE:-neovim}"
  PICK_MEDIA="${EDOTS_MEDIA:-vlc}"
  PICK_BAR_STYLE="${EDOTS_BAR_STYLE:-full}"
  GRP_SEL=(1 1 1 1 1 1 0 1)
  if nix_write_flake "$EDOTS_NIX_TEST_DIR" "${EDOTS_NIX_TEST_KIND:-fresh}" \
      "${EDOTS_NIX_TEST_DISK:-}"; then
    exit 0
  fi
  exit 1
fi


# ───────────────────── --restore ─────────────────────
do_restore() {
  local cfg="${XDG_CONFIG_HOME:-$HOME/.config}" last name dst
  [ -x "$REPO_DIR/sync.sh" ] || { c_err "sync.sh not found in $REPO_DIR — nothing to unlink."; return 1; }
  last="$(ls -d "$HOME"/.config-backup-* 2>/dev/null | sort | tail -1)"
  c_info "Will remove our symlinks (sync.sh unlink)${last:+ and move back files from $last}."
  if [ "$AUTO" = 1 ]; then ans=y; else rd "Continue? [y/N]: " ans; fi
  case "${ans:-n}" in [Yy]*) ;; *) c_info "Cancelled."; return 0 ;; esac
  "$REPO_DIR/sync.sh" unlink
  [ -n "$last" ] || { c_warn "No ~/.config-backup-* found — nothing to restore."; return 0; }
  for p in "$last"/* "$last"/.[!.]*; do
    [ -e "$p" ] || continue
    name="$(basename "$p")"
    case "$name" in
      edots)                  dst="$HOME/edots" ;;
      Wallpapers)             dst="$HOME/Pictures/Wallpapers" ;;
      upkg|utimer|gtk-reload) dst="/usr/local/bin/$name" ;;
      *)                      dst="$cfg/$name" ;;
    esac
    if [ -e "$dst" ] || [ -L "$dst" ]; then c_warn "skip $name — $dst already exists"; continue; fi
    case "$dst" in
      /usr/*) sudo mv "$p" "$dst" ;;
      *) mkdir -p "$(dirname "$dst")"; mv "$p" "$dst" ;;
    esac && c_ok "restored $dst"
  done
}

[ "$RESTORE" = 1 ] && { do_restore; exit $?; }

# ───────────────────── hardware, plan and wallpaper ─────────────────────
detect_hardware
detect_install_state

if [ "$SHOW_HW" = 1 ]; then
  if [ "$JSON_OUT" = 1 ]; then print_hardware_json; else print_hardware_text; fi
  exit 0
fi

if [ "$OS" = nixos ]; then
  install_nixos
  exit $?
fi

if [ -z "$RUN_MODE" ]; then
  if [ "$PREV_INSTALLED" = 1 ]; then
    if [ "$AUTO" = 1 ]; then
      [ "$PREV_FAILED_COUNT" -gt 0 ] && RUN_MODE="fix" || RUN_MODE="update"
    else
      RUN_MODE="fix"
    fi
  else
    RUN_MODE="install"
  fi
  PICK_MODE_INTERACTIVE=1
else
  PICK_MODE_INTERACTIVE=0
fi

resolve_nvidia
init_groups
banner
if [ "$PREV_INSTALLED" = 1 ] && [ "$PICK_MODE_INTERACTIVE" = 1 ] && [ "$AUTO" -eq 0 ] && [ "$UI_TTY" -eq 1 ]; then
  pick_run_mode
fi
pick_apps_and_style
check_hardware
case "$OS" in
  arch) choose_hw_pkgs ;;
  debian|fedora|suse|gentoo) choose_hw_pkgs_generic ;;
esac
case "$OS" in
  arch|debian|fedora|suse|gentoo) [ "$NODEPS" -eq 0 ] && print_plan ;;
esac

if [ "$AUTO" -eq 0 ] && [ "$UI_TTY" -eq 1 ]; then
  if [ "$OS" = arch ] && [ "$NODEPS" -eq 0 ]; then pick_groups; fi
  rd "Continue (${RUN_MODE})? [Y/n]: " _go
  case "${_go:-y}" in
    [Nn]*) c_info "Cancelled."; exit 0 ;;
  esac
  echo
fi

REPORT_ON=1
case "$OS" in
  arch) if [ "$NODEPS" = 1 ]; then STEP_TOTAL=3; else STEP_TOTAL=9; group_on ai && STEP_TOTAL=10; fi ;;
  debian|fedora|suse|gentoo) if [ "$NODEPS" = 1 ]; then STEP_TOTAL=3; else STEP_TOTAL=6; fi ;;
  *) STEP_TOTAL=0 ;;
esac

# ───────────────────── wallpapers (shared across OSes) ─────────────────────
WALLPAPERS_REPO="https://github.com/Edgit13/Rice-Wallpapers.git"
WALLPAPERS_DIR="$HOME/Pictures/Wallpapers"

if ! ensure_git; then
  c_err "git is required for wallpapers and cloning the repo — install git and re-run."
  exit 1
fi

section "Wallpapers"
if [ "$RUN_MODE" = "update" ] && [ -d "$WALLPAPERS_DIR/.git" ]; then
  if run_spin "Updating wallpapers" git_run -C "$WALLPAPERS_DIR" pull --ff-only; then
    c_ok "wallpapers updated"
  else
    c_warn "wallpapers git pull failed"; FAILED+=("wallpapers:pull")
  fi
elif [ "$RUN_MODE" = "fix" ] && [ -d "$WALLPAPERS_DIR/.git" ]; then
  c_ok "wallpapers already present ($WALLPAPERS_DIR)"
else
  echo "Wallpapers live in a separate repo: $WALLPAPERS_REPO"
  echo "If you agree, they will be cloned to: $WALLPAPERS_DIR"
  if [ "$AUTO" = "1" ]; then wp_answer="y"; else
    rd "Install wallpapers? [y/N]: " wp_answer
  fi
  case "$wp_answer" in
    [Yy]*)
      if [ -d "$WALLPAPERS_DIR/.git" ]; then
        c_info "Wallpaper repo exists — pulling..."
        if git_run -C "$WALLPAPERS_DIR" pull --ff-only; then c_ok "wallpapers updated"
        else c_warn "git pull failed"; FAILED+=("wallpapers:pull"); fi
      elif [ -e "$WALLPAPERS_DIR" ]; then
        action=$(ask_conflict "$WALLPAPERS_DIR" skip)
        case "$action" in
          overwrite)
            wp_backup="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
            mkdir -p "$wp_backup"
            mv "$WALLPAPERS_DIR" "$wp_backup/Wallpapers"
            c_warn "old wallpapers moved to $wp_backup/Wallpapers"
            mkdir -p "$(dirname "$WALLPAPERS_DIR")"
            git_run clone "$WALLPAPERS_REPO" "$WALLPAPERS_DIR" && c_ok "wallpapers cloned" \
              || { c_warn "git clone failed"; FAILED+=("wallpapers:clone"); }
            ;;
          append)
            wp_tmp=$(mktemp -d)
            if git_run clone "$WALLPAPERS_REPO" "$wp_tmp/Wallpapers" 2>/dev/null; then
              cp -rn "$wp_tmp/Wallpapers/." "$WALLPAPERS_DIR/" && c_ok "added new files"
            else
              c_warn "git clone failed"; FAILED+=("wallpapers:clone")
            fi
            rm -rf "$wp_tmp"
            ;;
          *) c_info "Wallpapers skipped." ;;
        esac
      else
        mkdir -p "$(dirname "$WALLPAPERS_DIR")"
        c_info "Cloning wallpapers..."
        if git_run clone "$WALLPAPERS_REPO" "$WALLPAPERS_DIR"; then c_ok "wallpapers cloned"
        else c_warn "git clone failed"; FAILED+=("wallpapers:clone"); fi
      fi
      ;;
    *) c_info "Skipping wallpapers (later: git clone $WALLPAPERS_REPO $WALLPAPERS_DIR)." ;;
  esac
fi

# ───────────────────── repo clone ─────────────────────
section "Repository"
if [ -d "$REPO_DIR/.git" ]; then
  if [ "$RUN_MODE" = "update" ]; then
    if [ -n "$(git_run -C "$REPO_DIR" status --porcelain 2>/dev/null)" ]; then
      c_warn "Repo at $REPO_DIR has local changes — skipping git pull"
    elif run_spin "Updating Dotfiles repo" git_run -C "$REPO_DIR" pull --ff-only; then
      c_ok "Dotfiles repo updated"
    else
      c_warn "Dotfiles git pull failed — continuing with current checkout"
    fi
  else
    c_info "Repo already exists at $REPO_DIR — skipping clone."
  fi
elif [ -d "$REPO_DIR" ]; then
  action=$(ask_conflict "$REPO_DIR" skip)
  case "$action" in
    overwrite)
      repo_backup="$REPO_DIR.bak-$(date +%Y%m%d-%H%M%S)"
      mv "$REPO_DIR" "$repo_backup"
      c_warn "old $REPO_DIR moved to $repo_backup"
      git_run clone "$REPO_URL" "$REPO_DIR" || { c_err "git clone failed"; exit 1; }
      ;;
    append)
      c_info "Using existing $REPO_DIR as-is."
      ;;
    *)
      c_err "Clone skipped — cannot continue without the repo."
      exit 1
      ;;
  esac
else
  c_info "Cloning into $REPO_DIR..."
  git_run clone "$REPO_URL" "$REPO_DIR" || { c_err "git clone failed"; exit 1; }
fi
cd "$REPO_DIR" || exit 1


# ════════════════════════ ARCH-BASED ════════════════════════
post_install() {
  section "Finishing"
  write_hw_profile
  # ───────────────────── Edots screen tools (capture) ─────────────────────
  # Screenshot / OCR / Lens / recording live in the bar shell (screentool),
  # so there is no separate QuickSnip process to install.
  if [ -f "$REPO_DIR/quickshell/bar/screentool/ScreenTool.qml" ]; then
    c_ok "screentool present (part of the bar shell)"
  else
    c_warn "quickshell/bar/screentool/ScreenTool.qml missing — capture bind will not work"
    FAILED+=("screentool:missing")
  fi

  # ───────────────────── pnpm ─────────────────────
  if ! command -v pnpm >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
    c_info "pnpm via npm..."
    sudo npm install -g pnpm >/dev/null 2>&1 && c_ok "pnpm" || { c_warn "pnpm failed"; FAILED+=("npm:pnpm"); }
  fi

  # ───────────────────── explicit skips ─────────────────────
  c_warn "SF Pro Display — proprietary, not installed automatically (optional: yay -S otf-san-francisco)."
  c_warn "Cursor 'Moga-Black' — install manually if you want it."

  # ───────────────────── compile pam-auth for the lock screen ─────────────────────
  PAM_SRC="$REPO_DIR/quickshell/bar/lockscreen/pam-auth.c"
  PAM_BIN="$REPO_DIR/quickshell/bar/lockscreen/pam-auth"
  if [ "$DRY" != 1 ] && [ -f "$PAM_SRC" ]; then
    c_info "Compiling lockscreen/pam-auth..."
    if cc -O2 -o "$PAM_BIN" "$PAM_SRC" -lpam; then
      chmod +x "$PAM_BIN"
      c_ok "pam-auth compiled"
    else
      c_warn "pam-auth compile failed (need gcc + pam headers)"
      FAILED+=("pam-auth")
    fi
  fi

  # ───────────────────── sync.sh install (symlinks + hardware config gen) ─────────────────────
  if [ -x "$REPO_DIR/sync.sh" ]; then
    c_info "Symlinking configs & generating hardware profile via sync.sh..."
    EDOTS_CONFIG_FORCE=$([ "$RUN_MODE" = "install" ] && echo 1 || echo 0) \
      "$REPO_DIR/sync.sh" $([ "$DRY" = 1 ] && echo --dry-run) install
  else
    c_warn "sync.sh not found or not executable — link configs manually."
  fi

  # ───────────────────── apply chosen bar style & default apps ─────────────────────
  if [ "$DRY" = 1 ]; then
    c_dry "apply bar style (${PICK_BAR_STYLE:-full}) and default apps (fm=${PICK_FM:-nautilus}, browser=${PICK_BROWSER:-firefox}, term=${PICK_TERM:-kitty}, ide=${PICK_IDE:-neovim}, media=${PICK_MEDIA:-vlc})"
  elif command -v python3 >/dev/null 2>&1; then
    local cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/config"
    local bar_style="full" theme_design="material"
    case "${PICK_BAR_STYLE:-full}" in
      full)    bar_style="full";    theme_design="material" ;;
      pill)    bar_style="pill";    theme_design="material" ;;
      islands) bar_style="islands"; theme_design="material" ;;
      nothing) bar_style="pill";    theme_design="nothing" ;;
      punktum) bar_style="islands"; theme_design="punktum" ;;
    esac
    python3 - "$cfg_dir" "$bar_style" "$theme_design" <<'PY' || true
import json, pathlib, sys
cfg_dir, bar_style, theme_design = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]
cfg_dir.mkdir(parents=True, exist_ok=True)
for fname, key, val in [("bar.json", "style", bar_style), ("theme.json", "design", theme_design)]:
    p = cfg_dir / fname
    try:
        data = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
    except Exception:
        data = {}
    if isinstance(data, dict):
        data[key] = val
        p.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
PY
    c_ok "Bar style: ${PICK_BAR_STYLE:-full} (bar=$bar_style, design=$theme_design)"

    if [ -f "$REPO_DIR/edots/bin/apps.py" ]; then
      local fm_cmd="" br_cmd="" term_cmd="" ed_cmd="" med_cmd=""
      case "${PICK_FM:-nautilus}" in
        nautilus)    fm_cmd="nautilus" ;;
        edots-files) fm_cmd="edots-files" ;;
        dolphin)     fm_cmd="dolphin" ;;
        yazi)        fm_cmd="yazi" ;;
      esac
      case "${PICK_BROWSER:-firefox}" in
        firefox)  br_cmd="firefox" ;;
        zen)      br_cmd="zen-browser" ;;
        chromium) br_cmd="chromium" ;;
        brave)    br_cmd="brave" ;;
      esac
      case "${PICK_TERM:-kitty}" in
        kitty)     term_cmd="kitty" ;;
        ghostty)   term_cmd="ghostty" ;;
        alacritty) term_cmd="alacritty" ;;
      esac
      case "${PICK_IDE:-neovim}" in
        neovim) ed_cmd="nvim" ;;
        vscode) ed_cmd="code" ;;
        zed)    ed_cmd="zeditor" ;;
        cursor) ed_cmd="cursor" ;;
      esac
      case "${PICK_MEDIA:-vlc}" in
        vlc) med_cmd="vlc" ;;
        mpv) med_cmd="mpv" ;;
      esac
      [ -n "$fm_cmd" ]   && python3 "$REPO_DIR/edots/bin/apps.py" set fileManager "$fm_cmd" >/dev/null 2>&1 || true
      [ -n "$br_cmd" ]   && python3 "$REPO_DIR/edots/bin/apps.py" set browser "$br_cmd" >/dev/null 2>&1 || true
      [ -n "$term_cmd" ] && python3 "$REPO_DIR/edots/bin/apps.py" set terminal "$term_cmd" >/dev/null 2>&1 || true
      [ -n "$ed_cmd" ]   && python3 "$REPO_DIR/edots/bin/apps.py" set editor "$ed_cmd" >/dev/null 2>&1 || true
      [ -n "$med_cmd" ]  && python3 "$REPO_DIR/edots/bin/apps.py" set video "$med_cmd" >/dev/null 2>&1 || true
      python3 "$REPO_DIR/edots/bin/apps.py" apply --quiet >/dev/null 2>&1 || true
      c_ok "Default apps configured (FM: ${PICK_FM:-nautilus}, Browser: ${PICK_BROWSER:-firefox}, Term: ${PICK_TERM:-kitty}, IDE: ${PICK_IDE:-neovim}, Media: ${PICK_MEDIA:-vlc})"
    fi
  fi

  # ───────────────────── systemd user services ─────────────────────
  if [ "$DRY" = 1 ]; then
    c_dry "enable + start swayidle.service"
  else
    mkdir -p "$HOME/.config/systemd/user"
    systemctl --user daemon-reload || true

    for unit in swayidle; do
      if [ -f "$HOME/.config/systemd/user/$unit.service" ]; then
        if systemctl --user enable --now "$unit.service"; then
          c_ok "$unit.service enabled + started"
        else
          c_warn "$unit.service failed to enable"; FAILED+=("systemd:$unit")
        fi
      else
        c_warn "$unit.service missing (sync.sh should have linked it)"
        FAILED+=("systemd:missing:$unit")
      fi
    done

    # Pick up the newly linked D-Bus service file without a re-login, then
    # restart so xdg-desktop-portal refreshes its backend list.
    if command -v busctl >/dev/null 2>&1; then
      busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
    fi
    # xdg-desktop-portal picks up the new Edots backend only after a restart.
    if systemctl --user restart xdg-desktop-portal.service 2>/dev/null; then
      c_ok "xdg-desktop-portal restarted"
    else
      c_warn "xdg-desktop-portal restart failed (it will reload on next login)"
    fi

    # Older installs shipped a separate logind-watch unit. Locking now goes
    # through the bar shell's `ilock` IPC, so that unit only restart-loops.
    if [ -f "$HOME/.config/systemd/user/edots-lockscreen.service" ]; then
      c_warn "obsolete edots-lockscreen.service found — disable it:"
      c_warn "  systemctl --user disable --now edots-lockscreen.service"
      FAILED+=("systemd:obsolete:edots-lockscreen")
    fi

    # The shell runs its own notification daemon. swaync ships a D-Bus service
    # file for org.freedesktop.Notifications, so systemd starts it whenever a
    # notification arrives while the shell is down (restart, crash) — it then
    # dies with "Could not acquire notification name" and restart-loops.
    if systemctl --user mask swaync.service 2>/dev/null; then
      c_ok "swaync.service masked (the shell has its own notification daemon)"
    else
      c_warn "could not mask swaync.service"; FAILED+=("systemd:mask:swaync")
    fi
  fi

  # ───────────────────── enable initial colour generation ─────────────────────
  if [ "$DRY" = 1 ]; then
    c_dry "generate the palette from the first wallpaper"
  elif command -v python3 >/dev/null; then
    wp=""
    # Keep the wallpaper that is currently displayed; never pick a random file.
    if command -v awww >/dev/null 2>&1; then
      wp="$(awww query 2>/dev/null | sed -nE 's/.*currently displaying: (image|animated|video): //p' | head -n1 || true)"
      [ -f "${wp:-}" ] || wp=""
    fi
    if [ -z "${wp:-}" ] && [ -f "$HOME/.config/quickshell/config/current-wallpaper.txt" ]; then
      wp="$(head -n1 "$HOME/.config/quickshell/config/current-wallpaper.txt" 2>/dev/null || true)"
      [ -f "${wp:-}" ] || wp=""
    fi
    if [ -z "${wp:-}" ]; then
      wp=$(find "$HOME/Pictures/Wallpapers" -type f \
           \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
           -print -quit 2>/dev/null)
    fi
    if [ -n "${wp:-}" ]; then
      c_info "Generating palette from $wp ..."
      python3 "$REPO_DIR/mango/scripts/wallcolors.py" "$wp" \
        && c_ok "palette generated" \
        || { c_warn "wallcolors.py failed"; FAILED+=("wallcolors"); }
    else
      c_warn "no wallpapers found — palette not generated"
    fi
  fi

  # ───────────────────── wallpaper colour index ─────────────────────
  if [ "$DRY" != 1 ] && [ -f "$REPO_DIR/quickshell/scripts/wallpaper_color_index.py" ] \
     && command -v python3 >/dev/null; then
    if python3 -c 'import PIL' >/dev/null 2>&1; then
      c_info "Indexing wallpapers by colour..."
      python3 "$REPO_DIR/quickshell/scripts/wallpaper_color_index.py" >/dev/null 2>&1 \
        && c_ok "wallpaper colour index built" \
        || { c_warn "wallpaper colour index failed (non-fatal)"; FAILED+=("wallpaper-index"); }
    else
      c_warn "Pillow missing — wallpaper colour index skipped (python-pillow / pip install pillow)"
    fi
  fi

  # ───────────────────── Firefox chrome files ─────────────────────
  if [ "$DRY" != 1 ] && command -v firefox >/dev/null 2>&1; then
    if [ -x "$REPO_DIR/edots/bin/link-firefox-chrome.sh" ]; then
      c_info "Linking Firefox chrome into the detected profile..."
      if "$REPO_DIR/edots/bin/link-firefox-chrome.sh"; then
        c_ok "Firefox chrome linked (restart Firefox to apply)"
      else
        c_warn "Firefox chrome not linked — run: $REPO_DIR/edots/bin/link-firefox-chrome.sh"
        FAILED+=("firefox-chrome")
      fi
    fi
  fi
}

install_arch() {
  c_info "Detected Arch-based distribution."
  sudo_keepalive

  # ───────────────────── pacman (official repos) ─────────────────────
  PACMAN_PKGS=(
    # Wayland / compositor
    xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk xdg-utils
    swayidle wlr-randr
    # Fonts
    ttf-material-symbols-variable ttf-fira-code ttf-jetbrains-mono
    # Networking / bluetooth
    networkmanager network-manager-applet bluez bluez-utils polkit pciutils
    # Power / audio
    power-profiles-daemon wireplumber pipewire pipewire-pulse pipewire-alsa
    upower
    # Wayland utils
    wl-clipboard brightnessctl wlopm iproute2 iputils slurp grim wf-recorder
    imagemagick
    # Apps (file managers, browsers, media, ... come from the optional groups)
    kitty
    libnotify cpupower playerctl bc
    inotify-tools python python-pip python-pillow python-gobject
    # Shell / dev tools
    fish jq fastfetch neovim git ripgrep fd rofi curl
    eza bat btop cava yazi fzf github-cli
    # PAM headers for bar/lockscreen/pam-auth.c
    gcc pam
    # Notifications + clipboard history
    swaync cliphist
    # Screen capture: OCR, night light, updates, audio studio
    tesseract tesseract-data-eng
    gammastep pacman-contrib easyeffects
  )

  # CPU microcode, GPU userspace, laptop firmware and zram are added only when
  # the detected machine actually needs them (see choose_hw_pkgs).
  choose_hw_pkgs
  PACMAN_PKGS+=("${HW_PKGS[@]}")
  [ "${#HW_PKGS[@]}" -gt 0 ] && c_info "Hardware packages: ${HW_PKGS[*]}"

  # chosen file manager, browser, terminal, IDE, media player
  case "${PICK_FM:-nautilus}" in
    nautilus) PACMAN_PKGS+=(nautilus) ;;
    dolphin)  PACMAN_PKGS+=(dolphin kdialog) ;;
    yazi)     PACMAN_PKGS+=(yazi) ;;
  esac
  case "${PICK_BROWSER:-firefox}" in
    firefox)  PACMAN_PKGS+=(firefox) ;;
    chromium) PACMAN_PKGS+=(chromium) ;;
  esac
  case "${PICK_TERM:-kitty}" in
    ghostty)   PACMAN_PKGS+=(ghostty) ;;
    alacritty) PACMAN_PKGS+=(alacritty) ;;
  esac
  case "${PICK_IDE:-neovim}" in
    zed)    PACMAN_PKGS+=(zed) ;;
  esac
  case "${PICK_MEDIA:-vlc}" in
    vlc) PACMAN_PKGS+=(vlc vlc-plugins-all) ;;
    mpv) PACMAN_PKGS+=(mpv) ;;
  esac

  # optional groups (interactive picker, --with / --without, --minimal)
  local _g _p
  for _g in "${GRP_KEYS[@]}"; do
    for _p in $(grp_pacman "$_g"); do
      if group_on "$_g"; then PACMAN_PKGS+=("$_p"); else PKG_SKIPPED+=("$_p"); fi
    done
  done

  # dedupe: hardware packages may already be in the base list
  _out=()
  for _p in "${PACMAN_PKGS[@]}"; do
    case " ${_out[*]} " in *" $_p "*) ;; *) _out+=("$_p") ;; esac
  done
  PACMAN_PKGS=("${_out[@]}")

  section "Official packages"
  tune_pacman
  if [ "$RUN_MODE" = "update" ]; then
    run_spin "Updating system packages (pacman -Syu)" sudo pacman -Syu --noconfirm || c_warn "pacman -Syu failed — see $LOG_FILE"
  else
    run_spin "Syncing pacman databases" sudo pacman -Sy --noconfirm || c_warn "pacman -Sy failed — see $LOG_FILE"
  fi
  c_info "Installing ${#PACMAN_PKGS[@]} official packages..."
  local pkg pkg_new=0 pkg_old=0 pkg_bad=0 todo=()
  for pkg in "${PACMAN_PKGS[@]}"; do
    if pacman -Qi "$pkg" >/dev/null 2>&1; then
      pkg_old=$((pkg_old + 1)); PKG_PRESENT+=("$pkg")
    else
      todo+=("$pkg")
    fi
  done
  if [ "${#todo[@]}" -gt 0 ]; then
    # one transaction = parallel downloads and a single dependency solve; fall back to one-by-one
    if ! run_spin "pacman: ${#todo[@]} packages" sudo pacman -S --needed --noconfirm "${todo[@]}"; then
      c_warn "batch install failed (a package may be missing) — retrying one by one"
      pkg_begin "${#todo[@]}"
      for pkg in "${todo[@]}"; do
        pkg_tick "$pkg"
        pkg_run "$pkg" sudo pacman -S --needed --noconfirm "$pkg" || true
      done
      pkg_end
    fi
    for pkg in "${todo[@]}"; do
      if [ "$DRY" = 1 ] || pacman -Qi "$pkg" >/dev/null 2>&1; then
        pkg_new=$((pkg_new + 1)); PKG_INSTALLED+=("$pkg")
      else
        pkg_bad=$((pkg_bad + 1)); FAILED+=("pacman:$pkg")
        c_warn "failed: $pkg (pacman) — see $LOG_FILE"
      fi
    done
  fi
  c_ok "Official: $pkg_new new, $pkg_old present$([ "$pkg_bad" -gt 0 ] && echo ", $pkg_bad failed")."

  # ───────────────────── Google Sans Flex (GTK UI font) ─────────────────────
  section "Fonts"
  FONT_DIR="$HOME/.local/share/fonts"
  if [ ! -f "$FONT_DIR/GoogleSansFlex-Regular.ttf" ]; then
    c_info "Downloading Google Sans Flex..."
    mkdir -p "$FONT_DIR"
    if curl -fsSL -o "$FONT_DIR/GoogleSansFlex-Regular.ttf" \
      "https://raw.githubusercontent.com/LineageOS/android_external_google-fonts_google-sans-flex/lineage-23.2/GoogleSansFlex-Regular.ttf"; then
      fc-cache -f "$FONT_DIR" >/dev/null 2>&1
      c_ok "Google Sans Flex (Regular)"
      c_warn "  This is a static Regular instance; for full axes get the variable TTF from fonts.google.com"
    else
      c_warn "Google Sans Flex download failed — install manually"
      FAILED+=("font:google-sans-flex")
    fi
  else
    c_ok "Google Sans Flex already present"
  fi

  setup_tuning

  # ───────────────────── yay bootstrap ─────────────────────
  section "AUR helper"
  if ! command -v yay >/dev/null 2>&1; then
    c_info "yay not found — building from AUR..."
    run_spin "Installing base-devel" sudo pacman -S --needed --noconfirm base-devel git
    local cache_root="${XDG_CACHE_HOME:-$HOME/.cache}"
    if [ "$DRY" = 1 ]; then
      tmpdir="/tmp/edots-yay-dry"
    else
      mkdir -p "$cache_root"
      tmpdir=$(mktemp -d "$cache_root/edots-yay.XXXXXX")
    fi
    if log_cmd git clone https://aur.archlinux.org/yay.git "$tmpdir/yay" && \
       (
         [ "$DRY" = 1 ] || cd "$tmpdir/yay"
         run_spin "Building yay (Go, a few minutes)" makepkg -s --noconfirm && \
         ([ "$DRY" = 1 ] || sudo -n true 2>/dev/null || sudo -v) && \
         run_spin "Installing yay" makepkg -i --noconfirm
       ); then
      c_ok "yay installed"
    else
      c_err "yay build failed — see $LOG_FILE"; FAILED+=("yay-bootstrap")
    fi
    [ "$DRY" = 1 ] || rm -rf "$tmpdir"
  else
    c_ok "yay already present"
  fi

  # ───────────────────── AUR ─────────────────────
  section "AUR packages"
  AUR_PKGS=(
    mangowm-git
    quickshell
    ttf-jetbrains-mono-nerd
    awww
    matugen
  )
  case "${PICK_BROWSER:-firefox}" in
    zen)   AUR_PKGS+=(zen-browser-bin) ;;
    brave) AUR_PKGS+=(brave-bin) ;;
  esac
  case "${PICK_IDE:-neovim}" in
    vscode) AUR_PKGS+=(visual-studio-code-bin) ;;
    cursor) AUR_PKGS+=(cursor-bin) ;;
  esac
  for _g in "${GRP_KEYS[@]}"; do
    group_on "$_g" || continue
    for _p in $(grp_aur "$_g"); do AUR_PKGS+=("$_p"); done
  done
  if command -v yay >/dev/null 2>&1; then
    if [ "$RUN_MODE" = "update" ]; then
      run_spin "Updating AUR packages (yay -Sua)" yay -Sua --noconfirm || c_warn "some AUR updates failed — see $LOG_FILE"
    fi
    c_info "Installing ${#AUR_PKGS[@]} AUR packages..."
    pkg_begin "${#AUR_PKGS[@]}"
    pkg_new=0; pkg_old=0; pkg_bad=0
    for pkg in "${AUR_PKGS[@]}"; do
      pkg_tick "$pkg"
      if pacman -Qi "$pkg" >/dev/null 2>&1; then
        pkg_old=$((pkg_old + 1)); PKG_PRESENT+=("$pkg"); continue
      fi
      if pkg_run "$pkg" yay -S --needed --noconfirm "$pkg"; then
        pkg_new=$((pkg_new + 1)); PKG_INSTALLED+=("$pkg")
      else
        pkg_bad=$((pkg_bad + 1)); FAILED+=("aur:$pkg")
        pkg_note "failed: $pkg (AUR) — see $LOG_FILE"
      fi
    done
    pkg_end
    c_ok "AUR: $pkg_new new, $pkg_old present$([ "$pkg_bad" -gt 0 ] && echo ", $pkg_bad failed")."
  else
    c_warn "yay unavailable — skipping AUR: ${AUR_PKGS[*]}"
    FAILED+=("aur:all (no yay)")
  fi

  section "Login shell"
  ensure_fish_shell
  setup_ai
  post_install
}


# ════════════════════════ DEBIAN / FEDORA / openSUSE / GENTOO ════════════════════════
# Логічна назва → пакет дистрибутива. «a|b» = пробувати по черзі. Порожньо = нема в репозиторіях → вручну.
pkgname() {
  local k="$1" hw
  hw="$(hw_pkgname "$k")"                # hardware keys live above (see choose_hw_pkgs_generic)
  [ -n "$hw" ] && { printf '%s\n' "$hw"; return 0; }
  case "$OS:$k" in
    debian:nm) echo network-manager ;;           fedora:nm) echo NetworkManager ;;     suse:nm) echo NetworkManager ;;
    gentoo:nm) echo net-misc/networkmanager ;;
    debian:swaync) echo sway-notification-center ;; fedora:swaync|suse:swaync) echo SwayNotificationCenter ;;
    gentoo:swaync) echo gui-apps/swaync ;;
    debian:notify) echo libnotify-bin ;;    fedora:notify) echo libnotify ;;         suse:notify) echo libnotify-tools ;;  gentoo:notify) echo x11-libs/libnotify ;;
    debian:imagemagick) echo imagemagick ;;    gentoo:imagemagick) echo media-gfx/imagemagick ;;
    fedora:imagemagick|suse:imagemagick) echo ImageMagick ;;
    debian:tesseract|suse:tesseract) echo tesseract-ocr ;; fedora:tesseract) echo tesseract ;; gentoo:tesseract) echo app-text/tesseract ;;
    debian:python) echo python3 ;; fedora:python|suse:python) echo python3 ;; gentoo:python) echo dev-lang/python ;;
    debian:python-gobject) echo python3-gi ;; fedora:python-gobject|suse:python-gobject) echo python3-gobject ;; gentoo:python-gobject) echo dev-python/pygobject ;;
    gentoo:xdg-desktop-portal) echo gui-libs/xdg-desktop-portal ;;
    gentoo:xdg-desktop-portal-gtk) echo gui-libs/xdg-desktop-portal-gtk ;;
    gentoo:xdg-desktop-portal-wlr) echo gui-libs/xdg-desktop-portal-wlr ;;
    debian:pam-dev) echo libpam0g-dev ;;         fedora:pam-dev|suse:pam-dev) echo pam-devel ;; gentoo:pam-dev) echo sys-libs/pam ;;
    gentoo:gcc) echo sys-devel/gcc ;;
    debian:fonts-mono) echo fonts-jetbrains-mono ;; fedora:fonts-mono) echo jetbrains-mono-fonts-all ;; suse:fonts-mono) echo jetbrains-mono-fonts ;;
    fedora:rofi) echo "rofi-wayland|rofi" ;;
    fedora:quickshell) echo "quickshell" ;;       # потребує COPR (див. install_generic)
    debian:quickshell|suse:quickshell|gentoo:quickshell) echo "" ;;
    *:mangowm|*:awww|*:matugen|*:fonts-icons) echo "" ;;
    gentoo:brightnessctl) echo app-misc/brightnessctl ;;   gentoo:cliphist) echo gui-apps/cliphist ;;
    gentoo:wl-clipboard) echo gui-apps/wl-clipboard ;;     gentoo:swayidle) echo gui-apps/swayidle ;;
    gentoo:grim) echo gui-apps/grim ;;                     gentoo:slurp) echo gui-apps/slurp ;;
    gentoo:wf-recorder) echo gui-apps/wf-recorder ;;       gentoo:wlr-randr) echo gui-apps/wlr-randr ;;
    gentoo:kitty) echo x11-terms/kitty ;;                  gentoo:rofi) echo x11-misc/rofi ;;
    gentoo:ppd) echo sys-power/power-profiles-daemon ;;    gentoo:xdg-utils) echo x11-misc/xdg-utils ;;
    gentoo:pipewire) echo media-video/pipewire ;;          gentoo:wireplumber) echo media-video/wireplumber ;;
    gentoo:upower) echo sys-power/upower ;;                gentoo:playerctl) echo media-sound/playerctl ;;
    gentoo:jq) echo app-misc/jq ;;                         gentoo:git) echo dev-vcs/git ;;
    gentoo:fish) echo app-shells/fish ;;                   gentoo:neovim) echo app-editors/neovim ;;
    gentoo:fastfetch) echo app-misc/fastfetch ;;           gentoo:curl) echo net-misc/curl ;;
    gentoo:*) echo "" ;;
    *:ppd) echo power-profiles-daemon ;;
    *) echo "$k" ;;                                        # однакова назва (kitty, grim, slurp, jq, fish, ...)
  esac
}

pm_install_one() {  # $1 = «a|b|c»  $2 = label for the progress line
  local alt pkg label="${2:-$1}"; IFS='|' read -ra alt <<< "$1"
  for pkg in "${alt[@]}"; do
    case "$OS" in
      debian) pkg_run "$label" sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "$pkg" ;;
      fedora) pkg_run "$label" sudo dnf install -y "$pkg" ;;
      suse)   pkg_run "$label" sudo zypper --non-interactive install "$pkg" ;;
      gentoo) pkg_run "$label" sudo emerge --noreplace --quiet "$pkg" ;;
    esac && return 0
  done
  return 1
}

install_generic() {
  c_info "Detected $OS — generic path (packages one by one; missing ones are listed at the end)."
  sudo_keepalive
  section "Packages"
  case "$OS" in
    debian)
      run_spin "apt-get update" sudo apt-get update || true
      [ "$RUN_MODE" = "update" ] && { run_spin "apt-get upgrade" sudo apt-get upgrade -y || true; }
      ;;
    fedora)
      sudo dnf copr enable -y errornointernet/quickshell >/dev/null 2>&1 || c_warn "COPR errornointernet/quickshell not enabled"
      [ "$RUN_MODE" = "update" ] && { run_spin "dnf upgrade" sudo dnf upgrade -y || true; }
      ;;
    suse)
      [ "$RUN_MODE" = "update" ] && { run_spin "zypper up" sudo zypper --non-interactive up || true; }
      ;;
  esac

  local CORE=(git curl gcc pam-dev python nm brightnessctl cliphist wl-clipboard notify swaync swayidle wlr-randr ppd
              pipewire wireplumber upower playerctl grim slurp wf-recorder imagemagick tesseract rofi kitty jq xdg-utils
              xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr python-gobject
              fonts-mono quickshell mangowm awww matugen fonts-icons)
  local OPT=(fish neovim fastfetch)
  local list=("${CORE[@]}"); [ "$MINIMAL" = 0 ] && list+=("${OPT[@]}")
  list+=("${HW_PKGS_GEN[@]}")
  local out=() p
  for p in "${list[@]}"; do
    case " ${out[*]} " in *" $p "*) ;; *) out+=("$p") ;; esac
  done
  list=("${out[@]}")
  [ "${#HW_PKGS_GEN[@]}" -gt 0 ] && c_info "Hardware extras: ${HW_PKGS_GEN[*]}"

  local k name
  c_info "Installing ${#list[@]} packages..."
  pkg_begin "${#list[@]}"
  for k in "${list[@]}"; do
    pkg_tick "$k"
    name="$(pkgname "$k")"
    if [ -z "$name" ]; then MANUAL+=("$k"); PKG_SKIPPED+=("$k"); continue; fi
    if pm_install_one "$name" "$k"; then PKG_INSTALLED+=("$k")
    else pkg_note "failed: $k ($name)"; FAILED+=("pkg:$k ($name)"); fi
  done
  pkg_end
  c_ok "Installed ${#PKG_INSTALLED[@]}; ${#MANUAL[@]} not in the distro repos (listed at the end)."

  # matugen є в crates.io
  if [[ " ${MANUAL[*]} " == *" matugen "* ]] && command -v cargo >/dev/null 2>&1; then
    if run_spin "matugen via cargo" cargo install matugen; then MANUAL=("${MANUAL[@]/matugen}"); fi
  fi
  for k in "${MANUAL[@]}"; do
    [ -n "$k" ] && FAILED+=("manual:$k")
  done
  c_warn "SF Pro Display — proprietary, install manually if you want it."
  if [ "$NVIDIA_MODE" != none ] && [[ " ${hw_gpu_vendors[*]} " == *" nvidia "* ]]; then
    case "$OS" in
      debian) c_warn "NVIDIA: sudo ubuntu-drivers autoinstall   (or the nvidia-driver package)" ;;
      fedora) c_warn "NVIDIA: enable RPM Fusion, then sudo dnf install akmod-nvidia" ;;
      suse)   c_warn "NVIDIA: sudo zypper install nvidia-video-G06" ;;
      gentoo) c_warn "NVIDIA: sudo emerge x11-drivers/nvidia-drivers" ;;
    esac
  fi
  setup_tuning
  section "Login shell"
  ensure_fish_shell
  post_install
}

# ───────────────────── dispatch ─────────────────────
case "$OS" in
  nixos)
    if [ "$DRY" = 1 ]; then c_err "--dry-run is not supported on NixOS (the flow partitions/rebuilds)."; exit 1; fi
    install_nixos ;;
  arch)
    if [ "$NODEPS" = 1 ]; then c_info "--no-deps: packages skipped"; post_install; else install_arch; fi ;;
  debian|fedora|suse|gentoo)
    if [ "$NODEPS" = 1 ]; then c_info "--no-deps: packages skipped"; post_install; else install_generic; fi ;;
  *)
    c_err "Unsupported distribution (no pacman, apt, dnf, zypper or emerge recognised)."
    c_err "Supported: NixOS, Arch-based, Debian/Ubuntu, Fedora, openSUSE, Gentoo. Try: ./install.sh --no-deps  (configs only)"
    exit 1
    ;;
esac
# ───────────────────── summary ─────────────────────
echo
tui_header "Installation complete" 4 4
tui_steps 3
box_top "Summary (${RUN_MODE})"
if [ "${#FAILED[@]}" -eq 0 ]; then
  box_line "${C_GREEN}${I_OK}${C_RESET} Done in $(fmt_time $(( SECONDS - START_TS ))) — no errors."
else
  box_line "${C_YELLOW}${I_WARN}${C_RESET} Done in $(fmt_time $(( SECONDS - START_TS ))) with ${#FAILED[@]} skipped items:"
  for f in "${FAILED[@]}"; do box_line "  - $f"; done
  box_line "${C_YELLOW}${I_WARN}${C_RESET} Re-run with --fix after resolving, or install manually."
  for f in "${FAILED[@]}"; do
    case "$f" in
      manual:quickshell)  box_line "  quickshell   → https://quickshell.org (build from source / distro overlay)" ;;
      manual:mangowm)     box_line "  MangoWM      → https://github.com/DreamMaoMao/mangowc (build from source)" ;;
      manual:matugen)     box_line "  matugen      → cargo install matugen  (or a release from github.com/InioX/matugen)" ;;
      manual:awww)        box_line "  awww         → https://github.com/LGFae/swww (build from source)" ;;
      manual:fonts-icons) box_line "  Material Symbols Rounded → fonts.google.com/icons → ~/.local/share/fonts, then fc-cache -f" ;;
    esac
  done
fi
box_kv "Packages" "${#PKG_INSTALLED[@]} installed · ${#PKG_PRESENT[@]} already present · ${#PKG_SKIPPED[@]} skipped"
box_kv "Apps"     "FM: ${PICK_FM:-nautilus} · Browser: ${PICK_BROWSER:-firefox} · Term: ${PICK_TERM:-kitty}"
box_kv "Tools"    "IDE: ${PICK_IDE:-neovim} · Media: ${PICK_MEDIA:-vlc} · Bar: ${PICK_BAR_STYLE:-full}"
box_kv "Profile"  "tier $HW_TIER · effects $HW_EFFECTS · LLM ${HW_LLM_MODEL:-none}"
if [ "$TWEAKS" -eq 1 ]; then
  tw=()
  [ "$TWEAK_ZRAM" = 1 ]    && tw+=(zram)
  [ "$TWEAK_TRIM" = 1 ]    && tw+=(fstrim)
  [ "$TWEAK_SYSCTL" = 1 ]  && tw+=(sysctl)
  [ "$TWEAK_IOSCHED" = 1 ] && tw+=(io-sched)
  [ "$TWEAK_PPD" = 1 ]     && tw+=(power)
  [ "$TWEAK_THERMAL" = 1 ] && tw+=(thermald)
  [ "$TWEAK_BT" = 1 ]      && tw+=(bluetooth)
  [ "$TWEAK_NVIDIA" = 1 ]  && tw+=(nvidia)
  box_kv "Tuning" "${tw[*]:-nothing to change}"
else
  box_kv "Tuning" "skipped (--no-tweaks)"
fi
if [ "$DRY" = 1 ]; then
  box_kv "Report" "dry-run — nothing written"
else
  box_kv "Report" "$STATE_DIR/install-report.json"
  box_kv "Hardware" "$STATE_DIR/hardware.json"
  [ -f "$STATE_DIR/config-profile.json" ] && box_kv "Configs" "$STATE_DIR/config-profile.json"
fi
[ -n "${LOG_FILE:-}" ] && box_kv "Log" "$STATE_DIR/latest.log"
box_bot
echo "Next steps:"
echo "  1. Relogin (so fish/swayidle/systemd pick up the environment)."
echo "  2. Bar:      edots reload        (or: qs -p ~/.config/quickshell/bar/shell.qml)"
echo "  3. Settings: edots settings"
echo "  4. Health:   edots doctor"
echo "  5. Lock:     edots lock"
echo "  6. Idle/suspend: systemctl --user status swayidle.service"
