#!/usr/bin/env python3
"""Cuts battle figures out of Saša's unit and hero paintings, for the battlefield until the real
battle models (pose sheets BM-*, tools/art/import_figures.py) are painted (decision 0020).

A painting is a whole scene; the figures in front of it are what a battle model would show. This
takes the scene away with BiRefNet (rembg's birefnet-general, much better than isnet on these busy
paintings), keeps the figures, softens the edges where the painting's frame cut them off (so a
figure cut at the knees stands in ash instead of ending in a hard line), trims it, scales it and
writes, for each unit and hero in tools/art/painted.json:

  assets/art/cutouts/<id>.webp        the figure, 360 px tall (heroes 400), on a clear ground
  assets/art/cutouts/<id>_mask.webp   its silhouette in white: the rim light and the flash of a blow

(<id> is the unit id, or hero_<class> and hero_<class>_02 for a hero and its second painting) and
scripts/ui/cutout_table.gd, which says which way each figure faces and how many figures a squad
shows (tools/art/cutouts.json). The battlefield animates the cut-out in code: it bends into its
stride, winds up and lunges, reels from a blow and falls (scripts/ui/figure_rig.gd). A unit with a
real pose sheet (Art.figure) never uses its cut-out.

    python3 tools/art/cut_figures.py                     # every unit and hero painting
    python3 tools/art/cut_figures.py boyz hero_captain   # only these
    python3 tools/art/cut_figures.py --sheet /tmp/cuts.jpg   # and a contact sheet to check them
Then run `godot --headless --path . --import` and tools/art/import_settings.py.

Needs rembg (pip install "rembg[cpu]"); the BiRefNet model downloads itself on first use (about
900 MB, from GitHub), takes about 20 seconds a painting on four cores and 8 GB of memory. Its
mattes are kept in --cache, so a second run only redoes the trimming.
"""
import argparse
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PAINTED = os.path.join(ROOT, "tools", "art", "painted.json")
TABLE = os.path.join(ROOT, "tools", "art", "cutouts.json")
TABLE_GD = os.path.join(ROOT, "scripts", "ui", "cutout_table.gd")
OUT = os.path.join(ROOT, "assets", "art", "cutouts")
DEFAULT_SRC = "/mnt/project-files"
DEFAULT_CACHE = os.path.expanduser("~/.cache/crusade-cutouts")
MODEL = "birefnet-general"
UNIT_H = 360
HERO_H = 400
Q = 88


def src_path(src_dir, name):
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = os.path.join(src_dir, name + ext)
        if os.path.exists(p):
            return p
    return None


_session = None


def matte(src, cache):
    """The model's mask of a painting (L, full size), made once and kept in the cache."""
    global _session
    out = os.path.join(cache, os.path.splitext(os.path.basename(src))[0] + "." + MODEL + ".png")
    if not os.path.exists(out):
        os.makedirs(cache, exist_ok=True)
        if _session is None:
            try:
                import onnxruntime as ort
                from rembg.sessions.birefnet_general import BiRefNetSessionGeneral
            except ImportError:
                sys.exit('Cutting figures needs rembg: pip install "rembg[cpu]"')
            opts = ort.SessionOptions()
            opts.enable_cpu_mem_arena = False      # with the arena on, memory runs out after two paintings
            _session = BiRefNetSessionGeneral(MODEL, opts)
        _session.predict(Image.open(src).convert("RGB"))[0].convert("L").save(out)
    return Image.open(out).convert("L")


def components(a, keep):
    """Drops specks and, with keep="largest", every figure but the biggest."""
    from scipy import ndimage
    lab, n = ndimage.label(a > 0.25)
    if n <= 1:
        return a
    sizes = ndimage.sum(np.ones_like(a), lab, range(1, n + 1))
    big = sizes.max()
    want = np.zeros(n + 1, bool)
    for i, s in enumerate(sizes, 1):
        want[i] = s == big if keep == "largest" else s >= big * 0.04
    # Soft rims next to a kept piece stay with it.
    grown = ndimage.grey_dilation(np.where(want[lab], lab, 0), size=(7, 7))
    return np.where(want[grown] | want[lab], a, 0.0)


def fade_cut_edges(a, frac_side=0.08, frac_bottom=0.16, frac_top=0.06):
    """Where the figure runs into the painting's frame, let it fade out instead of ending in a line."""
    h, w = a.shape
    ys, xs = np.nonzero(a > 0.5)
    if len(xs) == 0:
        return a
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    bh, bw = y1 - y0 + 1, x1 - x0 + 1
    out = a.copy()

    def touches(strip):
        return (strip > 0.5).mean() > 0.02

    if touches(a[-4:, :]):
        n = int(bh * frac_bottom)
        ramp = np.linspace(0.0, 1.0, n) ** 0.8
        out[h - n:, :] *= ramp[::-1][:, None]
    if touches(a[:4, :]):
        n = int(bh * frac_top)
        out[:n, :] *= np.linspace(0.0, 1.0, n)[:, None]
    if touches(a[:, :4]):
        n = int(bw * frac_side)
        out[:, :n] *= np.linspace(0.0, 1.0, n)[None, :]
    if touches(a[:, -4:]):
        n = int(bw * frac_side)
        out[:, w - n:] *= np.linspace(1.0, 0.0, n)[None, :]
    return out


def make(fid, src, spec, src_dir, cache, out_dir):
    path = src_path(src_dir, src)
    if path is None:
        print(f"skip {fid}: no painting {src} in {src_dir}")
        return None
    img = Image.open(path).convert("RGB")
    a = np.asarray(matte(path, cache)).astype(np.float32) / 255.0
    if "box" in spec:                     # [x0, y0, x1, y1] in 0..1 of the painting: keep only this part
        bx = spec["box"]
        h, w = a.shape
        keep = np.zeros_like(a)
        keep[int(bx[1] * h):int(bx[3] * h), int(bx[0] * w):int(bx[2] * w)] = 1.0
        a = a * keep
    a[a < 0.06] = 0.0
    a = components(a, spec.get("keep", "all"))
    a = fade_cut_edges(a)
    rgba = np.dstack([np.asarray(img), (a * 255).astype(np.uint8)])
    fig = Image.fromarray(rgba, "RGBA")
    bbox = fig.split()[-1].point(lambda v: 255 if v > 8 else 0).getbbox()
    fig = fig.crop(bbox)
    target = HERO_H if fid.startswith("hero_") else UNIT_H
    k = target / fig.height
    fig = fig.resize((max(1, round(fig.width * k)), target), Image.LANCZOS)
    # A few clear pixels around it, so smooth filtering never smears the edge.
    pad = Image.new("RGBA", (fig.width + 8, fig.height + 4), (0, 0, 0, 0))
    pad.paste(fig, (4, 4))
    os.makedirs(out_dir, exist_ok=True)
    pad.save(os.path.join(out_dir, fid + ".webp"), "WEBP", quality=Q, method=6)
    alpha = pad.split()[-1]
    mask = Image.merge("RGBA", (Image.new("L", pad.size, 255),) * 3 + (alpha,))
    mask.save(os.path.join(out_dir, fid + "_mask.webp"), "WEBP", quality=80, method=6)
    print(f"wrote {fid} {pad.size[0]}x{pad.size[1]} from {src}")
    return pad


def entries():
    painted = json.load(open(PAINTED))
    out = {}
    for uid, s in painted["units"].items():
        out[uid] = s["src"]
    for hid, s in painted["heroes"].items():
        out["hero_" + hid] = s["src"]
    return out


def write_table(table, done):
    lines = [
        "## Written by tools/art/cut_figures.py from tools/art/cutouts.json: do not edit by hand.",
        "## The battle figures cut out of the paintings (assets/art/cutouts/, decision 0020): which way",
        "## each faces in its painting (1 right, -1 left), and how many figures a squad shows.",
        "",
        "const FIGURES := {",
    ]
    for fid in sorted(done):
        s = table.get(fid, {})
        lines.append('\t"%s": {"face": %d, "squad": %d},' % (fid, int(s.get("face", 1)), int(s.get("squad", 1))))
    lines.append("}")
    open(TABLE_GD, "w").write("\n".join(lines) + "\n")


def sheet(out_dir, ids, path):
    W, H = 220, 260
    cols = 8
    rows = (len(ids) + cols - 1) // cols
    canvas = Image.new("RGB", (cols * W, rows * H), (52, 48, 42))
    for i, fid in enumerate(ids):
        p = os.path.join(out_dir, fid + ".webp")
        if not os.path.exists(p):
            continue
        im = Image.open(p)
        im.thumbnail((W - 10, H - 30))
        x, y = (i % cols) * W, (i // cols) * H
        canvas.paste(im, (x + (W - im.width) // 2, y + H - 26 - im.height), im)
        from PIL import ImageDraw
        ImageDraw.Draw(canvas).text((x + 6, y + H - 20), fid, fill=(230, 210, 160))
    canvas.save(path, quality=88)
    print("sheet", path)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("only", nargs="*", help="ids to make (unit ids, hero_<class>)")
    ap.add_argument("--src", default=DEFAULT_SRC)
    ap.add_argument("--cache", default=DEFAULT_CACHE)
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--sheet", help="write a contact sheet of the figures here")
    a = ap.parse_args()
    table = {k: v for k, v in json.load(open(TABLE)).items() if not k.startswith("_")}
    todo = entries()
    ids = [i for i in todo if not a.only or i in a.only]
    for fid in ids:
        make(fid, todo[fid], table.get(fid, {}), a.src, a.cache, a.out)
    done = [i for i in todo if os.path.exists(os.path.join(a.out, i + ".webp"))]
    if a.out == OUT:
        write_table(table, done)
    if a.sheet:
        sheet(a.out, ids, a.sheet)
    return 0


if __name__ == "__main__":
    sys.exit(main())
