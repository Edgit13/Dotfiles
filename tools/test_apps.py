#!/usr/bin/env python3
"""Tests for edots/bin/apps.py — default applications.

Every test runs inside a temporary XDG tree. Nothing reads the real home
directory, and xdg-mime is disabled so the host MIME database is untouched.
"""

import contextlib
import importlib.util
import io
import json
import os
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MODULE = REPO / "edots" / "bin" / "apps.py"

spec = importlib.util.spec_from_file_location("edots_apps", MODULE)
apps = importlib.util.module_from_spec(spec)
spec.loader.exec_module(apps)


DESKTOP = {
    "fake-browser.desktop": """[Desktop Entry]
Type=Application
Name=Fake Web
Exec=/bin/true %u
Icon=fake-web
Categories=Network;WebBrowser;
MimeType=x-scheme-handler/http;text/html;
""",
    "fake-editor.desktop": """[Desktop Entry]
Type=Application
Name=Fake Editor
Exec=/bin/true %F
Icon=fake-edit
Categories=Utility;TextEditor;
MimeType=text/plain;
""",
    "fake-files.desktop": """[Desktop Entry]
Type=Application
Name=Fake Files
Exec=/bin/true %U
Icon=fake-files
Categories=System;FileManager;
MimeType=inode/directory;
""",
    "hidden.desktop": """[Desktop Entry]
Type=Application
Name=Hidden
Exec=/bin/true
NoDisplay=true
""",
    "terminal.desktop": """[Desktop Entry]
Type=Application
Name=Fake Terminal
Exec=/bin/true
Icon=fake-term
Categories=System;TerminalEmulator;
""",
}


def run(args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        code = apps.main(args)
    return code, out.getvalue()


class Sandbox(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="apps-"))
        self.config = self.tmp / "config"
        self.cache = self.tmp / "cache"
        self.data = self.tmp / "data"
        self.sysdata = self.tmp / "sysdata"
        for path in (self.config, self.cache, self.data, self.sysdata):
            path.mkdir(parents=True)
        entries = self.data / "applications"
        entries.mkdir()
        for name, text in DESKTOP.items():
            (entries / name).write_text(text, encoding="utf-8")

        self.env = {
            "XDG_CONFIG_HOME": str(self.config),
            "XDG_CACHE_HOME": str(self.cache),
            "XDG_DATA_HOME": str(self.data),
            "XDG_DATA_DIRS": str(self.sysdata),
            "EDOTS_CONFIG_HOME": str(self.config / "quickshell" / "config"),
            "EDOTS_APPS_NO_XDG": "1",
        }
        self._saved = {key: os.environ.get(key) for key in self.env}
        os.environ.update(self.env)

    def tearDown(self):
        for key, value in self._saved.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    @property
    def apps_json(self):
        return apps.apps_path()

    @property
    def general_json(self):
        return apps.general_path()


class ScanTests(Sandbox):
    def test_scan_reads_entries_and_skips_hidden(self):
        index = apps.load_index(refresh=True)
        ids = {entry["id"] for entry in index["apps"]}
        self.assertIn("fake-browser.desktop", ids)
        self.assertIn("fake-files.desktop", ids)
        self.assertIn("edots-files.desktop", ids)
        self.assertNotIn("hidden.desktop", ids)

    def test_index_is_reused_until_a_directory_changes(self):
        first = apps.load_index(refresh=True)
        second = apps.load_index()
        self.assertEqual(first["generated"], second["generated"])
        (self.data / "applications" / "late.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=Late\nExec=/bin/true\n",
            encoding="utf-8")
        third = apps.load_index()
        self.assertIn("late.desktop", {e["id"] for e in third["apps"]})

    def test_detection_prefers_categories(self):
        index = apps.load_index(refresh=True)
        browser = apps.detect_role(index["apps"], "browser")
        editor = apps.detect_role(index["apps"], "editor")
        files = apps.detect_role(index["apps"], "fileManager")
        self.assertEqual(browser["id"], "fake-browser.desktop")
        self.assertEqual(editor["id"], "fake-editor.desktop")
        self.assertEqual(files["id"], "edots-files.desktop")

    def test_without_edots_files_detection_uses_the_installed_manager(self):
        original = apps.FILES_APP_READY
        apps.FILES_APP_READY = False
        try:
            index = apps.load_index(refresh=True)
            files = apps.detect_role(index["apps"], "fileManager")
        finally:
            apps.FILES_APP_READY = original
            apps.load_index(refresh=True)
        self.assertEqual(files["id"], "fake-files.desktop")


class ConfigTests(Sandbox):
    def test_set_writes_apps_json_and_legacy(self):
        code, _ = run(["set", "browser", "fake-browser.desktop", "--quiet"])
        self.assertEqual(code, 0)
        data = json.loads(self.apps_json.read_text(encoding="utf-8"))
        self.assertEqual(data["browser"]["desktop"], "fake-browser.desktop")
        self.assertEqual(data["browser"]["name"], "Fake Web")
        general = json.loads(self.general_json.read_text(encoding="utf-8"))
        self.assertEqual(general["browser"], "true")

    def test_unset_removes_the_choice(self):
        run(["set", "editor", "fake-editor.desktop", "--quiet"])
        code, _ = run(["unset", "editor", "--quiet"])
        self.assertEqual(code, 0)
        data = json.loads(self.apps_json.read_text(encoding="utf-8"))
        self.assertNotIn("editor", data)

    def test_custom_command_is_stored(self):
        code, _ = run(["set", "editor", "sh -lc 'nvim %F'", "--quiet"])
        self.assertEqual(code, 0)
        data = json.loads(self.apps_json.read_text(encoding="utf-8"))
        self.assertTrue(data["editor"]["custom"])
        self.assertEqual(data["editor"]["binary"], "nvim")

    def test_status_reports_configured_and_auto(self):
        run(["set", "browser", "fake-browser.desktop", "--quiet"])
        code, text = run(["status", "--json"])
        self.assertEqual(code, 0)
        rows = {row["role"]: row for row in json.loads(text)["apps"]}
        self.assertEqual(rows["browser"]["source"], "configured")
        self.assertEqual(rows["editor"]["source"], "auto")
        self.assertEqual(rows["editor"]["entry"]["desktop"], "fake-editor.desktop")


class ApplyTests(Sandbox):
    def test_apply_writes_environment_fish_and_files_entry(self):
        run(["set", "browser", "fake-browser.desktop", "--quiet"])
        env_file = self.config / "environment.d" / "10-edots-apps.conf"
        fish_file = self.cache / "edots" / "apps.fish"
        desktop_file = self.data / "applications" / "edots-files.desktop"
        self.assertIn("BROWSER=true", env_file.read_text(encoding="utf-8"))
        self.assertIn("set -gx BROWSER 'true'", fish_file.read_text(encoding="utf-8"))
        self.assertTrue(desktop_file.exists())
        desktop = desktop_file.read_text(encoding="utf-8")
        self.assertIn("Exec=edots files %U", desktop)
        self.assertIn("MimeType=inode/directory;", desktop)

    def test_dry_run_writes_nothing(self):
        run(["set", "browser", "fake-browser.desktop", "--quiet"])
        (self.config / "environment.d" / "10-edots-apps.conf").unlink()
        run(["apply", "--dry-run", "--quiet"])
        self.assertFalse((self.config / "environment.d" / "10-edots-apps.conf").exists())

    def test_apply_is_idempotent(self):
        run(["set", "browser", "fake-browser.desktop", "--quiet"])
        code, text = run(["apply", "--json", "--quiet"])
        self.assertEqual(code, 0)
        report = json.loads(text)
        self.assertEqual(report["changed"], [])


class LauncherTests(Sandbox):
    def test_open_falls_back_to_mime_default_when_edots_files_is_missing(self):
        (self.config / "mimeapps.list").write_text(
            "[Default Applications]\ninode/directory=fake-files.desktop\n",
            encoding="utf-8",
        )
        original_ready = apps.FILES_APP_READY
        original_binary = apps.files_binary_path
        original_run = apps._run
        apps.files_binary_path = lambda: None
        apps._run = lambda argv, workdir="": 4242
        try:
            code, out = run(["open", str(self.tmp), "--json"])
        finally:
            apps.files_binary_path = original_binary
            apps.FILES_APP_READY = original_ready
            apps._run = original_run
        self.assertEqual(code, 0, out)
        data = json.loads(out)
        self.assertEqual(data.get("fallback"), "mimeapps")
        self.assertEqual(data["entry"]["desktop"], "fake-files.desktop")

    def test_files_opens_the_edots_window(self):
        calls = []
        original = apps.launch_files_app
        apps.launch_files_app = lambda target=None: (calls.append(target), 4242)[1]
        try:
            code, out = run(["files", "/tmp", "--json"])
        finally:
            apps.launch_files_app = original
        self.assertEqual(code, 0)
        self.assertEqual(calls, ["/tmp"])
        self.assertEqual(json.loads(out)["app"], "edots-files")
        self.assertEqual(json.loads(out)["pid"], 4242)

    def test_files_defaults_to_the_home_directory(self):
        calls = []
        original = apps.launch_files_app
        apps.launch_files_app = lambda target=None: (calls.append(target), 7)[1]
        try:
            code, _ = run(["files"])
        finally:
            apps.launch_files_app = original
        self.assertEqual(code, 0)
        self.assertEqual(calls, [str(Path.home())])


class ExecTests(unittest.TestCase):
    def test_field_codes_are_expanded(self):
        entry = {"exec": "app %i --name %c %F", "name": "App",
                 "icon": "app-icon", "desktop": "", "workdir": ""}
        argv = apps.expand_exec(entry, "/tmp/file.txt")
        self.assertEqual(argv, ["app", "--icon", "app-icon", "--name", "App",
                                "/tmp/file.txt"])

    def test_url_is_passed_for_uri_codes(self):
        entry = {"exec": "browser %U", "name": "B", "icon": "", "desktop": "",
                 "workdir": ""}
        argv = apps.expand_exec(entry, "https://example.com", as_url=True)
        self.assertEqual(argv, ["browser", "https://example.com"])

    def test_target_is_appended_when_exec_has_no_placeholder(self):
        entry = {"exec": "editor", "name": "E", "icon": "", "desktop": "",
                 "workdir": ""}
        self.assertEqual(apps.expand_exec(entry, "/tmp/a.txt"), ["editor", "/tmp/a.txt"])

    def test_files_target_accepts_paths_and_file_uris(self):
        self.assertEqual(apps._files_target("/tmp/a b"), "/tmp/a b")
        self.assertEqual(apps._files_target("file:///tmp/a%20b"), "/tmp/a b")
        self.assertEqual(apps._files_target("file:/tmp/a%20b"), "/tmp/a b")
        self.assertEqual(apps._files_target(""), "")
        self.assertEqual(apps._files_target(None), "")

    def test_role_for_mime(self):
        self.assertEqual(apps.role_for_mime("inode/directory"), "fileManager")
        self.assertEqual(apps.role_for_mime("image/png"), "imageViewer")
        self.assertEqual(apps.role_for_mime("application/pdf"), "pdfViewer")
        self.assertEqual(apps.role_for_mime("video/mp4"), "videoPlayer")
        self.assertEqual(apps.role_for_mime("text/plain"), "editor")
        self.assertIsNone(apps.role_for_mime("application/octet-stream"))


if __name__ == "__main__":
    unittest.main()
