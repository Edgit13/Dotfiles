#!/usr/bin/env python3
"""Edots default applications.

One small, dependency-free helper that turns a desktop entry into the app the
whole system should use for a role: browser, terminal, file manager, editor,
image/video/PDF viewer, archive manager and mail client.

It deliberately does not use GTK, KDE or xdg-open for launching.  Desktop
entries are parsed directly, `Exec` field codes are expanded, and the process
is started with an argv list.  `xdg-mime` is used only to register MIME
defaults, because that is the freedesktop mechanism every other app reads.

Files it owns
-------------
  ~/.config/quickshell/config/apps.json          the user's choice
  ~/.config/quickshell/config/general.json       legacy mirrors (terminal, browser, fileManager)
  ~/.cache/edots/apps-index.json                 scanned desktop entries
  ~/.config/environment.d/10-edots-apps.conf     BROWSER/TERMINAL/EDITOR for the session
  ~/.cache/edots/apps.fish                       the same, sourced by fish/config.fish
  ~/.local/share/applications/edots-files.desktop
  ~/.config/mimeapps.list                        via xdg-mime

Every write is atomic and the previous version is copied to
~/.cache/edots/backups/apps-<timestamp>/ first.

Usage
-----
  apps.py                              status for every role
  apps.py scan [--json] [--refresh]
  apps.py list --role browser [--all] [--json]
  apps.py get <role> [--json]
  apps.py set <role> <desktop-id|command>
  apps.py unset <role>
  apps.py status [--json]
  apps.py apply [--dry-run] [--json] [--quiet]
  apps.py detect [--json]
  apps.py resolve <role> [--json]
  apps.py open <path|url>
  apps.py files [path]
  apps.py term [-- command...]
  apps.py browse [url]
  apps.py roles [--json]

Tests point EDOTS_CONFIG_HOME / XDG_CONFIG_HOME / XDG_DATA_HOME at a temporary
directory; nothing outside those paths is touched.
"""
from __future__ import annotations

import argparse
import configparser
import json
import mimetypes
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path
from urllib.parse import unquote, urlparse

HOME = Path.home()
SCHEMA = 1

# The standalone Edots Files window ships with this tree.  The flag used to
# guard against the generated desktop entry resolving back to `edots files`
# before the app existed; keeping it makes that rollout explicit and lets the
# tests exercise the old fallback when needed.
FILES_APP_READY = True

# ───────────────────────────── roles ─────────────────────────────

ROLES = {
    "browser": {
        "label": "Browser",
        "categories": ["WebBrowser"],
        "mime": [
            "x-scheme-handler/http",
            "x-scheme-handler/https",
            "text/html",
            "application/xhtml+xml",
        ],
        "legacy": "browser",
        "preferred": [
            "firefox.desktop",
            "org.mozilla.firefox.desktop",
            "chromium.desktop",
            "google-chrome.desktop",
            "com.google.Chrome.desktop",
            "brave-browser.desktop",
            "com.brave.Browser.desktop",
            "vivaldi-stable.desktop",
            "epiphany.desktop",
            "org.gnome.Epiphany.desktop",
        ],
        "binaries": ["firefox", "chromium", "google-chrome-stable", "google-chrome",
                     "brave", "brave-browser", "vivaldi-stable", "epiphany"],
    },
    "terminal": {
        "label": "Terminal",
        "categories": ["TerminalEmulator"],
        "mime": [],
        "legacy": "terminalCommand",
        "preferred": [
            "com.mitchellh.ghostty.desktop",
            "ghostty.desktop",
            "kitty.desktop",
            "Alacritty.desktop",
            "alacritty.desktop",
            "foot.desktop",
            "org.wezfurlong.wezterm.desktop",
            "org.gnome.Console.desktop",
            "konsole.desktop",
            "org.kde.konsole.desktop",
        ],
        "binaries": ["ghostty", "kitty", "alacritty", "foot", "wezterm",
                     "gnome-terminal", "konsole", "xfce4-terminal", "xterm"],
    },
    "fileManager": {
        "label": "File manager",
        "categories": ["FileManager", "FileTools"],
        "mime": ["inode/directory"],
        "legacy": "fileManager",
        "preferred": [
            "edots-files.desktop",
            "org.gnome.Nautilus.desktop",
            "nautilus.desktop",
            "org.kde.dolphin.desktop",
            "dolphin.desktop",
            "thunar.desktop",
            "nemo.desktop",
            "pcmanfm.desktop",
            "caja.desktop",
        ],
        "binaries": ["edots-files", "nautilus", "dolphin", "thunar", "nemo",
                     "pcmanfm", "caja"],
    },
    "editor": {
        "label": "Text editor",
        "categories": ["TextEditor"],
        "mime": ["text/plain"],
        "legacy": None,
        "preferred": [
            "dev.zed.Zed.desktop",
            "zed.desktop",
            "code.desktop",
            "codium.desktop",
            "org.gnome.TextEditor.desktop",
            "org.kde.kate.desktop",
            "nvim.desktop",
            "vim.desktop",
        ],
        "binaries": ["zed", "code", "codium", "gnome-text-editor", "kate",
                     "nvim", "vim", "nano"],
    },
    "imageViewer": {
        "label": "Image viewer",
        "categories": ["Viewer", "Graphics"],
        "mime": ["image/png", "image/jpeg", "image/webp", "image/gif",
                 "image/svg+xml", "image/bmp", "image/tiff"],
        "legacy": None,
        "preferred": [
            "org.gnome.Loupe.desktop",
            "eog.desktop",
            "org.gnome.eog.desktop",
            "org.kde.gwenview.desktop",
            "gwenview.desktop",
            "feh.desktop",
            "imv.desktop",
        ],
        "binaries": ["loupe", "eog", "gwenview", "feh", "imv"],
    },
    "videoPlayer": {
        "label": "Video player",
        "categories": ["AudioVideo", "Player"],
        "mime": ["video/mp4", "video/x-matroska", "video/webm", "video/x-msvideo",
                 "audio/mpeg", "audio/flac", "audio/ogg"],
        "legacy": None,
        "preferred": [
            "mpv.desktop",
            "io.mpv.Mpv.desktop",
            "vlc.desktop",
            "org.videolan.VLC.desktop",
            "org.gnome.Totem.desktop",
            "totem.desktop",
        ],
        "binaries": ["mpv", "vlc", "totem"],
    },
    "pdfViewer": {
        "label": "PDF viewer",
        "categories": ["Viewer", "Office"],
        "mime": ["application/pdf"],
        "legacy": None,
        "preferred": [
            "org.gnome.Papers.desktop",
            "org.gnome.Evince.desktop",
            "evince.desktop",
            "org.kde.okular.desktop",
            "okular.desktop",
            "zathura.desktop",
        ],
        "binaries": ["papers", "evince", "okular", "zathura"],
    },
    "archive": {
        "label": "Archive manager",
        "categories": ["Archiving", "Utility"],
        "mime": ["application/zip", "application/x-7z-compressed",
                 "application/x-tar", "application/gzip", "application/x-rar",
                 "application/x-compressed-tar"],
        "legacy": None,
        "preferred": [
            "org.gnome.FileRoller.desktop",
            "file-roller.desktop",
            "org.kde.ark.desktop",
            "ark.desktop",
            "xarchiver.desktop",
        ],
        "binaries": ["file-roller", "ark", "xarchiver"],
    },
    "mail": {
        "label": "Mail client",
        "categories": ["Email", "Network"],
        "mime": ["x-scheme-handler/mailto"],
        "legacy": None,
        "preferred": [
            "thunderbird.desktop",
            "org.mozilla.Thunderbird.desktop",
            "org.gnome.Evolution.desktop",
            "evolution.desktop",
            "betterbird.desktop",
        ],
        "binaries": ["thunderbird", "evolution", "betterbird"],
    },
}

ROLE_ORDER = list(ROLES)

TERMINAL_BINARIES = set(ROLES["terminal"]["binaries"])

# ───────────────────────────── paths ─────────────────────────────


def config_home() -> Path:
    return Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")


def data_home() -> Path:
    return Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local" / "share")


def cache_home() -> Path:
    return Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache")


def config_dir() -> Path:
    explicit = os.environ.get("EDOTS_CONFIG_HOME")
    return Path(explicit) if explicit else config_home() / "quickshell" / "config"


def apps_path() -> Path:
    return config_dir() / "apps.json"


def general_path() -> Path:
    return config_dir() / "general.json"


def index_path() -> Path:
    return cache_home() / "edots" / "apps-index.json"


def applications_dir() -> Path:
    return data_home() / "applications"


def mimeapps_path() -> Path:
    return config_home() / "mimeapps.list"


def environment_dir() -> Path:
    return config_home() / "environment.d"


def fish_path() -> Path:
    # Deliberately outside ~/.config/fish: that directory is a symlink into the
    # dotfiles repository, and generated files must not pollute the tree.
    return cache_home() / "edots" / "apps.fish"


def backup_root() -> Path:
    return cache_home() / "edots" / "backups"


def desktop_dirs() -> list[Path]:
    """Desktop entry directories, highest priority first."""
    dirs = [
        data_home() / "applications",
        data_home() / "flatpak" / "exports" / "share" / "applications",
    ]
    for base in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"):
        if base:
            dirs.append(Path(base) / "applications")
    dirs += [
        # NixOS system/user profiles are not always present in XDG_DATA_DIRS
        # in graphical sessions started by a display manager.
        Path("/run/current-system/sw/share/applications"),
        Path("/etc/profiles/per-user") / HOME.name / "share" / "applications",
        HOME / ".nix-profile" / "share" / "applications",
        Path("/var/lib/flatpak/exports/share/applications"),
        Path("/var/lib/snapd/desktop/applications"),
    ]
    seen = set()
    out = []
    for d in dirs:
        if d in seen:
            continue
        seen.add(d)
        out.append(d)
    return out


# ───────────────────────────── Edots Files ─────────────────────────────


def files_binary_path() -> Path | None:
    """Locate the standalone Rust file manager."""
    explicit = os.environ.get("EDOTS_FILES_BIN")
    if explicit:
        return Path(explicit).expanduser()
    found = shutil.which("edots-files")
    if found:
        return Path(found)
    here = Path(__file__).resolve().parents[2]
    for candidate in (
        HOME / ".local" / "bin" / "edots-files",
        here / "edots" / "files" / "target" / "release" / "edots-files",
        here / "edots" / "files" / "target" / "debug" / "edots-files",
    ):
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return candidate
    return None


def files_log_path() -> Path:
    return cache_home() / "edots" / "files.log"


def _files_target(value: str | None) -> str:
    """Turn a path or a file:// URI from a desktop entry into a path."""
    text = str(value or "").strip()
    if text.startswith("file:"):
        text = unquote(urlparse(text).path if text.startswith("file://") else text[5:])
    return text


def launch_files_app(target: str | None = None) -> int:
    """Open Edots Files at a path.  Returns its pid, or 0 on failure.

    The binary is single-instance: a second launch forwards the path over its
    Unix socket and exits, so rapid Super+E presses still produce one window.
    """
    binary = files_binary_path()
    if not binary:
        print("apps: edots-files not installed — run ./sync.sh install",
              file=sys.stderr)
        return 0

    chosen = _files_target(target) or str(HOME)
    try:
        chosen_path = Path(chosen).expanduser().resolve(strict=False)
    except OSError:
        chosen_path = Path(chosen).expanduser()
    chosen = str(chosen_path)

    log_path = files_log_path()
    try:
        log_path.parent.mkdir(parents=True, exist_ok=True)
        log = open(log_path, "ab")
    except OSError:
        log = subprocess.DEVNULL  # type: ignore[assignment]
    try:
        process = subprocess.Popen(
            [str(binary), chosen],
            stdin=subprocess.DEVNULL,
            stdout=log,
            stderr=subprocess.STDOUT,
            start_new_session=True,
            cwd=str(HOME),
        )
    except OSError as exc:
        print(f"apps: cannot start Edots Files: {exc}", file=sys.stderr)
        return 0
    finally:
        if log is not subprocess.DEVNULL:
            log.close()

    # Catch an immediate crash.  A forwarded request exits 0 quickly, which is
    # success: the live window already received it.
    time.sleep(0.35)
    code = process.poll()
    if code is not None and code != 0:
        print(f"apps: Edots Files exited with {code}; see {log_path}",
              file=sys.stderr)
        return 0
    return process.pid


# ───────────────────────────── io ─────────────────────────────


def read_json(path: Path, default=None):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else (default if default is not None else {})
    except (OSError, ValueError):
        return default if default is not None else {}


def write_json(path: Path, data) -> None:
    """Atomic write: a QML FileView never sees a half-written document."""
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    fd, tmp = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(text)
        os.replace(tmp, path)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def backup(paths) -> Path | None:
    existing = [p for p in paths if p.exists()]
    if not existing:
        return None
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    dest = backup_root() / f"apps-{stamp}"
    dest.mkdir(parents=True, exist_ok=True)
    for p in existing:
        try:
            shutil.copy2(p, dest / p.name)
        except OSError:
            pass
    # keep the ten most recent backups
    try:
        old = sorted(backup_root().glob("apps-*"), key=lambda p: p.name, reverse=True)[10:]
        for p in old:
            shutil.rmtree(p, ignore_errors=True)
    except OSError:
        pass
    return dest

# ───────────────────────────── desktop entries ─────────────────────────────


def _truthy(value) -> bool:
    return str(value or "").strip().lower() in {"1", "true", "yes"}


def _split_list(value) -> list[str]:
    return [part.strip() for part in str(value or "").split(";") if part.strip()]


def current_lang() -> str:
    data = read_json(general_path())
    lang = str(data.get("language") or "").strip()
    if lang:
        return lang
    env = os.environ.get("LANG") or os.environ.get("LC_MESSAGES") or ""
    return env.split(".")[0].split("_")[0] or "en"


def _localized(section, key: str, lang: str) -> str:
    candidates = [key]
    if lang:
        candidates.insert(0, f"{key}[{lang}]")
        short = lang.split("_")[0]
        if short != lang:
            candidates.insert(1, f"{key}[{short}]")
    for candidate in candidates:
        value = section.get(candidate)
        if value and value.strip():
            return value.strip()
    return ""


def _exec_tokens(exec_line: str) -> list[str]:
    try:
        return shlex.split(exec_line, posix=True)
    except ValueError:
        return exec_line.split()


def exec_binary(tokens: list[str]) -> str:
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if tok == "env" or re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", tok):
            i += 1
            continue
        if tok in {"sh", "bash"} and i + 2 < len(tokens) and tokens[i + 1] in {"-c", "-lc"}:
            inner = _exec_tokens(tokens[i + 2])
            return exec_binary(inner) if inner else tok
        return Path(tok).name
    return ""


def parse_desktop(path: Path, lang: str | None = None) -> dict | None:
    lang = lang or current_lang()
    cp = configparser.RawConfigParser(interpolation=None, strict=False)
    cp.optionxform = str
    try:
        cp.read(path, encoding="utf-8")
    except (OSError, configparser.Error, UnicodeError):
        return None
    if not cp.has_section("Desktop Entry"):
        return None
    sec = cp["Desktop Entry"]
    if str(sec.get("Type", "")).strip() != "Application":
        return None
    if _truthy(sec.get("NoDisplay")) or _truthy(sec.get("Hidden")):
        return None

    name = _localized(sec, "Name", lang)
    exec_line = str(sec.get("Exec", "")).strip()
    if not name or not exec_line:
        return None

    try_exec = str(sec.get("TryExec", "")).strip()
    if try_exec:
        found = Path(try_exec).exists() if os.path.isabs(try_exec) else bool(shutil.which(try_exec))
        if not found:
            return None

    tokens = _exec_tokens(exec_line)
    binary = exec_binary(tokens)
    if not binary:
        return None

    return {
        "id": path.name,
        "name": name,
        "genericName": _localized(sec, "GenericName", lang),
        "comment": _localized(sec, "Comment", lang),
        "icon": str(sec.get("Icon", "")).strip(),
        "exec": exec_line,
        "binary": binary,
        "terminal": _truthy(sec.get("Terminal")),
        "categories": _split_list(sec.get("Categories")),
        "mimeTypes": _split_list(sec.get("MimeType")),
        "keywords": _split_list(sec.get("Keywords")),
        "onlyShowIn": _split_list(sec.get("OnlyShowIn")),
        "notShowIn": _split_list(sec.get("NotShowIn")),
        "path": str(path),
        "workdir": str(sec.get("Path", "")).strip(),
        "dbusActivatable": _truthy(sec.get("DBusActivatable")),
    }


def _edots_files_desktop() -> dict:
    """The Edots Files entry even before `apps apply` installs it.

    Settings → Applications should offer the bundled manager on a fresh tree;
    `apply` writes the real file that other desktop apps discover through MIME.
    """
    return {
        "id": "edots-files.desktop",
        "name": "Edots Files",
        "genericName": "File manager",
        "comment": "Fast file manager for Edots",
        "icon": "system-file-manager",
        "exec": "edots files %U",
        "binary": "edots",
        "terminal": False,
        "categories": ["System", "FileManager"],
        "mimeTypes": ["inode/directory"],
        "keywords": [],
        "onlyShowIn": [],
        "notShowIn": [],
        "path": "",
        "workdir": "",
        "dbusActivatable": False,
    }


def scan_apps(lang: str | None = None) -> list[dict]:
    lang = lang or current_lang()
    apps: dict[str, dict] = {}
    for directory in desktop_dirs():
        if not directory.is_dir():
            continue
        try:
            entries = sorted(directory.glob("*.desktop"))
        except OSError:
            continue
        for path in entries:
            if path.name == "edots-files.desktop" and not FILES_APP_READY:
                continue
            app = parse_desktop(path, lang)
            if not app:
                continue
            # A user entry with the same desktop id overrides a system one.
            if app["id"] in apps:
                continue
            apps[app["id"]] = app
    if FILES_APP_READY and "edots-files.desktop" not in apps:
        apps["edots-files.desktop"] = _edots_files_desktop()
    return sorted(apps.values(), key=lambda a: (a["name"].lower(), a["id"]))


def _index_stale(data: dict) -> bool:
    generated = int(data.get("generated") or 0)
    if generated <= 0:
        return True
    if FILES_APP_READY:
        ids = {app.get("id") for app in data.get("apps") or [] if isinstance(app, dict)}
        if "edots-files.desktop" not in ids:
            return True
    for directory in desktop_dirs():
        try:
            if directory.stat().st_mtime > generated:
                return True
        except OSError:
            pass
    return False


def load_index(refresh: bool = False, lang: str | None = None) -> dict:
    path = index_path()
    if not refresh and path.is_file():
        data = read_json(path)
        if data.get("schema") == SCHEMA and not _index_stale(data):
            return data
    lang = lang or current_lang()
    data = {
        "schema": SCHEMA,
        "generated": int(time.time()),
        "lang": lang,
        "apps": scan_apps(lang),
    }
    try:
        write_json(path, data)
    except OSError:
        pass
    return data

# ───────────────────────────── role matching ─────────────────────────────


# Opening a PNG in an image editor technically works, but it is not what most
# people mean by "image viewer". Keep such apps as a last resort and give a
# dedicated viewer the win whenever both are installed.
ROLE_PENALTY = {
    "imageViewer": ({"gimp", "gimp-2.10", "krita", "inkscape", "darktable",
                     "rawtherapee", "kdenlive", "shotcut"}, 30),
    "archive": ({"nautilus", "dolphin", "thunar", "nemo", "pcmanfm", "caja"}, 25),
}


def role_score(app: dict, role: str) -> int:
    spec = ROLES[role]
    cats = set(app.get("categories") or [])
    mimes = set(app.get("mimeTypes") or [])
    score = 0
    if cats & set(spec["categories"]):
        score += 100
    if mimes & set(spec["mime"]):
        score += 60
    if app.get("binary") in set(spec.get("binaries") or []):
        score += 40
    if role == "terminal" and app.get("terminal"):
        score += 10
    if role != "terminal" and app.get("terminal"):
        score -= 10
    if app.get("dbusActivatable"):
        score += 2
    penalty, amount = ROLE_PENALTY.get(role, (set(), 0))
    if app.get("binary") in penalty:
        score -= amount
    return score


def apps_for_role(apps: list[dict], role: str, include_all: bool = False) -> list[dict]:
    scored = []
    for app in apps:
        score = role_score(app, role)
        if include_all or score > 0:
            scored.append((score, app))
    scored.sort(key=lambda item: (-item[0], item[1]["name"].lower()))
    return [app for _, app in scored]


def _find_desktop(apps: list[dict], desktop_id: str) -> dict | None:
    for app in apps:
        if app["id"] == desktop_id:
            return app
    return None


def _find_binary(apps: list[dict], binary: str) -> dict | None:
    for app in apps:
        if app.get("binary") == binary:
            return app
    return None


def synthetic_entry(binary: str, name: str, icon: str = "application-x-executable") -> dict:
    return {
        "id": "",
        "name": name,
        "genericName": "",
        "comment": "",
        "icon": icon,
        "exec": binary,
        "binary": binary,
        "terminal": False,
        "categories": [],
        "mimeTypes": [],
        "keywords": [],
        "onlyShowIn": [],
        "notShowIn": [],
        "path": "",
        "workdir": "",
        "dbusActivatable": False,
    }


def detect_role(apps: list[dict], role: str) -> dict | None:
    spec = ROLES[role]
    for desktop_id in spec.get("preferred") or []:
        app = _find_desktop(apps, desktop_id)
        if app:
            return app
    for binary in spec.get("binaries") or []:
        app = _find_binary(apps, binary)
        if app:
            return app
    candidates = apps_for_role(apps, role)
    if candidates:
        return candidates[0]
    # Last resort: an executable on PATH, without a desktop entry.
    for binary in spec.get("binaries") or []:
        if shutil.which(binary):
            return synthetic_entry(binary, spec["label"], role)
    return None


def detect_all(apps: list[dict]) -> dict:
    out = {}
    for role in ROLE_ORDER:
        app = detect_role(apps, role)
        if app:
            out[role] = build_entry(app)
    return out


def build_entry(app: dict) -> dict:
    return {
        "desktop": app.get("id", ""),
        "name": app.get("name", ""),
        "genericName": app.get("genericName", ""),
        "icon": app.get("icon", ""),
        "exec": app.get("exec", ""),
        "binary": app.get("binary", ""),
        "terminal": bool(app.get("terminal")),
        "categories": app.get("categories", []),
        "mimeTypes": app.get("mimeTypes", []),
        "workdir": app.get("workdir", ""),
        "custom": not bool(app.get("id")),
    }

# ───────────────────────────── launching ─────────────────────────────


def expand_exec(entry: dict, target: str | None = None, as_url: bool = False) -> list[str]:
    tokens = _exec_tokens(entry.get("exec") or "")
    name = entry.get("name") or ""
    icon = entry.get("icon") or ""
    workdir = entry.get("workdir") or ""
    uri = ""
    if target:
        uri = target if as_url else Path(target).expanduser().resolve().as_uri()

    out: list[str] = []
    has_target_code = False
    for tok in tokens:
        if tok == "%%":
            out.append("%")
            continue
        if tok in {"%f", "%F"}:
            has_target_code = True
            if target:
                out.append(str(Path(target).expanduser()))
            continue
        if tok in {"%u", "%U"}:
            has_target_code = True
            if target:
                out.append(uri)
            continue
        if tok == "%i":
            if icon:
                out.extend(["--icon", icon])
            continue
        if tok == "%c":
            out.append(name)
            continue
        if tok == "%k":
            out.append(entry.get("desktop") or "")
            continue
        if tok in {"%d", "%D", "%n", "%N", "%v", "%m"}:
            continue
        if "%" in tok:
            replaced = tok
            replaced = replaced.replace("%%", "\x00")
            replaced = replaced.replace("%f", str(Path(target).expanduser()) if target else "")
            replaced = replaced.replace("%F", str(Path(target).expanduser()) if target else "")
            replaced = replaced.replace("%u", uri)
            replaced = replaced.replace("%U", uri)
            replaced = replaced.replace("%i", icon)
            replaced = replaced.replace("%c", name)
            replaced = replaced.replace("%k", entry.get("desktop") or "")
            replaced = replaced.replace("\x00", "%")
            if replaced:
                out.append(replaced)
            continue
        out.append(tok)

    if target and not has_target_code:
        out.append(uri if as_url else str(Path(target).expanduser()))
    return out


def _terminal_prefix(entry: dict) -> list[str]:
    binary = entry.get("binary") or ""
    if binary in {"wezterm"}:
        return ["start", "--"]
    if binary in {"gnome-terminal"}:
        return ["--"]
    if binary in {"xfce4-terminal"}:
        return ["-x"]
    return ["-e"]


def _run(argv: list[str], workdir: str = "") -> int:
    cwd = workdir if workdir and Path(workdir).is_dir() else None
    try:
        proc = subprocess.Popen(
            argv,
            cwd=cwd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return proc.pid
    except OSError as exc:
        print(f"apps: cannot launch {argv[0]}: {exc}", file=sys.stderr)
        return 0


def launch_entry(entry: dict, target: str | None = None, as_url: bool = False) -> int:
    argv = expand_exec(entry, target, as_url)
    if not argv:
        return 0
    return _run(argv, entry.get("workdir") or "")


def launch_terminal(entry: dict, command: list[str] | None = None) -> int:
    argv = expand_exec(entry)
    if command:
        argv += _terminal_prefix(entry) + command
    return _run(argv, entry.get("workdir") or "")

# ───────────────────────────── mime ─────────────────────────────


def mime_for_path(path: Path) -> str:
    mime, _ = mimetypes.guess_type(str(path))
    if mime:
        return mime
    try:
        out = subprocess.run(
            ["file", "--brief", "--mime-type", str(path)],
            capture_output=True, text=True, timeout=3, check=False,
        ).stdout.strip()
        if out:
            return out
    except (OSError, subprocess.SubprocessError):
        pass
    return "application/octet-stream"


def role_for_mime(mime: str) -> str | None:
    if mime == "inode/directory":
        return "fileManager"
    if mime == "application/pdf":
        return "pdfViewer"
    if mime.startswith("image/"):
        return "imageViewer"
    if mime.startswith("video/") or mime.startswith("audio/"):
        return "videoPlayer"
    if mime.startswith("text/"):
        return "editor"
    if mime in set(ROLES["archive"]["mime"]):
        return "archive"
    if mime == "x-scheme-handler/mailto":
        return "mail"
    if mime in {"x-scheme-handler/http", "x-scheme-handler/https", "text/html"}:
        return "browser"
    return None


def mimeapps_default(mime: str) -> str | None:
    """Read the freedesktop mimeapps.list default for a MIME type."""
    candidates = [
        config_home() / "mimeapps.list",
        data_home() / "applications" / "mimeapps.list",
        Path("/etc/xdg/mimeapps.list"),
    ]
    for path in candidates:
        if not path.is_file():
            continue
        section = ""
        try:
            for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("[") and line.endswith("]"):
                    section = line[1:-1]
                    continue
                if section != "Default Applications":
                    continue
                if "=" not in line:
                    continue
                key, value = line.split("=", 1)
                if key.strip() != mime:
                    continue
                for desktop in _split_list(value):
                    return desktop
        except OSError:
            continue
    return None

# ───────────────────────────── apps.json ─────────────────────────────


def load_apps() -> dict:
    data = read_json(apps_path())
    if not isinstance(data, dict):
        return {"schema": SCHEMA}
    data.setdefault("schema", SCHEMA)
    return data


def save_apps(data: dict) -> None:
    backup([apps_path(), general_path()])
    data["schema"] = SCHEMA
    write_json(apps_path(), data)


def entry_from_desktop(apps: list[dict], desktop_id: str) -> dict | None:
    app = _find_desktop(apps, desktop_id)
    return build_entry(app) if app else None


def custom_entry(command: str, name: str = "") -> dict:
    tokens = _exec_tokens(command)
    binary = exec_binary(tokens) if tokens else command
    return {
        "desktop": "",
        "name": name or binary or command,
        "genericName": "",
        "icon": "application-x-executable",
        "exec": command,
        "binary": binary,
        "terminal": False,
        "categories": [],
        "mimeTypes": [],
        "workdir": "",
        "custom": True,
    }


def sync_legacy(data: dict, index: dict | None = None) -> None:
    """Keep the old general.json keys working for existing QML code."""
    general = read_json(general_path())
    if not isinstance(general, dict):
        general = {}
    apps = (index or {}).get("apps") or []
    changed = False
    for role, key in (("terminal", "terminalCommand"),
                      ("fileManager", "fileManager"),
                      ("browser", "browser")):
        entry = data.get(role)
        if not isinstance(entry, dict):
            app = detect_role(apps, role) if apps else None
            entry = build_entry(app) if app else None
        if not isinstance(entry, dict):
            continue
        value = str(entry.get("binary") or "").strip()
        if value and general.get(key) != value:
            general[key] = value
            changed = True
    if changed:
        write_json(general_path(), general)

# ───────────────────────────── apply ─────────────────────────────


def _desktop_file_text(entry: dict) -> str:
    return "\n".join([
        "[Desktop Entry]",
        "Type=Application",
        "Name=Edots Files",
        "Comment=Fast file manager for Edots",
        "Exec=edots files %U",
        "Icon=system-file-manager",
        "Terminal=false",
        "Categories=System;FileManager;",
        "MimeType=inode/directory;",
        "StartupNotify=true",
        "",
    ])


def _fish_quote(value: str) -> str:
    return "'" + value.replace("\\", "\\\\").replace("'", "\\'") + "'"


def apply(dry_run: bool = False, quiet: bool = False) -> dict:
    data = load_apps()
    index = load_index()
    apps = index.get("apps") or []
    report = {"ok": True, "dryRun": dry_run, "changed": [], "skipped": [],
              "mime": {}, "env": {}, "warnings": []}

    entries: dict[str, dict] = {}
    for role in ROLE_ORDER:
        entry = data.get(role)
        if isinstance(entry, dict) and (entry.get("desktop") or entry.get("exec")):
            if entry.get("desktop"):
                fresh = entry_from_desktop(apps, entry["desktop"])
                if fresh:
                    entry = {**fresh, **({"custom": True} if entry.get("custom") else {})}
            entries[role] = entry

    # Environment and fish only need roles that are actually configured.
    env_values = {}
    for role, var in (("browser", "BROWSER"), ("terminal", "TERMINAL"),
                      ("editor", "EDITOR"), ("fileManager", "FILE_MANAGER"),
                      ("mail", "MAILER")):
        entry = entries.get(role)
        if entry and entry.get("binary"):
            env_values[var] = entry["binary"]
    if env_values:
        env_values.setdefault("VISUAL", env_values.get("EDITOR", ""))

    # MIME defaults.  xdg-mime is the freedesktop mechanism; skip it in tests
    # and dry runs so nothing outside the temp tree changes.
    for role in ROLE_ORDER:
        entry = entries.get(role)
        if not entry or not entry.get("desktop"):
            continue
        if entry.get("custom"):
            continue
        for mime in ROLES[role]["mime"]:
            report["mime"][mime] = entry["desktop"]
            if dry_run or os.environ.get("EDOTS_APPS_NO_XDG") == "1":
                continue
            try:
                subprocess.run(
                    ["xdg-mime", "default", entry["desktop"], mime],
                    capture_output=True, text=True, timeout=5, check=False,
                )
            except (OSError, subprocess.SubprocessError) as exc:
                report["warnings"].append(f"xdg-mime {mime}: {exc}")

    # Files.
    targets = {
        "environment": environment_dir() / "10-edots-apps.conf",
        "fish": fish_path(),
    }
    if FILES_APP_READY:
        targets["desktop"] = applications_dir() / "edots-files.desktop"

    env_text = "# Generated by Edots. Edit Settings → Applications instead.\n"
    for key in ("BROWSER", "TERMINAL", "EDITOR", "VISUAL", "FILE_MANAGER", "MAILER"):
        if env_values.get(key):
            env_text += f"{key}={env_values[key]}\n"

    fish_text = "# Generated by Edots. Edit Settings → Applications instead.\n"
    for key in ("BROWSER", "TERMINAL", "EDITOR", "VISUAL", "FILE_MANAGER", "MAILER"):
        if env_values.get(key):
            fish_text += f"set -gx {key} {_fish_quote(env_values[key])}\n"

    contents = {
        "environment": env_text,
        "fish": fish_text,
    }
    if FILES_APP_READY:
        contents["desktop"] = _desktop_file_text(entries.get("fileManager") or {})

    if not dry_run:
        backup(list(targets.values()))
        for name, path in targets.items():
            text = contents[name]
            path.parent.mkdir(parents=True, exist_ok=True)
            try:
                old = path.read_text(encoding="utf-8") if path.exists() else ""
            except OSError:
                old = ""
            if old != text:
                fd, tmp = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
                with os.fdopen(fd, "w", encoding="utf-8") as fh:
                    fh.write(text)
                os.replace(tmp, path)
                report["changed"].append(str(path))

    report["env"] = env_values
    if not quiet:
        if dry_run:
            print("Dry run — nothing written.")
        for path in report["changed"]:
            print(f"updated  {path}")
        for mime, desktop in report["mime"].items():
            print(f"mime     {mime} → {desktop}")
        for warning in report["warnings"]:
            print(f"warning  {warning}", file=sys.stderr)
    return report

# ───────────────────────────── commands ─────────────────────────────


def cmd_scan(args) -> int:
    index = load_index(refresh=args.refresh, lang=args.lang)
    if args.json:
        print(json.dumps(index, ensure_ascii=False))
    else:
        print(f"{len(index.get('apps') or [])} desktop entries")
        print(index_path())
    return 0


def cmd_list(args) -> int:
    index = load_index()
    apps = apps_for_role(index.get("apps") or [], args.role, include_all=args.all)
    if args.json:
        print(json.dumps(apps, ensure_ascii=False))
    else:
        for app in apps:
            print(f"{app['id']:<48} {app['name']}")
    return 0


def cmd_get(args) -> int:
    data = load_apps()
    entry = data.get(args.role)
    if not isinstance(entry, dict):
        index = load_index()
        app = detect_role(index.get("apps") or [], args.role)
        entry = build_entry(app) if app else None
    if args.json:
        print(json.dumps(entry or {}, ensure_ascii=False))
    elif entry:
        print(entry.get("desktop") or entry.get("exec") or "")
        print(entry.get("name") or "")
    else:
        print("")
    return 0 if entry else 1


def cmd_set(args) -> int:
    if args.role not in ROLES:
        print(f"unknown role: {args.role}", file=sys.stderr)
        return 2
    index = load_index(refresh=True)
    apps = index.get("apps") or []
    entry = entry_from_desktop(apps, args.desktop)
    if not entry:
        # A plain command is allowed too: apps.py set editor "nvim %F"
        entry = custom_entry(args.desktop)
    data = load_apps()
    data[args.role] = entry
    save_apps(data)
    sync_legacy(data, index)
    report = apply(dry_run=args.dry_run, quiet=args.quiet)
    if args.json:
        print(json.dumps({"role": args.role, "entry": entry, "apply": report},
                         ensure_ascii=False))
    elif not args.quiet:
        print(f"{args.role}: {entry.get('name')} ({entry.get('desktop') or entry.get('exec')})")
    return 0


def cmd_unset(args) -> int:
    if args.role not in ROLES:
        print(f"unknown role: {args.role}", file=sys.stderr)
        return 2
    data = load_apps()
    existed = args.role in data
    data.pop(args.role, None)
    index = load_index()
    save_apps(data)
    sync_legacy(data, index)
    report = apply(dry_run=args.dry_run, quiet=args.quiet)
    if args.json:
        print(json.dumps({"role": args.role, "removed": existed, "apply": report},
                         ensure_ascii=False))
    elif not args.quiet:
        print(f"{args.role}: automatic detection")
    return 0


def cmd_detect(args) -> int:
    index = load_index()
    entries = detect_all(index.get("apps") or [])
    if args.json:
        print(json.dumps(entries, ensure_ascii=False))
    else:
        for role in ROLE_ORDER:
            entry = entries.get(role)
            if entry:
                print(f"{role:<14} {entry.get('name')}  ({entry.get('desktop') or entry.get('exec')})")
    return 0


def cmd_apply(args) -> int:
    report = apply(dry_run=args.dry_run, quiet=args.quiet)
    if args.json:
        print(json.dumps(report, ensure_ascii=False))
    return 0


def cmd_resolve(args) -> int:
    data = load_apps()
    entry = data.get(args.role)
    if not isinstance(entry, dict):
        index = load_index()
        app = detect_role(index.get("apps") or [], args.role)
        entry = build_entry(app) if app else None
    if not entry:
        print("", file=sys.stderr)
        return 1
    argv = expand_exec(entry)
    if args.json:
        print(json.dumps({"role": args.role, "entry": entry, "argv": argv},
                         ensure_ascii=False))
    else:
        print(shlex.join(argv))
    return 0


def choose_role(target: str) -> tuple[str | None, bool]:
    """Return (role, is_url) for a path or URL."""
    parsed = urlparse(target)
    if parsed.scheme in {"http", "https", "ftp", "ftps"}:
        return "browser", True
    if parsed.scheme == "mailto":
        return "mail", True
    if parsed.scheme == "file":
        target = parsed.path
    path = Path(target).expanduser()
    if path.is_dir():
        return "fileManager", False
    mime = mime_for_path(path)
    return role_for_mime(mime), False


def _entry_for_role(data: dict, index: dict, role: str) -> dict | None:
    entry = data.get(role)
    if isinstance(entry, dict) and (entry.get("desktop") or entry.get("exec")):
        return entry
    app = detect_role(index.get("apps") or [], role)
    return build_entry(app) if app else None


def cmd_open(args) -> int:
    target = args.target
    if not target:
        print("usage: apps.py open <path|url>", file=sys.stderr)
        return 2
    role, is_url = choose_role(target)
    data = load_apps()
    index = load_index()
    entry = _entry_for_role(data, index, role) if role else None
    if entry:
        # Never recurse through Edots Files itself while the app is absent.
        edots_files_entry = entry.get("desktop") == "edots-files.desktop"
        edots_files_missing = FILES_APP_READY and files_binary_path() is None
        if edots_files_entry and (os.environ.get("EDOTS_APPS_NO_EDOTS_FILES") == "1"
                                  or edots_files_missing):
            entry = None
        elif edots_files_entry and FILES_APP_READY and not is_url:
            pid = launch_files_app(target)
            if args.json:
                print(json.dumps({"ok": pid > 0, "role": role, "entry": entry,
                                  "pid": pid}, ensure_ascii=False))
            return 0 if pid else 1
        else:
            pid = launch_entry(entry, target, as_url=is_url)
            if args.json:
                print(json.dumps({"ok": pid > 0, "role": role, "entry": entry, "pid": pid},
                                 ensure_ascii=False))
            return 0 if pid else 1

    # Fall back to the freedesktop default for this MIME.
    mime = "inode/directory" if not is_url and Path(target).expanduser().is_dir() else (
        "text/html" if is_url and role == "browser" else mime_for_path(Path(target).expanduser()))
    desktop = mimeapps_default(mime)
    if desktop == "edots-files.desktop" and not FILES_APP_READY:
        desktop = None
    if desktop:
        app = _find_desktop(index.get("apps") or [], desktop)
        if app and not (app["id"] == "edots-files.desktop"
                        and os.environ.get("EDOTS_APPS_NO_EDOTS_FILES") == "1"):
            if (app["id"] == "edots-files.desktop" and FILES_APP_READY
                    and not is_url):
                pid = launch_files_app(target)
            else:
                pid = launch_entry(build_entry(app), target, as_url=is_url)
            if args.json:
                print(json.dumps({"ok": pid > 0, "role": role, "entry": build_entry(app),
                                  "pid": pid, "fallback": "mimeapps"}, ensure_ascii=False))
            return 0 if pid else 1

    # Last resort: gio (GLib, not KDE/GTK-specific), then xdg-open.
    for argv in (["gio", "open", target], ["xdg-open", target]):
        if shutil.which(argv[0]):
            pid = _run(argv)
            if args.json:
                print(json.dumps({"ok": pid > 0, "role": role, "fallback": argv[0],
                                  "pid": pid}, ensure_ascii=False))
            return 0 if pid else 1
    print(f"apps: no handler for {target}", file=sys.stderr)
    return 1


def cmd_files(args) -> int:
    target = args.path or str(HOME)
    if FILES_APP_READY:
        pid = launch_files_app(target)
        if getattr(args, "json", False):
            print(json.dumps({"ok": pid > 0, "app": "edots-files",
                              "path": target, "pid": pid}, ensure_ascii=False))
        return 0 if pid else 1
    # Old behaviour while the app is unavailable: use the configured file
    # manager / freedesktop default.
    args.target = target
    return cmd_open(args)


def cmd_term(args) -> int:
    data = load_apps()
    index = load_index()
    entry = _entry_for_role(data, index, "terminal")
    if not entry:
        print("apps: no terminal configured", file=sys.stderr)
        return 1
    command = list(args.command or [])
    if command and command[0] == "--":
        command = command[1:]
    pid = launch_terminal(entry, command or None)
    return 0 if pid else 1


def cmd_browse(args) -> int:
    data = load_apps()
    index = load_index()
    entry = _entry_for_role(data, index, "browser")
    if not entry:
        print("apps: no browser configured", file=sys.stderr)
        return 1
    pid = launch_entry(entry, args.url or None, as_url=bool(args.url))
    return 0 if pid else 1


def cmd_status(args) -> int:
    data = load_apps()
    index = load_index()
    apps = index.get("apps") or []
    detected = detect_all(apps)
    rows = []
    for role in ROLE_ORDER:
        entry = data.get(role)
        custom = bool(isinstance(entry, dict) and entry.get("custom"))
        configured = isinstance(entry, dict) and bool(entry.get("desktop") or entry.get("exec"))
        active = entry if configured else detected.get(role)
        rows.append({
            "role": role,
            "label": ROLES[role]["label"],
            "source": "custom" if custom else ("configured" if configured else "auto"),
            "entry": active or {},
        })
    if args.json:
        print(json.dumps({"apps": rows}, ensure_ascii=False))
        return 0
    for row in rows:
        entry = row["entry"]
        name = entry.get("name") or "—"
        ident = entry.get("desktop") or entry.get("exec") or ""
        print(f"{row['role']:<14} {name:<28} {row['source']:<10} {ident}")
    return 0


def cmd_roles(args) -> int:
    data = {}
    for role, spec in ROLES.items():
        data[role] = {
            "label": spec["label"],
            "categories": spec["categories"],
            "mime": spec["mime"],
            "legacy": spec["legacy"],
        }
    if args.json:
        print(json.dumps(data, ensure_ascii=False))
    else:
        for role, spec in data.items():
            print(f"{role:<14} {spec['label']}")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="apps.py", description="Edots default applications")
    sub = parser.add_subparsers(dest="cmd")

    p = sub.add_parser("scan", help="scan installed desktop entries")
    p.add_argument("--json", action="store_true")
    p.add_argument("--refresh", action="store_true")
    p.add_argument("--lang")
    p.set_defaults(func=cmd_scan)

    p = sub.add_parser("list", help="list apps for a role")
    p.add_argument("--role", required=True, choices=ROLE_ORDER)
    p.add_argument("--all", action="store_true")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_list)

    p = sub.add_parser("get", help="show the app for a role")
    p.add_argument("role", choices=ROLE_ORDER)
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_get)

    p = sub.add_parser("set", help="choose an app for a role")
    p.add_argument("role", choices=ROLE_ORDER)
    p.add_argument("desktop", help="desktop id, or a command for a custom app")
    p.add_argument("--dry-run", action="store_true")
    p.add_argument("--json", action="store_true")
    p.add_argument("--quiet", action="store_true")
    p.set_defaults(func=cmd_set)

    p = sub.add_parser("unset", help="fall back to automatic detection for a role")
    p.add_argument("role", choices=ROLE_ORDER)
    p.add_argument("--dry-run", action="store_true")
    p.add_argument("--json", action="store_true")
    p.add_argument("--quiet", action="store_true")
    p.set_defaults(func=cmd_unset)

    p = sub.add_parser("apply", help="apply apps.json to the system")
    p.add_argument("--dry-run", action="store_true")
    p.add_argument("--json", action="store_true")
    p.add_argument("--quiet", action="store_true")
    p.set_defaults(func=cmd_apply)

    p = sub.add_parser("detect", help="detect the best app for every role")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_detect)

    p = sub.add_parser("resolve", help="print the command for a role")
    p.add_argument("role", choices=ROLE_ORDER)
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_resolve)

    p = sub.add_parser("open", help="open a file, folder or URL")
    p.add_argument("target")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_open)

    p = sub.add_parser("files", help="open a folder in the file manager")
    p.add_argument("path", nargs="?")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_files)

    p = sub.add_parser("term", help="open the terminal")
    p.add_argument("command", nargs=argparse.REMAINDER)
    p.set_defaults(func=cmd_term)

    p = sub.add_parser("browse", help="open the browser")
    p.add_argument("url", nargs="?")
    p.set_defaults(func=cmd_browse)

    p = sub.add_parser("status", help="configured and detected app for every role")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_status)

    p = sub.add_parser("roles", help="list roles")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_roles)

    return parser


def main(argv=None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    if not getattr(args, "cmd", None):
        args.json = False
        return cmd_status(args)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
