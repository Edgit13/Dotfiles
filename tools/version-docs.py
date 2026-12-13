#!/usr/bin/env python3
"""Add a content hash to local asset URLs in a staged copy of the docs site.

The docs are plain static files with no build step, so `style.css` and
`app.js` keep the same URL when their contents change. Browsers and
Cloudflare then serve the old file for a week next to fresh HTML.

`tools/deploy-docs.sh` runs this script on a temporary copy of `docs/` and
rsyncs the result. Every local `href`/`src` that points to a known asset gets
`?v=<first 8 hex chars of sha256>`, so changing an asset changes its URL and
bypasses both caches. The working tree stays untouched.

Usage:
    tools/version-docs.py <staged-docs-dir>
"""

from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit, urlunsplit

# Only files whose URL is safe to decorate. HTML is deliberately absent:
# navigation links should stay stable, and rewriting one page must not change
# the URL of another.
ASSET_SUFFIXES = {
    ".css", ".js", ".mjs",
    ".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp", ".avif", ".ico",
    ".woff", ".woff2", ".ttf", ".otf",
    ".mp4", ".webm", ".ogg", ".mp3", ".wav",
    ".pdf", ".zip",
}

LINK = re.compile(
    r'(?P<pre>\b(?:href|src)\s*=\s*["\'])(?P<url>[^"\']+)(?P<post>["\'])',
    re.IGNORECASE,
)


def _is_local(url: str) -> bool:
    if not url or url.startswith(("#", "//")):
        return False
    parts = urlsplit(url)
    return not parts.scheme and not parts.netloc


def _digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()[:8]


def _rewrite(html: Path, root: Path) -> bool:
    text = html.read_text(encoding="utf-8")
    changed = False

    def replace(match: re.Match[str]) -> str:
        nonlocal changed
        url = match.group("url")
        if not _is_local(url):
            return match.group(0)

        parts = urlsplit(url)
        if not parts.path or Path(parts.path).suffix.lower() not in ASSET_SUFFIXES:
            return match.group(0)

        target = (html.parent / parts.path).resolve()
        try:
            target.relative_to(root.resolve())
        except ValueError:
            return match.group(0)
        if not target.is_file():
            return match.group(0)

        query = [part for part in parts.query.split("&") if part and not part.startswith("v=")]
        query.append("v=" + _digest(target))
        new_url = urlunsplit((parts.scheme, parts.netloc, parts.path,
                              "&".join(query), parts.fragment))
        if new_url == url:
            return match.group(0)

        changed = True
        return f"{match.group('pre')}{new_url}{match.group('post')}"

    new_text = LINK.sub(replace, text)
    if changed:
        html.write_text(new_text, encoding="utf-8")
    return changed


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("usage: version-docs.py <staged-docs-dir>", file=sys.stderr)
        return 2

    root = Path(argv[1])
    if not root.is_dir():
        print(f"version-docs: not a directory: {root}", file=sys.stderr)
        return 2

    updated = [html for html in sorted(root.rglob("*.html")) if _rewrite(html, root)]
    print(f"version-docs: {len(updated)} HTML file(s) updated")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
