#!/usr/bin/env python3
"""Tests for edots/bin/pkgman.py — the product manager."""

import contextlib
import importlib.util
import io
import json
import os
import shutil
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MODULE = REPO / "edots" / "bin" / "pkgman.py"

spec = importlib.util.spec_from_file_location("edots_pkgman", MODULE)
pkgman = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pkgman)


def run(args: list[str]) -> tuple[int, str]:
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        code = pkgman.main(args)
    return code, out.getvalue()


class Sandbox(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="pkg-"))
        self.home = self.tmp / "home"
        self.state = self.tmp / "state"
        self.home.mkdir()
        self.env = {
            "EDOTS_PKG_HOME": str(self.home),
            "EDOTS_PKG_STATE": str(self.state),
        }
        self._saved = {key: os.environ.get(key) for key in self.env}
        os.environ.update(self.env)
        os.environ.pop("EDOTS_PKG_CATALOG", None)

    def tearDown(self):
        for key, value in self._saved.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        shutil.rmtree(self.tmp, ignore_errors=True)


class CatalogTests(Sandbox):
    def test_default_catalog_is_valid(self):
        catalog = pkgman.load_catalog(REPO / "edots" / "products.json")
        self.assertEqual(catalog["schema"], 1)
        self.assertEqual(
            sorted(catalog["products"]),
            sorted(["edots-desktop", "nook-wallpapers", "nook-toolbox", "edots-plugins"]),
        )
        for product_id, product in catalog["products"].items():
            self.assertEqual(product["id"], product_id)
            self.assertTrue(product["license"])
            self.assertIn(product["install"]["type"], pkgman.INSTALL_TYPES)

    def _write_catalog(self, payload: dict) -> Path:
        path = self.tmp / "catalog.json"
        path.write_text(json.dumps(payload), encoding="utf-8")
        return path

    def _product(self, install: dict) -> dict:
        return {
            "products": {
                "x": {
                    "name": "X", "version": "1.0.0", "license": "MIT",
                    "install": install,
                }
            }
        }

    def test_rejects_unknown_install_type(self):
        path = self._write_catalog({"schema": 1, "products": {"x": {
            "name": "X", "version": "1", "license": "MIT", "install": {"type": "wat"},
        }}})
        with self.assertRaises(pkgman.CatalogError):
            pkgman.load_catalog(path)

    def test_rejects_target_outside_home(self):
        path = self._write_catalog({"schema": 1, **self._product({
            "type": "links",
            "items": [{"source": "edots/tool-manager/upkg", "target": "~/../../etc/passwd"}],
        })})
        with self.assertRaises(pkgman.CatalogError):
            pkgman.load_catalog(path)

    def test_rejects_source_outside_repo(self):
        path = self._write_catalog({"schema": 1, **self._product({
            "type": "links",
            "items": [{"source": "../outside", "target": "~/.local/bin/x"}],
        })})
        with self.assertRaises(pkgman.CatalogError):
            pkgman.load_catalog(path)

    def test_rejects_bad_schema(self):
        path = self._write_catalog({"schema": 9, "products": {}})
        with self.assertRaises(pkgman.CatalogError):
            pkgman.load_catalog(path)


class ListingTests(Sandbox):
    def test_list_json(self):
        code, out = run(["list", "--json"])
        self.assertEqual(code, 0)
        rows = json.loads(out)
        self.assertEqual(len(rows), 4)
        self.assertTrue(all(row["installed"] is False for row in rows))
        self.assertTrue(all(row["version"] for row in rows))

    def test_list_human_does_not_call_missing_products_broken(self):
        code, out = run(["list"])
        self.assertEqual(code, 0)
        self.assertIn("○", out)
        self.assertNotRegex(out, r"(?m)^  ◐ ")

    def test_info_and_search(self):
        code, out = run(["info", "nook-toolbox", "--json"])
        self.assertEqual(code, 0)
        info = json.loads(out)
        self.assertEqual(info["name"], "Nook Toolbox")
        self.assertEqual(info["install"]["type"], "links")

        code, out = run(["search", "wallpaper", "--json"])
        self.assertEqual(code, 0)
        ids = [row["id"] for row in json.loads(out)]
        self.assertIn("nook-wallpapers", ids)

        code, out = run(["search", "zzzz", "--json"])
        self.assertEqual(code, 1)
        self.assertEqual(json.loads(out), [])

    def test_unknown_product(self):
        code, out = run(["info", "nope"])
        self.assertEqual(code, 1)
        self.assertIn("unknown product", out)


class InstallTests(Sandbox):
    def _state(self) -> dict:
        path = self.state / "products.json"
        return json.loads(path.read_text()) if path.exists() else {}

    def test_dry_run_writes_nothing(self):
        code, out = run(["install", "--dry-run", "nook-toolbox"])
        self.assertEqual(code, 0)
        self.assertIn("would link", out)
        self.assertIn("nothing written", out)
        self.assertFalse((self.home / ".local" / "bin" / "upkg").exists())
        self.assertEqual(self._state(), {})

    def test_install_links_and_verify_and_remove(self):
        code, _ = run(["install", "nook-toolbox"])
        self.assertEqual(code, 0)
        link = self.home / ".local" / "bin" / "upkg"
        self.assertTrue(link.is_symlink())
        self.assertEqual(link.resolve(), (REPO / "edots" / "tool-manager" / "upkg").resolve())
        self.assertIn("nook-toolbox", self._state()["products"])

        code, out = run(["verify", "nook-toolbox"])
        self.assertEqual(code, 0)

        code, out = run(["list", "--json"])
        rows = {row["id"]: row for row in json.loads(out)}
        self.assertTrue(rows["nook-toolbox"]["installed"])

        code, _ = run(["remove", "nook-toolbox"])
        self.assertEqual(code, 0)
        self.assertFalse(link.exists())
        self.assertNotIn("nook-toolbox", self._state().get("products", {}))

    def test_install_is_idempotent(self):
        self.assertEqual(run(["install", "nook-toolbox"])[0], 0)
        code, out = run(["install", "nook-toolbox"])
        self.assertEqual(code, 0)
        self.assertIn("already installed", out)

    def test_force_backs_up_a_foreign_file(self):
        target = self.home / ".local" / "bin" / "upkg"
        target.parent.mkdir(parents=True)
        target.write_text("mine\n")

        code, out = run(["install", "nook-toolbox"])
        self.assertEqual(code, 1)
        self.assertIn("use --force", out)
        self.assertEqual(target.read_text(), "mine\n")

        code, out = run(["install", "--force", "nook-toolbox"])
        self.assertEqual(code, 0)
        self.assertTrue(target.is_symlink())
        backups = list((self.state / "backups").rglob("upkg"))
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].read_text(), "mine\n")

    def test_copy_install_and_trash_on_remove(self):
        code, out = run(["install", "--skip-requirements", "edots-plugins"])
        self.assertEqual(code, 0)
        plugins_root = self.home / ".config" / "edots" / "plugins"
        world_clock = plugins_root / "world-clock" / "plugin.json"
        mini_games = plugins_root / "mini-games" / "plugin.json"
        self.assertTrue(world_clock.is_file())
        self.assertTrue(mini_games.is_file())
        self.assertTrue((plugins_root / "mini-games" / "MiniGames.qml").is_file())

        code, out = run(["verify", "edots-plugins"])
        self.assertEqual(code, 0)

        code, _ = run(["remove", "edots-plugins"])
        self.assertEqual(code, 0)
        self.assertFalse(world_clock.exists())
        self.assertFalse(mini_games.exists())
        trashed = list((self.state / "removed").rglob("plugin.json"))
        self.assertEqual(len(trashed), 2)

    def test_missing_product_dependency_blocks(self):
        code, out = run(["install", "edots-plugins"])
        self.assertEqual(code, 1)
        self.assertIn("product:edots-desktop", out)
        self.assertFalse((self.home / ".config" / "edots" / "plugins").exists())

    def test_git_dry_run(self):
        code, out = run(["install", "--dry-run", "nook-wallpapers"])
        self.assertEqual(code, 0)
        self.assertIn("git clone", out)
        self.assertFalse((self.home / "Pictures").exists())

    def test_remove_keeps_foreign_symlink(self):
        self.assertEqual(run(["install", "nook-toolbox"])[0], 0)
        foreign = self.home / ".local" / "bin" / "upkg"
        foreign.unlink()
        foreign.symlink_to("/usr/bin/true")
        code, out = run(["remove", "nook-toolbox"])
        self.assertEqual(code, 0)
        self.assertIn("kept", out)
        self.assertTrue(foreign.is_symlink())

    def test_update_skips_products_that_are_not_installed(self):
        code, out = run(["update"])
        self.assertEqual(code, 0)
        self.assertIn("nothing is installed", out)


class GlobalFlagTests(Sandbox):
    def test_flags_after_the_command(self):
        code, out = run(["install", "nook-toolbox", "--dry-run", "--json"])
        self.assertEqual(code, 0)
        self.assertIn("would link", out)

    def test_custom_catalog(self):
        catalog = self.tmp / "mini.json"
        catalog.write_text(json.dumps({
            "schema": 1,
            "products": {
                "tool": {
                    "name": "Tool", "version": "0.1", "license": "MIT",
                    "install": {
                        "type": "links",
                        "items": [{"source": "edots/tool-manager/utimer", "target": "~/.local/bin/utimer"}],
                    },
                }
            },
        }), encoding="utf-8")
        code, out = run(["list", "--json", "--catalog", str(catalog)])
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)[0]["id"], "tool")


class RequirementsTests(Sandbox):
    def test_status_and_checks(self):
        catalog = pkgman.load_catalog(REPO / "edots" / "products.json")
        state = {"schema": 1, "products": {}}
        row = pkgman.product_status(catalog["products"]["nook-toolbox"], state)
        self.assertFalse(row["installed"])
        self.assertEqual(len(row["checks"]), 2)
        self.assertTrue(all(not check["ok"] for check in row["checks"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
