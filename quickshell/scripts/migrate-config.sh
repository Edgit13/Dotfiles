#!/usr/bin/env bash
#
# migrate-config.sh — move the bar's runtime state into ~/.config/quickshell/config/.
#
# Older Edots versions kept every JSON file directly in ~/.config/quickshell/.
# The shell now reads and writes ~/.config/quickshell/config/, so this script
# relocates whatever is still sitting in the old flat layout. It is idempotent
# and never destroys data: if both the old and the new file exist, the newer one
# wins and the other is archived under config/.old/.
#
# Called by sync.sh (install) and by install.sh through it; safe to run by hand.

set -uo pipefail

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
QS="$CONFIG_HOME/quickshell"
DST="$QS/config"
OLD="$DST/.old"

[ -d "$QS" ] || exit 0
mkdir -p "$DST" || exit 1

FILES=(
    general.json theme.json bar.json clock.json monitor.json widgets.json
    lockscreen.json session.json capture.json nightlight.json updates.json
    colors.json dock-colors.json settings.json plugins.json
    per-app-audio.json audio-studio.json tasks.json
    current-wallpaper.txt active-preset
)

moved=0

archive() { # archive <path> <name>
    mkdir -p "$OLD" || return 1
    mv -f "$1" "$OLD/$2" || return 1
}

for name in "${FILES[@]}"; do
    src="$QS/$name"
    dst="$DST/$name"
    [ -f "$src" ] || continue
    # Never chase symlinks: on a linked install the repo files are the live ones.
    [ -L "$src" ] && continue

    if [ -e "$dst" ]; then
        if [ "$src" -nt "$dst" ]; then
            archive "$dst" "$name" || continue
            mv -f "$src" "$dst" || continue
        else
            archive "$src" "$name.from-old-layout" || continue
        fi
    else
        mv -f "$src" "$dst" || continue
    fi
    moved=$((moved + 1))
done

# Presets live in a directory of their own.
if [ -d "$QS/presets" ] && [ ! -e "$DST/presets" ]; then
    mv "$QS/presets" "$DST/presets" && moved=$((moved + 1))
fi

# The dock used to keep its settings in a separate XDG directory.
DOCK_OLD="$CONFIG_HOME/quickshell-dock/config.json"
if [ -f "$DOCK_OLD" ]; then
    if [ -e "$DST/dock.json" ]; then
        archive "$DOCK_OLD" "dock.json.from-old-layout" || true
    else
        mv "$DOCK_OLD" "$DST/dock.json" || true
        moved=$((moved + 1))
    fi
    rmdir "$CONFIG_HOME/quickshell-dock" 2>/dev/null || true
fi

if [ "$moved" -gt 0 ]; then
    printf '::  migrated %d config item(s) into %s\n' "$moved" "$DST"
fi

exit 0
