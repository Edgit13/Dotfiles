#!/usr/bin/env python3
"""Edots config generator.

The bar ships sensible defaults, but a 4 GB laptop and a 32 GB desktop should
not get the same files. This helper reads the hardware profile (the same data
as `edots hardware`), the current display and the user's locale, then writes
the settings the shell actually uses:

  general.json  theme.json  bar.json  clock.json  monitor.json  widgets.json
  lockscreen.json  session.json  capture.json  nightlight.json  updates.json
  dock.json

Generated values are only a starting point: the Settings app keeps working and
every key can be changed by hand. Existing files are never overwritten unless
`--force` is passed; `--update` only adds keys that are missing.

Usage:
  edots config                       show the detected profile and file state
  edots config generate              create missing files (safe default)
  edots config generate --update     add missing keys, keep your values
  edots config generate --force      replace managed files (automatic backup)
  edots config generate --dry-run    show the plan, write nothing
  edots config explain               why each value was chosen
  edots config print                 print the generated JSON (no writes)

  python3 genconfig.py generate --dest /tmp/test --profile low --scale 1.1
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
from copy import deepcopy
from datetime import datetime
from pathlib import Path

SCHEMA_VERSION = 1
MANIFEST = "config-profile.json"

REPO_DIR = Path(__file__).resolve().parents[2]
SCHEMA_CANDIDATES = (
    REPO_DIR / "quickshell" / "bar" / "settings" / "Schema.qml",
    Path.home() / ".config" / "quickshell" / "bar" / "settings" / "Schema.qml",
)

# Files the generator owns. colors.json and current-wallpaper.txt are created
# from the wallpaper, not from hardware, so they are deliberately absent.
MANAGED_FILES = (
    "apps.json",
    "general.json",
    "theme.json",
    "bar.json",
    "clock.json",
    "monitor.json",
    "widgets.json",
    "lockscreen.json",
    "session.json",
    "capture.json",
    "nightlight.json",
    "updates.json",
    "dock.json",
)

TIERS = ("low", "mid", "high")


# ───────────────────────────── small utils ─────────────────────────────


def config_home() -> Path:
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")


def state_home() -> Path:
    return Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local" / "state")


def default_config_dir() -> Path:
    return config_home() / "quickshell" / "config"


def default_state_dir() -> Path:
    return state_home() / "edots"


def clamp(low, high, value):
    return max(low, min(high, value))


def step(value, size=0.05):
    return round(round(value / size) * size, 4)


def run(cmd, timeout=5):
    try:
        result = subprocess.run(
            cmd, capture_output=True, text=True, timeout=timeout, check=False
        )
        return result.stdout or ""
    except (OSError, subprocess.SubprocessError):
        return ""


def read_text(path):
    try:
        return Path(path).read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


def write_json(path: Path, data) -> None:
    """Atomic write: a QML FileView never sees a half-written document."""
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    fd, tmp = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(tmp, 0o644)
        os.replace(tmp, path)
    finally:
        try:
            os.unlink(tmp)
        except OSError:
            pass


# ─────────────────────── Schema.qml → Python defaults ───────────────────────


def schema_path() -> Path:
    for candidate in SCHEMA_CANDIDATES:
        if candidate.is_file():
            return candidate
    raise FileNotFoundError(
        "Schema.qml not found; looked in: " + ", ".join(str(p) for p in SCHEMA_CANDIDATES)
    )


def _brace_delta(line: str) -> int:
    """Count { } outside strings and // comments."""
    depth = 0
    in_string = False
    escaped = False
    i = 0
    while i < len(line):
        char = line[i]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
        else:
            if char == '"':
                in_string = True
            elif char == "{":
                depth += 1
            elif char == "}":
                depth -= 1
            elif char == "/" and i + 1 < len(line) and line[i + 1] == "/":
                break
        i += 1
    return depth


def _block_end(lines, start: int) -> int:
    depth = 0
    for index in range(start, len(lines)):
        depth += _brace_delta(lines[index])
        if depth <= 0 and index >= start:
            return index
    return len(lines) - 1


def _read_value(text: str, pos: int):
    """Read one JS/JSON literal, returns (raw, end_position)."""
    while pos < len(text) and text[pos].isspace():
        pos += 1
    start = pos
    if pos >= len(text):
        return "", pos
    char = text[pos]
    if char == '"':
        pos += 1
        while pos < len(text):
            if text[pos] == "\\":
                pos += 2
                continue
            if text[pos] == '"':
                pos += 1
                break
            pos += 1
        return text[start:pos], pos
    if char in "[{":
        depth = 0
        in_string = False
        escaped = False
        while pos < len(text):
            current = text[pos]
            if in_string:
                if escaped:
                    escaped = False
                elif current == "\\":
                    escaped = True
                elif current == '"':
                    in_string = False
            else:
                if current == '"':
                    in_string = True
                elif current in "[{":
                    depth += 1
                elif current in "]}":
                    depth -= 1
                    if depth == 0:
                        pos += 1
                        return text[start:pos], pos
            pos += 1
        return text[start:pos], pos
    while pos < len(text) and text[pos] not in ",}\n":
        pos += 1
    return text[start:pos].strip(), pos


def _set_path(target: dict, path: str, value) -> None:
    parts = path.split(".")
    current = target
    for part in parts[:-1]:
        if not isinstance(current.get(part), dict):
            current[part] = {}
        current = current[part]
    current[parts[-1]] = value


def _parse_field(block: str) -> dict:
    field = {"type": "", "path": "", "default": None, "has_default": False}
    type_match = re.search(r'\btype\s*:\s*"([^"]*)"', block)
    if type_match:
        field["type"] = type_match.group(1)
    path_match = re.search(r'\bpath\s*:\s*"([^"]*)"', block)
    if path_match:
        field["path"] = path_match.group(1)
    default_match = re.search(r"\bdefault\s*:\s*", block)
    if default_match:
        raw, _ = _read_value(block, default_match.end())
        try:
            field["default"] = json.loads(raw)
            field["has_default"] = True
        except (json.JSONDecodeError, TypeError):
            pass
    return field


def load_schema(path: Path | None = None):
    """Return ({file: defaults}, [field metadata]) parsed from Schema.qml.

    Parsing the real schema instead of maintaining a second copy means a new
    Settings key automatically appears in generated configs. The unit tests
    keep the parser honest.
    """
    path = path or schema_path()
    lines = path.read_text(encoding="utf-8").splitlines()
    defaults: dict[str, dict] = {}
    fields = []
    index = 0

    while index < len(lines):
        start = re.match(r"^ {8}([A-Za-z_][A-Za-z0-9_]*)\s*:\s*\{", lines[index])
        if not start:
            index += 1
            continue
        category = start.group(1)
        end = _block_end(lines, index)
        block = "\n".join(lines[index : end + 1])
        file_match = re.search(r'\bfile\s*:\s*"([^"]+)"', block)
        if not file_match:
            index = end + 1
            continue
        filename = file_match.group(1)
        defaults.setdefault(filename, {})

        inner = index + 1
        while inner < end:
            field_start = re.match(
                r"^ {16}([A-Za-z_][A-Za-z0-9_]*)\s*:\s*\{", lines[inner]
            )
            if not field_start:
                inner += 1
                continue
            field_end = _block_end(lines, inner)
            field_block = "\n".join(lines[inner : field_end + 1])
            name = field_start.group(1)
            meta = _parse_field(field_block)
            target = meta["path"] or name
            if meta["has_default"]:
                _set_path(defaults[filename], target, deepcopy(meta["default"]))
            fields.append(
                {
                    "category": category,
                    "name": name,
                    "file": filename,
                    "path": target,
                    "type": meta["type"],
                    "default": meta["default"],
                    "hasDefault": meta["has_default"],
                }
            )
            inner = field_end + 1
        index = end + 1

    if not defaults:
        raise ValueError(f"could not parse any settings from {path}")
    return defaults, fields


# ───────────────────────────── detection ─────────────────────────────


def fallback_hardware(error=None):
    """Small profile so the installer still works if hardware.py cannot run."""
    threads = os.cpu_count() or 1
    ram_mb = 0
    for line in read_text("/proc/meminfo").splitlines():
        if line.startswith("MemTotal:"):
            digits = re.search(r"\d+", line)
            if digits:
                ram_mb = int(digits.group()) // 1024
    laptop = bool(list(Path("/sys/class/power_supply").glob("BAT*")))
    tier = "low" if ram_mb < 6144 or threads < 4 else (
        "high" if ram_mb >= 15000 and threads >= 8 else "mid"
    )
    return {
        "schema": 2,
        "generated": datetime.now().astimezone().isoformat(timespec="seconds"),
        "os": {"distro": "Linux", "kernel": os.uname().release, "arch": os.uname().machine},
        "cpu": {"vendor": "", "model": "", "cores": threads, "threads": threads, "avx2": True},
        "memory": {"total_mb": ram_mb, "swap_mb": 0},
        "gpu": {"names": "", "vendors": [], "vram_mb": 0},
        "disk": {"kind": "unknown", "free_gb": 0, "total_gb": 0},
        "machine": {"laptop": laptop, "uefi": Path("/sys/firmware/efi").is_dir(), "virtual": False, "vm_kind": ""},
        "tuning": {"microcode": "", "build_jobs": 1},
        "profile": {
            "tier": tier,
            "effects": "minimal" if tier == "low" else ("full" if tier == "high" else "balanced"),
            "llm": {"model": "", "size": "", "budget_mb": 0, "accel": "cpu"},
        },
        "error": str(error) if error else "",
    }


def detect_hardware():
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import hardware  # noqa: PLC0415 — local sibling module
        return hardware.hardware()
    except Exception as exc:  # pragma: no cover — only on broken installs
        return fallback_hardware(exc)


def _parse_wlr_text(text: str):
    outputs = []
    current = None
    mode = None
    for raw in text.splitlines():
        line = raw.rstrip()
        head = re.match(r"^(\S+)\s+\"", line)
        if head:
            if current:
                outputs.append(current)
            current = {"name": head.group(1), "modes": [], "enabled": False}
            mode = None
            continue
        if not current:
            continue
        if "Enabled: yes" in line:
            current["enabled"] = True
        size = re.search(r"Physical size:\s*(\d+)x(\d+) mm", line)
        if size:
            current["physical_size"] = {
                "width": int(size.group(1)),
                "height": int(size.group(2)),
            }
        scale = re.search(r"Scale:\s*([\d.]+)", line)
        if scale:
            current["scale"] = float(scale.group(1))
        if "Modes:" in line:
            mode = "modes"
            continue
        found = re.search(
            r"^\s+(\d+)x(\d+) px,\s*([\d.]+) Hz(?:\s*\(([^)]*)\))?", line
        )
        if found and mode == "modes":
            flags = found.group(4) or ""
            current["modes"].append(
                {
                    "width": int(found.group(1)),
                    "height": int(found.group(2)),
                    "refresh": float(found.group(3)),
                    "current": "current" in flags,
                    "preferred": "preferred" in flags,
                }
            )
    if current:
        outputs.append(current)
    return outputs


def detect_display():
    raw = run(["wlr-randr", "--json"])
    outputs = []
    if raw.strip():
        try:
            outputs = json.loads(raw)
        except json.JSONDecodeError:
            outputs = _parse_wlr_text(raw)
    else:
        text = run(["wlr-randr"])
        if text.strip():
            outputs = _parse_wlr_text(text)

    enabled = [o for o in outputs if o.get("enabled", True)]
    if not enabled:
        return fallback_display("no Wayland output detected")

    def area(output):
        mode = _current_mode(output)
        scale = float(output.get("scale") or 1.0)
        return (mode.get("width", 0) / scale) * (mode.get("height", 0) / scale)

    internal = [
        o for o in enabled
        if re.match(r"^(eDP|LVDS|DSI|edp)", str(o.get("name", "")))
    ]
    primary = internal[0] if internal else max(enabled, key=area)
    mode = _current_mode(primary)
    scale = float(primary.get("scale") or 1.0) or 1.0
    width = int(mode.get("width") or 0)
    height = int(mode.get("height") or 0)
    if width <= 0 or height <= 0:
        return fallback_display("output has no current mode")
    logical_width = width / scale
    logical_height = height / scale

    physical = primary.get("physical_size") or {}
    physical_width = int(physical.get("width") or 0)
    physical_height = int(physical.get("height") or 0)
    ppi = logical_ppi = None
    diagonal_inches = 0.0
    if physical_width > 0 and physical_height > 0:
        diagonal_inches = math.hypot(physical_width, physical_height) / 25.4
        if diagonal_inches > 0:
            ppi = math.hypot(width, height) / diagonal_inches
            logical_ppi = math.hypot(logical_width, logical_height) / diagonal_inches

    return {
        "primary": str(primary.get("name") or ""),
        "description": str(primary.get("description") or ""),
        "count": len(enabled),
        "outputs": [str(o.get("name") or "") for o in enabled],
        "enabled": True,
        "width": width,
        "height": height,
        "refresh": float(mode.get("refresh") or 0.0),
        "scale": scale,
        "logical_width": int(round(logical_width)),
        "logical_height": int(round(logical_height)),
        "physical_width_mm": physical_width,
        "physical_height_mm": physical_height,
        "diagonal_inches": round(diagonal_inches, 2),
        "ppi": round(ppi, 1) if ppi else None,
        "logical_ppi": round(logical_ppi, 1) if logical_ppi else None,
        "portrait": logical_height > logical_width,
        "source": "wlr-randr",
    }


def _current_mode(output):
    modes = output.get("modes") or []
    for mode in modes:
        if mode.get("current"):
            return mode
    for mode in modes:
        if mode.get("preferred"):
            return mode
    return modes[0] if modes else {}


def fallback_display(reason=""):
    return {
        "primary": "",
        "description": "",
        "count": 0,
        "outputs": [],
        "enabled": False,
        "width": 1920,
        "height": 1080,
        "refresh": 60.0,
        "scale": 1.0,
        "logical_width": 1920,
        "logical_height": 1080,
        "physical_width_mm": 0,
        "physical_height_mm": 0,
        "diagonal_inches": 0.0,
        "ppi": None,
        "logical_ppi": None,
        "portrait": False,
        "source": reason or "fallback",
    }


def detect_locale():
    env = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or ""
    code = env.split(".", 1)[0].split("@", 1)[0].lower()
    language = "uk" if code.startswith("uk") else "en"
    country = code.split("_", 1)[1] if "_" in code else ""

    values = {}
    if shutil.which("locale"):
        for line in run(["locale", "-k", "LC_TIME"], timeout=2).splitlines():
            key, sep, value = line.partition("=")
            if sep:
                values[key.strip()] = value.strip().strip('"')

    t_fmt = values.get("t_fmt", "")
    t_fmt_ampm = values.get("t_fmt_ampm", "")
    if t_fmt or t_fmt_ampm:
        hour12 = bool(t_fmt_ampm) or "%r" in t_fmt or "%I" in t_fmt
    else:
        hour12 = country in {"us", "ca", "au", "nz", "ph", "in"}

    if language == "uk":
        date_format = "d MMMM"
        full_date_format = "EEEE, d MMMM"
    elif hour12:
        date_format = "MMMM d"
        full_date_format = "EEEE, MMMM d"
    else:
        date_format = "d MMMM"
        full_date_format = "EEEE, d MMMM"

    return {
        "locale": env or "C",
        "language": language,
        "country": country,
        "hour12": hour12,
        "dateFormat": date_format,
        "fullDateFormat": full_date_format,
        "source": "locale -k LC_TIME" if values else "environment",
    }


TERMINALS = ("ghostty", "kitty", "alacritty", "foot", "wezterm", "konsole",
             "gnome-terminal", "xfce4-terminal", "xterm")
FILE_MANAGERS = ("nautilus", "dolphin", "thunar", "nemo", "pcmanfm", "caja")
BROWSERS = ("firefox", "chromium", "google-chrome-stable", "google-chrome",
            "brave", "brave-browser", "vivaldi", "epiphany")


def _first_installed(candidates):
    for name in candidates:
        if shutil.which(name):
            return name
    return ""


def detect_apps():
    terminal = _first_installed(TERMINALS)
    file_manager = _first_installed(FILE_MANAGERS)
    browser = _first_installed(BROWSERS)

    candidates = [browser, terminal, file_manager, "code", "codium", "spotify",
                  "discord", "steam", "obs", "gimp"]
    pinned = []
    for name in candidates:
        if name and name not in pinned and shutil.which(name):
            pinned.append(name)
    return {
        "terminal": terminal,
        "fileManager": file_manager,
        "browser": browser,
        "pinned": pinned[:6],
    }


def detect_features(gpu):
    bluetooth = bool(list(Path("/sys/class/bluetooth").glob("hci*")))
    if not bluetooth and shutil.which("rfkill"):
        bluetooth = "bluetooth" in run(["rfkill", "list"]).lower()
    sensors = bool(list(Path("/sys/class/hwmon").glob("hwmon*/temp*_input")))
    if not sensors:
        sensors = bool(list(Path("/sys/class/thermal").glob("thermal_zone*")))

    vaapi = False
    render_nodes = list(Path("/dev/dri").glob("renderD*"))
    vendors = set(gpu.get("vendors") or [])
    if render_nodes and vendors & {"intel", "amd"} and shutil.which("ffmpeg"):
        encoders = run(["ffmpeg", "-hide_banner", "-encoders"], timeout=4)
        vaapi = "h264_vaapi" in encoders

    return {
        "bluetooth": bluetooth,
        "sensors": sensors,
        "vaapi": vaapi,
        "renderNodes": [str(p) for p in render_nodes],
        "powerProfiles": bool(shutil.which("powerprofilesctl")),
        "mangoHud": bool(shutil.which("mangohud") or shutil.which("mangohudctl")),
    }


# ──────────────────────── hardware → settings ────────────────────────


def _ui_scale(display, explicit=None):
    if explicit:
        return step(clamp(0.75, 1.5, float(explicit)), 0.05)
    logical_ppi = display.get("logical_ppi")
    if logical_ppi:
        value = math.sqrt(float(logical_ppi) / 120.0)
        return step(clamp(0.85, 1.25, value), 0.05)
    width = display.get("logical_width") or 1920
    if width < 1500:
        return 0.90
    if width < 2200:
        return 0.95
    if width < 3000:
        return 1.00
    return 1.10


def _effective_tier(hw, requested=None):
    tier = requested if requested in TIERS else hw.get("profile", {}).get("tier", "mid")
    if tier not in TIERS:
        tier = "mid"
    machine = hw.get("machine") or {}
    if machine.get("virtual") and tier == "high":
        tier = "mid"
    if not (hw.get("gpu") or {}).get("vendors") and tier == "high":
        tier = "mid"
    return tier


def _effects(hw, tier):
    effects = hw.get("profile", {}).get("effects") or "balanced"
    if effects not in {"minimal", "balanced", "full"}:
        effects = "balanced"
    if tier == "low":
        effects = "minimal"
    elif tier == "mid" and effects == "full":
        effects = "balanced"
    if (hw.get("machine") or {}).get("virtual"):
        effects = "minimal" if effects == "minimal" else "balanced"
    return effects


def build_configs(hw=None, display=None, loc=None, apps=None, features=None,
                  profile=None, scale=None):
    """Return (configs, context). Pure: no filesystem writes, no commands."""
    hw = detect_hardware() if hw is None else hw
    display = detect_display() if display is None else display
    loc = detect_locale() if loc is None else loc
    apps = detect_apps() if apps is None else apps
    features = detect_features(hw.get("gpu") or {}) if features is None else features

    schema, _fields = load_schema()
    cfg = deepcopy(schema)
    cfg.pop("colors.json", None)
    cfg.setdefault("dock.json", {})

    reasons = []

    def setp(filename, path, value, why=""):
        _set_path(cfg.setdefault(filename, {}), path, value)
        if why:
            reasons.append({"file": filename, "key": path, "value": value, "why": why})

    tier = _effective_tier(hw, profile)
    effects = _effects(hw, tier)
    low = tier == "low"
    high = tier == "high"

    cpu = hw.get("cpu") or {}
    memory = hw.get("memory") or {}
    gpu = hw.get("gpu") or {}
    machine = hw.get("machine") or {}
    ram_mb = int(memory.get("total_mb") or 0)
    ram_gb = round(ram_mb / 1024, 1) if ram_mb else 0
    threads = int(cpu.get("threads") or os.cpu_count() or 1)
    cores = int(cpu.get("cores") or threads)
    laptop = bool(machine.get("laptop"))
    virtual = bool(machine.get("virtual"))
    vendors = list(gpu.get("vendors") or [])
    vram = int(gpu.get("vram_mb") or 0)
    bt = bool(features.get("bluetooth"))
    sensors = bool(features.get("sensors"))
    vaapi = bool(features.get("vaapi"))
    power_profiles = bool(features.get("powerProfiles"))
    mangohud = bool(features.get("mangoHud"))

    logical_width = int(display.get("logical_width") or 1920)
    logical_height = int(display.get("logical_height") or 1080)
    primary = display.get("primary") or ""
    portrait = bool(display.get("portrait"))
    ui = _ui_scale(display, scale)

    hw_words = f"{ram_gb:g} GB RAM, {threads} threads"
    if gpu.get("names"):
        hw_words += f", {gpu['names']}"
    if laptop:
        hw_words += ", laptop"
    if virtual:
        hw_words += ", virtual machine"

    # ── theme ──────────────────────────────────────────────────────────
    setp("theme.json", "mode", "dark", "Edots identity is dark until the user picks a mode")
    setp("theme.json", "design", "material", "default Edots design")
    setp("theme.json", "transition", "dots", "default design transition")
    setp("theme.json", "dynamicColor", True, "palette follows the wallpaper")
    setp("theme.json", "gtkReload", "notify", "avoid restarting GTK apps after a colour change")
    setp("theme.json", "cornerStyle",
         "expressive" if high else ("rounded" if not low else "material"),
         f"profile {tier}: {'full' if high else tier} shape language")
    setp("theme.json", "uiScale", ui,
         f"{display.get('width')}×{display.get('height')} at scale {display.get('scale')} "
         f"→ {display.get('logical_ppi') or 'unknown'} logical PPI")
    setp("theme.json", "animations", True, "animations stay on; reduce motion handles slow machines")
    setp("theme.json", "expressiveMotion", not low, f"profile {tier}")
    setp("theme.json", "reduceMotion", low, "low profile: fewer moving parts")
    setp("theme.json", "shadows", not low, f"profile {tier}: shadows {'on' if not low else 'off'}")
    setp("theme.json", "animationSpeed", 1.35 if low else 1.0,
         "low profile runs transitions faster" if low else "normal motion speed")

    # ── general / locale ───────────────────────────────────────────────
    setp("general.json", "language", loc.get("language", "en"),
         f"locale {loc.get('locale')}")
    setp("general.json", "userName", "", "empty = the system account name")
    setp("general.json", "autoStart", False, "do not surprise the user at login")
    setp("general.json", "notifEnabled", True, "desktop notifications on")
    setp("general.json", "weatherCity", "", "auto-detect by IP; no location is guessed")
    setp("general.json", "terminalCommand",
         apps.get("terminal") or "ghostty", "first installed terminal")
    setp("general.json", "fileManager",
         apps.get("fileManager") or "nautilus", "first installed file manager")
    setp("general.json", "browser",
         apps.get("browser") or "firefox", "first installed browser")

    # ── bar ────────────────────────────────────────────────────────────
    style = "pill" if (laptop or virtual or logical_width < 1800) else "full"
    setp("bar.json", "style", style,
         ("laptop/compact screen → pill" if style == "pill"
          else f"{logical_width} px logical width → full strip"))
    setp("bar.json", "position", "left" if portrait else "top",
         "portrait display → vertical bar" if portrait else "landscape display → top bar")
    setp("bar.json", "mode", "expanded" if logical_height >= 1200 else "compact",
         f"{logical_height} px logical height")
    setp("bar.json", "elevation", 0 if low else 1, f"profile {tier}")
    setp("bar.json", "openMode", "morph", "Edots surface behaviour")
    setp("bar.json", "mainMonitor", primary,
         f"primary output {primary or 'auto'}")
    setp("bar.json", "pillHover", True, "hover expands the pill")
    setp("bar.json", "pillEdgeGap", 8, "default island gap")
    setp("bar.json", "pillCloseOnEscape", True, "Escape closes surfaces")
    setp("bar.json", "live", True, "live capsule")
    setp("bar.json", "scale", ui,
         f"starts at the display-derived scale ({ui:g}×); change it independently in Settings → Bar")
    setp("bar.json", "perMonitor", {}, "one layout for every output")
    setp("bar.json", "trayHidden", [], "start with the whole tray visible")

    notif_width = int(clamp(320, 480, round(logical_width * 0.24)))
    setp("bar.json", "notif.width", notif_width,
         f"24% of {logical_width} px logical width")
    setp("bar.json", "notif.centerWidth",
         int(clamp(380, 560, notif_width + 80)), "notification centre a little wider than popups")
    setp("bar.json", "notif.margin", 16, "default edge distance")
    setp("bar.json", "notif.iconSize", 48 if high else (36 if low else 40), f"profile {tier}")
    setp("bar.json", "notif.density", "spacious" if high else ("compact" if low else "normal"),
         f"profile {tier}")
    setp("bar.json", "notif.maxVisible", 3 if low else (5 if high else 4), f"profile {tier}")
    setp("bar.json", "notif.timeout", 6, "normal timeout")
    setp("bar.json", "notif.timeoutLow", 4, "low-priority timeout")
    setp("bar.json", "notif.history", 60, "keep a useful history")
    setp("bar.json", "notif.snooze", 15, "snooze for 15 minutes")
    setp("bar.json", "notif.group", True, "group notifications by app")
    setp("bar.json", "notif.actions", True, "show inline actions")
    setp("bar.json", "notif.accent", True, "urgency accent")
    setp("bar.json", "notif.dnd", False, "do not disturb off")
    setp("bar.json", "notif.toasts", True, "popups on")
    setp("bar.json", "notif.bar", True, "notifications in the bar")
    setp("bar.json", "notif.muted", [], "nothing muted")
    setp("bar.json", "notif.blocked", [], "nothing blocked")
    setp("bar.json", "notif.priority", [], "no priority overrides")

    setp("bar.json", "osd.enabled", True, "volume and brightness feedback")
    setp("bar.json", "osd.volume", True, "volume OSD")
    setp("bar.json", "osd.brightness", True, "brightness OSD")
    setp("bar.json", "osd.position", "bottom", "opposite the top bar")
    setp("bar.json", "osd.margin",
         int(clamp(24, 160, round(logical_height * 0.08))), "8% of the screen height")
    setp("bar.json", "osd.size", 0.95 if low else 1.0, f"profile {tier}")
    setp("bar.json", "osd.duration", 2.0, "long enough to read")

    setp("bar.json", "modules.battery", laptop,
         "battery present" if laptop else "no battery")
    setp("bar.json", "modules.bluetooth", bt,
         "Bluetooth controller present" if bt else "no Bluetooth controller")
    setp("bar.json", "modules.resources", not low,
         "CPU/GPU resources module" if not low else "low profile hides live resource graphs")
    setp("bar.json", "modules.nightlight", True, "night light is always wired")
    setp("bar.json", "modules.privacy", True, "camera/microphone indicator")
    setp("bar.json", "modules.tray", True, "tray icons")
    setp("bar.json", "modules.window", not low, f"profile {tier}")
    setp("bar.json", "modules.order",
         [m for m in (schema["bar.json"].get("modules", {}).get("order") or [])
          if not (m == "battery" and not laptop) and not (m == "bluetooth" and not bt)],
         "drop modules this machine cannot use")

    setp("bar.json", "layout.active", "dwindle", "default Mango layout")
    setp("bar.json", "layout.cycle", "dwindle,scroller,grid,monocle", "layouts available on Super+Tab")

    setp("bar.json", "gamemode.effects", True, "game mode stops compositor effects")
    setp("bar.json", "gamemode.tearing", True, "allow tearing in fullscreen games")
    setp("bar.json", "gamemode.power", power_profiles,
         "power-profiles-daemon present" if power_profiles else "no power-profiles-daemon")
    setp("bar.json", "gamemode.idle", True, "pause idle lock while gaming")
    setp("bar.json", "gamemode.dnd", True, "do not disturb while gaming")
    setp("bar.json", "gamemode.motion", True, "stop shell animations while gaming")
    setp("bar.json", "gamemode.notify", True, "notify when game mode toggles")
    setp("bar.json", "gamemode.flatBar", True, "flat bar while gaming")
    setp("bar.json", "gamemode.overlay", True, "performance overlay")
    setp("bar.json", "gamemode.overlayFps", True, "FPS in the overlay")
    setp("bar.json", "gamemode.overlayCpu", True, "CPU load in the overlay")
    setp("bar.json", "gamemode.overlayGpu", bool(vendors),
         "GPU detected" if vendors else "no GPU detected")
    setp("bar.json", "gamemode.overlayTemps", sensors,
         "temperature sensors present" if sensors else "no temperature sensors")
    setp("bar.json", "gamemode.overlayPos", "top-left", "away from the bar")
    setp("bar.json", "gamemode.overlayScale", 0.9 if low else 1.0, f"profile {tier}")
    setp("bar.json", "gamemode.overlayOpacity", 0.85, "readable over games")
    setp("bar.json", "gamemode.fpsSource", "mangohud" if mangohud else "auto",
         "MangoHud logging detected" if mangohud else "fall back to the display refresh rate")
    setp("bar.json", "gamemode.mangohudDir", "/tmp/MangoHud", "MangoHud default log folder")

    setp("bar.json", "record.audio", "system", "record system sound by default")
    setp("bar.json", "record.fps", 60 if high and bool(vendors) else 30, f"profile {tier}")
    setp("bar.json", "record.encoder", "vaapi" if vaapi else "software",
         "VA-API encoder available" if vaapi else "no VA-API encoder; use software")
    setp("bar.json", "record.dir", "~/Videos/Recordings", "XDG-friendly default")
    setp("bar.json", "record.notify", True, "tell the user where the recording went")

    # ── clock ──────────────────────────────────────────────────────────
    setp("clock.json", "hour12", bool(loc.get("hour12")), f"locale {loc.get('locale')}")
    setp("clock.json", "showSeconds", False, "seconds are noise and cost redraws")
    setp("clock.json", "dateFormat", loc.get("dateFormat", "d MMMM"), f"locale {loc.get('locale')}")
    setp("clock.json", "fullDateFormat", loc.get("fullDateFormat", "EEEE, d MMMM"),
         f"locale {loc.get('locale')}")
    setp("clock.json", "utcOffsetMinutes", None, "follow the system time zone")
    setp("clock.json", "zoneLabel", "", "use the system zone label")

    # ── lockscreen ─────────────────────────────────────────────────────
    setp("lockscreen.json", "enabled", True, "Edots lock screen")
    setp("lockscreen.json", "layout", "center", "centered clock and unlock block")
    setp("lockscreen.json", "clockStyle", "split", "default lock clock")
    setp("lockscreen.json", "clockWeight", 300, "light weight keeps the clock crisp")
    setp("lockscreen.json", "clockSize",
         int(clamp(96, 220, round(logical_height * 0.12))), "12% of the screen height")
    setp("lockscreen.json", "clock24h", not bool(loc.get("hour12")), f"locale {loc.get('locale')}")
    setp("lockscreen.json", "showSeconds", False, "no seconds on the lock screen")
    setp("lockscreen.json", "showDate", True, "date under the clock")
    setp("lockscreen.json", "greeting", True, "greeting line")
    setp("lockscreen.json", "showUser", True, "show the account name")
    setp("lockscreen.json", "weatherWidget", False, "no guessed location")
    setp("lockscreen.json", "mediaWidget", False, "keep the lock screen quiet")
    setp("lockscreen.json", "notifMode", "count", "count only; no notification text on the lock screen")
    setp("lockscreen.json", "notifContent", False, "privacy: hide notification text")
    setp("lockscreen.json", "notifMax", 3, "compact notification stack")
    setp("lockscreen.json", "fillMode", "fill", "fill the screen with the wallpaper")
    setp("lockscreen.json", "blurStrength", 0.25 if low else (0.45 if high else 0.35), f"profile {tier}")
    setp("lockscreen.json", "blurRadius", 24 if low else (40 if high else 32), f"profile {tier}")
    setp("lockscreen.json", "scrimOpacity", 0.55, "readable text over any wallpaper")
    setp("lockscreen.json", "kenBurns", not low, f"profile {tier}")
    setp("lockscreen.json", "parallax", not low and not virtual, f"profile {tier}")
    setp("lockscreen.json", "floatingShapes", high, f"profile {tier}")
    setp("lockscreen.json", "successFlash", True, "feedback after a correct password")
    setp("lockscreen.json", "passwordStyle", "shapes", "Edots default")
    setp("lockscreen.json", "faceUnlock", False, "requires explicit `edots faceid enroll`")
    setp("lockscreen.json", "powerButtons", True, "power actions on the lock screen")
    setp("lockscreen.json", "devMode", False, "developer hotkeys off on shared machines")
    setp("lockscreen.json", "devScreenshot", True, "Print Screen screenshot")
    setp("lockscreen.json", "devImportMango", True, "reuse Mango binds")
    setp("lockscreen.json", "widgets", {}, "no extra lock widgets")
    setp("lockscreen.json", "widgetsNothing", {}, "no extra Nothing widgets")

    # ── session ────────────────────────────────────────────────────────
    setp("session.json", "idleEnabled", True, "idle lock and display-off")
    setp("session.json", "lockMinutes", 5 if laptop else 10,
         "laptop locks sooner" if laptop else "desktop lock timeout")
    setp("session.json", "screenOffMinutes", 10 if laptop else 15,
         "laptop turns the panel off sooner" if laptop else "desktop display timeout")
    setp("session.json", "suspendMinutes", 20 if laptop else 0,
         "laptop suspends after 20 min" if laptop else "desktop never suspends automatically")
    setp("session.json", "lockOnSuspend", True, "always lock before suspending")

    # ── night light ────────────────────────────────────────────────────
    setp("nightlight.json", "enabled", True, "warm the screen after sunset")
    setp("nightlight.json", "mode", "schedule", "follow a daily schedule")
    setp("nightlight.json", "temp", 4000, "manual fallback")
    setp("nightlight.json", "dayTemp", 6500, "neutral daylight")
    setp("nightlight.json", "nightTemp", 3800 if laptop else 4000,
         "laptop panel warms a little more" if laptop else "desktop night temperature")
    setp("nightlight.json", "sunset", "19:00", "evening start")
    setp("nightlight.json", "sunrise", "07:00", "morning stop")

    # ── monitor ────────────────────────────────────────────────────────
    setp("monitor.json", "enabled", True, "watch runaway processes")
    setp("monitor.json", "scope", "shell", "protect the shell without policing every app")
    setp("monitor.json", "interval", 2 if low else 3, f"profile {tier}")
    setp("monitor.json", "cpuLimit", 80 if low else (110 if high else 90), f"profile {tier}")
    setp("monitor.json", "memLimit", 0, "do not kill user processes by default")
    setp("monitor.json", "sustain", 15, "ignore short spikes")
    setp("monitor.json", "shellCpuLimit", 20 if low else (30 if high else 25), f"profile {tier}")
    setp("monitor.json", "shellMemLimit", 512 if 0 < ram_mb < 8192 else 0,
         "guard the shell on a small machine" if 0 < ram_mb < 8192 else "enough RAM; no shell cap")
    setp("monitor.json", "overrides", "", "no per-process rules")
    setp("monitor.json", "notify", True, "tell the user before acting")
    setp("monitor.json", "cooldown", 180, "avoid notification spam")
    setp("monitor.json", "action", "ask", "never freeze silently")
    setp("monitor.json", "freezeSeconds", 30, "short automatic resume")
    setp("monitor.json", "protectSystem", True, "never freeze system services")
    setp("monitor.json", "whitelist",
         "Main, java, steam, qemu-system-x86, wf-recorder, mangohud",
         "common games and recorders")
    setp("monitor.json", "pauseInGame", True, "do not disturb game mode")
    setp("monitor.json", "reliefEnabled", True, "offer to cut shell load")
    setp("monitor.json", "reliefAsk", True, "ask before relief")
    setp("monitor.json", "reliefMinutes", 10, "relief duration")
    setp("monitor.json", "reliefMotion", True, "relief disables animations")
    setp("monitor.json", "reliefEffects", True, "relief disables blur and shadows")
    setp("monitor.json", "reliefHide", True, "relief hides the heaviest widgets")

    # ── widgets ────────────────────────────────────────────────────────
    widgets_on = (not laptop) and (not virtual) and (not low) and logical_width >= 1920
    setp("widgets.json", "enabled", widgets_on,
         "desktop with room for widgets" if widgets_on
         else ("laptop" if laptop else "small screen" if logical_width < 1920 else f"profile {tier}"))
    setp("widgets.json", "monitor", "", "every monitor")
    setp("widgets.json", "anchor", "top-right", "out of the way")
    setp("widgets.json", "arrange", "row", "horizontal row")
    setp("widgets.json", "margin", 64 if logical_width >= 2560 else (32 if logical_width < 1600 else 48),
         f"{logical_width} px logical width")
    setp("widgets.json", "spacing", 16, "default gap")
    setp("widgets.json", "scale", 0.9 if logical_width < 1600 else 1.0, f"{logical_width} px logical width")
    setp("widgets.json", "opacity", 1.0, "fully opaque widgets")
    setp("widgets.json", "colorStyle", "mixed", "one accent per widget")
    setp("widgets.json", "clockEnabled", True, "clock widget")
    setp("widgets.json", "clockStyle", "digital", "digital clock")
    setp("widgets.json", "weatherEnabled", True, "weather widget")
    setp("widgets.json", "mediaEnabled", True, "media widget")
    setp("widgets.json", "mediaHideIdle", True, "hide the media widget while idle")
    setp("widgets.json", "resourcesEnabled", not low, "resource widget" if not low else "low profile")
    setp("widgets.json", "bgStyle", "filled", "Material filled surface")
    setp("widgets.json", "bgOpacity", 1.0, "solid background")
    setp("widgets.json", "preset", "custom", "no preset applied automatically")
    setp("widgets.json", "edit", False, "edit mode off")

    # ── capture / updates ──────────────────────────────────────────────
    setp("capture.json", "ocrLang", "auto", "detect OCR language automatically")
    setp("capture.json", "ocrSingleLine", False, "keep paragraphs")
    setp("capture.json", "ocrRaw", False, "re-flow paragraphs")
    setp("capture.json", "ocrNotify", True, "notify after OCR")
    setp("capture.json", "ocrSearchEngine", "google", "smart OCR search")
    setp("capture.json", "ocrSearchOpen", "newtab", "open search results in a tab")
    setp("capture.json", "ocrTranslateLang", "en", "OCR translate target language")
    setp("capture.json", "ocrTranslateOpen", "newtab", "open translations in a tab")
    setp("capture.json", "ocrAiProvider", "chatgpt", "OCR AI provider")
    setp("capture.json", "ocrAiOpen", "newtab", "open AI in a tab")
    setp("capture.json", "ocrSmartOpen", "newtab", "open smart OCR actions in a tab")
    setp("capture.json", "ocrAiThreshold", 15, "words before opening AI")
    setp("capture.json", "lensOpen", "newtab", "local Lens page")
    setp("capture.json", "screenshotDir", "~/Pictures/Screenshots", "XDG-friendly default")

    setp("updates.json", "autoCheck", False, "checking is one click away; no background traffic")
    setp("updates.json", "intervalHours", 6, "used when auto-check is enabled")
    setp("updates.json", "terminal", "", "use General → Terminal")

    # ── dock ───────────────────────────────────────────────────────────
    dock_on = (not laptop) and (not virtual) and (not low) and logical_width >= 1600
    dock = cfg["dock.json"]
    _set_path(dock, "dock.enabled", dock_on)
    setp("dock.json", "dock.enabled", dock_on,
         "desktop with room for a dock" if dock_on else "laptop or compact screen keeps the dock hidden")
    _set_path(dock, "dock.autohide", False)
    _set_path(dock, "dock.iconSize", 32 if ui >= 1.0 or logical_width >= 2560 else 28)
    _set_path(dock, "dock.spacing", 8)
    _set_path(dock, "dock.marginBottom", 8)
    _set_path(dock, "dock.reserveSpace", True)
    _set_path(dock, "dock.hideDelay", 400)
    _set_path(dock, "dock.launcherButton", True)
    _set_path(
        dock,
        "dock.launcherCommand",
        "qs -p ~/.config/quickshell/bar/shell.qml ipc call pill toggleLauncher "
        "|| qs -d -p ~/.config/quickshell/bar/shell.qml",
    )
    _set_path(dock, "dock.editorCommand", "")
    _set_path(dock, "pill.radius", 26)
    _set_path(dock, "pill.padding", 8)
    _set_path(dock, "pill.animationDuration", 300)
    _set_path(dock, "border.width", 0)
    _set_path(dock, "border.colorTop", "")
    _set_path(dock, "border.colorBottom", "")
    _set_path(dock, "opacity.normal", 0.92)
    _set_path(dock, "apps.pinned", list(apps.get("pinned") or []))
    reasons.append(
        {
            "file": "dock.json",
            "key": "apps.pinned",
            "value": list(apps.get("pinned") or []),
            "why": "installed browser, terminal and file manager first",
        }
    )
    if ui >= 1.05:
        reasons.append(
            {
                "file": "dock.json",
                "key": "dock.iconSize",
                "value": 32,
                "why": "larger UI scale",
            }
        )

    context = {
        "schema": SCHEMA_VERSION,
        "generated": datetime.now().astimezone().isoformat(timespec="seconds"),
        "profile": tier,
        "effects": effects,
        "hardware": {
            "summary": hw_words,
            "cpu": cpu.get("model") or "",
            "cores": cores,
            "threads": threads,
            "ram_mb": ram_mb,
            "gpu": gpu.get("names") or "",
            "gpuVendors": vendors,
            "vram_mb": vram,
            "laptop": laptop,
            "virtual": virtual,
            "uefi": bool(machine.get("uefi")),
            "disk": hw.get("disk") or {},
            "features": {
                "bluetooth": bt,
                "sensors": sensors,
                "vaapi": vaapi,
                "powerProfiles": power_profiles,
                "mangoHud": mangohud,
            },
        },
        "display": display,
        "locale": loc,
        "choices": reasons,
    }
    return cfg, context


# ────────────────────────────── writing ──────────────────────────────


def _merge_missing(existing, generated):
    """Add keys from generated that are absent in existing; keep user values."""
    if not isinstance(existing, dict) or not isinstance(generated, dict):
        return deepcopy(generated)
    output = deepcopy(existing)
    for key, value in generated.items():
        if key not in output:
            output[key] = deepcopy(value)
        elif isinstance(output[key], dict) and isinstance(value, dict):
            output[key] = _merge_missing(output[key], value)
    return output


def plan(configs, dest: Path, mode="create", only=None):
    actions = []
    for name in MANAGED_FILES:
        if only and name not in only:
            continue
        path = dest / name
        if not path.exists():
            action = "create"
        elif mode == "force":
            action = "replace"
        elif mode == "update":
            action = "update"
        else:
            action = "keep"
        actions.append(
            {
                "file": name,
                "path": str(path),
                "action": action,
                "exists": path.exists(),
            }
        )
    return actions


def apply_plan(actions, configs, dest: Path, backup_root: Path | None = None):
    """Write planned files. Returns (written, backup_dir, errors)."""
    written = []
    errors = []
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    backup_dir = None

    for action in actions:
        name = action["file"]
        mode = action["action"]
        if mode == "keep" or name not in configs:
            continue
        path = dest / name
        generated = configs[name]

        data = generated
        if mode == "update":
            try:
                existing = json.loads(path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError) as exc:
                errors.append(f"{name}: not valid JSON, left untouched ({exc})")
                continue
            data = _merge_missing(existing, generated)
            if data == existing:
                action["action"] = "keep"
                continue

        if path.exists() and backup_root is not None:
            if backup_dir is None:
                backup_dir = backup_root / stamp
            backup_dir.mkdir(parents=True, exist_ok=True)
            try:
                shutil.copy2(path, backup_dir / name)
            except OSError as exc:
                errors.append(f"{name}: could not back up ({exc})")
                continue

        try:
            write_json(path, data)
            written.append(name)
        except OSError as exc:
            errors.append(f"{name}: {exc}")
    return written, backup_dir, errors


def write_manifest(state_dir: Path, dest: Path, context, actions, written, backup_dir):
    data = {
        "schema": SCHEMA_VERSION,
        "lastRun": datetime.now().astimezone().isoformat(timespec="seconds"),
        "configDir": str(dest),
        "profile": context["profile"],
        "effects": context["effects"],
        "hardware": context["hardware"],
        "display": context["display"],
        "locale": context["locale"],
        "choices": context["choices"],
        "files": {a["file"]: {"path": a["path"], "action": a["action"]} for a in actions},
        "written": written,
        "backupDir": str(backup_dir) if backup_dir else "",
    }
    write_json(state_dir / MANIFEST, data)
    return data


def load_manifest(state_dir: Path):
    try:
        return json.loads((state_dir / MANIFEST).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None


# ─────────────────────────────── CLI ───────────────────────────────


def _context_line(context):
    hw = context["hardware"]
    return f"{context['profile']} · effects {context['effects']}  ({hw['summary']})"


def cmd_status(args):
    dest = Path(args.dest) if args.dest else default_config_dir()
    state = Path(args.state_dir) if args.state_dir else default_state_dir()
    configs, context = build_configs(profile=args.profile, scale=args.scale)
    actions = plan(configs, dest)
    missing = [a["file"] for a in actions if a["action"] == "create"]
    manifest = load_manifest(state)

    if args.json:
        print(
            json.dumps(
                {
                    "ok": True,
                    "configDir": str(dest),
                    "stateFile": str(state / MANIFEST),
                    "profile": context["profile"],
                    "effects": context["effects"],
                    "hardware": context["hardware"],
                    "display": context["display"],
                    "locale": context["locale"],
                    "missing": missing,
                    "files": actions,
                    "generated": manifest.get("lastRun") if manifest else None,
                },
                ensure_ascii=False,
                indent=2,
            )
        )
        return 0

    display = context["display"]
    locale = context["locale"]
    screen = (
        f"{display.get('primary') or 'unknown'} · {display.get('width')}×{display.get('height')}"
        f" @ {display.get('refresh'):g} Hz · {display.get('scale'):g}×"
    )
    if display.get("diagonal_inches"):
        screen += (
            f" · {display['diagonal_inches']:g}\""
            f" · {display.get('logical_ppi') or '?'} PPI"
        )
    print("Edots configs")
    print(f"  Profile   {_context_line(context)}")
    print(f"  Display   {screen}")
    print(
        f"  Locale    {locale.get('locale')} · "
        f"{'12-hour' if locale.get('hour12') else '24-hour'} · UI {locale.get('language')}"
    )
    print(f"  Folder    {dest}")
    if manifest:
        print(f"  Generated {manifest.get('lastRun', '?')}  ({state / MANIFEST})")
    else:
        print(f"  Generated never — run: edots config generate  ({state / MANIFEST})")
    if missing:
        print(f"  Missing   {', '.join(missing)}")
        print("  Next      edots config generate")
    else:
        print(f"  Files     all {len(actions)} present")
        print("  Next      edots config explain · edots config generate --update")
    return 0


def cmd_generate(args):
    dest = Path(args.dest) if args.dest else default_config_dir()
    state = Path(args.state_dir) if args.state_dir else default_state_dir()
    only = None
    if args.only:
        only = {name if name.endswith(".json") else name + ".json"
                for name in re.split(r"[,\s]+", args.only) if name}
    mode = "force" if args.force else ("update" if args.update else "create")

    configs, context = build_configs(profile=args.profile, scale=args.scale)
    actions = plan(configs, dest, mode=mode, only=only)

    backup_root = state / "config-backups"
    written, backup_dir, errors = ([], None, [])
    if not args.dry_run:
        dest.mkdir(parents=True, exist_ok=True)
        written, backup_dir, errors = apply_plan(actions, configs, dest, backup_root)
        for name in written:
            for action in actions:
                if action["file"] == name and action["action"] == "update":
                    action["action"] = "updated"
                elif action["file"] == name and action["action"] == "replace":
                    action["action"] = "replaced"
                elif action["file"] == name and action["action"] == "create":
                    action["action"] = "created"
        manifest = write_manifest(state, dest, context, actions, written, backup_dir)
    else:
        manifest = None

    counts = {}
    for action in actions:
        counts[action["action"]] = counts.get(action["action"], 0) + 1

    result = {
        "ok": not errors,
        "dryRun": bool(args.dry_run),
        "mode": mode,
        "configDir": str(dest),
        "stateFile": "" if args.dry_run else str(state / MANIFEST),
        "backupDir": str(backup_dir) if backup_dir else "",
        "profile": context["profile"],
        "effects": context["effects"],
        "hardware": context["hardware"],
        "display": context["display"],
        "locale": context["locale"],
        "actions": actions,
        "summary": counts,
        "written": written,
        "errors": errors,
    }

    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return 0 if not errors else 1

    if not args.quiet:
        print(f"Edots configs · {_context_line(context)}")
        for action in actions:
            label = action["action"]
            if args.dry_run:
                label = "would " + ("keep" if label == "keep" else label)
            print(f"  {label:<12} {action['file']}")
        summary = ", ".join(f"{n} {name}" for name, n in sorted(counts.items()))
        print(f"  {summary or 'nothing to do'}")
        if backup_dir:
            print(f"  Backup   {backup_dir}")
        if args.dry_run:
            print("  Dry run — nothing written.")
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    return 0 if not errors else 1


def cmd_print(args):
    configs, _context = build_configs(profile=args.profile, scale=args.scale)
    if args.json:
        print(json.dumps(configs, ensure_ascii=False, indent=2))
        return 0
    for name in MANAGED_FILES:
        if name in configs:
            print(f"───── {name} ─────")
            print(json.dumps(configs[name], ensure_ascii=False, indent=2))
    return 0


def cmd_explain(args):
    configs, context = build_configs(profile=args.profile, scale=args.scale)
    if args.json:
        print(
            json.dumps(
                {
                    "profile": context["profile"],
                    "effects": context["effects"],
                    "hardware": context["hardware"],
                    "display": context["display"],
                    "locale": context["locale"],
                    "choices": context["choices"],
                },
                ensure_ascii=False,
                indent=2,
            )
        )
        return 0

    print(f"Edots configs · {_context_line(context)}")
    print(f"  {'setting':<28} {'value':<22} reason")
    for choice in context["choices"]:
        label = f"{choice['file'].replace('.json', '')}.{choice['key']}"
        value = json.dumps(choice["value"], ensure_ascii=False)
        if len(value) > 22:
            value = value[:19] + "…"
        print(f"  {label:<28} {value:<22} {choice['why']}")
    return 0


def _add_common(parser):
    parser.add_argument("--dest", metavar="DIR", help="config folder (default: ~/.config/quickshell/config)")
    parser.add_argument("--state-dir", metavar="DIR", help="state folder (default: ~/.local/state/edots)")
    parser.add_argument("--profile", choices=TIERS, help="force a low/mid/high profile")
    parser.add_argument("--scale", type=float, metavar="X", help="override the UI scale (0.75–1.5)")
    parser.add_argument("--json", action="store_true", help="machine-readable output")


def main(argv=None):
    # `edots config` and `edots config --json` both mean `status`.
    argv = list(sys.argv[1:] if argv is None else argv)
    if not argv or argv[0].startswith("-"):
        argv = ["status"] + argv

    parser = argparse.ArgumentParser(
        prog="edots config",
        description="Generate Edots configs from the detected hardware.",
    )
    sub = parser.add_subparsers(dest="command")

    status = sub.add_parser("status", help="show the detected profile and file state")
    _add_common(status)

    generate = sub.add_parser("generate", help="create missing configs (safe default)")
    _add_common(generate)
    mode = generate.add_mutually_exclusive_group()
    mode.add_argument("--update", action="store_true", help="add missing keys, keep your values")
    mode.add_argument("--force", action="store_true", help="replace managed files (with backup)")
    generate.add_argument("--dry-run", action="store_true", help="show the plan, write nothing")
    generate.add_argument("--only", metavar="FILES", help="comma-separated file names")
    generate.add_argument("--quiet", action="store_true", help="only print errors")

    explain = sub.add_parser("explain", help="why each value was chosen")
    _add_common(explain)

    show = sub.add_parser("print", help="print generated JSON without writing")
    _add_common(show)

    args = parser.parse_args(argv)
    if args.command in (None, "status"):
        return cmd_status(args)
    if args.command == "generate":
        return cmd_generate(args)
    if args.command == "explain":
        return cmd_explain(args)
    if args.command == "print":
        return cmd_print(args)
    parser.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(main())
