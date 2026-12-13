#!/usr/bin/env python3
"""Tests for the Edots Files backend.

Pure listing helpers are tested in-process; the JSON-lines protocol is tested
by starting the real script and talking to it like the QML window does.
"""

import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MODULE = REPO / "quickshell" / "files" / "scripts" / "filesd.py"

spec = importlib.util.spec_from_file_location("edots_filesd", MODULE)
filesd = importlib.util.module_from_spec(spec)
spec.loader.exec_module(filesd)


def make_tree(root: Path) -> None:
    (root / "alpha").mkdir()
    (root / "beta").mkdir()
    (root / "alpha.txt").write_text("a", encoding="utf-8")
    (root / "zulu.bin").write_bytes(b"12345")
    (root / ".hidden").write_text("h", encoding="utf-8")
    os.symlink(root / "alpha", root / "link-dir")
    os.symlink(root / "missing", root / "broken-link")


class ListingTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        make_tree(self.root)
        self.entries = {e.name: e for e in os.scandir(self.root)}

    def tearDown(self):
        self.tmp.cleanup()

    def test_entry_info_marks_directories_and_links(self):
        folder = filesd.entry_info(self.entries["alpha"])
        self.assertTrue(folder["isDir"])
        self.assertEqual(folder["kind"], "dir")
        self.assertFalse(folder["hidden"])

        link = filesd.entry_info(self.entries["link-dir"])
        self.assertTrue(link["isLink"])
        self.assertTrue(link["isDir"])
        self.assertEqual(link["kind"], "dir")

        broken = filesd.entry_info(self.entries["broken-link"])
        self.assertTrue(broken["isLink"])
        self.assertTrue(broken["broken"])
        self.assertFalse(broken["isDir"])

    def test_classify_common_extensions(self):
        self.assertEqual(filesd.classify("a.png", False, False), "image")
        self.assertEqual(filesd.classify("a.mkv", False, False), "video")
        self.assertEqual(filesd.classify("a.pdf", False, False), "pdf")
        self.assertEqual(filesd.classify("a.zip", False, False), "archive")
        self.assertEqual(filesd.classify("a.rs", False, False), "code")
        self.assertEqual(filesd.classify("a.txt", False, False), "text")
        self.assertEqual(filesd.classify("a.png", True, False), "dir")

    def test_build_listing_hides_dotfiles_and_sorts_dirs_first(self):
        result = filesd.build_listing(self.root, "", False, "", "name", False, True)
        names = [entry["name"] for entry in result["entries"]]
        self.assertNotIn(".hidden", names)
        self.assertEqual(names[:2], ["alpha", "beta"])
        self.assertEqual(result["total"], 6)
        self.assertEqual(result["shown"], 6)
        self.assertFalse(result["truncated"])

    def test_build_listing_query_and_size_sort(self):
        result = filesd.build_listing(self.root, "", False, "txt", "size", False, True)
        self.assertEqual([entry["name"] for entry in result["entries"]], ["alpha.txt"])

        result = filesd.build_listing(self.root, "", True, "", "size", True, True)
        names = [entry["name"] for entry in result["entries"]]
        self.assertIn(".hidden", names)
        # Directories still come first even when the value sort is reversed.
        self.assertEqual(names[:3], ["link-dir", "beta", "alpha"])
        self.assertGreater(names.index(".hidden"),
                           names.index("alpha"))

    def test_limit_reports_truncation(self):
        result = filesd.build_listing(self.root, "", False, "", "name", False, True,
                                      limit=3)
        self.assertEqual(result["shown"], 3)
        self.assertEqual(result["total"], 6)
        self.assertTrue(result["truncated"])

    def test_file_target_lists_parent_and_selects_file(self):
        directory, select, error = filesd.resolve_target(str(self.root / "zulu.bin"))
        self.assertEqual(error, "")
        self.assertEqual(directory, self.root)
        self.assertEqual(select, str(self.root / "zulu.bin"))

    def test_missing_target_is_an_error(self):
        directory, _select, error = filesd.resolve_target(str(self.root / "nope"))
        self.assertIsNone(directory)
        self.assertIn("Not a directory", error)


class ProtocolTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        make_tree(self.root)

    def tearDown(self):
        self.tmp.cleanup()

    def test_list_round_trip(self):
        proc = subprocess.Popen(
            [sys.executable, str(MODULE)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, text=True, bufsize=1,
        )
        try:
            assert proc.stdin is not None and proc.stdout is not None
            proc.stdin.write(json.dumps({
                "id": 7, "cmd": "list", "path": str(self.root),
                "showHidden": False, "sort": "name", "desc": False,
                "dirsFirst": True, "query": "",
            }) + "\n")
            proc.stdin.flush()

            events = []
            watchdog = threading.Timer(10, proc.kill)
            watchdog.start()
            try:
                for line in proc.stdout:
                    message = json.loads(line)
                    events.append(message)
                    if message.get("event") in {"done", "error", "cancelled"}:
                        break
            finally:
                watchdog.cancel()
            self.assertEqual(events[0]["event"], "start")
            self.assertEqual(events[0]["path"], str(self.root))
            self.assertTrue(events[0]["places"])
            batches = [e for e in events if e["event"] == "batch"]
            self.assertTrue(batches)
            names = {entry["name"] for batch in batches for entry in batch["entries"]}
            self.assertIn("alpha", names)
            self.assertNotIn(".hidden", names)
            self.assertEqual(events[-1]["event"], "done")
            self.assertEqual(events[-1]["shown"], 6)
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
            for stream in (proc.stdin, proc.stdout, proc.stderr):
                if stream is not None:
                    stream.close()

    def test_file_target_round_trip_selects_the_file(self):
        proc = subprocess.Popen(
            [sys.executable, str(MODULE)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, text=True, bufsize=1,
        )
        try:
            assert proc.stdin is not None and proc.stdout is not None
            proc.stdin.write(json.dumps({
                "id": 1, "cmd": "list", "path": str(self.root / "alpha.txt"),
            }) + "\n")
            proc.stdin.flush()
            start = json.loads(proc.stdout.readline())
            self.assertEqual(start["path"], str(self.root))
            self.assertEqual(start["select"], str(self.root / "alpha.txt"))
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
            for stream in (proc.stdin, proc.stdout, proc.stderr):
                if stream is not None:
                    stream.close()


if __name__ == "__main__":
    unittest.main()
