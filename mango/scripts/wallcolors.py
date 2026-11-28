#!/usr/bin/env python3
import argparse
import configparser
import colorsys
import fcntl
import json
import logging
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

# The native palette engine lives next to this file (mango/scripts/palette.py).
# Keep wallcolors usable even on an older install where it is still missing.
try:
    from palette import VARIANTS as PALETTE_VARIANTS
    from palette import build_scheme as native_scheme
    from palette import scheme_from_image as native_scheme_from_image
except ImportError:  # pragma: no cover - old partial installs
    PALETTE_VARIANTS = ("tonal",)
    native_scheme = None
    native_scheme_from_image = None

HOME = Path.home()
CONFIG = HOME / ".config"

MANGO_DIR = CONFIG / "mango"
MANGO_COLORS_JSON = MANGO_DIR / "colors.json"
WALLPAPER_PALETTE_JSON = MANGO_DIR / "colors-wallpaper.json"
WALLPAPER_PALETTE_LIGHT_JSON = MANGO_DIR / "colors-wallpaper-light.json"
NOTHING_PALETTE_JSON = MANGO_DIR / "colors-nothing.json"
WALLCOLORS_MODE_FILE = MANGO_DIR / "wallcolors-mode"
MANGO_SWAYLOCK_COLORS = MANGO_DIR / "swaylock" / "colors.conf"
SWAYLOCK_TARGET_WALLPAPER = CONFIG / "swaylock" / "current-wallpaper"
KITTY_COLORS_CONF = CONFIG / "kitty" / "kitty-colors.conf"
GHOSTTY_COLORS_CONF = CONFIG / "ghostty" / "ghostty-colors.conf"
QUICKSHELL_COLORS_JSON = CONFIG / "quickshell" / "config" / "colors.json"
QUICKSHELL_LINEAR_JSON = CONFIG / "quickshell" / "config" / "colors-linear.json"
QUICKSHELL_THEME_JSON = CONFIG / "quickshell" / "config" / "theme.json"
QUICKSHELL_WALLPAPER_FILE = CONFIG / "quickshell" / "config" / "current-wallpaper.txt"
DOCK_COLORS_JSON = CONFIG / "quickshell" / "config" / "dock-colors.json"
ROFI_COLORS_RASI = CONFIG / "rofi" / "colors.rasi"
SWAYNC_COLORS_CSS = CONFIG / "swaync" / "colors.css"
GTK4_COLORS_CSS = CONFIG / "gtk-4.0" / "gtk-colors.css"
GTK3_COLORS_CSS = CONFIG / "gtk-3.0" / "gtk-colors.css"
FISH_COLORS_FISH = CONFIG / "fish" / "fish-colors.fish"
FIREFOX_COLORS_CSS = CONFIG / "firefox-colors.css"
KDEGLOBALS = CONFIG / "kdeglobals"
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
THEME_LOCK = RUNTIME_DIR / "edots-wallcolors.lock"

KDE_COLOR_SCHEME = HOME / ".local/share/color-schemes/Edots-Wallpaper.colors"
LOG_FILE = HOME / "wallcolours.log"

logging.basicConfig(
    level=logging.INFO,
    format="[%(asctime)s] [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
    handlers=[logging.FileHandler(LOG_FILE, encoding="utf-8"), logging.StreamHandler(sys.stdout)],
)


def get_matugen_colors(image_path: str, scheme: str = "dark"):
    try:
        result = subprocess.run(
            ["matugen", "image", image_path, "-m", scheme, "--json", "hex", "--quiet", "--source-color-index", "0"],
            capture_output=True,
            text=True,
            timeout=15,
        )
        out = result.stdout.strip()
        if result.returncode != 0 or not out:
            logging.error("matugen rc=%s stderr=%s", result.returncode, result.stderr.strip())
        if out:
            try:
                data = json.loads(out)
                colors = data.get("colors", {})

                def role_hex(name):
                    node = colors.get(name)
                    if isinstance(node, dict):
                        for variant in ("dark", "default", "light"):
                            v = node.get(variant)
                            if isinstance(v, str) and v.startswith("#"):
                                return v
                            if isinstance(v, dict):
                                val = v.get("color") or v.get("hex")
                                if val:
                                    return val
                    return None

                for key in ("primary", "tertiary", "secondary", "source_color"):
                    node = colors.get(key)
                    if isinstance(node, dict):
                        for variant in ("default", "light", "dark"):
                            v = node.get(variant)
                            if isinstance(v, dict) and (v.get("color") or v.get("hex")):
                                return (v.get("color") or v.get("hex")), colors, role_hex
            except Exception:
                pass

            match = re.search(r"#[0-9a-fA-F]{6}", out)
            if match:
                return match.group(0), {}, None
    except Exception as exc:
        logging.error("matugen failed: %s", exc)

    raise SystemExit("Could not extract source color from wallpaper")


def get_source_color(image_path: str) -> str:
    return get_matugen_colors(image_path)[0]


def md3_tokens(role_hex):
    if role_hex is None:
        return {}
    keys = ["primary", "on_primary", "primary_container", "on_primary_container",
            "secondary", "secondary_container", "on_secondary_container",
            "tertiary", "tertiary_container",
            "error", "on_error", "error_container",
            "surface", "on_surface", "on_surface_variant",
            "surface_container_lowest", "surface_container_low", "surface_container",
            "surface_container_high", "surface_container_highest",
            "outline", "outline_variant", "scrim"]
    out = {}
    for k in keys:
        v = role_hex(k)
        if v:
            out[k] = v
    if "on_surface" in out and "surface" in out:
        if hex_to_hls(out["surface"])[1] > 0.5:
            return {}
        out["md3"] = True
    return out


def hex_to_hls(hex_color: str):
    hex_color = hex_color.lstrip("#")
    r, g, b = (int(hex_color[i:i+2], 16) / 255 for i in (0, 2, 4))
    return colorsys.rgb_to_hls(r, g, b)


def hls_to_hex(h, l, s):
    r, g, b = colorsys.hls_to_rgb(h % 1.0, max(0, min(1, l)), max(0, min(1, s)))
    return "#{:02x}{:02x}{:02x}".format(round(r * 255), round(g * 255), round(b * 255))


def hex_to_rgb(hex_str: str):
    hex_str = hex_str.lstrip("#")
    return tuple(int(hex_str[i:i+2], 16) for i in (0, 2, 4))


# ─────────────────── desktop-wide appearance (GTK/libadwaita) ───────────────────

GNOME_ACCENTS = {
    "blue":   "#3584e4",
    "teal":   "#2190a4",
    "green":  "#3a944a",
    "yellow": "#c88800",
    "orange": "#ed5b00",
    "red":    "#e62d42",
    "pink":   "#d56199",
    "purple": "#9141ac",
    "slate":  "#6f8396",
}


def read_theme_setting(key: str, fallback):
    """Read one value from ~/.config/quickshell/config/theme.json (Settings → Appearance)."""
    try:
        data = json.loads(QUICKSHELL_THEME_JSON.read_text(encoding="utf-8"))
        value = data.get(key)
        return value if value is not None else fallback
    except (OSError, json.JSONDecodeError):
        return fallback


def linear_variant() -> str:
    """Palette character chosen in Settings → Appearance → Palette scheme."""
    value = str(read_theme_setting("paletteScheme", "tonal")).lower()
    return value if value in PALETTE_VARIANTS else "tonal"


def build_linear_palette(wallpaper: str, dark: bool):
    """Native scheme for the Linear design (independent of matugen).

    Linear is deliberately *not* matugen's tonal-spot output: it samples the
    wallpaper, keeps a characteristic accent and derives semantic roles with
    Edots' own associations. The result is cached in colors-linear.json.
    """
    if native_scheme is None:
        return None
    variant = linear_variant()
    try:
        if wallpaper and Path(wallpaper).is_file():
            scheme = native_scheme_from_image(wallpaper, dark=dark, variant=variant)
        else:
            accent = str(read_theme_setting("accent", "#74e7c8") or "#74e7c8")
            scheme = native_scheme(accent, dark=dark, variant=variant, source="accent")
        scheme["engine"] = "edots-palette"
        return scheme
    except Exception as exc:  # noqa: BLE001 - never break a theme switch
        logging.warning("linear palette generation failed: %s", exc)
        return None


def write_linear_palette(wallpaper: str):
    scheme = build_linear_palette(wallpaper, dark=not resolve_light())
    if scheme is not None:
        write_json(QUICKSHELL_LINEAR_JSON, scheme)


def nearest_gnome_accent(hex_color: str) -> str:
    try:
        r, g, b = hex_to_rgb(hex_color)
    except (ValueError, IndexError):
        return "blue"
    best_name, best_distance = "blue", None
    for name, candidate in GNOME_ACCENTS.items():
        cr, cg, cb = hex_to_rgb(candidate)
        # weighted RGB distance — closer to how the eye ranks hues
        distance = 2 * (r - cr) ** 2 + 4 * (g - cg) ** 2 + 3 * (b - cb) ** 2
        if best_distance is None or distance < best_distance:
            best_name, best_distance = name, distance
    return best_name


def sync_gnome_appearance(palette: dict):
    """Tell libadwaita apps about the palette (accent + light/dark)."""
    schema = "org.gnome.desktop.interface"

    def gset(key: str, value: str):
        try:
            subprocess.run(["gsettings", "set", schema, key, value],
                           capture_output=True, timeout=5, check=False)
        except Exception as exc:  # noqa: BLE001
            logging.warning("gsettings set %s failed: %s", key, exc)

    mode = str(read_theme_setting("mode", "dark"))
    if mode in ("dark", "light"):
        gset("color-scheme", "prefer-dark" if mode == "dark" else "prefer-light")

    try:
        accent = nearest_gnome_accent(palette.get("accent", ""))
        gset("accent-color", accent)
        logging.info("GNOME accent → %s (%s)", accent, palette.get("accent", ""))
    except Exception as exc:  # noqa: BLE001
        logging.warning("could not sync GNOME accent: %s", exc)


def build_palette(source_hex: str, dark: bool = True) -> dict:
    h, l, s = hex_to_hls(source_hex)
    bg_hue = h
    bg_sat = min(s, 0.45)
    ui_sat = max(s, 0.50)

    if dark:
        palette = {
            "bg0": hls_to_hex(bg_hue, 0.04, bg_sat),
            "bg1": hls_to_hex(bg_hue, 0.07, bg_sat),
            "bg2": hls_to_hex(bg_hue, 0.11, bg_sat),
            "bg3": hls_to_hex(bg_hue, 0.15, bg_sat),
            "bg4": hls_to_hex(bg_hue, 0.20, bg_sat),
            "fg": hls_to_hex(bg_hue, 0.88, min(s, 0.20)),
            "accent": hls_to_hex(h, max(l, 0.65), max(s, 0.70)),
            "red": hls_to_hex((h - 0.05) % 1.0, 0.65, ui_sat),
            "orange": hls_to_hex((h + 0.05) % 1.0, 0.70, ui_sat),
            "yellow": hls_to_hex((h + 0.15) % 1.0, 0.70, ui_sat),
            "green": hls_to_hex((h + 0.35) % 1.0, 0.65, ui_sat),
            "aqua": hls_to_hex((h + 0.45) % 1.0, 0.55, ui_sat),
            "blue": hls_to_hex((h + 0.55) % 1.0, 0.65, ui_sat),
            "purple": hls_to_hex((h + 0.75) % 1.0, 0.75, ui_sat),
            "grey0": hls_to_hex(bg_hue, 0.20, bg_sat),
            "grey1": hls_to_hex(bg_hue, 0.35, bg_sat),
            "grey2": hls_to_hex(bg_hue, 0.70, bg_sat),
        }
    else:
        # Light surfaces keep a hint of the wallpaper hue, while accents are
        # darkened enough to stay readable on white.
        light_sat = min(s, 0.14)
        palette = {
            "bg0": hls_to_hex(bg_hue, 0.97, min(light_sat, 0.08)),
            "bg1": hls_to_hex(bg_hue, 0.95, light_sat),
            "bg2": hls_to_hex(bg_hue, 0.92, light_sat),
            "bg3": hls_to_hex(bg_hue, 0.89, light_sat),
            "bg4": hls_to_hex(bg_hue, 0.85, light_sat),
            "fg": hls_to_hex(bg_hue, 0.13, min(s, 0.18)),
            "accent": hls_to_hex(h, 0.42, max(s, 0.68)),
            "red": hls_to_hex((h - 0.05) % 1.0, 0.45, ui_sat),
            "orange": hls_to_hex((h + 0.05) % 1.0, 0.46, ui_sat),
            "yellow": hls_to_hex((h + 0.15) % 1.0, 0.42, ui_sat),
            "green": hls_to_hex((h + 0.35) % 1.0, 0.38, ui_sat),
            "aqua": hls_to_hex((h + 0.45) % 1.0, 0.40, ui_sat),
            "blue": hls_to_hex((h + 0.55) % 1.0, 0.45, ui_sat),
            "purple": hls_to_hex((h + 0.75) % 1.0, 0.45, ui_sat),
            "grey0": hls_to_hex(bg_hue, 0.70, light_sat),
            "grey1": hls_to_hex(bg_hue, 0.52, light_sat),
            "grey2": hls_to_hex(bg_hue, 0.30, light_sat),
        }

    # ThemeColors.qml uses `primary` as the seed when it rebuilds its own
    # scheme; without it light mode would fall back to the Settings accent.
    palette["primary"] = palette["accent"]
    return palette


def write_dock_colors(palette: dict):
    roles = {
        "background": palette.get("surface", palette["bg0"]),
        "on_primary": palette.get("on_primary", palette["bg0"]),
        "on_surface": palette.get("on_surface", palette["fg"]),
        "on_surface_variant": palette.get("on_surface_variant", palette["grey2"]),
        "outline_variant": palette.get("outline_variant", palette["bg4"]),
        "primary": palette.get("primary", palette["accent"]),
        "shadow": "#000000",
        "surface_container_high": palette.get("surface_container_high", palette["bg2"]),
        "primary_container": palette.get("primary_container", palette["accent"]),
        "on_primary_container": palette.get("on_primary_container", palette["bg0"]),
        "secondary_container": palette.get("secondary_container", palette["accent"]),
        "on_secondary_container": palette.get("on_secondary_container", palette["bg0"]),
    }
    write_json(DOCK_COLORS_JSON, roles)


def write(path: Path, content: str):
    """Atomically write `content` to `path`.

    Uses a temp file in the same directory + os.replace() so that any
    file monitor (GTK4's user-CSS monitor for Nautilus, etc.) never sees
    a truncated or half-written file — it only ever sees a fully-formed
    new inode swapped in by rename(2).
    """
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(content, encoding="utf-8")
    os.replace(tmp, path)


def write_json(path: Path, data):
    write(path, json.dumps(data, indent=2) + "\n")


def write_quickshell_colors(p: dict, wallpaper_path: str):
    write_json(QUICKSHELL_COLORS_JSON, p)
    write(QUICKSHELL_WALLPAPER_FILE, wallpaper_path + "\n")
    write_json(MANGO_COLORS_JSON, p)


def write_kitty_colors(p: dict):
    mapping = {
        "background": p["bg0"], "foreground": p["fg"], "cursor": p["accent"],
        "color0": p["bg3"], "color8": p["grey0"],
        "color1": p["red"], "color9": p["red"],
        "color2": p["green"], "color10": p["green"],
        "color3": p["yellow"], "color11": p["yellow"],
        "color4": p["blue"], "color12": p["blue"],
        "color5": p["purple"], "color13": p["purple"],
        "color6": p["aqua"], "color14": p["aqua"],
        "color7": p["fg"], "color15": p["fg"],
    }
    write(KITTY_COLORS_CONF, "".join(f"{k} {v}\n" for k, v in mapping.items()))


def write_ghostty_colors(p: dict):
    palette = {0: p["bg3"], 8: p["grey0"], 1: p["red"], 9: p["red"], 2: p["green"], 10: p["green"], 3: p["yellow"], 11: p["yellow"], 4: p["blue"], 12: p["blue"], 5: p["purple"], 13: p["purple"], 6: p["aqua"], 14: p["aqua"], 7: p["fg"], 15: p["fg"]}
    lines = ["# Automatically generated by wallcolors.py\n", f"background = {p['bg0']}\n", f"foreground = {p['fg']}\n", f"cursor-color = {p['accent']}\n", f"cursor-text = {p['bg0']}\n", f"selection-background = {p['bg3']}\n", f"selection-foreground = {p['fg']}\n"]
    lines.extend(f"palette = {i}={palette[i]}\n" for i in range(16))
    write(GHOSTTY_COLORS_CONF, "".join(lines))


def write_rofi_colors(p: dict):
    write(ROFI_COLORS_RASI, f"/* Automatically generated by wallcolors.py */\n* {{\n    background: {p['bg0']};\n    background-alt: {p['bg2']};\n    foreground: {p['fg']};\n    accent: {p['accent']};\n    active: {p['aqua']};\n    urgent: {p['red']};\n}}\n")


def write_swaync_colors(p: dict):
    write(SWAYNC_COLORS_CSS, f"/* Automatically generated by wallcolors.py */\n@define-color bg0 {p['bg0']};\n@define-color bg1 {p['bg1']};\n@define-color bg2 {p['bg2']};\n@define-color bg3 {p['bg3']};\n@define-color fg {p['fg']};\n@define-color accent {p['accent']};\n@define-color urgent {p['red']};\n")


def write_gtk_colors(p: dict):
    lines = f"/* Automatically generated by wallcolors.py */\n\n@define-color window_bg_color {p['bg0']};\n@define-color window_fg_color {p['fg']};\n\n@define-color view_bg_color {p['bg1']};\n@define-color view_fg_color {p['fg']};\n\n@define-color headerbar_bg_color {p['bg2']};\n@define-color headerbar_fg_color {p['fg']};\n\n@define-color sidebar_bg_color {p['bg0']};\n@define-color sidebar_fg_color {p['fg']};\n\n@define-color card_bg_color {p['bg3']};\n@define-color card_fg_color {p['fg']};\n\n@define-color popover_bg_color {p['bg3']};\n@define-color popover_fg_color {p['fg']};\n\n@define-color accent_color {p['accent']};\n@define-color accent_bg_color {p['accent']};\n@define-color accent_fg_color {p['bg0']};\n\n@define-color destructive_color {p['red']};\n@define-color destructive_bg_color {p['red']};\n@define-color destructive_fg_color {p['fg']};\n\n@define-color warning_color {p['yellow']};\n@define-color warning_bg_color {p['yellow']};\n@define-color warning_fg_color {p['bg0']};\n\n@define-color success_color {p['green']};\n@define-color success_bg_color {p['green']};\n@define-color success_fg_color {p['bg0']};\n\n@define-color error_color {p['red']};\n@define-color error_bg_color {p['red']};\n@define-color error_fg_color {p['fg']};\n\n@define-color borders alpha({p['fg']}, 0.12);\n"
    write(GTK3_COLORS_CSS, lines)
    write(GTK4_COLORS_CSS, lines)


def restart_gtk_apps():
    """GTK4/libadwaita apps only parse user CSS at startup.

    `reload_gtk()` toggles gsettings, which is enough for GTK3, but Nautilus
    (GTK4) keeps the old stylesheet. Restart it when it is actually running.
    Settings → Appearance → GTK reload: restart | notify | off.
    """
    choice = str(read_theme_setting("gtkReload", "restart")).lower()
    if choice in ("off", "false", "0"):
        return

    if choice in ("notify", "notification"):
        try:
            subprocess.run(["notify-send", "Edots", "Palette updated — reopen Files to apply colours"],
                           capture_output=True, timeout=5, check=False)
        except (FileNotFoundError, subprocess.TimeoutExpired):
            pass
        return

    try:
        running = subprocess.run(["pgrep", "-x", "nautilus"], capture_output=True,
                                 timeout=5, check=False).returncode == 0
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return
    if not running:
        return
    try:
        subprocess.run(["pkill", "-x", "nautilus"], capture_output=True, timeout=5, check=False)
        time.sleep(0.35)
        subprocess.Popen(["nautilus", "--new-window", str(HOME)],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        logging.info("Restarted Nautilus to reload user CSS")
    except (FileNotFoundError, subprocess.TimeoutExpired) as exc:
        logging.warning("could not restart Nautilus: %s", exc)


def reload_gtk():
    """Force running GTK3/GTK4/libadwaita apps (Nautilus etc.) to re-read gtk.css without restarting."""
    schema = "org.gnome.desktop.interface"

    def gget(key):
        try:
            r = subprocess.run(["gsettings", "get", schema, key], capture_output=True, text=True, timeout=5)
            return r.stdout.strip().strip("'")
        except Exception:
            return None

    def gset(key, value):
        try:
            subprocess.run(["gsettings", "set", schema, key, value], capture_output=True, timeout=5)
        except Exception as exc:
            logging.warning("gsettings set %s failed: %s", key, exc)

    theme = gget("gtk-theme") or "Adwaita-dark"
    scheme = gget("color-scheme") or "default"

    # plain GTK3/GTK4 apps
    gset("gtk-theme", "gtk-reload-dummy")
    gset("gtk-theme", theme)

    # libadwaita apps
    gset("color-scheme", "default")
    gset("color-scheme", scheme)


def write_fish_colors(p: dict):
    write(FISH_COLORS_FISH, "# Automatically generated by wallcolors.py\n" + "".join(f'set -gx COLOR_{k.upper()} "{v}"\n' for k, v in p.items() if isinstance(v, str)))


def firefox_chrome_dirs() -> list[Path]:
    """Знаходить chrome/ усіх Firefox-профілів (classic, .config, Snap, Flatpak)."""
    roots = [
        HOME / ".mozilla" / "firefox",
        HOME / ".config" / "mozilla" / "firefox",  # <--- ДОДАНО ЦЕЙ РЯДОК
        HOME / "snap" / "firefox" / "common" / ".mozilla" / "firefox",
        HOME / ".var" / "app" / "org.mozilla.firefox" / ".mozilla" / "firefox",
    ]
    found: list[Path] = []
    for root in roots:
        if not root.is_dir():
            continue
        for profile in root.iterdir():
            if not profile.is_dir():
                continue
            if not ((profile / "prefs.js").exists() or (profile / "times.json").exists()):
                continue
            chrome = profile / "chrome"
            try:
                chrome.mkdir(parents=True, exist_ok=True)
            except OSError as exc:
                logging.warning("Cannot create %s: %s", chrome, exc)
                continue
            found.append(chrome)
    return found


def write_firefox_colors(p: dict):
    def rgb_triplet(v):
        r, g, b = hex_to_rgb(v)
        return f"{r}, {g}, {b}"

    lines = ["/* Automatically generated by wallcolors.py — do not edit by hand */\n", ":root {\n"]
    lines.extend(f"  --wc-{k}: {v};\n" for k, v in p.items() if isinstance(v, str))
    for name in ("bg0", "bg1", "bg2", "bg3", "fg", "accent"):
        lines.append(f"  --wc-{name}-rgb: {rgb_triplet(p[name])};\n")
    lines.append("}\n")
    css = "".join(lines)

    # 1. ~/.config — fallback / для інших споживачів
    write(FIREFOX_COLORS_CSS, css)

    # 2. Кожен профіль Firefox — саме звідси @import у userChrome.css
    chrome_dirs = firefox_chrome_dirs()
    if not chrome_dirs:
        logging.warning(
            "No Firefox profile chrome/ dirs found — userChrome.css will fall back to ~/.config copy"
        )
    for chrome in chrome_dirs:
        target = chrome / "firefox-colors.css"
        try:
            write(target, css)
            logging.info("Firefox colors → %s", target)
        except OSError as exc:
            logging.warning("Cannot write %s: %s", target, exc)


def write_swaylock_colors(p: dict, wallpaper_path: str):
    def rgba(hex_str, alpha=1.0):
        r, g, b = hex_to_rgb(hex_str)
        return f"rgba({r}, {g}, {b}, {alpha})"
    lines = [
        "# Automatically generated by mango/scripts/wallcolors.py\n",
        f"set $bg_color {rgba(p['bg0'], 1.0)}\n",
        f"set $bg_alt {rgba(p['bg2'], 1.0)}\n",
        f"set $fg_color {rgba(p['fg'], 1.0)}\n",
        f"set $accent_color {rgba(p['accent'], 1.0)}\n",
        f"set $red_color {rgba(p['red'], 1.0)}\n",
        f"set $green_color {rgba(p['green'], 1.0)}\n",
        f"set $grey_color {rgba(p['grey1'], 1.0)}\n",
        f"set $ring_color {rgba(p['accent'], 0.38)}\n",
        f"set $ring_clear_color {rgba(p['yellow'], 0.90)}\n",
        f"set $ring_caps_color {rgba(p['orange'], 0.90)}\n",
        f"set $ring_ver_color {rgba(p['green'], 0.90)}\n",
        f"set $ring_wrong_color {rgba(p['red'], 0.95)}\n",
        f"set $key_hl_color {rgba(p['fg'], 0.22)}\n",
        f"set $bs_hl_color {rgba(p['red'], 0.82)}\n",
        f"set $layout_text_color {rgba(p['grey2'], 1.0)}\n",
        f"set $glass_fill {rgba(p['bg0'], 0.72)}\n",
        f"set $glass_stroke {rgba(p['fg'], 0.10)}\n",
        f"set $dim_tint {rgba(p['bg1'], 0.24)}\n",
        'set $font "JetBrainsMono Nerd Font"\n',
        f"set $wallpaper_path {wallpaper_path}\n",
    ]
    write(MANGO_SWAYLOCK_COLORS, "".join(lines))


def copy_swaylock_wallpaper(wallpaper_path: str):
    target_dir = SWAYLOCK_TARGET_WALLPAPER.parent
    if target_dir.is_symlink():
        real_dir = target_dir.resolve()
        real_dir.mkdir(parents=True, exist_ok=True)
    elif target_dir.exists() and not target_dir.is_dir():
        target_dir.unlink()
        target_dir.mkdir(parents=True, exist_ok=True)
    else:
        target_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(wallpaper_path, SWAYLOCK_TARGET_WALLPAPER)


def write_kdeglobals(p: dict):
    cfg = configparser.ConfigParser(interpolation=None, strict=False, allow_no_value=True)
    cfg.optionxform = str
    if KDEGLOBALS.exists():
        try:
            cfg.read(KDEGLOBALS, encoding="utf-8")
        except Exception:
            logging.warning("Could not parse existing kdeglobals (KDE specific syntax). Creating a fresh one.")
            cfg = configparser.ConfigParser(interpolation=None, strict=False, allow_no_value=True)
            cfg.optionxform = str

    def rgb(hex_str):
        r, g, b = hex_to_rgb(hex_str)
        return f"{r},{g},{b}"

    if not cfg.has_section("General"):
        cfg.add_section("General")
    cfg.set("General", "ColorScheme", "Edots-Wallpaper")

    mapping = {
        ("Colors:Window", "BackgroundNormal"): rgb(p["bg0"]),
        ("Colors:Window", "BackgroundAlternate"): rgb(p["bg2"]),
        ("Colors:Window", "ForegroundNormal"): rgb(p["fg"]),
        ("Colors:Button", "BackgroundNormal"): rgb(p["bg1"]),
        ("Colors:Button", "BackgroundAlternate"): rgb(p["bg3"]),
        ("Colors:Button", "ForegroundNormal"): rgb(p["fg"]),
        ("Colors:Selection", "BackgroundNormal"): rgb(p["accent"]),
        ("Colors:Selection", "ForegroundNormal"): rgb(p["bg0"]),
        ("Colors:View", "BackgroundNormal"): rgb(p["bg1"]),
        ("Colors:View", "ForegroundNormal"): rgb(p["fg"]),
        ("Colors:Header", "BackgroundNormal"): rgb(p["bg1"]),
        ("Colors:Header", "BackgroundAlternate"): rgb(p["bg3"]),
        ("Colors:Header", "ForegroundNormal"): rgb(p["fg"]),
        ("Colors:Header", "ForegroundActive"): rgb(p["accent"]),
        ("Colors:Header][Inactive", "BackgroundNormal"): rgb(p["bg1"]),
        ("Colors:Header][Inactive", "BackgroundAlternate"): rgb(p["bg3"]),
        ("Colors:Header][Inactive", "ForegroundNormal"): rgb(p["fg"]),
        ("Colors:Tooltip", "BackgroundNormal"): rgb(p["bg2"]),
        ("Colors:Tooltip", "BackgroundAlternate"): rgb(p["bg3"]),
        ("Colors:Tooltip", "ForegroundNormal"): rgb(p["fg"]),
        ("Colors:Complementary", "BackgroundNormal"): rgb(p["bg0"]),
        ("Colors:Complementary", "BackgroundAlternate"): rgb(p["bg2"]),
        ("Colors:Complementary", "ForegroundNormal"): rgb(p["fg"]),
        ("WM", "activeBackground"): rgb(p["bg2"]),
        ("WM", "activeBlend"): rgb(p["accent"]),
        ("WM", "activeForeground"): rgb(p["fg"]),
        ("WM", "inactiveBackground"): rgb(p["bg1"]),
        ("WM", "inactiveBlend"): rgb(p["bg1"]),
        ("WM", "inactiveForeground"): rgb(p["grey1"]),
    }
    for (section, key), value in mapping.items():
        if not cfg.has_section(section):
            cfg.add_section(section)
        cfg.set(section, key, value)
    KDEGLOBALS.parent.mkdir(parents=True, exist_ok=True)
    with KDEGLOBALS.open("w", encoding="utf-8") as fh:
        cfg.write(fh, space_around_delimiters=False)


def write_kde_color_scheme(p: dict):
    def rgb(hex_str):
        r, g, b = hex_to_rgb(hex_str)
        return f"{r},{g},{b}"

    content = f"""[ColorEffects:Disabled]
Color={rgb(p['bg3'])}
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color={rgb(p['bg3'])}
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0

[Colors:Button]
BackgroundAlternate={rgb(p['bg3'])}
BackgroundNormal={rgb(p['bg1'])}
DecorationFocus={rgb(p['accent'])}
DecorationHover={rgb(p['accent'])}
ForegroundActive={rgb(p['accent'])}
ForegroundInactive={rgb(p['grey1'])}
ForegroundLink={rgb(p['blue'])}
ForegroundNegative={rgb(p['red'])}
ForegroundNeutral={rgb(p['yellow'])}
ForegroundNormal={rgb(p['fg'])}
ForegroundPositive={rgb(p['green'])}
ForegroundVisited={rgb(p['purple'])}

[Colors:Selection]
BackgroundAlternate={rgb(p['accent'])}
BackgroundNormal={rgb(p['accent'])}
ForegroundActive={rgb(p['bg0'])}
ForegroundInactive={rgb(p['bg0'])}
ForegroundLink={rgb(p['blue'])}
ForegroundNegative={rgb(p['red'])}
ForegroundNeutral={rgb(p['yellow'])}
ForegroundNormal={rgb(p['bg0'])}
ForegroundPositive={rgb(p['green'])}
ForegroundVisited={rgb(p['purple'])}

[Colors:View]
BackgroundAlternate={rgb(p['bg2'])}
BackgroundNormal={rgb(p['bg1'])}
DecorationFocus={rgb(p['accent'])}
DecorationHover={rgb(p['accent'])}
ForegroundActive={rgb(p['accent'])}
ForegroundInactive={rgb(p['grey1'])}
ForegroundLink={rgb(p['blue'])}
ForegroundNegative={rgb(p['red'])}
ForegroundNeutral={rgb(p['yellow'])}
ForegroundNormal={rgb(p['fg'])}
ForegroundPositive={rgb(p['green'])}
ForegroundVisited={rgb(p['purple'])}

[Colors:Window]
BackgroundAlternate={rgb(p['bg2'])}
BackgroundNormal={rgb(p['bg0'])}
DecorationFocus={rgb(p['accent'])}
DecorationHover={rgb(p['accent'])}
ForegroundActive={rgb(p['accent'])}
ForegroundInactive={rgb(p['grey1'])}
ForegroundLink={rgb(p['blue'])}
ForegroundNegative={rgb(p['red'])}
ForegroundNeutral={rgb(p['yellow'])}
ForegroundNormal={rgb(p['fg'])}
ForegroundPositive={rgb(p['green'])}
ForegroundVisited={rgb(p['purple'])}

[General]
ColorScheme=Edots-Wallpaper
Name=Edots-Wallpaper
shadeSortColumn=true
"""
    write(KDE_COLOR_SCHEME, content)


def nothing_palette(dark: bool = True) -> dict:
    """Fixed Nothing-inspired palette, independent of the current wallpaper."""
    if dark:
        return {
            "bg0": "#000000", "bg1": "#0A0A0A", "bg2": "#121212",
            "bg3": "#1C1C1C", "bg4": "#2B2B2B", "fg": "#FFFFFF",
            "accent": "#D71921", "red": "#D71921", "orange": "#F07858",
            "yellow": "#F2B84B", "green": "#8FD694", "aqua": "#35C7C0",
            "blue": "#4C8DFF", "purple": "#B18CFF", "grey0": "#333333",
            "grey1": "#777777", "grey2": "#BDBDBD", "theme": "nothing",
            # Material 3 roles, in the snake_case format consumed by ThemeColors.qml.
            "primary": "#FFFFFF", "on_primary": "#000000",
            "primary_container": "#262626", "on_primary_container": "#FFFFFF",
            "secondary": "#C4C4C4", "on_secondary": "#000000",
            "secondary_container": "#1A1A1A", "on_secondary_container": "#E6E6E6",
            "tertiary": "#D71921", "on_tertiary": "#FFFFFF",
            "tertiary_container": "#3A0D10", "on_tertiary_container": "#FFB3B6",
            "error": "#D71921", "on_error": "#FFFFFF",
            "error_container": "#3A0D10", "on_error_container": "#FFB3B6",
            "success": "#8FD694", "on_success": "#000000",
            "success_container": "#14301A", "on_success_container": "#C6F0C9",
            "warning": "#F2B84B", "on_warning": "#000000",
            "warning_container": "#3A2B08", "on_warning_container": "#FFE2A8",
            "surface": "#000000", "on_surface": "#FFFFFF",
            "surface_variant": "#1C1C1C", "on_surface_variant": "#A3A3A3",
            "surface_dim": "#000000", "surface_bright": "#2A2A2A",
            "surface_container_lowest": "#000000", "surface_container_low": "#0B0B0B",
            "surface_container": "#121212", "surface_container_high": "#1A1A1A",
            "surface_container_highest": "#242424", "outline": "#5C5C5C",
            "outline_variant": "#2B2B2B", "inverse_surface": "#FFFFFF",
            "inverse_on_surface": "#000000", "inverse_primary": "#000000",
            "surface_tint": "#FFFFFF", "shadow": "#000000", "scrim": "#000000",
            "md3": True,
        }
    return {
        "bg0": "#F2F2F2", "bg1": "#F8F8F8", "bg2": "#EFEFEF",
        "bg3": "#E8E8E8", "bg4": "#E0E0E0", "fg": "#0A0A0A",
        "accent": "#D71921", "red": "#D71921", "orange": "#B45309",
        "yellow": "#9A6200", "green": "#1F7A2C", "aqua": "#0F7C75",
        "blue": "#2F62C4", "purple": "#7A4BB5", "grey0": "#8A8A8A",
        "grey1": "#5E5E5E", "grey2": "#4A4A4A", "theme": "nothing",
        "primary": "#0A0A0A", "on_primary": "#FFFFFF",
        "primary_container": "#E3E3E3", "on_primary_container": "#0A0A0A",
        "secondary": "#4A4A4A", "on_secondary": "#FFFFFF",
        "secondary_container": "#ECECEC", "on_secondary_container": "#1A1A1A",
        "tertiary": "#D71921", "on_tertiary": "#FFFFFF",
        "tertiary_container": "#FFDADB", "on_tertiary_container": "#4A0509",
        "error": "#D71921", "on_error": "#FFFFFF",
        "error_container": "#FFDADB", "on_error_container": "#4A0509",
        "success": "#1F7A2C", "on_success": "#FFFFFF",
        "success_container": "#CDEFD1", "on_success_container": "#0B2E11",
        "warning": "#9A6200", "on_warning": "#FFFFFF",
        "warning_container": "#FFE3B0", "on_warning_container": "#3A2400",
        "surface": "#F2F2F2", "on_surface": "#0A0A0A",
        "surface_variant": "#E6E6E6", "on_surface_variant": "#5E5E5E",
        "surface_dim": "#DADADA", "surface_bright": "#FFFFFF",
        "surface_container_lowest": "#FFFFFF", "surface_container_low": "#F8F8F8",
        "surface_container": "#EFEFEF", "surface_container_high": "#E8E8E8",
        "surface_container_highest": "#E0E0E0", "outline": "#8A8A8A",
        "outline_variant": "#CFCFCF", "inverse_surface": "#0A0A0A",
        "inverse_on_surface": "#F2F2F2", "inverse_primary": "#FFFFFF",
        "surface_tint": "#0A0A0A", "shadow": "#000000", "scrim": "#000000",
        "md3": True,
    }


def read_palette(path: Path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else None
    except (OSError, json.JSONDecodeError):
        return None


def resolve_light() -> bool:
    """Follow Settings → Appearance → Color mode, resolving *system* via gsettings."""
    mode = str(read_theme_setting("mode", "dark")).lower()
    if mode == "light":
        return True
    if mode == "dark":
        return False
    try:
        scheme = subprocess.check_output(
            ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"],
            text=True, stderr=subprocess.DEVNULL,
        ).strip()
        if "prefer-light" in scheme:
            return True
        if "prefer-dark" in scheme:
            return False
        gtk = subprocess.check_output(
            ["gsettings", "get", "org.gnome.desktop.interface", "gtk-theme"],
            text=True, stderr=subprocess.DEVNULL,
        ).strip().lower()
        return "-dark" not in gtk
    except Exception:
        return False


def remembered_wallpaper() -> str:
    try:
        return QUICKSHELL_WALLPAPER_FILE.read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def build_wallpaper_palettes(wallpaper: str) -> tuple[dict, dict]:
    """Extract both variants once, so switching light/dark never re-runs matugen."""
    color, _, role_hex = get_matugen_colors(wallpaper, "dark")
    dark = build_palette(color, dark=True)
    dark.update(md3_tokens(role_hex))

    light_color = color
    try:
        light_color, _, _ = get_matugen_colors(wallpaper, "light")
    except (Exception, SystemExit):
        pass
    light = build_palette(light_color, dark=False)
    return dark, light


def current_palette() -> tuple[dict, str]:
    """The palette that matches design + color mode + dynamic colors right now."""
    is_light = resolve_light()
    dark = not is_light
    design = str(read_theme_setting("design", "material")).lower()

    if design == "nothing":
        return nothing_palette(dark), "nothing"

    dynamic = bool(read_theme_setting("dynamicColor", True))
    if dynamic:
        path = WALLPAPER_PALETTE_JSON if dark else WALLPAPER_PALETTE_LIGHT_JSON
        palette = read_palette(path)
        if palette is not None:
            return palette, "wallpaper"

        wallpaper = remembered_wallpaper()
        if wallpaper and Path(wallpaper).is_file():
            dark_palette, light_palette = build_wallpaper_palettes(wallpaper)
            write_json(WALLPAPER_PALETTE_JSON, dark_palette)
            write_json(WALLPAPER_PALETTE_LIGHT_JSON, light_palette)
            return (dark_palette if dark else light_palette), "wallpaper"

    accent = str(read_theme_setting("accent", "#74e7c8") or "#74e7c8")
    return build_palette(accent, dark=dark), "accent"


def apply_palette(palette: dict, wallpaper: str, mode: str, reload_apps: bool = True, restart_shell: bool = True):
    """Write the active palette to all supported generated config files."""
    write_quickshell_colors(palette, wallpaper)
    write_linear_palette(wallpaper)
    write_dock_colors(palette)
    write_kitty_colors(palette)
    write_ghostty_colors(palette)
    write_rofi_colors(palette)
    write_swaync_colors(palette)
    write_gtk_colors(palette)
    write_fish_colors(palette)
    write_firefox_colors(palette)
    write_swaylock_colors(palette, wallpaper)
    if wallpaper and Path(wallpaper).is_file():
        copy_swaylock_wallpaper(wallpaper)
    write_kde_color_scheme(palette)
    write_kdeglobals(palette)
    write(WALLCOLORS_MODE_FILE, mode + "\n")
    logging.info("Applied %s palette%s", mode, f" (wallpaper: {wallpaper})" if wallpaper else "")

    if not reload_apps:
        return
    time.sleep(0.25)
    sync_gnome_appearance(palette)
    reload_gtk()
    restart_gtk_apps()
    try:
        subprocess.run(["plasma-apply-colorscheme", "Edots-Wallpaper"], capture_output=True, timeout=5)
    except (FileNotFoundError, subprocess.TimeoutExpired):
        pass
    # Do not restart Quickshell when invoked from the shell itself.
    if restart_shell:
        subprocess.run("killall quickshell; quickshell &", shell=True, capture_output=True)


def remember_wallpaper(wallpaper: str):
    """Record the chosen wallpaper immediately, so the lockscreen/shell see it even if matugen fails later."""
    write(QUICKSHELL_WALLPAPER_FILE, wallpaper + "\n")
    logging.info("current-wallpaper -> %s", wallpaper)


def acquire_lock():
    """Serialize palette writes; a newer run then wins instead of interleaving."""
    THEME_LOCK.parent.mkdir(parents=True, exist_ok=True)
    handle = THEME_LOCK.open("w")
    fcntl.flock(handle, fcntl.LOCK_EX)
    return handle


def main():
    lock = acquire_lock()
    parser = argparse.ArgumentParser(
        description="Generate wallpaper-driven colors or switch the desktop to a Nothing-inspired palette."
    )
    parser.add_argument("wallpaper", nargs="?", help="wallpaper image (required for default/dynamic mode)")
    parser.add_argument("--nothing", action="store_true", help="apply the fixed Nothing palette")
    parser.add_argument("--wallpaper", dest="wallpaper_mode", action="store_true",
                        help="restore wallpaper-derived colors from the saved palette")
    parser.add_argument("--sync", action="store_true",
                        help="re-apply the current design/mode/accent without re-reading the wallpaper")
    parser.add_argument("--no-reload", action="store_true", help="write config files without reloading apps")
    parser.add_argument("--no-shell-restart", action="store_true", help="reload GTK/KDE colors but do not kill/restart Quickshell (safe when called from Quickshell)")
    args = parser.parse_args()

    if args.nothing and args.wallpaper_mode:
        parser.error("choose either --nothing or --wallpaper, not both")
    if args.sync and (args.nothing or args.wallpaper_mode or args.wallpaper):
        parser.error("--sync cannot be combined with a palette selection")

    wallpaper = os.path.abspath(os.path.expanduser(args.wallpaper)) if args.wallpaper else remembered_wallpaper()

    if args.sync:
        palette, mode = current_palette()
        apply_palette(palette, wallpaper, mode,
                      reload_apps=not args.no_reload,
                      restart_shell=not args.no_shell_restart)
        return

    if args.nothing:
        # Preserve the dynamic palette and wallpaper path; Nothing mode must not run Matugen.
        palette = nothing_palette(dark=not resolve_light())
        apply_palette(palette, wallpaper, "nothing", reload_apps=not args.no_reload, restart_shell=not args.no_shell_restart)
        return

    if args.wallpaper_mode:
        if args.wallpaper:
            # Explicit image means regenerate both dynamic palettes from that wallpaper.
            if not Path(wallpaper).is_file():
                parser.error(f"wallpaper image does not exist: {wallpaper}")
            remember_wallpaper(wallpaper)
            dark_palette, light_palette = build_wallpaper_palettes(wallpaper)
            write_json(WALLPAPER_PALETTE_JSON, dark_palette)
            write_json(WALLPAPER_PALETTE_LIGHT_JSON, light_palette)
        else:
            if not wallpaper or not Path(wallpaper).is_file():
                parser.error("the remembered wallpaper is missing; pass a valid wallpaper image")

        if str(read_theme_setting("design", "material")).lower() == "nothing":
            palette, mode = nothing_palette(dark=not resolve_light()), "nothing"
        else:
            palette, mode = current_palette()
        apply_palette(palette, wallpaper, mode, reload_apps=not args.no_reload, restart_shell=not args.no_shell_restart)
        return

    if not args.wallpaper:
        parser.error("pass a wallpaper image, or use --nothing / --wallpaper / --sync")
    if not Path(wallpaper).is_file():
        parser.error(f"wallpaper image does not exist: {wallpaper}")
    remember_wallpaper(wallpaper)
    dark_palette, light_palette = build_wallpaper_palettes(wallpaper)
    # Keep both palettes saved even in Nothing mode: switching back to Material
    # or between light/dark can then restore them without re-reading the image.
    write_json(WALLPAPER_PALETTE_JSON, dark_palette)
    write_json(WALLPAPER_PALETTE_LIGHT_JSON, light_palette)

    if str(read_theme_setting("design", "material")).lower() == "nothing":
        # Nothing is a fixed monochrome/red design. Picking a wallpaper must not
        # repaint GTK, terminals and KDE with wallpaper colours.
        palette, mode = nothing_palette(dark=not resolve_light()), "nothing"
    else:
        palette, mode = (light_palette if resolve_light() else dark_palette), "wallpaper"

    apply_palette(palette, wallpaper, mode,
                  reload_apps=not args.no_reload,
                  restart_shell=not args.no_shell_restart)


if __name__ == "__main__":
    main()
