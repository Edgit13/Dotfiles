<div align="center">

<img src="../../brand/newyear/nook-rice/nook-rice-newyear-banner.png" alt="Nook — MangoWM + Quickshell" width="100%">

<br>

<img src="../../brand/newyear/nook-rice/nook-rice-newyear-icon.png" alt="Edots" width="88">

# Edots · shell

**The Quickshell shell for MangoWM** — a bar that morphs into panels, a dashboard, a lock screen and a palette from your wallpaper.

[Українська](README.md) · [Main README](../../README.md) · [Lock screen](lockscreen/README.md) · [Plugins](plugins/README.md) · [Config](../config/README.md)

</div>

<br>

## What is in here

| | |
|---|---|
| 🎨 **Five designs** | Material 3 Expressive, Nothing (monochrome, dot-matrix, one red accent), Punktum (dots and pills, monochrome), Punktum extended (dots tinted from the wallpaper) and Linear (hairlines, mono labels). Light and dark; switch live in *Settings → Appearance* or with `edots theme toggleDesign`. |
| 🧩 **Three bar styles** | One full strip, a compact pill or three floating capsules (“islands”) — on any screen edge and per monitor. **Bar size** scales thickness, modules, icons and spacing independently from the global UI scale. |
| 🪄 **Morph** | Panels (launcher, wallpapers, clipboard, mixer, Wi-Fi, media, power…) grow straight out of the bar: from the clicked module on the strip, from itself on the pill, each capsule on its own. |
| 🫧 **Live capsule** | A new notification, a timer under 30 minutes or the playing track slides into the pill as a small chip and clears itself. |
| 📊 **Dashboard** | Overview, Media, Performance, Workspaces and Planner. Weather from Open-Meteo, no API key. |
| 🔔 **Own notification daemon** | Popups, a notification center, DND, search, pin, snooze and per-app rules. `swaync` is not needed. |
| 🔒 **Lock screen** | `ext-session-lock-v1` + PAM, optional Face ID. Separate scenes for Material, Nothing, Linear and Punktum. |
| ⚙️ **Settings** | A separate window in **overlay**, **window** or **fullscreen** mode, with search across every option, a ↺ reset on each control and presets. Reorder pages and hide unused ones in *Settings → General → Page settings*. |
| 🧱 **Plugins** | A folder with `plugin.json` adds a panel and/or a bar module. Bundled World Clock and Mini Games. |
| 🎄 **New Year trim** | See below. |

## New Year trim

From **1 December to 7 January** the clock separator becomes a snowflake ❄.

- The snowflake follows the active design's accent colour and never changes the layout.
- Switch it off in *Settings → Appearance → New Year trim* (`theme.holiday` in `theme.json`). Outside the season it is not drawn.

Code: `states/HolidayState.qml` (season and accent), `modules/clock/ClockModule.qml` (the snowflake).

## Structure

```
quickshell/bar/
├── shell.qml  ShellNext.qml              # entry points
├── theme/            # tokens: colour, type, motion, shape — Material, Nothing, Linear, Punktum
├── punktum/          # Punktum primitives: dot field, loader, meter, backdrop, parallax…
├── linear/           # Linear primitives: frame, rule, grid, button, slider, meter…
├── shell/            # BarWindow, MorphSurface, SurfaceOverlay, ShellState
├── modules/          # bar modules (clock, volume, network, media, …) + common/
├── surfaces/         # launcher, wallpapers, clipboard, mixer, audio studio, Wi-Fi, power…
├── dashboard/        # dashboard tabs and widgets
├── notifications/    # popups + notification center
├── media/  osd/      # media components, volume and brightness OSD
├── dock/             # the dock (see ../dock/README.md)
├── screentool/       # screenshot, OCR, Lens, screen recording
├── lockscreen/       # LockM3, LockNothing, LockLinear, LockPunktum, PAM helper
├── services/         # Mango, audio, network, media, weather, plugins, notifications…
├── settings/         # the Settings window: pages, controls, schema, translations
├── states/           # game mode, pill design, the New Year season…
├── plugins/          # bundled plugin examples
├── widgets/          # desktop widgets + bundled library (widgets/library/)
├── windows/          # Convert ring, Polkit, task manager
├── portal/           # xdg-desktop-portal: FileChooser + ScreenCast picker
├── scripts/          # helper Python/shell scripts
└── wallcolors.py     # wallpaper → palette for the whole system
```

State and settings live in `~/.config/quickshell/config/` — see [../config/README.md](../config/README.md).

## Run

```sh
edots reload                                  # restart the bar
qs -p ~/.config/quickshell/bar/shell.qml      # or by hand
edots doctor                                  # packages, fonts, links, services
```

Installing the whole system is covered in the [main README](../../README.md) (Installation).

## IPC

```sh
edots launcher | wall | clipboard | wifi | mixer | media | power | binds
edots settings
edots dashboard
edots theme toggleDesign        # Material → Nothing → Punktum → Punktum extended → Linear
```

Raw IPC: `qs -p ~/.config/quickshell/bar/shell.qml ipc call <target> <function>` — targets include `pill`, `dashboard`, `tasks`, `settingsapp`, `screentool`, `notifications`, `osd`, `theme`, `plugins`, `dock`, `ilock`, `filepicker`, `picker`, `portal` and more.

## xdg-desktop-portal

`xdg-desktop-portal` routes application dialogs to system backends. Edots ships its own:

- **FileChooser** — a native file picker in the bar's visual language
  (`portal/PortalFilePicker.qml`): places and devices, breadcrumbs, folder
  history with <kbd>Alt</kbd>+<kbd>←</kbd>/<kbd>→</kbd> and <kbd>Alt</kbd>+<kbd>↑</kbd>, search, portal filters, hidden files, sorting, multi-select,
  save / save-files / folder modes and overwrite confirmation. The backend is
  `portal/edots-portal` (Python + Gio, D-Bus
  `org.freedesktop.impl.portal.desktop.edots`).
- **ScreenCast** — `xdg-desktop-portal-wlr` with `chooser_type=simple`;
  `portal/edots-portal-chooser` opens `PortalScreenPicker.qml` with a live
  preview of every monitor. Enter shares the current screen, click shares the
  chosen one, Esc cancels; without Quickshell it falls back to `slurp`.

The same surfaces are available as a standalone **Edots Picker** app:
`edots picker` or the matching entry in the application menu. It can open a
file, open a folder, or pick a screen; picking a screen copies the monitor name
to the clipboard and shows a notification. Both flows reuse the portal dialogs.

Config lives in `xdg-desktop-portal/{portals.conf,edots.portal,edots-portal.service}`
and `xdg-desktop-portal-wlr/config`. `sync.sh` links it into `~/.config` and
`~/.local/share`, while `install.sh` installs `xdg-desktop-portal-wlr`,
`python-gobject` and restarts the portal. After a manual change:

```sh
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
  org.freedesktop.DBus ReloadConfig
systemctl --user restart xdg-desktop-portal.service
GTK_USE_PORTAL=1 zenity --file-selection
```

`sync.sh install` already reloads the session bus and restarts the portal.

If ScreenCast reports `failed to connect to display` or `Unavailable cursor mode`,
the systemd user session is holding a stale Wayland socket:

```sh
dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
systemctl --user restart xdg-desktop-portal.service
```

`mango/autostart.conf` does this automatically at login.

FileChooser works immediately; ScreenCast needs `xdg-desktop-portal-wlr`
(`sudo pacman -S xdg-desktop-portal-wlr`).

## Keybinds

`Super+Space` launcher · `Super+C` wallpapers · `Super+V` clipboard · `Super+W` Wi-Fi · `Super+X` mixer · `Super+O` power · `Super+A` Settings · `Super+D` dashboard · `Super+/` cheat-sheet · `Super+Esc` close everything. The full table is in the [main README](../../README.md) (Keybinds).

## Circle to Search

The **Circle** mode of `screentool` (next to Region / Screen; press `C` in the overlay): draw around anything on screen and Google Lens opens as soon as you release the button.

```sh
qs -p ~/.config/quickshell/bar/shell.qml ipc call screentool circle
```

Needs `grim`, `magick` and `wl-clipboard`. Turn off search-on-release in *Settings → Capture → Circle to Search*.

## Desktop widget variations

*Settings → Widgets*: `clockStyle` (digital · analog · stacked · bold · dotted), `weatherStyle` (card · glance · compact), `mediaStyle` (controls · art), `resourcesStyle` (rings · bars) and the **Pixel** preset.

Widgets sit directly on the wallpaper. `qs -c bar ipc call widgets edit` (or the **Edit mode** switch in Settings) turns on arranging: drag a widget with the left button, drag its corner handle to resize (50–250 %), right-click for the widget menu — **Move / Lock / Reset size / Reset position / Hide / Widget settings**. A locked widget cannot be moved or resized but still has its menu; positions, sizes and locks are saved immediately.

Besides clock, weather, media and resources there are **Calendar** (month grid with today highlighted and dots for tasks/timers), **Tasks** (active `TodoService` items; click a row to complete it) and **Timers** (next `utimer` countdown). The new widgets are off by default — enable them in edit mode or *Settings → Widgets*.

The **widget library** in `widgets/library/` (dot clock, year dots, battery, system dots, note, toggles, volume, ticker, countdown, moon, dot field) uses the public widget registry: drop a folder with `widget.json` and QML into `~/.config/edots/widgets/<id>/`, then enable it in *Settings → Widgets → Widget library*. See [widgets/README.md](widgets/README.md).

<br>

<div align="center"><sub>Made by <a href="https://github.com/Edgit13">Nook</a> · MIT</sub></div>
