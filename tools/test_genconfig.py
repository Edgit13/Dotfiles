#!/usr/bin/env python3
"""Tests for edots/bin/genconfig.py — run directly or via tools/lint.sh."""

import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GENCONFIG = ROOT / "edots" / "bin" / "genconfig.py"

spec = importlib.util.spec_from_file_location("genconfig", GENCONFIG)
genconfig = importlib.util.module_from_spec(spec)
spec.loader.exec_module(genconfig)


def hardware(tier="mid", laptop=False, virtual=False, vendors=("intel",),
             ram_mb=8192, threads=8, vram_mb=0):
    effects = {"low": "minimal", "mid": "balanced", "high": "full"}[tier]
    return {
        "schema": 2,
        "os": {"distro": "Test", "kernel": "test", "arch": "x86_64"},
        "cpu": {"vendor": "GenuineIntel", "model": "Test CPU", "cores": threads,
                "threads": threads, "avx2": True},
        "memory": {"total_mb": ram_mb, "swap_mb": 0},
        "gpu": {"names": "Test GPU" if vendors else "", "vendors": list(vendors),
                "vram_mb": vram_mb},
        "disk": {"kind": "nvme", "free_gb": 100, "total_gb": 500},
        "machine": {"laptop": laptop, "uefi": True, "virtual": virtual,
                    "vm_kind": "kvm" if virtual else ""},
        "tuning": {"microcode": "", "build_jobs": 4},
        "profile": {
            "tier": tier,
            "effects": effects,
            "llm": {"model": "", "size": "", "budget_mb": 0, "accel": "cpu"},
        },
    }


def display(width=1920, height=1080, scale=1.0, physical=(530, 300), refresh=60.0):
    data = genconfig.fallback_display("test")
    data.update({
        "primary": "TEST-1",
        "description": "Test display",
        "count": 1,
        "outputs": ["TEST-1"],
        "enabled": True,
        "width": width,
        "height": height,
        "refresh": refresh,
        "scale": scale,
        "logical_width": round(width / scale),
        "logical_height": round(height / scale),
        "physical_width_mm": physical[0],
        "physical_height_mm": physical[1],
        "portrait": height > width,
    })
    if physical[0] and physical[1]:
        import math
        diag = math.hypot(*physical) / 25.4
        data["diagonal_inches"] = round(diag, 2)
        data["ppi"] = round(math.hypot(width, height) / diag, 1)
        data["logical_ppi"] = round(
            math.hypot(data["logical_width"], data["logical_height"]) / diag, 1
        )
    return data


LOCALE_EN = {
    "locale": "en_US.UTF-8", "language": "en", "country": "us",
    "hour12": True, "dateFormat": "MMMM d",
    "fullDateFormat": "EEEE, MMMM d", "source": "test",
}
LOCALE_UK = {
    "locale": "uk_UA.UTF-8", "language": "uk", "country": "ua",
    "hour12": False, "dateFormat": "d MMMM",
    "fullDateFormat": "EEEE, d MMMM", "source": "test",
}
APPS = {
    "terminal": "ghostty",
    "fileManager": "nautilus",
    "browser": "firefox",
    "pinned": ["firefox", "ghostty", "nautilus"],
}
FEATURES = {
    "bluetooth": True, "sensors": True, "vaapi": False,
    "renderNodes": ["/dev/dri/renderD128"],
    "powerProfiles": True, "mangoHud": False,
}


def build(tier="mid", laptop=False, virtual=False, vendors=("intel",),
          ram_mb=8192, threads=8, disp=None, loc=LOCALE_EN, apps=APPS,
          features=None, profile=None, scale=None):
    return genconfig.build_configs(
        hw=hardware(tier=tier, laptop=laptop, virtual=virtual, vendors=vendors,
                    ram_mb=ram_mb, threads=threads),
        display=disp or display(),
        loc=loc,
        apps=apps,
        features=FEATURES if features is None else features,
        profile=profile,
        scale=scale,
    )


class SchemaTests(unittest.TestCase):
    def test_schema_parses_all_files(self):
        defaults, fields = genconfig.load_schema()
        self.assertGreaterEqual(len(fields), 200)
        expected = {
            "general.json", "theme.json", "bar.json", "clock.json",
            "monitor.json", "widgets.json", "lockscreen.json", "session.json",
            "capture.json", "nightlight.json", "updates.json", "colors.json",
        }
        self.assertTrue(expected.issubset(set(defaults)))
        self.assertEqual(defaults["theme.json"]["uiScale"], 1.0)
        self.assertEqual(defaults["bar.json"]["scale"], 1.0)
        self.assertEqual(defaults["general.json"]["settings"], {
            "windowMode": "overlay",
            "closeOnBackdrop": True,
            "pageOrder": [],
            "hiddenPages": [],
        })
        self.assertIs(defaults["bar.json"]["modules"]["battery"], True)
        self.assertIs(defaults["lockscreen.json"]["clock24h"], True)
        self.assertEqual(defaults["bar.json"]["layout"]["active"], "dwindle")
        self.assertEqual(defaults["bar.json"]["workspaces"], {
            "tagCount": 9,
            "tagGather": False,
            "tagRules": {},
        })
        self.assertEqual(defaults["bar.json"]["notif"]["width"], 380)

    def test_generated_configs_include_settings_defaults(self):
        configs, _ = build()
        self.assertEqual(configs["general.json"]["settings"], {
            "windowMode": "overlay",
            "closeOnBackdrop": True,
            "pageOrder": [],
            "hiddenPages": [],
        })

    def test_schema_covers_generated_configs(self):
        configs, _ = build()
        _defaults, fields = genconfig.load_schema()

        def has(data, path):
            current = data
            for part in path.split("."):
                if not isinstance(current, dict) or part not in current:
                    return False
                current = current[part]
            return True

        missing = [
            (field["file"], field["path"])
            for field in fields
            if field["file"] != "colors.json"
            and not has(configs.get(field["file"], {}), field["path"])
        ]
        self.assertEqual(missing, [])

    def test_generated_files_are_exactly_the_managed_set(self):
        configs, _ = build()
        self.assertEqual(set(configs), set(genconfig.MANAGED_FILES))
        self.assertNotIn("colors.json", configs)


class ProfileTests(unittest.TestCase):
    def test_low_laptop_is_light(self):
        configs, context = build(tier="low", laptop=True, ram_mb=4096, threads=4)
        self.assertEqual(context["profile"], "low")
        self.assertTrue(configs["theme.json"]["reduceMotion"])
        self.assertFalse(configs["theme.json"]["shadows"])
        self.assertEqual(configs["bar.json"]["style"], "pill")
        self.assertFalse(configs["widgets.json"]["enabled"])
        self.assertFalse(configs["dock.json"]["dock"]["enabled"])
        self.assertTrue(configs["bar.json"]["modules"]["battery"])
        self.assertEqual(configs["session.json"]["suspendMinutes"], 20)
        self.assertEqual(configs["monitor.json"]["shellMemLimit"], 512)
        self.assertEqual(configs["bar.json"]["record"]["encoder"], "software")

    def test_high_desktop_gets_full_effects_and_dock(self):
        configs, context = build(tier="high", laptop=False, ram_mb=32768,
                                 threads=16, vendors=("amd",),
                                 features={**FEATURES, "vaapi": True})
        self.assertEqual(context["profile"], "high")
        self.assertFalse(configs["theme.json"]["reduceMotion"])
        self.assertTrue(configs["theme.json"]["shadows"])
        self.assertEqual(configs["bar.json"]["style"], "full")
        self.assertTrue(configs["widgets.json"]["enabled"])
        self.assertTrue(configs["dock.json"]["dock"]["enabled"])
        self.assertFalse(configs["bar.json"]["modules"]["battery"])
        self.assertEqual(configs["session.json"]["suspendMinutes"], 0)
        self.assertEqual(configs["bar.json"]["record"]["encoder"], "vaapi")
        self.assertEqual(configs["dock.json"]["apps"]["pinned"], APPS["pinned"])

    def test_virtual_machine_downgrades_effects(self):
        configs, context = build(tier="high", virtual=True, vendors=())
        self.assertEqual(context["profile"], "mid")
        self.assertEqual(context["effects"], "balanced")
        self.assertFalse(configs["widgets.json"]["enabled"])
        self.assertFalse(configs["dock.json"]["dock"]["enabled"])
        self.assertFalse(configs["lockscreen.json"]["parallax"])

    def test_bluetooth_and_sensors_follow_hardware(self):
        without, _ = build(features={**FEATURES, "bluetooth": False, "sensors": False})
        self.assertFalse(without["bar.json"]["modules"]["bluetooth"])
        self.assertNotIn("bluetooth", without["bar.json"]["modules"]["order"])
        self.assertFalse(without["bar.json"]["gamemode"]["overlayTemps"])
        with_both, _ = build()
        self.assertTrue(with_both["bar.json"]["modules"]["bluetooth"])
        self.assertIn("bluetooth", with_both["bar.json"]["modules"]["order"])
        self.assertTrue(with_both["bar.json"]["gamemode"]["overlayTemps"])

    def test_installer_never_changes_the_home_directory(self):
        home_before = list(Path.home().glob(".config/quickshell/config/*.json"))
        build()
        home_after = list(Path.home().glob(".config/quickshell/config/*.json"))
        self.assertEqual(
            [p.stat().st_mtime_ns for p in home_before],
            [p.stat().st_mtime_ns for p in home_after],
        )


class DisplayAndLocaleTests(unittest.TestCase):
    def test_ui_scale_tracks_logical_density(self):
        configs, _ = build(disp=display(1920, 1080, physical=(530, 300)))
        self.assertEqual(configs["theme.json"]["uiScale"], 0.90)
        self.assertEqual(configs["bar.json"]["scale"], 0.90)

        laptop, _ = build(disp=display(1920, 1080, physical=(310, 170)))
        self.assertEqual(laptop["theme.json"]["uiScale"], 1.15)
        self.assertEqual(laptop["bar.json"]["scale"], 1.15)

        forced, _ = build(scale=1.3)
        self.assertEqual(forced["theme.json"]["uiScale"], 1.30)
        self.assertEqual(forced["bar.json"]["scale"], 1.30)

    def test_portrait_display_gets_a_vertical_bar(self):
        configs, _ = build(disp=display(1080, 1920, physical=(300, 530)))
        self.assertEqual(configs["bar.json"]["position"], "left")

    def test_uk_locale(self):
        configs, _ = build(loc=LOCALE_UK)
        self.assertEqual(configs["general.json"]["language"], "uk")
        self.assertFalse(configs["clock.json"]["hour12"])
        self.assertTrue(configs["lockscreen.json"]["clock24h"])
        self.assertEqual(configs["clock.json"]["dateFormat"], "d MMMM")
        self.assertEqual(configs["capture.json"]["ocrLang"], "auto")

    def test_us_locale(self):
        configs, _ = build(loc=LOCALE_EN)
        self.assertEqual(configs["general.json"]["language"], "en")
        self.assertTrue(configs["clock.json"]["hour12"])
        self.assertFalse(configs["lockscreen.json"]["clock24h"])
        self.assertEqual(configs["clock.json"]["dateFormat"], "MMMM d")


class WriteTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dest = Path(self.tmp.name) / "config"
        self.state = Path(self.tmp.name) / "state"
        self.configs, self.context = build()

    def tearDown(self):
        self.tmp.cleanup()

    def run_plan(self, mode="create"):
        actions = genconfig.plan(self.configs, self.dest, mode=mode)
        written, backup, errors = genconfig.apply_plan(
            actions, self.configs, self.dest, self.state / "config-backups"
        )
        return actions, written, backup, errors

    def test_create_writes_valid_json(self):
        actions, written, backup, errors = self.run_plan()
        self.assertEqual(errors, [])
        self.assertEqual(set(written), set(genconfig.MANAGED_FILES))
        self.assertIsNone(backup)
        for name in genconfig.MANAGED_FILES:
            data = json.loads((self.dest / name).read_text(encoding="utf-8"))
            self.assertIsInstance(data, dict)

    def test_create_never_overwrites_existing_files(self):
        self.dest.mkdir(parents=True)
        sentinel = '{"mine": true}\n'
        (self.dest / "theme.json").write_text(sentinel, encoding="utf-8")
        actions, written, backup, errors = self.run_plan()
        self.assertEqual(errors, [])
        self.assertNotIn("theme.json", written)
        self.assertEqual((self.dest / "theme.json").read_text(encoding="utf-8"), sentinel)
        action = next(a for a in actions if a["file"] == "theme.json")
        self.assertEqual(action["action"], "keep")

    def test_update_adds_missing_keys_and_keeps_values(self):
        self.dest.mkdir(parents=True)
        (self.dest / "bar.json").write_text(
            '{"notif": {"dnd": true}}\n', encoding="utf-8"
        )
        actions, written, backup, errors = self.run_plan(mode="update")
        self.assertEqual(errors, [])
        self.assertIn("bar.json", written)
        data = json.loads((self.dest / "bar.json").read_text(encoding="utf-8"))
        self.assertIs(data["notif"]["dnd"], True)
        self.assertEqual(data["notif"]["width"], self.configs["bar.json"]["notif"]["width"])

    def test_force_backs_up_before_replacing(self):
        self.dest.mkdir(parents=True)
        sentinel = '{"notif": {"dnd": true}}\n'
        (self.dest / "bar.json").write_text(sentinel, encoding="utf-8")
        actions, written, backup, errors = self.run_plan(mode="force")
        self.assertEqual(errors, [])
        self.assertIn("bar.json", written)
        self.assertIsNotNone(backup)
        self.assertEqual((backup / "bar.json").read_text(encoding="utf-8"), sentinel)
        data = json.loads((self.dest / "bar.json").read_text(encoding="utf-8"))
        self.assertIs(data["notif"]["dnd"], self.configs["bar.json"]["notif"]["dnd"])

    def test_update_leaves_invalid_json_alone(self):
        self.dest.mkdir(parents=True)
        (self.dest / "bar.json").write_text("{ broken\n", encoding="utf-8")
        actions, written, backup, errors = self.run_plan(mode="update")
        self.assertNotIn("bar.json", written)
        self.assertTrue(errors)
        self.assertEqual((self.dest / "bar.json").read_text(encoding="utf-8"), "{ broken\n")


class CliTests(unittest.TestCase):
    def test_status_json_is_machine_readable(self):
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp) / "config"
            state = Path(tmp) / "state"
            import io
            from contextlib import redirect_stdout
            buffer = io.StringIO()
            with redirect_stdout(buffer):
                code = genconfig.main([
                    "status", "--json", "--dest", str(dest), "--state-dir", str(state),
                ])
            self.assertEqual(code, 0)
            data = json.loads(buffer.getvalue())
            self.assertIn("profile", data)
            self.assertIn("missing", data)
            self.assertEqual(len(data["missing"]), len(genconfig.MANAGED_FILES))

    def test_generate_dry_run_writes_nothing(self):
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp) / "config"
            state = Path(tmp) / "state"
            import io
            from contextlib import redirect_stdout
            buffer = io.StringIO()
            with redirect_stdout(buffer):
                code = genconfig.main([
                    "generate", "--dry-run", "--json",
                    "--dest", str(dest), "--state-dir", str(state),
                ])
            self.assertEqual(code, 0)
            self.assertFalse(dest.exists())
            self.assertFalse(state.exists())
            data = json.loads(buffer.getvalue())
            self.assertTrue(data["dryRun"])
            self.assertEqual(data["summary"].get("create"), len(genconfig.MANAGED_FILES))


if __name__ == "__main__":
    unittest.main(verbosity=2)
