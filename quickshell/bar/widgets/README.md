# Edots desktop widgets

Besides the seven built-in widgets (clock, weather, media, resources, calendar, todo, timer) Edots has a
**widget registry**: any folder with a `widget.json` and one QML file becomes a desktop widget. The bundled
library in `widgets/library/` uses exactly the same API as the widgets you write.

```
widgets/library/<id>/            bundled widgets (dot-clock, year-dots, battery, system-dots, note,
                                 toggles, volume, ticker, countdown, moon, dot-field)
~/.config/edots/widgets/<id>/    your widgets   (wins over a bundled widget with the same id)
<plugin>/plugin.json "widgets"   widgets shipped by an enabled plugin (id becomes <plugin>.<id>)
```

## Quick start

```sh
python3 scripts/widgets.py new my-clock --name "My clock"        # basic | dots | text templates
$EDITOR ~/.config/edots/widgets/my-clock/Widget.qml
```

Then open **Settings → Widgets → Widget library**, press *Refresh* and switch the widget on (or
`qs -c bar ipc call widgets enable my-clock`). The same page has a *New widget* button, per-widget size,
position reset and automatically generated option controls. Drag widgets in edit mode
(`qs -c bar ipc call widgets edit`) like the built-in ones.

## widget.json

```json
{
  "id": "my-clock",
  "name": "My clock",
  "description": "Shown in Settings",
  "version": "1.0.0",
  "author": "you",
  "icon": "schedule",
  "qml": "Widget.qml",
  "size": { "w": 1.4, "h": 1.0 },
  "defaultEnabled": false,
  "defaultPosition": [0.5, 0.5],
  "options": [
    { "key": "seconds", "type": "bool",   "label": "Show seconds", "default": true },
    { "key": "title",   "type": "text",   "label": "Title", "default": "", "multiline": false },
    { "key": "speed",   "type": "number", "label": "Speed", "min": 1, "max": 10, "step": 1, "default": 4 },
    { "key": "tone",    "type": "choice", "label": "Tone", "options": ["accent", "ink"], "default": "accent" },
    { "key": "tint",    "type": "color",  "label": "Tint", "default": "#7cffb2" }
  ]
}
```

| field | meaning |
|---|---|
| `id` | `[a-z0-9][a-z0-9._-]*`, max 64. Built-in kinds (`clock`, `weather`, `media`, `resources`, `calendar`, `todo`, `timer`) are reserved |
| `qml` | file inside the widget folder, must be a `.qml` (max 1.5 MB) |
| `size` | width / height in cells (0.3 – 4). One cell = `unit` px, already multiplied by the user's widget scale |
| `defaultPosition` | `[x, y]` as 0..1 fractions of the screen; omitted → placed on a staggered grid |
| `options` | up to 24; types `bool`, `text`, `number`, `choice`, `color`. Values are stored per widget |

## Widget.qml

```qml
import qs.theme
import qs.punktum
import qs.widgets.desktop
import QtQuick

CustomWidget {
    id: root

    Column {
        anchors.centerIn: parent
        spacing: root.unit * 0.05
        DotText { text: Qt.formatTime(new Date(), "HH:mm"); tone: root.onColor; font.pixelSize: root.unit * 0.3 }
        DotMeter { value: 0.6; count: 12; dot: root.unit * 0.05; color: root.accentColor }
    }
}
```

`CustomWidget` provides the frame (shape, fill, border, Punktum dot texture) and:

| member | what it is |
|---|---|
| `unit` | px per cell. Size everything from it (`root.unit * 0.1`) so the widget scales |
| `widgetId` | your `id` |
| `opts` / `opt(key, fallback)` | current option values (defaults from `widget.json` + the user's changes) |
| `setOpt(key, value)` | persist a value, e.g. a counter, a chosen item |
| `onColor` / `accentColor` | text colour for the widget background / role accent (Nothing → red, Punktum → ink or wallpaper colour) |
| `contentItem` | the content area (74 % × 72 % of the widget) |
| `punktum` | true while the Punktum design is active |

Useful imports: `qs.theme` (`Theme.color`, `Theme.type`, `ThemedText`, `ThemePunktum`), `qs.punktum`
(`DotField`, `DotMeter`, `DotLoader`, `DotBackdrop`, `DotText`), `qs.services` (`AudioService`,
`PowerService`, `PerformanceService`, `NotificationService`, `NightLightService` …).
Services that poll (audio, power, performance) need `Component.onCompleted: X.subscribe()` and
`Component.onDestruction: X.unsubscribe()`, as the bundled `battery`, `volume` and `system-dots` do.

## Limits and notes

* At most **16 custom widgets** can be on the desktop at once (the pool in `DesktopWidgetsWindow.qml`;
  copy a `dynN` block and its `Region` line to raise it). Any number can exist in the library.
* The desktop-widget layer has no keyboard focus, so widgets cannot contain text inputs. Use `options`
  for text the user edits (they are edited in Settings).
* Widget QML is trusted code and runs with your user rights. Read third-party widgets before enabling them.
* Editing a file on disk: press *Refresh* in Settings, run `qs -c bar ipc call widgets reload`, or
  `touch ~/.config/edots/widgets/.reload`.
* `python3 scripts/widgets.py validate [dir]` checks manifests; `status` lists everything found.

## Widgets from plugins

Add a `widgets` array to `plugin.json` (same entries as `widget.json`, `qml` relative to the plugin folder).
The widget appears while the plugin is enabled, with the id `<plugin-id>.<widget-id>`.
