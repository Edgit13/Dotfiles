# Changelog

All notable changes to Edots are recorded here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Releases are tagged `vX.Y.Z`. Run `./tools/release.sh X.Y.Z` to cut one.

## [Unreleased]

### Added

- **Fish completions for `edots`**: every subcommand, action, app role and flag
  completes from `fish/completions/edots.fish`, with file completion kept for
  path-taking commands (`open`, `files`, `term`, `convert`, `backup`).
- **Translation guard**: `tools/test_lang.py` (run by `tools/lint.sh`) checks
  that every literal `Lang.t` / `Lang.tn` key exists in both Ukrainian and
  English, that no dictionary key is duplicated, and that the partial Pl/De/Es
  packs only use keys known to `Lang.qml`.
- **Workspaces settings** (*Settings → Workspaces*): set the MangoWM tag count
  (`workspaces.tagCount`, 1–31, default 9), gather occupied tags
  (`workspaces.tagGather`), mark persistent tags that stay visible when empty
  (`no_hide`), and choose a per-tag window layout override; tags without an
  override follow *Settings → Windows → Window layout*. Written live to
  `~/.config/mango/layout.conf` (`tag_num`, `tag_gather`, per-tag `tag_rule`)
  and reloaded in MangoWM, with defaults `9`, `false` and `{}`.
- **Settings window and page customization**: *Settings → Settings* switches the
  window type between a centered overlay (default), a movable desktop window and
  fullscreen; *Close when clicking outside* controls overlay backdrop clicks,
  while `Esc` always closes Settings. The same page reorders pages and shows or
  hides any page except Settings itself; hidden pages disappear from sidebar
  navigation and search. Values persist under `settings.*` in `general.json`
  (`windowMode`, `closeOnBackdrop`, `pageOrder`, `hiddenPages`) with defaults
  `overlay`, `true`, `[]`, `[]`.
- **Bar size** is now a separate setting (*Settings → Bar → Bar size*,
  `bar.scale` in `bar.json`, 0.5–2.0×, default 1.0×, adjustable live over IPC
  with `bar.setScale`). It scales the bar thickness, modules, icons, spacing and
  bar-plugin entries independently from the global **UI scale**, so a compact
  bar can stay compact on a larger UI or grow without enlarging panels and
  surfaces. The config generator starts it at the display-derived scale while
  keeping it independently editable.
- Bundled **Mini Games** plugin: a compact **Play** bar entry and a floating
  surface with three small games — osu!-style **Hearts** (click hearts on the
  beat, or aim with arrows/WASD and press Space), **Snake** (arrows/WASD) and
  **2048** (arrows/WASD or drag). Switch games with the tabs, `1`–`3` or `Tab`,
  restart with `R` or the Restart button, and close with `Esc`. Best scores are
  saved in `~/.local/state/edots/mini-games.json`. The plugin is enabled by
  default and follows the Material, Nothing and Linear theme tokens.
- Desktop widgets now live directly on the wallpaper and can be arranged:
  left-drag to move, a corner handle to resize (50–250 %), right-click for a
  per-widget menu (Move / Lock / Reset size / Reset position / Hide / Widget
  settings) in all three designs. Positions, sizes and locks persist live in
  `widgets.json`; widgets are picked from the edit toolbar. New **Calendar**,
  **Tasks** (`TodoService`) and **Timers** (`TimerService`) desktop widgets,
  off by default.
- Edots xdg-desktop-portal backend: a themed native FileChooser (places,
  breadcrumbs, history, recursive search, portal filters and choices,
  multi-select, save/save-files/folder modes, overwrite confirmation) served
  by `quickshell/bar/portal/edots-portal` over D-Bus, plus a native ScreenCast
  monitor picker for `xdg-desktop-portal-wlr` with live per-monitor previews
  (`PortalScreenPicker.qml`, `edots-portal-chooser`, FIFO response and a
  `slurp` fallback). Portal configs and the D-Bus service file live in
  `xdg-desktop-portal/` and `xdg-desktop-portal-wlr/`; `sync.sh` links them,
  reloads the session D-Bus so the backend is activatable immediately, and
  `install.sh` installs `python-gobject` + `xdg-desktop-portal-wlr`.
- Edots Picker (`edots picker`, app-menu entry `edots-picker.desktop`): a
  standalone launcher for the portal dialogs. Open a file, open a folder, or
  pick a screen and copy its monitor name; the same themed QML surfaces are
  reused, so the app does not duplicate the chooser code.
- Edots Picker folder navigation: double-click a folder to enter it, use the
  toolbar Back/Forward arrows (disabled when unavailable) or `Alt+Left` /
  `Alt+Right`. Back/forward and reloads preserve the forward stack, while
  entering a new folder starts a new history branch.
- Edots Files, a standalone Rust file manager (`edots/files`, egui/eframe)
  that does not depend on KDE, GTK or Quickshell at runtime. Tabs, list and
  grid views, places/devices/bookmarks sidebar, editable breadcrumb path bar,
  type-ahead search, sorting, hidden files, live directory watching, batched
  streaming and cancellation for huge folders, asynchronous image/video/PDF
  thumbnails, copy/cut/paste, rename, trash, properties, open-with, conflict
  handling and drag-and-drop. It reads the live Edots palette
  (`theme.json`, `colors.json`, `colors-linear.json`) and renders three
  distinct design languages: **Linear** (hairlines, blueprint grid, mono
  labels), **Material 3** (tonal surfaces, rounded cards, soft shadows) and
  **Nothing** (monochrome, dot matrix, one red accent). Overflow → Appearance
  previews any design without touching the shell theme.
  `edots files [path]` launches the binary, `file://` arguments are accepted,
  and a single instance is kept through a Unix socket in
  `$XDG_RUNTIME_DIR`, so a second call forwards the path instead of opening a
  duplicate window. Opening a folder from another app resolves to Edots Files
  through the generated `edots-files.desktop` (`Exec=edots files %U`,
  `MimeType=inode/directory`). `sync.sh` builds and installs the release
  binary to `~/.local/bin/edots-files`. Covered by `cargo test` and
  `tools/test_apps.py`.
- System-wide default applications. *Settings → Applications* selects the
  browser, mail client, terminal, file manager, archive manager, editor and
  PDF/image/video viewer, and `edots/bin/apps.py` applies the choice to the
  freedesktop MIME database (`xdg-mime`), `~/.config/environment.d`, a generated
  fish file. Choices are stored as full entries in
  `~/.config/quickshell/config/apps.json`, with the legacy `general.json`
  strings kept in sync, so the Settings page and the CLI can never disagree.
  New commands: `edots apps` (status/scan/list/set/unset/apply/detect/resolve),
  `edots apps ui` (opens Settings → Applications, also Super+Shift+A),
  `edots open`, `edots files`, `edots term` and `edots browse`. The existing
  Super+E / Super+Return / Super+B binds now follow the configured apps instead
  of hard-coded commands. The launcher's old `edots apps` alias became
  `edots launcher`. Covered by `tools/test_apps.py`.
- Hardware-aware config generator: `edots config generate` creates
  `theme.json`, `bar.json`, `clock.json`, `monitor.json`, `widgets.json`,
  `lockscreen.json`, `session.json`, `capture.json`, `nightlight.json`,
  `updates.json`, `general.json` and `dock.json` from the detected CPU/GPU/RAM,
  battery/VM form factor, display resolution and scale, physical panel size,
  locale and installed apps. A 4 GB laptop gets a light pill bar, reduce motion,
  no desktop widgets and a small watchdog; a large desktop gets a full bar, the
  dock, widgets and VA-API recording when available. `--update` only adds new
  keys, `--force` replaces generated files with an automatic backup under
  `~/.local/state/edots/config-backups/`, and `edots config explain` documents
  every choice. `sync.sh`/`install.sh` run the safe create-only mode on fresh
  installs. The live files are now git-ignored per-machine state instead of
  tracked personal values. Covered by `tools/test_genconfig.py`.
- Bar state now lives in one folder: `~/.config/quickshell/config/` holds every
  settings document, the generated palette (`colors.json`, `dock-colors.json`),
  the current wallpaper, presets and runtime state (plugins, per-app audio,
  Audio Studio, dock). The old flat `~/.config/quickshell/*.json` layout and the
  separate `~/.config/quickshell-dock/` directory are migrated automatically by
  `sync.sh`/`install.sh` — the newer file wins and the other is archived under
  `config/.old/` — and `edots doctor` flags leftovers.
- Installer, rebuilt around the machine it runs on. It profiles the CPU, GPU,
  RAM, disk and form factor before touching packages, prints a plan, warns below
  the minimums and sizes build jobs from available memory. Packages follow the
  hardware: the right microcode, Mesa + Vulkan + VA-API drivers, laptop firmware
  (`sof-firmware`, `alsa-ucm-conf`, `thermald`), VM guest tools, hybrid-GPU
  switcheroo and NVIDIA (`--nvidia=open|proprietary|none`). Tuning follows too:
  zram and swappiness, I/O scheduler per disk type, `fstrim.timer`,
  power-profiles-daemon (unless tlp is present), Bluetooth only when an adapter
  exists, and NVIDIA Wayland/suspend units. New flags: `--hardware [--json]`,
  `--no-tweaks`, `--with=`/`--without=`. The terminal UI gets a banner, numbered
  sections, a one-line package progress bar and `NO_COLOR`/non-TTY safe
  output; every run writes `~/.local/state/edots/install-<timestamp>.log`,
  `install-report.json` and `hardware.json` (schema 2: CPU/GPU/RAM/disk/VM,
  UI tier, local-model fit). The generic Debian/Fedora/openSUSE/Gentoo path now
  gets the same hardware packages, tuning and report.
- `edots hardware [--json]`: the same hardware profile as a stable command, so
  the bar and a future assistant read one JSON document instead of probing
  `/proc`, `lspci` and `lsblk` themselves. It mirrors the installer's schema 2.
- Privacy indicators: an Android-style green dot appears in the bar while any
  app is using the camera or microphone, next to a camera/mic glyph; hovering
  it names the apps. Detection is event-driven — PipeWire capture streams
  (`pw-dump -m`) plus inotify on `/dev/video*` for apps that open V4L2 directly,
  so the helper (`scripts/privacy.py`) idles at ~0.05% CPU and exits with the
  shell. The dot is a soft green core with a slow halo pulse, the device glyphs
  sit beside it on a tinted inset, and the hover card groups apps by device;
  it follows both the Material 3 and Nothing themes and works in horizontal and
  vertical bars. Toggle in Settings → Modules → Privacy indicators.
- Convert ring: select files in a file manager and press <kbd>Super</kbd>+right
  click (or <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>C</kbd>) — a ring opens at the
  pointer. First the kind (pictures / video / sound, with how many files of
  each), then the format: PNG, JPG, WebP, AVIF, GIF, ICO for pictures; MP4,
  WebM, MKV, GIF for video; MP3, WAV, FLAC, OGG, M4A for sound — video can be
  pulled out as sound too. Every slot shows an estimate of the result
  (`≈19 KB (now 7 KB)`) and the formats a file already is are disabled. Results
  go to a `Converted` folder next to the originals, originals are untouched,
  names never overwrite: pictures through ImageMagick, video and sound through
  ffmpeg with NVENC when it really opens. <kbd>Esc</kbd> steps back a ring,
  <kbd>1</kbd>–<kbd>9</kbd> pick a slot. The same thing from the terminal:
  `edots convert webp shot.png`. Note: window resizing moved from
  <kbd>Super</kbd>+right-drag to <kbd>Super</kbd>+<kbd>Alt</kbd>+right-drag.
- Clipboard surface: <kbd>Super</kbd>+<kbd>V</kbd> is now a searchable history
  with real previews. Images show a decoded thumbnail with size and format,
  colours a swatch and the hex value, links the site and the full URL, file
  lists the first name plus “+N more”, and the chips at the top filter by type
  with live counts (all / text / images / files / links / colours). The list
  follows the keyboard — <kbd>↑</kbd>/<kbd>↓</kbd> move and scroll it,
  <kbd>Enter</kbd> or a click copies and closes, <kbd>Ctrl</kbd>+<kbd>Delete</kbd>
  removes one entry, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>Delete</kbd> asks
  once and then wipes the history. Parsing and image decoding live in
  `scripts/clipboard.py`; thumbnails are cached in `~/.cache/edots/clipvis` and
  pruned as the history changes.
- Polkit agent: privileged actions (`pkexec`, system updates, mounting disks) now
  ask for the password in the shell itself — a Material 3 / Nothing dialog on the
  active monitor, <kbd>Enter</kbd> to confirm, <kbd>Esc</kbd> to cancel, and a
  wrong password stays open for another try. Previously no agent was registered,
  so those actions either failed or waited for a password in a terminal;
  `polkit-gnome` is no longer needed. `edots ipc polkit status` reports whether
  the agent is registered.
- Live capsule in the pill bar: instead of leaving the pill empty, it shows the
  one thing that matters right now — a new notification (app icon, title, red
  dot for critical alerts), the next timer when it is under 30 minutes, or the
  track that is playing with a small equalizer. The event clears itself, the
  capsule narrows again, and a click opens the matching surface (notification
  center, dashboard timers, media player). Toggle it in Settings → Bar → “Live
  capsule”.
- Docs site: Nook-styled `404.html` (served with a real 404 status by nginx),
  `robots.txt`, `sitemap.xml`, and canonical/Open Graph/Twitter metadata plus a
  1200x630 `og.png` on every page, so shared links get a preview card.
- Lock screen notifications: a counter or a compact list of the newest alerts
  (Settings → Lock screen → Notifications). The text is hidden by default, so
  the lock screen only reveals the app and the count until you opt in.
- Notification rules: block an app completely (it is never stored or shown) or
  mark it as priority (bypasses Do Not Disturb) from the group header in the
  notification center. Patterns accept `*` and `?` and ignore case.
- Notification center redesign: each app group has one “⋮” menu instead of five
  header icons, the group header shows the app icon, notifications with images
  get a rounded photo preview, and every card has pin / snooze (5, 15, 30 or 60
  minutes) / “more” actions. A “N of M” subtitle appears while filtering or
  searching. The whole center is keyboard driven — <kbd>↑</kbd>/<kbd>↓</kbd>
  select, <kbd>Enter</kbd> opens, <kbd>Delete</kbd> dismisses,
  <kbd>P</kbd> pins, <kbd>S</kbd> snoozes, <kbd>C</kbd> copies — and in-panel
  menus close on an outside click without closing the center.
- **Linear**, a third design language next to Material 3 and Nothing: 0–4 px
  corners, 1 px outlines, corner ticks, a faint blueprint grid, flat surfaces,
  monospaced uppercase labels with indices and mechanical motion (no overshoot,
  wipe/scan instead of scale). It is a full custom pass, not a token swap: a new
  primitive library (`quickshell/bar/linear/`), Linear branches in the shared
  Material controls, a rail-style bar, console dashboard tabs, ruled settings
  with section indices and a dedicated `LockLinear.qml` scene (mono clock with a
  seconds scale, command-line password field, power command row). Keybinds and
  layout are unchanged; `edots theme toggleDesign` cycles through all three and
  the switch animates.
- A native palette engine, `mango/scripts/palette.py`. It samples the
  wallpaper in a perceptual LCh space, scores dominant colours, maps them to
  semantic roles with Edots' own colour associations (Ember, Amber, Jade,
  Azure, Iris…) and offers four characters: `tonal`, `vibrant`, `expressive`
  and `fidelity`. Linear reads its own `colors-linear.json`; Material keeps the
  matugen path and Nothing keeps its fixed monochrome palette. Covered by
  `tools/test_palette.py`.
- `edots pkg`, a small product manager for the four parts of the ecosystem:
  **Edots Desktop**, **Nook Wallpapers**, **Nook Toolbox** (`upkg`, `utimer`)
  and **Edots Plugins**. `list`, `info`, `install`, `update`, `verify`,
  `search` and `remove` work from one catalog (`edots/products.json`), with
  `--dry-run`, `--json`, dependency and requirement checks, backups instead of
  deletions, and state in `~/.local/state/edots/products.json`. Covered by
  `tools/test_pkgman.py`.
- Licences for the products: MIT for the desktop, toolbox and plugin SDK,
  CC BY 4.0 for the Nook Wallpapers collection. Each product page shows its
  licence and the repository root keeps the MIT text.
- A full redesign of the docs site: a Modrinth-style product carousel on the
  home page, one page per product with install/verify/remove commands,
  requirements and licence, a real palette lab generated by `palette.py`
  (`tools/gen-site-palettes.py`), a Linear section on the themes page, and new
  header/footer, motion, lightbox and mobile navigation. Still plain HTML, CSS
  and JS with no build step.

### Fixed

- `edots backup` works again. `edots/backup.sh` shipped and advertised the
  command, but the dispatch table had lost its `backup` case, so the CLI
  answered `unknown command: backup`. It now forwards `--full`, `--faceid`,
  `--help` and a destination directory to the helper. The `edots help` text also
  lists the current design cycle (including Punktum and Punktum extended) and
  the backup command.
- The obsolete `~/edots/run.sh` autostart watcher is gone. It watched
  `gtk-colors.css` and unconditionally quit Nautilus, bypassing the
  *Settings → Appearance → GTK apps after colour change* choice
  (`restart` / `notify` / `off`) that `wallcolors.py` already implements. The
  legacy `run.sh` and `update.sh` scripts were removed with it.
- English (and every partial language falling back to English) now has the two
  Punktum band-wallpaper strings (`pk.bandWallpaper` / `pk.bandWallpaperDesc`)
  instead of showing raw translation keys in *Settings → Punktum*.
- The installer now actually switches the login shell to `fish`. Before, the
  package and its config were installed but `chsh` was never run, so terminals
  kept opening in bash — the shell was installed, not active. It adds the
  binary to `/etc/shells` when missing and skips the change for root.
- MangoWM is installed from `mangowm-git`; the AUR package was renamed from
  `mangowc-git`, which made a fresh install skip the compositor entirely.
- Minimum hardware is documented and checked: x86_64, 2 cores, 4 GB RAM and
  30 GB free disk. Below 4 GB the installer warns and caps build jobs at 2
  (`MAKEFLAGS`/`NINJAFLAGS`/`CARGO_BUILD_JOBS`), below 25 GB free it warns
  about disk.
- Night light actually tints the screen again. `gammastep` was being started
  with `-x` (reset mode), which never exits: every call left another orphan
  holding the compositor's single gamma-control object, so all later attempts
  got `failed` and the bar showed a temperature that was never applied.
  `nightlight.py` now owns one long-lived `gammastep` instance (pid file plus a
  private `-c` marker), restarts it only when the temperature really changes,
  stops it when the filter is off, and reports a real error if the compositor
  rejects gamma. Stale `gammastep -x` processes are cleaned up on apply.
  `gammastep` was already in `install.sh`, so no new package is needed.
- Settings pages always start at the top. Switching from a scrolled page kept
  the old scroll offset, so Night light could open with its enable switch and
  the manual / schedule choice hidden above the viewport — which made it look
  like there was no mode selector at all.
- The pill bar no longer pulls the module out from under the pointer when it
  expands on hover: the core row (workspaces, clock, live capsule, night light,
  language) keeps its exact position while the extra modules fade in on both
  sides. While the pointer is on the pill it also stops re-centering, so a
  notification that arrives mid-hover cannot shift the row either. On a screen
  too narrow for the full hover row, the pill stays compact instead of letting
  the extra modules clip at the edges.
- The live capsule keeps its state in the notification service instead of in
  each pill instance, so the compact and hover pills show the same event, it no
  longer vanishes when the pill expands, and its countdown pauses while the
  pointer is on the pill. Opening the notification center, dismissing the
  notification or clearing history drops the capsule; a notification that
  arrives during hover shows up already paused.
- Settings no longer overwrites a hand-edited JSON config with the copy it read
  at startup: every write re-reads the file from disk first, the window
  refreshes all files when it opens, and a file that is temporarily invalid or
  half-written is left untouched instead of being replaced. Consecutive writes
  now wait for the previous save to land, so two quick changes cannot lose the
  first one.
- swaync no longer starts behind the shell's own notification daemon. The
  package ships a D-Bus service file for `org.freedesktop.Notifications`, so
  any notification that arrived while the bar was restarting made systemd
  launch swaync; it failed with “Could not acquire notification name” and
  restart-looped. `install.sh` now masks `swaync.service`
  (`systemctl --user mask swaync.service` fixes an existing install).
- Docs deploys no longer look broken behind Cloudflare. nginx served CSS and JS
  with a one-week `Cache-Control`, so fresh HTML ran against an old stylesheet
  until the cache expired. Every file now uses `expires -1` (cheap ETag
  revalidation), and deploys stage the site and append `?v=<hash>` to every
  local asset URL (`tools/version-docs.py`), so changed files get a new URL
  even behind a stale CDN. `tools/deploy-docs.sh` also purges the Cloudflare
  zone when `EDOTS_CF_ZONE` and `EDOTS_CF_TOKEN` are set, with the credentials
  in `~/.config/edots/cloudflare.env` outside the repository.

## [1.1.0] — 2026-11-13

### Added

- The docs site is published at <https://ekhub.pp.ua> through a Cloudflare
  Tunnel (`tools/cloudflared/config.yml`). No inbound ports are open, the home
  IP is not exposed and TLS terminates at Cloudflare.
- `student.ekhub.pp.ua` serves StudentP and `cloud.ekhub.pp.ua` serves
  NextCloud through the same tunnel, so the `3131` and `8081` port forwards are
  no longer needed. StudentP now listens on `127.0.0.1:3131` behind nginx
  (`tools/nginx/studentp.conf`) with login rate limiting.

### Changed

- The docs site is now served by nginx from `tools/nginx/edots-site.conf`
  (static, no directory listing, security headers, asset caching). The
  `python3 -m http.server` unit is loopback-only on `127.0.0.1:8091` and used
  for local previews.
- Refreshed the screenshots for the current shell: the bar in all three styles
  (full, pill, islands), the launcher, Settings and the wallpaper picker.
  The docs site uses the same images.

## [1.0.0] — 2026-11-11

First versioned snapshot of the rice. Everything below was already in the tree;
the tag exists so people can pin a known-good state.

### Added

- **Bar**: three styles — `full`, `pill` and `islands` (three floating capsules) —
  on any edge, per monitor. Morph, window, spotlight and drawer open modes.
- **Surfaces**: launcher, wallpapers, clipboard, mixer, audio studio, display
  centre, Wi-Fi, Bluetooth, media, power menu, updates, diagnostics, keybind
  cheat-sheet and resources.
- **Lock screen**: Nothing and Material 3 designs, configurable clock, widgets,
  wallpaper fill modes, an editor, PAM unlock and optional on-device Face ID.
- **Notifications**: center with grouping, snooze, history limit, urgency
  accents, inline actions and configurable density.
- **Dashboard**: overview, media, performance, workspaces and planner tabs, plus
  calendar, weather, timer, todo and brightness cards.
- **Tray**: StatusNotifier host with Material 3 DBusMenu popups and submenus.
- **Audio**: per-app volume and output routing, EQ, presets and mic processing.
- **Night light**: gammastep-backed service with manual and scheduled modes.
- **Updates**: repo + AUR + Flatpak check with a surface and notifications.
- **Capture**: screenshot, region OCR, Google Lens and recording from the bar.
- **Plugins**: bundled examples, a manifest format and CLI management
  (`edots plugin …`).
- **Themes**: Material 3 Expressive and Nothing, light/dark, wallpaper-derived
  palettes, dot/fade/scan transitions, and sync to GTK, terminals, Firefox,
  rofi and KDE.
- **CLI**: `edots` with surfaces, theme, session, Face ID, updates, diagnostics
  and raw IPC passthrough.
- **Tooling**: `tools/lint.sh`, `tools/release.sh`, `Makefile`, pre-commit hook
  and a GitHub Actions lint workflow.
- **Docs**: static site in `docs/` (overview, install, keybinds, themes,
  plugins) with a small progressive-enhancement motion layer — scroll reveal,
  a progress bar, copy buttons and a ticker, all disabled under
  `prefers-reduced-motion`.

### Changed

- Lock screen settings are grouped into General, Clock & date, Widgets,
  Background & effects, Password & security, Power and Advanced, and live under
  **System** in Settings.
- Settings search matches section group titles in both Ukrainian and English.

### Fixed

- Pill and island morph no longer show the previous hover row through the
  expanding panel: an opaque underlay sits between the hover and expanded slots.
- `edots backup` no longer calls a missing `bup.sh`; it writes a timestamped
  archive of the live configuration instead.

[Unreleased]: https://github.com/Edgit13/Dotfiles/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/Edgit13/Dotfiles/releases/tag/v1.0.0
