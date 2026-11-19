"""DSP building blocks and instruments for the Crusade of Embers audio generator.

All audio is made from scratch with numpy/scipy (additive organ, detuned-saw choir
with formant filters, synthetic drums, noise-based weapons, convolution reverb with a
generated impulse response). Nothing is sampled, so it is ours to use.

Used by make_audio.py (entry point), music.py and sfx.py. Seeded, so reruns
give the same files.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
OUT = "assets/audio"
RNG = np.random.default_rng(40000)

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
    """Band-limited (PolyBLEP) saw from a phase accumulator; freq may be an array.

    The naive saw aliases badly above a few hundred Hz, which sounds like a harsh
    digital fizz on choirs and strings. PolyBLEP rounds off each wrap of the phase.
    """
    f = np.full(n, float(freq)) if np.isscalar(freq) else np.asarray(freq, dtype=np.float64)
    if vib is not None:
        f = f * vib
    dt = np.clip(f / SR, 1e-6, 0.5)
    ph = (phase + np.cumsum(dt)) % 1.0
    y = 2 * ph - 1
    lo = ph < dt
    t = ph[lo] / dt[lo]
    y[lo] -= t + t - t * t - 1
    hi = ph > 1 - dt
    t = (ph[hi] - 1) / dt[hi]
    y[hi] -= t * t + t + t + 1
    return y


def sine(freq, n, phase=0.0):
    f = np.full(n, freq) if np.isscalar(freq) else freq
    return np.sin(2 * np.pi * (phase + np.cumsum(f) / SR))


def place(buf, x, start, gain=1.0):
    s = int(start)
    if s < 0:
        x = x[-s:]
        s = 0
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


def fade(x, fin=0.0005, fout=0.02):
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


def measure(path):
    """Integrated loudness (LUFS) and true peak (dBTP) of a file, via ffmpeg ebur128."""
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True)
    txt = r.stderr[r.stderr.rfind("Summary:"):]
    lufs = float(txt.split("I:")[1].split("LUFS")[0])
    tp = float(txt.split("Peak:")[1].split("dBFS")[0])
    return lufs, tp


def limit(x, ceiling_db=-2.2, release=0.08):
    """Peak limiter with a short look-ahead, so loudness gain never clips."""
    c = 10 ** (ceiling_db / 20)
    mono = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    need = np.minimum(1.0, c / np.maximum(mono, 1e-9))
    la = int(0.004 * SR)
    # minimum over the look-ahead window, then smooth the recovery
    from scipy.ndimage import minimum_filter1d
    need = minimum_filter1d(need, size=2 * la + 1)
    g = 10 ** (signal.lfilter([1 - np.exp(-1 / (release * SR))], [1, -np.exp(-1 / (release * SR))], 20 * np.log10(need) - 0) / 20)
    g = np.minimum(g, need)
    return x * (g if x.ndim == 1 else g[:, None])


def rotate_to_quiet_join(x, window=0.08):
    """A loop is periodic, so it can start anywhere. Start it at the quietest zero
    crossing in the last `window` seconds before the bar line, so the file's first
    and last samples meet in a quiet spot instead of on a drum onset."""
    n = len(x)
    w = int(window * SR)
    mono = np.abs(x).max(axis=1) if x.ndim == 2 else np.abs(x)
    seg = mono[n - w:]
    # local loudness around each candidate (2 ms), plus the sample itself
    k = np.convolve(seg, np.ones(88) / 88, mode="same") + seg
    j = n - w + int(np.argmin(k))
    return np.concatenate([x[j:], x[:j]])


def write_ogg(path, x, lufs=-16.0, quality=3, loop=False):
    """Static gain to the loudness target (measured with EBU R128, not ffmpeg's
    dynamic loudnorm, whose moving gain would make a loop's two ends differ),
    a -2.2 dBFS peak limiter (Vorbis adds up to about 1.5 dB of overshoot), then OGG Vorbis."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        tmp = os.path.join(d, "in.wav")
        x = normalize_peak(x, -1.0)
        write_wav(tmp, x)
        now, _ = measure(tmp)
        x = x * 10 ** ((lufs - now) / 20)
        if loop:   # limit with the loop's end in front, so the join stays seamless
            P = int(0.5 * SR)
            x = limit(np.concatenate([x[-P:], x]))[P:]
            x = rotate_to_quiet_join(x)
        else:
            x = limit(x)
        write_wav(tmp, x)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)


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
    # Up to 9 kHz of harmonics (the first pass stopped at the 11th, which left low
    # horns with nothing above 1 kHz); upper ones open up as the note swells.
    for k in range(1, 40):
        if midi_hz(m) * k > 9000:
            break
        amp = (1 / k) * np.clip(e * 1.4 - (k - 1) * 0.035, 0, 1)
        if amp.max() <= 0:
            break
        out += amp * sine(f * k, n)
    rasp = bandpass(noise(n), 1500, 5000) * e * 0.03
    return soft_clip(out * 0.5 + rasp, 1.5) * e * vol * 0.6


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
    # hum, prime, tierce, quint, nominal and the upper partials that give a bell its
    # bright strike (the first pass stopped at 3.76x, so low bells had no top end)
    for ratio, amp, tau in [(0.5, 0.4, 2.5), (1, 1.0, 2.0), (1.19, 0.4, 1.4), (1.5, 0.3, 1.0), (2.0, 0.35, 0.9), (2.74, 0.2, 0.6), (3.76, 0.12, 0.4),
                            (5.04, 0.09, 0.3), (6.4, 0.07, 0.2), (8.2, 0.05, 0.14), (10.9, 0.035, 0.09)]:
        if f * ratio > 14000:
            continue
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




# --- second pass: mixing, mastering and more instruments ----------------------


def biquad(x, kind, f, gain_db=0.0, q=0.707):
    """RBJ cookbook biquad (low/high shelf, peaking) applied along axis 0."""
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f / SR
    cw, sw = np.cos(w), np.sin(w)
    alpha = sw / (2 * q)
    if kind == "peak":
        b = [1 + alpha * A, -2 * cw, 1 - alpha * A]
        a = [1 + alpha / A, -2 * cw, 1 - alpha / A]
    elif kind in ("lowshelf", "highshelf"):
        s = 1 if kind == "lowshelf" else -1
        sa = 2 * np.sqrt(A) * alpha
        b = [A * ((A + 1) - s * (A - 1) * cw + sa), s * 2 * A * ((A - 1) - s * (A + 1) * cw), A * ((A + 1) - s * (A - 1) * cw - sa)]
        a = [(A + 1) + s * (A - 1) * cw + sa, -s * 2 * ((A - 1) + s * (A + 1) * cw), (A + 1) + s * (A - 1) * cw - sa]
    else:
        raise ValueError(kind)
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0)


def compress(x, threshold_db=-18.0, ratio=2.5, attack=0.01, release=0.15, makeup=True, pre=None):
    """Feed-forward RMS compressor on a mono or stereo buffer (linked stereo).

    `pre` (samples) prepends the end of the buffer before detecting the level, so a
    loop's first beat is compressed as if the loop had already been playing.
    """
    mono = np.abs(x) if x.ndim == 1 else np.sqrt(np.mean(x ** 2, axis=1))
    if pre:
        mono = np.concatenate([mono[-pre:], mono])
    peak = np.max(np.abs(x)) + 1e-9
    lvl = mono / peak
    # one-pole RMS follower; attack and release smoothed in two passes
    ga = np.exp(-1.0 / (attack * SR))
    gr = np.exp(-1.0 / (release * SR))
    env = signal.lfilter([1 - ga], [1, -ga], lvl ** 2)
    env = np.sqrt(np.maximum(env, 1e-12))
    env = signal.lfilter([1 - gr], [1, -gr], env)
    lvl_db = 20 * np.log10(env + 1e-9)
    over = np.maximum(0, lvl_db - threshold_db)
    gain_db = -over * (1 - 1 / ratio)
    if pre:
        gain_db = gain_db[pre:]
    g = 10 ** (gain_db / 20)
    y = x * (g if x.ndim == 1 else g[:, None])
    if makeup:
        y = y / (np.max(np.abs(y)) + 1e-9) * peak
    return y


def widen(x, amount=1.2):
    if x.ndim == 1:
        return x
    mid = (x[:, 0] + x[:, 1]) * 0.5
    side = (x[:, 0] - x[:, 1]) * 0.5 * amount
    return np.stack([mid + side, mid - side], axis=1)


def master(y, low_db=-4.0, presence_db=4.5, air_db=4.0, comp=(-16.0, 2.2), width=1.15, loop=True, hp=28, sub_db=0.0):
    """Shared mix-bus chain: rumble cut, gentle tonal balance, glue compression, width.

    Replaces the first pass's "subtract 80% of everything under 180 Hz", which
    thinned out the drums and bass too much.
    """
    y = highpass(y.T, hp).T
    y = biquad(y, "lowshelf", 120, low_db, 0.7)
    if sub_db:   # extra cut under ~70 Hz for tracks built on drones and kicks
        y = biquad(y, "lowshelf", 70, sub_db, 0.7)
    y = biquad(y, "peak", 320, -1.5, 0.9)        # clear the boxy low-mids
    y = biquad(y, "peak", 2800, presence_db, 0.8)
    y = biquad(y, "highshelf", 7000, air_db, 0.7)
    y = lowpass(y.T, 14000).T   # nothing harsh at the very top
    y = compress(y, comp[0], comp[1], 0.015, 0.25, pre=int(0.5 * SR) if loop else None)
    return widen(y, width)


def hplace(buf, x, start, gain=1.0, jitter=0.006, vel=0.12):
    """place() with a little human timing and velocity spread."""
    place(buf, x, start + RNG.uniform(-jitter, jitter) * SR, gain * RNG.uniform(1 - vel, 1 + vel * 0.5))


def pluck(m, dur=2.0, vol=1.0, damp=0.996, bright=0.5):
    """Karplus-Strong plucked string (harp, lute), run as a single IIR comb."""
    n = int(dur * SR)
    f = midi_hz(m)
    N = max(2, int(SR / f))
    exc = lowpass(noise(N), 1500 + 7000 * bright)
    x = np.zeros(n)
    x[:N] = exc
    a = np.zeros(N + 2)
    a[0] = 1.0
    a[N] = -damp * 0.5
    a[N + 1] = -damp * 0.5
    y = signal.lfilter([1.0], a, x)
    return y / (np.max(np.abs(y)) + 1e-9) * vol * 0.5 * env_adsr(n, 0.001, 0.0, 1.0, 0.05)


def cymbal(dur=3.0, vol=1.0, swell=False):
    """Crash or (swell=True) a mallet roll that rises into the next downbeat."""
    n = int(dur * SR)
    x = highpass(noise(n), 4000, 2)
    ring = np.zeros(n)
    for f in [3150, 4230, 5370, 6820, 8110]:
        ring += sine(f * RNG.uniform(0.98, 1.02), n)
    x = x + 0.08 * ring
    if swell:
        e = np.linspace(0, 1, n) ** 2.5
        e[-int(0.02 * SR):] *= np.linspace(1, 0, int(0.02 * SR))
    else:
        e = exp_env(n, dur / 4) * (1 - np.exp(-np.arange(n) / (0.002 * SR)))
    return x * e * vol * 0.25


def timpani(m, dur=2.0, vol=1.0):
    """Tuned kettle drum: pitched membrane modes plus a soft mallet thump."""
    n = int(dur * SR)
    f = midi_hz(m)
    t = np.arange(n) / SR
    glide = 1 + 0.03 * np.exp(-t / 0.05)
    x = np.zeros(n)
    for r, a, tau in [(1.0, 1.0, 0.9), (1.5, 0.45, 0.6), (1.98, 0.3, 0.45), (2.44, 0.15, 0.3)]:
        x += a * sine(f * r * glide, n) * exp_env(n, tau * dur / 2)
    x += lowpass(noise(n), 900) * exp_env(n, 0.02) * 0.6
    return x * vol * 0.6


def timpani_roll(m, dur=2.0, vol=1.0, crescendo=True):
    n = int(dur * SR)
    out = np.zeros(n + int(2 * SR))
    k, t = 0, 0.0
    while t < dur:
        g = (0.25 + 0.75 * t / dur) if crescendo else 1.0
        place(out, timpani(m, 1.2, vol * g * RNG.uniform(0.7, 1.0)), t * SR)
        t += RNG.uniform(0.055, 0.075)
        k += 1
    return out


def taiko(vol=1.0, low=True):
    return drum(1.4, 110 if low else 170, 42 if low else 80, 0.45 if low else 0.25, vol, 0.45)


def tom(m, vol=1.0):
    f = midi_hz(m)
    return drum(0.7, f * 1.6, f, 0.18, vol, 0.25)


def low_strings(m, dur, vol=1.0, staccato=True):
    """Bowed low strings; staccato for ostinatos, with a little bow noise."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    mix = sum(saw(midi_hz(m) * 2 ** (RNG.uniform(-10, 10) / 1200), n, RNG.random()) for _ in range(3)) / 3
    e = env_adsr(n, 0.008 if staccato else 0.15, 0.08, 0.35 if staccato else 0.8, min(0.06 if staccato else 0.4, dur * 0.4))
    bright = 600 + 2200 * (e if staccato else 0.6)
    y = lowpass(mix, 1600) * 0.6 + lowpass(mix, 500) * 0.6
    bow = bandpass(noise(n), 1500, 5000) * exp_env(n, 0.03) * 0.12
    return (y * e + bow) * vol * 0.6


def strings_ens(m, dur, vol=1.0, attack=0.25, bright=2200):
    """Wider string section than strings(): eight players, slow vibrato, bow swell."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    mix = np.zeros(n)
    for _ in range(8):
        vib = 1 + 0.0045 * np.sin(2 * np.pi * RNG.uniform(4.6, 5.8) * t + RNG.random() * 6) * np.clip(t / 0.5, 0, 1)
        mix += saw(midi_hz(m) * 2 ** (RNG.uniform(-9, 9) / 1200), n, RNG.random(), vib)
    mix /= 8
    mix = lowpass(mix, bright, 2) * 0.7 + lowpass(mix, bright * 0.4, 2) * 0.5
    return mix * env_adsr(n, attack, 0.2, 0.85, min(0.7, dur * 0.4)) * vol * 0.5


FEMALE = {"ah": [(800, 160), (1150, 170), (2900, 260)], "oo": [(350, 90), (700, 120), (2700, 220)], "eh": [(600, 120), (2100, 170), (2900, 240)]}


def choir2(m, dur, vol=1.0, vowel="ah", voices=8, detune=10, attack=0.4, female=False, sour=0.0, breath=0.045):
    """choir() with gender-correct formants and more voices for a fuller section."""
    table = FEMALE if female else VOWELS
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = midi_hz(m)
    mix = np.zeros(n)
    for v in range(voices):
        cents = RNG.uniform(-detune, detune)
        depth = RNG.uniform(0.004, 0.008) * np.clip((t - 0.25) / 0.6, 0, 1)
        vib = 1 + depth * np.sin(2 * np.pi * RNG.uniform(4.6, 5.8) * t + RNG.random() * 6)
        bend = 1.0
        if sour:
            bend = 2 ** ((sour * np.clip((t - dur * 0.4) / (dur * 0.6), 0, 1) * RNG.uniform(-1, 1)) / 12)
        mix += saw(f * 2 ** (cents / 1200) * bend, n, RNG.random(), vib)
    mix /= voices
    form = np.zeros(n)
    for (fc, bw), g in zip(table[vowel], [1.0, 0.55, 0.3]):
        form += g * bandpass(mix, max(60, fc - bw), fc + bw)
    air = bandpass(noise(n), 2500, 7000) * breath
    e = env_adsr(n, attack, 0.2, 0.85, min(0.8, dur * 0.4))
    return (form * 1.6 + air) * e * vol


def whisper(dur=2.0, vol=1.0, rate=7.0):
    """Unvoiced syllables: noise through hopping vowel formants. Reads as whispering."""
    n = int(dur * SR)
    out = np.zeros(n)
    t = 0.0
    nz = noise(n)
    while t < dur - 0.1:
        syl = RNG.uniform(0.6, 1.4) / rate
        a, b = int(t * SR), min(n, int((t + syl) * SR))
        seg = nz[a:b]
        vw = list(VOWELS.values())[RNG.integers(0, 3)]
        s = np.zeros(len(seg))
        for (fc, bw), g in zip(vw, [0.6, 1.0, 0.8]):
            s += g * bandpass(seg, max(200, fc * 1.3 - bw), fc * 1.3 + bw * 2)
        s += 0.4 * bandpass(seg, 4000, 8000) * (RNG.random() < 0.35)   # "s" and "sh"
        s *= np.sin(np.linspace(0, np.pi, len(seg))) ** 1.5
        out[a:b] += s
        t += syl + (RNG.uniform(0.1, 0.5) if RNG.random() < 0.25 else 0)
    return out * vol * 0.8


def roar(dur=1.2, vol=1.0, pitch=40, growl=30):
    """A throaty beast or crowd roar: low saw with growl AM, formants and grit."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = midi_hz(pitch) * (1 + 0.15 * np.sin(np.pi * t / dur)) * (1 + 0.02 * noise(n).cumsum() / np.sqrt(n))
    x = saw(f, n) + 0.6 * saw(f * 1.5, n)
    x *= 0.6 + 0.4 * np.sin(2 * np.pi * growl * t) * fbm_curve(n, 4)
    form = bandpass(x, 400, 900) + 0.6 * bandpass(x, 1100, 1800) + 0.4 * bandpass(noise(n), 1500, 4000) * 0.5
    return soft_clip(form * 2.0, 2.5) * env_adsr(n, 0.08, 0.2, 0.8, dur * 0.4) * vol * 0.5


def crowd_shout(m=45, dur=0.45, vol=1.0, people=10, vowel="eh"):
    """Many short shouted syllables at slightly different times ("Hey!", "WAAAGH!")."""
    out = np.zeros(int((dur + 0.3) * SR))
    for _ in range(people):
        v = roar(dur * RNG.uniform(0.7, 1.1), 1.0, m + RNG.uniform(-5, 5), RNG.uniform(20, 45))
        place(out, v, RNG.uniform(0, 0.06) * SR, RNG.uniform(0.4, 1.0) / np.sqrt(people))
    place(out, choir(m + 12, dur, 0.8, vowel, voices=people, detune=60, attack=0.02), 0)
    return out * vol


def chains(dur=1.0, vol=1.0, links=10):
    out = np.zeros(int((dur + 0.3) * SR))
    for k in range(links):
        n = int(0.12 * SR)
        x = np.zeros(n)
        for f in RNG.uniform(2500, 7500, 4):
            x += sine(f, n) * exp_env(n, RNG.uniform(0.01, 0.04))
        x += bandpass(noise(n), 3000, 9000) * exp_env(n, 0.003)
        place(out, x, (k / links * dur + RNG.uniform(0, 0.05)) * SR, RNG.uniform(0.3, 1.0))
    return out * vol * 0.5


def anvil(m=79, vol=1.0):
    n = int(1.5 * SR)
    f = midi_hz(m)
    x = sum(a * sine(f * r, n) * exp_env(n, tau) for r, a, tau in [(1, 1, 0.5), (2.76, 0.6, 0.3), (5.4, 0.4, 0.15), (8.9, 0.2, 0.08)])
    return (x * 0.3 + bandpass(noise(n), 2000, 8000) * exp_env(n, 0.004)) * vol


def fire_crackle(dur, vol=1.0, density=18):
    n = int(dur * SR)
    out = lowpass(brown(n), 400) * 0.25
    for _ in range(int(dur * density)):
        k = int(RNG.uniform(0.002, 0.012) * SR)
        c = highpass(noise(k), 1500) * exp_env(k, 0.002)
        place(out, c, RNG.integers(0, n), RNG.uniform(0.1, 0.8))
    return out * vol


def wind(dur, vol=1.0, lo=150, hi=900, rate=0.12):
    n = int(dur * SR)
    return bandpass(brown(n), lo, hi) * (0.3 + 0.7 * fbm_curve(n, rate)) * vol


def organ_chord(ms, dur, vol=1.0, bright=1.0, spread=0.3):
    out = None
    for k, m in enumerate(ms):
        p = pan(organ(m, dur, vol, bright), (k - (len(ms) - 1) / 2) * spread)
        out = p if out is None else out + p
    return out


def explosion(dur=1.6, vol=1.0):
    n = int(dur * SR)
    x = sweep_lowpass(noise(n), 4000, 150, 16) * exp_env(n, dur / 4)
    x += sine(40 + 30 * np.exp(-np.arange(n) / SR / 0.1), n) * exp_env(n, dur / 5) * 1.2
    x += lowpass(brown(n), 500) * exp_env(n, dur / 3) * 0.6
    return soft_clip(x, 2.0) * vol


def mix(*xs):
    """Sums buffers of different lengths (all mono or all stereo), padding the short ones."""
    n = max(len(x) for x in xs)
    out = np.zeros((n,) + xs[0].shape[1:])
    for x in xs:
        out[: len(x)] += x
    return out


def drone_voice(m, n, vol=1.0):
    """A drone that small speakers can still hear: the fundamental plus strong 2nd
    to 5th harmonics (band-limited saw, low-passed), slowly breathing."""
    f = midi_hz(m)
    x = saw(f, n) * 0.6 + saw(f * 1.003, n) * 0.4
    x = lowpass(x, min(1400, f * 10))
    return x * vol


def air_layer(n, vol=1.0, rate=0.3):
    """Soft high noise that breathes, for 'air' above 6 kHz in dark tracks."""
    return bandpass(noise(n), 6000, 11000, 2) * (0.4 + 0.6 * fbm_curve(n, rate)) * vol
