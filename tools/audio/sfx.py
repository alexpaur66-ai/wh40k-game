"""Sound effects for Crusade of Embers. Each sfx_<id>() returns one variant; the
SFX table at the bottom says how many variants to render and at what peak level.
"""
from synth import *  # noqa: F401,F403

def jit(v, amt=0.1):
    return v * RNG.uniform(1 - amt, 1 + amt)


def sfx_ui_click():
    """Heavy metal toggle: a bright 1-5 kHz snap that small speakers reproduce,
    a short metallic ping, and only a touch of low body."""
    n = int(0.09 * SR)
    snap = bandpass(noise(n), 1200, 5000) * exp_env(n, 0.003) * 1.2
    ping = (sine(jit(2300, 0.05), n) * 0.5 + sine(jit(3450, 0.05), n) * 0.25) * exp_env(n, 0.018)
    body = sine(jit(220), n) * exp_env(n, 0.012) * 0.25
    return snap + ping + body


def sfx_march():
    n = int(0.25 * SR)
    x = lowpass(noise(n), jit(600, 0.2)) * exp_env(n, 0.03) + sine(jit(70), n) * exp_env(n, 0.05) * 0.6
    x += bandpass(noise(n), 2000, 6000) * exp_env(n, 0.01) * 0.5   # armour clink
    x += sum(sine(f, n) * exp_env(n, 0.03) for f in RNG.uniform(1800, 4200, 3)) * 0.12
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
    """A snapping crack-and-zap: a fast falling tone from 6 kHz plus a bright crack."""
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    f = 5500 * np.exp(-t / 0.035) + 350
    zap = sine(f, n) * exp_env(n, 0.07) * 0.6 + saw(f * 0.5, n) * exp_env(n, 0.03) * 0.2
    return zap + bandpass(noise(n), 2500, 10000) * exp_env(n, 0.006) * 0.8 + sine(jit(160), n) * exp_env(n, 0.02) * 0.3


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


HIT_AT = 0.012   # impact sounds put their transient this many seconds in


def sfx_blade():
    """The scene plays melee sounds at the moment of impact, so the hit comes first
    (12 ms in, after a sliver of swish) and the ring and scrape follow."""
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    k = int(HIT_AT * SR)
    whoosh = bandpass(noise(n), 800, 4000) * np.clip(t / HIT_AT, 0, 1) * np.exp(-np.maximum(0, t - HIT_AT) / 0.05)
    m = n - k
    hit = sine(jit(900), m) * exp_env(m, 0.08) * 0.3 + sine(jit(2700), m) * exp_env(m, 0.05) * 0.15
    hit += bandpass(noise(m), 300, 6000) * exp_env(m, 0.03)
    out = whoosh * 0.4
    out[k:] += hit
    return out


def sfx_choppa():
    x = sfx_blade()
    n = len(x)
    thud = sine(jit(80), n) * exp_env(n, 0.06)
    thud = np.roll(thud, int(HIT_AT * SR))
    thud[: int(HIT_AT * SR)] = 0
    return soft_clip(x * 1.3 + thud, 2.0)


def sfx_claw():
    n = int(0.5 * SR)
    x = np.zeros(n)
    for k in range(3):
        sl = bandpass(noise(int(0.12 * SR)), 2000, 7000) * env_adsr(int(0.12 * SR), 0.01, 0.03, 0.5, 0.06)
        place(x, sl, k * 0.07 * SR, 0.7)
    return x + bandpass(noise(n), 200, 1200) * exp_env(n, 0.04) * 0.6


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
    crack += bandpass(noise(n), 2000, 9000) * exp_env(n, 0.02) * 2.0
    boom = lowpass(noise(n), 400) * exp_env(n, 0.35) * 1.4 + sine(45, n) * exp_env(n, 0.3)
    return soft_clip(crack + boom, 2.0)


def sfx_explosion():
    return explosion(jit(1.6))


def sfx_stomp():
    n = int(0.8 * SR)
    x = drum(0.8, 90, 35, 0.2, 1.0, 0.5) + bandpass(noise(n), 300, 2000) * exp_env(n, 0.06) * 0.5
    servo = sine(jit(220) + 80 * np.sin(np.linspace(0, 6, n)), n) * env_adsr(n, 0.1, 0.1, 0.4, 0.3) * 0.1
    clank = sum(sine(f, n) * exp_env(n, RNG.uniform(0.04, 0.12)) for f in RNG.uniform(700, 3500, 4)) * 0.2
    return x + servo + clank + bandpass(noise(n), 2000, 7000) * exp_env(n, 0.01) * 0.4


WARP_LEAD = 0.25   # warp_blast's short reversed swell before the blast


def sfx_warp_blast():
    bl = bell(jit(76, 0.03), WARP_LEAD + 0.05, 1.0, detuned=True)
    rev = bl[::-1] * np.linspace(0, 1, len(bl)) ** 2
    out = np.zeros(int(1.5 * SR))
    place(out, rev, 0)
    t = np.arange(int(1.0 * SR)) / SR
    drop = sine(120 * np.exp(-t / 0.3) + 30, len(t)) * exp_env(len(t), 0.3)
    crack = bandpass(noise(len(t)), 500, 7000) * exp_env(len(t), 0.06) * 1.3
    place(out, drop + crack, int(WARP_LEAD * SR))
    return out


def sfx_death():
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    groan = choir(jit(45, 0.05), 0.6, 1.0, "oo", voices=3, detune=30, attack=0.02)
    groan *= np.exp(-t / 0.25)
    # the body hits the ground first (the scene plays this on the killing blow),
    # the groan trails after it
    fall = lowpass(noise(n), 900) * exp_env(n, 0.05) + sine(jit(90), n) * exp_env(n, 0.06) * 0.6
    fall = np.roll(fall, int(HIT_AT * SR))
    fall[: int(HIT_AT * SR)] = 0
    groan = np.roll(groan, int(0.06 * SR))
    groan[: int(0.06 * SR)] = 0
    return groan * 0.6 + fall * 0.9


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
    """A deep cathedral bell: the low toll, a brighter bell an octave and a fifth up
    for the strike, and the clapper's metallic hit."""
    n = int(3.0 * SR)
    x = bell(jit(45, 0.02), 3.0, 0.9)
    x[:n] += bell(64, 3.0, 0.25)[:n]
    x[:n] += bandpass(noise(n), 1500, 7000) * exp_env(n, 0.015) * 0.5
    return x


# --- second pass: UI, map, stronghold and more weapons -------------------------


def sfx_ui_hover():
    n = int(0.04 * SR)
    return sine(jit(2600), n) * exp_env(n, 0.006) * 0.3 + highpass(noise(n), 3000) * exp_env(n, 0.002) * 0.5


def _thud(n, f=90, tau=0.05):
    return lowpass(noise(n), 300) * exp_env(n, tau) + sine(jit(f), n) * exp_env(n, tau * 1.4) * 0.8


def _rustle(dur, vol=1.0):
    n = int(dur * SR)
    return bandpass(noise(n), 1800, 6500) * fbm_curve(n, 30) ** 2 * env_adsr(n, 0.02, 0.05, 0.8, dur * 0.4) * vol


def sfx_ui_open():
    buf = np.zeros(int(0.7 * SR))
    place(buf, _rustle(0.25, 0.35), 0)
    place(buf, _thud(int(0.4 * SR), 85, 0.05), 0.12 * SR)
    return buf


def sfx_ui_close():
    buf = np.zeros(int(0.5 * SR))
    place(buf, _rustle(0.12, 0.25), 0)
    place(buf, _thud(int(0.35 * SR), 75, 0.04), 0.06 * SR, 0.8)
    return buf


def sfx_ui_deny():
    n = int(0.45 * SR)
    x = sine(jit(105, 0.03), n) * exp_env(n, 0.09) + 0.5 * sine(jit(167, 0.03), n) * exp_env(n, 0.06)
    x += bandpass(noise(n), 400, 1800) * exp_env(n, 0.012) * 0.8
    x += (sine(jit(1320, 0.03), n) * 0.3 + sine(jit(2210, 0.03), n) * 0.2) * exp_env(n, 0.03)   # iron, for small speakers
    return soft_clip(x, 1.5)


def sfx_ui_save():
    buf = np.zeros(int(1.3 * SR))
    n = int(0.7 * SR)
    scratch = bandpass(noise(n), 2500, 8000) * (fbm_curve(n, 25) ** 3) * env_adsr(n, 0.02, 0.1, 0.8, 0.1)
    place(buf, scratch, 0, 0.6)
    place(buf, _thud(int(0.5 * SR), 120, 0.03), 0.85 * SR)
    place(buf, bandpass(noise(int(0.1 * SR)), 300, 1500) * exp_env(int(0.1 * SR), 0.01), 0.85 * SR, 0.5)
    return buf


def _servo(dur, f0=280, f1=520, vol=0.2):
    n = int(dur * SR)
    f = np.linspace(f0, f1, n) * (1 + 0.01 * np.sin(np.linspace(0, 40, n)))
    x = sine(f, n) + 0.4 * sine(2 * f, n) + 0.2 * saw(3 * f, n)
    return lowpass(x, 3000) * env_adsr(n, 0.05, 0.05, 0.8, dur * 0.4) * vol


def _clank(vol=1.0):
    n = int(0.3 * SR)
    x = sum(sine(f, n) * exp_env(n, RNG.uniform(0.03, 0.1)) for f in RNG.uniform(600, 3200, 4)) * 0.3
    return (x + bandpass(noise(n), 800, 5000) * exp_env(n, 0.01)) * vol


def sfx_hero_select():
    buf = np.zeros(int(0.7 * SR))
    place(buf, _clank(0.7), 0)
    place(buf, _servo(0.4, jit(260), jit(480)), 0.05 * SR)
    place(buf, _clank(0.4), 0.3 * SR)
    return buf


def sfx_march_orks():
    n = int(0.35 * SR)
    x = lowpass(noise(n), jit(450, 0.2)) * exp_env(n, 0.04) * 1.2 + sine(jit(55), n) * exp_env(n, 0.07)
    x += scrap_hit(0.35, 0.35)[:n]
    return x


def sfx_march_chaos():
    buf = np.zeros(int(0.5 * SR))
    place(buf, sfx_march(), 0)
    place(buf, chains(0.25, 0.5, 4), 0.03 * SR)
    return buf


def _steps(buf, count, spacing, start=0.0, step=None):
    for k in range(count):
        place(buf, (step or sfx_march)(), (start + k * spacing + RNG.uniform(0, 0.03)) * SR, 0.7)


def sfx_recruit_sororitas():
    buf = np.zeros(int(1.8 * SR))
    _steps(buf, 6, 0.14)
    for m in [64, 67, 71]:
        place(buf, choir2(m, 1.0, 0.25, "ah", female=True, voices=6, attack=0.08), 0.7 * SR)
    place(buf, bell(76, 1.2, 0.2), 0.7 * SR)
    return buf


def sfx_recruit_space_marines():
    buf = np.zeros(int(1.6 * SR))
    _steps(buf, 5, 0.18, step=lambda: sfx_march() * 1.2 + np.pad(_servo(0.15, 300, 380, 0.1), (0, int(0.1 * SR)))[: int(0.25 * SR)])
    place(buf, _clank(1.0), 1.0 * SR)
    place(buf, _clank(0.8), 1.02 * SR)
    place(buf, brass(48, 0.5, 0.3), 1.05 * SR)
    return buf


def sfx_recruit_orks():
    buf = np.zeros(int(1.8 * SR))
    for k in range(4):
        place(buf, roar(0.25, 0.4, RNG.uniform(36, 44), 30), (k * 0.15) * SR)
    place(buf, crowd_shout(42, 0.9, 1.0, people=12, vowel="ah"), 0.55 * SR)
    return buf


def sfx_recruit_chaos():
    buf = np.zeros(int(1.8 * SR))
    _steps(buf, 4, 0.22)
    place(buf, chains(1.2, 0.8, 10), 0.1 * SR)
    place(buf, whisper(1.2, 0.5, 9), 0.3 * SR)
    return buf


def sfx_hire():
    buf = np.zeros(int(1.6 * SR))
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    creak = bandpass(saw(180 + 60 * np.sin(2 * np.pi * 1.3 * t), n) * (0.5 + 0.5 * fbm_curve(n, 40)), 300, 2500)
    place(buf, creak * env_adsr(n, 0.05, 0.1, 0.7, 0.2) * 0.4, 0)
    place(buf, _thud(int(0.3 * SR), 70, 0.04), 0.55 * SR, 0.7)
    _steps(buf, 3, 0.2, 0.7)
    n = int(0.4 * SR)
    whoosh = bandpass(noise(n), 300, 2000) * np.sin(np.linspace(0, np.pi, n)) ** 2
    place(buf, whoosh, 1.15 * SR, 0.5)
    return buf


def sfx_transfer():
    buf = np.zeros(int(0.6 * SR))
    place(buf, _clank(0.8), 0)
    place(buf, _rustle(0.15, 0.3), 0.08 * SR)
    place(buf, _clank(0.5), 0.2 * SR)
    return buf


def sfx_pickup():
    buf = np.zeros(int(1.2 * SR))
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    creak = bandpass(saw(140 + 120 * t / 0.4, n) * (0.5 + 0.5 * fbm_curve(n, 50)), 400, 2500)
    place(buf, creak * env_adsr(n, 0.03, 0.05, 0.8, 0.1) * 0.35, 0)
    for k in range(6):
        place(buf, _clank(0.35), (0.4 + k * 0.07 + RNG.uniform(0, 0.03)) * SR)
    place(buf, sfx_gold(), 0.5 * SR, 0.6)
    return buf


def sfx_shrine():
    buf = np.zeros(int(2.6 * SR))
    for m in [57, 64, 69]:
        place(buf, choir2(m, 2.2, 0.3, "ah", female=m > 60, voices=6, attack=0.8), 0)
    for k in range(8):
        place(buf, bell(81 + [0, 3, 7, 12][k % 4], 1.5, 0.12), (0.6 + k * 0.12) * SR)
    return buf


def sfx_lair_zombies():
    buf = np.zeros(int(1.8 * SR))
    for k in range(5):
        g = choir(RNG.uniform(38, 46), RNG.uniform(0.8, 1.3), 0.5, "oo", voices=3, detune=40, attack=0.2, sour=1.5)
        g *= 0.6 + 0.4 * fbm_curve(len(g), 8)
        place(buf, g, RNG.uniform(0, 0.5) * SR, 0.5)
    n = int(1.5 * SR)
    shuffle = lowpass(noise(n), 900) * fbm_curve(n, 6) ** 3 * 0.5
    place(buf, shuffle, 0.1 * SR)
    return buf


def sfx_lair_genestealers():
    buf = np.zeros(int(1.6 * SR))
    for k in range(14):
        n = int(0.03 * SR)
        place(buf, bandpass(noise(n), 2500, 8000) * exp_env(n, 0.004), (k * 0.05 + RNG.uniform(0, 0.03)) * SR, RNG.uniform(0.3, 0.8))
    n = int(0.9 * SR)
    hiss = highpass(noise(n), 3500) * env_adsr(n, 0.15, 0.1, 0.7, 0.4)
    hiss += bandpass(noise(n), 1200, 2400) * env_adsr(n, 0.15, 0.1, 0.5, 0.4) * 0.4
    place(buf, hiss * 0.6, 0.6 * SR)
    return buf


def sfx_lair_necrons():
    buf = np.zeros(int(1.8 * SR))
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    f = 55 * (1 + t / 1.6)
    hum = saw(f, n) * 0.5 + sine(f * 2, n) * 0.3
    hum = lowpass(hum, 1200) * env_adsr(n, 0.4, 0.2, 0.8, 0.3) * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 9 * t)))
    place(buf, hum * 0.6, 0)
    for k in range(4):
        place(buf, _clank(0.5), (0.3 + k * 0.32) * SR)
        place(buf, sine(880, int(0.1 * SR)) * exp_env(int(0.1 * SR), 0.03) * 0.2, (0.3 + k * 0.32) * SR)
    return buf


def sfx_melta():
    n = int(1.0 * SR)
    t = np.arange(n) / SR
    whine = sine(600 + 2400 * (t / 0.35) ** 2, n) * np.clip(1 - (t - 0.35) / 0.05, 0, 1) * np.clip(t / 0.35, 0, 1) * 0.35
    hiss = highpass(noise(n), 2500) * np.clip((t - 0.3) / 0.03, 0, 1) * exp_env(n, 0.5) * np.exp(-np.maximum(0, t - 0.35) / 0.25)
    crack = np.zeros(n)
    k = int(0.36 * SR)
    crack[k:] = (bandpass(noise(n - k), 300, 4000) * exp_env(n - k, 0.04) + sine(70, n - k) * exp_env(n - k, 0.1)) * 1.3
    return soft_clip(whine + hiss * 0.7 + crack, 1.8)


def sfx_plasma():
    n = int(0.8 * SR)
    t = np.arange(n) / SR
    charge = sine(300 + 1800 * t / 0.15, n) * (t < 0.15) * (t / 0.15) * 0.25
    k = int(0.15 * SR)
    m = n - k
    tt = np.arange(m) / SR
    zap = saw(1400 * np.exp(-tt / 0.06) + 120, m) * exp_env(m, 0.1)
    zap = lowpass(zap, 5000) * 0.7 + bandpass(noise(m), 1500, 6000) * exp_env(m, 0.05) * 0.8
    zap += sine(55, m) * exp_env(m, 0.12)
    crackle = np.zeros(m)
    for _ in range(12):
        j = RNG.integers(0, m // 2)
        crackle[j:j + 60] += RNG.uniform(-1, 1)
    out = charge.copy()
    out[k:] += soft_clip(zap, 1.6) + highpass(crackle, 2000) * 0.3
    return out


def sfx_battle_start_sororitas():
    buf = np.zeros(int(3.2 * SR))
    place(buf, bell(52, 3.0, 0.7), 0)
    for m in [64, 67, 71, 76]:
        place(buf, choir2(m, 2.4, 0.3, "ah", female=True, voices=8, attack=0.08), 0.3 * SR)
    place(buf, organ_chord([40, 47, 52], 2.4, 0.5, 1.2).mean(axis=1), 0.3 * SR)
    place(buf, timpani(28, 2.0, 0.9), 0.3 * SR)
    return buf


def sfx_battle_start_orks():
    buf = np.zeros(int(3.2 * SR))
    for k in range(4):
        place(buf, drum(0.9, 110, 45, 0.3, 0.9, 0.4), k * 0.18 * SR)
    place(buf, crowd_shout(40, 1.8, 1.0, people=18, vowel="ah"), 0.7 * SR)
    place(buf, drum(1.5, 90, 38, 0.6, 1.0, 0.4), 0.72 * SR)
    return buf


def sfx_battle_start_chaos():
    buf = np.zeros(int(3.2 * SR))
    bl = bell(70, 1.6, 1.0, detuned=True)
    place(buf, bl[::-1] * np.linspace(0, 1, len(bl)) ** 3, 0)
    place(buf, roar(1.8, 1.0, 28, 22), 1.5 * SR)
    place(buf, drum(2.0, 70, 32, 0.9, 1.0, 0.1), 1.55 * SR)
    place(buf, whisper(2.0, 0.4), 0.2 * SR)
    return buf



def sfx_rokkit():
    """Ork rokkit: a sputtering launch, a ragged whoosh, a boom."""
    buf = np.zeros(int(1.6 * SR))
    n = int(0.15 * SR)
    place(buf, soft_clip(lowpass(noise(n), 2500) * exp_env(n, 0.04) * 1.5 + sine(80, n) * exp_env(n, 0.05), 2.0), 0)
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    whoosh = bandpass(noise(n), 600, 4000) * (0.4 + 0.6 * fbm_curve(n, 25)) * np.sin(np.pi * t / 0.6)
    place(buf, whoosh * 0.7, 0.08 * SR)
    place(buf, explosion(0.9, 0.9), 0.62 * SR)
    return buf


def sfx_power_fist():
    """Crackling power field, then a crushing metal impact."""
    buf = np.zeros(int(0.9 * SR))
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    field = saw(110 + 15 * np.sin(2 * np.pi * 7 * t), n) * 0.3 + highpass(noise(n), 3000) * (RNG.random(n) < 0.02) * 2
    place(buf, lowpass(field, 5000) * env_adsr(n, 0.05, 0.05, 0.8, 0.05), 0)
    n = int(0.6 * SR)
    hit = sine(jit(55), n) * exp_env(n, 0.12) * 1.3 + lowpass(noise(n), 1500) * exp_env(n, 0.05)
    hit += sum(sine(f, n) * exp_env(n, 0.08) for f in RNG.uniform(300, 1400, 4)) * 0.2
    place(buf, soft_clip(hit, 2.0), 0.28 * SR)
    return buf


def sfx_hit_armour():
    n = int(0.35 * SR)
    x = sum(sine(f, n) * exp_env(n, RNG.uniform(0.04, 0.12)) for f in RNG.uniform(900, 4200, 5)) * 0.25
    x += bandpass(noise(n), 1500, 7000) * exp_env(n, 0.008) + sine(jit(140), n) * exp_env(n, 0.03) * 0.5
    return x


def sfx_death_hero():
    """A hero falls: a heavy body and armour hitting the ground, a low choir lament."""
    buf = np.zeros(int(3.0 * SR))
    place(buf, choir2(43, 2.6, 0.5, "oo", voices=8, attack=0.2), 0)
    place(buf, choir2(50, 2.6, 0.3, "oo", voices=6, attack=0.3), 0.1 * SR)
    place(buf, _thud(int(0.6 * SR), 60, 0.08) * 1.3, 0.35 * SR)
    place(buf, _clank(0.6), 0.38 * SR)
    place(buf, bell(38, 2.5, 0.4), 0.4 * SR)
    return buf


def sfx_skill_chosen():
    buf = np.zeros(int(1.4 * SR))
    for k, m in enumerate([74, 79, 86]):
        place(buf, bell(m, 1.2, 0.3), k * 0.07 * SR)
    place(buf, brass(62, 0.6, 0.35), 0.05 * SR)
    place(buf, _thud(int(0.3 * SR), 100, 0.03) * 0.5, 0)
    return buf


def sfx_chaos_gift():
    """A Chaos boon: a reversed swell into a dark sweet chord and whispers."""
    buf = np.zeros(int(2.6 * SR))
    bl = bell(70, 1.2, 1.0, detuned=True)
    place(buf, bl[::-1] * np.linspace(0, 1, len(bl)) ** 3, 0)
    for m in [58, 61, 65, 70]:
        place(buf, choir2(m, 1.6, 0.22, "ah", voices=6, detune=20, attack=0.05, sour=0.5), 1.15 * SR)
    place(buf, whisper(1.4, 0.5), 1.1 * SR)
    return buf


def sfx_revive():
    """A fallen hero returns: rising choir, bells, a deep heartbeat."""
    buf = np.zeros(int(3.0 * SR))
    for k, m in enumerate([52, 59, 64, 68, 71]):
        place(buf, choir2(m, 2.4 - k * 0.15, 0.22, "ah", female=m > 60, voices=6, attack=0.5), k * 0.15 * SR)
    for k in range(2):
        place(buf, drum(0.8, 70, 40, 0.25, 0.8, 0.05), (0.4 + k * 0.35) * SR)
    for k, m in enumerate([76, 79, 83, 88]):
        place(buf, bell(m, 1.8, 0.2), (1.3 + k * 0.1) * SR)
    return buf


# id: (function, variants, peak dBFS, room reverb wet)
# Peaks are set by family, loudest first: stings and big impacts -3/-4, weapons
# -6/-7, hits -9/-10, map and stronghold events -8/-9, small events -11, UI -11 to
# -13 (hover -22). The UI click is bright (1-5 kHz) so it reads over the music.
SFX = {
    "ui_click": (sfx_ui_click, 3, -12, 0.0),
    "ui_hover": (sfx_ui_hover, 2, -18, 0.0),
    "ui_open": (sfx_ui_open, 1, -12, 0.1),
    "ui_close": (sfx_ui_close, 1, -13, 0.1),
    "ui_deny": (sfx_ui_deny, 1, -11, 0.1),
    "ui_save": (sfx_ui_save, 1, -12, 0.1),
    "hero_select": (sfx_hero_select, 2, -11, 0.1),
    "march": (sfx_march, 3, -11, 0.0),
    "march_orks": (sfx_march_orks, 3, -11, 0.0),
    "march_chaos": (sfx_march_chaos, 3, -11, 0.0),
    "bolter": (sfx_bolter, 3, -6, 0.15),
    "shoota": (sfx_shoota, 3, -6, 0.15),
    "lasgun": (sfx_lasgun, 3, -7, 0.15),
    "flamer": (sfx_flamer, 3, -6, 0.15),
    "melta": (sfx_melta, 2, -6, 0.15),
    "plasma": (sfx_plasma, 3, -6, 0.15),
    "chainsword": (sfx_chainsword, 3, -6, 0.12),
    "blade": (sfx_blade, 3, -7, 0.12),
    "choppa": (sfx_choppa, 3, -6, 0.12),
    "claw": (sfx_claw, 3, -7, 0.12),
    "gauss": (sfx_gauss, 3, -7, 0.15),
    "heavy": (sfx_heavy, 3, -4, 0.2),
    "explosion": (sfx_explosion, 3, -3, 0.25),
    "stomp": (sfx_stomp, 3, -6, 0.15),
    "warp_blast": (sfx_warp_blast, 3, -5, 0.3),
    "death": (sfx_death, 3, -9, 0.15),
    "death_big": (sfx_death_big, 2, -4, 0.25),
    "hit_flesh": (sfx_hit_flesh, 3, -10, 0.1),
    "heal": (sfx_heal, 1, -8, 0.4),
    "battle_start": (sfx_battle_start, 1, -3, 0.35),
    "battle_start_sororitas": (sfx_battle_start_sororitas, 1, -3, 0.35),
    "battle_start_orks": (sfx_battle_start_orks, 1, -3, 0.3),
    "battle_start_chaos": (sfx_battle_start_chaos, 1, -3, 0.35),
    "battle_horn": (sfx_battle_horn, 1, -4, 0.35),
    "build": (sfx_build, 2, -8, 0.2),
    "recruit": (sfx_recruit, 2, -8, 0.15),
    "recruit_sororitas": (sfx_recruit_sororitas, 1, -8, 0.3),
    "recruit_space_marines": (sfx_recruit_space_marines, 1, -8, 0.2),
    "recruit_orks": (sfx_recruit_orks, 1, -8, 0.15),
    "recruit_chaos": (sfx_recruit_chaos, 1, -8, 0.3),
    "hire": (sfx_hire, 1, -8, 0.2),
    "transfer": (sfx_transfer, 2, -11, 0.1),
    "gold": (sfx_gold, 2, -11, 0.2),
    "pickup": (sfx_pickup, 1, -9, 0.15),
    "shrine": (sfx_shrine, 1, -8, 0.4),
    "capture": (sfx_capture, 1, -8, 0.25),
    "lair_zombies": (sfx_lair_zombies, 1, -8, 0.3),
    "lair_genestealers": (sfx_lair_genestealers, 1, -8, 0.3),
    "lair_necrons": (sfx_lair_necrons, 1, -8, 0.3),
    "end_turn": (sfx_end_turn, 1, -8, 0.35),
    "rokkit": (sfx_rokkit, 2, -4, 0.2),
    "power_fist": (sfx_power_fist, 3, -6, 0.12),
    "hit_armour": (sfx_hit_armour, 3, -10, 0.1),
    "death_hero": (sfx_death_hero, 1, -4, 0.35),
    "skill_chosen": (sfx_skill_chosen, 1, -10, 0.3),
    "chaos_gift": (sfx_chaos_gift, 1, -8, 0.35),
    "revive": (sfx_revive, 1, -8, 0.4),
}

# The sounds of hero powers (decision 0048) live in power_sfx.py and are written as OGG.
from power_sfx import POWER_SFX, OGG  # noqa: E402
SFX.update(POWER_SFX)
