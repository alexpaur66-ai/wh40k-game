"""The sounds of hero powers (decision 0048): one voice per family as a power gathers, one per way a
power travels, one per kind of thing that lands, and the four map powers. Synthesised like the rest of
sfx.py (nothing sampled); written as small OGG files (make_audio.py, OGG below), since the audio folder
is over its size budget. scripts/ui/fx_recipes.gd says which power plays which.
"""
from synth import *  # noqa: F401,F403


def jit(v, amt=0.1):
    return v * RNG.uniform(1 - amt, 1 + amt)


def _swell(n, peak=0.7):
    """Rises to its peak at `peak` of the length, then dies away."""
    t = np.linspace(0, 1, n)
    return np.where(t < peak, (t / peak) ** 2, np.exp(-(t - peak) / max(0.05, 1 - peak) * 3.0))


def _rev(x):
    return x[::-1] * np.linspace(0, 1, len(x)) ** 2


def _zap(dur=0.25, f0=3200, f1=260, vol=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.04)
    x = sine(f, n) * exp_env(n, 0.07) * 0.6 + bandpass(noise(n), 2000, 9000) * exp_env(n, 0.02) * 0.9
    return x * vol


# --- As a power gathers: the family's own voice ------------------------------------------------

def sfx_pw_cast_holy():
    """The Emperor's light: a choir drawing breath into a major chord, a bell at its height."""
    buf = np.zeros(int(1.4 * SR))
    for m in [64, 68, 71, 76]:
        place(buf, choir2(m, 1.15, 0.22, "ah", female=m > 66, voices=5, attack=0.35), 0)
    place(buf, bell(88, 1.0, 0.22), 0.55 * SR)
    return buf


def sfx_pw_cast_psy():
    """A Librarian's mind: a rising electric whine over a shimmer of static."""
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    f = 260 * np.exp(t * 1.75)
    whine = (sine(f, n) * 0.5 + sine(f * 1.503, n) * 0.25) * (1 + 0.3 * np.sin(2 * np.pi * 23 * t)) * _swell(n, 0.85)
    fizz = bandpass(noise(n), 3000, 9000) * _swell(n, 0.8) * 0.35 * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 37 * t)))
    return whine + fizz + sine(55, n) * _swell(n, 0.8) * 0.3


def sfx_pw_cast_warp():
    """The warp answers: whispers, a reversed bell and a beating drone far below."""
    n = int(1.3 * SR)
    buf = np.zeros(n)
    place(buf, whisper(1.1, 0.55), 0)
    place(buf, _rev(bell(jit(70, 0.03), 1.0, 0.8, detuned=True)), 0.2 * SR)
    t = np.arange(n) / SR
    place(buf, (sine(49, n) + sine(51.5, n)) * _swell(n, 0.75) * 0.35, 0)
    return buf


def sfx_pw_cast_waaagh():
    """The Waaagh! builds in a weirdboy's skull: a guttural growl and crackling green static."""
    n = int(1.2 * SR)
    buf = np.zeros(n)
    place(buf, roar(1.0, 0.45, pitch=jit(52, 0.05), growl=28), 0.05 * SR)
    t = np.arange(n) / SR
    buzz = lowpass(saw(90 * (1 + 0.4 * t), n), 1400) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 18 * t))) * _swell(n, 0.9) * 0.3
    place(buf, buzz, 0)
    for k in range(7):
        place(buf, _zap(0.08, jit(4000), 800, 0.35), RNG.uniform(0.2, 1.0) * SR)
    return buf


def sfx_pw_cast_command():
    """A captain's order to the fleet: a vox click, a burst of static and a short horn call."""
    n = int(1.1 * SR)
    buf = np.zeros(n)
    k = int(0.03 * SR)
    place(buf, bandpass(noise(k), 1500, 6000) * exp_env(k, 0.004), 0)
    m = int(0.35 * SR)
    place(buf, bandpass(noise(m), 900, 3200) * exp_env(m, 0.12) * 0.4, 0.03 * SR)
    place(buf, brass(62, 0.55, 0.55), 0.3 * SR)
    place(buf, brass(69, 0.4, 0.45), 0.62 * SR)
    return buf


# --- How it travels -------------------------------------------------------------------------------

def sfx_pw_beam():
    """A line: a beam that screams across the field and is gone."""
    n = int(0.95 * SR)
    t = np.arange(n) / SR
    f = 180 + 60 * np.sin(2 * np.pi * 3 * t)
    core = lowpass(saw(f, n) + saw(f * 1.012, n), 2400) * 0.35
    sizzle = bandpass(noise(n), 2500, 8000) * 0.35 * (0.6 + 0.4 * np.sin(2 * np.pi * 51 * t))
    return (core + sizzle) * env_adsr(n, 0.02, 0.1, 0.8, 0.45)


def sfx_pw_chain():
    """A chain: the power cracks from one victim to the next, three times."""
    buf = np.zeros(int(0.9 * SR))
    for k in range(3):
        place(buf, _zap(0.3, jit(3400), jit(300), 1.0 - 0.15 * k), (0.04 + 0.15 * k) * SR)
    return buf


def sfx_pw_area():
    """An area: something falls from on high and the ground takes it."""
    n = int(1.5 * SR)
    buf = np.zeros(n)
    m = int(0.42 * SR)
    fall = sweep_lowpass(noise(m), 6000, 500, 16) * np.linspace(0.1, 1, m) ** 2 * 0.5
    place(buf, fall, 0)
    place(buf, drum(1.0, 90, 38, 0.3, 1.0, 0.4), 0.4 * SR)
    k = int(0.9 * SR)
    place(buf, lowpass(brown(k), 700) * exp_env(k, 0.25) * 0.5, 0.42 * SR)
    return buf


def sfx_pw_nova():
    """A nova: power rings out from the hero in a wave."""
    n = int(1.2 * SR)
    buf = np.zeros(n)
    m = int(0.25 * SR)
    place(buf, _rev(bandpass(noise(m), 300, 3000)) * 0.5, 0)
    t = np.arange(int(0.9 * SR)) / SR
    whoomp = sine(85 * np.exp(-t / 0.25) + 35, len(t)) * exp_env(len(t), 0.3)
    place(buf, whoomp, 0.24 * SR)
    place(buf, bell(55, 0.9, 0.35), 0.26 * SR)
    return buf


def sfx_pw_storm():
    """A storm over the enemy's ranks: thunder rolls and a crack splits it."""
    n = int(1.6 * SR)
    roll = lowpass(brown(n), 260) * (0.3 + 0.7 * fbm_curve(n, 6)) * _swell(n, 0.25) * 0.9
    buf = roll.copy()
    k = int(0.4 * SR)
    place(buf, bandpass(noise(k), 800, 9000) * exp_env(k, 0.05) * 0.9, 0.12 * SR)
    return buf


def sfx_pw_wave():
    """A wave over the own ranks: a rising swell of air and a fall of small bells."""
    n = int(1.2 * SR)
    buf = np.zeros(n)
    place(buf, bandpass(noise(n), 500, 4000) * _swell(n, 0.35) * 0.3, 0)
    for k, m in enumerate([84, 88, 91, 96]):
        place(buf, bell(m, 0.7, 0.12), (0.18 + 0.08 * k) * SR)
    return buf


# --- What lands -----------------------------------------------------------------------------------

def sfx_pw_burn():
    """Set ablaze: a whoosh of ignition and the crackle of what burns."""
    n = int(1.3 * SR)
    buf = np.zeros(n)
    m = int(0.5 * SR)
    place(buf, bandpass(brown(m) + 0.4 * noise(m), 250, 3500) * env_adsr(m, 0.03, 0.15, 0.6, 0.25) * 1.2, 0)
    place(buf, fire_crackle(1.15, 0.9, 30), 0.12 * SR)
    return buf


def sfx_pw_stun():
    """Stunned: a concussive clap, and the ringing left in the ears."""
    n = int(1.4 * SR)
    buf = np.zeros(n)
    k = int(0.3 * SR)
    place(buf, bandpass(noise(k), 300, 6000) * exp_env(k, 0.03) * 1.3 + sine(58, k) * exp_env(k, 0.08), 0)
    ring = (sine(jit(2350, 0.02), n) * 0.5 + sine(jit(3530, 0.02), n) * 0.3) * exp_env(n, 0.5) * 0.22
    place(buf, ring, 0.04 * SR)
    return buf


def sfx_pw_drain():
    """Drained: a long sucking breath that ends in the caster's chest."""
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    suck = bandpass(noise(n), 400, 2500) * np.linspace(0.05, 1, n) ** 2 * 0.6
    rise = sine(70 + 160 * t ** 2, n) * np.linspace(0, 1, n) * 0.35
    buf = suck + rise
    buf[int(0.95 * SR):] *= np.linspace(1, 0, n - int(0.95 * SR))
    place(buf, drum(0.4, 70, 45, 0.12, 0.6, 0.05), 0.92 * SR)
    return buf


def sfx_pw_curse():
    """Cursed: a low, sour drone and a breath that leaves the ear cold."""
    n = int(1.4 * SR)
    sw = _swell(n, 0.3)
    drone = (sine(55, n) + sine(58.3, n) * 0.8 + sine(82.4, n) * 0.4 + sine(116.6, n) * 0.25) * sw * 0.45
    buf = drone + bandpass(noise(n), 1500, 6000) * sw * 0.12
    place(buf, whisper(0.9, 0.35), 0.25 * SR)
    return buf


def sfx_pw_bless():
    """Blessed: a bright chord of bells with a breath of choir under it."""
    buf = np.zeros(int(1.4 * SR))
    for k, m in enumerate([79, 83, 86, 91]):
        place(buf, bell(m, 1.2, 0.24), k * 0.05 * SR)
    place(buf, choir2(67, 0.9, 0.18, "ah", female=True, voices=4, attack=0.15), 0.02 * SR)
    return buf


def sfx_pw_ward():
    """Warded: a soft rush of air closing, and glass ringing as plates of force lock in place."""
    n = int(1.1 * SR)
    buf = np.zeros(n)
    m = int(0.3 * SR)
    place(buf, _rev(bandpass(noise(m), 800, 5000)) * 0.35, 0)
    for k in range(9):
        f = RNG.uniform(2200, 6200)
        g = int(0.5 * SR)
        place(buf, sine(f, g) * exp_env(g, 0.12) * RNG.uniform(0.1, 0.25), (0.25 + RNG.uniform(0, 0.35)) * SR)
    place(buf, bell(93, 0.8, 0.18), 0.3 * SR)
    return buf


def sfx_pw_shield():
    """Shielded: a power field hums up around the unit and locks with a click."""
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    hum = lowpass(saw(110 + 30 * t, n) + saw(111.5 + 30 * t, n), 900) * np.minimum(1, t / 0.5) * 0.3
    hum += sine(60, n) * np.minimum(1, t / 0.4) * 0.25
    hum *= env_adsr(n, 0.01, 0.1, 1.0, 0.3)
    buf = hum
    for k in range(5):
        place(buf, _zap(0.05, jit(5000), 1200, 0.2), RNG.uniform(0.1, 0.7) * SR)
    k = int(0.05 * SR)
    place(buf, bandpass(noise(k), 1500, 7000) * exp_env(k, 0.005) * 0.9 + sine(1800, k) * exp_env(k, 0.01) * 0.4, 0.75 * SR)
    return buf


def sfx_pw_guard():
    """Guarded: steel rings on steel and a chain draws tight."""
    buf = np.zeros(int(1.4 * SR))
    place(buf, anvil(jit(70, 0.02), 0.9), 0)
    place(buf, bell(50, 1.2, 0.35), 0.01 * SR)
    place(buf, chains(0.45, 0.5, links=7), 0.18 * SR)
    return buf


def sfx_pw_again():
    """Again: a clock's ticks race faster and faster, and time lurches."""
    buf = np.zeros(int(1.2 * SR))
    at, gap = 0.0, 0.16
    while at < 0.8:
        k = int(0.02 * SR)
        tick = bandpass(noise(k), 2500, 8000) * exp_env(k, 0.003) * 0.7 + sine(1900, k) * exp_env(k, 0.004) * 0.3
        place(buf, tick, at * SR)
        at += gap
        gap = max(0.035, gap * 0.78)
    m = int(0.45 * SR)
    place(buf, _rev(bandpass(noise(m), 600, 5000)) * 0.4, 0.45 * SR)
    t = np.arange(m) / SR
    place(buf, sine(300 + 900 * t / t[-1], m) * exp_env(m, 0.2) * 0.25, 0.82 * SR)
    return buf


def sfx_pw_deny():
    """Turned aside: the power rushes in and is struck away with a hard deflection."""
    n = int(0.9 * SR)
    buf = np.zeros(n)
    m = int(0.28 * SR)
    place(buf, _rev(bandpass(noise(m), 500, 4000)) * 0.6, 0)
    k = int(0.4 * SR)
    t = np.arange(k) / SR
    place(buf, sine(160 * np.exp(-t / 0.08) + 60, k) * exp_env(k, 0.1) + bandpass(noise(k), 3000, 9000) * exp_env(k, 0.02) * 0.6, 0.27 * SR)
    place(buf, bandpass(noise(k), 4000, 10000) * exp_env(k, 0.15) * 0.18, 0.3 * SR)
    return buf


def sfx_pw_regen():
    """Wounds closing: small chimes and a soft bubbling."""
    buf = np.zeros(int(1.3 * SR))
    scale = [72, 74, 76, 79, 81, 84, 86]
    for k in range(6):
        place(buf, pluck(scale[RNG.integers(0, len(scale))], 0.6, 0.25, bright=0.7), (0.05 + k * 0.13 + RNG.uniform(0, 0.04)) * SR)
    for k in range(8):
        m = int(0.06 * SR)
        t = np.arange(m) / SR
        place(buf, sine(500 + 2500 * t / t[-1], m) * exp_env(m, 0.02) * 0.15, RNG.uniform(0.05, 1.0) * SR)
    return buf


def sfx_pw_cleanse():
    """Cleansed: a bright sweep of air, a high bell and a choir's breath."""
    n = int(1.2 * SR)
    buf = np.zeros(n)
    m = int(0.5 * SR)
    place(buf, sweep_lowpass(highpass(noise(m), 1500), 2500, 12000, 12) * _swell(m, 0.6) * 0.4, 0)
    place(buf, bell(91, 1.0, 0.3), 0.3 * SR)
    place(buf, choir2(72, 0.8, 0.16, "ah", female=True, voices=4, attack=0.1), 0.3 * SR)
    return buf


# --- On the world map -----------------------------------------------------------------------------

def sfx_pw_map_march():
    """A forced march: drums beat the pace and a horn calls the column on."""
    buf = np.zeros(int(1.4 * SR))
    for k in range(4):
        place(buf, taiko(0.6 if k % 2 else 0.8), k * 0.2 * SR)
    place(buf, brass(57, 0.7, 0.4), 0.45 * SR)
    return buf


def sfx_pw_map_teleport():
    """Through the warp: a swell drawn in, a pop as the hero is gone, and the far side's echo."""
    n = int(1.5 * SR)
    buf = np.zeros(n)
    m = int(0.5 * SR)
    place(buf, _rev(bandpass(noise(m), 300, 6000)) * 0.6, 0)
    k = int(0.12 * SR)
    place(buf, sine(220, k) * exp_env(k, 0.03) + bandpass(noise(k), 1000, 8000) * exp_env(k, 0.01), 0.5 * SR)
    place(buf, _rev(bell(76, 0.6, 0.4, detuned=True)), 0.6 * SR)
    place(buf, bell(64, 0.8, 0.3, detuned=True), 1.0 * SR)
    return buf


def sfx_pw_map_prepare():
    """A prayer before battle: a low organ chord and a single bell."""
    buf = np.zeros(int(1.8 * SR))
    ch = organ_chord([45, 52, 57, 64], 1.6, 0.5)
    place(buf, ch.mean(axis=1) if ch.ndim == 2 else ch, 0)
    place(buf, bell(69, 1.4, 0.3), 0.3 * SR)
    return buf


def sfx_pw_map_bless():
    """A blessing on a stronghold: bells peal over a rising choir."""
    buf = np.zeros(int(2.0 * SR))
    for m in [60, 64, 67]:
        place(buf, choir2(m, 1.7, 0.2, "ah", female=m > 62, voices=5, attack=0.4), 0)
    for k, m in enumerate([79, 76, 72, 79, 84]):
        place(buf, bell(m, 1.0, 0.2), (0.2 + 0.16 * k) * SR)
    return buf


# --- The free warp blast, each family's own (decision 0058) -------------------------------------
# Like sfx.warp_blast, each gathers for WB_LEAD before it strikes: the battlefield starts the sound
# as the blast leaves the hero.
WB_LEAD = 0.25


def sfx_wb_psy():
    """A Librarian's blast: the air charges, lightning cracks twice and thunder rolls away."""
    buf = np.zeros(int(1.5 * SR))
    n = int(WB_LEAD * SR)
    r = np.linspace(0, 1, n)
    place(buf, bandpass(noise(n), 3000, 9000) * r ** 2 * 0.35 + sine(900 + 2600 * r ** 2, n) * r ** 2 * 0.12, 0)
    place(buf, _zap(0.34, jit(3800), 240, 1.0), WB_LEAD * SR)
    place(buf, _zap(0.26, jit(3000), 200, 0.6), (WB_LEAD + 0.09) * SR)
    m = int(1.0 * SR)
    place(buf, lowpass(brown(m), 300) * exp_env(m, 0.3) * 0.7, (WB_LEAD + 0.02) * SR)
    return buf


def sfx_wb_waaagh():
    """A Weirdboy's blast: a belch of green power whoops up overhead and comes down with a wet boom."""
    buf = np.zeros(int(1.6 * SR))
    n = int(0.55 * SR)
    r = np.linspace(0, 1, n)
    whoop = lowpass(saw(110 + 260 * np.sin(np.pi * r) ** 1.5, n), 1800) * np.sin(np.pi * r) ** 0.6 * 0.5
    place(buf, whoop + bandpass(noise(n), 600, 3000) * np.sin(np.pi * r) * 0.2, 0)
    place(buf, roar(0.5, 0.3, pitch=jit(60, 0.05), growl=30), 0)
    place(buf, drum(0.8, 95, 38, 0.22, 1.0, 0.15), 0.5 * SR)
    k = int(0.5 * SR)
    place(buf, bandpass(noise(k), 300, 2400) * exp_env(k, 0.09) * 0.8, 0.5 * SR)
    for j in range(5):
        place(buf, _zap(0.07, jit(3600), 900, 0.3), (0.52 + 0.07 * j) * SR)
    return buf


def sfx_wb_warp():
    """A Sorcerer's blast: the ground tears open towards the foe, and the warp screams through."""
    buf = np.zeros(int(1.6 * SR))
    n = int(0.75 * SR)
    r = np.linspace(0, 1, n)
    tear = bandpass(noise(n), 180, 1600) * (0.3 + 0.7 * fbm_curve(n, 14)) * r * 0.8
    place(buf, tear + (sine(46, n) + sine(48.7, n)) * r * 0.4, 0)
    place(buf, whisper(0.7, 0.4), 0.1 * SR)
    m = int(0.7 * SR)
    t = np.arange(m) / SR
    scream = bandpass(saw(520 * np.exp(-t / 0.5) + 180, m) + saw(533 * np.exp(-t / 0.5) + 187, m), 400, 3200) * exp_env(m, 0.22) * 0.5
    place(buf, scream, 0.6 * SR)
    place(buf, drum(0.7, 70, 34, 0.25, 0.9, 0.05), 0.6 * SR)
    return buf


def sfx_wb_holy():
    """A blast called down by faith: one voice rises, and the light falls like a struck bell."""
    buf = np.zeros(int(1.8 * SR))
    place(buf, choir(69, 0.5, 0.5, vowel="ah", voices=4, attack=0.2), 0)
    place(buf, bell(81, 1.4, 0.9), WB_LEAD * SR)
    place(buf, bell(88, 1.0, 0.45), (WB_LEAD + 0.03) * SR)
    k = int(0.4 * SR)
    place(buf, bandpass(noise(k), 1200, 9000) * exp_env(k, 0.04) * 0.7, WB_LEAD * SR)
    place(buf, drum(0.6, 110, 50, 0.15, 0.6, 0.1), WB_LEAD * SR)
    return buf


# --- The ways one enemy is reached that had no sound yet (decision 0058) -------------------------

def sfx_pw_brand():
    """A brand: iron hisses as the mark burns in, and a low stroke seals it."""
    n = int(1.0 * SR)
    r = np.linspace(0, 1, n)
    hiss = bandpass(noise(n), 3500, 10000) * np.exp(-r * 3.5) * 0.5
    buf = hiss + sine(62, n) * _swell(n, 0.35) * 0.4
    place(buf, drum(0.5, 80, 42, 0.14, 0.7, 0.2), 0.36 * SR)
    return buf


def sfx_pw_crawl():
    """A rift crawling along the ground: stone splits, crack after crack, towards the foe."""
    buf = np.zeros(int(0.9 * SR))
    for k in range(7):
        m = int(0.12 * SR)
        place(buf, bandpass(noise(m), 250, 2600) * exp_env(m, 0.03) * (0.5 + 0.07 * k), (0.02 + 0.07 * k) * SR)
    n = len(buf)
    place(buf, lowpass(brown(n), 180) * _swell(n, 0.7) * 0.6, 0)
    return buf


# id: (function, variants, peak dBFS, room reverb wet), as sfx.SFX. Casts and travels sit under the
# landing; the landing is the event.
POWER_SFX = {
    "pw_cast_holy": (sfx_pw_cast_holy, 1, -10, 0.35),
    "pw_cast_psy": (sfx_pw_cast_psy, 1, -11, 0.25),
    "pw_cast_warp": (sfx_pw_cast_warp, 1, -10, 0.35),
    "pw_cast_waaagh": (sfx_pw_cast_waaagh, 1, -10, 0.2),
    "pw_cast_command": (sfx_pw_cast_command, 1, -10, 0.25),
    "pw_beam": (sfx_pw_beam, 1, -9, 0.25),
    "pw_chain": (sfx_pw_chain, 1, -8, 0.2),
    "pw_area": (sfx_pw_area, 1, -6, 0.3),
    "pw_nova": (sfx_pw_nova, 1, -8, 0.3),
    "pw_storm": (sfx_pw_storm, 1, -7, 0.35),
    "pw_wave": (sfx_pw_wave, 1, -11, 0.35),
    "pw_burn": (sfx_pw_burn, 1, -7, 0.2),
    "pw_stun": (sfx_pw_stun, 1, -7, 0.25),
    "pw_drain": (sfx_pw_drain, 1, -8, 0.3),
    "pw_curse": (sfx_pw_curse, 1, -8, 0.35),
    "pw_bless": (sfx_pw_bless, 1, -9, 0.35),
    "pw_ward": (sfx_pw_ward, 1, -9, 0.35),
    "pw_shield": (sfx_pw_shield, 1, -8, 0.25),
    "pw_guard": (sfx_pw_guard, 1, -8, 0.3),
    "pw_again": (sfx_pw_again, 1, -9, 0.25),
    "pw_deny": (sfx_pw_deny, 1, -8, 0.25),
    "pw_regen": (sfx_pw_regen, 1, -10, 0.35),
    "pw_cleanse": (sfx_pw_cleanse, 1, -9, 0.35),
    "pw_map_march": (sfx_pw_map_march, 1, -8, 0.25),
    "pw_map_teleport": (sfx_pw_map_teleport, 1, -8, 0.35),
    "pw_map_prepare": (sfx_pw_map_prepare, 1, -8, 0.4),
    "pw_map_bless": (sfx_pw_map_bless, 1, -8, 0.4),
    "wb_psy": (sfx_wb_psy, 2, -5, 0.3),
    "wb_waaagh": (sfx_wb_waaagh, 2, -5, 0.25),
    "wb_warp": (sfx_wb_warp, 2, -5, 0.35),
    "wb_holy": (sfx_wb_holy, 1, -6, 0.4),
    "pw_brand": (sfx_pw_brand, 1, -8, 0.3),
    "pw_crawl": (sfx_pw_crawl, 1, -8, 0.3),
}
## Written as OGG Vorbis (scripts/ui/audio.gd reads <id>_NN.ogg as well as .wav).
OGG = set(POWER_SFX)
