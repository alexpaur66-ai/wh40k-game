#!/usr/bin/env python3
"""Brings effects from PVFX Foundry into assets/fx, in the same form as the pixelfx bake (decision 0018),
so FxSheet and FxRecipes play them like any other sheet (decision 0027).

PVFX Foundry (Pixel VFX Studio, itch.io) is a pack of 353 pixel effects rendered with the pixelfx toolkit. Its
sprite sheets and manifests are dedicated to the public domain (CC0 1.0, LICENSE.txt in the pack); the pixelfx
toolkit it was drawn with is MIT (credited in assets/fx/NOTICE.md). Saša downloaded the pack into the project
files, as the cloud cannot reach itch.io.

For each effect listed in tools/fx/pvfx.json (not in sets/, which is pixelfx's) this reads, straight from the pack's zip, its "strict" grid
sheet (crisp pixels) as the colour sheet and takes the "lit" tier's glow (lit minus strict) as the additive light
sheet at half size, each pixel the brightest of the four it covers, as export_sheets.mjs does. It writes
assets/fx/<name>.png, <name>_light.png and <name>.json. A set entry:

    {"name": "pv_resurrect", "id": "holy/resurrect", "variant": "", "scale": 2.0, "smooth": false}

    python3 tools/fx/import_pvfx.py                    # zip from /mnt/project-files
    python3 tools/fx/import_pvfx.py --zip DIR/pvfx-foundry-thirteen-spritesheets.zip
Then run `godot --headless --path . --import`.
"""
import argparse
import io
import json
import os
import sys
import zipfile

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SET = os.path.join(ROOT, "tools", "fx", "pvfx.json")
OUT = os.path.join(ROOT, "assets", "fx")
DEFAULT_ZIP = "/mnt/project-files/pvfx-foundry-thirteen-spritesheets.zip"
SOURCE = "PVFX Foundry 1.2 %s, CC0 1.0 (Pixel VFX Studio; drawn with pixelfx, MIT)"


def read(z, path):
    return z.read(path)


def sheet_and_manifest(z, base, tier):
    m = json.loads(read(z, "%s/%s/grid/manifest.json" % (base, tier)))
    im = Image.open(io.BytesIO(read(z, "%s/%s/grid/sprite-sheet.png" % (base, tier)))).convert("RGBA")
    return im, m


def bake(z, e):
    base = "effects/" + e["id"]
    if e.get("variant"):
        base += "/variants/" + e["variant"]
    strict, m = sheet_and_manifest(z, base, "strict")
    lit, _ = sheet_and_manifest(z, base, "lit")
    fw, fh = m["source_size"]
    frames = m["frames"]
    cols = strict.width // fw
    # Repack into a plain grid of whole frames (the pack's grid already is one; this checks it).
    n = len(frames)
    rows = (n + cols - 1) // cols
    col_img = Image.new("RGBA", (cols * fw, rows * fh))
    lit_img = Image.new("RGBA", (cols * fw, rows * fh))
    ms = []
    for i, f in enumerate(frames):
        s = f["sheet"]
        if s["width"] != fw or s["height"] != fh:
            sys.exit("%s: frame %d is trimmed; only untrimmed grid sheets are supported" % (e["id"], i))
        box = (s["x"], s["y"], s["x"] + fw, s["y"] + fh)
        dst = ((i % cols) * fw, (i // cols) * fh)
        col_img.paste(strict.crop(box), dst)
        lit_img.paste(lit.crop(box), dst)
        d = f["duration"]
        ms.append(float(d["numerator_ms"]) / float(d.get("denominator", 1)))
    a = np.asarray(col_img).astype(np.float32) / 255.0
    b = np.asarray(lit_img).astype(np.float32) / 255.0
    # The glow the lit tier adds over the crisp pixels, premultiplied.
    glow = np.clip(b[..., :3] * b[..., 3:] - a[..., :3] * a[..., 3:], 0.0, 1.0)
    has_light = float(glow.max()) > 0.08
    name = e["name"]
    col_img.save(os.path.join(OUT, name + ".png"), optimize=True)
    div = int(e.get("light_div", 2))
    if has_light:
        h, w = glow.shape[:2]
        lw, lh = (w + div - 1) // div, (h + div - 1) // div
        pad = np.zeros((lh * div, lw * div, 3), np.float32)
        pad[:h, :w] = glow
        small = pad.reshape(lh, div, lw, div, 3).max(axis=(1, 3))
        # The light sheet is made per frame at the smaller size: frames stay aligned when fw/fh divide by div.
        lum = small.max(-1, keepdims=True)
        light = np.concatenate([small / np.maximum(lum, 1e-4), lum], -1)
        Image.fromarray(np.clip(light * 255 + 0.5, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + "_light.png"), optimize=True)
        if fw % div or fh % div:
            print("  note: %s frame size %dx%d does not divide by %d; light frames may drift by a pixel" % (name, fw, fh, div))
    fps = 1000.0 / (sum(ms) / len(ms))
    info = {
        "name": name, "set": "pvfx", "id": e["id"] + ("/" + e["variant"] if e.get("variant") else ""),
        "fps": round(fps, 3), "loop": m.get("loop_mode", "none") != "none", "frames": n, "columns": cols,
        "size": [fw, fh], "pivot": m["pivot"], "light": has_light, "light_div": div, "smooth": bool(e.get("smooth", False)),
        "scale": float(e.get("scale", 2.0)), "duration": round(sum(ms) / 1000.0, 3), "peak": 0, "act": None,
        "source": SOURCE % (e["id"] + ("/" + e["variant"] if e.get("variant") else "")),
    }
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(info, f, indent=1)
    return info


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--zip", default=DEFAULT_ZIP)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    if not os.path.exists(a.zip):
        sys.exit("PVFX Foundry zip not found: %s" % a.zip)
    entries = json.load(open(SET))["effects"]
    only = set(x for x in a.only.split(",") if x)
    with zipfile.ZipFile(a.zip) as z:
        lic = z.read("LICENSE.txt").decode("utf-8", "replace")
        if "CC0 1.0 Universal" not in lic:
            sys.exit("the pack's LICENSE.txt no longer says CC0 1.0: check it before importing")
        for e in entries:
            if only and e["name"] not in only:
                continue
            inf = bake(z, e)
            print("%-20s %-30s %3d frames %dx%d%s" % (inf["name"], inf["id"], inf["frames"], inf["size"][0], inf["size"][1], " +light" if inf["light"] else ""))


if __name__ == "__main__":
    main()
