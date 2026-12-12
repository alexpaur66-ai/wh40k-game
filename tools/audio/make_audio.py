#!/usr/bin/env python3
"""Synthesises every music track, ambience bed and sound effect for Crusade of Embers.

All audio is made from scratch with numpy/scipy: additive organ and bells, PolyBLEP
saw choirs and strings through formant filters, Karplus-Strong harp, synthetic
drums and timpani, noise-based weapons, convolution reverb with a generated impulse
response, and a shared mastering chain (EQ, glue compression, width, loudness
normalisation). Nothing is sampled or downloaded, so every file is ours to use.

Modules: synth.py (DSP and instruments), music.py (tracks), sfx.py (effects).
Seeded: reruns give the same files. Output goes to assets/audio/ with the names the
game looks up (see scripts/ui/audio.gd):
  music/<id>.ogg   loops: title, map_<faction>, town_<faction>, battle, battle_<faction>
                   stings: win, lose, level_up, handover, new_week, spawn, victory,
                   victory_<faction>
  ambience/<id>.ogg  loops under the music: amb_map, amb_town, amb_battle
  sfx/<id>_NN.wav  variants for sounds that repeat (the power sounds of power_sfx.py: .ogg)

Needs: numpy, scipy (tools/requirements.txt) and ffmpeg on PATH.
Run from the repo root:  python3 tools/audio/make_audio.py [only-these-ids...]
"""
import os
import json
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from synth import OUT, fade, highpass, normalize_peak, reverb, reverb_ir, trim, write_ogg, write_wav  # noqa: E402
import music  # noqa: E402
import sfx  # noqa: E402

ONLY = set(sys.argv[1:])
# Music ids cut from other composers' tracks (import_music.py) are not synthesised
# over, unless asked for by name.
_SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "music_sources.json")
IMPORTED = {k for k in json.load(open(_SRC)) if not k.startswith("_")} if os.path.exists(_SRC) else set()

# Loudness targets (integrated LUFS). Loops sit a little under the stings so a
# sting reads as an event; ambience is far below the music on its own bus anyway.
MUSIC_LUFS = -16.0
STING_LUFS = -15.0
AMB_LUFS = -24.0


def write_sfx_ogg(path, x, quality=3):
    """An effect as OGG Vorbis at its own peak level (no loudness change), mono."""
    import subprocess
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        tmp = os.path.join(d, "in.wav")
        write_wav(tmp, x)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)


def want(name):
    if ONLY:
        return name in ONLY
    return name not in IMPORTED


def hit_ms(x):
    """Milliseconds from the start of the file to the first sample at half the peak:
    when the listener hears "the hit"."""
    a = np.abs(x)
    return int(round(np.argmax(a >= 0.5 * a.max()) / 44.1))


def main():
    small_ir = reverb_ir(0.5, 0.5, 0.01)
    hits_path = f"{OUT}/sfx/hit_ms.json"
    hits = json.load(open(hits_path)) if os.path.exists(hits_path) else {}
    for name, (fn, variants, peak, wet) in sfx.SFX.items():
        if not want(name):
            continue
        for v in range(variants):
            x = fn()
            x = highpass(x, 40)
            if wet > 0:
                x = reverb(x, small_ir, wet).mean(axis=1)
            x = fade(trim(normalize_peak(x, peak), -60))
            if name in sfx.OGG:
                # Small files: the power sounds of decision 0048 (the audio folder is over its budget).
                write_sfx_ogg(f"{OUT}/sfx/{name}_{v + 1:02d}.ogg", x)
            else:
                write_wav(f"{OUT}/sfx/{name}_{v + 1:02d}.wav", x)
            hits[name] = max(hits.get(name, 0) if v else 0, hit_ms(x))
        print("sfx", name, variants, flush=True)
    with open(hits_path, "w") as fh:
        json.dump(dict(sorted(hits.items())), fh, indent=1)
    for name, fn in music.MUSIC.items():
        if want(name):
            write_ogg(f"{OUT}/music/{name}.ogg", fn(), MUSIC_LUFS, loop=True)
            print("music", name, flush=True)
    for name, fn in music.STINGS.items():
        if want(name):
            write_ogg(f"{OUT}/music/{name}.ogg", fn(), STING_LUFS)
            print("sting", name, flush=True)
    for name, fn in music.AMBIENCE.items():
        if want(name):
            write_ogg(f"{OUT}/ambience/{name}.ogg", fn(), AMB_LUFS, quality=1, loop=True)
            print("ambience", name, flush=True)


if __name__ == "__main__":
    main()
