#!/usr/bin/env python3
"""The world map's soundscape (decision 0044): short loops that sound from the places on
the map, and the few one-off calls the map makes (crows, bells, growls, thunder).

Each sound is put together here from free CC0 recordings and the synthesised
instruments of synth.py: a forge is a machine loop, a slow engine, anvil blows and steam;
a refinery its pumps and a boiling tank over a low hum; a shrine a women's choir; a
plague pit its bubbles and a swarm of flies. The recordings are listed in
tools/audio/map_sound_sources.json (pack, author, licence, source page, SHA-256); all are
CC0 1.0 and are taken from the zuujis-cc0 copy of OpenGameArt on GitHub, which the cloud
can reach. With --fetch a missing one is downloaded and checked first.

Everything is built on a circle: beds are fitted to the loop's length, events are placed
round it and reverb is a circular convolution, so the last sample of every loop flows into
the first. Loops are mono (the map places them in the stereo field), -22 LUFS, OGG Vorbis
at 32 kHz; one-offs -20 LUFS. Output: assets/audio/ambience/map/<id>.ogg and a
CREDITS.md beside them. The game plays them through MapSoundscape
(scripts/ui/map_soundscape.gd).

    python3 tools/audio/map_sounds.py --src /tmp/map_snd_src --fetch
    python3 tools/audio/map_sounds.py --src DIR forge crow_1     # only these ids
    python3 tools/audio/map_sounds.py --src DIR --sheet /tmp/s   # also a spectrogram per id

Needs numpy, scipy and ffmpeg (same as make_audio.py).
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
import synth  # noqa: E402
from synth import (SR, anvil, bandpass, bell, brown, choir2, crowd_shout, chains, exp_env, env_adsr,  # noqa: E402
                   fbm_curve, fire_crackle, highpass, limit, lowpass, measure, midi_hz, noise,
                   normalize_peak, reverb_ir, roar, rotate_to_quiet_join, saw, scrap_hit, sine,
                   soft_clip, whisper, wind, write_wav)

HERE = os.path.dirname(os.path.abspath(__file__))
MANIFEST = os.path.join(HERE, "map_sound_sources.json")
OUT_DIR = os.path.join(synth.OUT, "ambience", "map")
LOOP_LUFS = -22.0
SHOT_LUFS = -20.0
RATE = 32000
QUALITY = 0


# --- sources ------------------------------------------------------------------


def load_manifest():
    with open(MANIFEST) as f:
        return json.load(f)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def fetch(man, src):
    os.makedirs(src, exist_ok=True)
    for name, e in man["files"].items():
        path = os.path.join(src, name + os.path.splitext(e["path"])[1])
        if os.path.exists(path) and sha256(path) == e["sha256"]:
            continue
        url = man["mirror"] + e["path"]
        print("fetch", url, flush=True)
        with urllib.request.urlopen(url) as r, open(path, "wb") as f:
            f.write(r.read())
        got = sha256(path)
        if got != e["sha256"]:
            os.remove(path)
            sys.exit(f"{name}: SHA-256 {got} does not match the manifest")


class Sources:
    def __init__(self, man, src):
        self.man = man
        self.src = src
        self.cache = {}
        self.used = set()

    def __call__(self, name):
        """The named recording as mono float at SR, peak-normalised to -6 dBFS."""
        if name not in self.cache:
            e = self.man["files"][name]
            path = os.path.join(self.src, name + os.path.splitext(e["path"])[1])
            if not os.path.exists(path):
                sys.exit(f"missing {path}: run with --fetch")
            r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                               capture_output=True, check=True)
            x = np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64)
            x -= x.mean()
            self.cache[name] = normalize_peak(x, -6.0)
        self.used.add(name)
        return self.cache[name]


# --- circular building blocks ---------------------------------------------------


def resample(x, ratio):
    """Plays x `ratio` times faster (pitch and speed together, like a tape)."""
    n = max(2, int(round(len(x) / ratio)))
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def fit_loop(x, n):
    """A recording that already loops, nudged in speed so a whole number of its loops
    fills n samples exactly, then repeated."""
    k = max(1, int(round(n / len(x))))
    one = np.interp(np.linspace(0, len(x), n // k, endpoint=False), np.arange(len(x) + 1), np.append(x, x[0]))
    y = np.tile(one, k)
    return np.pad(y, (0, n - len(y)), mode="wrap")


def cross_loop(x, n, xf=0.6, start=0):
    """n samples of x from `start` (repeating x if it is short) with what follows the end
    cross-faded into the beginning (equal power), so the loop has no seam."""
    f = int(xf * SR)
    need = n + f
    reps = int(np.ceil((start + need) / len(x))) + 1
    y = np.tile(x, reps)[start:start + need]
    a = np.sin(np.linspace(0, np.pi / 2, f)) ** 2
    out = y[:n].copy()
    out[:f] = y[:f] * np.sqrt(a) + y[n:n + f] * np.sqrt(1 - a)
    return out


def cplace(buf, x, start, gain=1.0):
    """Adds x into buf from `start`, wrapping round the end."""
    n = len(buf)
    s = int(start) % n
    x = x[:n] * gain
    e = s + len(x)
    if e <= n:
        buf[s:e] += x
    else:
        buf[s:] += x[: n - s]
        buf[: e - n] += x[n - s:]


def creverb(x, sec=2.0, wet=0.3, tone=0.5, predelay=0.03):
    """Reverb as a circular convolution: the tail of the end rings over the start."""
    ir = reverb_ir(sec, tone, predelay)[:, 0]
    n = len(x)
    ir = ir[:n] if len(ir) > n else np.pad(ir, (0, n - len(ir)))
    y = np.real(np.fft.ifft(np.fft.fft(x) * np.fft.fft(ir)))
    return x * (1 - wet) + y * wet


def every(n, gap, jitter, first=0.0):
    """Start times (in samples) spread round a loop of n samples."""
    out, t = [], first
    while t < n / SR:
        out.append(int(t * SR))
        t += gap + synth.RNG.uniform(-jitter, jitter)
    return out


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def hiss(dur=0.9, vol=1.0):
    """A burst of steam from a valve."""
    n = int(dur * SR)
    x = highpass(noise(n), 2400) * env_adsr(n, 0.03, 0.15, 0.6, dur * 0.6)
    return lowpass(x, 6000) * vol


def flies(n, count=10, vol=1.0):
    """A swarm: thin buzzing saws that wander in pitch and come and go."""
    out = np.zeros(n)
    t = np.arange(n) / SR
    for _ in range(count):
        f0 = synth.RNG.uniform(170, 290)
        wob = 1 + 0.035 * np.sin(2 * np.pi * synth.RNG.uniform(5, 13) * t + synth.RNG.random() * 6)
        drift = 1 + 0.06 * (fbm_curve(n, 0.6) - 0.5)
        x = saw(f0 * wob * drift, n, synth.RNG.random())
        out += x * fbm_curve(n, synth.RNG.uniform(0.3, 0.9)) ** 2
    return bandpass(out, 300, 4000) * vol / np.sqrt(count)


def chitter(dur=0.5, vol=1.0, rate=34.0):
    """Mandibles: a fast run of dry clicks."""
    n = int(dur * SR)
    out = np.zeros(n)
    t = 0.0
    while t < dur - 0.01:
        k = int(synth.RNG.uniform(0.002, 0.005) * SR)
        c = bandpass(noise(k), 1800, 6000) * exp_env(k, 0.0015)
        synth.place(out, c, t * SR, synth.RNG.uniform(0.4, 1.0))
        t += 1.0 / rate * synth.RNG.uniform(0.6, 1.4)
    return out * np.sin(np.linspace(0, np.pi, n)) ** 0.5 * vol


def beeps(count=3, vol=1.0):
    """A vox-caster's chirps."""
    out = np.zeros(int(0.12 * count * SR + SR * 0.2))
    for i in range(count):
        k = int(synth.RNG.uniform(0.04, 0.08) * SR)
        f = synth.RNG.choice([1180, 1480, 1760, 1320])
        b = (sine(f, k) + 0.3 * np.sign(sine(f, k))) * env_adsr(k, 0.003, 0.01, 0.8, 0.01)
        synth.place(out, b, i * 0.11 * SR, 0.5)
    return bandpass(out, 700, 4500) * vol


def static(dur=0.4, vol=1.0):
    """Vox static: crackling noise in a narrow band."""
    n = int(dur * SR)
    x = bandpass(noise(n), 900, 3800) * (0.3 + 0.7 * (synth.RNG.random(n) < 0.08))
    return lowpass(x, 5000) * env_adsr(n, 0.01, 0.05, 0.8, dur * 0.4) * vol


def creak(dur=0.8, vol=1.0):
    """Twisted metal moving in the wind."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = synth.RNG.uniform(70, 140) * (1 + 0.25 * np.sin(np.pi * t / dur)) * (1 + 0.03 * np.sin(2 * np.pi * 23 * t))
    x = saw(f, n) * (0.5 + 0.5 * (synth.RNG.random(n) < 0.3))
    x = bandpass(x, 500, 2600) * env_adsr(n, 0.15, 0.2, 0.7, dur * 0.4)
    return x * vol


def pebbles(dur=0.7, vol=1.0):
    """Rubble trickling down."""
    n = int(dur * SR)
    out = np.zeros(n)
    for _ in range(int(dur * 22)):
        k = int(synth.RNG.uniform(0.004, 0.015) * SR)
        c = bandpass(noise(k), 900, 5000) * exp_env(k, 0.003)
        synth.place(out, c, synth.RNG.integers(0, n - k), synth.RNG.uniform(0.2, 1.0))
    return out * np.linspace(1, 0.2, n) * vol


def servo(dur=0.5, vol=1.0):
    """A servo-arm whirring up and down."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 380 + 520 * np.sin(np.pi * t / dur) ** 2
    x = saw(f, n) * 0.6 + saw(f * 2.01, n) * 0.3
    return bandpass(x, 400, 3000) * env_adsr(n, 0.04, 0.1, 0.8, 0.1) * vol


def hum(m, n, beat=0.4, vol=1.0):
    """A machine spirit's low hum: two detuned voices that beat slowly."""
    f = midi_hz(m)
    x = sine(f, n) + 0.5 * sine(f * 2, n) + 0.25 * saw(f * 1.005, n)
    x *= 0.75 + 0.25 * np.sin(2 * np.pi * beat * np.arange(n) / SR)
    return lowpass(x, 700) * vol


def chord_swell(ms, n, female=True, vowel="ah", vol=1.0):
    """Voices holding a chord and swelling: two overlapping halves, so it loops."""
    half = n // 2
    out = np.zeros(n)
    for start in (0, half):
        seg = np.zeros(int(n * 0.7))
        for m in ms:
            seg += choir2(m, len(seg) / SR, 1.0, vowel, voices=6, detune=9, attack=1.6, female=female, breath=0.03)
        seg *= np.sin(np.linspace(0, np.pi, len(seg))) ** 1.2
        cplace(out, seg, start - int(n * 0.1))
    return out * vol


def far(x, f=1600):
    """Muffles a sound as if heard across the plain."""
    return lowpass(x, f)


# --- the sounds ---------------------------------------------------------------
# Each takes the Sources and returns mono float. Loops return exactly their length.


def forge(S):
    n = int(10 * SR)
    y = fit_loop(lowpass(resample(S("machine_08"), 0.8), 2800), n) * 0.55
    y += fit_loop(lowpass(resample(S("engine"), 0.62), 900), n) * 0.45
    ev = np.zeros(n)
    for t in every(n, 2.1, 0.5, 0.4):     # a smith's double blow
        m = synth.RNG.uniform(71, 77)
        cplace(ev, lowpass(anvil(m, 1.0), 5000), t, 0.9)
        cplace(ev, lowpass(anvil(m + 0.3, 1.0), 4500), t + int(0.34 * SR), 0.6)
    for t in every(n, 4.3, 0.8, 1.6):
        cplace(ev, hiss(synth.RNG.uniform(0.6, 1.1)), t, 0.1)
    return creverb(y + creverb(ev, 1.6, 0.35), 1.2, 0.2)


def refinery(S):
    n = int(10 * SR)
    y = fit_loop(lowpass(resample(S("pump_01"), 0.72), 2400), n) * 0.6
    y += fit_loop(S("boiling"), n) * 0.9
    y += hum(31, n, 0.3, 0.5)
    ev = np.zeros(n)
    for t in every(n, 3.4, 0.9, 1.2):
        cplace(ev, hiss(synth.RNG.uniform(0.7, 1.4)), t, 0.09)
    return creverb(y + ev, 1.4, 0.25)


def engine(S):
    n = int(8 * SR)
    y = fit_loop(resample(S("engine"), 0.9), n) * 0.7
    y += fit_loop(lowpass(S("machine_02"), 3000), n) * 0.25
    ev = np.zeros(n)
    for t in every(n, 2.6, 0.8, 0.9):
        cplace(ev, lowpass(scrap_hit(1.0, 0.5), 3500), t, 0.4)
    return creverb(y + ev, 1.3, 0.25)


def holy(S):
    n = int(12 * SR)
    y = chord_swell([57, 60, 64], n, True, "ah", 1.0)
    y += chord_swell([45, 52], n, False, "oo", 0.5)
    y += lowpass(brown(n), 300) * 0.05
    return creverb(y, 3.2, 0.5, 0.5, 0.05)


def warp(S):
    n = int(10 * SR)
    y = fit_loop(resample(S("sf_weird"), 0.7), n) * 0.5
    y += fit_loop(lowpass(S("weird_03"), 4000), n) * 0.25
    t = np.arange(n) / SR
    d = saw(midi_hz(26), n) * 0.5 + saw(midi_hz(26) * (1.012 + 0.004 * np.sin(2 * np.pi * 0.2 * t)), n) * 0.5
    y += lowpass(d, 500) * 0.35
    y += cross_loop(whisper(13, 1.0, 4.5), n, 1.0) * 0.4
    return creverb(y, 3.0, 0.45)


def tomb(S):
    n = int(10 * SR)
    y = fit_loop(resample(S("sf_machine_02"), 0.6), n) * 0.45
    y += fit_loop(S("ambient_01"), n) * 0.5
    pulse = 0.55 + 0.45 * np.sin(2 * np.pi * 0.5 * np.arange(n) / SR) ** 2
    y += hum(28, n, 0.0, 0.6) * pulse
    ev = np.zeros(n)
    for t in every(n, 1.7, 0.6, 0.3):
        k = int(synth.RNG.uniform(0.05, 0.18) * SR)
        z = highpass(noise(k), 2500) * (synth.RNG.random(k) < 0.25) * exp_env(k, 0.05)
        cplace(ev, z, t, 0.35)
    return creverb(y + ev, 2.2, 0.35)


def plague(S):
    n = int(10 * SR)
    y = fit_loop(S("bubbles_02"), n) * 0.7
    y += fit_loop(resample(S("bubbles_1"), 0.75), n) * 0.5
    y += flies(n, 12, 0.35)
    ev = np.zeros(n)
    for t in every(n, 4.8, 1.0, 2.0):
        cplace(ev, lowpass(roar(synth.RNG.uniform(1.6, 2.4), 1.0, 26, 18), 700), t, 0.5)
    return creverb(y + ev, 1.6, 0.3)


def hive(S):
    n = int(10 * SR)
    y = fit_loop(lowpass(resample(S("bubbles_02"), 0.6), 1500), n) * 0.35
    ev = np.zeros(n)
    loud = [("snarl_1", 0.2), ("snarl_2", 2.8), ("snarl_3", 2.9), ("snarl_1", 5.0), ("snarl_3", 10.0)]   # where they snarl
    for i, t in enumerate(every(n, 3.3, 0.6, 0.5)):
        name, at = loud[i % len(loud)]
        a = int(at * SR)
        seg = S(name)[a:a + int(1.6 * SR)] * np.sin(np.linspace(0, np.pi, int(1.6 * SR))) ** 0.6
        cplace(ev, lowpass(resample(seg, synth.RNG.uniform(0.72, 0.85)), 2200), t, 0.8)
    for t in every(n, 1.3, 0.5, 0.9):
        cplace(ev, chitter(synth.RNG.uniform(0.3, 0.7), 1.0), t, 0.45)
    for t in every(n, 1.05, 0.0, 0.0):    # something vast breathing under the ground
        k = int(0.5 * SR)
        cplace(ev, sine(48 + 10 * np.exp(-np.arange(k) / SR / 0.08), k) * exp_env(k, 0.14), t, 0.4)
    return creverb(y + ev, 1.8, 0.35)


def cult(S):
    n = int(12 * SR)
    ev = np.zeros(n)
    chants = [S("chant_11"), S("chant_22")]
    for i, t in enumerate(every(n, 2.4, 0.4, 0.2)):
        x = resample(chants[i % 2], synth.RNG.uniform(0.82, 0.92))
        cplace(ev, lowpass(x, 2600), t, 0.6)
    y = cross_loop(whisper(14, 1.0, 5.0), n, 1.0) * 0.3
    y += lowpass(saw(midi_hz(33), n) * 0.5 + saw(midi_hz(33) * 1.008, n) * 0.5, 400) * 0.25
    return creverb(y + ev, 3.0, 0.5)


def camp(S):
    n = int(10 * SR)
    torch = lowpass(S("torch"), 3000)
    y = cross_loop(norm(torch), n, 0.8, int(20 * SR)) * 0.5
    hub = bandpass(brown(n + SR), 220, 900) * (0.4 + 0.6 * fbm_curve(n + SR, 1.2))
    y += cross_loop(hub, n, 0.5) * 0.3
    ev = np.zeros(n)
    for t in every(n, 3.1, 0.9, 0.7):
        cplace(ev, far(crowd_shout(synth.RNG.uniform(43, 49), synth.RNG.uniform(0.3, 0.5), 1.0, 6, "eh"), 1500), t, 0.35)
    for t in every(n, 2.3, 0.7, 1.4):
        cplace(ev, far(anvil(synth.RNG.uniform(82, 88), 1.0), 3000), t, 0.25)
    return creverb(y + ev, 1.4, 0.3)


def fire(S):
    n = int(8 * SR)
    y = cross_loop(norm(lowpass(S("torch"), 3000)), n, 0.8, int(50 * SR)) * 0.6
    y += cross_loop(norm(fire_crackle(9, 1.0, 10)), n, 0.5) * 0.5
    y += cross_loop(norm(lowpass(brown(n + SR), 180)), n, 0.5) * 0.4
    return y


def relay(S):
    n = int(8 * SR)
    y = fit_loop(S("sf_ambient_01"), n) * 0.6
    y += fit_loop(lowpass(S("machine_07"), 3500), n) * 0.3
    ev = np.zeros(n)
    for t in every(n, 2.6, 0.6, 0.4):
        cplace(ev, beeps(synth.RNG.integers(2, 5)), t, 0.35)
    for t in every(n, 3.7, 1.0, 2.1):
        cplace(ev, static(synth.RNG.uniform(0.25, 0.6)), t, 0.3)
    return creverb(y + ev, 1.0, 0.2)


def town_sororitas(S):
    n = int(12 * SR)
    y = chord_swell([53, 57, 60], n, True, "oo", 0.8)
    y += cross_loop(fire_crackle(13, 1.0, 9), n, 0.5) * 0.25
    ev = np.zeros(n)
    for t in every(n, 2.9, 0.8, 1.0):
        cplace(ev, far(anvil(synth.RNG.uniform(74, 79), 1.0), 2500), t, 0.2)
    return creverb(y + ev, 3.0, 0.45)


def town_space_marines(S):
    n = int(10 * SR)
    y = fit_loop(lowpass(resample(S("machine_08"), 0.7), 2000), n) * 0.45
    y += fit_loop(lowpass(resample(S("engine"), 0.55), 700), n) * 0.4
    y += hum(29, n, 0.25, 0.4)
    ev = np.zeros(n)
    for t in every(n, 2.2, 0.6, 0.6):
        cplace(ev, servo(synth.RNG.uniform(0.35, 0.7)), t, 0.3)
    for t in every(n, 3.4, 0.8, 1.7):
        cplace(ev, far(anvil(synth.RNG.uniform(68, 73), 1.0), 3000), t, 0.35)
    return creverb(y + ev, 1.8, 0.3)


def town_orks(S):
    n = int(10 * SR)
    y = fit_loop(resample(S("engine"), 1.25), n) * 0.35
    y += cross_loop(fire_crackle(11, 1.0, 12), n, 0.5) * 0.25
    ev = np.zeros(n)
    for t in every(n, 2.8, 0.9, 0.3):
        cplace(ev, far(crowd_shout(synth.RNG.uniform(38, 43), synth.RNG.uniform(0.5, 0.8), 1.0, 8, "ah"), 2000), t, 0.5)
    for t in every(n, 1.5, 0.6, 0.9):
        cplace(ev, lowpass(scrap_hit(1.0, 0.5), 4000), t, 0.35)
    return creverb(y + ev, 1.5, 0.3)


def town_chaos(S):
    n = int(12 * SR)
    ev = np.zeros(n)
    for i, t in enumerate(every(n, 3.0, 0.5, 0.0)):
        x = resample(S("chant_22" if i % 2 else "chant_11"), synth.RNG.uniform(0.7, 0.78))
        cplace(ev, lowpass(x, 2000), t, 0.55)
    g = lowpass(resample(S("gong"), 0.45), 1800)
    cplace(ev, g, int(5.5 * SR), 0.45)
    for t in every(n, 4.0, 1.0, 2.5):
        cplace(ev, chains(synth.RNG.uniform(0.6, 1.0), 1.0, 7), t, 0.25)
    t = np.arange(n) / SR
    y = lowpass(saw(midi_hz(26), n) * 0.5 + saw(midi_hz(26) * (1.015 + 0.006 * np.sin(2 * np.pi * t / 6)), n) * 0.5, 450) * 0.35
    y += cross_loop(whisper(13, 1.0, 5.5), n, 1.0) * 0.3
    return creverb(y + ev, 3.2, 0.5)


def bed_sludge(S):
    n = int(10 * SR)
    y = fit_loop(lowpass(S("bubbles_1"), 3000), n) * 0.6
    y += fit_loop(lowpass(resample(S("bubbles_02"), 0.65), 1800), n) * 0.6
    y += fit_loop(lowpass(S("boiling"), 2500), n) * 0.5
    return creverb(y, 1.5, 0.3)


def bed_crag(S):
    n = int(12 * SR)
    m = n + 2 * SR
    w = wind(m / SR, 1.0, 300, 1400, 0.18)
    whistle = bandpass(brown(m), 650, 820) * fbm_curve(m, 0.25) ** 2 * 2.0
    gust = lowpass(brown(m), 250) * fbm_curve(m, 0.1) * 0.5
    return cross_loop(norm(w) + norm(whistle) * 0.6 + norm(gust) * 0.5, n, 1.5)


def bed_ruin(S):
    n = int(12 * SR)
    m = n + 2 * SR
    y = cross_loop(norm(wind(m / SR, 1.0, 150, 900, 0.12)), n, 1.5)
    ev = np.zeros(n)
    for t in every(n, 3.6, 1.0, 1.0):
        cplace(ev, creak(synth.RNG.uniform(0.5, 1.1)), t, 0.35)
    for t in every(n, 5.0, 1.2, 3.1):
        cplace(ev, pebbles(synth.RNG.uniform(0.5, 0.9)), t, 0.4)
    return y + creverb(ev, 1.6, 0.4)


# one-offs


def crow(S, ratio, twice):
    x = S("crow")
    out = np.zeros(int(2.4 * SR))
    synth.place(out, resample(x, ratio), 0)
    if twice:
        synth.place(out, resample(x, ratio * 1.04), int(0.62 * SR), 0.8)
    return outdoors(out, 1.6, 0.22)


def bell_toll(S, m):
    n = int(5.5 * SR)
    out = np.zeros(n)
    synth.place(out, bell(m, 5.0, 1.0), 0)
    synth.place(out, lowpass(resample(S("bell_03"), 0.5), 4000), 0, 0.3)
    return outdoors(out, 3.0, 0.4)


def growl(S, name, at, dur, ratio):
    x = S(name)
    a = int(at * SR)
    seg = x[a:a + int(dur * SR)]
    seg = seg * env_adsr(len(seg), 0.05, 0.1, 1.0, dur * 0.35)
    out = np.zeros(int((dur / ratio + 1.2) * SR))
    synth.place(out, lowpass(resample(seg, ratio), 3200), 0)
    return outdoors(out, 1.5, 0.3)


def thunder(S, dur):
    n = int(dur * SR)
    rumble = lowpass(brown(n), 140) * fbm_curve(n, 2.5) * exp_env(n, dur / 3.5)
    body = synth.sweep_lowpass(noise(n), 900, 120, 12) * exp_env(n, dur / 6) * 0.3
    roll = np.zeros(n)
    for k in range(5):
        s = int(synth.RNG.uniform(0.1, dur * 0.6) * SR)
        b = lowpass(brown(n - s), 220) * exp_env(n - s, synth.RNG.uniform(0.3, 0.9))
        roll[s:] += b * synth.RNG.uniform(0.3, 0.8)
    x = norm(rumble) + norm(body) * 0.4 + norm(roll) * 0.6
    x *= env_adsr(n, 0.25, 0.1, 1.0, dur * 0.5)
    return outdoors(soft_clip(x, 1.4), 2.5, 0.3)


def outdoors(x, sec, wet):
    """Reverb for a one-off, with its tail kept (not folded)."""
    ir = reverb_ir(sec, 0.45, 0.04)[:, 0]
    from scipy import signal
    y = signal.fftconvolve(np.concatenate([x, np.zeros(len(ir))]), ir)[: len(x) + len(ir)]
    dry = np.concatenate([x, np.zeros(len(ir))])
    return synth.trim(dry * (1 - wet) + y * wet, -58)


LOOPS = {
    "forge": forge, "refinery": refinery, "engine": engine, "holy": holy, "warp": warp,
    "tomb": tomb, "plague": plague, "hive": hive, "cult": cult, "camp": camp, "fire": fire,
    "relay": relay, "town_sororitas": town_sororitas, "town_space_marines": town_space_marines,
    "town_orks": town_orks, "town_chaos": town_chaos,
    "bed_sludge": bed_sludge, "bed_crag": bed_crag, "bed_ruin": bed_ruin,
}

SHOTS = {
    "crow_1": lambda S: crow(S, 1.0, False),
    "crow_2": lambda S: crow(S, 0.9, True),
    "crow_3": lambda S: crow(S, 1.12, True),
    "bell_1": lambda S: bell_toll(S, 55),
    "bell_2": lambda S: bell_toll(S, 50),
    "growl_1": lambda S: growl(S, "snarl_1", 0.1, 1.8, 0.85),
    "growl_2": lambda S: growl(S, "snarl_2", 2.8, 1.4, 0.8),
    "growl_3": lambda S: growl(S, "snarl_3", 2.85, 1.8, 0.9),
    "growl_4": lambda S: growl(S, "howl", 0.0, 0.72, 0.7),
    "thunder_1": lambda S: thunder(S, 4.5),
    "thunder_2": lambda S: thunder(S, 6.0),
}


# --- writing ------------------------------------------------------------------


def write_mono_ogg(path, x, lufs, loop):
    """Like synth.write_ogg, mono and resampled to RATE: static gain to the loudness
    target, a peak limiter (run with the loop's end in front for loops), Vorbis."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = highpass(x, 35)
    with tempfile.TemporaryDirectory() as d:
        tmp = os.path.join(d, "in.wav")
        x = normalize_peak(x, -1.0)
        write_wav(tmp, x)
        now, _ = measure(tmp)
        x = x * 10 ** ((lufs - now) / 20)
        if loop:
            p = int(0.5 * SR)
            x = limit(np.concatenate([x[-p:], x]))[p:]
            x = rotate_to_quiet_join(x)
        else:
            x = synth.fade(limit(x), 0.0, 0.05)
        write_wav(tmp, x)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-ar", str(RATE), "-ac", "1",
                        "-c:a", "libvorbis", "-q:a", str(QUALITY), path], check=True)


def write_credits(man, used):
    lines = ["# Map sound credits", "",
             "The world map's sounds (`tools/audio/map_sounds.py`, decision 0044) are built from these",
             "recordings, mixed with sounds synthesised by `tools/audio/synth.py`. All are CC0 1.0",
             "(public domain): no credit is required, it is given anyway. This file is generated from",
             "`tools/audio/map_sound_sources.json`.", ""]
    packs = {}
    for name in sorted(used):
        packs.setdefault(man["files"][name]["pack"], []).append(os.path.basename(man["files"][name]["path"]))
    for pid in sorted(packs):
        p = man["packs"][pid]
        lines.append(f"- \"{p['title']}\" by {p['author']} ([source]({p['source']})) ([copy used]({man['via']}{pid})), "
                     f"[{p['licence']}]({p['licence_url']}): {', '.join(sorted(packs[pid]))}. "
                     "Changes: cut, re-pitched, filtered and mixed into loops.")
    with open(os.path.join(OUT_DIR, "CREDITS.md"), "w") as f:
        f.write("\n".join(lines) + "\n")


def sheet(path, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    name = os.path.splitext(os.path.basename(path))[0]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-lavfi",
                    "showspectrumpic=s=640x240:legend=0:scale=log", os.path.join(out_dir, name + ".png")], check=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", default="/tmp/map_snd_src", help="folder with the downloaded recordings")
    ap.add_argument("--fetch", action="store_true", help="download missing recordings (SHA-256 checked)")
    ap.add_argument("--sheet", help="also write a spectrogram of each sound into this folder")
    ap.add_argument("ids", nargs="*")
    a = ap.parse_args()
    man = load_manifest()
    if a.fetch:
        fetch(man, a.src)
    S = Sources(man, a.src)
    ids = a.ids or list(LOOPS) + list(SHOTS)
    for i, sid in enumerate(list(LOOPS) + list(SHOTS)):
        if sid not in ids:
            continue
        # every sound has its own dice, so building one alone gives the same file
        synth.RNG.bit_generator.state = np.random.default_rng(44000 + i).bit_generator.state
        loop = sid in LOOPS
        x = (LOOPS[sid] if loop else SHOTS[sid])(S)
        path = os.path.join(OUT_DIR, sid + ".ogg")
        write_mono_ogg(path, x, LOOP_LUFS if loop else SHOT_LUFS, loop)
        lufs, tp = measure(path)
        print(f"{sid:20s} {len(x) / SR:5.1f} s  {os.path.getsize(path) / 1024:6.1f} KB  {lufs:6.1f} LUFS  {tp:5.1f} dBTP", flush=True)
        if a.sheet:
            sheet(path, a.sheet)
    if not a.ids:
        # every recording the sounds use is credited (all ids were built, so S.used is whole)
        write_credits(man, S.used)


if __name__ == "__main__":
    main()
