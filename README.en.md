<div align="center">

<img src="screenshots/banner.png" alt="Nook — a MangoWM + Quickshell rice" width="100%">

<br>

<img src="screenshots/icon.png" alt="Edots" width="88">

# Edots

**Nook's MangoWM + Quickshell rice.**
Material 3 Expressive, Nothing, Punktum (and Punktum extended) and Linear — five designs, one wallpaper palette.

[![Wayland](https://img.shields.io/badge/Wayland-MangoWM-6B4EBA?style=flat-square&logo=wayland&logoColor=F4F1EA)](https://github.com/DreamMaoMao/mangowc)
[![Quickshell](https://img.shields.io/badge/Shell-Quickshell-E01B24?style=flat-square)](https://quickshell.org)
[![License](https://img.shields.io/badge/License-MIT-000000?style=flat-square)](LICENSE)

[**Full documentation →**](README.md) · [Features](README.md#-features) · [Gallery](README.md#-gallery) · [Install](README.md#-installation) · [Keybinds](README.md#-keybinds) · [Docs site](docs/index.html)

<br>

<img src="screenshots/Bar-Material.png" alt="Edots bar — Material 3" width="100%">
<sub><b>Material 3 Expressive</b> — tonal pills, dynamic colours</sub>

<br><br>

<img src="screenshots/Bar-Nothing.png" alt="Edots bar — Nothing" width="100%">
<sub><b>Nothing</b> — monochrome, dot-matrix rings, one red accent</sub>

<br><br>

<img src="screenshots/Bar-Punktum.png" alt="Edots bar — Punktum" width="100%">
<sub><b>Punktum</b> — dots, pills and calm motion, monochrome</sub>

<br><br>

<img src="screenshots/Bar-Punktum-Extended.png" alt="Edots bar — Punktum extended" width="100%">
<sub><b>Punktum (extended)</b> — the same dots tinted from the wallpaper</sub>

<br><br>

<img src="screenshots/Bar-Linear.png" alt="Edots bar — Linear" width="100%">
<sub><b>Linear</b> — blueprint grid, hairlines, mono labels</sub>

<br><br>

<img src="screenshots/Bar-Islands.png" alt="Edots bar — Islands" width="100%">
<sub><b>Islands</b> — three floating capsules: control · workspaces + clock · tray</sub>

</div>

<br>

## What is Edots?

A full Wayland desktop built around a morphing Quickshell bar: a launcher,
dashboard, wallpaper picker, mixer, audio studio, display centre, notification
daemon, lock screen and settings window. One palette generated from the current
wallpaper repaints the bar, GTK, terminals, Firefox, rofi and KDE.

## Highlights

| | |
|---|---|
| 🎨 **Five designs** | Material 3 Expressive, Nothing, Punktum (monochrome), Punktum extended (wallpaper-tinted) and Linear, light and dark, switchable live. |
| 🧩 **Modular bar** | Full strip, compact pill or three floating islands, on any edge and per monitor. Bar size scales independently from the global UI scale. In Morph mode the panel grows out of the bar — from the clicked module, the pill itself, or each island capsule independently. |
| 🔔 **Notifications** | Own daemon: popups, center, unread state, pin, snooze, per-app mute, search, filters, copy, clear-read and Do Not Disturb. |
| 🪄 **Surfaces** | Launcher, wallpapers, clipboard, mixer, audio, display, Wi-Fi, media, power, updates, keybinds. |
| ⚙️ **Settings** | Overlay, window or fullscreen presentation, custom page order and hidden pages, searchable and live. |
| 🔎 **Advanced launcher** | Apps, files, calculator, emoji and shell commands in one field. |
| 📊 **Dashboard** | Weather, resources, media, workspaces and a planner. |
| 🧱 **Widgets** | Desktop widget library with bundled and user-authored widgets. |
| 🎚 **Audio studio** | 10-band EQ, presets, bypass and RNNoise mic cleanup via EasyEffects. |
| 🔀 **Per-app audio** | Per-app volume, mute and pinned output devices. |
| 🖥 **Display centre** | Resolution, refresh, scale, rotation and layout with an 18-second safety rollback. |
| 🧪 **Convert ring** | Select files, press <kbd>Super</kbd>+right click: a ring at the pointer converts pictures, video and sound to PNG/JPG/WebP/AVIF/GIF/ICO, MP4/WebM/MKV/GIF or MP3/WAV/FLAC/OGG/M4A with size estimates; the result goes to a `Converted` folder beside the originals. |
| 🎥 **Screen tools** | Screenshot, region OCR, Google Lens and recording in the bar. |
| 🌙 **Night light** | Warm the screen with `gammastep` — manual or a sunrise/sunset schedule. |
| ⬆️ **Update centre** | Non-locking repo/AUR/Flatpak check; updates run in a terminal. |
| 🔒 **Lock screen** | Quickshell + PAM, ken burns, parallax, power menu, lock-before-suspend, optional Face ID. |
| 🌙 **Idle & session** | Lock, display-off and suspend timers written live to `swayidle`. |
| 🧱 **Plugins** | Drop in a folder with `plugin.json` for a panel, a bar module, or both. Bundled **Mini Games** adds Hearts, Snake and 2048 with saved best scores. |
| 🎄 **New Year trim** | From 1 December to 7 January the clock separator becomes a snowflake ❄ in the active design's accent colour. Layout never changes; switch it off in *Settings → Appearance → New Year trim*. |
| 📦 **Edots Installer** | A standalone Rust/egui app for pacman, AUR, Flatpak, Edots products and Edots apps, themed like the shell. [Source](https://github.com/Edgit13/edots-installer). |
| 🗂 **Edots Files** | A native Rust/egui file manager with tabs, thumbnails and a live shell palette — no GTK or Qt. [Source](https://github.com/Edgit13/edots-fm). |
| 🎵 **Edots Player** | A fast Rust/egui music player with library search, cover art and MPRIS, following the live shell palette. [Source](https://github.com/Edgit13/edots-player). |
| 🩺 **`edots` CLI** | Every surface plus `edots doctor` for a full health check. |

## Quick start

```sh
git clone https://github.com/Edgit13/Dotfiles ~/Dotfiles
cd ~/Dotfiles && ./install.sh
```

Then log out and back in, and check the install:

```sh
edots doctor
```

See the [main README](README.md) for requirements, all keybinds, IPC, the colour
system, plugin authoring and the repository layout.

<br>

<div align="center">

**Made by [Nook](https://github.com/Edgit13) · MIT**

</div>
