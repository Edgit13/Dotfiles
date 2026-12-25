<div align="center">

<img src="brand/edots-banner.png" alt="Edots — one shell, five designs, every pixel from your wallpaper" width="100%">

<br>

### One shell. Five designs. Every pixel from your wallpaper.

**Edots is a complete Wayland desktop by [Nook](https://github.com/Edgit13)** — a Quickshell shell on
MangoWM, a native portal, and a palette engine that repaints the whole system from a single image.

[![Wayland](https://img.shields.io/badge/Wayland-MangoWM-6B4EBA?style=flat-square&logo=wayland&logoColor=F4F1EA)](https://github.com/DreamMaoMao/mangowc)
[![Quickshell](https://img.shields.io/badge/Shell-Quickshell-E01B24?style=flat-square)](https://quickshell.org)
[![Design](https://img.shields.io/badge/Design-Material%203%20%7C%20Nothing%20%7C%20Linear%20%7C%20Punktum-CDBFF0?style=flat-square&labelColor=141210)](docs/themes.html)
[![Portal](https://img.shields.io/badge/Portal-xdg--desktop--portal-74E7C8?style=flat-square&labelColor=141210)](quickshell/bar/portal)
[![Release](https://img.shields.io/github/v/tag/Edgit13/Dotfiles?style=flat-square&color=74E7C8&label=release&labelColor=141210)](https://github.com/Edgit13/Dotfiles/tags)
[![License](https://img.shields.io/badge/License-MIT-000000?style=flat-square)](LICENSE)
[![Stars](https://img.shields.io/github/stars/Edgit13/Dotfiles?style=flat-square&color=6B4EBA&label=stars)](https://github.com/Edgit13/Dotfiles/stargazers)
[![Lint](https://github.com/Edgit13/Dotfiles/actions/workflows/lint.yml/badge.svg)](https://github.com/Edgit13/Dotfiles/actions/workflows/lint.yml)

[**Designs**](#-five-designs-one-desktop) · [**Features**](#-whats-inside) · [**Portal**](#-portal--picker) ·
[**Apps**](#-apps) · [**Gallery**](#-gallery) · [**Install**](#-install) · [**Keybinds**](#-keybinds) ·
[**CLI**](#-cli--ipc) · [**Palette**](#-the-palette-engine) · [**Docs**](https://ekhub.pp.ua/)

<br>

| **05** | **15+** | **04** | **05** | **00** |
|:---:|:---:|:---:|:---:|:---:|
| designs | shell surfaces | apps | UI languages | GTK file dialogs |

</div>

<br>

> **Recently added:** the **Punktum** design language (monochrome and wallpaper-tinted variants) joins
> Material, Nothing and Linear; settings gain window modes and custom page order, the bar scales
> independently of the UI, and a **widget library** adds user-made desktop widgets. The Edots Picker
> now keeps folder history and Alt shortcuts, and the **Mini Games** plugin ships Hearts, Snake and
> 2048. See [CHANGELOG.md](CHANGELOG.md) for the full list.

<br>

## 🎨 Five designs, one desktop

The same session, the same widgets, the same wallpaper — five complete designs. Switching is
instant and animated, and every surface follows: bar, launcher, dashboard, settings, lock screen,
portal dialogs and the standalone apps.

<table>
  <tr>
    <td width="33.3%" align="center" valign="top">
      <img src="screenshots/Design-material.jpg" alt="Edots in Material 3 Expressive" width="100%">
      <br><b>Material 3 Expressive</b>
      <br><sub>tonal surfaces · dynamic colour · round shapes</sub>
    </td>
    <td width="33.3%" align="center" valign="top">
      <img src="screenshots/Design-nothing.jpg" alt="Edots in Nothing" width="100%">
      <br><b>Nothing</b>
      <br><sub>monochrome · dot matrix · one red accent</sub>
    </td>
    <td width="33.3%" align="center" valign="top">
      <img src="screenshots/Design-linear.jpg" alt="Edots in Linear" width="100%">
      <br><b>Linear</b>
      <br><sub>blueprint grid · hairlines · mono labels</sub>
    </td>
  </tr>
  <tr>
    <td width="33.3%" align="center" valign="top">
      <img src="screenshots/Design-punktum.jpg" alt="Edots in Punktum" width="100%">
      <br><b>Punktum</b>
      <br><sub>dots, pills and calm motion · monochrome neutrals</sub>
    </td>
    <td width="33.3%" align="center" valign="top">
      <img src="screenshots/Design-punktum-extended.jpg" alt="Edots in Punktum extended" width="100%">
      <br><b>Punktum (extended)</b>
      <br><sub>same dots · neutrals tinted and accents from the wallpaper</sub>
    </td>
    <td width="33.3%" align="center" valign="top">
      <img src="screenshots/Bar-Islands.png" alt="Edots islands bar" width="100%">
      <br><b>Bar styles</b>
      <br><sub>full strip · pill · islands — per monitor, any edge</sub>
    </td>
  </tr>
</table>

Material is soft and tonal, with colours pulled from the wallpaper. Nothing is strict monochrome with a
single red accent and dot-matrix details. Linear is a technical drawing: 0–4 px corners, 1 px rules,
corner ticks, a faint blueprint grid and its own palette engine. **Punktum** is built from dots —
pill shapes, Doto digits, slow motion without overshoot — in a monochrome variant and an extended
variant that tints neutrals and takes accents from the wallpaper.

Switch in **Settings → Appearance**, with `edots theme toggleDesign`
(Material → Nothing → Punktum → Punktum extended → Linear), or over IPC. The transition can be
`fade`, `dots`, `scan` or off.

<br>

## ⚡ What's inside

### 🪟 The shell

| | |
|---|---|
| **Modular bar** | One full strip, a compact pill, or three floating **islands** — on any edge, per monitor. **Bar size** scales thickness, modules, icons and spacing independently from the global UI scale. Modules can be toggled individually, and **Morph** grows every panel out of the bar instead of stacking windows. |
| **Live capsule** | The pill shows the newest critical notification, a timer under 30 minutes or the track that is playing — app icon, title, red dot, a tiny equalizer — then clears itself. A click opens the matching surface. |
| **Surfaces** | Launcher, wallpapers, clipboard, mixer, audio studio, display centre, Wi-Fi, media, power, updates, keybind cheat-sheet, resources, notifications, dashboard, settings, tasks. They open on the monitor you are using. |
| **Desktop widgets** | Clock, weather, media, resources, **calendar**, **tasks** and **timers** live on the wallpaper. Left-drag to move, the corner handle resizes from 50 % to 250 %, right-click offers Move / Lock / Reset size / Reset position / Hide / settings. Layout is saved in `widgets.json`. A **widget library** (bundled and user widgets in `~/.config/edots/widgets/`, with a `widget.json` manifest and QML content) adds dot clocks, system meters, notes and more, enabled from *Settings → Widgets → Widget library*. |
| **Settings window** | Choose **overlay**, **window** or **fullscreen** presentation, reorder pages and hide the ones you never use from *Settings → General → Page settings*. |
| **Dock** | An optional dock with running apps, pinned entries and live indicators, themed in all five designs. <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>D</kbd>. |
| **Advanced launcher** | One field for apps, files (`/report`), math (`2+2`), emoji (`:fire`) and shell commands (`>htop`). <kbd>Enter</kbd> opens, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> runs a command in the terminal. |
| **Dashboard** | Overview, Media, Performance, Workspaces and Planner tabs. Weather (Open-Meteo, no key), CPU / RAM / disk, brightness, volume, calendar and timed tasks. |
| **Workspaces** | MangoWM tag count (1–31), tag gathering, persistent tags that stay visible when empty and per-tag window layouts, from *Settings → Workspaces*. Writes `~/.config/mango/layout.conf` and reloads live. |
| **Settings** | A separate window with live controls, search across every option and a ↺ reset on each one. Everything is persisted in `~/.config/quickshell/config/`. |
| **Notification daemon** | Popups plus a centre with unread state, pin, snooze, per-app mute, search and All / Unread / Pinned filters. Block or prioritise apps from their group header; lock-screen counters and a compact list are optional. No `swaync` required. |
| **Lock screen** | Quickshell + PAM: ken burns, parallax, floating shapes and power buttons. Lock-then-suspend through logind. Optional local **Face ID** unlock (YuNet + SFace), with the password always working. |
| **Idle & session** | Lock, display-off and suspend timers in *Settings → System → Session*; `swayidle` is regenerated live. `edots session` exposes lock / suspend / logout / reboot / poweroff. |
| **Convert ring** | Select files in a file manager and press <kbd>Super</kbd>+right click: a ring converts pictures, video or sound, with an estimated size before you commit. Video can also become sound. |
| **Polkit agent** | `pkexec`, updates and mounting ask for the password in an Edots card on the active monitor. Wrong password retries; no `polkit-gnome`. |
| **Screen tools** | Screenshot, region OCR, Google Lens and recording in one bar surface, with a recording indicator. <kbd>Super</kbd>+<kbd>U</kbd>, `edots ocr`, `edots lens`. |
| **Privacy indicators** | An Android-style green dot while an app uses the camera or microphone, with the app names on hover — PipeWire captures and direct `/dev/video*` alike. |
| **OSD & game mode** | Volume and brightness overlays on the active monitor. Game mode turns off blur, animations and effects and shows a pill while it is active. |
| **New Year trim** | From 1 December to 7 January the clock separator becomes a snowflake ❄ in the active design's accent colour. Layout never changes; switch it off in Settings. |
| **Night light** | `gammastep` with a manual temperature or a sunrise/sunset schedule, from the bar, Settings or `edots nightlight`. |
| **Update centre** | Non-locking checks for repo, AUR and Flatpak updates. “Update all” opens a terminal running `upkg update`; nothing installs silently. |
| **Default applications** | Pick the browser, mail client, terminal, file manager, archive tool, editor and viewers once. The choice rewrites MIME defaults, `environment.d` and fish, and drives `edots open`, `edots term`, `edots browse` and `edots files`. |
| **Plugins** | Drop a folder with `plugin.json` into `~/.config/edots/plugins` to add a surface panel, a bar module, or both. Enable and reload from *Settings → Plugins* or `edots plugin`. Bundled examples: World Clock and **Mini Games** (Hearts, Snake and 2048 with keyboard/mouse controls and saved best scores; enabled by default as the **Play** bar entry). |
| **Languages** | English and Ukrainian are complete; Polish, German and Spanish ship as partial packs with English fallback. |
| **`edots` CLI** | One command for every surface and system action. `edots doctor` checks packages, fonts, links and services. |

### 🎚 Sound

| | |
|---|---|
| **Mixer** | Master volume, per-application streams, output and input devices, ports and mute in one surface. |
| **Audio studio** | 10-band EQ with presets and preamp, bypass and RNNoise microphone noise reduction through EasyEffects. <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>X</kbd> or `edots audio`. |
| **Per-app audio** | Mixer → Apps lists every playing app with its own volume, mute and output. Pin an app to a sink and Edots remembers the route; unpin to follow the default. `edots app-audio` manages the same routes from the terminal. |

<br>

## 🧭 Portal & Picker

Edots no longer hands you a GTK window in the middle of a Material desktop. A native
`xdg-desktop-portal` backend serves the themed **FileChooser**, and a native screen chooser serves
ScreenCast through `xdg-desktop-portal-wlr`.

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/Picker.png" alt="Edots Picker menu" width="100%">
      <br><b>Edots Picker</b>
      <br><sub>open a file · open a folder · pick a screen</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/Picker-Screen.jpg" alt="Edots screen picker with monitor preview" width="100%">
      <br><b>Screen picker</b>
      <br><sub>live monitor previews · returns <code>Monitor: &lt;name&gt;</code></sub>
    </td>
  </tr>
</table>

<br>

<img src="screenshots/Picker-Files.png" alt="The Edots file picker with places, breadcrumbs and a folder listing" width="100%">
<sub><b>The FileChooser</b> — places, breadcrumbs, history, recursive search, portal filters and choices, multi-select, save / save-files / folder modes and overwrite confirmation.</sub>

<br><br>

**The picker as an app.** The same surfaces are available without a portal client:

```sh
edots picker            # the three-action card
edots picker file       # open a file in its default app
edots picker folder     # open a folder in the file manager
edots picker screen     # copy the monitor name for screen recording
```

It also installs an application-menu entry, **Edots Picker**, with the same three actions.
The launcher likewise opens files (`/report`), searches (`:fire`, `2+2`) and runs commands (`>htop`).
Standalone screen selection copies the monitor name with `wl-copy` and shows a notification.

**Portal routing** (`xdg-desktop-portal/portals.conf`, `xdg-desktop-portal-wlr/config`):

| Interface | Backend |
|---|---|
| `FileChooser` | `org.freedesktop.impl.portal.desktop.edots` — native Edots QML |
| `ScreenCast`, `Screenshot` | `xdg-desktop-portal-wlr` (requires the right `WAYLAND_DISPLAY`) |
| `Settings`, `Access` and the rest | GTK fallback |

The file picker is one layer-shell surface, not a toolkit window: places sidebar, editable breadcrumb,
back / forward / up, search, type filters, hidden files, sorting, multi-select, save and overwrite
confirmation. Folder **history** remembers where you were per location, and <kbd>Alt</kbd>+<kbd>←</kbd>/<kbd>→</kbd>
jump through it; <kbd>Alt</kbd>+<kbd>↑</kbd> goes up. <kbd>Ctrl</kbd>+<kbd>L</kbd> edits the path,
<kbd>Ctrl</kbd>+<kbd>F</kbd> searches, <kbd>Ctrl</kbd>+<kbd>H</kbd> toggles hidden files,
<kbd>Ctrl</kbd>+<kbd>Enter</kbd> confirms.

Keyboard-first screen picker: <kbd>↑</kbd>/<kbd>↓</kbd>, <kbd>Enter</kbd>, <kbd>Esc</kbd>. Each monitor is
captured with `grim`, the focused one is highlighted, and the answer goes back to the compositor as
`Monitor: <name>`. If Quickshell is not running, the chooser falls back to `slurp`.

<br>

## 🎨 The palette engine

One wallpaper in, every application out. `wallcolors.py` combines matugen with custom HSL rules for
Material and Nothing, runs Edots' own perceptual **LCh** engine for Linear, and supplies the tinted
variant of **Punktum (extended)** (the plain Punktum variant is monochrome). Both light and dark
palettes are generated once and cached, so switching modes is instant. Nothing keeps its own fixed
monochrome scheme (light and dark) and ignores wallpaper colours; Linear always writes
`colors-linear.json`, so switching designs never leaves stale colours behind.

```
                ┌─ colors.json ──────────────► bar · lock · settings · portal · dock
                │
wallpaper ──► wallcolors.py ─┼─ colors-linear.json ───────► Linear (native engine)
                │
                ├─ gtk-colors.css ──────────► GTK 3 / GTK 4
                ├─ kitty / ghostty colours ─► terminals
                ├─ fish-colors.fish ────────► fish prompt
                ├─ firefox-colors.css ──────► browser chrome
                ├─ colors.rasi ─────────────► rofi
                └─ kdeglobals ──────────────► Qt / KDE
```

| File | Consumer |
|---|---|
| `~/.config/quickshell/config/colors.json` | bar, lock screen, settings, portal dialogs |
| `~/.config/quickshell/config/colors-linear.json` | Linear design (native engine) |
| `~/.config/quickshell/config/dock-colors.json` | dock |
| `~/.config/mango/colors.json` | MangoWM borders and bar mirror |
| `~/.config/{kitty,ghostty}/*-colors.conf` | terminals |
| `~/.config/gtk-{3.0,4.0}/gtk-colors.css` | GTK |
| `~/.config/firefox-colors.css` | Firefox chrome |
| `~/.config/rofi/colors.rasi` | rofi |
| `~/.config/fish/fish-colors.fish` | fish |
| `~/.config/kdeglobals` | Qt / KDE |
| `~/.config/mango/colors-wallpaper{,-light}.json` | cached palettes |

Change the wallpaper and Quickshell, GTK, kitty, Ghostty, Firefox, rofi, KDE and fish repaint without a
restart. The Linear engine scores dominant colours in LCh space; choose its character with
`paletteScheme`: `tonal`, `vibrant`, `expressive` or `fidelity`.

```bash
python3 mango/scripts/palette.py ~/Pictures/Wallpapers/foo.png --variant vibrant
python3 mango/scripts/palette.py --seed '#74e7c8' --swatches

edots theme              # design, mode, accent and applied palette
edots theme sync         # repaint externals from the current settings
edots theme setMode light
edots theme toggleDesign # Material → Nothing → Punktum → Punktum extended → Linear
```

<br>

## 📱 Apps

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <a href="https://github.com/Edgit13/edots-installer"><img src="screenshots/installer.png" alt="Edots Installer" width="100%"></a>
      <br><b>Edots Installer</b>
      <br><sub>pacman · AUR · Flatpak · Edots products and apps</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <a href="https://github.com/Edgit13/edots-fm"><img src="screenshots/edots-fm.png" alt="Edots Files" width="100%"></a>
      <br><b>Edots Files</b>
      <br><sub>tabs · thumbnails · live palette · Rust + egui</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <a href="https://github.com/Edgit13/edots-player"><img src="screenshots/player.png" alt="Edots Player" width="100%"></a>
      <br><b>Edots Player</b>
      <br><sub>library · cover art · MPRIS · pure-Rust decoding</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <a href="docs/products/edots-picker.html"><img src="screenshots/Picker.png" alt="Edots Picker" width="100%"></a>
      <br><b>Edots Picker</b>
      <br><sub>file · folder · screen — the portal dialogs as an app</sub>
    </td>
  </tr>
</table>

The three Rust + egui apps are standalone repositories: they run without Edots, but read its
`theme.json` and colour files, so Material, Nothing, Punktum and Linear follow the shell live. Edots Picker ships
with the desktop itself and reuses the portal QML.

```sh
# Installer
git clone https://github.com/Edgit13/edots-installer
cd edots-installer && ./install.sh

# Files
git clone https://github.com/Edgit13/edots-fm
cd edots-fm && ./install.sh
edots-fm ~/Pictures

# Player
git clone https://github.com/Edgit13/edots-player
cd edots-player && cargo build --release
install -Dm755 target/release/edots-player ~/.local/bin/edots-player
install -Dm644 packaging/edots-player.desktop ~/.local/share/applications/
```

<br>

## 🖼 Gallery

<table>
  <tr>
    <td width="58%" align="center" valign="top">
      <img src="screenshots/Dashboard.jpg" alt="Edots dashboard" width="100%">
      <br><b>Dashboard</b>
      <br><sub><kbd>Super</kbd>+<kbd>D</kbd> — overview, media, performance and a planner</sub>
    </td>
    <td width="42%" align="center" valign="top">
      <img src="screenshots/Settings.png" alt="Edots Settings — Widgets" width="100%">
      <br><b>Settings</b>
      <br><sub><kbd>Super</kbd>+<kbd>A</kbd> — searchable, live, reset on every control</sub>
    </td>
  </tr>
  <tr>
    <td width="42%" align="center" valign="top">
      <img src="screenshots/Launcher.png" alt="Edots launcher" width="100%">
      <br><b>Launcher</b>
      <br><sub><kbd>Super</kbd>+<kbd>Space</kbd> — apps, files, math, emoji, commands</sub>
    </td>
    <td width="58%" align="center" valign="top">
      <img src="screenshots/WallSelector.png" alt="Edots wallpaper selector" width="100%">
      <br><b>Wallpapers by colour</b>
      <br><sub><kbd>Super</kbd>+<kbd>C</kbd> — pick a mood; the whole system repaints</sub>
    </td>
  </tr>
</table>

<div align="center">
  <sub><a href="screenshots/Dashboard.mp4">▶ watch the dashboard video (MP4)</a></sub>
</div>

<br>

## 📦 Products

The repository ships four products, and `edots pkg` treats them like a small package manager. The
catalog is [edots/products.json](edots/products.json); installed state lives in
`~/.local/state/edots/products.json`.

| Product | What it is | Licence |
|---|---|---|
| **Edots Desktop** | shell, dashboard, lock screen, portal and palette engine | MIT |
| **Nook Wallpapers** | wallpaper collection and the colour index | CC BY 4.0 |
| **Nook Toolbox** | `upkg`, `utimer` and the task manager | MIT |
| **Edots Plugins** | plugin SDK with the World Clock and Mini Games examples | MIT |

```sh
edots pkg list                 # ● installed  ◐ broken  ○ not installed
edots pkg info nook-toolbox
edots pkg install nook-toolbox
edots pkg verify --json        # stable state for scripts
edots pkg update               # only what is already installed
edots pkg remove nook-toolbox
```

Every action is idempotent and reversible: symlinks are unlinked, replaced files are moved to
`~/.local/state/edots/` instead of deleted, and `--dry-run` / `--json` make it scriptable.

<br>

## 🚀 Install

```sh
git clone https://github.com/Edgit13/Dotfiles ~/Dotfiles
cd ~/Dotfiles && ./install.sh
# log out and back in so fish / swayidle / systemd pick up the environment
```

`install.sh` profiles the machine first, then:

1. clones the repo and `Rice-Wallpapers` into `~/Pictures/Wallpapers`;
2. installs packages from pacman and the AUR (`yay` is bootstrapped automatically);
3. adds microcode, Mesa / Vulkan / VA-API, laptop firmware, VM tools or NVIDIA only when the hardware
   actually has them;
4. installs Google Sans Flex;
5. runs `./sync.sh install` to link configs, the `edots` command, the portal service and app entries;
6. sets **fish** as the login shell;
7. registers `swayidle` as a user service;
8. builds the PAM helper, generates the first palette and builds the wallpaper colour index;
9. links the Firefox chrome into the profile Firefox actually launches.

```sh
edots reload     # start the shell (or: qs -p ~/.config/quickshell/bar/shell.qml)
edots doctor     # verify packages, fonts, links, services and the palette
```

Useful flags:

```sh
./install.sh --auto              # no prompts (aliases: --quickstart, --yes)
./install.sh --minimal           # shell only
./install.sh --hardware          # print the detected profile, change nothing (--json)
./install.sh --dry-run           # show what would happen
./install.sh --restore           # restore a previous install
./install.sh --nvidia=open|proprietary|none
./install.sh --with=a,b           # files browsers media terminals shell gaming flatpak bluetooth ocr ai
./install.sh --without=a,b
```

Every run writes a transcript and machine-readable reports:

```sh
~/.local/state/edots/install-<timestamp>.log   # latest.log is a symlink
~/.local/state/edots/install-report.json       # mode, packages, failures, tweaks
~/.local/state/edots/hardware.json             # CPU/GPU/RAM/disk, tier, local-model fit
```

### Generated config

The bar's files are derived from the hardware profile instead of copied from the author's machine:

```sh
edots config                    # profile, display, locale and missing files
edots config explain            # why every value was chosen
edots config generate           # create missing files (never overwrites)
edots config generate --update  # add new keys, keep your values
edots config generate --force   # replace generated files, with a backup
```

A 4 GB laptop gets a light pill bar, reduced motion and no desktop widgets; a 32 GB desktop gets a full
bar, the dock, desktop widgets and VA-API recording when the GPU supports it. Decisions are recorded in
`~/.local/state/edots/config-profile.json`; `--force` backs up to
`~/.local/state/edots/config-backups/<timestamp>/`.

### Requirements

- **Minimum:** x86_64, 2 cores, **4 GB RAM**, **30 GB free disk**. 2 GB works only with swap/zram and
  heavy swapping, because `yay` (Go) and `matugen` (Rust) are built from source. `install.sh` warns and
  caps build jobs below 4 GB.
- **Quickshell** with Io / Wayland / Services / Networking / UPower / Pipewire / Mpris.
- **MangoWM** (`mangowm-git`) with the JSON `mmsg` IPC.
- **Fonts:** SF Pro Display (optional), SF Mono, JetBrainsMono Nerd Font, Material Symbols Rounded,
  Google Sans Flex.
- **Tools:** `matugen`, `awww`, `cliphist`, `brightnessctl`, `nmcli`, `rfkill`, `playerctl`, `grim`,
  `tesseract`, `python3`, `python-pillow`, `jq`, `python-gobject`.
- **Portal:** `xdg-desktop-portal` + `xdg-desktop-portal-wlr`.
- **Lock screen:** `gcc` and PAM headers (`pam-auth` is built by `install.sh`).
- **Face ID (optional):** a webcam; `edots faceid setup` installs OpenCV into a private venv and
  downloads two ONNX models (~38 MB).

### Wallpaper colour index

The wallpaper colour filter needs a scan (and a rescan after adding images). `install.sh` runs it once;
later use **Settings → Wallpapers → Analyze wallpapers**. It writes
`~/.cache/quickshell/wallpaper-colors.json` and never touches your files.

```sh
./sync.sh firefox          # link every detected Firefox profile
./sync.sh firefox --check  # report only
```

<br>

## ⌨️ Keybinds

Defined in [mango/binds.conf](mango/binds.conf); press <kbd>Super</kbd>+<kbd>/</kbd> for the live
cheat-sheet.

<details>
<summary><b>Surfaces and system</b></summary>

<br>

| Bind | Action |
|---|---|
| <kbd>Super</kbd>+<kbd>Space</kbd> | Launcher |
| <kbd>Super</kbd>+<kbd>C</kbd> | Wallpapers |
| <kbd>Super</kbd>+<kbd>V</kbd> | Clipboard history |
| <kbd>Super</kbd>+<kbd>W</kbd> | Wi-Fi |
| <kbd>Super</kbd>+<kbd>X</kbd> | Mixer |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>X</kbd> | Audio studio (EQ, presets, mic noise reduction) |
| <kbd>Super</kbd>+<kbd>P</kbd> | Media player |
| <kbd>Super</kbd>+<kbd>O</kbd> | Power menu |
| <kbd>Super</kbd>+<kbd>A</kbd> | Settings |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>A</kbd> | Default applications |
| <kbd>Super</kbd>+<kbd>D</kbd> | Dashboard |
| <kbd>Super</kbd>+<kbd>T</kbd> | Task manager |
| <kbd>Super</kbd>+<kbd>/</kbd> | Keybind cheat-sheet |
| <kbd>Super</kbd>+<kbd>N</kbd> | Notification centre |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>N</kbd> / <kbd>Ctrl</kbd>+<kbd>N</kbd> | Clear notifications / Do Not Disturb |
| <kbd>Super</kbd>+<kbd>U</kbd> or <kbd>Print</kbd> | Screen capture / OCR / Lens / recording |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>D</kbd> | Toggle dock |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>E</kbd> | Display centre |
| <kbd>Super</kbd>+<kbd>F1</kbd> | Game mode |
| <kbd>Super</kbd>+<kbd>L</kbd> | Lock screen |
| <kbd>Super</kbd>+<kbd>F3</kbd> | Suspend (lock, then suspend) |
| <kbd>Super</kbd>+<kbd>Esc</kbd> | Close every open surface |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>R</kbd> | Restart the bar shell |
| <kbd>Super</kbd>+<kbd>B</kbd> / <kbd>Super</kbd>+<kbd>E</kbd> | Default browser / file manager |
| <kbd>Super</kbd>+<kbd>Return</kbd> | Default terminal |

</details>

<details>
<summary><b>Windows and tags</b></summary>

<br>

| Bind | Action |
|---|---|
| <kbd>Super</kbd>+<kbd>1</kbd>…<kbd>9</kbd> | Switch tag |
| <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>1</kbd>…<kbd>9</kbd> | Move window to tag |
| <kbd>Super</kbd>+<kbd>←</kbd><kbd>↑</kbd><kbd>↓</kbd><kbd>→</kbd> | Focus window |
| <kbd>Super</kbd>+<kbd>Tab</kbd> | Switch layout |
| <kbd>Super</kbd>+<kbd>F</kbd> | Toggle floating |
| <kbd>Super</kbd>+<kbd>S</kbd> / <kbd>Shift</kbd>+<kbd>S</kbd> | Scratchpad / minimise |
| <kbd>Super</kbd>+<kbd>J</kbd> or <kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>Return</kbd> | Toggle split direction |
| <kbd>Super</kbd>+<kbd>Alt</kbd>+<kbd>←</kbd><kbd>→</kbd> | Move window to monitor |
| <kbd>Ctrl</kbd>+<kbd>Super</kbd>+<kbd>←</kbd><kbd>→</kbd> | Move tag to monitor |
| <kbd>Super</kbd>+scroll | Previous / next used tag |
| <kbd>Super</kbd>+drag | Move / resize window |

Media, brightness and playback keys work while the screen is locked. Surfaces open on the focused
monitor; clicking a bar module opens on that bar's monitor. Display changes are runtime-only and revert
after 18 seconds unless confirmed — `edots display revert` from a TTY if needed.

</details>

<br>

## 🔌 CLI & IPC

The `edots` command wraps every surface and action:

<details>
<summary><b>Show the full command surface</b></summary>

<br>

```sh
edots launcher           # also: wall, clipboard, wifi, mixer, audio, media, power, binds
edots settings
edots dashboard
edots tasks
edots picker             # open file / folder / pick a screen
edots picker screen      # also: file, folder
edots screenshot         # stop, to end a recording
edots ocr
edots lens
edots notifications      # open|toggle|close|clear|read|clear-read|dnd
edots notifications mute ghostty
edots notifications block ghostty
edots notifications priority slack
edots app-audio          # ui|sinks|route|forget|apply
edots app-audio route firefox "JBL Tune 720BT"
edots plugin             # list; open|enable|disable|toggle|reload|folder|path
edots convert ring       # Super + right click in a file manager
edots convert webp shot.png
edots nightlight         # on|off|toggle|temp N|status
edots updates            # open|refresh|update
edots diagnostics        # health report surface
edots theme              # design, mode, accent and applied palette
edots theme setMode dark
edots theme toggleDesign # Material → Nothing → Punktum → Punktum extended → Linear
edots session            # timers and session actions
edots faceid             # status|setup|enroll|test|remove
edots lock
edots suspend
edots reload
edots hardware [--json]
edots config             # generate|explain|print
edots pkg                # list|info|install|update|verify|remove
edots doctor [--json]
edots ipc <target> <fn>  # raw Quickshell IPC passthrough
```

Raw Quickshell targets include `pill`, `audio`, `display`, `plugins`, `dashboard`, `tasks`,
`settingsapp`, `screentool`, `notifications`, `osd`, `polkit`, `filepicker`, `picker`, `portal`,
`theme`, `widgets`, `bar`, `dock`, `session`, `monitor`, `convert` and `appaudio`.

```sh
edots ipc pill toggleLauncher
qs -p ~/.config/quickshell/bar/shell.qml ipc call dashboard toggle
```

</details>

<br>

## 🗂 Project map

<details>
<summary><b>Where everything lives</b></summary>

<br>

```
quickshell/bar/                    # the shell
├── shell.qml  ShellNext.qml       # entry points + IPC
├── config/                        # defaults and settings backend
├── theme/                         # tokens: Material, Nothing, Linear, Punktum
├── punktum/                       # Punktum primitives: dot field, loader, meter, backdrop
├── linear/                        # Linear primitives: rule, frame, grid, meter…
├── shell/                         # BarWindow, MorphSurface, SurfaceOverlay
├── modules/  surfaces/            # bar modules and floating panels
├── dashboard/                     # dashboard tabs and widgets
├── widgets/desktop/               # desktop widgets, edit toolbar, layout
├── widgets/library/               # bundled widget library (dot-clock, system-dots, …)
├── notifications/  osd/  dock/    # notification centre, OSD, dock
├── screentool/                    # capture, OCR, Lens, recording
├── lockscreen/                    # LockM3, LockNothing, LockLinear, LockPunktum, PAM helper
├── portal/                        # Edots portal + picker (Python + QML)
├── services/                      # Mango, Wi-Fi, media, weather, plugins…
├── settings/                      # Settings app, pages, controls, i18n
└── plugins/                       # bundled examples + manifest reference

mango/                             # MangoWM config (binds, rules, animations, scripts)
├── scripts/palette.py             # native LCh palette engine
└── scripts/wallcolors.py          # wallpaper → every colour file

edots/                             # CLI: edots, task-manager, tool-manager, products.json
xdg-desktop-portal/                # portals.conf, edots.portal, D-Bus service
xdg-desktop-portal-wlr/            # native screen chooser config
docs/                              # static site (GitHub Pages)
screenshots/                       # the images in this README
tools/                             # lint, tests, site palettes, release
systemd/                           # swayidle user unit
fish/ ghostty/ kitty/ gtk-3.0/ gtk-4.0/ firefox/ rofi/ nvim/
install.sh  sync.sh                # bootstrap and symlink manager
Makefile  CHANGELOG.md             # tasks and release notes
```

### Where settings live

Per-machine state lives in `~/.config/quickshell/config/` and is ignored by git. A fresh clone gets no
personal values: `sync.sh` runs `edots config generate`, which derives the missing files from the
hardware. Existing files are never overwritten — `--update` adds keys, `--force` resets with a backup.

| File | Contents |
|---|---|
| `theme.json` `bar.json` `clock.json` `monitor.json` `widgets.json` | Appearance / Bar / Clock / Monitors / widgets |
| `lockscreen.json` `session.json` `capture.json` `nightlight.json` `updates.json` `general.json` | matching Settings pages |
| `apps.json` | default applications |
| `colors.json` `colors-linear.json` `dock-colors.json` `current-wallpaper.txt` | palettes |
| `plugins.json` `per-app-audio.json` `audio-studio.json` | runtime state |
| `presets/` `active-preset` | saved settings presets |

Older versions kept these files directly in `~/.config/quickshell/`; `sync.sh` migrates them and
archives the old copies under `config/.old/`. `edots doctor` warns if a legacy file is still around.

</details>

<br>

## 🧪 Development

```bash
make lint            # QML syntax, shellcheck, Python, JSON
make qml             # QML only, fast
pre-commit install   # run the same checks before every commit
```

CI runs the same script on every push and pull request. Releases require a `CHANGELOG` section and a
clean tree:

```bash
./tools/release.sh 1.2.0
```

The docs site is plain HTML with no build step:

```bash
make docs            # preview at http://localhost:8080
```

See [CHANGELOG.md](CHANGELOG.md) for what changed, [docs/README.md](docs/README.md) for the site layout,
and [nix/README.md](nix/README.md) for the NixOS + home-manager modules.

<br>

<div align="center">

<img src="docs/assets/img/logo.svg" alt="" width="56">

**Made by [Nook](https://github.com/Edgit13) · MIT code · CC BY 4.0 wallpapers**

<sub>If Edots made your desktop nicer, a ⭐ helps.</sub>

</div>
