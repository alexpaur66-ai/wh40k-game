#!/usr/bin/env python3
"""Synthesises every music track and sound effect for Crusade of Embers.

All audio is made from scratch with numpy/scipy (additive organ, detuned-saw choir
with formant filters, synthetic drums, noise-based weapons, convolution reverb with a
generated impulse response). Nothing is sampled, so it is ours to use.

Seeded: reruns give the same files. Output goes to assets/audio/ with the names the
game looks up (see scripts/ui/audio.gd):
  music/<id>.ogg   loops: title, map_<faction>, battle; stings: win, lose, level_up,
                   handover, new_week, victory
  sfx/<id>_NN.wav  3 variants for sounds that repeat

Needs: numpy, scipy (tools/requirements.txt) and ffmpeg on PATH.
Run from the repo root:  python3 tools/audio/make_audio.py [only-these-ids...]
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
OUT = "assets/audio"
RNG = np.random.default_rng(40000)
ONLY = set(sys.argv[1:])

# --- basic tools --------------------------------------------------------------


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def env_adsr(n, a, d, s, r, sr=SR):
    """Attack/decay/sustain/release envelope of n samples (times in seconds)."""
    a, d, r = int(a * sr), int(d * sr), int(r * sr)
    e = np.full(n, s, dtype=np.float64)
    a = min(a, n)
    e[:a] = np.linspace(0, 1, a, endpoint=False) if a else e[:a]
    dd = min(d, n - a)
    if dd > 0:
        e[a:a + dd] = np.linspace(1, s, dd, endpoint=False)
    rr = min(r, n)
    if rr > 0:
        e[n - rr:] *= np.linspace(1, 0, rr)
    return e


def exp_env(n, tau):
    return np.exp(-np.arange(n) / (tau * SR))


def noise(n, rng=RNG):
    return rng.standard_normal(n)


def brown(n, rng=RNG):
    b = np.cumsum(rng.standard_normal(n))
    b = signal.lfilter([1, -1], [1, -0.995], b)
    return b / (np.max(np.abs(b)) + 1e-9)


def bandpass(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lowpass(x, f, order=2):
    sos = signal.butter(order, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def highpass(x, f, order=2):
    sos = signal.butter(order, f, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def sweep_lowpass(x, f0, f1, steps=24):
    """Low-pass whose cutoff glides from f0 to f1 (piecewise, cross-faded)."""
    out = np.zeros_like(x)
    n = len(x)
    edges = np.linspace(0, n, steps + 1).astype(int)
    for i in range(steps):
        f = f0 * (f1 / f0) ** (i / max(steps - 1, 1))
        seg = lowpass(x, min(f, SR * 0.45))
        out[edges[i]:edges[i + 1]] = seg[edges[i]:edges[i + 1]]
    return out


def fbm_curve(n, rate_hz, rng=RNG, octaves=4):
    """Smooth random amplitude curve in 0..1."""
    total = np.zeros(n)
    amp = 1.0
    for o in range(octaves):
        k = max(2, int(n / SR * rate_hz * 2 ** o) + 2)
        pts = rng.random(k)
        total += amp * np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)
        amp *= 0.5
    total -= total.min()
    return total / (total.max() + 1e-9)


def saw(freq, n, phase=0.0, vib=None):
    """Naive saw from a phase accumulator; freq may be an array (vibrato/glide)."""
    f = np.full(n, freq) if np.isscalar(freq) else freq
    if vib is not None:
        f = f * vib
    ph = (phase + np.cumsum(f) / SR) % 1.0
    return 2 * ph - 1


def sine(freq, n, phase=0.0):
    f = np.full(n, freq) if np.isscalar(freq) else freq
    return np.sin(2 * np.pi * (phase + np.cumsum(f) / SR))


def place(buf, x, start, gain=1.0):
    s = int(start)
    if s >= len(buf):
        return
    e = min(len(buf), s + len(x))
    if buf.ndim == 2:
        buf[s:e] += gain * (x[: e - s] if x.ndim == 2 else x[: e - s, None])
    else:
        buf[s:e] += gain * x[: e - s]


def pan(x, p):
    """p = -1 left .. 1 right, constant power."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def reverb_ir(sec, tone=0.6, predelay=0.035, rng=RNG):
    n = int(sec * SR)
    chans = []
    for c in range(2):
        nz = rng.standard_normal(n)
        lo = lowpass(nz, 1800 * tone + 400)
        hi = nz - lo
        decay_lo = exp_env(n, sec / 6.0)
        decay_hi = exp_env(n, sec / 14.0)
        ir = lo * decay_lo + 0.5 * hi * decay_hi
        ir = np.concatenate([np.zeros(int(predelay * SR) + c * 37), ir])
        chans.append(ir / np.sqrt(np.sum(ir ** 2)))
    m = max(len(c) for c in chans)
    return np.stack([np.pad(c, (0, m - len(c))) for c in chans], axis=1)


def reverb(x, ir, wet=0.3):
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    out = np.zeros((len(x) + len(ir) - 1, 2))
    for c in range(2):
        out[:, c] = signal.fftconvolve(x[:, c], ir[:, c])
    dry = np.zeros_like(out)
    dry[: len(x)] = x
    return dry * (1 - wet) + out * wet


def wrap_loop(x, loop_n):
    """Folds everything past loop_n (reverb tails) back onto the start."""
    y = x[:loop_n].copy()
    tail = x[loop_n:]
    while len(tail):
        k = min(len(tail), loop_n)
        y[:k] += tail[:k]
        tail = tail[k:]
    return y


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def normalize_peak(x, peak_db):
    p = np.max(np.abs(x)) + 1e-9
    return x / p * 10 ** (peak_db / 20)


def fade(x, fin=0.003, fout=0.02):
    n = len(x)
    a, b = int(fin * SR), int(fout * SR)
    e = np.ones(n)
    if a:
        e[:a] = np.linspace(0, 1, a)
    if b:
        e[n - b:] = np.linspace(1, 0, b)
    return x * (e if x.ndim == 1 else e[:, None])


def trim(x, thresh_db=-60):
    th = 10 ** (thresh_db / 20)
    mono = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    idx = np.where(mono > th)[0]
    if len(idx) == 0:
        return x
    return x[: idx[-1] + int(0.01 * SR)]


# --- writing ------------------------------------------------------------------


def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = np.clip(x, -1, 1)
    chans = 1 if x.ndim == 1 else x.shape[1]
    pcm = (x * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(chans)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def write_ogg(path, x, lufs=-16.0):
    """Loudness-normalises with ffmpeg loudnorm and encodes OGG Vorbis q4."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        tmp = os.path.join(d, "in.wav")
        write_wav(tmp, normalize_peak(x, -1.0))
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", tmp,
             "-af", f"loudnorm=I={lufs}:TP=-1.5:LRA=11",
             "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "4", path],
            check=True,
        )


def want(name):
    return not ONLY or name in ONLY


# --- instruments --------------------------------------------------------------


def organ(m, dur, vol=1.0, bright=1.0):
    """Additive pipe organ: drawbar partials, slight detune, chiff, tremulant."""
    n = int(dur * SR)
    f = midi_hz(m)
    out = np.zeros(n)
    t = np.arange(n) / SR
    trem = 1 + 0.015 * np.sin(2 * np.pi * 5.2 * t)
    for mult, amp in [(0.5, 0.6), (1, 1.0), (2, 0.55 * bright), (3, 0.3 * bright), (4, 0.25 * bright), (6, 0.12 * bright), (8, 0.08 * bright)]:
        ff = f * mult
        if ff > 9000:
            continue
        det = 2 ** (RNG.uniform(-2, 2) / 1200)
        out += amp * sine(ff * det, n, RNG.random())
    out *= trem
    out *= env_adsr(n, 0.06, 0.1, 0.9, min(0.4, dur * 0.3))
    chiff = bandpass(noise(n), 1500, 5000) * exp_env(n, 0.03) * 0.15
    return (out * 0.18 + chiff) * vol


VOWELS = {"ah": [(700, 130), (1100, 140), (2600, 200)], "oo": [(320, 80), (800, 100), (2400, 180)], "eh": [(530, 100), (1850, 150), (2500, 200)]}


def choir(m, dur, vol=1.0, vowel="ah", voices=6, detune=12, attack=0.5, sour=0.0):
    """Detuned saws with delayed vibrato through three formant band-passes."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = midi_hz(m)
    mix = np.zeros(n)
    for v in range(voices):
        cents = RNG.uniform(-detune, detune)
        rate = RNG.uniform(4.5, 6.0)
        depth = 0.006 * np.clip((t - 0.3) / 0.6, 0, 1)
        vib = 1 + depth * np.sin(2 * np.pi * rate * t + RNG.random() * 6)
        bend = 1.0
        if sour:
            bend = 2 ** ((sour * np.clip((t - dur * 0.4) / (dur * 0.6), 0, 1) * RNG.uniform(-1, 1)) / 12)
        mix += saw(f * 2 ** (cents / 1200) * bend, n, RNG.random(), vib)
    mix /= voices
    form = np.zeros(n)
    for (fc, bw), g in zip(VOWELS[vowel], [1.0, 0.5, 0.25]):
        form += g * bandpass(mix, max(60, fc - bw), fc + bw)
    breath = bandpass(noise(n), 2000, 6000) * 0.02
    e = env_adsr(n, attack, 0.2, 0.85, min(0.8, dur * 0.4))
    return (form * 1.6 + breath) * e * vol


def brass(m, dur, vol=1.0):
    """Additive brass: brightness follows the envelope, slight pitch scoop."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = midi_hz(m) * (1 - 0.02 * np.exp(-t / 0.05))
    e = env_adsr(n, 0.05, 0.15, 0.8, min(0.3, dur * 0.3))
    out = np.zeros(n)
    for k in range(1, 12):
        if midi_hz(m) * k > 8000:
            break
        amp = (1 / k) * np.clip(e * 1.4 - (k - 1) * 0.08, 0, 1)
        out += amp * sine(f * k, n)
    return soft_clip(out * 0.5, 1.5) * e * vol * 0.6


def strings(m, dur, vol=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5 * t)
    mix = sum(saw(midi_hz(m) * 2 ** (RNG.uniform(-8, 8) / 1200), n, RNG.random(), vib) for _ in range(4)) / 4
    mix = lowpass(mix, 2200)
    return mix * env_adsr(n, 0.25, 0.2, 0.8, min(0.6, dur * 0.4)) * vol * 0.5


def bell(m, dur=4.0, vol=1.0, detuned=False):
    n = int(dur * SR)
    f = midi_hz(m)
    out = np.zeros(n)
    for ratio, amp, tau in [(0.5, 0.4, 2.5), (1, 1.0, 2.0), (1.19, 0.4, 1.4), (1.5, 0.3, 1.0), (2.0, 0.35, 0.9), (2.74, 0.2, 0.6), (3.76, 0.12, 0.4)]:
        r = ratio * (2 ** (RNG.uniform(-25, 25) / 1200) if detuned else 1)
        out += amp * sine(f * r, n) * exp_env(n, tau)
    strike = bandpass(noise(n), 2000, 8000) * exp_env(n, 0.01) * 0.3
    return (out * 0.3 + strike) * vol


def bass(m, dur, vol=1.0):
    n = int(dur * SR)
    f = midi_hz(m)
    x = sine(f, n) + 0.35 * sine(2 * f, n) + 0.12 * sine(3 * f, n)
    return x * env_adsr(n, 0.02, 0.2, 0.7, 0.1) * vol * 0.5


def drum(dur=1.2, f0=120, f1=50, tau=0.35, vol=1.0, click=0.3, modes=True):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.04)
    x = sine(f, n) * exp_env(n, tau)
    if modes:
        for r, a in [(1.59, 0.3), (2.14, 0.2), (2.65, 0.1)]:
            x += a * sine(f1 * r, n) * exp_env(n, tau * 0.5)
    x += click * lowpass(noise(n), 3000) * exp_env(n, 0.008)
    return x * vol


def snare(vol=1.0, dur=0.35):
    n = int(dur * SR)
    body = sine(190, n) * exp_env(n, 0.04)
    rattle = bandpass(noise(n), 1500, 8000) * exp_env(n, 0.09)
    return (0.5 * body + rattle) * vol * 0.6


def scrap_hit(vol=1.0, dur=0.6):
    n = int(dur * SR)
    x = np.zeros(n)
    for _ in range(7):
        x += sine(RNG.uniform(300, 3200), n) * exp_env(n, RNG.uniform(0.05, 0.3)) * RNG.uniform(0.2, 1)
    x += bandpass(noise(n), 800, 5000) * exp_env(n, 0.05)
    return soft_clip(x * 0.6, 2.5) * vol * 0.5


# --- music --------------------------------------------------------------------

# Natural minor scale steps from the root.
MINOR = [0, 2, 3, 5, 7, 8, 10]


def deg(root, d):
    """Scale degree d (0-based, may be negative or > 6) in natural minor from root."""
    o, i = divmod(d, 7)
    return root + 12 * o + MINOR[i]


# One shared motif, re-orchestrated per faction: (degree, beats).
MOTIF = [(0, 1), (2, 1), (1, 0.5), (0, 0.5), (4, 2), (3, 1), (2, 1), (0, 2)]


def chord(root, d, spread=(0, 2, 4)):
    return [deg(root, d + s) for s in spread]


def render_loop(bpm, bars, parts, wet=0.32, rev_sec=3.0, tone=0.6):
    """parts(buf, beat_sec) fills a stereo buffer; adds reverb and wraps the tail."""
    beat = 60.0 / bpm
    loop_n = int(bars * 4 * beat * SR)
    buf = np.zeros((loop_n + int(6 * SR), 2))
    parts(buf, beat)
    ir = reverb_ir(rev_sec, tone)
    wet_mix = reverb(buf, ir, wet)
    y = wrap_loop(wet_mix, loop_n)
    y = highpass(y.T, 30).T
    # Tame the low end (drums and drones swamp the melody on small speakers) and
    # lift the presence range a little.
    lows = lowpass(y.T, 180).T
    pres = bandpass(y.T, 1200, 5000).T
    return y - 0.8 * lows + 0.8 * pres


PROG = [0, 5, 3, 4]   # i - VI - iv - v in minor scale degrees


def music_sororitas():
    root = 52  # E minor
    def parts(buf, b):
        bar = 4 * b
        for i in range(16):
            d = PROG[i % 4]
            t0 = i * bar * SR
            for k, m in enumerate(chord(root - 12, d, (0, 4, 7, 9))):
                place(buf, pan(organ(m, bar + 0.2, 0.55, bright=1.2 if i % 4 == 3 else 0.8), (k - 1.5) * 0.3), t0)
            for k, m in enumerate(chord(root + 12, d)):
                place(buf, pan(choir(m, bar + 0.3, 0.25 if i >= 4 else 0.12, "ah"), (k - 1) * 0.5), t0)
            place(buf, pan(bass(deg(root - 24, d), bar, 0.5), 0), t0)
            if i % 4 == 0:
                place(buf, pan(bell(root + 12, 5.0, 0.25), 0.4), t0)
            if i % 2 == 0:
                place(buf, pan(drum(1.5, 90, 45, 0.6, 0.35, 0.1), -0.1), t0)
        for rep in (4, 8, 12):
            tt = rep * bar
            for d, beats in MOTIF:
                place(buf, pan(choir(deg(root + 12, d), beats * b + 0.15, 0.35, "oo", voices=5, attack=0.12), 0.1), tt * SR)
                tt += beats * b
    return render_loop(76, 16, parts, wet=0.38, rev_sec=4.0)


def music_space_marines():
    root = 48  # C minor
    def parts(buf, b):
        bar = 4 * b
        for i in range(16):
            d = PROG[i % 4]
            t0 = i * bar * SR
            for k, m in enumerate(chord(root - 12, d, (0, 4, 7))):
                place(buf, pan(choir(m, bar + 0.3, 0.3, "oo", voices=6), (k - 1) * 0.4), t0)
                place(buf, pan(strings(m + 12, bar + 0.2, 0.25), (1 - k) * 0.4), t0)
            place(buf, pan(bass(deg(root - 24, d), bar, 0.6), 0), t0)
            for beat in range(4):
                tb = t0 + beat * b * SR
                place(buf, pan(drum(1.2, 140, 60, 0.4, 0.55 if beat in (0, 2) else 0.3, 0.2), -0.2), tb)
                place(buf, pan(snare(0.22), 0.25), tb + 0.5 * b * SR)
                if beat == 3:
                    for k in range(3):
                        place(buf, pan(snare(0.15), 0.25), tb + (0.5 + k / 6) * b * SR)
        for rep in (2, 6, 10, 14):
            tt = rep * bar
            for d, beats in MOTIF:
                place(buf, pan(brass(deg(root, d), beats * b + 0.05, 0.6), -0.05), tt * SR)
                place(buf, pan(brass(deg(root - 12, d), beats * b + 0.05, 0.35), 0.1), tt * SR)
                tt += beats * b
    return render_loop(84, 16, parts, wet=0.3)


def music_orks():
    root = 45  # A minor
    def parts(buf, b):
        bar = 4 * b
        riff = [(0, 0.75), (0, 0.25), (3, 0.5), (2, 0.5), (0, 1), (-2, 1)]
        for i in range(16):
            t0 = i * bar * SR
            for beat in range(4):
                tb = t0 + beat * b * SR
                place(buf, pan(drum(0.9, 110, 48, 0.3, 0.8, 0.4), -0.15), tb)
                place(buf, pan(drum(0.6, 220, 120, 0.15, 0.35, 0.5, modes=False), 0.3), tb + 0.5 * b * SR)
                if beat in (1, 3):
                    place(buf, pan(scrap_hit(0.45), RNG.uniform(-0.6, 0.6)), tb)
            if i % 4 == 3:
                for k in range(4):
                    place(buf, pan(drum(0.5, 160, 70, 0.2, 0.5, 0.4), 0.0), t0 + (3 + k / 4) * b * SR)
            tt = t0
            for d, beats in riff:
                place(buf, pan(soft_clip(bass(deg(root - 24, d), beats * b, 1.2) * 2.5, 3.0) * 0.35, 0), tt)
                tt += beats * b * SR
            if i >= 4 and i % 2 == 0:
                tt = t0
                for d, beats in riff:
                    place(buf, pan(soft_clip(brass(deg(root - 12, d), beats * b, 0.9), 2.0), 0.15), tt)
                    tt += beats * b * SR
            if i % 4 == 2 and i >= 4:
                # crowd "hey!": a burst of detuned low choir
                place(buf, pan(choir(root - 5, 0.35, 0.6, "eh", voices=8, detune=40, attack=0.02), RNG.uniform(-0.3, 0.3)), t0 + 2 * b * SR)
    return render_loop(100, 16, parts, wet=0.18, rev_sec=1.6, tone=0.4)


def music_chaos():
    root = 46  # B-flat minor
    def parts(buf, b):
        bar = 4 * b
        n_total = buf.shape[0]
        drone = brown(n_total) * 0.15 + 0.2 * sine(midi_hz(root - 24), n_total) + 0.1 * sine(midi_hz(root - 24 + 6), n_total)
        drone = lowpass(drone, 300) * (0.6 + 0.4 * fbm_curve(n_total, 0.1))
        place(buf, pan(drone, 0), 0, 0.5)
        for i in range(12):
            t0 = i * bar * SR
            d = [0, 1, 0, 5][i % 4]
            for k, m in enumerate([deg(root, d), deg(root, d) + 1, deg(root, d + 4)]):
                place(buf, pan(choir(m, bar + 0.5, 0.25, "ah", voices=7, detune=25, attack=1.0, sour=0.6), (k - 1) * 0.6), t0)
            place(buf, pan(drum(1.6, 80, 40, 0.7, 0.6, 0.05), 0), t0)
            place(buf, pan(drum(1.6, 80, 40, 0.7, 0.4, 0.05), 0), t0 + 0.45 * b * SR)
            place(buf, pan(drum(1.6, 80, 40, 0.7, 0.55, 0.05), 0), t0 + 2 * b * SR)
            if i % 3 == 1:
                bl = bell(root + 12 + RNG.choice([0, 1, 6]), 5.0, 0.25, detuned=True)
                place(buf, pan(bl[::-1] * np.linspace(0, 1, len(bl)) ** 2, RNG.uniform(-0.7, 0.7)), t0)
            if i % 4 == 2:
                wh = bandpass(noise(int(2.5 * SR)), 2500, 7000) * fbm_curve(int(2.5 * SR), 6) * env_adsr(int(2.5 * SR), 0.5, 0.2, 0.7, 1.0)
                place(buf, pan(wh * 0.15, RNG.uniform(-0.8, 0.8)), t0 + b * SR)
        for rep in (4, 8):
            tt = rep * bar
            for j, (d, beats) in enumerate(MOTIF):
                m = deg(root + 12, d) + (1 if j >= 5 else 0)  # the sweet melody turns sour
                place(buf, pan(strings(m, beats * b + 0.2, 0.5), 0.2), tt * SR)
                tt += beats * b
    return render_loop(66, 12, parts, wet=0.4, rev_sec=4.5, tone=0.45)


def music_title():
    root = 50  # D minor
    def parts(buf, b):
        bar = 4 * b
        n_total = buf.shape[0]
        wind = bandpass(brown(n_total), 150, 900) * fbm_curve(n_total, 0.15)
        place(buf, pan(wind, 0), 0, 0.12)
        for i in range(12):
            d = PROG[i % 4]
            t0 = i * bar * SR
            grow = min(1.0, 0.25 + i / 8)
            for k, m in enumerate(chord(root - 12, d, (0, 4, 7))):
                place(buf, pan(strings(m, bar + 0.3, 0.35), (k - 1) * 0.5), t0)
                place(buf, pan(choir(m + 12, bar + 0.4, 0.22 * grow, "ah"), (1 - k) * 0.5), t0)
            place(buf, pan(organ(deg(root - 24, d), bar + 0.2, 0.4, 0.5), 0), t0)
            if i % 2 == 0:
                place(buf, pan(drum(2.0, 70, 38, 0.9, 0.5, 0.05), -0.3), t0)
                place(buf, pan(drum(2.0, 70, 38, 0.9, 0.35, 0.05), 0.3), t0 + 2.5 * b * SR)
        for rep in (2, 6):
            tt = rep * bar
            for d, beats in MOTIF:
                place(buf, pan(brass(deg(root - 12, d), beats * b * 1.0 + 0.1, 0.55), 0), tt * SR)
                tt += beats * b
            place(buf, pan(bell(deg(root + 12, 0), 5, 0.3), 0.5), tt * SR)
    return render_loop(70, 12, parts, wet=0.4, rev_sec=4.0)


def music_battle():
    root = 50  # D minor
    def parts(buf, b):
        bar = 4 * b
        for i in range(16):
            t0 = i * bar * SR
            d = [0, 0, 5, 4, 0, 0, 3, 4][i % 8]
            for s in range(8):
                ts = t0 + s * 0.5 * b * SR
                place(buf, pan(strings(deg(root - 12, d) + (12 if s % 2 else 0), 0.5 * b, 0.4), -0.3), ts)
            for beat in range(4):
                tb = t0 + beat * b * SR
                place(buf, pan(drum(1.0, 130, 50, 0.35, 0.8 if beat % 2 == 0 else 0.5, 0.35), 0), tb)
                place(buf, pan(drum(0.6, 200, 90, 0.18, 0.35, 0.4), 0.35), tb + 0.75 * b * SR)
            for k, m in enumerate(chord(root - 12, d, (0, 4))):
                place(buf, pan(brass(m, 0.5 * b, 0.7), 0.2), t0)
                place(buf, pan(brass(m, 0.5 * b, 0.6), 0.2), t0 + 2.5 * b * SR)
            if i % 4 == 3:
                place(buf, pan(explosion(1.5, 0.25), RNG.uniform(-0.8, 0.8)), t0 + 3 * b * SR)
    return render_loop(120, 16, parts, wet=0.22, rev_sec=2.0)


def render_sting(dur, parts, wet=0.35):
    buf = np.zeros((int((dur + 4) * SR), 2))
    parts(buf)
    y = reverb(buf, reverb_ir(3.0), wet)
    return fade(trim(y, -55), 0.002, 0.5)


def sting_win():
    def parts(buf):
        root = 50
        seq = [(deg(root, 0), 0.0, 0.25), (deg(root, 2), 0.25, 0.25), (deg(root, 4), 0.5, 0.5)]
        for m, t, d in seq:
            place(buf, pan(brass(m, d + 0.1, 0.8), 0), t * SR)
        for m in [root, root + 4, root + 7, root + 12]:  # bright major ending
            place(buf, pan(brass(m, 2.5, 0.6), RNG.uniform(-0.4, 0.4)), 1.0 * SR)
            place(buf, pan(choir(m + 12, 2.6, 0.3), 0), 1.0 * SR)
        place(buf, pan(drum(2.0, 90, 45, 0.8, 0.9, 0.2), 0), 1.0 * SR)
        place(buf, pan(bell(root + 24, 4, 0.35), 0.3), 1.0 * SR)
    return render_sting(4, parts)


def sting_lose():
    def parts(buf):
        root = 50
        for m, t in [(deg(root, 4), 0.0), (deg(root, 3), 0.7), (deg(root, 2) - 1, 1.4)]:
            place(buf, pan(brass(m - 12, 0.8, 0.6), 0), t * SR)
        for m in [root - 12, root - 9, root - 6]:
            place(buf, pan(choir(m, 3.0, 0.35, "oo", sour=0.5), 0), 2.0 * SR)
        place(buf, pan(drum(2.5, 60, 32, 1.0, 0.8, 0.05), 0), 2.0 * SR)
    return render_sting(5, parts)


def sting_level_up():
    def parts(buf):
        root = 62
        for k, m in enumerate([root, root + 3, root + 7, root + 12, root + 15]):
            place(buf, pan(bell(m, 3.0, 0.4), (k - 2) * 0.3), k * 0.12 * SR)
        for m in [root - 12, root - 5, root]:
            place(buf, pan(choir(m, 2.2, 0.35, "ah", attack=0.2), 0), 0.5 * SR)
    return render_sting(3, parts)


def sting_handover():
    def parts(buf):
        place(buf, pan(bell(50, 5.0, 0.6), 0), 0)
        place(buf, pan(bell(45, 5.0, 0.4), 0.2), 1.6 * SR)
        place(buf, pan(choir(38, 3.5, 0.3, "oo", attack=0.8), 0), 0.2 * SR)
    return render_sting(4, parts, wet=0.45)


def sting_new_week():
    def parts(buf):
        b = 0.5
        for k in range(6):
            place(buf, pan(drum(1.0, 140, 60, 0.4, 0.6, 0.3), 0), k * b * 0.5 * SR)
        for m in [50, 53, 57]:
            place(buf, pan(brass(m, 1.8, 0.6), 0), 1.5 * SR)
        place(buf, pan(snare(0.4), 0.3), 1.5 * SR)
    return render_sting(3.5, parts)


def sting_victory():
    def parts(buf):
        root = 50
        for i, (m, t, d) in enumerate([(root, 0.0, 0.5), (root + 2, 0.5, 0.5), (root + 3, 1.0, 0.5), (root + 7, 1.5, 1.5), (root + 5, 3.0, 0.5), (root + 3, 3.5, 0.5), (root + 2, 4.0, 1.0)]):
            place(buf, pan(brass(m, d + 0.1, 0.8), 0), t * SR)
        for m in [root, root + 4, root + 7, root + 12, root + 16]:
            place(buf, pan(choir(m, 5.0, 0.3), RNG.uniform(-0.5, 0.5)), 5.0 * SR)
            place(buf, pan(organ(m - 12, 5.0, 0.5), 0), 5.0 * SR)
        for k in range(3):
            place(buf, pan(bell(root + 12 + 7 * k, 5, 0.35), (k - 1) * 0.5), (5.0 + k * 0.3) * SR)
        place(buf, pan(drum(2.5, 80, 40, 1.0, 1.0, 0.2), 0), 5.0 * SR)
    return render_sting(10, parts)


# --- sound effects ------------------------------------------------------------


def jit(v, amt=0.1):
    return v * RNG.uniform(1 - amt, 1 + amt)


def sfx_ui_click():
    n = int(0.08 * SR)
    x = sine(jit(1800), n) * exp_env(n, 0.012) * 0.5 + bandpass(noise(n), 2000, 7000) * exp_env(n, 0.004)
    x += sine(jit(140), n) * exp_env(n, 0.02) * 0.6   # a little metal weight
    return x


def sfx_march():
    n = int(0.25 * SR)
    x = lowpass(noise(n), jit(600, 0.2)) * exp_env(n, 0.03) + sine(jit(70), n) * exp_env(n, 0.05) * 0.6
    x += bandpass(noise(n), 2000, 5000) * exp_env(n, 0.01) * 0.2   # armour clink
    return x


def sfx_bolter():
    """A three-shot burst: click, noise with a falling low-pass, low thump."""
    n_shot = int(0.35 * SR)
    total = np.zeros(int(0.9 * SR))
    for k in range(3):
        sh = sweep_lowpass(noise(n_shot), jit(7000), 300, 10) * exp_env(n_shot, jit(0.05))
        sh += sine(jit(60), n_shot) * exp_env(n_shot, 0.07) * 1.2
        sh += bandpass(noise(n_shot), 3000, 9000) * exp_env(n_shot, 0.004) * 0.8
        place(total, soft_clip(sh, 2.0), k * jit(0.11, 0.08) * SR)
    return total


def sfx_shoota():
    total = np.zeros(int(1.0 * SR))
    for k in range(6):
        n = int(0.2 * SR)
        sh = sweep_lowpass(noise(n), jit(5000, 0.3), 400, 8) * exp_env(n, jit(0.03, 0.3))
        sh += sine(jit(90, 0.3), n) * exp_env(n, 0.04)
        place(total, soft_clip(sh * 1.5, 3.0), (k * 0.09 + RNG.uniform(0, 0.04)) * SR, RNG.uniform(0.5, 1.0))
    return total


def sfx_lasgun():
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    f = 2600 * np.exp(-t / 0.05) + 300
    return sine(f, n) * exp_env(n, 0.08) * 0.7 + bandpass(noise(n), 3000, 9000) * exp_env(n, 0.01) * 0.3


def sfx_flamer():
    n = int(1.1 * SR)
    x = bandpass(brown(n) + 0.3 * noise(n), 200, 3500) * (0.4 + 0.6 * fbm_curve(n, 12))
    x *= env_adsr(n, 0.05, 0.1, 0.9, 0.35)
    x += sine(55, n) * env_adsr(n, 0.05, 0.1, 0.5, 0.3) * 0.3
    return x


def sfx_chainsword():
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    f = jit(70) * (1 + 0.15 * np.sin(2 * np.pi * 3 * t))
    motor = saw(f, n) + 0.5 * saw(f * 2.01, n)
    gate = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * jit(32) * t))
    teeth = bandpass(noise(n), 1500, 6000) * gate
    x = soft_clip(lowpass(motor, 1800) * 0.7 + teeth * 0.5, 2.0)
    impact = bandpass(noise(n), 400, 3000) * exp_env(n, 0.05) * 1.2
    return (x * env_adsr(n, 0.02, 0.1, 0.8, 0.25) + impact)


def sfx_blade():
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    whoosh = bandpass(noise(n), 500, 3000) * np.exp(-((t - 0.12) / 0.06) ** 2)
    hit = sine(jit(900), n) * exp_env(n, 0.08) * 0.3 + bandpass(noise(n), 300, 2500) * exp_env(n, 0.03)
    hit = np.roll(hit, int(0.14 * SR))
    hit[: int(0.14 * SR)] = 0
    return whoosh * 0.6 + hit


def sfx_choppa():
    x = sfx_blade()
    n = len(x)
    thud = sine(jit(80), n) * exp_env(n, 0.06)
    thud = np.roll(thud, int(0.14 * SR))
    thud[: int(0.14 * SR)] = 0
    return soft_clip(x * 1.3 + thud, 2.0)


def sfx_claw():
    n = int(0.5 * SR)
    x = np.zeros(n)
    for k in range(3):
        sl = bandpass(noise(int(0.12 * SR)), 2000, 7000) * env_adsr(int(0.12 * SR), 0.01, 0.03, 0.5, 0.06)
        place(x, sl, k * 0.07 * SR, 0.7)
    return x + np.roll(bandpass(noise(n), 200, 1200) * exp_env(n, 0.04), int(0.2 * SR)) * 0.6


def sfx_gauss():
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    zap = sine(400 + 2000 * t, n) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 60 * t))) * exp_env(n, 0.15)
    return lowpass(zap, 4000) * 0.6 + bandpass(noise(n), 3000, 9000) * exp_env(n, 0.05) * 0.4


def sfx_heavy():
    """Lascannon / missile / heavy gun: a big crack and a boom."""
    n = int(1.4 * SR)
    t = np.arange(n) / SR
    crack = sine(1500 * np.exp(-t / 0.1) + 200, n) * exp_env(n, 0.1) * 0.5
    boom = lowpass(noise(n), 400) * exp_env(n, 0.35) * 1.4 + sine(45, n) * exp_env(n, 0.3)
    return soft_clip(crack + boom, 2.0)


def explosion(dur=1.6, vol=1.0):
    n = int(dur * SR)
    x = sweep_lowpass(noise(n), 4000, 150, 16) * exp_env(n, dur / 4)
    x += sine(40 + 30 * np.exp(-np.arange(n) / SR / 0.1), n) * exp_env(n, dur / 5) * 1.2
    x += lowpass(brown(n), 500) * exp_env(n, dur / 3) * 0.6
    return soft_clip(x, 2.0) * vol


def sfx_explosion():
    return explosion(jit(1.6))


def sfx_stomp():
    n = int(0.8 * SR)
    x = drum(0.8, 90, 35, 0.2, 1.0, 0.5) + bandpass(noise(n), 300, 2000) * exp_env(n, 0.06) * 0.5
    servo = sine(jit(220) + 80 * np.sin(np.linspace(0, 6, n)), n) * env_adsr(n, 0.1, 0.1, 0.4, 0.3) * 0.1
    return x + servo


def sfx_warp_blast():
    n = int(1.4 * SR)
    bl = bell(jit(76, 0.03), 1.4, 1.0, detuned=True)
    rev = bl[::-1] * np.linspace(0, 1, len(bl)) ** 3
    out = np.zeros(int(2.2 * SR))
    place(out, rev, 0)
    t = np.arange(int(1.0 * SR)) / SR
    drop = sine(120 * np.exp(-t / 0.3) + 30, len(t)) * exp_env(len(t), 0.3)
    place(out, drop + bandpass(noise(len(t)), 500, 4000) * exp_env(len(t), 0.1), int(1.3 * SR))
    return out


def sfx_death():
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    groan = choir(jit(45, 0.05), 0.6, 1.0, "oo", voices=3, detune=30, attack=0.02)
    groan *= np.exp(-t / 0.25)
    fall = lowpass(noise(n), 900) * exp_env(n, 0.05)
    fall = np.roll(fall, int(0.25 * SR))
    fall[: int(0.25 * SR)] = 0
    return groan * 0.8 + fall * 0.8


def sfx_death_big():
    n = int(2.0 * SR)
    x = explosion(1.8, 0.8)
    x = np.pad(x, (0, n - len(x)))
    metal = np.zeros(n)
    for _ in range(5):
        metal += sine(RNG.uniform(150, 900), n) * exp_env(n, RNG.uniform(0.2, 0.8)) * 0.15
    return x + metal


def sfx_hit_flesh():
    n = int(0.25 * SR)
    return lowpass(noise(n), 1200) * exp_env(n, 0.03) + sine(jit(110), n) * exp_env(n, 0.04) * 0.5


def sfx_heal():
    buf = np.zeros(int(2.0 * SR))
    for k, m in enumerate([72, 76, 79, 84]):
        place(buf, bell(m, 1.8, 0.3), k * 0.08 * SR)
    place(buf, choir(64, 1.5, 0.4, "ah", attack=0.3), 0)
    return buf


def sfx_battle_start():
    buf = np.zeros(int(3.0 * SR))
    place(buf, brass(38, 1.6, 1.0) + brass(45, 1.6, 0.6), 0)
    place(buf, drum(2.0, 80, 40, 0.9, 1.0, 0.2), 0)
    place(buf, drum(2.0, 80, 40, 0.9, 0.8, 0.2), int(0.5 * SR))
    return buf


def sfx_battle_horn():
    n = int(2.2 * SR)
    x = brass(41, 2.0, 1.0) + brass(41.15, 2.0, 0.7) + brass(29, 2.0, 0.5)
    return np.pad(x, (0, n - len(x)))


def sfx_build():
    buf = np.zeros(int(1.4 * SR))
    for k in range(3):
        place(buf, scrap_hit(0.7, 0.5), k * 0.28 * SR)
        place(buf, sine(jit(160), int(0.3 * SR)) * exp_env(int(0.3 * SR), 0.05), k * 0.28 * SR, 0.6)
    place(buf, bell(67, 1.2, 0.3), 0.9 * SR)
    return buf


def sfx_recruit():
    buf = np.zeros(int(1.2 * SR))
    for k in range(5):
        place(buf, sfx_march(), (k * 0.11 + RNG.uniform(0, 0.03)) * SR, 0.7)
    place(buf, brass(50, 0.4, 0.4), 0.6 * SR)
    return buf


def sfx_gold():
    buf = np.zeros(int(1.0 * SR))
    for k in range(6):
        n = int(0.4 * SR)
        place(buf, sine(RNG.uniform(2500, 4200), n) * exp_env(n, 0.06) * 0.4 + bandpass(noise(n), 4000, 9000) * exp_env(n, 0.005) * 0.3, (k * 0.06 + RNG.uniform(0, 0.03)) * SR)
    return buf


def sfx_capture():
    buf = np.zeros(int(2.0 * SR))
    flap = bandpass(noise(int(0.6 * SR)), 300, 2000) * fbm_curve(int(0.6 * SR), 20) * env_adsr(int(0.6 * SR), 0.05, 0.1, 0.7, 0.2)
    place(buf, flap, 0, 0.6)
    for m, t in [(50, 0.3), (57, 0.55)]:
        place(buf, brass(m, 0.8, 0.6), t * SR)
    return buf


def sfx_end_turn():
    return bell(jit(45, 0.02), 3.0, 0.9)


SFX = {
    "ui_click": (sfx_ui_click, 3, -14, 0.0),
    "march": (sfx_march, 3, -12, 0.0),
    "bolter": (sfx_bolter, 3, -6, 0.15),
    "shoota": (sfx_shoota, 3, -6, 0.15),
    "lasgun": (sfx_lasgun, 3, -8, 0.15),
    "flamer": (sfx_flamer, 3, -6, 0.15),
    "chainsword": (sfx_chainsword, 3, -6, 0.12),
    "blade": (sfx_blade, 3, -7, 0.12),
    "choppa": (sfx_choppa, 3, -6, 0.12),
    "claw": (sfx_claw, 3, -7, 0.12),
    "gauss": (sfx_gauss, 3, -7, 0.15),
    "heavy": (sfx_heavy, 3, -4, 0.2),
    "explosion": (sfx_explosion, 3, -3, 0.25),
    "stomp": (sfx_stomp, 3, -5, 0.15),
    "warp_blast": (sfx_warp_blast, 3, -5, 0.3),
    "death": (sfx_death, 3, -9, 0.15),
    "death_big": (sfx_death_big, 2, -4, 0.25),
    "hit_flesh": (sfx_hit_flesh, 3, -10, 0.1),
    "heal": (sfx_heal, 1, -8, 0.4),
    "battle_start": (sfx_battle_start, 1, -4, 0.35),
    "battle_horn": (sfx_battle_horn, 1, -6, 0.35),
    "build": (sfx_build, 2, -7, 0.2),
    "recruit": (sfx_recruit, 2, -8, 0.15),
    "gold": (sfx_gold, 2, -10, 0.2),
    "capture": (sfx_capture, 1, -7, 0.25),
    "end_turn": (sfx_end_turn, 1, -6, 0.35),
}

MUSIC = {
    "title": music_title,
    "map_sororitas": music_sororitas,
    "map_space_marines": music_space_marines,
    "map_orks": music_orks,
    "map_chaos": music_chaos,
    "battle": music_battle,
}

STINGS = {
    "win": sting_win,
    "lose": sting_lose,
    "level_up": sting_level_up,
    "handover": sting_handover,
    "new_week": sting_new_week,
    "victory": sting_victory,
}


def main():
    small_ir = reverb_ir(0.5, 0.5, 0.01)
    for name, (fn, variants, peak, wet) in SFX.items():
        if not want(name):
            continue
        for v in range(variants):
            x = fn()
            x = highpass(x, 40)
            if wet > 0:
                x = reverb(x, small_ir, wet).mean(axis=1)
            x = fade(trim(normalize_peak(x, peak), -60))
            write_wav(f"{OUT}/sfx/{name}_{v + 1:02d}.wav", x)
        print("sfx", name, variants)
    for name, fn in MUSIC.items():
        if want(name):
            write_ogg(f"{OUT}/music/{name}.ogg", fn(), -16.0)
            print("music", name)
    for name, fn in STINGS.items():
        if want(name):
            write_ogg(f"{OUT}/music/{name}.ogg", fn(), -15.0)
            print("sting", name)


if __name__ == "__main__":
    main()
