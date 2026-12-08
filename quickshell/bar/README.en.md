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
| 🎨 **Three designs** | Material 3 Expressive, Nothing (monochrome, dot-matrix, one red accent) and Linear (hairlines, mono labels). Light and dark; switch live in *Settings → Appearance* or with `edots theme toggleDesign`. |
| 🧩 **Three bar styles** | One full strip, a compact pill or three floating capsules (“islands”) — on any screen edge and per monitor. |
| 🪄 **Morph** | Panels (launcher, wallpapers, clipboard, mixer, Wi-Fi, media, power…) grow straight out of the bar: from the clicked module on the strip, from itself on the pill, each capsule on its own. |
| 🫧 **Live capsule** | A new notification, a timer under 30 minutes or the playing track slides into the pill as a small chip and clears itself. |
| 📊 **Dashboard** | Overview, Media, Performance, Workspaces and Planner. Weather from Open-Meteo, no API key. |
| 🔔 **Own notification daemon** | Popups, a notification center, DND, search, pin, snooze and per-app rules. `swaync` is not needed. |
| 🔒 **Lock screen** | `ext-session-lock-v1` + PAM, optional Face ID. Separate scenes for Material, Nothing and Linear. |
| ⚙️ **Settings** | A separate window with search across every option, a ↺ reset on each control and presets. |
| 🧱 **Plugins** | A folder with `plugin.json` adds a panel and/or a bar module. |
| 🎄 **New Year trim** | See below. |

## New Year trim

From **1 December to 7 January** the screen-facing edge of the bar grows a small string of lights and the clock separator becomes a snowflake ❄.

- It never moves anything: the trim is not part of the layout and takes no input, so it works the same on the strip, the pill and the islands.
- It follows the design: **Material** gets soft bulbs in the `brand/newyear` palette (red, gold, cream, lavender, purple) that breathe slowly; **Nothing** gets flat red and ink dots that blink in hard steps like a glyph LED; **Linear** gets square ticks on a hairline, with no glow and no motion.
- Twinkling stops with *Animations* off, *Reduce motion* and Game mode.
- Switch it off in *Settings → Appearance → New Year trim* (`theme.holiday` in `theme.json`). Outside the season nothing is drawn.

Code: `states/HolidayState.qml` (season, design, palette), `shell/HolidayTrim.qml` (the lights), `modules/clock/ClockModule.qml` (the snowflake).

## Structure

```
quickshell/bar/
├── shell.qml  ShellNext.qml  files.qml    # entry points
├── theme/            # tokens: colour, type, motion, shape — Material, Nothing, Linear
├── linear/           # Linear primitives: frame, rule, grid, button, slider, meter…
├── shell/            # BarWindow, MorphSurface, SurfaceOverlay, ShellState, HolidayTrim
├── modules/          # bar modules (clock, volume, network, media, …) + common/
├── surfaces/         # launcher, wallpapers, clipboard, mixer, audio studio, Wi-Fi, power…
├── dashboard/        # dashboard tabs and widgets
├── notifications/    # popups + notification center
├── media/  osd/      # media components, volume and brightness OSD
├── dock/             # the dock (see ../dock/README.md)
├── screentool/       # screenshot, OCR, Lens, screen recording
├── lockscreen/       # LockM3, LockNothing, LockLinear, PAM helper
├── services/         # Mango, audio, network, media, weather, plugins, notifications…
├── settings/         # the Settings window: pages, controls, schema, translations
├── states/           # game mode, pill design, the New Year season…
├── plugins/          # bundled plugin examples
├── widgets/          # desktop widgets
├── windows/          # Convert ring, Polkit, task manager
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
edots theme toggleDesign        # Material → Nothing → Linear
```

Raw IPC: `qs -p ~/.config/quickshell/bar/shell.qml ipc call <target> <function>` — targets include `pill`, `dashboard`, `tasks`, `settingsapp`, `screentool`, `notifications`, `osd`, `theme`, `plugins`, `dock` and `ilock`.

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

<br>

<div align="center"><sub>Made by <a href="https://github.com/Edgit13">Nook</a> · MIT</sub></div>
