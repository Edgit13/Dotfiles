#!/usr/bin/env bash
# Edots TUI installer для NixOS (стиль Ryoku / Omarchy).
#   curl -fsSL https://raw.githubusercontent.com/Edgit13/Dotfiles/master/nix/tui.sh | bash
# EDOTS_TUI_DRY=1 — лише показати команду. Встановлення виконує ../install.sh.
set -uo pipefail
case "${LC_ALL:-${LANG:-}}" in *[Uu][Tt][Ff]*) ;; *) export LC_ALL=C.UTF-8 ;; esac
[ -t 0 ] || exec </dev/tty || { echo "Потрібен термінал." >&2; exit 1; }

RAW="https://raw.githubusercontent.com/Edgit13/Dotfiles/master/install.sh"
E=$'\e'; R="$E[0m"; B="$E[1m"
if [[ "${TERM:-}" == *256* || "${COLORTERM:-}" ]]; then
  AC="$E[38;5;141m"; BL="$E[38;5;111m"; GR="$E[38;5;114m"; RD="$E[38;5;203m"; DM="$E[38;5;244m"
else
  AC="$E[35m"; BL="$E[34m"; GR="$E[32m"; RD="$E[31m"; DM="$E[2m"
fi
restore() { printf '%s' "$R$E[?25h$E[?1049l"; }
trap restore EXIT; trap 'exit 130' INT TERM
printf '%s' "$E[?1049h$E[?25l"

LOGO=(
"███████ ██████   ██████  ████████ ███████"
"██      ██   ██ ██    ██    ██    ██     "
"█████   ██   ██ ██    ██    ██    ███████"
"██      ██   ██ ██    ██    ██         ██"
"███████ ██████   ██████     ██    ███████"
)

LIVE=0
case "$(findmnt -n -o FSTYPE / 2>/dev/null)" in tmpfs|overlay|squashfs|ramfs|iso9660) LIVE=1 ;; esac
if [ "$LIVE" = 1 ]; then STEPS=(welcome disk account apps extras review)
else STEPS=(welcome apps extras review); fi
STEP=0

rep() { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }

# draw "Заголовок" "підказки" ; рядки панелі — в масивах TXT[] та COL[]
draw() {
  local title="$1" hint="$2" cols lines w side=0 i n pad t m row
  cols=$(tput cols 2>/dev/null || echo 80); lines=$(tput lines 2>/dev/null || echo 24)
  [ "$cols" -ge 74 ] && side=16
  w=$(( cols - side - 6 )); [ "$w" -gt 60 ] && w=60
  pad=$(( (cols - side - w - 2) / 2 )); [ "$pad" -lt 0 ] && pad=0
  printf '%s' "$E[H$E[2J"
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
  IFS= read -rsn1 k || exit 1
  if [ "$k" = "$E" ]; then
    IFS= read -rsn2 -t 0.05 r || r=""
    case "$r" in '[A') KEY=up ;; '[B') KEY=down ;; '[D') KEY=back ;; '[C') KEY=enter ;; *) KEY=back ;; esac
  else
    case "$k" in '') KEY=enter ;; ' ') KEY=space ;; k) KEY=up ;; j) KEY=down ;; q) KEY=quit ;; *) KEY=other ;; esac
  fi
  [ "$KEY" = quit ] && exit 0
}

# menu VAR "Заголовок" "значення:опис" ...
menu() {
  local var="$1" title="$2" cur=0 i v d; shift 2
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
    draw "$title" "↑↓ вибір · Enter далі · ← назад · q вихід"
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
    draw "Додатково" "Space увімк/вимк · Enter далі · ← назад"
    key
    case "$KEY" in
      up) cur=$(( (cur + ${#GK[@]} - 1) % ${#GK[@]} )) ;;
      down) cur=$(( (cur + 1) % ${#GK[@]} )) ;;
      space) GS[$cur]=$(( 1 - GS[cur] )) ;;
      enter) return 0 ;;
      back) return 1 ;;
    esac
  done
}

# ask VAR "Заголовок" "Підпис" [secret] ["повідомлення про помилку"]
ask() {
  local var="$1" val=""
  TXT=("" "$3" "" "${5:-}" ""); COL=("" "$B" "" "$RD" "")
  draw "$2" "Enter підтвердити · порожньо = назад"
  printf '%s  > ' "$E[?25h"
  if [ "${4:-}" = secret ]; then IFS= read -rs val; else IFS= read -r val; fi
  printf '%s' "$E[?25l"
  printf -v "$var" '%s' "$val"; [ -n "$val" ]
}

page_welcome() {
  local mode="Встановлена NixOS: додамо Edots і зробимо rebuild"
  [ "$LIVE" = 1 ] && mode="Live ISO: встановлення на диск (UEFI)"
  TXT=("" "Вітаю в Edots!" "" "$mode" "Нічого не зміниться до екрана review." "" "Enter — почати" "")
  COL=("" "$AC$B" "" "" "$DM" "" "$GR" "")
  while :; do draw "Welcome" "Enter далі · q вихід"; key; [ "$KEY" = enter ] && return 0; done
}

page_disk() {
  local d=() name size model
  if [ ! -d /sys/firmware/efi ]; then
    TXT=("" "Потрібен UEFI. Для BIOS — ./install.sh, режим [i]." ""); COL=("" "$RD" "")
    draw "Disk" "будь-яка клавіша — вихід"; key; exit 1
  fi
  while read -r name size model; do d+=("$name:$size $model"); done \
    < <(lsblk -dnpo NAME,SIZE,MODEL,TYPE | awk '$NF=="disk"{NF--; print}')
  [ "${#d[@]}" -gt 0 ] || { restore; echo "Дисків не знайдено." >&2; exit 1; }
  menu DISK "Disk (буде СТЕРТО повністю)" "${d[@]}"
}

page_account() {
  local p2 err=""
  while :; do
    ask USERNAME "Account" "Ім'я користувача (латиницею, малими)" "" "$err" || return 1
    [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ && "$USERNAME" != root ]] && break
    err="Лише a-z, 0-9, _ та -, не root."
  done
  err=""
  while :; do
    ask PASS "Account" "Пароль (від 8 символів)" secret "$err" || return 1
    [ "${#PASS}" -ge 8 ] || { err="Закороткий."; continue; }
    ask p2 "Account" "Повтори пароль" secret || return 1
    [ "$PASS" = "$p2" ] && return 0
    err="Паролі не збігаються."
  done
}

page_apps() {
  local i=0
  while (( i >= 0 && i < 6 )); do
    case $i in
      0) menu FM "Файловий менеджер" "nautilus:GNOME Files" "dolphin:KDE" "yazi:у терміналі" "none:пропустити" ;;
      1) menu BROWSER "Браузер" "firefox:" "chromium:" "brave:" "none:пропустити" ;;
      2) menu TERMINAL "Термінал" "kitty:типовий" "ghostty:" "alacritty:" "none:пропустити" ;;
      3) menu EDITOR_APP "Редактор" "neovim:з конфігом Edots" "vscode:" "zed:" "none:пропустити" ;;
      4) menu MEDIA "Медіаплеєр" "vlc:" "mpv:" "none:пропустити" ;;
      5) menu BAR "Стиль бару" "full:на всю ширину" "pill:капсула" "islands:три острови" "nothing:dot-matrix" "punktum:крапки" ;;
    esac && i=$((i + 1)) || i=$((i - 1))
  done
  (( i == 6 ))
}

page_review() {
  local i on=""
  for i in "${!GK[@]}"; do [ "${GS[$i]}" = 1 ] && on+="${GK[$i]} "; done
  TXT=(""); COL=("")
  [ "$LIVE" = 1 ] && { TXT+=("disk      $DISK  (СТИРАЄТЬСЯ)" "user      $USERNAME"); COL+=("$RD$B" ""); }
  TXT+=("files     $FM" "browser   $BROWSER" "terminal  $TERMINAL" "editor    $EDITOR_APP"
        "media     $MEDIA" "bar       $BAR" "extras    ${on:--}" "")
  while (( ${#COL[@]} < ${#TXT[@]} )); do COL+=(""); done
  TXT+=("Enter — встановити" ""); COL+=("$GR$B" "")
  while :; do
    draw "Review" "Enter встановити · ← назад · q вихід"; key
    case "$KEY" in enter) break ;; back) return 1 ;; esac
  done
  [ "$LIVE" = 0 ] && return 0
  local c
  ask c "Підтвердження" "Введи:  ERASE $DISK" || return 1
  [ "$c" = "ERASE $DISK" ]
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

if [ "${EDOTS_TUI_DRY:-0}" = 1 ]; then echo "install.sh ${args[*]}"; exit 0; fi

self="${BASH_SOURCE[0]:-}"
if [ -n "$self" ] && [ -f "$(dirname "$self")/../install.sh" ]; then
  script="$(dirname "$self")/../install.sh"
else
  script="$(mktemp)"
  curl -fsSL "$RAW" -o "$script" || { echo "Не вдалося завантажити install.sh" >&2; exit 1; }
fi
[ "$LIVE" = 1 ] && export EDOTS_PASSWORD="$PASS"
EDOTS_NO_REBOOT=1 bash "$script" "${args[@]}" || { echo "Встановлення не вдалося, дивись лог вище."; exit 1; }
printf '\n%s%sГотово.%s Перезавантажити зараз? [y/N] ' "$GR" "$B" "$R"
read -r a
[[ "$a" == [Yy]* ]] && { [ "$EUID" = 0 ] && reboot || sudo reboot; }
