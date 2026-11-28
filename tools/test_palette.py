#!/usr/bin/env python3
"""Tests for the native Edots palette engine (mango/scripts/palette.py)."""

import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MODULE_PATH = REPO / "mango" / "scripts" / "palette.py"

spec = importlib.util.spec_from_file_location("edots_palette", MODULE_PATH)
palette = importlib.util.module_from_spec(spec)
spec.loader.exec_module(palette)

REQUIRED_ROLES = (
    "primary onPrimary primaryContainer onPrimaryContainer "
    "secondary onSecondary secondaryContainer onSecondaryContainer "
    "tertiary onTertiary tertiaryContainer onTertiaryContainer "
    "error onError errorContainer onErrorContainer "
    "success onSuccess successContainer onSuccessContainer "
    "warning onWarning warningContainer onWarningContainer "
    "info onInfo infoContainer onInfoContainer "
    "background onBackground surface onSurface surfaceVariant onSurfaceVariant "
    "surfaceDim surfaceBright surfaceContainerLowest surfaceContainerLow "
    "surfaceContainer surfaceContainerHigh surfaceContainerHighest "
    "outline outlineVariant inverseSurface inverseOnSurface inversePrimary "
    "surfaceTint shadow scrim"
).split()


class ColourMath(unittest.TestCase):
    def test_hex_roundtrip(self):
        for value in ("#000000", "#ffffff", "#6b4eba", "#74e7c8", "#d71921"):
            self.assertEqual(palette.rgb_to_hex(palette.hex_to_rgb(value)), value)

    def test_short_hex(self):
        self.assertEqual(palette.hex_to_rgb("#abc"), palette.hex_to_rgb("#aabbcc"))

    def test_lch_roundtrip(self):
        for value in ("#6b4eba", "#74e7c8", "#e01b24", "#8fbf6a", "#f4f1ea", "#111827"):
            lstar, chroma, hue = palette.rgb_to_lch(palette.hex_to_rgb(value))
            rebuilt = palette.tone(hue, chroma, lstar)
            # Gamut clipping can move a channel by one or two steps.
            a = palette.hex_to_rgb(value)
            b = palette.hex_to_rgb(rebuilt)
            for left, right in zip(a, b):
                self.assertAlmostEqual(left, right, delta=0.02, msg=f"{value} -> {rebuilt}")

    def test_tone_extremes(self):
        self.assertEqual(palette.tone(120, 40, 0), "#000000")
        self.assertEqual(palette.tone(120, 40, 100), "#ffffff")

    def test_contrast(self):
        self.assertGreater(palette.contrast("#000000", "#ffffff"), 20)
        self.assertEqual(palette.contrast("#777777", "#777777"), 1.0)

    def test_blend_hue_shortest_arc(self):
        self.assertAlmostEqual(palette.blend_hue(350, 10, 0.5) % 360, 0, delta=0.01)
        self.assertAlmostEqual(palette.blend_hue(10, 350, 0.5) % 360, 0, delta=0.01)


class Schemes(unittest.TestCase):
    SEEDS = ("#6b4eba", "#74e7c8", "#e01b24", "#8fbf6a", "#f4f1ea", "#111827", "#d4a017")

    def test_all_roles_present(self):
        for seed in self.SEEDS:
            for variant in palette.VARIANTS:
                for dark in (True, False):
                    scheme = palette.build_scheme(seed, dark=dark, variant=variant)
                    for role in REQUIRED_ROLES:
                        self.assertIn(role, scheme, f"{role} missing for {seed}/{variant}")
                        self.assertRegex(scheme[role], r"^#[0-9a-f]{6}$")

    def test_readable_pairs(self):
        for seed in self.SEEDS:
            for dark in (True, False):
                scheme = palette.build_scheme(seed, dark=dark)
                for fg, bg in (
                    ("onPrimary", "primary"),
                    ("onSurface", "surface"),
                    ("onSurface", "surfaceContainer"),
                    ("onError", "error"),
                    ("onSuccess", "success"),
                    ("onWarning", "warning"),
                    ("onInfo", "info"),
                ):
                    ratio = palette.contrast(scheme[fg], scheme[bg])
                    self.assertGreaterEqual(
                        ratio, 4.5, f"{seed} dark={dark}: {fg}/{bg} = {ratio:.2f}"
                    )

    def test_dark_and_light_differ(self):
        dark = palette.build_scheme("#6b4eba", dark=True)
        light = palette.build_scheme("#6b4eba", dark=False)
        self.assertLess(
            palette.luminance(dark["surface"]), palette.luminance(light["surface"])
        )
        self.assertEqual(dark["dark"], True)
        self.assertEqual(light["dark"], False)

    def test_variants_are_distinct(self):
        primaries = {
            variant: palette.build_scheme("#6b4eba", variant=variant)["primary"]
            for variant in palette.VARIANTS
        }
        self.assertGreaterEqual(len(set(primaries.values())), 3, primaries)
        vibrant = palette.build_scheme("#6b4eba", variant="vibrant")
        tonal = palette.build_scheme("#6b4eba", variant="tonal")
        _, vibrant_chroma, _ = palette.rgb_to_lch(palette.hex_to_rgb(vibrant["primary"]))
        _, tonal_chroma, _ = palette.rgb_to_lch(palette.hex_to_rgb(tonal["primary"]))
        self.assertGreater(vibrant_chroma, tonal_chroma)

    def test_associations_and_mood(self):
        scheme = palette.build_scheme("#6b4eba")
        self.assertIn("mood", scheme)
        self.assertTrue(scheme["mood"])
        for role in ("seed", "primary", "secondary", "tertiary", "success", "warning", "error", "info"):
            data = scheme["associations"][role]
            self.assertTrue(data["name"])
            self.assertTrue(data["temperature"])
            self.assertGreaterEqual(len(data["keywords"]), 1)
            self.assertRegex(data["hex"], r"^#[0-9a-f]{6}$")

    def test_deterministic(self):
        first = palette.build_scheme("#6b4eba", variant="expressive")
        second = palette.build_scheme("#6b4eba", variant="expressive")
        self.assertEqual(first, second)

    def test_unknown_variant_falls_back(self):
        scheme = palette.build_scheme("#6b4eba", variant="nope")
        self.assertEqual(scheme["variant"], "tonal")

    def test_swatches_and_source(self):
        scheme = palette.build_scheme("#6b4eba", source="accent", swatches=["#6b4eba", "#cdbff0"])
        self.assertEqual(scheme["source"], "accent")
        self.assertEqual(len(scheme["swatches"]), 2)

    def test_css_output(self):
        css = palette.scheme_to_css(palette.build_scheme("#6b4eba"))
        self.assertIn("--primary:", css)
        self.assertIn("--surface-container:", css)
        self.assertNotIn("associations", css)


class ImageSampling(unittest.TestCase):
    def _write_png(self, path, size=(64, 64)):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("Pillow is not installed")
        image = Image.new("RGB", size, (12, 16, 24))
        for x in range(size[0] // 3, size[0] * 2 // 3):
            for y in range(size[1] // 3, size[1] * 2 // 3):
                image.putpixel((x, y), (224, 176, 80))
        image.save(path)

    def test_extract_seed_prefers_the_accent(self):
        with tempfile.TemporaryDirectory(dir="/tmp/opencode") as tmp:
            image = Path(tmp) / "wall.png"
            self._write_png(image)
            seed, swatches = palette.extract_seed(image)
            lstar, chroma, hue = palette.rgb_to_lch(palette.hex_to_rgb(seed))
            self.assertGreater(chroma, 20)
            self.assertGreater(lstar, 30)
            self.assertLess(lstar, 85)
            # Gold sits around hue 70–100 in LCh.
            self.assertLess(palette.hue_distance(hue, 85), 35)
            self.assertGreaterEqual(len(swatches), 2)

    def test_scheme_from_image_metadata(self):
        with tempfile.TemporaryDirectory(dir="/tmp/opencode") as tmp:
            image = Path(tmp) / "wall.png"
            self._write_png(image)
            scheme = palette.scheme_from_image(image, dark=False, variant="vibrant")
            self.assertEqual(scheme["source"], "wallpaper")
            self.assertEqual(scheme["variant"], "vibrant")
            self.assertTrue(scheme["wallpaper"].endswith("wall.png"))
            self.assertFalse(scheme["dark"])

    def test_missing_image(self):
        with self.assertRaises(FileNotFoundError):
            palette.extract_seed("/tmp/opencode/definitely-not-a-wallpaper.png")


class Cli(unittest.TestCase):
    def test_seed_json(self):
        code = palette.main(["--seed", "#6b4eba", "--json"])
        self.assertEqual(code, 0)

    def test_css(self):
        self.assertEqual(palette.main(["--seed", "#8fbf6a", "--css"]), 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
