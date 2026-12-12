#!/usr/bin/env python3
"""Depth maps for the chapter openings (decision 0051): how near each part of a chapter painting
stands, so that the game can move its camera through the painting instead of over it.

The chapter openings (scripts/ui/chapter_cinematic.gd) shift every pixel of a painting by how near
it is: the figures in front slide against the hills behind them, and the sky hardly moves. That
needs one grey picture per painting, white where it is near and black where it is far. This draws
it from tools/art/cinematic_depth.json: a ramp down the picture (the ground comes nearer toward the
bottom), then shapes laid over it (a cliff, a figure, a tower), each at its own nearness. The shapes
are drawn by eye; a shape marked "snap" is fitted to the painting's own edges with GrabCut (OpenCV),
so a rough polygon around a pilgrim becomes the pilgrim's outline. No learned model is used.

    python3 tools/art/make_cinematic_depth.py                    # every painting in the json
    python3 tools/art/make_cinematic_depth.py ch-2-ash_choirs    # only these
    python3 tools/art/make_cinematic_depth.py --sheet /tmp/depth.jpg   # and a sheet to check them

writes assets/gen/cinematic/<art>_depth.webp (half the painting's size, lossless). Then run
`godot --headless --path . --import`. Needs numpy, Pillow and opencv-python-headless.
"""
import argparse
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHAPES = os.path.join(ROOT, "tools", "art", "cinematic_depth.json")
ART = os.path.join(ROOT, "assets", "art", "screens")
OUT = os.path.join(ROOT, "assets", "gen", "cinematic")
SCALE = 0.5          # the depth map is half the painting's size; the game smooths it anyway
GRAB_ITER = 6
RING = 0.022         # how far outside a snapped shape GrabCut may still look, as a share of the width


def painting(art):
    for ext in (".webp", ".png", ".jpg"):
        p = os.path.join(ART, art + ext)
        if os.path.exists(p):
            return Image.open(p).convert("RGB")
    return None


def shape_mask(shape, w, h):
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    if "poly" in shape:
        d.polygon([(x * w, y * h) for x, y in shape["poly"]], fill=255)
    else:
        cx, cy, rx, ry = shape["ellipse"]
        d.ellipse([(cx - rx) * w, (cy - ry) * h, (cx + rx) * w, (cy + ry) * h], fill=255)
    return np.asarray(m) > 127


def snap(mask, rgb):
    """Fits a rough mask to the painting's edges with GrabCut, inside a ring around it."""
    import cv2
    h, w = mask.shape
    ring = max(3, int(RING * w))
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * ring + 1, 2 * ring + 1))
    near = cv2.dilate(mask.astype(np.uint8), kernel) > 0
    core = cv2.erode(mask.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * ring + 1, 2 * ring + 1))) > 0
    ys, xs = np.nonzero(near)
    if len(xs) == 0:
        return mask
    x0, x1 = max(0, xs.min() - ring), min(w, xs.max() + ring + 1)
    y0, y1 = max(0, ys.min() - ring), min(h, ys.max() + ring + 1)
    gc = np.full((y1 - y0, x1 - x0), cv2.GC_BGD, np.uint8)
    sub_near = near[y0:y1, x0:x1]
    sub_mask = mask[y0:y1, x0:x1]
    gc[sub_near] = cv2.GC_PR_BGD
    gc[sub_mask] = cv2.GC_PR_FGD
    gc[core[y0:y1, x0:x1]] = cv2.GC_PR_FGD
    img = np.ascontiguousarray(rgb[y0:y1, x0:x1, ::-1])
    bgd = np.zeros((1, 65), np.float64)
    fgd = np.zeros((1, 65), np.float64)
    try:
        cv2.grabCut(img, gc, None, bgd, fgd, GRAB_ITER, cv2.GC_INIT_WITH_MASK)
    except cv2.error:
        return mask
    fit = (gc == cv2.GC_FGD) | (gc == cv2.GC_PR_FGD)
    # Close small holes, drop crumbs, and keep it near what was drawn.
    fit = cv2.morphologyEx(fit.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)) > 0
    fit = cv2.morphologyEx(fit.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)) > 0
    out = np.zeros_like(mask)
    out[y0:y1, x0:x1] = fit & sub_near
    # A fit that lost most of the shape is a failed fit: keep the drawing (and its soft edge).
    if out.sum() < 0.45 * mask.sum():
        return None
    return out


def make(art, spec):
    src = painting(art)
    if src is None:
        print("%s: no painting, skipped" % art)
        return None
    w, h = int(src.width * SCALE), int(src.height * SCALE)
    small = src.resize((w, h), Image.LANCZOS)
    rgb = np.asarray(small)
    ys = (np.arange(h) + 0.5) / h
    base = np.array(spec.get("base", [[0, 0.2], [1, 0.6]]), np.float32)
    depth = np.repeat(np.interp(ys, base[:, 0], base[:, 1])[:, None], w, axis=1).astype(np.float32)
    for shape in spec.get("shapes", []):
        m = shape_mask(shape, w, h)
        fitted = False
        if shape.get("snap"):
            fit = snap(m, rgb)
            if fit is None:
                print("  %s: the fit lost most of it, the drawn shape is kept" % shape.get("name", "?"))
            else:
                m = fit
                fitted = True
        top = float(shape["depth"])
        foot = float(shape.get("to", top))
        rows = np.nonzero(m.any(axis=1))[0]
        if len(rows) == 0:
            continue
        r0, r1 = rows.min(), rows.max()
        ramp = np.interp(np.arange(h), [r0, max(r1, r0 + 1)], [top, foot]).astype(np.float32)[:, None]
        # A fitted shape keeps a crisp edge (a pixel or two, so the camera's shift does not tear
        # it); a drawn one fades over a few pixels, since the painting has no edge there.
        soft = 1.2 if fitted else float(shape.get("soft", 6.0))
        alpha = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(soft)), np.float32) / 255.0
        depth = depth * (1.0 - alpha) + ramp * alpha
    img = Image.fromarray(np.clip(depth * 255.0 + 0.5, 0, 255).astype(np.uint8), "L")
    # Near things a pixel wider than they are, so their edges stay with them when the far ground
    # behind is stretched instead.
    img = img.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, art + "_depth.webp")
    img.save(path, "WEBP", lossless=True)
    print("%s: %s (%d x %d)" % (art, os.path.relpath(path, ROOT), w, h))
    return small, img


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("arts", nargs="*")
    ap.add_argument("--sheet", help="write a contact sheet (painting, depth, edges) here")
    a = ap.parse_args()
    spec = json.load(open(SHAPES))
    arts = a.arts or [k for k in spec if not k.startswith("_")]
    made = []
    for art in arts:
        if art not in spec:
            print("%s: not in %s" % (art, os.path.relpath(SHAPES, ROOT)))
            continue
        r = make(art, spec[art])
        if r is not None:
            made.append(r)
    if a.sheet and made:
        tw, th = 560, 315
        sheet = Image.new("RGB", (tw * 3, th * len(made)))
        for i, (small, depth) in enumerate(made):
            p = small.resize((tw, th))
            d = depth.resize((tw, th)).convert("RGB")
            edges = depth.resize((tw, th)).filter(ImageFilter.FIND_EDGES).point(lambda v: 255 if v > 6 else 0)
            over = p.copy()
            over.paste((0, 255, 200), (0, 0), edges)
            sheet.paste(p, (0, i * th))
            sheet.paste(d, (tw, i * th))
            sheet.paste(over, (tw * 2, i * th))
        sheet.save(a.sheet, quality=88)
        print("sheet: %s" % a.sheet)


if __name__ == "__main__":
    main()
