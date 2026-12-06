#!/usr/bin/env python3
"""Print the desktop wallpaper image for a Plasma containment as JSON.

Usage: wallpaper.py [containment-id | screen:N]
  screen:N picks the desktop containment shown on screen N.
Output: {"image": "file:///...", "color": ""}
  For a plain colour wallpaper, image is empty and color is "#rrggbb".
  Both are empty if the wallpaper can't be resolved.
"""

import json
import os
import re
import sys
from pathlib import Path
from urllib.parse import unquote

CONFIG = Path.home() / ".config" / "plasma-org.kde.plasma.desktop-appletsrc"
SECTION = re.compile(r"\[Containments\]\[(\d+)\]\[Wallpaper\]\[(org\.kde\.(?:image|color))\]\[General\]")
CONTAINMENT = re.compile(r"\[Containments\]\[(\d+)\]")
IMAGE_EXTS = (".jpg", ".jpeg", ".png", ".webp", ".avif", ".jxl", ".bmp")


def read_config():
    """Return {containment: {key: value}} for the keys that matter here.

    Keys: "screen" (lastScreen), "plugin" (wallpaperplugin), "image" and
    "color". A containment keeps the settings of every wallpaper plugin it
    has ever used, so "plugin" says which one is actually showing.
    """
    info = {}
    current = key_map = None
    with CONFIG.open(encoding="utf-8", errors="replace") as fh:
        for line in fh:
            line = line.strip()
            if line.startswith("["):
                current = key_map = None
                m = SECTION.fullmatch(line)
                if m:
                    current = m.group(1)
                    key_map = {"Image": "image"} if m.group(2) == "org.kde.image" else {"Color": "color"}
                    continue
                m = CONTAINMENT.fullmatch(line)
                if m:
                    current = m.group(1)
                    key_map = {"lastScreen": "screen", "wallpaperplugin": "plugin"}
            elif current and "=" in line:
                key, _, value = line.partition("=")
                if key in key_map:
                    info.setdefault(current, {})[key_map[key]] = value
    return info


def parse_color(raw):
    """Plasma writes colours as "r,g,b[,a]" or "#rrggbb"."""
    raw = (raw or "").strip()
    if re.fullmatch(r"#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?", raw):
        return raw[:7].lower()
    parts = raw.split(",")
    if len(parts) in (3, 4) and all(p.strip().isdigit() for p in parts):
        r, g, b = (min(255, int(p)) for p in parts[:3])
        return f"#{r:02x}{g:02x}{b:02x}"
    # org.kde.color's default when no colour has been picked.
    return "#000000"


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
        info = read_config()
    except OSError:
        info = {}
    if wanted and wanted.startswith("screen:"):
        screen = wanted[len("screen:"):]
        # Panels share the screen number, so only consider containments that
        # have wallpaper settings, i.e. desktops.
        wanted = next((c for c, v in info.items()
                       if v.get("screen") == screen and ("image" in v or "color" in v)), None)
    if wanted not in info:
        wanted = next((c for c, v in info.items() if "image" in v), None)
    entry = info.get(wanted, {})

    image = color = ""
    if entry.get("plugin") == "org.kde.color":
        color = parse_color(entry.get("color"))
    elif entry.get("image"):
        path = resolve(entry["image"])
        image = path.as_uri() if path else ""
    print(json.dumps({"image": image, "color": color}))


main()
