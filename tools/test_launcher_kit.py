#!/usr/bin/env python3
"""Tests for desktop application discovery in the Quickshell launcher."""

import importlib.util
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
HELPER = REPO / "quickshell" / "bar" / "scripts" / "launcher-kit.py"

spec = importlib.util.spec_from_file_location("launcher_kit", HELPER)
launcher_kit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(launcher_kit)


class LauncherKitTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="edots-launcher-")
        self.root = Path(self.tmp.name)
        self.home = self.root / "home"
        self.home.mkdir()

    def tearDown(self):
        self.tmp.cleanup()

    def test_nixos_profiles_are_searched_without_xdg_data_dirs(self):
        old_env = os.environ.copy()
        try:
            os.environ.clear()
            os.environ.update({"HOME": str(self.home), "USER": "testuser"})
            directories = launcher_kit.application_search_dirs()
        finally:
            os.environ.clear()
            os.environ.update(old_env)

        for share_dir in (
            Path("/run/current-system/sw/share"),
            self.home / ".nix-profile/share",
            self.home / ".local/state/nix/profiles/profile/share",
            Path("/etc/profiles/per-user/testuser/share"),
        ):
            self.assertIn(share_dir / "applications", directories)

    def test_apps_command_indexes_user_desktop_entries(self):
        system_share = self.root / "system" / "share"
        user_share = self.root / "user" / "share"
        for share_dir, app_name in ((system_share, "System app"), (user_share, "User app")):
            applications = share_dir / "applications"
            applications.mkdir(parents=True)
            (applications / "sample.desktop").write_text(
                "[Desktop Entry]\n"
                "Type=Application\n"
                f"Name={app_name}\n"
                "Exec=sample-app\n",
                encoding="utf-8",
            )

        env = os.environ.copy()
        env.update(
            {
                "HOME": str(self.home),
                "USER": "testuser",
                "XDG_DATA_HOME": str(user_share),
                "XDG_DATA_DIRS": str(system_share),
            }
        )
        result = subprocess.run(
            ["python3", str(HELPER), "apps"],
            env=env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )

        self.assertEqual(result.returncode, 0, result.stdout)
        apps = json.loads(result.stdout)
        self.assertEqual(len(apps), 1)
        self.assertEqual(apps[0]["name"], "User app")
        self.assertEqual(apps[0]["exec"], "sample-app")


if __name__ == "__main__":
    unittest.main()
