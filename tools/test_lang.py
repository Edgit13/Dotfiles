#!/usr/bin/env python3
"""Tests for the shell translations in quickshell/bar/settings/Lang.qml.

The English dictionary is the fallback for every other language, including the
partial Pl/De/Es packs. A key used by `Lang.t("…")` or `Lang.tn("…")` must
exist in English and Ukrainian, otherwise the UI falls back to printing the raw
key. Schema option labels/descriptions live in Schema.qml instead, so their
`f.*` / `o.*` keys are intentionally absent from the English block.
"""

import re
import sys
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
LANG = REPO / "quickshell/bar/settings/Lang.qml"
BAR = REPO / "quickshell/bar"


def parse_blocks():
    """Return the string-key occurrence maps for the uk and en blocks."""
    blocks = {"uk": {}, "en": {}}
    current = None
    for line in LANG.read_text(encoding="utf-8").splitlines():
        opener = re.match(r"\s{8}(uk|en):\s*\{\s*$", line)
        if opener and current is None:
            current = opener.group(1)
            continue
        if current and re.match(r"^\s{8}\},?\s*$", line):
            current = None
            continue
        if current:
            for key in re.findall(r'"([^"]+)"\s*:\s*"', line):
                blocks[current][key] = blocks[current].get(key, 0) + 1
    return blocks


def used_literal_keys():
    keys = []
    pattern = re.compile(r'Lang\.(?:t|tn)\(\s*"([^"]+)"')
    for path in sorted(list(BAR.rglob("*.qml")) + list(BAR.rglob("*.js"))):
        rel = path.relative_to(REPO)
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for key in pattern.findall(line):
                # Dynamic prefix concatenation, e.g. Lang.t("ui.layout." + name)
                if key.endswith("."):
                    continue
                keys.append((key, rel, lineno))
    return keys


class LangTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.blocks = parse_blocks()
        cls.extra = {}
        for name in ("LangPl.qml", "LangDe.qml", "LangEs.qml"):
            path = BAR / "settings" / name
            cls.extra[name] = set(re.findall(r'"([^"]+)"\s*:\s*"', path.read_text(encoding="utf-8")))

    def test_blocks_found(self):
        self.assertGreater(len(self.blocks["uk"]), 500)
        self.assertGreater(len(self.blocks["en"]), 500)

    def test_no_duplicate_keys(self):
        for lang in ("uk", "en"):
            duplicates = sorted(k for k, n in self.blocks[lang].items() if n > 1)
            self.assertEqual(duplicates, [], f"duplicate keys in {lang}")

    def test_used_keys_exist_in_uk_and_en(self):
        missing = []
        for key, rel, lineno in used_literal_keys():
            for lang in ("uk", "en"):
                if key not in self.blocks[lang]:
                    missing.append(f"{rel}:{lineno}: {key!r} missing in {lang}")
        self.assertEqual(missing, [], "\n".join(missing))

    def test_extra_languages_use_known_keys(self):
        known = set(self.blocks["uk"]) | set(self.blocks["en"])
        problems = []
        for name, keys in self.extra.items():
            for key in sorted(keys - known):
                problems.append(f"{name}: {key!r} is not in uk or en")
        self.assertEqual(problems, [], "\n".join(problems))


if __name__ == "__main__":
    unittest.main(verbosity=0)
