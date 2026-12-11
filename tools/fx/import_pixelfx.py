#!/usr/bin/env python3
"""Bakes the effects listed in tools/fx/sets/*.json from pixelfx into assets/fx (decision 0018).

pixelfx (https://github.com/patch-gg/pixelfx, MIT, Copyright (c) 2026 Patch and Hugo Duprez) draws pixel art
effects in code. This fetches it at the pinned commit (or uses --src), then runs tools/fx/export_sheets.mjs,
which writes per effect a colour sheet, a light sheet (additive) and a JSON of frames and timing. Needs git and
node 18+; no npm packages. After it, run `godot --headless --path . --import`.

    python3 tools/fx/import_pixelfx.py                 # every set
    python3 tools/fx/import_pixelfx.py --only slash,smite
    python3 tools/fx/import_pixelfx.py --src /tmp/pixelfx --prune
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

REPO = "https://github.com/patch-gg/pixelfx"
COMMIT = "5294518ce7c72e48b6100a744596e0acf57f2826"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SETS = os.path.join(ROOT, "tools", "fx", "sets")
OUT = os.path.join(ROOT, "assets", "fx")


def fetch(dest: str) -> str:
    if os.path.isdir(os.path.join(dest, "src", "core")):
        return dest
    os.makedirs(dest, exist_ok=True)
    run = lambda *a: subprocess.run(["git", *a], cwd=dest, check=True, stdout=subprocess.DEVNULL)
    run("init", "-q")
    run("fetch", "-q", "--depth", "1", REPO, COMMIT)
    run("checkout", "-q", "FETCH_HEAD")
    return dest


def names() -> set:
    out = set()
    for f in sorted(os.listdir(SETS)):
        if f.endswith(".json"):
            with open(os.path.join(SETS, f)) as fh:
                out.update(k for k in json.load(fh) if not k.startswith("_"))
    # The PVFX Foundry sheets (tools/fx/import_pvfx.py) live in the same folder: keep them.
    pv = os.path.join(ROOT, "tools", "fx", "pvfx.json")
    if os.path.exists(pv):
        with open(pv) as fh:
            out.update(e["name"] for e in json.load(fh)["effects"])
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", help="a pixelfx checkout to use instead of fetching the pinned commit")
    ap.add_argument("--only", help="comma-separated effect names")
    ap.add_argument("--prune", action="store_true", help="delete assets/fx sheets no set lists any more")
    a = ap.parse_args()
    src = a.src or fetch(os.path.join(tempfile.gettempdir(), "pixelfx-" + COMMIT[:7]))
    cmd = ["node", os.path.join(ROOT, "tools", "fx", "export_sheets.mjs"), "--pixelfx", src,
           "--sets", SETS, "--out", OUT, "--commit", COMMIT[:7] if not a.src else "local"]
    if a.only:
        cmd += ["--only", a.only]
    r = subprocess.run(cmd, cwd=ROOT)
    if a.prune:
        keep = names()
        for f in sorted(os.listdir(OUT)):
            stem = f.split(".")[0]
            base = stem[:-6] if stem.endswith("_light") else stem
            if f.endswith((".png", ".json", ".import")) and base not in keep:
                os.remove(os.path.join(OUT, f))
                print("removed", f)
    return r.returncode


if __name__ == "__main__":
    sys.exit(main())
