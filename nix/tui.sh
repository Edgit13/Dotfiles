#!/usr/bin/env bash
# Edots guided installer (TUI) for NixOS.
#
# Recommended one-command install (launches this TUI automatically on NixOS):
#   curl -fsSL https://raw.githubusercontent.com/Edgit13/Dotfiles/master/install.sh | bash
#
# Run the TUI directly:
#   curl -fsSL https://raw.githubusercontent.com/Edgit13/Dotfiles/master/nix/tui.sh | bash
#
# EDOTS_TUI_DRY=1 prints the install.sh command instead of installing.
set -uo pipefail
case "${LC_ALL:-${LANG:-}}" in *[Uu][Tt][Ff]*) ;; *) export LC_ALL=C.UTF-8 ;; esac
INSTALL_URL="${EDOTS_INSTALLER_URL:-https://raw.githubusercontent.com/Edgit13/Dotfiles/master/install.sh}"
exec 3</dev/tty || { echo "A terminal is required." >&2; exit 1; }

E=$'\e'; R="${E}[0m"; B="${E}[1m"
if [[ "${TERM:-}" == *256* || -n "${COLORTERM:-}" ]]; then
  AC="${E}[38;5;141m"; BL="${E}[38;5;111m"; GR="${E}[38;5;114m"; RD="${E}[38;5;203m"; DM="${E}[38;5;244m"
else
  AC="${E}[35m"; BL="${E}[34m"; GR="${E}[32m"; RD="${E}[31m"; DM="${E}[2m"
fi
restore() { printf '%s' "$R${E}[?25h${E}[?1049l"; }
trap restore EXIT; trap 'exit 130' INT TERM
printf '%s' "${E}[?1049h${E}[?25l"

LOGO=(
"███████ ██████   ██████  ████████ ███████"
"██      ██   ██ ██    ██    ██    ██     "
"█████   ██   ██ ██    ██    ██    ███████"
"██      ██   ██ ██    ██    ██         ██"
"███████ ██████   ██████     ██    ███████"
)

LIVE=0
case "$(findmnt -n -o FSTYPE / 2>/dev/null || true)" in
  tmpfs|overlay|squashfs|ramfs|iso9660) LIVE=1 ;;
esac
if [ "$LIVE" = 1 ]; then STEPS=(welcome disk account apps extras review)
else STEPS=(welcome apps extras review); fi
if [ -d /sys/firmware/efi ]; then FIRMWARE="UEFI"; else FIRMWARE="BIOS"; fi
STEP=0

rep() { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }

# draw <title> <hint> ; panel lines live in TXT[] and COL[]
draw() {
  local title="$1" hint="$2" cols lines w side=0 i n pad t m row
  cols=$(tput cols 2>/dev/null || echo 80); case "$cols" in ''|*[!0-9]*) cols=80 ;; esac
  lines=$(tput lines 2>/dev/null || echo 24); case "$lines" in ''|*[!0-9]*) lines=24 ;; esac
  [ "$cols" -ge 74 ] && side=16
  w=$(( cols - side - 6 )); [ "$w" -gt 60 ] && w=60
  pad=$(( (cols - side - w - 2) / 2 )); [ "$pad" -lt 0 ] && pad=0
  printf '%s' "${E}[H${E}[2J"
  if [ "$lines" -ge 24 ] && [ "$cols" -ge 44 ]; then
    echo; for t in "${LOGO[@]}"; do printf '%*s%s%s%s\n' $(( (cols - 41) / 2 )) '' "$AC$B" "$t" "$R"; done
    t="NixOS · MangoWM · Quickshell"; printf '%*s%s%s%s\n\n' $(( (cols - ${#t}) / 2 )) '' "$DM" "$t" "$R"
  else printf ' %sEDOTS%s\n' "$AC$B" "$R"; fi
  n=${#TXT[@]}; [ "$n" -lt $(( ${#STEPS[@]} + 1 )) ] && n=$(( ${#STEPS[@]} + 1 ))
  for ((row = -1; row <= n; row++)); do
    printf '%*s' "$pad" ''
    if [ "$side" -gt 0 ]; then
      i=$row
      if (( i >= 0 && i < ${#STEPS[@]} )); then
        if   (( i < STEP ));  then m="$GR*"; elif (( i == STEP )); then m="$AC$B>"; else m="$DM-"; fi
        printf '%s %-13s%s ' "$m" "${STEPS[$i]}" "$R"
      else printf '%*s' "$side" ''; fi
    fi
    if (( row == -1 )); then
      printf '%s┌─ %s%s%s %s┐%s\n' "$BL" "$B" "$title" "$R$BL" "$(rep ─ $(( w - ${#title} - 3 )))" "$R"
    elif (( row == n )); then
      printf '%s└%s┘%s\n' "$BL" "$(rep ─ "$w")" "$R"
    else
      t="${TXT[$row]:-}"; t="${t:0:$((w - 4))}"
      printf '%s│%s  %s%s%s%*s%s│%s\n' "$BL" "$R" "${COL[$row]:-}" "$t" "$R" $(( w - 2 - ${#t} )) '' "$BL" "$R"
    fi
  done
  printf '\n%*s%s%s%s\n' $(( pad + side )) '' "$DM" "$hint" "$R"
}

key() {
  local k r
  IFS= read -rsn1 k <&3 || exit 1
  if [ "$k" = "$E" ]; then
    IFS= read -rsn2 -t 0.1 r <&3 || r=""
    case "$r" in '[A') KEY=up ;; '[B') KEY=down ;; '[D') KEY=back ;; '[C') KEY=enter ;; *) KEY=back ;; esac
  else
    case "$k" in '') KEY=enter ;; ' ') KEY=space ;; k) KEY=up ;; j) KEY=down ;; q) KEY=quit ;; *) KEY=other ;; esac
  fi
  [ "$KEY" = quit ] && exit 0
}

# menu <var> <title> <value:description> ...
menu() {
  local var="$1" title="$2" cur=0 i v d t
  shift 2
  local items=("$@")
  for i in "${!items[@]}"; do [ "${items[$i]%%:*}" = "${!var:-}" ] && cur=$i; done
  while :; do
    TXT=(""); COL=("")
    for i in "${!items[@]}"; do
      v="${items[$i]%%:*}"; d="${items[$i]#*:}"
      printf -v t '%s %-11s %s' "$([ "$i" = "$cur" ] && echo '>' || echo ' ')" "$v" "$d"
      TXT+=("$t"); COL+=("$([ "$i" = "$cur" ] && echo "$AC$B")")
    done
    TXT+=("")
    draw "$title" "↑/↓ select · Enter confirm · ← back · q quit"
    key
    case "$KEY" in
      up) cur=$(( (cur + ${#items[@]} - 1) % ${#items[@]} )) ;;
      down) cur=$(( (cur + 1) % ${#items[@]} )) ;;
      enter) printf -v "$var" '%s' "${items[$cur]%%:*}"; return 0 ;;
      back) return 1 ;;
    esac
  done
}

GK=(terminals shell gaming flatpak bluetooth ai)
GD=("Ghostty, Alacritty" "starship, tree, figlet" "Steam, gamemode" "Flatpak" "Bluetooth" "Ollama")
GS=(1 1 1 1 1 0)
checklist() {
  local cur=0 i t
  while :; do
    TXT=(""); COL=("")
    for i in "${!GK[@]}"; do
      printf -v t '%s [%s] %-11s %s' "$([ "$i" = "$cur" ] && echo '>' || echo ' ')" \
        "$([ "${GS[$i]}" = 1 ] && echo x || echo ' ')" "${GK[$i]}" "${GD[$i]}"
      TXT+=("$t"); COL+=("$([ "$i" = "$cur" ] && echo "$AC$B")")
    done
    TXT+=("")
    draw "Optional components" "Space toggle · Enter continue · ← back · q quit"
    key
    case "$KEY" in
      up) cur=$(( (cur + ${#GK[@]} - 1) % ${#GK[@]} )) ;;
      down) cur=$(( (cur + 1) % ${#GK[@]} )) ;;
      space) GS[$cur]=$(( 1 - GS[$cur] )) ;;
      a) for ((i = 0; i < ${#GK[@]}; i++)); do GS[$i]=1; done ;;
      n) for ((i = 0; i < ${#GK[@]}; i++)); do GS[$i]=0; done ;;
      enter) return 0 ;;
      back) return 1 ;;
    esac
  done
}

# ask <var> <title> <label> [secret] [error] [default]
ask() {
  local var="$1" val="" prompt="$3" secret="${4:-}" message="${5:-}" default="${6:-}"
  local hint="Enter confirm · empty = back"
  [ -n "$default" ] && hint="Enter confirm · empty = $default"
  TXT=("" "$prompt" "" "$message" ""); COL=("" "$B" "" "$RD" "")
  draw "$2" "$hint"
  printf '%s  > ' "${E}[?25h"
  if [ "$secret" = secret ]; then
    IFS= read -rs val <&3 || { printf '%s' "${E}[?25l"; return 1; }
    printf '\n'
  else
    IFS= read -r val <&3 || { printf '%s' "${E}[?25l"; return 1; }
  fi
  printf '%s' "${E}[?25l"
  [ -n "$val" ] || val="$default"
  [ -n "$val" ] || return 1
  printf -v "$var" '%s' "$val"
  return 0
}

page_welcome() {
  local mode="Installed NixOS: add Edots to your current setup"
  [ "$LIVE" = 1 ] && mode="Live NixOS: guided disk install ($FIRMWARE)"
  TXT=("" "Welcome to the Edots installer." "" "$mode" "" "Nothing changes until the final Review screen." "" "Use the arrow keys and Enter to continue." "")
  COL=("" "$AC$B" "" "" "$DM" "" "$GR" "")
  while :; do draw "Welcome" "Enter start · q quit"; key; [ "$KEY" = enter ] && return 0; done
}

page_disk() {
  local d=() name size model mounted
  while read -r name size model; do
    [ -n "$name" ] || continue
    mounted="$(lsblk -nrpo MOUNTPOINTS "$name" 2>/dev/null | tr -d '[:space:]' || true)"
    [ -n "$mounted" ] && continue
    d+=("$name:$size $model")
  done < <(lsblk -dnpo NAME,SIZE,MODEL,TYPE 2>/dev/null | awk '$NF=="disk"{NF--; print}')
  if [ "${#d[@]}" -eq 0 ]; then
    TXT=("" "No unused whole disks found." "" "Detach disks with mounted filesystems or use a custom install." ""); COL=("" "$RD" "" "$DM" "")
    draw "Disk" "Press any key to exit"; key; exit 1
  fi
  menu DISK "Select target disk ($FIRMWARE) — WILL BE ERASED" "${d[@]}" || return 1
}

page_account() {
  local p2 err=""
  if [ -z "${USERNAME:-}" ]; then USERNAME="user"; fi
  while :; do
    ask USERNAME "Account" "Username (lowercase, digits, _ or -)" "" "$err" "$USERNAME" || return 1
    [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ && "$USERNAME" != root ]] && break
    err="Use lowercase letters, digits, _ or - (not root)."
  done
  err=""
  while :; do
    ask PASS "Account" "Password (minimum 8 characters)" secret "$err" || return 1
    [ "${#PASS}" -ge 8 ] && break
    err="Password is too short (minimum 8 characters)."
  done
  err=""
  while :; do
    ask p2 "Account" "Confirm password" secret "$err" || return 1
    [ "$PASS" = "$p2" ] && return 0
    err="Passwords do not match."
  done
}

page_apps() {
  local i=0
  while (( i >= 0 && i < 6 )); do
    case $i in
      0) menu FM "File manager" "nautilus:GNOME Files" "dolphin:KDE Dolphin" "yazi:Terminal file manager" "none:Skip" ;;
      1) menu BROWSER "Web browser" "firefox:Mozilla Firefox" "chromium:Chromium" "brave:Brave" "none:Skip" ;;
      2) menu TERMINAL "Terminal" "kitty:Kitty (default)" "ghostty:Ghostty" "alacritty:Alacritty" "none:Skip" ;;
      3) menu EDITOR_APP "Editor" "neovim:Neovim with Edots config" "vscode:Visual Studio Code" "zed:Zed" "none:Skip" ;;
      4) menu MEDIA "Media player" "vlc:VLC" "mpv:mpv" "none:Skip" ;;
      5) menu BAR "Bar style" "full:Full-width bar" "pill:Floating capsule" "islands:Three floating islands" "nothing:Dot-matrix minimal" "punktum:Dotted graphite accent" ;;
    esac && i=$((i + 1)) || i=$((i - 1))
  done
  (( i == 6 ))
}

page_review() {
  local i on="" confirm=""
  for i in "${!GK[@]}"; do [ "${GS[$i]}" = 1 ] && on+="${GK[$i]} "; done
  while :; do
    TXT=(""); COL=("")
    if [ "$LIVE" = 1 ]; then
      TXT+=("mode      fresh install ($FIRMWARE)" "disk      $DISK  (WILL BE ERASED)" "user      $USERNAME")
      COL+=("" "$RD$B" "")
    else
      TXT+=("mode      rebuild existing NixOS")
      COL+=("")
    fi
    TXT+=("files     $FM" "browser   $BROWSER" "terminal  $TERMINAL" "editor    $EDITOR_APP"
          "media     $MEDIA" "bar       $BAR" "extras    ${on:--}" "")
    while (( ${#COL[@]} < ${#TXT[@]} )); do COL+=(""); done
    TXT+=("Enter — continue" ""); COL+=("$GR$B" "")
    draw "Review" "Enter continue · ← back · q quit"; key
    case "$KEY" in
      back) return 1 ;;
      enter) ;;
      *) continue ;;
    esac
    [ "$LIVE" = 1 ] || return 0
    if menu confirm "Confirm disk erase" \
        "back:Back to review" \
        "install:Erase disk and install Edots"; then
      [ "$confirm" = "install" ] && return 0
    fi
  done
}

DISK="" USERNAME="" PASS="" FM=nautilus BROWSER=firefox TERMINAL=kitty EDITOR_APP=neovim MEDIA=vlc BAR=full
while (( STEP < ${#STEPS[@]} )); do
  case "${STEPS[$STEP]}" in
    extras) checklist ;;
    *) "page_${STEPS[$STEP]}" ;;
  esac && STEP=$((STEP + 1)) || { (( STEP > 0 )) && STEP=$((STEP - 1)); }
done
restore; trap - EXIT

with="" without=""
for i in "${!GK[@]}"; do
  if [ "${GS[$i]}" = 1 ]; then with+="${with:+,}${GK[$i]}"; else without+="${without:+,}${GK[$i]}"; fi
done
args=(--auto "--fm=$FM" "--browser=$BROWSER" "--term=$TERMINAL" "--ide=$EDITOR_APP" "--media=$MEDIA" "--bar-style=$BAR")
[ -n "$with" ] && args+=("--with=$with")
[ -n "$without" ] && args+=("--without=$without")
[ "$LIVE" = 1 ] && args+=("--reinstall" "--disk=$DISK" "--erase-disk" "--user=$USERNAME")

if [ "${EDOTS_TUI_DRY:-0}" = 1 ]; then printf 'install.sh %s\n' "${args[*]}"; exit 0; fi

self="${BASH_SOURCE[0]:-}"
script=""; tmp_script=""
if [ -n "$self" ] && [ -f "$self" ]; then
  candidate="$(dirname "$self")/../install.sh"
  [ -f "$candidate" ] && script="$candidate"
fi
if [ -z "$script" ]; then
  tmp_script="$(mktemp)" || { echo "Could not create a temporary file." >&2; exit 1; }
  script="$tmp_script"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$INSTALL_URL" -o "$script" || { rm -f "$script"; echo "Failed to download install.sh." >&2; exit 1; }
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$script" "$INSTALL_URL" || { rm -f "$script"; echo "Failed to download install.sh." >&2; exit 1; }
  else
    rm -f "$script"; echo "curl or wget is required to download install.sh." >&2; exit 1
  fi
fi

status=0
if [ "$LIVE" = 1 ]; then
  EDOTS_PASSWORD="$PASS" EDOTS_NO_REBOOT=1 bash "$script" "${args[@]}" </dev/tty || status=$?
else
  EDOTS_NO_REBOOT=1 bash "$script" "${args[@]}" </dev/tty || status=$?
fi
[ -n "$tmp_script" ] && rm -f "$tmp_script"
if [ "$status" -ne 0 ]; then
  printf '\nInstallation failed (exit %s). Review the output above and try again.\n' "$status" >&2
  exit "$status"
fi
printf '\n%s%sDone.%s Reboot now to start Edots? [y/N] ' "$GR" "$B" "$R"
read -r a <&3 || a=""
[[ "$a" == [Yy]* ]] && { [ "$EUID" -eq 0 ] && reboot || sudo reboot; }
