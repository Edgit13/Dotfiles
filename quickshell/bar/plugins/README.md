# 🧱 Edots plugins

A plugin is a folder with a `plugin.json` manifest. It can add a **surface**
panel (opened from the bar, Settings, a keybind or IPC) and/or a module in the
**bar**. The bundled `world-clock` and `mini-games` plugins show both.

```
plugins/
├── world-clock/
│   ├── plugin.json
│   ├── WorldClock.qml       # optional surface
│   └── WorldClockBar.qml    # optional bar module
└── mini-games/
    ├── plugin.json
    ├── MiniGames.qml        # surface with three games
    ├── MiniGamesBar.qml     # compact "Play" bar entry
    ├── GameButton.qml
    ├── HeartsGame.qml
    ├── SnakeGame.qml
    └── Puzzle2048.qml
```

## Where plugins live

| Source | Folder |
|---|---|
| Your plugins | `~/.config/edots/plugins/<id>/` |
| Bundled examples | `quickshell/bar/plugins/<id>/` (installed as `~/.config/quickshell/bar/plugins/`) |

A user plugin with the same `id` as a bundled plugin overrides it. Enable state
is stored in `~/.config/quickshell/config/plugins.json`; it is separate from
the plugin folders, so updating dotfiles never loses your choices.

Open the folder from Settings → **Plugins** → **Plugins folder**, or run
`edots plugin folder`.

## Manifest

```json
{
  "id": "world-clock",
  "name": "World Clock",
  "description": "Local time plus a few cities.",
  "version": "1.0.0",
  "author": "Edots",
  "icon": "public",
  "defaultEnabled": false,
  "surface": {
    "qml": "WorldClock.qml",
    "width": 520,
    "height": 460,
    "end": true,
    "typing": false
  },
  "bar": {
    "qml": "WorldClockBar.qml",
    "position": "trailing",
    "order": 100
  }
}
```

| Field | Required | Meaning |
|---|---|---|
| `id` | yes | `[a-z0-9][a-z0-9._-]*`, at most 64 characters, unique |
| `name` | no | Shown in Settings and as the surface title; defaults to `id` |
| `description`, `version`, `author` | no | Shown in Settings |
| `icon` | no | Material Symbols ligature (for example `public`); defaults to `extension` |
| `defaultEnabled` | no | State before the user flips the switch; defaults to `false` |
| `surface.qml` | yes* | QML file inside the plugin folder |
| `surface.width` / `height` | no | Panel size in dp; defaults to 560 × 480 |
| `surface.end` | no | Anchor the panel to the end of the bar instead of its start |
| `surface.typing` | no | Request exclusive keyboard focus for the surface |
| `bar.qml` | yes* | QML file inside the plugin folder |
| `bar.position` | no | `leading`, `center` or `trailing`; defaults to `trailing` |
| `bar.order` | no | Sort order inside the group; defaults to 100 |

\* A plugin must provide at least one of `surface` or `bar`. Entry paths must
stay inside the plugin folder and be plain `.qml` files (max 1.5 MB).

## Bundled examples

- **World Clock** (`world-clock`) adds a 520 × 460 surface with local time and
  four cities, plus a trailing `HH:mm` bar module. It is off by default; enable
  it from Settings → Plugins or `edots plugin enable world-clock`.
- **Mini Games** (`mini-games`) is enabled by default and adds a compact
  **Play** bar entry plus a 760 × 640 surface with three games. Switch games
  with the tabs, `1`–`3` or `Tab`, restart with `R`, and close with `Esc`:
  - **Hearts** — click hearts as the outer ring reaches them, or aim with
    arrows/WASD and press `Space`.
  - **Snake** — steer with arrows/WASD; `Space` restarts after game over.
  - **2048** — merge with arrows/WASD or drag; `Space` restarts after game over.

  Best scores persist in `~/.local/state/edots/mini-games.json`. All games use
  shared `Theme` tokens and follow Material, Nothing, Punktum and Linear.

## Writing QML

Plugin files are loaded from their own folder but can import the shell modules:

```qml
import qs.theme          // Theme, BarTheme (bar sizing) and ThemedText
import qs.services       // PluginService, DisplayService, …
import qs.shell          // ShellState
import qs.modules.common // BarButton, BarIcon, …
import Quickshell
import QtQuick
import QtQuick.Layouts
```

A surface fills the panel content area. Give it a normal `Item`/`Layout` root and
optionally a `signal requestClose()` to close the panel from inside.

A bar module can define:

```qml
Item {
    property bool vertical: false
    property real cross: 32

    implicitWidth: …
    implicitHeight: …
}
```

The host sets `vertical` and `cross` when it loads the module. Set both with
defaults so the file also works when previewed alone. `implicitWidth` and
`implicitHeight` decide the module's space in the bar. Use `BarTheme.space`,
`BarTheme.components`, `BarTheme.type` and `BarTheme.shape` for bar modules so
they follow the separate **Bar size** setting instead of the global UI scale.

Clicking a bar module can open its own surface:

```qml
MouseArea {
    anchors.fill: parent
    onClicked: ShellState.toggleSurface("plugin:world-clock")
}
```

## Commands

```bash
edots plugin                 # list plugins and state
edots plugin open <id>       # open a surface (the shell starts if needed)
edots plugin enable <id>
edots plugin disable <id>
edots plugin toggle <id>
edots plugin reload          # rescan folders
edots plugin folder          # open ~/.config/edots/plugins
edots plugin path            # print the folder
edots plugin json            # raw JSON (used by the shell)

qs ipc call plugins open world-clock
qs ipc call plugins open mini-games
qs ipc call plugins setEnabled world-clock true
qs ipc call plugins reload
```

Settings → **Plugins** has the same controls plus the manifest error list.

## Trust and safety

Plugins are arbitrary QML and run with your user privileges. There is **no
sandbox**. Only install plugins you trust, and remember that loading a plugin
can read files, run processes and change shell state. Manifest validation only
keeps entry paths inside the plugin folder and checks the JSON shape — it is
not a security boundary.

Animations should use the shell's motion roles (`MotionAnimation`,
`MotionColorAnimation`) so Reduce Motion and Animation Speed keep working.

## Desktop widgets from a plugin

A plugin can ship desktop widgets with a `widgets` array in `plugin.json` (it may be the only thing the plugin provides):

```json
"widgets": [ { "id": "clock", "name": "World clock", "qml": "WorldClockWidget.qml", "size": { "w": 1.6, "h": 0.8 } } ]
```

Entries use the same fields as `widget.json`; the widget gets the id `<plugin-id>.<widget-id>` and appears in
Settings → Widgets → Widget library while the plugin is enabled. See `widgets/README.md` for the `CustomWidget` API.
