#!/usr/bin/env python3
"""Edots palette engine — turn a wallpaper into a full semantic colour scheme.

This is the native, dependency-light counterpart to matugen. It reads the
dominant colours of an image, keeps the most *useful* one (colourful but not
blinding, not almost-black/white) as the seed, and derives every Material-ish
role from it. Every accent is also labelled with an association — a short
human name, a temperature and a few keywords — so the shell can explain
*why* a wallpaper feels warm, calm or electric instead of just exposing hex
values.

Pure standard library for colour math. Pillow (or ImageMagick) is only needed
to actually sample an image; everything else works from a seed hex.

CLI
    palette.py wallpaper.jpg --json
    palette.py --seed "#6b4eba" --variant vibrant --json
    palette.py wallpaper.jpg --css
    palette.py wallpaper.jpg --swatches

Schemes: tonal (default), vibrant, expressive, fidelity.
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
from pathlib import Path

# ─────────────────────────────── colour math ───────────────────────────────

D65 = (0.95047, 1.0, 1.08883)


def hex_to_rgb(value: str) -> tuple[float, float, float]:
    """'#aabbcc' -> (r, g, b) in 0..1."""
    text = str(value).strip().lstrip("#")
    if len(text) == 3:
        text = "".join(ch * 2 for ch in text)
    if len(text) == 8:
        text = text[2:]
    if len(text) != 6:
        raise ValueError(f"not a hex colour: {value!r}")
    return tuple(int(text[i : i + 2], 16) / 255 for i in (0, 2, 4))


def rgb_to_hex(rgb: tuple[float, float, float]) -> str:
    return "#" + "".join(f"{max(0, min(255, round(v * 255))):02x}" for v in rgb)


def _srgb_to_linear(v: float) -> float:
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def _linear_to_srgb(v: float) -> float:
    return v * 12.92 if v <= 0.0031308 else 1.055 * max(v, 0) ** (1 / 2.4) - 0.055


def _lab_f(t: float) -> float:
    return t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116


def _lab_finv(t: float) -> float:
    t3 = t * t * t
    return t3 if t3 > 216 / 24389 else (116 * t - 16) / (24389 / 27)


def rgb_to_lch(rgb: tuple[float, float, float]) -> tuple[float, float, float]:
    """sRGB -> (L*, C*, h°) with D65 white."""
    r, g, b = (_srgb_to_linear(c) for c in rgb)
    x = (0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / D65[0]
    y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b
    z = (0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / D65[2]
    fx, fy, fz = _lab_f(x), _lab_f(y), _lab_f(z)
    a = 500 * (fx - fy)
    bb = 200 * (fy - fz)
    hue = math.degrees(math.atan2(bb, a)) % 360
    return (116 * fy - 16, math.hypot(a, bb), hue)


def _lch_to_linear(lstar: float, chroma: float, hue: float) -> tuple[float, float, float]:
    hr = math.radians(hue)
    a, b = chroma * math.cos(hr), chroma * math.sin(hr)
    fy = (lstar + 16) / 116
    fx, fz = fy + a / 500, fy - b / 200
    x = _lab_finv(fx) * D65[0]
    y = _lab_finv(fy)
    z = _lab_finv(fz) * D65[2]
    return (
        3.2404542 * x - 1.5371385 * y - 0.4985314 * z,
        -0.9692660 * x + 1.8760108 * y + 0.0415560 * z,
        0.0556434 * x - 0.2040259 * y + 1.0572252 * z,
    )


def _in_gamut(rgb: tuple[float, float, float]) -> bool:
    eps = 0.0005
    return all(-eps <= v <= 1 + eps for v in rgb)


def tone(hue: float, chroma: float, lstar: float) -> str:
    """LCh tone clipped into sRGB by reducing chroma (like HCT)."""
    if lstar <= 0:
        return "#000000"
    if lstar >= 100:
        return "#ffffff"
    rgb = _lch_to_linear(lstar, chroma, hue)
    if not _in_gamut(rgb):
        lo, hi = 0.0, chroma
        for _ in range(22):
            mid = (lo + hi) / 2
            if _in_gamut(_lch_to_linear(lstar, mid, hue)):
                lo = mid
            else:
                hi = mid
        rgb = _lch_to_linear(lstar, lo, hue)
    return rgb_to_hex(tuple(_linear_to_srgb(max(0.0, min(1.0, v))) for v in rgb))


def luminance(hex_colour: str) -> float:
    r, g, b = (_srgb_to_linear(c) for c in hex_to_rgb(hex_colour))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    la, lb = luminance(a), luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def mix(a: str, b: str, t: float) -> str:
    """Mix two hex colours in sRGB (t = 0 -> a, 1 -> b)."""
    ra, rb = hex_to_rgb(a), hex_to_rgb(b)
    return rgb_to_hex(tuple(ra[i] + (rb[i] - ra[i]) * t for i in range(3)))


def best_on(background: str) -> str:
    """Readable foreground on a surface: white or near-black, whichever wins."""
    dark = "#111111"
    return "#ffffff" if contrast("#ffffff", background) >= contrast(dark, background) else dark


def blend_hue(base: float, target: float, amount: float) -> float:
    """Move `base` hue a fraction of the shortest arc toward `target`."""
    delta = (target - base + 180) % 360 - 180
    return (base + delta * max(0.0, min(1.0, amount))) % 360


def hue_distance(a: float, b: float) -> float:
    return abs((a - b + 180) % 360 - 180)


# ─────────────────────────── colour associations ───────────────────────────

#: Human reading of a hue. Used for the accent labels in the shell and on the
#: site — the palette is not just "primary #aabbcc", it is "Jade · cool · calm".
ASSOCIATIONS = (
    (0, "Ember", "warm", ("urgent", "passion", "energy")),
    (32, "Amber", "warm", ("attention", "warmth", "caution")),
    (55, "Solar", "warm", ("optimism", "highlight", "focus")),
    (88, "Moss", "neutral", ("growth", "grounded", "quiet")),
    (145, "Jade", "cool", ("balance", "health", "go")),
    (182, "Cyan", "cool", ("clarity", "signal", "precision")),
    (214, "Azure", "cool", ("trust", "calm", "depth")),
    (258, "Iris", "cool", ("creative", "night", "insight")),
    (298, "Orchid", "warm-cool", ("play", "expressive", "luxury")),
    (330, "Rose", "warm", ("affection", "alert", "soft")),
)


def association_for(hue: float) -> dict:
    name, temperature, keywords = min(
        ASSOCIATIONS, key=lambda item: hue_distance(hue, item[0])
    )[1:]
    return {
        "name": name,
        "temperature": temperature,
        "keywords": list(keywords),
    }


def mood_for(seed_lch: tuple[float, float, float]) -> str:
    _, chroma, hue = seed_lch
    association = association_for(hue)
    if chroma < 18:
        energy = "quiet"
    elif chroma < 42:
        energy = "balanced"
    else:
        energy = "vivid"
    return f"{energy} {association['temperature']}"


# ───────────────────────────── scheme variants ─────────────────────────────

VARIANTS = ("tonal", "vibrant", "expressive", "fidelity")

_VARIANT_RULES = {
    # name        primary chroma            secondary      tertiary      rotate  hue-shift  neutral   primary tones (dark, light)
    "tonal":      ((32, 60), (12, 24), (24, 40), 60, 0, 4, 8, (82, 40)),
    "vibrant":    ((48, 88), (24, 44), (40, 64), 60, 0, 6, 10, (74, 34)),
    "expressive": ((40, 76), (20, 36), (36, 60), 40, 8, 5, 9, (86, 46)),
    "fidelity":   ((24, 80), (10, 28), (20, 44), -30, 0, 3, 7, (80, 38)),
}


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def _chroma_for(seed_chroma: float, bounds: tuple[float, float]) -> float:
    low, high = bounds
    return _clamp(seed_chroma, low, high)


def _scheme_variant(seed_hex: str, variant: str) -> dict:
    if variant not in _VARIANT_RULES:
        variant = "tonal"
    lstar, chroma, hue = rgb_to_lch(hex_to_rgb(seed_hex))
    (pc_bounds, sc_bounds, tc_bounds, rotate, shift, n_low, n_high,
     primary_tones) = _VARIANT_RULES[variant]

    if variant == "fidelity":
        primary_chroma = _clamp(chroma, *pc_bounds)
    elif variant == "vibrant":
        primary_chroma = _clamp(chroma * 1.25 + 16, *pc_bounds)
    else:
        primary_chroma = _clamp(chroma, *pc_bounds)

    primary_hue = (hue + shift) % 360
    secondary_chroma = _clamp(primary_chroma * 0.4, *sc_bounds)
    tertiary_chroma = _clamp(primary_chroma * 0.7, *tc_bounds)
    neutral_chroma = _clamp(primary_chroma * 0.1, n_low, n_high)
    variant_chroma = _clamp(primary_chroma * 0.22, n_high, n_high + 6)

    return {
        "seedTone": lstar,
        "primaryChroma": primary_chroma,
        "primaryHue": primary_hue,
        "secondaryChroma": secondary_chroma,
        "tertiaryChroma": tertiary_chroma,
        "tertiaryHue": (primary_hue + rotate) % 360,
        "neutralChroma": neutral_chroma,
        "variantChroma": variant_chroma,
        "seedHue": hue,
        "seedChroma": chroma,
        "primaryToneDark": primary_tones[0],
        "primaryToneLight": primary_tones[1],
    }


def _semantic_hues(seed_hue: float) -> dict:
    """Fixed, recognisable meanings nudged toward the wallpaper hue."""
    return {
        "error": blend_hue(25, seed_hue, 0.10),
        "success": blend_hue(148, seed_hue, 0.10),
        "warning": blend_hue(78, seed_hue, 0.10),
        "info": blend_hue(232, seed_hue, 0.10),
    }


# ───────────────────────────── scheme building ─────────────────────────────


def build_scheme(
    seed_hex: str,
    *,
    dark: bool = True,
    variant: str = "tonal",
    source: str = "seed",
    wallpaper: str = "",
    swatches: list[str] | None = None,
) -> dict:
    """Build a complete role scheme from one seed colour.

    Returns camelCase role names (the shape `ThemeColors.qml` expects) plus
    metadata: variant, seed/mood/associations, swatches and a few contrast
    checks. The result is deterministic for the same inputs.
    """
    variant = variant if variant in VARIANTS else "tonal"
    rules = _scheme_variant(seed_hex, variant)
    h = rules["primaryHue"]
    pc = rules["primaryChroma"]
    sc = rules["secondaryChroma"]
    tc = rules["tertiaryChroma"]
    th = rules["tertiaryHue"]
    nc = rules["neutralChroma"]
    vc = rules["variantChroma"]

    P = lambda t: tone(h, pc, t)          # noqa: E731
    S = lambda t: tone(h, sc, t)          # noqa: E731
    T = lambda t: tone(th, tc, t)         # noqa: E731
    N = lambda t: tone(h, nc, t)          # noqa: E731
    NV = lambda t: tone(h, vc, t)         # noqa: E731

    sem = _semantic_hues(rules["seedHue"])
    E = lambda t: tone(sem["error"], _clamp(pc, 44, 76), t)      # noqa: E731
    G = lambda t: tone(sem["success"], _clamp(sc + 18, 34, 52), t)  # noqa: E731
    W = lambda t: tone(sem["warning"], _clamp(sc + 30, 44, 64), t)  # noqa: E731
    I = lambda t: tone(sem["info"], _clamp(sc + 22, 38, 56), t)     # noqa: E731

    if dark:
        scheme = {
            "primary": P(rules["primaryToneDark"]), "onPrimary": P(18),
            "primaryContainer": P(30), "onPrimaryContainer": P(92),
            "secondary": S(80), "onSecondary": S(18),
            "secondaryContainer": S(30), "onSecondaryContainer": S(92),
            "tertiary": T(82), "onTertiary": T(18),
            "tertiaryContainer": T(30), "onTertiaryContainer": T(92),
            "error": E(80), "onError": E(16),
            "errorContainer": E(30), "onErrorContainer": E(92),
            "success": G(80), "onSuccess": G(16),
            "successContainer": G(30), "onSuccessContainer": G(92),
            "warning": W(84), "onWarning": W(16),
            "warningContainer": W(32), "onWarningContainer": W(94),
            "info": I(82), "onInfo": I(16),
            "infoContainer": I(30), "onInfoContainer": I(92),
            "background": N(6), "onBackground": N(92),
            "surface": N(6), "onSurface": N(92),
            "surfaceVariant": NV(26), "onSurfaceVariant": NV(80),
            "surfaceDim": N(6), "surfaceBright": N(26),
            "surfaceContainerLowest": N(4), "surfaceContainerLow": N(9),
            "surfaceContainer": N(12), "surfaceContainerHigh": N(16),
            "surfaceContainerHighest": N(21),
            "outline": NV(58), "outlineVariant": NV(28),
            "inverseSurface": N(92), "inverseOnSurface": N(18),
            "inversePrimary": P(40), "surfaceTint": P(82),
            "shadow": "#000000", "scrim": "#000000",
        }
        surface_tone = 6
    else:
        scheme = {
            "primary": P(rules["primaryToneLight"]), "onPrimary": P(100),
            "primaryContainer": P(88), "onPrimaryContainer": P(16),
            "secondary": S(40), "onSecondary": S(100),
            "secondaryContainer": S(90), "onSecondaryContainer": S(16),
            "tertiary": T(40), "onTertiary": T(100),
            "tertiaryContainer": T(90), "onTertiaryContainer": T(16),
            "error": E(40), "onError": E(100),
            "errorContainer": E(90), "onErrorContainer": E(16),
            "success": G(34), "onSuccess": G(100),
            "successContainer": G(90), "onSuccessContainer": G(16),
            "warning": W(38), "onWarning": W(100),
            "warningContainer": W(92), "onWarningContainer": W(18),
            "info": I(38), "onInfo": I(100),
            "infoContainer": I(90), "onInfoContainer": I(16),
            "background": N(99), "onBackground": N(10),
            "surface": N(99), "onSurface": N(10),
            "surfaceVariant": NV(90), "onSurfaceVariant": NV(32),
            "surfaceDim": N(87), "surfaceBright": N(99),
            "surfaceContainerLowest": N(100), "surfaceContainerLow": N(97),
            "surfaceContainer": N(95), "surfaceContainerHigh": N(92),
            "surfaceContainerHighest": N(90),
            "outline": NV(50), "outlineVariant": NV(80),
            "inverseSurface": N(20), "inverseOnSurface": N(95),
            "inversePrimary": P(80), "surfaceTint": P(rules["primaryToneLight"]),
            "shadow": "#000000", "scrim": "#000000",
        }
        surface_tone = 99

    seed_lch = rgb_to_lch(hex_to_rgb(seed_hex))
    associations = {
        "seed": {**association_for(rules["seedHue"]), "hex": seed_hex.lower()},
        "primary": {**association_for(h), "hex": scheme["primary"]},
        "secondary": {**association_for(h), "hex": scheme["secondary"]},
        "tertiary": {**association_for(th), "hex": scheme["tertiary"]},
        "success": {**association_for(sem["success"]), "hex": scheme["success"]},
        "warning": {**association_for(sem["warning"]), "hex": scheme["warning"]},
        "error": {**association_for(sem["error"]), "hex": scheme["error"]},
        "info": {**association_for(sem["info"]), "hex": scheme["info"]},
    }

    checks = {
        role: round(contrast(scheme[role], scheme[on]), 2)
        for role, on in (
            ("primary", "onPrimary"),
            ("surface", "onSurface"),
            ("surfaceContainer", "onSurface"),
            ("error", "onError"),
            ("success", "onSuccess"),
        )
    }

    return {
        **scheme,
        "md3": True,
        "variant": variant,
        "dark": dark,
        "source": source,
        "wallpaper": wallpaper,
        "seed": seed_hex.lower(),
        "seedTone": round(rules["seedTone"], 1),
        "surfaceTone": surface_tone,
        "mood": mood_for(seed_lch),
        "associations": associations,
        "swatches": swatches or [seed_hex.lower()],
        "contrast": checks,
    }


# ─────────────────────────── image → seed colour ───────────────────────────


def _score_colour(rgb: tuple[float, float, float], share: float) -> float:
    lstar, chroma, _ = rgb_to_lch(rgb)
    # Mid tones carry the character of a wallpaper; pure black/white pixels
    # are backgrounds and make terrible accents.
    mid = max(0.15, 1 - abs(lstar - 55) / 55)
    return chroma * (0.35 + math.sqrt(max(share, 1e-4))) * mid


def _pil_colours(path: Path, limit: int = 16) -> list[tuple[str, float]]:
    from PIL import Image  # imported lazily: seeds still work without Pillow

    with Image.open(path) as image:
        image = image.convert("RGB")
        image.thumbnail((96, 96))
        quant = image.quantize(colors=limit, method=Image.MEDIANCUT)
    pal = quant.getpalette() or []
    counts = quant.getcolors() or []
    total = sum(count for count, _ in counts) or 1
    out = []
    for count, index in counts:
        base = index * 3
        if base + 2 >= len(pal):
            continue
        rgb = tuple(pal[base + i] / 255 for i in range(3))
        out.append((rgb_to_hex(rgb), count / total))
    return out


def _magick_colours(path: Path, limit: int = 16) -> list[tuple[str, float]]:
    binary = shutil.which("magick") or shutil.which("convert")
    if not binary:
        return []
    try:
        result = subprocess.run(
            [binary, str(path), "-resize", "96x96!", "-colors", str(limit),
             "-depth", "8", "txt:-"],
            capture_output=True, text=True, timeout=20, check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return []
    counts: dict[str, int] = {}
    for line in result.stdout.splitlines():
        match = re.search(r"#([0-9a-fA-F]{6})", line)
        if match:
            key = "#" + match.group(1).lower()
            counts[key] = counts.get(key, 0) + 1
    total = sum(counts.values()) or 1
    return [(colour, count / total) for colour, count in counts.items()]


def image_colours(path: str | Path, limit: int = 16) -> list[tuple[str, float]]:
    """Return (hex, share) pairs for the dominant colours of an image."""
    path = Path(path)
    if not path.is_file():
        raise FileNotFoundError(path)
    try:
        colours = _pil_colours(path, limit)
    except Exception:  # noqa: BLE001 - Pillow missing/broken, try ImageMagick
        colours = _magick_colours(path, limit)
    if not colours:
        raise RuntimeError("cannot sample image: install Pillow or ImageMagick")
    return colours


def extract_seed(path: str | Path, limit: int = 16) -> tuple[str, list[str]]:
    """Pick the most characteristic accent colour of an image."""
    sampled = image_colours(path, limit)
    scored = []
    for colour, share in sampled:
        lstar, chroma, _ = rgb_to_lch(hex_to_rgb(colour))
        if lstar < 16 or lstar > 90 or chroma < 4:
            continue
        scored.append((_score_colour(hex_to_rgb(colour), share), colour, share))
    if not scored:
        # A near-monochrome wallpaper: fall back to the lightest visible tone.
        scored = [(_score_colour(hex_to_rgb(c), s), c, s) for c, s in sampled]
    scored.sort(reverse=True)
    # Swatches include neutrals too — useful for a palette preview even when
    # only one colour is chromatic enough to be the seed.
    swatches: list[str] = []
    for colour, _ in sampled:
        if colour not in swatches:
            swatches.append(colour)
    for _, colour, _ in scored:
        if colour not in swatches:
            swatches.append(colour)
    return scored[0][1], swatches[:8]


def scheme_from_image(
    path: str | Path,
    *,
    dark: bool = True,
    variant: str = "tonal",
) -> dict:
    seed, swatches = extract_seed(path)
    return build_scheme(
        seed, dark=dark, variant=variant,
        source="wallpaper", wallpaper=os.path.abspath(str(path)), swatches=swatches,
    )


# ─────────────────────────────────── CLI ───────────────────────────────────


def scheme_to_css(scheme: dict) -> str:
    lines = [":root {"]
    for key, value in scheme.items():
        if isinstance(value, str) and value.startswith("#"):
            css_name = re.sub(r"([A-Z])", lambda m: "-" + m.group(1).lower(), key)
            lines.append(f"  --{css_name}: {value};")
    lines.append("}")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="palette.py",
        description="Generate an Edots colour scheme from a wallpaper or a seed colour.",
    )
    parser.add_argument("image", nargs="?", help="wallpaper image (PNG/JPEG/WebP)")
    parser.add_argument("--seed", help="use this hex colour instead of sampling an image")
    parser.add_argument("--variant", default="tonal", choices=VARIANTS,
                        help="palette character (default: tonal)")
    parser.add_argument("--light", action="store_true", help="light scheme instead of dark")
    parser.add_argument("--json", action="store_true", help="print the full scheme as JSON")
    parser.add_argument("--css", action="store_true", help="print CSS custom properties")
    parser.add_argument("--swatches", action="store_true", help="print only the dominant colours")
    parser.add_argument("--picker", action="store_true",
                        help="print just the seed colour (useful for scripts)")
    args = parser.parse_args(argv)

    if not args.image and not args.seed:
        parser.error("pass a wallpaper image or --seed #rrggbb")
    if args.image and args.seed:
        parser.error("choose either an image or --seed, not both")

    if args.seed:
        seed = args.seed if args.seed.startswith("#") else "#" + args.seed
        scheme = build_scheme(seed, dark=not args.light, variant=args.variant)
    elif args.swatches or args.picker:
        seed, swatches = extract_seed(args.image)
        if args.picker:
            print(seed)
            return 0
        print("\n".join(swatches))
        return 0
    else:
        scheme = scheme_from_image(args.image, dark=not args.light, variant=args.variant)

    if args.swatches:
        print("\n".join(scheme["swatches"]))
    elif args.css:
        print(scheme_to_css(scheme))
    elif args.json:
        print(json.dumps(scheme, indent=2))
    else:
        names = " · ".join(
            f"{role}: {data['name']}" for role, data in scheme["associations"].items()
            if role in ("primary", "secondary", "tertiary")
        )
        print(f"{scheme['mood']} · {scheme['variant']} · seed {scheme['seed']}")
        print(names)
        for role in ("primary", "secondary", "tertiary", "surface", "surfaceContainer", "outline"):
            print(f"  {role:<20} {scheme[role]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
