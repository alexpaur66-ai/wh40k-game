"""Music for Crusade of Embers: faction map themes, stronghold themes, battle
themes, stings, final-victory finales and ambience beds.

Every track is written out note by note here (scale degrees in natural minor) and
rendered with the instruments in synth.py. Map themes run about two minutes in
sections (intro, A, B, bridge, A', outro) so they do not wear thin over a long
evening; the outro is quiet so it flows back into the intro when the loop wraps.
"""
from synth import *  # noqa: F401,F403

MINOR = [0, 2, 3, 5, 7, 8, 10]


def deg(root, d):
    """Scale degree d (0-based, may be negative or > 6) in natural minor from root."""
    o, i = divmod(int(d), 7)
    return root + 12 * o + MINOR[i]


def chord(root, d, spread=(0, 2, 4)):
    return [deg(root, d + s) for s in spread]


def notes(mel, start_beat=0.0, speed=1.0):
    """(degree, beats) list -> [(degree, start_beat, beats)] at a given speed factor."""
    out, t = [], start_beat
    for d, b in mel:
        out.append((d, t, b * speed))
        t += b * speed
    return out


def section(i, plan):
    """plan = [(name, first_bar, last_bar)] -> name of bar i."""
    for name, a, b in plan:
        if a <= i <= b:
            return name
    return plan[-1][0]


# Shared leitmotif of the game (title, handover, generic victory).
MOTIF = [(0, 1), (2, 1), (1, 0.5), (0, 0.5), (4, 2), (3, 1), (2, 1), (0, 2)]
CRUSADE = MOTIF[:5]   # the five-note "Crusade" motif every faction theme quotes
PROG = [0, 5, 3, 4]   # i - VI - iv - v

# Faction melodies, 8 bars of 4/4 each.
HYMN = [(0, 2), (1, 1), (2, 1), (3, 2), (2, 2), (4, 2), (3, 1), (2, 1), (1, 3), (0, 1),
        (2, 2), (3, 1), (4, 1), (5, 2), (4, 2), (3, 2), (2, 1), (1, 1), (0, 4)]
HYMN_CHORDS = [0, 5, 2, 6, 3, 0, 4, 0]
MARCH = [(0, 1.5), (0, 0.5), (4, 2), (3, 1), (2, 1), (3, 2), (4, 1.5), (5, 0.5), (4, 1), (2, 1), (1, 4),
         (0, 1.5), (0, 0.5), (4, 2), (5, 1), (6, 1), (7, 2), (6, 1), (4, 1), (5, 1), (3, 1), (4, 4)]
MARCH_CHORDS = [0, 3, 4, 6, 0, 5, 6, 4]
ORK_RIFF = [(0, 0.75), (0, 0.25), (3, 0.5), (2, 0.5), (0, 1), (-2, 1)]   # one bar
CHAOS_MEL = [(4, 2), (5, 1), (4, 1), (2, 2), (0, 2), (1, 2), (2, 1), (1, 1), (0, 4),
             (4, 2), (5, 1), (7, 1), (6, 2), (5, 2), (4, 2), (2, 2), (1, 4)]
CHAOS_CHORDS = [0, 1, 0, 5, 0, 1, 3, 4]


def render_loop(bpm, bars, parts, wet=0.32, rev_sec=3.0, tone=0.6, **mk):
    """parts(buf, beat_sec) fills a stereo buffer; adds reverb, wraps the tail onto
    the start so the loop is seamless, then runs the shared mastering chain."""
    beat = 60.0 / bpm
    loop_n = int(round(bars * 4 * beat * SR))
    buf = np.zeros((loop_n + int(7 * SR), 2))
    parts(buf, beat)
    wet_mix = reverb(buf, reverb_ir(rev_sec, tone), wet)
    return master_loop(wrap_loop(wet_mix, loop_n), **mk)


def master_loop(y, **mk):
    """Masters a loop with its own end in front of it, so the filters and the
    compressor enter the first sample already settled and the join is seamless."""
    P = int(2 * SR)
    return master(np.concatenate([y[-P:], y]), loop=False, **mk)[P:]


def render_sting(dur, parts, wet=0.35, rev_sec=3.0, **mk):
    buf = np.zeros((int((dur + 5) * SR), 2))
    parts(buf)
    y = reverb(buf, reverb_ir(rev_sec), wet)
    y = master(y, loop=False, **mk)
    return fade(trim(y, -55), 0.002, 0.6)


def play_mel(buf, mel, root, b, bar0, voice, speed=1.0, sour_from=None):
    """Renders a melody with voice(m, dur, j) at bar bar0 (j = note index)."""
    for j, (d, sb, beats) in enumerate(notes(mel, 0, speed)):
        m = deg(root, d) + (1 if sour_from is not None and j >= sour_from else 0)
        x = voice(m, beats * b + 0.12, j)
        place(buf, x if x.ndim == 2 else pan(x, 0), (bar0 * 4 + sb) * b * SR + RNG.uniform(-0.006, 0.006) * SR)


# --- map themes ----------------------------------------------------------------


def music_sororitas():
    """Convent hymn: organ, female choir, bells; a harp verse in the bridge."""
    root = 52  # E minor
    plan = [("intro", 0, 3), ("A", 4, 11), ("B", 12, 19), ("C", 20, 27), ("A2", 28, 35), ("outro", 36, 39)]
    lvl = {"intro": 0.35, "A": 0.6, "B": 0.85, "C": 0.45, "A2": 1.0, "outro": 0.4}

    def parts(buf, b):
        bar = 4 * b
        for i in range(40):
            s = section(i, plan)
            L = lvl[s]
            d = HYMN_CHORDS[i % 8]
            t0 = i * bar * SR
            place(buf, organ_chord(chord(root - 12, d), bar + 0.2, 0.42 * L + 0.1, bright=0.5 + 0.7 * L), t0)
            place(buf, pan(organ(deg(root - 24, d), bar + 0.2, 0.5, 0.4), 0), t0)
            if s in ("B", "A2", "C"):
                for k, m in enumerate(chord(root, d, (0, 4))):
                    place(buf, pan(strings_ens(m, bar + 0.3, 0.22 * L, attack=0.4), (k - 0.5) * 0.7), t0)
            if s in ("B", "A2"):
                for k, m in enumerate(chord(root + 12, d)):
                    place(buf, pan(choir2(m, bar + 0.3, 0.1 * L, "ah", female=True, voices=6), (k - 1) * 0.6), t0)
            if s in ("A", "B", "A2"):
                tm = root - 24 + (7 if d in (4, 6) else 0)
                place(buf, pan(timpani(tm, 2.0, 0.35 * L), -0.15), t0)
                if s != "A":
                    place(buf, pan(timpani(tm, 2.0, 0.22 * L), -0.15), t0 + 2 * b * SR)
            if (s in ("intro", "outro", "C") and i % 2 == 0) or i % 4 == 0:
                place(buf, pan(bell(root + 12 if i % 8 else root, 6.0, 0.22), 0.45), t0)
            if s == "C":
                arp = [0, 2, 4, 7, 9, 7, 4, 2]
                for k, a in enumerate(arp):
                    place(buf, pan(pluck(deg(root, d + a), 2.2, 0.35, bright=0.4), (k - 3.5) * 0.12), t0 + k * 0.5 * b * SR)
            if i == 11 or i == 27:
                place(buf, pan(cymbal(bar, 0.5, swell=True), 0.1), t0)
            if i in (12, 28):
                place(buf, pan(cymbal(4.0, 0.35), 0.1), t0)
        for at in (1, 37):   # the Crusade motif: organ and women's choir
            play_mel(buf, CRUSADE, root + 12, b, at, lambda m, d, j: pan(choir2(m, d, 0.28, "oo", female=True, voices=6, attack=0.15), 0.1) + pan(organ(m, d, 0.3, 0.8), -0.1))
        play_mel(buf, HYMN, root + 12, b, 4, lambda m, d, j: pan(choir2(m, d, 0.32, "oo", female=True, voices=6, attack=0.12), 0.1))
        play_mel(buf, HYMN, root + 12, b, 12, lambda m, d, j: pan(choir2(m, d, 0.4, "ah", female=True, voices=8, attack=0.1), 0.05))
        play_mel(buf, [(x - 2, y) for x, y in HYMN], root + 12, b, 12, lambda m, d, j: pan(choir2(m, d, 0.2, "ah", female=True, voices=5, attack=0.12), -0.35))
        play_mel(buf, HYMN, root + 12, b, 20, lambda m, d, j: pan(choir2(m, d, 0.34, "oo", female=True, voices=2, detune=4, attack=0.1), 0.0))
        play_mel(buf, HYMN, root + 12, b, 28, lambda m, d, j: pan(choir2(m, d, 0.42, "ah", female=True, voices=8, attack=0.08), 0.05) + pan(organ(m, d, 0.4, 1.2), -0.1))
        play_mel(buf, HYMN, root, b, 28, lambda m, d, j: pan(choir2(m, d, 0.25, "ah", voices=6, attack=0.1), -0.3))
    return render_loop(76, 40, parts, wet=0.4, rev_sec=4.5)


def music_space_marines():
    """Fortress march: snare and timpani, noble brass, male choir, organ bridge."""
    root = 48  # C minor
    plan = [("intro", 0, 3), ("A", 4, 11), ("B", 12, 19), ("C", 20, 27), ("A2", 28, 35), ("outro", 36, 39)]
    lvl = {"intro": 0.45, "A": 0.7, "B": 0.9, "C": 0.5, "A2": 1.0, "outro": 0.45}

    def parts(buf, b):
        bar = 4 * b
        for i in range(40):
            s = section(i, plan)
            L = lvl[s]
            d = MARCH_CHORDS[i % 8]
            t0 = i * bar * SR
            place(buf, pan(choir2(deg(root - 12, d), bar + 0.3, 0.16 + 0.12 * L, "oo", voices=8), -0.2), t0)
            place(buf, pan(choir2(deg(root - 12, d + 4), bar + 0.3, 0.1 + 0.1 * L, "oo", voices=6), 0.25), t0)
            place(buf, pan(bass(deg(root - 24, d), bar, 0.5), 0), t0)
            if s in ("B", "A2", "outro", "intro"):
                for beat in range(4):
                    tb = t0 + beat * b * SR
                    hplace(buf, pan(snare(0.18 * L + (0.08 if beat == 0 else 0)), 0.25), tb)
                    hplace(buf, pan(snare(0.08 * L), 0.25), tb + 0.75 * b * SR)
                    if beat == 3 and i % 2 == 1:
                        for k in range(4):
                            hplace(buf, pan(snare(0.1 * L + 0.03 * k), 0.25), tb + (0.25 + k / 8) * b * SR)
            if s != "C":
                tm = root - 24 + (7 if d in (4, 6) else 0)
                place(buf, pan(timpani(tm, 2.0, 0.5 * L), -0.25), t0)
                place(buf, pan(timpani(tm, 2.0, 0.3 * L), -0.25), t0 + 2 * b * SR)
            if s in ("A", "B", "A2"):
                for e in range(8):
                    m = deg(root - 12, d) + (7 if e % 2 else 0)
                    hplace(buf, pan(low_strings(m, 0.5 * b, 0.3 * L), -0.35), t0 + e * 0.5 * b * SR, jitter=0.003)
            if s in ("B", "A2", "C"):
                place(buf, organ_chord(chord(root, d), bar + 0.2, 0.25 * L + (0.15 if s == "C" else 0), bright=0.9), t0)
            if i in (11, 27):
                place(buf, pan(cymbal(bar, 0.5, swell=True), -0.1), t0)
                place(buf, pan(timpani_roll(root - 24, bar, 0.35), -0.25), t0)
            if i in (12, 28):
                place(buf, pan(cymbal(4.0, 0.45), -0.1), t0)
        for at in (1, 37):   # the Crusade motif: low brass and men's choir
            play_mel(buf, CRUSADE, root - 12, b, at, lambda m, d, j: pan(brass(m, d, 0.5), -0.05) + pan(choir2(m + 12, d, 0.22, "ah", voices=8, attack=0.15), 0.15))
        play_mel(buf, MARCH, root, b, 4, lambda m, d, j: pan(brass(m, d, 0.6), -0.05))
        play_mel(buf, MARCH, root + 12, b, 12, lambda m, d, j: pan(brass(m, d, 0.55), 0.05))
        play_mel(buf, [(x - 2, y) for x, y in MARCH], root, b, 12, lambda m, d, j: pan(brass(m, d, 0.38), -0.25))
        play_mel(buf, MARCH[:11], root, b, 20, lambda m, d, j: pan(choir2(m, d, 0.4, "ah", voices=8, attack=0.2), 0.0), speed=2.0)
        play_mel(buf, MARCH, root + 12, b, 28, lambda m, d, j: pan(brass(m, d, 0.6), 0.05) + pan(choir2(m - 12, d, 0.25, "ah", voices=8, attack=0.08), -0.1))
        play_mel(buf, MARCH, root - 12, b, 28, lambda m, d, j: pan(brass(m, d, 0.4), -0.2))
    return render_loop(84, 40, parts, wet=0.32, rev_sec=3.5)


def music_orks():
    """Scrap-town war band: drums, junk percussion, a fuzzed riff, gang shouts."""
    root = 45  # A minor
    plan = [("intro", 0, 3), ("A", 4, 15), ("B", 16, 23), ("C", 24, 31), ("A2", 32, 43), ("outro", 44, 47)]

    def riff(buf, t0, b, m0, vol, inst):
        tt = t0
        for d, beats in ORK_RIFF:
            hplace(buf, pan(inst(deg(m0, d), beats * b, vol), 0), tt, jitter=0.008)
            tt += beats * b * SR

    fuzz_bass = lambda m, d, v: soft_clip(bass(m, d, 1.2) * 2.5, 3.0) * 0.35 * v
    fuzz_brass = lambda m, d, v: soft_clip(brass(m, d, 0.9), 2.2) * v

    def parts(buf, b):
        bar = 4 * b
        for i in range(48):
            s = section(i, plan)
            t0 = i * bar * SR
            if s == "B":
                for beat in (0, 2):
                    hplace(buf, pan(taiko(1.0), -0.1), t0 + beat * b * SR)
                hplace(buf, pan(scrap_hit(0.7), 0.3), t0 + 2 * b * SR)
                for beat in (1, 3):
                    hplace(buf, pan(crowd_shout(root - 3, 0.3, 0.5, people=8), RNG.uniform(-0.3, 0.3)), t0 + beat * b * SR)
                place(buf, pan(fuzz_brass(deg(root - 12, [0, 0, 5, 4][i % 4]), bar, 0.6), 0.2), t0)
                place(buf, pan(fuzz_bass(deg(root - 24, [0, 0, 5, 4][i % 4]), bar, 1.0), 0), t0)
                continue
            for beat in range(4):
                tb = t0 + beat * b * SR
                light = s in ("A", "intro", "outro")
                if not light or beat in (0, 2):
                    hplace(buf, pan(drum(0.9, 110, 48, 0.3, 0.8 if not light else 0.6, 0.4), -0.15), tb)
                if not light:
                    hplace(buf, pan(drum(0.6, 220, 120, 0.15, 0.35, 0.5, modes=False), 0.3), tb + 0.5 * b * SR)
                if beat in (1, 3):
                    hplace(buf, pan(scrap_hit(0.45 if not light else 0.3), RNG.uniform(-0.6, 0.6)), tb)
            if s == "C":
                for k in range(8):
                    hplace(buf, pan(tom(40 + (k % 4) * 3, 0.55), (k % 4 - 1.5) * 0.3), t0 + (k / 2) * b * SR)
                if i % 2 == 1:
                    place(buf, pan(crowd_shout(root - 5 + (i - 24), 0.5, 0.5 + 0.06 * (i - 24), people=10), 0), t0 + 3 * b * SR)
                if i == 31:
                    place(buf, pan(crowd_shout(root - 3, 1.6, 1.0, people=16, vowel="ah"), 0), t0 + 0.5 * b * SR)
                    place(buf, pan(cymbal(bar, 0.4, swell=True), 0.2), t0)
                continue
            if i % 4 == 3 and s != "intro":
                for k in range(4):
                    hplace(buf, pan(tom(43 - k * 3, 0.5), 0.0), t0 + (3 + k / 4) * b * SR)
            if s in ("A", "A2"):
                riff(buf, t0, b, root - 24, 1.0, fuzz_bass)
                if i % 2 == 0 or s == "A2":
                    riff(buf, t0, b, root - 12, 0.8, fuzz_brass)
                if s == "A2":
                    riff(buf, t0, b, root, 0.4, fuzz_brass)
                if i % 4 == 2:
                    place(buf, pan(crowd_shout(root - 5, 0.35, 0.6), RNG.uniform(-0.3, 0.3)), t0 + 2 * b * SR)
            if i == 32:
                place(buf, pan(cymbal(3.0, 0.5), 0.0), t0)
        for at in (1, 45):   # the Crusade motif, beaten out on tuned drums and scrap
            play_mel(buf, CRUSADE, root - 12, b, at, lambda m, d, j: mix(pan(tom(m, 0.7), -0.1), pan(scrap_hit(0.3, 0.4), 0.3)))
    return render_loop(100, 48, parts, wet=0.18, rev_sec=1.6, tone=0.4, low_db=-1.5, hp=40, sub_db=-5)


def music_chaos():
    """Dark ritual: drone, heartbeat drums, whispers, a sweet melody gone sour."""
    root = 46  # B-flat minor
    plan = [("intro", 0, 3), ("A", 4, 11), ("B", 12, 19), ("C", 20, 23), ("A2", 24, 31)]

    def parts(buf, b):
        bar = 4 * b
        n_total = buf.shape[0]
        # drone on B-flat 2 with harmonics (not a 58 Hz sine: laptop speakers drop it)
        drone = drone_voice(root - 12, n_total, 0.25) + drone_voice(root - 12 + 6, n_total, 0.1)
        drone += 0.12 * sine(midi_hz(root - 24), n_total) + highpass(lowpass(brown(n_total), 400), 80) * 0.1
        drone *= 0.6 + 0.4 * fbm_curve(n_total, 0.1)
        place(buf, pan(drone, 0), 0, 0.5)
        place(buf, pan(air_layer(n_total, 0.012, 0.2), 0.3), 0)
        for i in range(32):
            s = section(i, plan)
            t0 = i * bar * SR
            d = CHAOS_CHORDS[i % 8]
            if s in ("intro", "C") or i % 2 == 0:
                place(buf, pan(whisper(bar * 0.8, 0.09 if s in ("intro", "C") else 0.05), RNG.uniform(-0.9, 0.9)), t0 + RNG.uniform(0, b) * SR)
            if s in ("A", "B", "A2"):
                for k, m in enumerate([deg(root, d), deg(root, d) + 1, deg(root, d + 4)]):
                    place(buf, pan(choir2(m, bar + 0.5, 0.2 if s != "A2" else 0.28, "ah", voices=7, detune=25, attack=1.0, sour=0.6), (k - 1) * 0.6), t0)
                for off, v in [(0, 0.6), (0.45, 0.4), (2, 0.55)]:
                    hplace(buf, pan(drum(1.6, 100, 55, 0.7, v, 0.12), 0), t0 + off * b * SR, jitter=0.004)
                if s == "A2":
                    place(buf, organ_chord([deg(root - 12, d), deg(root - 12, d) + 6, deg(root, d)], bar + 0.2, 0.3, 0.7, 0.5), t0)
                    for k in range(4):
                        hplace(buf, pan(tom(38, 0.35), -0.3 + k * 0.2), t0 + (3 + k / 4) * b * SR)
            if s in ("B", "A2") and i % 3 == 1:
                bl = bell(root + 12 + RNG.choice([0, 1, 6]), 5.0, 0.25, detuned=True)
                place(buf, pan(bl[::-1] * np.linspace(0, 1, len(bl)) ** 2, RNG.uniform(-0.7, 0.7)), t0)
            if s == "C":
                if i == 21:
                    place(buf, pan(roar(2.5, 0.7, 28, 22), 0), t0 + b * SR)
                place(buf, pan(chains(1.5, 0.35), RNG.uniform(-0.6, 0.6)), t0 + 2 * b * SR)
                place(buf, pan(choir2(root - 12, bar + 0.5, 0.25, "oo", voices=8, detune=30, attack=1.5, sour=1.0), 0), t0)
            if i == 23:
                place(buf, pan(cymbal(bar, 0.45, swell=True), 0), t0)
        for at in (1, 21):   # the Crusade motif on detuned bells over the drone
            play_mel(buf, CRUSADE, root + 12, b, at, lambda m, d, j: pan(bell(m, 4.0, 0.3, detuned=True), (j - 2) * 0.3))
        play_mel(buf, CHAOS_MEL, root + 12, b, 12, lambda m, d, j: pan(strings_ens(m, d + 0.2, 0.45, attack=0.15, bright=3000), 0.2), sour_from=9)
        play_mel(buf, CHAOS_MEL, root + 12, b, 24, lambda m, d, j: pan(strings_ens(m, d + 0.2, 0.45, attack=0.12, bright=3000), 0.2) + pan(strings_ens(m + 1, d + 0.2, 0.15, attack=0.3), -0.4), sour_from=5)
    return render_loop(66, 32, parts, wet=0.42, rev_sec=5.0, tone=0.6, hp=45, sub_db=-8, air_db=5)


def music_title():
    """Overture: low strings, wind, the leitmotif on brass, choir that grows."""
    root = 50  # D minor
    plan = [("intro", 0, 3), ("A", 4, 11), ("B", 12, 19), ("C", 20, 27), ("D", 28, 35)]
    lvl = {"intro": 0.3, "A": 0.55, "B": 0.75, "C": 1.0, "D": 0.45}

    def parts(buf, b):
        bar = 4 * b
        n_total = buf.shape[0]
        place(buf, pan(wind(n_total / SR, 1.0), 0), 0, 0.12)
        place(buf, pan(air_layer(n_total, 0.012, 0.15), 0.2), 0)
        for i in range(36):
            s = section(i, plan)
            L = lvl[s]
            d = PROG[i % 4]
            t0 = i * bar * SR
            for k, m in enumerate(chord(root - 12, d, (0, 4, 7))):
                place(buf, pan(strings_ens(m, bar + 0.3, 0.3 + 0.1 * L, attack=0.5, bright=3500), (k - 1) * 0.5), t0)
            place(buf, pan(low_strings(deg(root - 24, d), bar, 0.5, staccato=False), 0), t0)
            if s != "intro" and i % 2 == 1:   # a high shimmer of bells and cymbal for air
                place(buf, pan(bell(deg(root + 24, d + 4), 3.0, 0.08), 0.6), t0 + 2 * b * SR)
            if s in ("B", "C"):
                for k, m in enumerate(chord(root, d, (0, 4, 7))):
                    place(buf, pan(choir2(m, bar + 0.4, 0.2 * L, "ah", voices=8), (1 - k) * 0.5), t0)
                place(buf, pan(organ(deg(root - 24, d), bar + 0.2, 0.35, 0.5), 0), t0)
            if s != "intro" and i % 2 == 0:
                place(buf, pan(timpani(root - 24, 2.5, 0.45 * L), -0.3), t0)
                place(buf, pan(timpani(root - 24 + 7, 2.5, 0.3 * L), 0.3), t0 + 2.5 * b * SR)
            if s == "C":
                for beat in range(4):
                    hplace(buf, pan(taiko(0.35, low=beat % 2 == 0), 0.1), t0 + beat * b * SR)
            if i in (19, 27):
                place(buf, pan(cymbal(bar, 0.4, swell=True), 0), t0)
            if i == 20:
                place(buf, pan(cymbal(4.0, 0.4), 0), t0)
            if i % 4 == 0 and s in ("intro", "D"):
                place(buf, pan(bell(deg(root + 12, 0), 6, 0.25), 0.5), t0)
        for rep in (4, 8):
            play_mel(buf, MOTIF, root - 12, b, rep, lambda m, d, j: pan(brass(m, d, 0.55), 0))
        for rep in (12, 16):
            play_mel(buf, MOTIF, root + 12, b, rep, lambda m, d, j: pan(choir2(m, d, 0.32, "ah", female=True, voices=8, attack=0.15), 0.1))
        for rep in (20, 24):
            play_mel(buf, MOTIF, root, b, rep, lambda m, d, j: pan(brass(m, d, 0.6), 0.05) + pan(brass(m - 12, d, 0.4), -0.1))
        play_mel(buf, MOTIF, root + 12, b, 28, lambda m, d, j: pan(strings_ens(m, d, 0.35, attack=0.2, bright=3200), 0.2))
    return render_loop(70, 36, parts, wet=0.4, rev_sec=4.0, tone=0.8, air_db=6, presence_db=5.5)


# --- stronghold themes (calmer, sparser) ---------------------------------------


def town_sororitas():
    root = 52
    def parts(buf, b):
        bar = 4 * b
        for i in range(22):
            d = HYMN_CHORDS[i % 8]
            t0 = i * bar * SR
            place(buf, organ_chord(chord(root - 12, d), bar + 0.3, 0.28, bright=0.35, spread=0.5), t0)
            if i % 4 == 0:
                place(buf, pan(bell(root, 7.0, 0.22), 0.5), t0)
            if i >= 4 and i % 2 == 0:
                place(buf, pan(pluck(deg(root, d + 4), 3.0, 0.18), -0.4), t0 + 2 * b * SR)
        # distant choir through stone walls: heavily low-passed
        far = np.zeros_like(buf)
        play_mel(far, HYMN, root + 12, b, 4, lambda m, d, j: pan(choir2(m, d, 0.4, "oo", female=True, voices=6, attack=0.2), 0.3), speed=1.0)
        play_mel(far, HYMN, root + 12, b, 13, lambda m, d, j: pan(choir2(m, d, 0.4, "ah", female=True, voices=6, attack=0.2), -0.2), speed=1.0)
        buf += lowpass(far.T, 2400).T
        place(buf, pan(air_layer(buf.shape[0], 0.006, 0.2), 0.2), 0)
        for i in range(0, 22, 2):   # small high bells, like candle-lit chimes
            place(buf, pan(bell(deg(root + 24, HYMN_CHORDS[i % 8] + 4), 3.0, 0.05), 0.5), (i * 4 + 3) * b * SR)
    return render_loop(60, 22, parts, wet=0.5, rev_sec=5.5, tone=0.8, comp=(-20, 1.6), air_db=9, presence_db=6)


def town_space_marines():
    root = 48
    def parts(buf, b):
        bar = 4 * b
        n_total = buf.shape[0]
        hum = lowpass(brown(n_total), 120) * 0.4 + 0.08 * sine(50, n_total) + 0.04 * sine(100, n_total)
        place(buf, pan(hum * (0.6 + 0.4 * fbm_curve(n_total, 0.2)), 0), 0, 0.5)
        for i in range(22):
            d = MARCH_CHORDS[i % 8]
            t0 = i * bar * SR
            place(buf, organ_chord(chord(root - 12, d, (0, 4)), bar + 0.3, 0.26, bright=0.4, spread=0.6), t0)
            place(buf, pan(choir2(deg(root - 12, d), bar + 0.4, 0.2, "oo", voices=8, attack=1.0), 0), t0)
            if i % 3 == 1:
                fa = anvil(RNG.choice([74, 77, 79]), 0.25)
                place(buf, pan(lowpass(fa, 2500), RNG.uniform(-0.8, 0.8)), t0 + RNG.uniform(0, 3) * b * SR)
        play_mel(buf, MARCH[:11], root, b, 6, lambda m, d, j: pan(brass(m, d, 0.25), 0.1), speed=2.0)
    return render_loop(62, 22, parts, wet=0.45, rev_sec=5.0, comp=(-20, 1.6))


def town_orks():
    root = 45
    def parts(buf, b):
        bar = 4 * b
        for i in range(32):
            t0 = i * bar * SR
            hplace(buf, pan(drum(0.9, 100, 45, 0.3, 0.55, 0.3), -0.1), t0, jitter=0.015)
            hplace(buf, pan(drum(0.9, 100, 45, 0.3, 0.35, 0.3), -0.1), t0 + 1.5 * b * SR, jitter=0.015)
            hplace(buf, pan(scrap_hit(0.35), 0.3), t0 + 1 * b * SR, jitter=0.015)
            hplace(buf, pan(scrap_hit(0.35), 0.3), t0 + 3 * b * SR, jitter=0.015)
            if i >= 4:
                tt = t0
                for d, beats in [(0, 1.5), (0, 0.5), (3, 1), (-2, 1)]:
                    hplace(buf, pan(soft_clip(bass(deg(root - 24, d), beats * b, 1.0) * 2, 2.5) * 0.3, 0), tt, jitter=0.012)
                    tt += beats * b * SR
            if RNG.random() < 0.45:  # workshop banging somewhere in the fort
                for k in range(RNG.integers(2, 5)):
                    place(buf, pan(lowpass(anvil(RNG.uniform(70, 82), 0.18), 3000), RNG.uniform(-0.9, 0.9)), t0 + (RNG.uniform(0, 3.5)) * b * SR)
            if i % 8 == 6:  # grunting laughter
                for k in range(4):
                    place(buf, pan(roar(0.18, 0.25, 40 - k, 25), 0.5), t0 + (2 + k * 0.22) * b * SR)
            if i % 4 == 2 and i >= 8:
                tt = t0
                for d, beats in ORK_RIFF:
                    hplace(buf, pan(soft_clip(brass(deg(root - 12, d), beats * b, 0.5), 2.0), 0.2), tt, jitter=0.015)
                    tt += beats * b * SR
    return render_loop(88, 32, parts, wet=0.2, rev_sec=1.5, tone=0.4, comp=(-18, 2.0), hp=40, sub_db=-5)


def town_chaos():
    root = 46
    def parts(buf, b):
        bar = 4 * b
        n_total = buf.shape[0]
        drone = drone_voice(root - 12, n_total, 0.3) + 0.1 * sine(midi_hz(root - 24), n_total)
        drone += highpass(lowpass(brown(n_total), 500), 90) * 0.12
        place(buf, pan(drone * (0.7 + 0.3 * fbm_curve(n_total, 0.12)), 0), 0, 0.5)
        place(buf, pan(air_layer(n_total, 0.008, 0.25), -0.3), 0)
        for i in range(20):
            t0 = i * bar * SR
            d = [0, 1, 0, 5][i % 4]
            place(buf, pan(choir2(deg(root - 12, d), bar + 0.5, 0.25, "oo", voices=8, detune=18, attack=1.2), -0.2), t0)
            place(buf, pan(choir2(deg(root - 12, d) + 1, bar + 0.5, 0.12, "oo", voices=6, detune=25, attack=1.5), 0.3), t0)
            if i % 2 == 0:
                place(buf, pan(lowpass(drum(2.0, 90, 55, 0.8, 0.45, 0.15), 1200), 0), t0)
            if RNG.random() < 0.5:
                place(buf, pan(chains(RNG.uniform(0.8, 1.6), 0.25), RNG.uniform(-0.9, 0.9)), t0 + RNG.uniform(0, 3) * b * SR)
            if i % 3 == 0:
                place(buf, pan(whisper(bar * 0.7, 0.06), RNG.uniform(-0.9, 0.9)), t0 + RNG.uniform(0, 1) * b * SR)
    return render_loop(56, 20, parts, wet=0.45, rev_sec=5.0, tone=0.6, comp=(-20, 1.6), hp=40, sub_db=-5, air_db=2)


# --- battle themes -------------------------------------------------------------


def battle_theme(f):
    """One 32-bar battle engine, re-voiced per faction ("" = shared default)."""
    cfg = {
        "": dict(root=50, bpm=120, prog=[0, 0, 5, 4, 0, 0, 3, 4]),
        "sororitas": dict(root=52, bpm=126, prog=[0, 5, 2, 6, 3, 0, 4, 4]),
        "space_marines": dict(root=48, bpm=120, prog=[0, 3, 4, 6, 0, 5, 6, 4]),
        "orks": dict(root=45, bpm=138, prog=[0, 0, 5, 4, 0, 0, 3, -2]),
        "chaos": dict(root=46, bpm=112, prog=[0, 1, 0, 5, 0, 1, 3, 4]),
    }[f]
    root, prog = cfg["root"], cfg["prog"]

    def parts(buf, b):
        bar = 4 * b
        for i in range(32):
            sec = i // 8   # 0 ostinato, 1 + theme, 2 half-time build, 3 climax
            d = prog[i % 8]
            t0 = i * bar * SR
            # ostinato
            for e in range(8):
                m = deg(root - 12, d) + (12 if e % 2 else 0)
                if f == "chaos":
                    m = deg(root - 12, d) + [0, 1, 0, 6][e % 4]
                inst = low_strings if f != "orks" else (lambda m_, d_, v_: soft_clip(bass(m_ - 12, d_, 1.0) * 2.2, 3.0) * 0.4 * v_)
                hplace(buf, pan(inst(m, 0.5 * b, 0.4), -0.3), t0 + e * 0.5 * b * SR, jitter=0.003)
            # drums
            if sec == 2:
                for beat in (0, 2):
                    hplace(buf, pan(taiko(0.9), 0), t0 + beat * b * SR)
                hplace(buf, pan(snare(0.4) if f != "orks" else scrap_hit(0.7), 0.25), t0 + 2 * b * SR)
            else:
                for beat in range(4):
                    tb = t0 + beat * b * SR
                    hplace(buf, pan(taiko(0.8 if beat % 2 == 0 else 0.5), 0), tb)
                    hplace(buf, pan(taiko(0.3, low=False), 0.35), tb + 0.75 * b * SR)
                    if f == "space_marines":
                        hplace(buf, pan(snare(0.18), 0.25), tb + 0.5 * b * SR)
                    if f == "orks" and beat in (1, 3):
                        hplace(buf, pan(scrap_hit(0.4), RNG.uniform(-0.6, 0.6)), tb)
                    if f == "sororitas" and beat == 0:
                        place(buf, pan(timpani(root - 24, 1.5, 0.5), -0.2), tb)
            if i % 4 == 3:
                for k in range(4):
                    hplace(buf, pan(tom(45 - 3 * k, 0.5), (k - 1.5) * 0.3), t0 + (3 + k / 4) * b * SR)
            # brass stabs (organ stabs for the Sisters)
            stab = (lambda m_, d_, v_: organ(m_, d_, v_ * 1.3, 1.3)) if f == "sororitas" else brass
            if f == "orks":
                stab = lambda m_, d_, v_: soft_clip(brass(m_, d_, v_), 2.2)
            for m in chord(root - 12, d, (0, 4)):
                hplace(buf, pan(stab(m, 0.5 * b, 0.6), 0.2), t0)
                hplace(buf, pan(stab(m, 0.5 * b, 0.5), 0.2), t0 + 2.5 * b * SR)
            # faction colour
            if sec >= 1:
                if f == "sororitas":
                    place(buf, pan(choir2(deg(root + 12, d), bar + 0.2, 0.2, "ah", female=True, voices=8, attack=0.1), 0.1), t0)
                elif f == "space_marines" or f == "":
                    place(buf, pan(choir2(deg(root - 12, d), bar + 0.2, 0.2, "ah", voices=8, attack=0.15), -0.1), t0)
                elif f == "orks" and i % 2 == 1:
                    for beat in (1, 3):
                        place(buf, pan(crowd_shout(root - 5, 0.3, 0.45, people=8), RNG.uniform(-0.4, 0.4)), t0 + beat * b * SR)
                elif f == "chaos":
                    for k, m in enumerate([deg(root, d), deg(root, d) + 1, deg(root, d) + 6]):
                        place(buf, pan(choir2(m, bar + 0.3, 0.16, "ah", voices=7, detune=25, attack=0.4, sour=0.4), (k - 1) * 0.6), t0)
                    if i % 2 == 0:
                        place(buf, pan(whisper(bar, 0.05), RNG.uniform(-0.9, 0.9)), t0)
            if sec == 3 and f == "chaos" and i % 2 == 1:   # screeching high strings
                for k in range(16):
                    hplace(buf, pan(strings(deg(root + 24, d) + (k % 2), 0.25 * b, 0.12), 0.4), t0 + k * 0.25 * b * SR, jitter=0.002)
            if i % 4 == 3:
                place(buf, pan(explosion(1.5, 0.22), RNG.uniform(-0.8, 0.8)), t0 + 3 * b * SR)
            if i in (7, 23):
                place(buf, pan(cymbal(bar, 0.45, swell=True), 0), t0)
            if i in (8, 24):
                place(buf, pan(cymbal(3.0, 0.4), 0), t0)
        # theme lines in sections 1 and 3
        mel = {"": MOTIF + MOTIF, "sororitas": HYMN, "space_marines": MARCH, "orks": ORK_RIFF * 8, "chaos": CHAOS_MEL}[f]
        if f == "":
            mel = MOTIF * 2
        for start in (8, 24):
            if f == "orks":
                for k in range(8):
                    tt = (start + k) * bar * SR
                    for dd, beats in ORK_RIFF:
                        hplace(buf, pan(soft_clip(brass(deg(root, dd), beats * b, 0.55), 2.2), 0.1), tt, jitter=0.006)
                        tt += beats * b * SR
                continue
            voice = {
                "": lambda m, d, j: pan(brass(m, d, 0.6), 0),
                "sororitas": lambda m, d, j: pan(choir2(m, d, 0.4, "ah", female=True, voices=8, attack=0.06), 0) + pan(organ(m - 12, d, 0.35, 1.1), -0.1),
                "space_marines": lambda m, d, j: pan(brass(m, d, 0.6), 0),
                "chaos": lambda m, d, j: pan(strings_ens(m, d, 0.42, attack=0.06, bright=3200), 0.15),
            }[f]
            octave = {"": 0, "sororitas": 12, "space_marines": 0, "chaos": 12}[f]
            play_mel(buf, mel, root + octave + (12 if start == 24 and f == "space_marines" else 0), b, start, voice, sour_from=9 if f == "chaos" else None)
    sub = {"orks": -4, "chaos": -4}.get(f, 0)
    return render_loop(cfg["bpm"], 32, parts, wet=0.22, rev_sec=2.0, hp=35 if sub else 28, sub_db=sub)


# --- stings -------------------------------------------------------------------


def sting_win():
    def parts(buf):
        root = 50
        for m, t, d in [(deg(root, 0), 0.0, 0.25), (deg(root, 2), 0.25, 0.25), (deg(root, 4), 0.5, 0.5)]:
            place(buf, pan(brass(m, d + 0.1, 0.8), 0), t * SR)
        place(buf, pan(timpani_roll(root - 24, 1.0, 0.5), -0.2), 0)
        for m in [root, root + 4, root + 7, root + 12]:  # bright major ending
            place(buf, pan(brass(m, 2.5, 0.6), RNG.uniform(-0.4, 0.4)), 1.0 * SR)
            place(buf, pan(choir2(m + 12, 2.6, 0.25, female=True), 0), 1.0 * SR)
        place(buf, pan(timpani(root - 24, 3.0, 0.9), 0), 1.0 * SR)
        place(buf, pan(cymbal(3.0, 0.5), 0.2), 1.0 * SR)
        place(buf, pan(bell(root + 24, 4, 0.3), 0.3), 1.0 * SR)
    return render_sting(4, parts)


def sting_lose():
    def parts(buf):
        root = 50
        for m, t in [(deg(root, 4), 0.0), (deg(root, 3), 0.7), (deg(root, 2) - 1, 1.4)]:
            place(buf, pan(brass(m - 12, 0.8, 0.6), 0), t * SR)
        for m in [root - 12, root - 9, root - 6]:
            place(buf, pan(choir2(m, 3.0, 0.35, "oo", sour=0.5), 0), 2.0 * SR)
        place(buf, pan(drum(2.5, 60, 32, 1.0, 0.8, 0.05), 0), 2.0 * SR)
        place(buf, pan(wind(4.0, 0.2), 0), 2.0 * SR)
    return render_sting(6, parts)


def sting_level_up():
    def parts(buf):
        root = 62
        for k in range(12):   # harp glissando up the chord
            m = deg(root - 12, [0, 2, 4][k % 3] + 7 * (k // 3))
            place(buf, pan(pluck(m, 2.0, 0.35, bright=0.6), (k - 6) * 0.08), k * 0.045 * SR)
        for k, m in enumerate([root, root + 3, root + 7, root + 12]):
            place(buf, pan(bell(m, 3.0, 0.3), (k - 1.5) * 0.3), (0.55 + k * 0.05) * SR)
        for m in [root - 12, root - 5, root, root + 4]:
            place(buf, pan(choir2(m, 2.4, 0.3, "ah", female=m > root - 6, attack=0.15), 0), 0.5 * SR)
            place(buf, pan(brass(m - 12, 1.6, 0.3), 0), 0.55 * SR)
        place(buf, pan(cymbal(3.0, 0.35), 0.0), 0.55 * SR)
    return render_sting(3.5, parts)


def sting_handover():
    def parts(buf):
        place(buf, pan(bell(50, 5.0, 0.6), 0), 0)
        place(buf, pan(bell(45, 5.0, 0.4), 0.2), 1.6 * SR)
        place(buf, pan(choir2(38, 3.5, 0.3, "oo", attack=0.8), 0), 0.2 * SR)
        tr = timpani_roll(26, 2.5, 0.25, crescendo=False)
        tr *= np.clip(1 - np.arange(len(tr)) / (2.5 * SR), 0, 1)
        place(buf, pan(tr, 0), 0.6 * SR)
    return render_sting(4.5, parts, wet=0.45)


def sting_new_week():
    def parts(buf):
        place(buf, pan(timpani_roll(38, 1.4, 0.4), -0.1), 0)
        for k in range(8):
            place(buf, pan(snare(0.15 + 0.03 * k), 0.3), k * 0.09 * SR)
        for m, t in [(50, 1.4), (53, 1.7), (57, 2.0)]:
            place(buf, pan(brass(m, 2.4 - (t - 1.4), 0.6), 0), t * SR)
        place(buf, pan(snare(0.4), 0.3), 1.4 * SR)
        place(buf, pan(bell(74, 3.0, 0.3), 0.4), 2.0 * SR)
    return render_sting(4.0, parts)


def sting_victory():
    def parts(buf):
        root = 50
        for m, t, d in [(root, 0.0, 0.5), (root + 2, 0.5, 0.5), (root + 3, 1.0, 0.5), (root + 7, 1.5, 1.5), (root + 5, 3.0, 0.5), (root + 3, 3.5, 0.5), (root + 2, 4.0, 1.0)]:
            place(buf, pan(brass(m, d + 0.1, 0.8), 0), t * SR)
        place(buf, pan(timpani_roll(root - 24, 1.0, 0.5), -0.2), 4.0 * SR)
        for m in [root, root + 4, root + 7, root + 12, root + 16]:
            place(buf, pan(choir2(m, 5.0, 0.3), RNG.uniform(-0.5, 0.5)), 5.0 * SR)
            place(buf, pan(organ(m - 12, 5.0, 0.5), 0), 5.0 * SR)
        for k in range(3):
            place(buf, pan(bell(root + 12 + 7 * k, 5, 0.35), (k - 1) * 0.5), (5.0 + k * 0.3) * SR)
        place(buf, pan(timpani(root - 24, 3.0, 1.0), 0), 5.0 * SR)
        place(buf, pan(cymbal(4.0, 0.5), 0), 5.0 * SR)
    return render_sting(10, parts)


def victory_finale(f):
    """Final-victory piece per faction: the faction melody as a slow tutti, then a
    bright major chord that rings out. About 25-30 seconds."""
    cfg = {
        "sororitas": (52, HYMN[:10], 60),
        "space_marines": (48, MARCH[:11], 66),
        "orks": (45, ORK_RIFF * 4, 92),
        "chaos": (46, CHAOS_MEL[:9], 56),
    }[f]
    root, mel, bpm = cfg
    b = 60.0 / bpm
    total_beats = sum(x for _, x in mel)

    def parts(buf):
        t_end = total_beats * b
        lead = {
            "sororitas": lambda m, d, j: pan(choir2(m, d, 0.45, "ah", female=True, voices=8, attack=0.1), 0) + pan(organ(m - 12, d, 0.4, 1.2), -0.1),
            "space_marines": lambda m, d, j: pan(brass(m, d, 0.7), 0) + pan(brass(m - 12, d, 0.4), -0.1),
            "orks": lambda m, d, j: pan(soft_clip(brass(m, d, 0.8), 2.2), 0) + pan(soft_clip(bass(m - 24, d, 1.0) * 2, 2.5) * 0.4, 0),
            "chaos": lambda m, d, j: pan(strings_ens(m, d, 0.5, attack=0.1, bright=3200), 0.1) + pan(choir2(m - 12, d, 0.25, "ah", voices=7, detune=20), -0.2),
        }[f]
        oct_ = 12 if f in ("sororitas", "chaos") else 0
        play_mel(buf, mel, root + oct_, b, 0, lead)
        # accompaniment: chords each bar
        bars = int(np.ceil(total_beats / 4))
        chords_ = {"sororitas": HYMN_CHORDS, "space_marines": MARCH_CHORDS, "orks": [0, 0, 5, 4], "chaos": CHAOS_CHORDS}[f]
        for i in range(bars):
            d = chords_[i % len(chords_)]
            t0 = i * 4 * b * SR
            for k, m in enumerate(chord(root - 12, d)):
                place(buf, pan(strings_ens(m, 4 * b + 0.3, 0.25, attack=0.3), (k - 1) * 0.5), t0)
            place(buf, pan(timpani(root - 24 + (7 if d in (4, 6) else 0), 2.0, 0.5), -0.2), t0)
            if f == "orks":
                for beat in range(4):
                    hplace(buf, pan(taiko(0.7), 0), t0 + beat * b * SR)
                if i % 2 == 1:
                    place(buf, pan(crowd_shout(root - 5, 0.4, 0.5), 0.2), t0 + 3 * b * SR)
            if f == "space_marines":
                for beat in range(4):
                    hplace(buf, pan(snare(0.2), 0.25), t0 + beat * b * SR)
        place(buf, pan(timpani_roll(root - 24, 2 * b, 0.5), -0.2), (t_end - 2 * b) * SR)
        place(buf, pan(cymbal(2 * b, 0.4, swell=True), 0), (t_end - 2 * b) * SR)
        # the final chord: major (Picardy third) for the Imperium and the Orks, a
        # cold open fifth with a tritone above it for Chaos
        top = [0, 4, 7, 12, 16] if f != "chaos" else [0, 7, 12, 18, 19]
        te = t_end * SR
        for m in top:
            place(buf, pan(choir2(root + m, 7.0, 0.22, "ah", voices=8, female=f == "sororitas", attack=0.1), RNG.uniform(-0.4, 0.4)), te)
            place(buf, pan(organ(root + m - 12, 7.0, 0.35, 1.0), 0), te)
            if f in ("space_marines", "orks"):
                place(buf, pan(brass(root + m - 12, 5.0, 0.4), 0), te)
        place(buf, pan(timpani(root - 24, 4.0, 1.0), 0), te)
        place(buf, pan(cymbal(5.0, 0.5), 0), te)
        for k in range(3):
            place(buf, pan(bell(root + 12 + [0, 7, 12][k], 7, 0.3), (k - 1) * 0.5), te + k * 0.25 * SR)
        if f == "orks":
            place(buf, pan(crowd_shout(root - 3, 2.0, 1.0, people=18, vowel="ah"), 0), te + 0.4 * SR)
        if f == "chaos":
            place(buf, pan(roar(3.0, 0.6, 26, 20), 0), te + 0.3 * SR)
    return render_sting(total_beats * b + 8, parts, wet=0.4, rev_sec=4.0)


def sting_spawn():
    """A Chaos hero is twisted into a Spawn: choir warps, wet thud, roar, screech."""
    def parts(buf):
        for k, m in enumerate([46, 49, 53, 58]):
            place(buf, pan(choir2(m, 4.0, 0.3, "ah", voices=8, detune=20, attack=0.3, sour=3.0), (k - 1.5) * 0.4), 0)
        place(buf, pan(lowpass(noise(int(0.4 * SR)), 500) * exp_env(int(0.4 * SR), 0.06) * 1.2 + sine(45, int(0.4 * SR)) * exp_env(int(0.4 * SR), 0.1), 0), 3.6 * SR)
        place(buf, pan(roar(2.2, 1.0, 30, 28), 0), 3.8 * SR)
        for k in range(24):
            place(buf, pan(strings(82 + (k % 2), 0.12, 0.25), 0.3), (4.2 + k * 0.08) * SR)
    return render_sting(7, parts, wet=0.4)


# --- ambience beds (Ambience bus, under the music) -----------------------------


def amb_map():
    """Wind over an ash plain, distant artillery, far-off gunfire, embers."""
    dur = 64.0
    n = int(dur * SR)
    buf = np.zeros((n + int(6 * SR), 2))
    place(buf, pan(wind(dur + 6, 1.0, 120, 700, 0.1), -0.3), 0, 0.5)
    place(buf, pan(wind(dur + 6, 1.0, 300, 1500, 0.15), 0.3), 0, 0.25)
    t = 2.0
    while t < dur:
        boom = lowpass(explosion(RNG.uniform(1.5, 2.5), 0.5), RNG.uniform(250, 500))
        place(buf, pan(boom, RNG.uniform(-0.9, 0.9)), t * SR)
        t += RNG.uniform(5, 11)
    t = 6.0
    while t < dur:
        for k in range(RNG.integers(3, 8)):
            n_ = int(0.25 * SR)
            pop = lowpass(noise(n_), 1200) * exp_env(n_, 0.03)
            place(buf, pan(pop, RNG.uniform(-0.9, 0.9)), (t + k * RNG.uniform(0.08, 0.14)) * SR, 0.12)
        t += RNG.uniform(7, 15)
    place(buf, pan(fire_crackle(dur + 6, 0.25, 6), 0.4), 0)
    y = reverb(buf, reverb_ir(3.5, 0.4, 0.06), 0.45)
    return master_loop(wrap_loop(y, n), low_db=-1, presence_db=0, air_db=0, comp=(-22, 1.5))


def amb_town():
    """Inside the stronghold walls: hearth fire, muffled wind, far-off work."""
    dur = 48.0
    n = int(dur * SR)
    buf = np.zeros((n + int(5 * SR), 2))
    place(buf, pan(lowpass(wind(dur + 5, 1.0, 100, 500, 0.08), 400), 0), 0, 0.35)
    place(buf, pan(fire_crackle(dur + 5, 0.5, 14), -0.3), 0)
    t = 3.0
    while t < dur:
        place(buf, pan(lowpass(anvil(RNG.uniform(72, 80), 0.15), 1800), RNG.uniform(-0.9, 0.9)), t * SR)
        t += RNG.uniform(2.5, 7)
    y = reverb(buf, reverb_ir(2.5, 0.4, 0.03), 0.35)
    return master_loop(wrap_loop(y, n), low_db=0, presence_db=0, air_db=0, comp=(-22, 1.5))


def amb_battle():
    """Behind a battle: constant distant fire and explosions, wind, shouting."""
    dur = 40.0
    n = int(dur * SR)
    buf = np.zeros((n + int(5 * SR), 2))
    place(buf, pan(wind(dur + 5, 1.0, 150, 900, 0.2), 0), 0, 0.3)
    t = 0.5
    while t < dur:
        boom = lowpass(explosion(RNG.uniform(1.2, 2.0), 0.6), RNG.uniform(400, 900))
        place(buf, pan(boom, RNG.uniform(-0.9, 0.9)), t * SR)
        t += RNG.uniform(1.5, 4)
    t = 0.2
    while t < dur:
        for k in range(RNG.integers(4, 12)):
            n_ = int(0.2 * SR)
            pop = bandpass(noise(n_), 300, 2500) * exp_env(n_, 0.025)
            place(buf, pan(pop, RNG.uniform(-0.9, 0.9)), (t + k * RNG.uniform(0.06, 0.12)) * SR, 0.18)
        t += RNG.uniform(1.0, 3.0)
    y = reverb(buf, reverb_ir(3.0, 0.4, 0.05), 0.5)
    return master_loop(wrap_loop(y, n), low_db=-1, presence_db=0, air_db=0, comp=(-20, 1.8))


FACTIONS = ["sororitas", "space_marines", "orks", "chaos"]

MUSIC = {
    "title": music_title,
    "map_sororitas": music_sororitas,
    "map_space_marines": music_space_marines,
    "map_orks": music_orks,
    "map_chaos": music_chaos,
    "town_sororitas": town_sororitas,
    "town_space_marines": town_space_marines,
    "town_orks": town_orks,
    "town_chaos": town_chaos,
    "battle": lambda: battle_theme(""),
    **{f"battle_{f}": (lambda f=f: battle_theme(f)) for f in FACTIONS},
}

AMBIENCE = {"amb_map": amb_map, "amb_town": amb_town, "amb_battle": amb_battle}

STINGS = {
    "win": sting_win,
    "lose": sting_lose,
    "level_up": sting_level_up,
    "handover": sting_handover,
    "new_week": sting_new_week,
    "victory": sting_victory,
    "spawn": sting_spawn,
    **{f"victory_{f}": (lambda f=f: victory_finale(f)) for f in FACTIONS},
}
