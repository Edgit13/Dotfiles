#!/usr/bin/env python3
"""Tests for tools/version-docs.py — cache-busting for the static site."""

import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tools" / "version-docs.py"

spec = importlib.util.spec_from_file_location("version_docs", SCRIPT)
version_docs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(version_docs)


class VersionDocsTests(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(dir="/tmp/opencode", prefix="version-docs-"))
        (self.tmp / "assets").mkdir()
        (self.tmp / "products").mkdir()
        (self.tmp / "assets" / "style.css").write_text("body{}\n", encoding="utf-8")
        (self.tmp / "assets" / "app.js").write_text("run()\n", encoding="utf-8")
        (self.tmp / "install.html").write_text("<p>install</p>\n", encoding="utf-8")
        (self.tmp / "index.html").write_text(
            '<link rel="stylesheet" href="assets/style.css">\n'
            '<script src="assets/app.js?v=old"></script>\n'
            '<a href="install.html">install</a>\n'
            '<a href="https://example.com/x.css">external</a>\n'
            '<img src="assets/missing.png">\n',
            encoding="utf-8",
        )
        (self.tmp / "products" / "page.html").write_text(
            '<link rel="stylesheet" href="../assets/style.css">\n',
            encoding="utf-8",
        )

    def tearDown(self):
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def digest(self, name):
        return hashlib.sha256((self.tmp / "assets" / name).read_bytes()).hexdigest()[:8]

    def test_local_assets_get_a_content_hash(self):
        self.assertEqual(version_docs.main(["version-docs", str(self.tmp)]), 0)
        index = (self.tmp / "index.html").read_text(encoding="utf-8")
        self.assertIn(f"assets/style.css?v={self.digest('style.css')}", index)
        self.assertIn(f"assets/app.js?v={self.digest('app.js')}", index)
        self.assertNotIn("v=old", index)

    def test_pages_external_and_missing_files_are_untouched(self):
        version_docs.main(["version-docs", str(self.tmp)])
        index = (self.tmp / "index.html").read_text(encoding="utf-8")
        self.assertIn('href="install.html"', index)
        self.assertIn('href="https://example.com/x.css"', index)
        self.assertIn('src="assets/missing.png"', index)
        self.assertEqual((self.tmp / "install.html").read_text(encoding="utf-8"),
                         "<p>install</p>\n")

    def test_relative_asset_from_a_subdirectory(self):
        version_docs.main(["version-docs", str(self.tmp)])
        page = (self.tmp / "products" / "page.html").read_text(encoding="utf-8")
        self.assertIn(f'../assets/style.css?v={self.digest("style.css")}', page)

    def test_running_twice_is_idempotent(self):
        version_docs.main(["version-docs", str(self.tmp)])
        first = (self.tmp / "index.html").read_text(encoding="utf-8")
        version_docs.main(["version-docs", str(self.tmp)])
        second = (self.tmp / "index.html").read_text(encoding="utf-8")
        self.assertEqual(first, second)


if __name__ == "__main__":
    unittest.main()
