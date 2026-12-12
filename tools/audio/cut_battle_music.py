#!/usr/bin/env python3
"""Cuts the battle music states and the monster lords' themes (decision 0036) out of
music the game already ships.

Every entry of tools/audio/battle_cuts.json names a new music id, the shipped track it
comes from ("from", an id in assets/audio/music) and the stretch of that track to loop.
For each one this script decodes assets/audio/music/<from>.ogg, finds the best loop
inside the stretch with import_music.py's loop finder (log-mel spectra compared over a
few seconds, aligned to the sample, the end crossfaded into the start), sets its
loudness and writes assets/audio/music/<id>.ogg. Then it rewrites the credits through
import_music.write_credits, which lists each cut under its source's title, author and
licence.

    python3 tools/audio/cut_battle_music.py                 # every cut
    python3 tools/audio/cut_battle_music.py lord_patriarch  # only these ids
    python3 tools/audio/cut_battle_music.py --preview /tmp/joins   # also <id>_join.wav:
        the last 6 s of the loop and its first 6 s, to listen to the seam
    python3 tools/audio/cut_battle_music.py --report        # busyness of every shipped
        loop in 5 s windows, to choose new stretches

The sources are lossy files, so a cut is a second encoding; at the game's quality 3
that is not audible on the tracks measured, but rerunning import_music.py first (from
the originals) and then this script gives the cleanest result.

Needs numpy, scipy and ffmpeg (as import_music.py).
"""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from import_music import MANIFEST, decode, find_loop, make_loop, seam_report, write_credits  # noqa: E402
from synth import OUT, SR, write_ogg, write_wav  # noqa: E402

CUTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "battle_cuts.json")


def load_cuts():
    cuts = json.load(open(CUTS))
    return {k: v for k, v in cuts.items() if not k.startswith("_")}


def cut_one(cid, ent, preview):
    src = f"{OUT}/music/{ent['from']}.ogg"
    x = decode(src)
    dur = len(x) / SR
    xfade = float(ent.get("xfade", 1.5))
    start = float(ent.get("start", 0.0))
    end = min(float(ent.get("end", dur)), dur - xfade - 0.1)
    search = float(ent.get("search", 8.0))
    min_len = float(ent.get("min_len", 30.0))
    s, e, score = find_loop(x, start, end, search, min_len)
    y = make_loop(x, s, e, xfade)
    ratio = seam_report(y)
    write_ogg(f"{OUT}/music/{cid}.ogg", y, float(ent.get("lufs", -16.0)), loop=True)
    if preview:
        k = int(6 * SR)
        write_wav(os.path.join(preview, f"{cid}_join.wav"), np.concatenate([y[-k:], y[:k]]) * 0.9)
    print(f"{cid:28s} from {ent['from']:20s} {s / SR:7.2f}s -> {e / SR:7.2f}s  ({(e - s) / SR:5.1f}s)"
          f"  match {score:.3f}  seam {ratio:.1f}x", flush=True)
    return {"loop": [round(s / SR, 2), round(e / SR, 2)], "match": round(score, 3), "seam": round(ratio, 1)}


def report():
    """Mean spectral flux (busyness) and centroid (brightness) per 5 s of every shipped loop."""
    from scipy import signal
    music = f"{OUT}/music"
    for name in sorted(os.listdir(music)):
        if not name.endswith(".ogg"):
            continue
        x = decode(os.path.join(music, name)).mean(axis=1)
        f, _, z = signal.stft(x, SR, nperseg=4096, noverlap=4096 - 2048, boundary=None, padded=False)
        mag = np.abs(z)
        flux = np.r_[0, np.maximum(0, np.diff(np.log1p(mag), axis=1)).sum(axis=0)]
        cent = (mag * f[:, None]).sum(axis=0) / (mag.sum(axis=0) + 1e-9)
        per = int(5 * SR / 2048)
        cells = []
        for i in range(0, len(flux) - per + 1, per):
            cells.append(f"{i * 2048 / SR:4.0f}s {flux[i:i + per].mean():4.0f}/{cent[i:i + per].mean():5.0f}")
        print(f"== {name} ({len(x) / SR:.0f}s)  [start flux/centroid Hz]")
        for i in range(0, len(cells), 6):
            print("   " + "   ".join(cells[i:i + 6]))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--preview", help="folder for <id>_join.wav seam previews")
    ap.add_argument("--report", action="store_true", help="print the busyness of every shipped loop and stop")
    a = ap.parse_args()
    if a.report:
        report()
        return
    if a.preview:
        os.makedirs(a.preview, exist_ok=True)
    for cid, ent in load_cuts().items():
        if a.ids and cid not in a.ids:
            continue
        cut_one(cid, ent, a.preview)
    man = json.load(open(MANIFEST))
    write_credits({k: v for k, v in man.items() if not k.startswith("_")})


if __name__ == "__main__":
    main()
