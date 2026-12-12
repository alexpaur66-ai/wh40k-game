#!/usr/bin/env python3
"""Turns downloaded, freely licensed music into the game's music files.

Every track the game plays that is not synthesised by make_audio.py is listed in
tools/audio/music_sources.json with its source file, its licence and where it came
from. This script, for each listed id:

  loops   finds the loop: a start and an end where the music sounds alike (log-mel
          spectra compared over a few seconds, then aligned to the sample), cuts the
          track there and crossfades what follows the end into the start, so the
          last sample flows into the first;
  stings  trims silence and fades the tail;

then sets loudness like make_audio.py (music -16 LUFS, stings -15, static gain, peak
limiter) and writes assets/audio/music/<id>.ogg. It also rewrites
assets/audio/CREDITS.md and assets/audio/music_credits.json (read by the credits
screen) from the manifest, so attribution can never drift from what is shipped.

Source files are not committed (they are large and some licences ask for credit, not
copies of the originals): keep them in one folder and pass it with --src. With
--fetch, a listed file missing from that folder is downloaded from the entry's
"download" URL first (every current source is on raw.githubusercontent.com, which
the cloud session can reach) and checked against its "sha256".

    python3 tools/audio/import_music.py --src /tmp/music_src --fetch
    python3 tools/audio/import_music.py --src DIR map_orks title      # only these ids
    python3 tools/audio/import_music.py --src DIR --preview /tmp/joins  # also write
        <id>_join.wav: the last 6 s of the loop followed by its first 6 s, to listen
        to the seam

Manifest entry (times in seconds; all but file/mode/title/author/licence optional):
    "map_orks": {"file": "x.mp3", "mode": "loop", "start": 4.0, "end": 170.0,
                 "min_len": 60, "xfade": 1.5, "gain_db": 0,
                 "title": "...", "author": "...", "licence": "CC BY 4.0",
                 "licence_url": "...", "source": "https://...", "changes": "...",
                 "via": "https://... (the copy it came from, if not the original)",
                 "download": "https://raw...", "sha256": "..."}
"start"/"end" bound the search: the loop starts within `search` seconds after start
and ends within `search` seconds before end (default 20 s). Left out, they default to
the body of the track (a quiet intro and a fade-out are skipped).

Needs numpy, scipy and ffmpeg (same as make_audio.py).
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from scipy import signal  # noqa: E402
from synth import OUT, SR, fade, write_ogg, write_wav  # noqa: E402

MANIFEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "music_sources.json")
MUSIC_LUFS = -16.0
STING_LUFS = -15.0
HOP = 1024
N_MELS = 48


def decode(path):
    """Any format ffmpeg reads -> float stereo at 44.1 kHz."""
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype="<f4").reshape(-1, 2).astype(np.float64)


def mel_filters(n_fft, n_mels=N_MELS, fmin=40.0, fmax=12000.0):
    def hz_mel(f):
        return 2595 * np.log10(1 + f / 700)

    def mel_hz(m):
        return 700 * (10 ** (m / 2595) - 1)
    pts = mel_hz(np.linspace(hz_mel(fmin), hz_mel(fmax), n_mels + 2))
    bins = np.fft.rfftfreq(n_fft, 1 / SR)
    fb = np.zeros((n_mels, len(bins)))
    for i in range(n_mels):
        lo, c, hi = pts[i], pts[i + 1], pts[i + 2]
        fb[i] = np.clip(np.minimum((bins - lo) / (c - lo), (hi - bins) / (hi - c)), 0, None)
    return fb


def features(mono):
    """Log-mel frames (one per HOP samples), each frame mean-removed and unit length,
    so the comparison is about harmony and timbre, not loudness."""
    n_fft = 4096
    _, _, z = signal.stft(mono, SR, nperseg=n_fft, noverlap=n_fft - HOP, boundary=None, padded=False)
    mel = np.log(mel_filters(n_fft) @ (np.abs(z) ** 2) + 1e-8).T   # frames x mels
    rms = np.log(np.sqrt(np.mean(np.abs(z) ** 2, axis=0)) + 1e-8)
    mel -= mel.mean(axis=1, keepdims=True)
    mel /= np.linalg.norm(mel, axis=1, keepdims=True) + 1e-9
    return mel, rms


def window_score(F, rms, a, b, w):
    """How alike the w frames from a and from b are (1 = identical), with a penalty
    when one side is much louder than the other."""
    sim = float(np.mean(np.sum(F[a:a + w] * F[b:b + w], axis=1)))
    loud = abs(float(np.mean(rms[a:a + w]) - np.mean(rms[b:b + w])))
    return sim - 0.15 * loud


def find_loop(x, start, end, search, min_len, compare=4.0):
    """Best (s, e) sample pair: s in [start, start+search], e in [end-search, end],
    e - s >= min_len, where the music after e sounds most like the music after s."""
    mono = x.mean(axis=1)
    F, rms = features(mono)
    w = int(compare * SR / HOP)
    f = lambda sec: int(sec * SR / HOP)  # noqa: E731
    s_lo, s_hi = f(start), f(start + search)
    e_lo, e_hi = f(end - search), min(f(end), len(F) - w - 1)
    best = (-9.0, s_lo, e_hi)
    # Coarse grid (every 2nd frame), then refine around the winner.
    for s in range(s_lo, s_hi + 1, 2):
        for e in range(max(e_lo, s + f(min_len)), e_hi + 1, 2):
            sc = window_score(F, rms, s, e, w)
            if sc > best[0]:
                best = (sc, s, e)
    _, bs, be = best
    for s in range(max(s_lo, bs - 2), min(s_hi, bs + 2) + 1):
        for e in range(max(e_lo, be - 2), min(e_hi, be + 2) + 1):
            sc = window_score(F, rms, s, e, w)
            if sc > best[0]:
                best = (sc, s, e)
    score, s, e = best
    s_smp, e_smp = s * HOP, e * HOP
    # Sample alignment: slide the end within one hop so the waveforms line up.
    L = int(0.25 * SR)
    ref = mono[s_smp:s_smp + L]
    seg = mono[e_smp - HOP:e_smp + HOP + L]
    cc = signal.correlate(seg, ref, mode="valid")
    e_smp = e_smp - HOP + int(np.argmax(cc))
    return s_smp, e_smp, score


def make_loop(x, s, e, xfade):
    """x[s:e], with the xfade seconds that follow e blended (equal power) into the
    start: playing on from the last sample to the first is what x did after e."""
    n = int(xfade * SR)
    n = min(n, len(x) - e)
    y = x[s:e].copy()
    t = np.linspace(0, np.pi / 2, n)[:, None]
    y[:n] = x[s:s + n] * np.sin(t) + x[e:e + n] * np.cos(t)
    return y


def seam_report(y):
    """Spectral jump across the seam vs. a typical frame-to-frame step inside."""
    mono = y.mean(axis=1)
    k = int(3 * SR)
    joined = np.concatenate([mono[-k:], mono[:k]])
    F, _ = features(joined)
    steps = 1 - np.sum(F[1:] * F[:-1], axis=1)
    mid = len(F) // 2
    seam = float(np.max(steps[mid - 3:mid + 3]))
    typical = float(np.median(steps)) + 1e-9
    return seam / typical


def body_bounds(x, drop_db=9.0):
    """First and last second where the music is within drop_db of its typical level
    (median of 1 s RMS): skips a quiet intro and a fade-out, so the loop search
    stays inside the body of the track."""
    mono = x.mean(axis=1)
    n = len(mono) // SR
    rms = np.array([np.sqrt(np.mean(mono[i * SR:(i + 1) * SR] ** 2)) + 1e-9 for i in range(n)])
    db = 20 * np.log10(rms)
    ok = np.where(db > np.median(db) - drop_db)[0]
    if len(ok) == 0:
        return 0.0, len(mono) / SR
    return float(ok[0]), float(ok[-1] + 1)


def fetch(ent, src_dir):
    """Downloads ent["file"] into src_dir from ent["download"] unless it is there,
    and checks its SHA-256 when the manifest gives one."""
    path = os.path.join(src_dir, ent["file"])
    if not os.path.exists(path):
        url = ent.get("download", "")
        if not url:
            sys.exit(f"{ent['file']}: not in {src_dir} and no download URL")
        print(f"fetching {url}", flush=True)
        subprocess.run(["curl", "-fsSL", "--retry", "3", "-o", path + ".part", url], check=True)
        os.replace(path + ".part", path)
    want = ent.get("sha256", "")
    if want:
        h = hashlib.sha256()
        with open(path, "rb") as fh:
            for block in iter(lambda: fh.read(1 << 20), b""):
                h.update(block)
        if h.hexdigest() != want:
            sys.exit(f"{path}: SHA-256 {h.hexdigest()} does not match the manifest's {want}")


def import_one(tid, ent, src_dir, preview):
    x = decode(os.path.join(src_dir, ent["file"]))
    dur = len(x) / SR
    gain = 10 ** (float(ent.get("gain_db", 0)) / 20)
    x = x * gain
    b0, b1 = body_bounds(x) if ent.get("mode", "loop") == "loop" else (0.0, dur)
    start = float(ent["start"]) if "start" in ent else b0
    end = float(ent["end"]) if ent.get("end") else b1
    end = min(end, dur)
    if ent.get("mode", "loop") == "loop":
        search = float(ent.get("search", 20.0))
        min_len = float(ent.get("min_len", 60.0))
        xfade = float(ent.get("xfade", 1.5))
        end = min(end, dur - xfade - 0.1)
        s, e, score = find_loop(x, start, end, search, min_len)
        y = make_loop(x, s, e, xfade)
        ratio = seam_report(y)
        write_ogg(f"{OUT}/music/{tid}.ogg", y, MUSIC_LUFS, loop=True)
        msg = f"loop {s / SR:7.2f}s -> {e / SR:7.2f}s  ({(e - s) / SR:6.1f}s)  match {score:.3f}  seam {ratio:.1f}x"
        if preview:
            k = int(6 * SR)
            write_wav(os.path.join(preview, f"{tid}_join.wav"), np.concatenate([y[-k:], y[:k]]) * 0.9)
    else:
        y = x[int(start * SR):int(end * SR)]
        fo = float(ent.get("fade_out", 1.5))
        y = fade(y, 0.005, fo)
        write_ogg(f"{OUT}/music/{tid}.ogg", y, STING_LUFS)
        msg = f"sting {start:.2f}s -> {end:.2f}s  ({len(y) / SR:.1f}s)"
    print(f"{tid:22s} {msg}", flush=True)


def write_credits(man):
    rows = []
    for tid in sorted(man):
        e = man[tid]
        rows.append({k: e.get(k, "") for k in ["title", "author", "licence", "licence_url", "source", "via"]}
                    | {"id": tid, "changes": e.get("changes", default_changes(e))})
    # The battle states and monster lord themes cut from these tracks by cut_battle_music.py
    # (tools/audio/battle_cuts.json, decision 0036) are credited like the track they come from.
    cuts_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "battle_cuts.json")
    if os.path.exists(cuts_path):
        cuts = json.load(open(cuts_path))
        for cid in sorted(k for k in cuts if not k.startswith("_")):
            src = man.get(cuts[cid]["from"])
            if src is None:
                continue
            rows.append({k: src.get(k, "") for k in ["title", "author", "licence", "licence_url", "source", "via"]}
                        | {"id": cid, "changes": f"Changes: a stretch of the game's {cuts[cid]['from']} track,"
                                                 " cut to a seamless loop and loudness-levelled."})
    with open(f"{OUT}/music_credits.json", "w") as fh:
        json.dump(rows, fh, indent=1, ensure_ascii=False)
    lines = ["# Music credits", "",
             "Music not listed here is original, synthesised by `tools/audio/make_audio.py`.",
             "The tracks below are used under the licences named; this file is generated by",
             "`tools/audio/import_music.py` from `tools/audio/music_sources.json`.", ""]
    for r in rows:
        lic = f"[{r['licence']}]({r['licence_url']})" if r["licence_url"] else r["licence"]
        src = f" ([source]({r['source']}))" if r["source"] else ""
        if r["via"]:
            src += f" ([copy used]({r['via']}))"
        lines.append(f"- **{r['id']}**: \"{r['title']}\" by {r['author']}{src}, {lic}. {r['changes']}")
    with open(f"{OUT}/CREDITS.md", "w") as fh:
        fh.write("\n".join(lines) + "\n")


def default_changes(e):
    if e.get("mode", "loop") == "loop":
        return "Changes: cut to a seamless loop and loudness-levelled."
    return "Changes: shortened, faded and loudness-levelled."


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--src", required=True, help="folder with the downloaded source files")
    ap.add_argument("--preview", help="folder for <id>_join.wav seam previews")
    ap.add_argument("--fetch", action="store_true", help="download listed files missing from --src")
    ap.add_argument("--manifest", default=MANIFEST)
    a = ap.parse_args()
    man = json.load(open(a.manifest))
    man = {k: v for k, v in man.items() if not k.startswith("_")}
    if a.preview:
        os.makedirs(a.preview, exist_ok=True)
    for tid, ent in man.items():
        if a.ids and tid not in a.ids:
            continue
        if a.fetch:
            os.makedirs(a.src, exist_ok=True)
            fetch(ent, a.src)
        import_one(tid, ent, a.src, a.preview)
    write_credits(man)


if __name__ == "__main__":
    main()
