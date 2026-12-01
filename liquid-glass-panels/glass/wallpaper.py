#!/usr/bin/env python3
"""Print the desktop wallpaper image for a Plasma containment as JSON.

Usage: wallpaper.py [containment-id]
Output: {"image": "file:///..."}  (empty string if it can't be resolved)
"""

import json
import os
import re
import sys
from pathlib import Path
from urllib.parse import unquote

CONFIG = Path.home() / ".config" / "plasma-org.kde.plasma.desktop-appletsrc"
SECTION = re.compile(r"\[Containments\]\[(\d+)\]\[Wallpaper\]\[org\.kde\.image\]\[General\]")
IMAGE_EXTS = (".jpg", ".jpeg", ".png", ".webp", ".avif", ".jxl", ".bmp")


def wallpaper_entries():
    entries = {}
    section = None
    with CONFIG.open(encoding="utf-8", errors="replace") as fh:
        for line in fh:
            line = line.strip()
            if line.startswith("["):
                m = SECTION.fullmatch(line)
                section = m.group(1) if m else None
            elif section and line.startswith("Image="):
                entries[section] = line[len("Image="):]
    return entries


def resolve(raw):
    path = unquote(raw[len("file://"):] if raw.startswith("file://") else raw)
    # Wallpaper packages are directories; take the largest bundled image.
    if os.path.isdir(path):
        images = Path(path) / "contents" / "images"
        if not images.is_dir():
            return None
        candidates = [p for p in images.iterdir() if p.suffix.lower() in IMAGE_EXTS]
        if not candidates:
            return None
        return max(candidates, key=lambda p: p.stat().st_size)
    return Path(path) if os.path.isfile(path) else None


def main():
    wanted = sys.argv[1] if len(sys.argv) > 1 else None
    try:
        entries = wallpaper_entries()
    except OSError:
        entries = {}
    raw = entries.get(wanted) or next(iter(entries.values()), None)
    path = resolve(raw) if raw else None
    print(json.dumps({"image": path.as_uri() if path else ""}))


main()
