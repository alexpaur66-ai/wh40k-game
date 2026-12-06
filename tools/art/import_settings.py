#!/usr/bin/env python3
"""Keeps the painted art small in the build and smooth when shrunk.

Godot's default import stores every texture losslessly, which would make each painting
several megabytes inside the game. For every image under assets/art/ this sets lossy
WebP (quality 0.92) and mipmaps, then the next `godot --headless --path . --import`
re-imports what changed. Run it after adding paintings and importing once:

    python3 tools/art/import_painted.py && godot --headless --path . --import
    python3 tools/art/import_settings.py && godot --headless --path . --import
"""
import glob
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WANT = {
    "compress/mode": "1",
    "compress/lossy_quality": "0.92",
    "mipmaps/generate": "true",
}

changed = 0
for path in glob.glob(os.path.join(ROOT, "assets", "art", "**", "*.import"), recursive=True):
    text = open(path).read()
    new = text
    for key, value in WANT.items():
        new = re.sub(r"^%s=.*$" % re.escape(key), "%s=%s" % (key, value), new, flags=re.M)
    if new != text:
        open(path, "w").write(new)
        changed += 1
print("%d import settings changed" % changed)
