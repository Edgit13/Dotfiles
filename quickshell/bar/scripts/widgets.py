#!/usr/bin/env python3
"""Edots desktop-widget discovery and scaffolding.

A widget is a directory with a ``widget.json`` manifest and one QML file::

    {
      "id": "dot-clock",
      "name": "Dot clock",
      "description": "Dot-matrix time with a ring of seconds.",
      "version": "1.0.0",
      "author": "Edots",
      "icon": "schedule",
      "qml": "Widget.qml",
      "size": { "w": 1.7, "h": 0.8 },
      "defaultEnabled": false,
      "defaultPosition": [0.5, 0.5],
      "options": [
        { "key": "seconds",  "type": "bool",   "label": "Show seconds", "default": true },
        { "key": "label",    "type": "text",   "label": "Label",        "default": "" },
        { "key": "speed",    "type": "number", "label": "Speed", "min": 1, "max": 10, "step": 1, "default": 3 },
        { "key": "tone",     "type": "choice", "label": "Tone", "options": ["accent", "ink"], "default": "accent" }
      ]
    }

Where widgets come from (first match for an id wins):
  1. ``~/.config/edots/widgets/<id>/``            — your widgets
  2. ``<quickshell>/bar/widgets/library/<id>/``   — bundled widgets (these use the same API)
  3. enabled plugins: ``"widgets": [ {...} ]`` in plugin.json (id becomes ``<plugin>.<id>``)

Commands:
  list                       JSON for the shell
  new <id> [--name N]        create a ready-to-edit widget in the user folder
            [--template basic|dots|text]
  validate [<dir>]           check one widget folder (or everything) and print problems
  status                     human readable summary
  path | open                create and print / open the user widget folder

The helper never runs widget code; QML is trusted and runs with your user rights.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or (HOME / ".config")).expanduser()
USER_DIR = CONFIG / "edots" / "widgets"
BUNDLED_DIR = Path(__file__).resolve().parent.parent / "widgets" / "library"

BUILTIN_KINDS = ("clock", "weather", "media", "resources", "calendar", "todo", "timer")
ID_RE = re.compile(r"^[a-z0-9][a-z0-9._-]{0,63}$")
KEY_RE = re.compile(r"^[A-Za-z][A-Za-z0-9_]{0,31}$")
MAX_QML_BYTES = 1_500_000
OPTION_TYPES = ("bool", "text", "number", "choice", "color")
MAX_OPTIONS = 24


class ManifestError(Exception):
    pass


def _num(value, fallback, low, high):
    try:
        number = float(value)
    except (TypeError, ValueError):
        return fallback
    if number != number:  # NaN
        return fallback
    return max(low, min(high, number))


def _bool(value, fallback=False):
    if isinstance(value, bool):
        return value
    if isinstance(value, str):
        return value.strip().lower() in ("1", "true", "yes", "on")
    if isinstance(value, (int, float)):
        return bool(value)
    return fallback


def _str(value, fallback=""):
    return value.strip() if isinstance(value, str) else fallback


def _qml_path(folder: Path, qml, label="qml") -> Path:
    if not isinstance(qml, str) or not qml.strip():
        raise ManifestError(f"{label} is required")
    if not qml.endswith(".qml"):
        raise ManifestError(f"{label} must be a .qml file")
    base = folder.resolve()
    target = (base / qml).resolve()
    try:
        target.relative_to(base)
    except ValueError as exc:
        raise ManifestError(f"{label} must stay inside the widget folder") from exc
    if not target.is_file():
        raise ManifestError(f"{label} not found: {qml}")
    size = target.stat().st_size
    if size > MAX_QML_BYTES:
        raise ManifestError(f"{label} is too large ({size} bytes)")
    return target


def _options(raw) -> list[dict]:
    if raw is None:
        return []
    if not isinstance(raw, list):
        raise ManifestError("options must be a list")
    out: list[dict] = []
    seen: set[str] = set()
    for item in raw[:MAX_OPTIONS]:
        if not isinstance(item, dict):
            raise ManifestError("each option must be an object")
        key = item.get("key")
        if not isinstance(key, str) or not KEY_RE.match(key):
            raise ManifestError("option.key must match [A-Za-z][A-Za-z0-9_]* (max 32)")
        if key in seen:
            raise ManifestError(f"duplicate option key: {key}")
        seen.add(key)
        kind = item.get("type", "text")
        if kind not in OPTION_TYPES:
            raise ManifestError(f"option {key}: type must be one of {', '.join(OPTION_TYPES)}")
        opt = {"key": key, "type": kind, "label": _str(item.get("label"), key),
               "desc": _str(item.get("desc"))}
        if kind == "bool":
            opt["default"] = _bool(item.get("default"), False)
        elif kind == "number":
            low = _num(item.get("min"), 0, -1e9, 1e9)
            high = _num(item.get("max"), 100, -1e9, 1e9)
            if high < low:
                low, high = high, low
            opt.update(min=low, max=high, step=_num(item.get("step"), 1, 1e-6, 1e9))
            opt["default"] = _num(item.get("default"), low, low, high)
        elif kind == "choice":
            choices = item.get("options")
            if not isinstance(choices, list) or not choices or not all(isinstance(c, str) for c in choices):
                raise ManifestError(f"option {key}: choice needs a non-empty list of strings in 'options'")
            opt["options"] = choices[:32]
            default = item.get("default")
            opt["default"] = default if default in opt["options"] else opt["options"][0]
        elif kind == "color":
            default = _str(item.get("default"))
            opt["default"] = default if re.match(r"^#[0-9a-fA-F]{6}$", default) else "#888888"
        else:
            opt["default"] = _str(item.get("default"))
            opt["multiline"] = _bool(item.get("multiline"), False)
        out.append(opt)
    return out


def normalize(folder: Path, manifest: dict, source: str, plugin: str = "", prefix: str = "") -> dict:
    """Validate one widget manifest dict (already parsed) and return the shell's view of it."""
    raw_id = manifest.get("id")
    if not isinstance(raw_id, str) or not ID_RE.match(raw_id):
        raise ManifestError("id must match [a-z0-9][a-z0-9._-]* and be at most 64 characters")
    widget_id = f"{prefix}{raw_id}" if prefix else raw_id
    if widget_id in BUILTIN_KINDS:
        raise ManifestError(f"id '{widget_id}' is reserved for a built-in widget")
    if len(widget_id) > 96:
        raise ManifestError("id is too long")

    qml = _qml_path(folder, manifest.get("qml", "Widget.qml"))
    size = manifest.get("size") if isinstance(manifest.get("size"), dict) else {}
    pos = manifest.get("defaultPosition")
    default_pos = None
    if isinstance(pos, list) and len(pos) == 2:
        default_pos = [_num(pos[0], 0.5, 0, 1), _num(pos[1], 0.5, 0, 1)]

    name = _str(manifest.get("name"), raw_id)
    icon = _str(manifest.get("icon"), "widgets")
    return {
        "id": widget_id,
        "name": name or raw_id,
        "description": _str(manifest.get("description")),
        "version": _str(manifest.get("version")),
        "author": _str(manifest.get("author")),
        "icon": icon or "widgets",
        "source": source,
        "plugin": plugin,
        "dir": str(folder.resolve()),
        "qml": str(qml),
        "w": _num(size.get("w"), 1.0, 0.3, 4.0),
        "h": _num(size.get("h"), 1.0, 0.3, 4.0),
        "defaultEnabled": _bool(manifest.get("defaultEnabled"), False),
        "defaultPosition": default_pos,
        "options": _options(manifest.get("options")),
    }


def normalize_list(plugin_dir: Path, raw, plugin_id: str) -> list[dict]:
    """Used by plugins.py: validate the ``widgets`` array of a plugin manifest."""
    if not isinstance(raw, list):
        raise ManifestError("widgets must be a list")
    out = []
    for item in raw[:16]:
        if not isinstance(item, dict):
            raise ManifestError("each widgets entry must be an object")
        out.append(normalize(plugin_dir, item, "plugin", plugin=plugin_id, prefix=f"{plugin_id}."))
    return out


def _read_manifest(folder: Path) -> dict:
    path = folder / "widget.json"
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError as exc:
        raise ManifestError("widget.json is missing") from exc
    except json.JSONDecodeError as exc:
        raise ManifestError(f"widget.json is not valid JSON (line {exc.lineno})") from exc
    if not isinstance(data, dict):
        raise ManifestError("widget.json must contain a JSON object")
    return data


def _scan(root: Path, source: str, seen: set, widgets: list, errors: list) -> None:
    if not root.is_dir():
        return
    for folder in sorted(root.iterdir(), key=lambda p: p.name.lower()):
        if not folder.is_dir() or folder.name.startswith(".") or not (folder / "widget.json").is_file():
            continue
        try:
            item = normalize(folder, _read_manifest(folder), source)
            if item["id"] in seen:
                if source == "library":
                    continue            # a user widget with the same id overrides the bundled one
                raise ManifestError(f"duplicate widget id: {item['id']}")
            seen.add(item["id"])
            widgets.append(item)
        except (ManifestError, OSError) as exc:
            errors.append({"folder": str(folder), "name": folder.name, "source": source, "error": str(exc)})


def discover() -> tuple[list[dict], list[dict]]:
    widgets: list[dict] = []
    errors: list[dict] = []
    seen: set[str] = set()
    _scan(USER_DIR, "user", seen, widgets, errors)
    _scan(BUNDLED_DIR, "library", seen, widgets, errors)
    try:                                # widgets shipped by enabled plugins
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import plugins as plugin_mod   # noqa: WPS433
        found, _ = plugin_mod.discover()
        for plugin in found:
            if not plugin.get("enabled"):
                continue
            for item in plugin.get("widgets") or []:
                if item["id"] in seen:
                    errors.append({"folder": plugin["dir"], "name": plugin["id"], "source": "plugin",
                                   "error": f"duplicate widget id: {item['id']}"})
                    continue
                seen.add(item["id"])
                widgets.append(item)
    except Exception as exc:            # plugin trouble must never hide the other widgets
        errors.append({"folder": "", "name": "plugins", "source": "plugin", "error": str(exc)})
    widgets.sort(key=lambda w: (w["name"].lower(), w["id"]))
    errors.sort(key=lambda e: (e["source"], e["name"].lower()))
    return widgets, errors


# ----------------------------------------------------------------- scaffolding
MANIFEST_TEMPLATE = {
    "id": "",
    "name": "",
    "description": "My Edots desktop widget.",
    "version": "1.0.0",
    "author": "",
    "icon": "widgets",
    "qml": "Widget.qml",
    "size": {"w": 1.2, "h": 1.0},
    "defaultEnabled": True,
    "options": [
        {"key": "title", "type": "text", "label": "Title", "default": ""},
        {"key": "big", "type": "bool", "label": "Big text", "default": False},
    ],
}

QML_BASIC = '''import qs.theme
import qs.widgets.desktop
import QtQuick

// __NAME__ — a Edots desktop widget.
//
// CustomWidget gives you, for free:
//   unit            size of one widget cell in px (already scaled by the user): size things as `unit * 0.1`
//   opts            your widget.json options with the user's values, e.g. opts.title
//   onColor         readable text colour for the widget background
//   accentColor     accent colour that follows the design (Punktum, Material, Nothing, Linear)
//   punktum         true when the Punktum design is active
//   setOpt(k, v)    save a value back into your options (it persists)
// Everything is themed: use Theme.color.*, Theme.type.*, ThemePunktum.* and the Dot* components.
CustomWidget {
    id: root

    Column {
        anchors.fill: parent
        spacing: root.unit * 0.04

        ThemedText {
            width: parent.width
            text: root.opts.title !== "" ? root.opts.title : "__NAME__"
            style: Theme.type.titleSmall
            font.pixelSize: root.unit * 0.09
            color: root.onColor
            elide: Text.ElideRight
        }
        ThemedText {
            width: parent.width
            text: Qt.formatTime(new Date(), "HH:mm")
            style: Theme.type.displaySmall
            font.pixelSize: root.unit * (root.opts.big ? 0.34 : 0.22)
            color: root.accentColor
        }
    }
}
'''

QML_DOTS = '''import qs.theme
import qs.punktum
import qs.widgets.desktop
import QtQuick

// __NAME__ — a dot widget. DotMeter lights dots for a value 0..1; DotField paints a halftone.
CustomWidget {
    id: root

    property real level: 0.5
    NumberAnimation on level { from: 0; to: 1; duration: 6000; loops: Animation.Infinite; running: root.visible }

    Column {
        anchors.centerIn: parent
        spacing: root.unit * 0.08
        DotText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.round(root.level * 100) + "%"
            tone: root.onColor
            font.pixelSize: root.unit * 0.3
        }
        DotMeter {
            anchors.horizontalCenter: parent.horizontalCenter
            value: root.level
            count: 12
            dot: root.unit * 0.05
            color: root.accentColor
        }
    }
}
'''

QML_TEXT = '''import qs.theme
import qs.widgets.desktop
import QtQuick

// __NAME__ — a note. Edit the text in Settings -> Widgets -> __NAME__.
CustomWidget {
    id: root

    ThemedText {
        anchors.fill: parent
        text: root.opts.text !== "" ? root.opts.text : "Write something in Settings -> Widgets"
        style: Theme.type.bodyMedium
        font.pixelSize: root.unit * 0.09
        color: root.onColor
        wrapMode: Text.WordWrap
        elide: Text.ElideRight
    }
}
'''

TEMPLATES = {"basic": QML_BASIC, "dots": QML_DOTS, "text": QML_TEXT}


def command_new(args: list[str]) -> int:
    if not args:
        print("usage: widgets.py new <id> [--name NAME] [--template basic|dots|text]", file=sys.stderr)
        return 2
    widget_id = args[0]
    name = widget_id.replace("-", " ").replace("_", " ").title()
    template = "basic"
    rest = args[1:]
    while rest:
        flag = rest.pop(0)
        if flag == "--name" and rest:
            name = rest.pop(0)
        elif flag == "--template" and rest:
            template = rest.pop(0)
        else:
            print(f"unknown argument: {flag}", file=sys.stderr)
            return 2
    if not ID_RE.match(widget_id):
        print("id must match [a-z0-9][a-z0-9._-]* (max 64 characters)", file=sys.stderr)
        return 2
    if widget_id in BUILTIN_KINDS:
        print(f"'{widget_id}' is reserved for a built-in widget", file=sys.stderr)
        return 2
    if template not in TEMPLATES:
        print("template must be one of: " + ", ".join(TEMPLATES), file=sys.stderr)
        return 2
    folder = USER_DIR / widget_id
    if folder.exists():
        print(f"already exists: {folder}", file=sys.stderr)
        return 1
    folder.mkdir(parents=True)
    manifest = dict(MANIFEST_TEMPLATE)
    manifest.update(id=widget_id, name=name, author=os.environ.get("USER", ""))
    if template == "text":
        manifest["options"] = [{"key": "text", "type": "text", "label": "Text", "default": "", "multiline": True}]
        manifest["size"] = {"w": 1.4, "h": 1.0}
    if template == "dots":
        manifest["options"] = []
        manifest["size"] = {"w": 1.2, "h": 1.0}
    (folder / "widget.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (folder / "Widget.qml").write_text(TEMPLATES[template].replace("__NAME__", name), encoding="utf-8")
    print(folder)
    return 0


def command_list() -> int:
    widgets, errors = discover()
    print(json.dumps({"widgets": widgets, "errors": errors, "userDir": str(USER_DIR),
                      "libraryDir": str(BUNDLED_DIR)}, ensure_ascii=False))
    return 0


def command_validate(args: list[str]) -> int:
    if args:
        folder = Path(args[0]).expanduser()
        try:
            item = normalize(folder, _read_manifest(folder), "user")
        except (ManifestError, OSError) as exc:
            print(f"ERROR {folder}: {exc}")
            return 1
        print(f"OK    {item['id']}  ({len(item['options'])} option(s))")
        return 0
    widgets, errors = discover()
    for item in widgets:
        print(f"OK    {item['id']:<28} {item['source']:<8} {item['dir']}")
    for item in errors:
        print(f"ERROR {item['name']:<28} {item['source']:<8} {item['error']}")
    return 1 if errors else 0


def command_status() -> int:
    widgets, errors = discover()
    print(f"{len(widgets)} widget(s), {len(errors)} problem(s)")
    for item in widgets:
        print(f"  {item['id']:<28} {item['source']:<8} {item['name']}")
    return 0


def command_path(open_folder: bool = False) -> int:
    USER_DIR.mkdir(parents=True, exist_ok=True)
    print(USER_DIR)
    if open_folder:
        try:
            subprocess.Popen(["xdg-open", str(USER_DIR)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError as exc:
            print(f"could not open folder: {exc}", file=sys.stderr)
            return 1
    return 0


def main(argv: list[str]) -> int:
    cmd = argv[1] if len(argv) > 1 else "list"
    args = argv[2:]
    if cmd == "list":
        return command_list()
    if cmd == "new":
        return command_new(args)
    if cmd == "validate":
        return command_validate(args)
    if cmd == "status":
        return command_status()
    if cmd == "path":
        return command_path()
    if cmd == "open":
        return command_path(True)
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
