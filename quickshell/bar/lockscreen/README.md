# 🔒 Lock screen

The lock screen lives inside the bar shell, in `quickshell/bar/lockscreen/`. It uses
`ext-session-lock-v1`, reads `~/.config/quickshell/config/colors.json` (and reloads when the
palette changes) and is owned by the running bar process — there is no separate lock-screen
instance to install.

## What you get

- Big clock and date, user avatar and name, PAM password field (<kbd>Enter</kbd> unlocks, <kbd>Esc</kbd> clears)
- Show/hide password, attempt counter, per-attempt error state
- Suspend / reboot / poweroff with a confirmation overlay
- Optional **Face ID** from the webcam (local embeddings, YuNet + SFace). Enroll with
  `edots faceid enroll`, then enable it in *Settings → Lock screen*. The password path is unchanged.
- Notifications on the lock screen: a counter or a compact list, text hidden by default
- IPC target `ilock` on the bar shell: `relock` / `quit`

## Designs

The scene follows the active theme design:

| Design | File | Look |
|---|---|---|
| **Material 3** | `LockM3.qml` | Pixel-style: stacked single-tone clock, date · weather row, media card, round password pill with a “→” button, floating shapes. |
| **Nothing** | `LockNothing.qml` | Dot-matrix clock (Doto) with a seconds strip, thin-outline chips, dot-grid veil over the wallpaper, red `#D71921` accent, travelling-dots hint. The password field honours *Settings → Password style* (`shapes` / `dots` / `text`). |
| **Linear** | `LockLinear.qml` | A technical drawing on top of the wallpaper: 1 px frame, corner ticks, blueprint grid, mono clock with a seconds scale, a `>_` command-line password with square cells, power as a command table. |
| **Punktum** | `LockPunktum.qml` | A halftone dot field over the wallpaper, pill surfaces, a dot-matrix Doto clock and calm motion — monochrome in Punktum, wallpaper-tinted in Punktum extended. |

M3 and Nothing share the same structure and behaviour:

- **big clock → compact clock**: with notifications waiting the clock shrinks and the date / weather move to its right;
- **swipe-up hint** at the bottom — any key or click slides up the profile / Face ID and the password field (<kbd>Esc</kbd> or a click outside hides them while the field is empty);
- every module (clock, date, weather, now playing, notifications, profile, password, power) is a draggable widget.

In **Settings → Lock screen** you drag widgets directly in the preview; shape, colour and size are
edited in the panel below it. Positions are stored per design in `lockscreen.json`
(`widgets` for Material, `widgetsNothing` for Nothing, plus their own keys for Linear and Punktum), so the layouts never interfere.
The preview is available in Settings or full screen (the button under the preview).

All motion goes through `ThemeMotion`, so Reduce Motion, Animation Speed and animations-off are respected.

## Install

`./install.sh` (or `./sync.sh install`) compiles the helper and links the config. To compile it by hand:

```sh
gcc -O2 -o ~/.config/quickshell/bar/lockscreen/pam-auth \
    ~/.config/quickshell/bar/lockscreen/pam-auth.c -lpam
```

The installer also adds the PAM service `/etc/pam.d/quickshell-lock` (via `sudo`).
Needs `base-devel` and the `pam` headers.

## Use

```sh
edots lock                                                    # lock now
qs -p ~/.config/quickshell/bar/shell.qml ipc call ilock relock
```

MangoWM keybind (`~/.config/mango/binds.conf`):

```ini
bind=SUPER,L,exec,edots lock
```

Auto-lock on idle and before sleep is handled by the `edots` session timers, which drive
`swayidle` and the same `ilock` IPC target.

## Notes

- Requires MangoWM built with `ext-session-lock-v1` (standard in recent builds).
- Auth runs as your own user against PAM `system-auth` — no `sudo` at unlock time.
- Colours come from `~/.config/quickshell/config/colors.json`; delete the file and the scene
  falls back to the embedded palette.
