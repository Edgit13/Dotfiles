#!/usr/bin/env python3
"""filesd.py — the small, long-lived backend behind Edots Files.

The QML window talks to this process with newline-delimited JSON, so a large
directory never blocks the UI and a navigation that is no longer wanted can be
cancelled.  The protocol is intentionally tiny:

  → {"id": 1, "cmd": "list", "path": "/home", "showHidden": false,
     "sort": "name", "desc": false, "dirsFirst": true, "query": ""}
  ← {"id": 1, "event": "start", "path": "...", "parent": "...",
     "home": "...", "select": "", "places": [...]}
  ← {"id": 1, "event": "batch", "entries": [...]}
  ← {"id": 1, "event": "done", "total": 42, "shown": 42, "truncated": false}
  ← {"id": 1, "event": "cancelled"}
  ← {"id": 1, "event": "error", "error": "..."}

  → {"cmd": "cancel", "id": 1}
  → {"cmd": "watch", "path": "/home"}
  ← {"event": "changed", "path": "/home"}
  → {"cmd": "thumb", "path": "/home/a.jpg", "size": 320}
  ← {"event": "thumb", "path": "/home/a.jpg", "source": "file:///...", "ok": true}

Everything is standard library.  Thumbnails use whichever of magick, ffmpeg or
pdftoppm is installed; when none handles a file the UI simply keeps its icon.
"""

from __future__ import annotations

import hashlib
import json
import os
import queue
import select
import shutil
import stat
import struct
import subprocess
import sys
import threading
import time
from pathlib import Path

HOME = Path.home()
BATCH_SIZE = 256
MAX_ENTRIES = 20000
THUMB_SIZE = 320
THUMB_WORKERS = 2

IMAGE_EXT = {
    "jpg", "jpeg", "png", "gif", "webp", "bmp", "svg", "avif", "heic",
    "heif", "tif", "tiff", "ico", "jxl",
}
VIDEO_EXT = {
    "mp4", "mkv", "webm", "mov", "avi", "m4v", "mpg", "mpeg", "ogv", "3gp",
}
AUDIO_EXT = {
    "mp3", "flac", "ogg", "oga", "opus", "wav", "m4a", "aac", "wma", "mid",
}
ARCHIVE_EXT = {
    "zip", "tar", "gz", "bz2", "xz", "zst", "7z", "rar", "iso", "deb", "rpm",
    "apk", "jar", "lz4", "lz",
}
SHEET_EXT = {"ods", "xlsx", "xls", "csv", "tsv"}
SLIDE_EXT = {"odp", "pptx", "ppt"}
CODE_EXT = {
    "py", "js", "mjs", "cjs", "ts", "tsx", "jsx", "c", "h", "cc", "cpp",
    "hpp", "rs", "go", "java", "kt", "kts", "sh", "bash", "zsh", "fish",
    "lua", "qml", "css", "scss", "sass", "html", "htm", "sql", "php", "rb",
    "swift", "vim", "el", "hs", "ml", "clj", "ex", "exs", "zig", "nix",
    "yaml", "yml", "toml", "json", "xml", "desktop",
}
TEXT_EXT = {
    "txt", "md", "markdown", "rst", "log", "ini", "conf", "cfg", "env",
    "service", "rules", "license", "readme", "diff", "patch",
}
FONT_EXT = {"ttf", "otf", "woff", "woff2", "ttc"}

_out_lock = threading.Lock()
_cancel_lock = threading.Lock()
_cancels: dict[int, threading.Event] = {}
_current_list: int | None = None
_watch_lock = threading.Lock()
_watcher: "Watcher | None" = None
_thumb_queue: "queue.Queue[dict | None]" = queue.Queue(maxsize=96)
_shutting_down = threading.Event()


# ───────────────────────────── plumbing ─────────────────────────────


def emit(payload: dict) -> None:
    line = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    with _out_lock:
        sys.stdout.write(line + "\n")
        sys.stdout.flush()


def cache_home() -> Path:
    return Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache")


def thumb_dir() -> Path:
    path = cache_home() / "edots" / "thumbs"
    path.mkdir(parents=True, exist_ok=True)
    return path


def _event_for(request_id: int) -> threading.Event:
    event = threading.Event()
    with _cancel_lock:
        old = _cancels.get(request_id)
        if old is not None:
            old.set()
        _cancels[request_id] = event
    return event


def cancel(request_id: int) -> None:
    with _cancel_lock:
        event = _cancels.get(request_id)
    if event is not None:
        event.set()


def _forget(request_id: int) -> None:
    with _cancel_lock:
        _cancels.pop(request_id, None)


# ───────────────────────────── listing ─────────────────────────────


def classify(name: str, is_dir: bool, is_link: bool, executable: bool = False) -> str:
    if is_link:
        return "dir" if is_dir else "link"
    if is_dir:
        return "dir"
    ext = name.rsplit(".", 1)[-1].lower() if "." in name else ""
    if ext in IMAGE_EXT:
        return "image"
    if ext in VIDEO_EXT:
        return "video"
    if ext in AUDIO_EXT:
        return "audio"
    if ext == "pdf":
        return "pdf"
    if ext in ARCHIVE_EXT:
        return "archive"
    if ext in SHEET_EXT:
        return "sheet"
    if ext in SLIDE_EXT:
        return "slides"
    if ext in FONT_EXT:
        return "font"
    if ext in CODE_EXT:
        return "code"
    if ext in TEXT_EXT:
        return "text"
    if executable:
        return "executable"
    return "file"


def entry_info(entry: os.DirEntry) -> dict:
    """One JSON-safe directory entry.  Never raises for a broken entry."""
    info = {
        "name": entry.name,
        "path": entry.path,
        "isDir": False,
        "isLink": entry.is_symlink(),
        "hidden": entry.name.startswith("."),
        "size": 0,
        "mtime": 0,
        "mode": "",
        "kind": "file",
        "ext": "",
        "broken": False,
        "error": "",
    }
    try:
        st = entry.stat(follow_symlinks=False)
    except OSError as exc:
        info["error"] = str(exc)
        return info

    info["size"] = 0 if stat.S_ISDIR(st.st_mode) else st.st_size
    info["mtime"] = int(st.st_mtime * 1000)
    info["mode"] = stat.filemode(st.st_mode)

    is_dir = stat.S_ISDIR(st.st_mode)
    if info["isLink"]:
        try:
            target = entry.stat(follow_symlinks=True)
            is_dir = stat.S_ISDIR(target.st_mode)
            info["size"] = 0 if is_dir else target.st_size
            info["mtime"] = int(target.st_mtime * 1000)
        except OSError:
            info["broken"] = True
            is_dir = False

    info["isDir"] = is_dir
    info["kind"] = classify(
        entry.name,
        is_dir,
        info["isLink"] and not info["broken"],
        bool(st.st_mode & 0o111),
    )
    if "." in entry.name and not entry.name.startswith("."):
        info["ext"] = entry.name.rsplit(".", 1)[-1].lower()
    return info


def _sort_value(entry: dict, sort: str):
    if sort == "size":
        return (0 if entry["isDir"] else 1, entry["size"], entry["name"].casefold())
    if sort == "modified":
        return (0 if entry["isDir"] else 1, entry["mtime"], entry["name"].casefold())
    if sort == "type":
        return (entry["kind"], entry["name"].casefold())
    return entry["name"].casefold()


def sort_entries(entries: list[dict], sort: str, desc: bool, dirs_first: bool) -> list[dict]:
    key = lambda entry: _sort_value(entry, sort)
    if dirs_first:
        dirs = [entry for entry in entries if entry["isDir"]]
        files = [entry for entry in entries if not entry["isDir"]]
        dirs.sort(key=key, reverse=desc)
        files.sort(key=key, reverse=desc)
        return dirs + files
    return sorted(entries, key=key, reverse=desc)


def resolve_target(raw: str) -> tuple[Path | None, str, str]:
    """Return (directory, select_path, error).  A file means its parent."""
    text = os.path.expanduser(str(raw or HOME))
    if not text:
        text = str(HOME)
    target = Path(text)
    try:
        target = target.resolve(strict=False)
    except OSError:
        pass
    try:
        if target.exists() and not target.is_dir():
            return target.parent, str(target), ""
    except OSError:
        return None, "", f"Cannot access {target}"
    if not target.is_dir():
        return None, "", f"Not a directory: {target}"
    return target, "", ""


def build_listing(directory: Path, select: str, show_hidden: bool, query: str,
                  sort: str, desc: bool, dirs_first: bool,
                  limit: int = MAX_ENTRIES) -> dict:
    needle = query.casefold().strip()
    entries: list[dict] = []
    try:
        with os.scandir(directory) as iterator:
            for entry in iterator:
                if not show_hidden and entry.name.startswith("."):
                    continue
                if needle and needle not in entry.name.casefold():
                    continue
                entries.append(entry_info(entry))
    except OSError as exc:
        return {"error": str(exc), "entries": [], "total": 0, "shown": 0,
                "truncated": False}

    entries = sort_entries(entries, sort, desc, dirs_first)
    total = len(entries)
    truncated = total > limit
    if truncated:
        entries = entries[:limit]
    return {
        "entries": entries,
        "total": total,
        "shown": len(entries),
        "truncated": truncated,
        "error": "",
        "select": select,
    }


def places() -> list[dict]:
    """User directories and a few useful mounts, resolved in the backend."""
    values: dict[str, Path] = {}
    config = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
    user_dirs = config / "user-dirs.dirs"
    keys = {
        "XDG_DESKTOP_DIR": "desktop",
        "XDG_DOCUMENTS_DIR": "documents",
        "XDG_DOWNLOAD_DIR": "downloads",
        "XDG_MUSIC_DIR": "music",
        "XDG_PICTURES_DIR": "pictures",
        "XDG_VIDEOS_DIR": "videos",
        "XDG_TEMPLATES_DIR": "templates",
        "XDG_PUBLICSHARE_DIR": "public",
    }
    try:
        for line in user_dirs.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, raw = line.split("=", 1)
            key = key.strip()
            if key not in keys:
                continue
            raw = raw.strip().strip('"')
            raw = raw.replace("$HOME", str(HOME)).replace("${HOME}", str(HOME))
            path = Path(os.path.expandvars(raw)).expanduser()
            if path.is_dir():
                values[keys[key]] = path
    except OSError:
        pass

    defaults = {
        "desktop": HOME / "Desktop",
        "documents": HOME / "Documents",
        "downloads": HOME / "Downloads",
        "music": HOME / "Music",
        "pictures": HOME / "Pictures",
        "videos": HOME / "Videos",
    }
    for key, path in defaults.items():
        values.setdefault(key, path)

    labels = {
        "home": "Home", "desktop": "Desktop", "documents": "Documents",
        "downloads": "Downloads", "music": "Music", "pictures": "Pictures",
        "videos": "Videos", "trash": "Trash", "root": "Root",
    }
    rows = [{"key": "home", "label": labels["home"], "path": str(HOME), "icon": "home"}]
    for key in ("desktop", "documents", "downloads", "music", "pictures", "videos"):
        path = values.get(key)
        if path and path.is_dir():
            rows.append({"key": key, "label": labels[key], "path": str(path),
                         "icon": key})
    trash = HOME / ".local" / "share" / "Trash" / "files"
    if trash.is_dir():
        rows.append({"key": "trash", "label": labels["trash"], "path": str(trash),
                     "icon": "trash"})
    rows.append({"key": "root", "label": labels["root"], "path": "/", "icon": "root"})

    seen = {row["path"] for row in rows}
    try:
        mounts = Path("/proc/mounts").read_text(encoding="utf-8", errors="replace")
    except OSError:
        mounts = ""
    for line in mounts.splitlines():
        parts = line.split()
        if len(parts) < 2:
            continue
        mount = parts[1].replace("\\040", " ")
        if not mount.startswith(("/media/", "/run/media/", "/mnt/")):
            continue
        if mount in seen or not Path(mount).is_dir():
            continue
        seen.add(mount)
        rows.append({"key": "mount:" + mount, "label": Path(mount).name or mount,
                     "path": mount, "icon": "drive"})
        if len(rows) > 24:
            break
    return rows


def _list_worker(request_id: int, directory: Path, select: str, show_hidden: bool,
                 query: str, sort: str, desc: bool, dirs_first: bool,
                 cancelled: threading.Event) -> None:
    try:
        if cancelled.is_set():
            emit({"id": request_id, "event": "cancelled"})
            return
        result = build_listing(directory, select, show_hidden, query, sort, desc,
                               dirs_first)
        if cancelled.is_set():
            emit({"id": request_id, "event": "cancelled"})
            return
        if result["error"]:
            emit({"id": request_id, "event": "error", "error": result["error"]})
            return
        entries = result["entries"]
        for start in range(0, len(entries), BATCH_SIZE):
            if cancelled.is_set():
                emit({"id": request_id, "event": "cancelled"})
                return
            emit({"id": request_id, "event": "batch",
                  "entries": entries[start:start + BATCH_SIZE]})
        emit({
            "id": request_id,
            "event": "done",
            "total": result["total"],
            "shown": result["shown"],
            "truncated": result["truncated"],
        })
    except Exception as exc:  # never kill the daemon for one bad directory
        emit({"id": request_id, "event": "error", "error": str(exc)})
    finally:
        _forget(request_id)


# ───────────────────────────── thumbnails ─────────────────────────────


def _thumb_path(source: Path, size: int) -> tuple[Path, str]:
    try:
        st = source.stat()
    except OSError:
        st = None
    key = hashlib.sha1(
        f"{source}\0{st.st_mtime_ns if st else 0}\0{st.st_size if st else 0}\0{size}"
        .encode("utf-8", "surrogateescape")
    ).hexdigest()[:24]
    return thumb_dir() / key, str(source)


def _run_thumb(argv: list[str], timeout: float = 20) -> bool:
    try:
        result = subprocess.run(
            argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=timeout, check=False,
        )
        return result.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def make_thumb(source: Path, size: int = THUMB_SIZE) -> Path | None:
    if not source.is_file():
        return None
    dest, _ = _thumb_path(source, size)
    for ext in (".jpg", ".png", ".webp"):
        existing = dest.with_suffix(ext)
        if existing.is_file() and existing.stat().st_size > 0:
            return existing

    kind = classify(source.name, False, False)
    if kind == "image":
        if shutil.which("magick"):
            out = dest.with_suffix(".jpg")
            if _run_thumb(["magick", str(source), "-auto-orient", "-thumbnail",
                           f"{size}x{size}", str(out)]) and out.is_file():
                return out
        if shutil.which("convert"):
            out = dest.with_suffix(".jpg")
            if _run_thumb(["convert", str(source), "-auto-orient", "-thumbnail",
                           f"{size}x{size}", str(out)]) and out.is_file():
                return out
    if kind == "pdf" and shutil.which("pdftoppm"):
        out = dest.with_suffix(".png")
        prefix = str(out.with_suffix(""))
        if _run_thumb(["pdftoppm", "-f", "1", "-l", "1", "-singlefile",
                       "-scale-to", str(size), "-png", str(source), prefix]):
            if out.is_file():
                return out
    if kind in {"image", "video"} and shutil.which("ffmpeg"):
        out = dest.with_suffix(".jpg")
        filters = (f"scale={size}:{size}:force_original_aspect_ratio=decrease")
        args = ["ffmpeg", "-y", "-v", "error"]
        if kind == "video":
            args += ["-ss", "1"]
        args += ["-i", str(source), "-frames:v", "1", "-vf", filters,
                 "-q:v", "4", str(out)]
        if _run_thumb(args) and out.is_file():
            return out
    return None


def _thumb_worker() -> None:
    while True:
        request = _thumb_queue.get()
        if request is None:
            return
        path = request.get("path") or ""
        size = int(request.get("size") or THUMB_SIZE)
        if not path:
            continue
        try:
            thumb = make_thumb(Path(path), size)
            emit({"event": "thumb", "path": path,
                  "source": thumb.as_uri() if thumb else "",
                  "ok": bool(thumb)})
        except Exception as exc:
            emit({"event": "thumb", "path": path, "source": "",
                  "ok": False, "error": str(exc)})


def request_thumb(path: str, size: int) -> None:
    try:
        _thumb_queue.put_nowait({"path": path, "size": size})
    except queue.Full:
        # The UI treats an empty source as "checked, no picture" and will not
        # ask again for this view.  Better than an unbounded queue.
        emit({"event": "thumb", "path": path, "source": "", "ok": False,
              "dropped": True})


# ───────────────────────────── watching ─────────────────────────────


IN_CREATE = 0x00000100
IN_DELETE = 0x00000200
IN_MOVED_FROM = 0x00000040
IN_MOVED_TO = 0x00000080
IN_ATTRIB = 0x00000004
IN_MODIFY = 0x00000002
IN_CLOSE_WRITE = 0x00000008
IN_DELETE_SELF = 0x00000400
IN_MOVE_SELF = 0x00000800
IN_ONLYDIR = 0x01000000
IN_IGNORED = 0x00008000
WATCH_MASK = (IN_CREATE | IN_DELETE | IN_MOVED_FROM | IN_MOVED_TO | IN_ATTRIB
              | IN_MODIFY | IN_CLOSE_WRITE | IN_DELETE_SELF | IN_MOVE_SELF
              | IN_ONLYDIR)


class Watcher(threading.Thread):
    """Directory watcher: inotify when the kernel gives us a descriptor,
    a cheap mtime poll otherwise.  One watcher at a time is enough for one
    visible directory."""

    daemon = True

    def __init__(self, path: Path):
        super().__init__(name="filesd-watch")
        self.path = path
        self.stop_event = threading.Event()
        self.fd = -1

    def stop(self) -> None:
        self.stop_event.set()
        if self.fd >= 0:
            try:
                os.close(self.fd)
            except OSError:
                pass
            self.fd = -1

    def _notify(self) -> None:
        emit({"event": "changed", "path": str(self.path)})

    def run(self) -> None:
        if self._inotify():
            return
        self._poll()

    def _inotify(self) -> bool:
        try:
            import ctypes

            libc = ctypes.CDLL("libc.so.6", use_errno=True)
            fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
            if fd < 0:
                return False
            wd = libc.inotify_add_watch(fd, os.fsencode(str(self.path)), WATCH_MASK)
            if wd < 0:
                os.close(fd)
                return False
            self.fd = fd
        except Exception:
            return False

        last = 0.0
        try:
            while not self.stop_event.is_set():
                try:
                    ready, _, _ = select.select([self.fd], [], [], 0.4)
                except (OSError, ValueError):
                    break
                if self.stop_event.is_set():
                    break
                if not ready:
                    continue
                try:
                    data = os.read(self.fd, 65536)
                except BlockingIOError:
                    continue
                except OSError:
                    break
                if not data:
                    break
                gone = False
                offset = 0
                while offset + 16 <= len(data):
                    _wd, mask, _cookie, length = struct.unpack_from("iIII", data, offset)
                    offset += 16 + length
                    if mask & (IN_IGNORED | IN_DELETE_SELF | IN_MOVE_SELF):
                        gone = True
                now = time.monotonic()
                if now - last >= 0.15:
                    last = now
                    self._notify()
                if gone:
                    # The watched directory itself went away or moved.
                    break
        finally:
            self.stop()
        return True

    def _poll(self) -> None:
        last = -1
        while not self.stop_event.wait(1.0):
            try:
                stamp = self.path.stat().st_mtime_ns
            except OSError:
                self._notify()
                return
            if stamp != last:
                if last != -1:
                    self._notify()
                last = stamp


def set_watch(path: Path) -> None:
    global _watcher
    with _watch_lock:
        if _watcher is not None:
            _watcher.stop()
            _watcher = None
        if _shutting_down.is_set() or not path.is_dir():
            return
        _watcher = Watcher(path)
        _watcher.start()


# ───────────────────────────── main loop ─────────────────────────────


def _start_list(msg: dict) -> None:
    global _current_list
    request_id = int(msg.get("id") or 0)
    if not request_id:
        return
    with _cancel_lock:
        if _current_list is not None and _current_list != request_id:
            old = _cancels.get(_current_list)
            if old is not None:
                old.set()
        _current_list = request_id
    cancelled = _event_for(request_id)

    directory, select, error = resolve_target(msg.get("path") or "")
    if error or directory is None:
        emit({"id": request_id, "event": "error", "error": error or "No directory"})
        _forget(request_id)
        return

    emit({
        "id": request_id,
        "event": "start",
        "path": str(directory),
        "parent": str(directory.parent),
        "home": str(HOME),
        "select": select,
        "places": places(),
    })
    thread = threading.Thread(
        target=_list_worker,
        args=(request_id, directory, select,
              bool(msg.get("showHidden")), str(msg.get("query") or ""),
              str(msg.get("sort") or "name"), bool(msg.get("desc")),
              msg.get("dirsFirst", True) is not False, cancelled),
        name="filesd-list",
        daemon=True,
    )
    thread.start()


def handle(msg: dict) -> None:
    cmd = str(msg.get("cmd") or "")
    if cmd == "list":
        _start_list(msg)
    elif cmd == "cancel":
        cancel(int(msg.get("id") or 0))
    elif cmd == "watch":
        directory, _, error = resolve_target(msg.get("path") or "")
        if not error and directory is not None:
            set_watch(directory)
    elif cmd == "thumb":
        request_thumb(str(msg.get("path") or ""), int(msg.get("size") or THUMB_SIZE))
    elif cmd == "ping":
        emit({"event": "pong"})
    elif cmd == "shutdown":
        _shutting_down.set()
    else:
        emit({"event": "error", "error": f"unknown command: {cmd}"})


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8", line_buffering=True)
    except AttributeError:
        pass
    for _ in range(THUMB_WORKERS):
        threading.Thread(target=_thumb_worker, name="filesd-thumb", daemon=True).start()
    try:
        for line in sys.stdin:
            line = line.strip()
            if not line:
                continue
            try:
                msg = json.loads(line)
            except json.JSONDecodeError as exc:
                emit({"event": "error", "error": f"bad json: {exc}"})
                continue
            if isinstance(msg, dict):
                handle(msg)
    except (KeyboardInterrupt, BrokenPipeError):
        pass
    finally:
        _shutting_down.set()
        with _watch_lock:
            if _watcher is not None:
                _watcher.stop()
        for _ in range(THUMB_WORKERS):
            try:
                _thumb_queue.put_nowait(None)
            except queue.Full:
                pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
