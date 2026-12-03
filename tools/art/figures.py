"""Parametric figure rigs drawn into an artlib.Canvas.

Every figure faces right in a three-quarter view. (cx, base) is the point between
the feet; H is the height from feet to the top of the head. Shapes are in units of
u = H / 100, with y growing downwards (so the head is at about -88u).
"""
import math

from artlib import (P_ARMOUR, P_CLOTH, P_DARK, P_FIRE, P_GLOW, P_HAIR, P_METAL,
                    P_PARCH, P_SKIN, P_TRIM)


def _pt(cx, base, u, x, y):
    return (cx + x * u, base + y * u)


def _rot(p, c, ang):
    s, co = math.sin(ang), math.cos(ang)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * co - y * s, c[1] + x * s + y * co)


def _limb(cv, a, b, w, part, taper=0.85):
    """A tapered limb segment with rounded ends, outlined as one shape."""
    ang = math.atan2(b[1] - a[1], b[0] - a[0]) + math.pi / 2
    ra, rb = w / 2, w / 2 * taper
    pts = [(a[0] + math.cos(ang) * ra, a[1] + math.sin(ang) * ra), (b[0] + math.cos(ang) * rb, b[1] + math.sin(ang) * rb),
           (b[0] - math.cos(ang) * rb, b[1] - math.sin(ang) * rb), (a[0] - math.cos(ang) * ra, a[1] - math.sin(ang) * ra)]
    cv.poly(pts, part)
    sid = cv._n
    cv.round_cap(a, ra, part, sid)
    cv.round_cap(b, rb, part, sid)


# --- weapons ------------------------------------------------------------------


def weapon(cv, kind, grip, u, ang=-0.12, scale=1.0, rng=None):
    """Draws a weapon held at `grip`, pointing along `ang` (radians, 0 = right)."""
    s = u * scale

    def R(x, y):
        return _rot((grip[0] + x * s, grip[1] + y * s), grip, ang)

    if kind in ("rifle", "bolter", "heavy", "lasgun", "shoota", "plasma", "meltagun", "gauss"):
        L = {"rifle": 30, "bolter": 30, "lasgun": 34, "shoota": 30, "heavy": 42, "plasma": 32, "meltagun": 30, "gauss": 40}[kind]
        thick = {"heavy": 9, "bolter": 7, "shoota": 7}.get(kind, 6)
        cv.poly([R(-10, -thick / 2), R(L * 0.65, -thick / 2), R(L * 0.65, thick / 2), R(-10, thick / 2)], P_DARK)
        cv.poly([R(L * 0.6, -thick * 0.3), R(L, -thick * 0.3), R(L, thick * 0.3), R(L * 0.6, thick * 0.3)], P_METAL)
        cv.poly([R(2, thick / 2), R(8, thick / 2), R(6, thick / 2 + 8), R(1, thick / 2 + 8)], P_DARK)   # magazine
        cv.poly([R(-10, -thick / 2), R(-16, -thick / 2 + 1), R(-16, thick / 2 + 3), R(-10, thick / 2)], P_DARK)  # stock
        cv.detail([R(0, 0), R(L * 0.6, 0)])
        if kind == "heavy":
            cv.poly([R(5, -thick / 2 - 6), R(L * 0.5, -thick / 2 - 6), R(L * 0.5, -thick / 2), R(5, -thick / 2)], P_TRIM)
        if kind == "shoota":
            cv.poly([R(L * 0.2, -thick / 2 - 4), R(L * 0.4, -thick / 2 - 4), R(L * 0.4, -thick / 2), R(L * 0.2, -thick / 2)], P_TRIM)
        if kind == "plasma":
            for k in range(7):
                cv.glow_dot(R(-4 + k * L * 0.1, -thick * 0.15), 2.6 * s)
            cv.glow_dot(R(L + 1, 0), 3.5 * s)
        if kind == "gauss":
            for k in range(3):
                cv.glow_dot(R(L * 0.15 + k * 6, 0), 2.2 * s)
            cv.glow_dot(R(L + 1, 0), 3 * s)
        if kind == "meltagun":
            cv.glow_dot(R(L + 1, 0), 2.5 * s)
        return R(L, 0)
    if kind == "flamer":
        L = 30
        cv.poly([R(-6, -3), R(L, -2.5), R(L, 2.5), R(-6, 4)], P_METAL)
        cv.ellipse([*R(-4, 4), *R(8, 13)] if False else [grip[0] - 5 * s, grip[1] + 3 * s, grip[0] + 7 * s, grip[1] + 12 * s], P_TRIM)
        tip = R(L, 0)
        # jet of fire
        pts = [tip]
        for k in range(1, 9):
            pts.append(R(L + k * 6, -k * 1.4 + (rng.uniform(-2, 2) if rng else 0)))
        for k in range(8, 0, -1):
            pts.append(R(L + k * 6, k * 1.4 + (rng.uniform(-2, 2) if rng else 0)))
        cv.poly(pts, P_FIRE, outline=False)
        for k in range(3, 9, 2):
            cv.glow_dot(R(L + k * 6, 0), (1.5 + k * 0.4) * s)
        return tip
    if kind == "pistol":
        cv.poly([R(-2, -3), R(13, -3), R(13, 2), R(-2, 2)], P_DARK)
        cv.poly([R(-1, 1), R(3, 1), R(1, 8), R(-3, 8)], P_DARK)
        return R(13, 0)
    if kind in ("sword", "power_sword", "chainsword", "daemon_sword"):
        L = 34
        w = 2.2 if kind != "chainsword" else 3.4
        ang2 = ang - 1.1
        def Q(x, y):
            return _rot((grip[0] + x * s, grip[1] + y * s), grip, ang2)
        cv.poly([Q(-3, -5), Q(1, -5), Q(1, 5), Q(-3, 5)], P_TRIM)        # crossguard
        cv.poly([Q(-8, -1.5), Q(-3, -1.5), Q(-3, 1.5), Q(-8, 1.5)], P_DARK)  # handle
        cv.poly([Q(1, -w), Q(L, -w * 0.6), Q(L + 4, 0), Q(L, w * 0.6), Q(1, w)], P_METAL)
        if kind == "chainsword":
            for k in range(3, L, 3):
                cv.poly([Q(k, w), Q(k + 1.5, w + 1.6), Q(k + 3, w)], P_METAL, outline=False)
            cv.poly([Q(1, -w), Q(12, -w), Q(12, w), Q(1, w)], P_CLOTH)
        if kind in ("power_sword", "daemon_sword"):
            for k in range(6, L, 6):
                cv.glow_dot(Q(k, 0), 1.6 * s)
        if kind == "daemon_sword":
            cv.glow_dot(Q(-1, 0), 2.5 * s)
        cv.detail([Q(2, 0), Q(L, 0)])
        return Q(L, 0)
    if kind in ("axe", "choppa"):
        ang2 = ang - 1.0
        def Q(x, y):
            return _rot((grip[0] + x * s, grip[1] + y * s), grip, ang2)
        cv.poly([Q(-10, -1.8), Q(26, -1.8), Q(26, 1.8), Q(-10, 1.8)], P_DARK)
        cv.poly([Q(14, -2), Q(30, -3), Q(34, -14), Q(20, -16), Q(14, -9)], P_METAL)
        cv.detail([Q(16, -4), Q(30, -6)])
        return Q(30, -10)
    if kind == "hammer":
        ang2 = ang - 1.2
        def Q(x, y):
            return _rot((grip[0] + x * s, grip[1] + y * s), grip, ang2)
        cv.poly([Q(-10, -1.8), Q(28, -1.8), Q(28, 1.8), Q(-10, 1.8)], P_DARK)
        cv.poly([Q(24, -9), Q(36, -9), Q(36, 9), Q(24, 9)], P_TRIM)
        cv.glow_dot(Q(30, 0), 3 * s)
        return Q(36, 0)
    if kind == "staff":
        ang2 = -math.pi / 2 + 0.12
        def Q(x, y):
            return _rot((grip[0] + x * s, grip[1] + y * s), grip, ang2)
        cv.poly([Q(-24, -1.6), Q(30, -1.6), Q(30, 1.6), Q(-24, 1.6)], P_DARK)
        top = Q(33, 0)
        cv.ellipse([top[0] - 5 * s, top[1] - 5 * s, top[0] + 5 * s, top[1] + 5 * s], P_TRIM)
        cv.glow_dot(top, 3.5 * s)
        return top
    if kind == "fist":
        cv.ellipse([grip[0] - 7 * s, grip[1] - 7 * s, grip[0] + 8 * s, grip[1] + 8 * s], P_ARMOUR)
        cv.detail([(grip[0] - 2 * s, grip[1] - 5 * s), (grip[0] - 2 * s, grip[1] + 5 * s)])
        cv.glow_dot((grip[0] + 6 * s, grip[1]), 2 * s)
        return grip
    if kind == "claws":
        for k in (-1, 0, 1):
            a = ang - 0.5 + k * 0.22
            tip = (grip[0] + math.cos(a) * 24 * s, grip[1] + math.sin(a) * 24 * s)
            cv.line([grip, tip], P_METAL, 2.2 * s)
            cv.glow_dot(tip, 1.4 * s)
        return grip
    if kind == "bone_claws":
        for k in (-1, 0, 1):
            a = ang - 0.3 + k * 0.3
            mid = (grip[0] + math.cos(a) * 10 * s, grip[1] + math.sin(a) * 10 * s - 3 * s)
            tip = (grip[0] + math.cos(a + 0.5) * 20 * s, grip[1] + math.sin(a + 0.5) * 20 * s)
            cv.poly([grip, mid, tip, (mid[0] + 2 * s, mid[1] + 3 * s)], P_METAL)
        return grip
    if kind == "censer":
        end = (grip[0] + 4 * s, grip[1] + 14 * s)
        cv.line([grip, end], P_METAL, 1.2 * s)
        cv.ellipse([end[0] - 4 * s, end[1] - 3 * s, end[0] + 4 * s, end[1] + 5 * s], P_TRIM)
        cv.glow_dot((end[0], end[1] + 1 * s), 2 * s)
        return end
    return grip


# --- humanoids ----------------------------------------------------------------

DEFAULT = dict(
    torso_w=15, hip_w=11, leg_w=8, arm_w=7, pauldron=0, pauldron_part=P_ARMOUR,
    head="helmet", head_r=7, hunch=0.0, torso_part=P_ARMOUR, arm_part=P_ARMOUR, leg_part=P_ARMOUR,
    weapon="rifle", weapon2=None, pack=None, cloak=False, tabard=False, robe=False, horns=False,
    halo=False, hood=False, spikes=False, extra_arms=0, tentacles=0, crest=False, banner=False,
    trophies=False, tusks=False, ears=False, eyes=True, belt=True, seals=True, stance=1.0,
    hood_part=P_CLOTH, aim=-0.1, lean=0.0, arm_pose="aim", scale_head=1.0, collar=False,
    cloak_part=P_CLOTH, weapon_scale=1.0, weapon2_scale=1.0, horn_scale=1.0,
)


def humanoid(cv, cx, base, H, spec, rng):
    p = dict(DEFAULT)
    p.update(spec)
    u = H / 100.0
    hunch = p["hunch"]
    lean = p["lean"]

    def P(x, y):
        # lean shifts the upper body forward with height
        return _pt(cx, base, u, x + lean * (-y) * 0.15, y)

    tw, hw, lw = p["torso_w"], p["hip_w"], p["leg_w"]
    neck_y = -80 + hunch * 8
    head_c = P(2 + hunch * 9, -88 + hunch * 12)
    head_r = p["head_r"] * p["scale_head"]
    sh_y = -76 + hunch * 6

    # Cloak and back items first (behind the body).
    if p["banner"]:
        pole_top = P(-tw - 4, -150)
        cv.line([P(-tw - 4, -30), pole_top], P_DARK, 2.0 * u)
        cv.poly([P(-tw - 4, -148), P(-tw - 34, -146), P(-tw - 30, -112), P(-tw - 20, -118), P(-tw - 10, -108), P(-tw - 4, -114)], P_CLOTH)
        cv.ellipse([pole_top[0] - 4 * u, pole_top[1] - 4 * u, pole_top[0] + 4 * u, pole_top[1] + 4 * u], P_TRIM)
    if p["trophies"]:
        pole_top = P(-tw + 2, -140)
        cv.line([P(-tw + 2, -70), pole_top], P_DARK, 1.6 * u)
        for k in range(3):
            c = P(-tw + 2 + (-1) ** k * 4, -132 + k * 9)
            cv.ellipse([c[0] - 3.4 * u, c[1] - 3.8 * u, c[0] + 3.4 * u, c[1] + 3.8 * u], P_PARCH)
            cv.detail([(c[0] - 1.5 * u, c[1]), (c[0] - 0.5 * u, c[1])])
    if p["cloak"]:
        cv.poly([P(-tw + 2, sh_y - 2), P(tw * 0.2, sh_y - 2), P(-tw * 0.4, -4), P(-tw - 16, 2), P(-tw - 10, -30)], p["cloak_part"])
        cv.detail([P(-tw, sh_y + 10), P(-tw - 8, -10)])
    if p["pack"] in ("back", "jump", "reactor"):
        cv.poly([P(-tw - 6, sh_y - 4), P(-tw + 6, sh_y - 6), P(-tw + 6, -52), P(-tw - 7, -50)], P_ARMOUR)
        cv.detail([P(-tw - 5, sh_y + 6), P(-tw + 5, sh_y + 6)])
        if p["pack"] in ("reactor", "jump"):
            for k in (0, 1):
                ex = P(-tw - 4 + k * 6, sh_y - 6)
                cv.poly([ex, (ex[0] + 3 * u, ex[1]), (ex[0] + 3 * u, ex[1] - 8 * u), (ex[0], ex[1] - 8 * u)], P_METAL)
        if p["pack"] == "jump":
            for k in (0, 1):
                n = P(-tw - 5 + k * 7, -50)
                flame = [n, (n[0] + 3 * u, n[1]), (n[0] + 1.5 * u + rng.uniform(-2, 2) * u, n[1] + 22 * u)]
                cv.poly(flame, P_FIRE, outline=False)
                cv.glow_dot((n[0] + 1.5 * u, n[1] + 6 * u), 3 * u)
    if p["halo"]:
        hc = (head_c[0] - 5 * u, head_c[1] - 3 * u)
        r = head_r * 2.5 * u
        ring = int(2.6 * u)
        for d in (cv.md, cv.idd):
            d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], outline=255 if d is cv.md else 250, width=ring)
        cv.pd.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], outline=P_TRIM, width=ring)
        for k in range(12):
            a = k / 12 * math.tau
            q = (hc[0] + math.cos(a) * r, hc[1] + math.sin(a) * r)
            t = (hc[0] + math.cos(a) * (r + 5 * u), hc[1] + math.sin(a) * (r + 5 * u))
            n = (math.cos(a + math.pi / 2) * 1.6 * u, math.sin(a + math.pi / 2) * 1.6 * u)
            cv.poly([(q[0] + n[0], q[1] + n[1]), t, (q[0] - n[0], q[1] - n[1])], P_TRIM)
    if p["tentacles"]:
        for k in range(p["tentacles"]):
            start = P(-tw * 0.5 + k * 4, sh_y + 6)
            pts = [start]
            a = -2.2 - k * 0.4
            x, y = start
            for j in range(8):
                a += rng.uniform(-0.5, 0.5)
                x += math.cos(a) * 5 * u
                y += math.sin(a) * 5 * u
                pts.append((x, y))
            for j in range(len(pts) - 1):
                cv.line([pts[j], pts[j + 1]], P_SKIN, (4.5 - j * 0.45) * u, outline=False)

    # Legs.
    st = p["stance"]
    hip_l, hip_r = P(-hw * 0.5, -46), P(hw * 0.5, -46)
    knee_l, knee_r = P(-hw * 0.6 - 4 * st, -24), P(hw * 0.6 + 5 * st, -25)
    foot_l, foot_r = P(-hw * 0.6 - 9 * st, -2), P(hw * 0.6 + 9 * st, -2)
    if p["robe"]:
        cv.poly([P(-hw - 2, -48), P(hw + 2, -48), P(hw + 10 * st, -4), P(-hw - 12 * st, -4)], P_CLOTH)
        cv.detail([P(-2, -44), P(-5, -6)])
        cv.detail([P(5, -44), P(8, -6)])
        for f in (foot_l, foot_r):
            cv.poly([(f[0] - 4 * u, f[1] - 3 * u), (f[0] + 7 * u, f[1] - 3 * u), (f[0] + 8 * u, f[1] + 2 * u), (f[0] - 4 * u, f[1] + 2 * u)], P_DARK)
    else:
        for hip, knee, foot in ((hip_l, knee_l, foot_l), (hip_r, knee_r, foot_r)):
            _limb(cv, hip, knee, lw * 1.15 * u, p["leg_part"], 0.8)
            _limb(cv, knee, foot, lw * 0.95 * u, p["leg_part"], 1.1)
            kw = p.get("knee_w", lw) * 0.55
            cv.ellipse([knee[0] - kw * u, knee[1] - kw * 0.85 * u, knee[0] + kw * u, knee[1] + kw * 0.85 * u], P_TRIM if p["leg_part"] == P_ARMOUR else p["leg_part"])
            cv.poly([(foot[0] - lw * 0.6 * u, foot[1] - 4 * u), (foot[0] + lw * 0.9 * u, foot[1] - 3 * u), (foot[0] + lw * 1.1 * u, foot[1] + 2 * u), (foot[0] - lw * 0.6 * u, foot[1] + 2 * u)], P_DARK)

    # Torso.
    torso = [P(-tw, sh_y), P(tw, sh_y), P(tw * 0.8, -58), P(hw, -46), P(-hw, -46), P(-tw * 0.85, -58)]
    cv.poly(torso, p["torso_part"])
    cv.detail([P(-tw * 0.7, -62), P(tw * 0.7, -62)])
    cv.detail([P(0, sh_y + 2), P(0, -50)])
    if p["torso_part"] == P_ARMOUR:
        # chest eagle / emblem plate
        cv.poly([P(-tw * 0.6, sh_y + 3), P(0, sh_y + 8), P(tw * 0.6, sh_y + 3), P(tw * 0.5, sh_y + 6), P(0, sh_y + 11), P(-tw * 0.5, sh_y + 6)], P_TRIM)
    if p["belt"]:
        cv.poly([P(-hw - 1, -50), P(hw + 1, -50), P(hw + 1, -45), P(-hw - 1, -45)], P_DARK)
        cv.ellipse([*P(-2.5, -51), *P(2.5, -44)], P_TRIM)
    if p["tabard"]:
        cv.poly([P(-4, -47), P(5, -47), P(6, -22), P(0, -18), P(-5, -22)], P_CLOTH)
    if p["seals"]:
        for k, x in enumerate((-tw * 0.5, tw * 0.45)):
            c = P(x, -56 + k * 2)
            cv.ellipse([c[0] - 2.6 * u, c[1] - 2.6 * u, c[0] + 2.6 * u, c[1] + 2.6 * u], P_CLOTH)
            cv.poly([(c[0] - 1.6 * u, c[1] + 2 * u), (c[0] + 1.6 * u, c[1] + 2 * u), (c[0] + 1.2 * u, c[1] + 10 * u), (c[0] - 1.8 * u, c[1] + 9 * u)], P_PARCH)
    if p["collar"]:
        cv.poly([P(-tw * 0.7, sh_y - 2), P(tw * 0.7, sh_y - 2), P(tw * 0.5, sh_y - 10), P(-tw * 0.5, sh_y - 10)], P_ARMOUR)

    # Arms and weapons.
    sh_l, sh_r = P(-tw + 3, sh_y + 2), P(tw - 2, sh_y + 2)
    aw = p["arm_w"] * u
    grip = P(tw + 8, -62 + hunch * 4)
    off_grip = P(tw + 2, -60)
    tip = grip
    if p["arm_pose"] == "aim":
        elbow_r = P(tw + 2, -60)
        elbow_l = P(-2, -58)
        _limb(cv, sh_r, elbow_r, aw, p["arm_part"])
        tip = weapon(cv, p["weapon"], grip, u, p["aim"], scale=p["weapon_scale"], rng=rng)
        _limb(cv, elbow_r, grip, aw * 0.9, p["arm_part"])
        _limb(cv, sh_l, elbow_l, aw, p["arm_part"])
        _limb(cv, elbow_l, (grip[0] + 6 * u, grip[1] + 1 * u), aw * 0.9, p["arm_part"])
    elif p["arm_pose"] == "raise":
        hand = P(tw + 10, -96)
        _limb(cv, sh_r, P(tw + 10, -80), aw, p["arm_part"])
        _limb(cv, P(tw + 10, -80), hand, aw * 0.9, p["arm_part"])
        tip = weapon(cv, p["weapon"], hand, u, -0.6, scale=p["weapon_scale"], rng=rng)
        lh = P(-tw - 2, -54)
        _limb(cv, sh_l, P(-tw - 4, -62), aw, p["arm_part"])
        _limb(cv, P(-tw - 4, -62), lh, aw * 0.9, p["arm_part"])
        if p["weapon2"]:
            weapon(cv, p["weapon2"], lh, u, 0.3, scale=p["weapon2_scale"], rng=rng)
    elif p["arm_pose"] == "reach":
        for sh, dy in ((sh_l, 3), (sh_r, 0)):
            el = (sh[0] + 10 * u, sh[1] + 4 * u + dy * u)
            hand = (el[0] + 12 * u, el[1] + 2 * u)
            _limb(cv, sh, el, aw, p["arm_part"])
            _limb(cv, el, hand, aw * 0.85, p["arm_part"])
            if p["weapon"] in ("claws", "bone_claws", "fist"):
                weapon(cv, p["weapon"], hand, u, 0.2, rng=rng)
            else:
                for k in range(3):
                    cv.line([hand, (hand[0] + 5 * u, hand[1] + (k - 1) * 2.5 * u)], p["arm_part"], 1.6 * u, outline=False)
    elif p["arm_pose"] == "dual":
        for sh, g, a, wpn, sc in ((sh_l, P(tw + 2, -56), 0.15, p["weapon2"] or p["weapon"], p["weapon2_scale"]), (sh_r, P(tw + 12, -66), -0.25, p["weapon"], p["weapon_scale"])):
            el = (sh[0] + 6 * u, sh[1] + 10 * u)
            _limb(cv, sh, el, aw, p["arm_part"])
            weapon(cv, wpn, g, u, a, scale=sc, rng=rng)
            _limb(cv, el, g, aw * 0.9, p["arm_part"])
    if p["extra_arms"]:
        for k in range(p["extra_arms"]):
            sh = P(tw * 0.3, sh_y + 10 + k * 6)
            el = P(tw + 10, sh_y + 4 + k * 8)
            hand = P(tw + 22, sh_y + 14 + k * 8)
            _limb(cv, sh, el, aw * 0.8, p["arm_part"])
            _limb(cv, el, hand, aw * 0.7, p["arm_part"])
            weapon(cv, "bone_claws", hand, u, 0.3, scale=0.9, rng=rng)

    # Pauldrons over the arms.
    if p["pauldron"]:
        pr = p["pauldron"]
        for c, back in ((P(-tw + 1, sh_y + 1), True), (P(tw - 1, sh_y + 1), False)):
            box = [c[0] - pr * u, c[1] - pr * 0.75 * u, c[0] + pr * u, c[1] + pr * 0.85 * u]
            cv.ellipse(box, p["pauldron_part"])
            cv.ld.arc(box, 200, 340, fill=255, width=cv.line_w)
            rim = [box[0] + pr * 0.25 * u, box[1] + pr * 0.2 * u, box[2] - pr * 0.25 * u, box[3] - pr * 0.25 * u]
            cv.ld.arc(rim, 190, 350, fill=255, width=cv.line_w)
            if p["spikes"]:
                for k in range(3):
                    sx = c[0] + (k - 1) * pr * 0.55 * u
                    sy = c[1] - pr * 0.65 * u
                    cv.poly([(sx - 1.8 * u, sy + 1 * u), (sx + 1.8 * u, sy + 1 * u), (sx + rng.uniform(-1, 2) * u, sy - 9 * u)], P_TRIM)
            if not back:
                cv.ellipse([c[0] - 2.5 * u, c[1] - 1 * u, c[0] + 2.5 * u, c[1] + 4 * u], P_TRIM, outline=False)

    # Head.
    hx, hy = head_c
    r = head_r * u
    kind = p["head"]
    if p["hood"]:
        cv.poly([(hx - r * 1.5, hy + r * 1.3), (hx - r * 1.4, hy - r * 0.6), (hx - r * 0.2, hy - r * 1.6), (hx + r * 1.3, hy - r * 0.7), (hx + r * 1.5, hy + r * 1.3)], p["hood_part"])
    if kind == "helmet":
        cv.ellipse([hx - r, hy - r * 1.05, hx + r, hy + r * 0.95], P_ARMOUR)
        cv.poly([(hx + r * 0.1, hy + r * 0.1), (hx + r * 1.15, hy + r * 0.25), (hx + r * 1.05, hy + r * 0.95), (hx + r * 0.2, hy + r * 0.95)], P_ARMOUR)  # muzzle grille
        cv.detail([(hx + r * 0.35, hy + r * 0.55), (hx + r * 1.0, hy + r * 0.6)])
        if p["eyes"]:
            cv.glow_dot((hx + r * 0.55, hy - r * 0.15), r * 0.22)
    elif kind == "skull":  # chaos helm with grille teeth
        cv.ellipse([hx - r, hy - r, hx + r, hy + r], P_ARMOUR)
        cv.poly([(hx, hy + r * 0.2), (hx + r * 1.2, hy + r * 0.3), (hx + r * 0.9, hy + r * 1.1), (hx + r * 0.1, hy + r * 1.0)], P_TRIM)
        for k in range(3):
            cv.detail([(hx + r * (0.25 + k * 0.3), hy + r * 0.35), (hx + r * (0.25 + k * 0.3), hy + r * 1.0)])
        cv.glow_dot((hx + r * 0.6, hy - r * 0.2), r * 0.25)
        cv.glow_dot((hx + r * 0.05, hy - r * 0.2), r * 0.18)
    elif kind in ("bare", "bob", "bald", "ork", "gretchin", "zombie", "spawn"):
        skin = P_SKIN
        if kind == "ork":
            cv.ellipse([hx - r * 1.1, hy - r * 0.9, hx + r * 1.2, hy + r * 1.0], skin)
            cv.poly([(hx - r * 0.4, hy + r * 0.2), (hx + r * 1.6, hy + r * 0.3), (hx + r * 1.4, hy + r * 1.4), (hx - r * 0.2, hy + r * 1.3)], skin)  # big jaw
            cv.detail([(hx + r * 0.1, hy - r * 0.25), (hx + r * 1.1, hy - r * 0.05)], int(cv.line_w * 1.6))  # brow
            cv.glow_dot((hx + r * 0.7, hy + r * 0.05), r * 0.2)
            if p["tusks"]:
                for tx in (0.6, 1.15):
                    cv.poly([(hx + r * tx, hy + r * 0.85), (hx + r * (tx + 0.18), hy + r * 0.85), (hx + r * (tx + 0.05), hy + r * 0.25)], P_PARCH)
        elif kind == "gretchin":
            cv.ellipse([hx - r, hy - r, hx + r, hy + r * 0.9], skin)
            cv.poly([(hx + r * 0.6, hy - r * 0.1), (hx + r * 1.9, hy + r * 0.4), (hx + r * 0.7, hy + r * 0.5)], skin)  # nose
            for sx in (-1, 1):
                cv.poly([(hx + sx * r * 0.5, hy - r * 0.3), (hx + sx * r * 2.2 - r * 0.3, hy - r * 1.2), (hx + sx * r * 0.7, hy + r * 0.2)], skin)
            cv.glow_dot((hx + r * 0.45, hy - r * 0.15), r * 0.2)
        elif kind == "zombie":
            cv.ellipse([hx - r, hy - r * 1.05, hx + r * 0.95, hy + r * 1.05], skin)
            cv.poly([(hx + r * 0.2, hy + r * 0.4), (hx + r * 0.95, hy + r * 0.5), (hx + r * 0.6, hy + r * 1.2)], P_DARK)  # gaping mouth
            cv.glow_dot((hx + r * 0.45, hy - r * 0.15), r * 0.12)
        else:
            cv.ellipse([hx - r * 0.9, hy - r, hx + r * 0.9, hy + r], skin)
            cv.poly([(hx + r * 0.6, hy - r * 0.1), (hx + r * 1.15, hy + r * 0.25), (hx + r * 0.7, hy + r * 0.45)], skin)  # nose
            cv.detail([(hx + r * 0.25, hy - r * 0.25), (hx + r * 0.8, hy - r * 0.2)])
            cv.detail([(hx + r * 0.3, hy + r * 0.6), (hx + r * 0.75, hy + r * 0.6)])
            if p["eyes"] == "glow":
                cv.glow_dot((hx + r * 0.5, hy - r * 0.1), r * 0.18)
            if kind == "bob":
                cv.poly([(hx - r * 1.1, hy + r * 0.6), (hx - r * 1.15, hy - r * 0.6), (hx - r * 0.3, hy - r * 1.25), (hx + r * 0.8, hy - r * 1.05), (hx + r * 1.0, hy - r * 0.45), (hx + r * 0.1, hy - r * 0.55), (hx - r * 0.2, hy + r * 0.9)], P_HAIR)
            if kind == "bald":
                for k in range(3):
                    cv.glow_dot((hx - r * 0.1 + k * r * 0.25, hy - r * 0.75), r * 0.06)
    elif kind == "necron":
        cv.ellipse([hx - r * 0.85, hy - r, hx + r * 0.85, hy + r * 0.7], P_ARMOUR)
        cv.poly([(hx - r * 0.3, hy + r * 0.3), (hx + r * 0.8, hy + r * 0.3), (hx + r * 0.5, hy + r * 1.2), (hx - r * 0.1, hy + r * 1.1)], P_METAL)
        cv.glow_dot((hx + r * 0.45, hy - r * 0.1), r * 0.25)
        cv.glow_dot((hx - r * 0.05, hy - r * 0.1), r * 0.2)
    elif kind == "stealer":
        cv.poly([(hx - r * 1.6, hy - r * 1.4), (hx + r * 0.4, hy - r * 0.8), (hx + r * 1.4, hy + r * 0.3), (hx + r * 0.8, hy + r * 1.1), (hx - r * 0.8, hy + r * 0.8)], P_ARMOUR)
        cv.poly([(hx + r * 0.4, hy + r * 0.4), (hx + r * 1.5, hy + r * 0.5), (hx + r * 0.9, hy + r * 1.3)], P_SKIN)
        cv.detail([(hx - r * 1.2, hy - r * 0.9), (hx + r * 0.2, hy - r * 0.4)])
        cv.glow_dot((hx + r * 0.5, hy - r * 0.05), r * 0.2)
    if p["crest"]:
        cv.poly([(hx - r * 0.8, hy - r * 0.8), (hx - r * 0.2, hy - r * 2.2), (hx + r * 0.6, hy - r * 0.9)], P_CLOTH)
    if p["horns"]:
        for sx, a in ((-1, -2.0), (1, -1.2)):
            hs = p["horn_scale"]
            b = (hx + sx * r * 0.6, hy - r * 0.6)
            m = (b[0] + math.cos(a) * r * 1.3 * hs, b[1] + math.sin(a) * r * 1.3 * hs)
            t = (m[0] + sx * r * 0.7 * hs, m[1] - r * 1.1 * hs ** 1.3)
            cv.poly([(b[0] - r * 0.3, b[1]), m, t, (m[0] + r * 0.25, m[1] + r * 0.2), (b[0] + r * 0.3, b[1])], P_TRIM)
    if p["ears"] and kind not in ("gretchin",):
        cv.poly([(hx - r * 0.6, hy - r * 0.2), (hx - r * 1.9, hy - r * 0.9), (hx - r * 0.7, hy + r * 0.3)], P_SKIN)
    return tip


# --- vehicles and monsters ----------------------------------------------------


def walker(cv, cx, base, H, rng, style="dread"):
    """Dreadnought / Helbrute / Deff Dread / Killa Kan style walking machine."""
    if style == "penitent":
        return penitent_engine(cv, cx, base, H, rng)
    if style == "chained":
        return chained_one(cv, cx, base, H, rng)
    u = H / 100.0

    def P(x, y):
        return _pt(cx, base, u, x, y)

    ork = style in ("deff_dread", "killa_kan")
    # legs
    for sx in (-1, 1):
        hip = P(sx * 14, -42)
        knee = P(sx * 22, -22)
        foot = P(sx * 18, -2)
        _limb(cv, hip, knee, 13 * u, P_METAL)
        _limb(cv, knee, foot, 12 * u, P_ARMOUR)
        cv.poly([P(sx * 18 - 12, -6), P(sx * 18 + 12, -6), P(sx * 18 + 14, 2), P(sx * 18 - 14, 2)], P_DARK)
    # body
    if ork:
        body = [P(-28, -92), P(26, -96), P(32, -44), P(-30, -40)]
        cv.poly(body, P_ARMOUR)
        for k in range(6):
            y = -88 + k * 8
            cv.detail([P(-26, y), P(28, y - 2)])
        cv.poly([P(-8, -80), P(16, -82), P(16, -74), P(-8, -72)], P_DARK)  # slit
        cv.glow_dot(P(4, -77), 2.5 * u)
        for k in range(4):
            cv.poly([P(-30 + k * 16, -44), P(-22 + k * 16, -44), P(-26 + k * 16, -36)], P_TRIM)  # hazard teeth
        for k in (0, 1):
            st = P(-20 + k * 10, -96)
            cv.poly([st, (st[0] + 5 * u, st[1]), (st[0] + 5 * u, st[1] - 18 * u), (st[0], st[1] - 18 * u)], P_METAL)
    else:
        body = [P(-26, -88), P(24, -88), P(30, -58), P(22, -40), P(-22, -40), P(-30, -58)]
        cv.poly(body, P_ARMOUR)
        sarc = [P(-12, -84), P(12, -84), P(14, -56), P(0, -48), P(-14, -56)]
        cv.poly(sarc, P_TRIM if style == "dread" else P_SKIN)
        if style == "dread":
            cv.poly([P(-6, -78), P(6, -78), P(6, -60), P(-6, -60)], P_PARCH)
        else:
            # screaming face
            cv.ellipse([*P(-6, -74), *P(6, -60)], P_DARK)
            cv.glow_dot(P(-4, -78), 2 * u)
            cv.glow_dot(P(4, -78), 2 * u)
        cv.poly([P(-10, -96), P(10, -96), P(12, -88), P(-12, -88)], P_ARMOUR)
        cv.glow_dot(P(4, -92), 2 * u)
        if style == "helbrute":
            for k in range(4):
                cv.poly([P(-24 + k * 14, -88), P(-20 + k * 14, -88), P(-22 + k * 14 + rng.uniform(-2, 2), -104)], P_TRIM)
    # arms
    for sx, kind in ((-1, "gun"), (1, "fist")):
        sh = P(sx * 30, -78)
        cv.ellipse([sh[0] - 13 * u, sh[1] - 12 * u, sh[0] + 13 * u, sh[1] + 12 * u], P_ARMOUR)
        end = P(sx * 34 + 22, -56)
        if kind == "gun":
            end = P(-14, -54)
            cv.poly([P(-36, -70), P(44, -64), P(44, -52), P(-36, -56)], P_DARK)
            for k in range(3):
                cv.detail([P(10, -66 + k * 4), P(44, -63 + k * 4)])
            cv.glow_dot(P(46, -58), 3 * u)
        else:
            if ork:
                for k in range(3):
                    a = -0.6 + k * 0.5
                    c = P(40, -60)
                    cv.poly([c, (c[0] + math.cos(a) * 26 * u, c[1] + math.sin(a) * 26 * u), (c[0] + math.cos(a + 0.2) * 18 * u, c[1] + math.sin(a + 0.2) * 18 * u)], P_METAL)
                saw_c = P(46, -40)
                cv.ellipse([saw_c[0] - 10 * u, saw_c[1] - 10 * u, saw_c[0] + 10 * u, saw_c[1] + 10 * u], P_METAL)
                for k in range(10):
                    a = k / 10 * math.tau
                    cv.poly([(saw_c[0] + math.cos(a) * 10 * u, saw_c[1] + math.sin(a) * 10 * u), (saw_c[0] + math.cos(a + 0.3) * 13 * u, saw_c[1] + math.sin(a + 0.3) * 13 * u), (saw_c[0] + math.cos(a + 0.6) * 10 * u, saw_c[1] + math.sin(a + 0.6) * 10 * u)], P_METAL, outline=False)
            else:
                _limb(cv, sh, P(40, -58), 12 * u, P_ARMOUR)
                cv.ellipse([*P(32, -66), *P(52, -44)], P_ARMOUR)
                for k in range(3):
                    cv.detail([P(44, -62 + k * 5), P(52, -61 + k * 5)])
                cv.glow_dot(P(50, -56), 2.5 * u)
    if style == "helbrute":
        for k in range(3):
            a = P(-26 + k * 20, -46)
            cv.line([a, (a[0] - 30 * u, a[1] + 40 * u)], P_METAL, 1.8 * u, outline=False)
    # trophies / honours
    if style == "dread":
        for k in range(3):
            c = P(-18 + k * 8, -44)
            cv.poly([c, (c[0] + 3 * u, c[1]), (c[0] + 2 * u, c[1] + 14 * u), (c[0] - 1 * u, c[1] + 13 * u)], P_PARCH)


def tank(cv, cx, base, H, rng, style="exorcist"):
    u = H / 100.0

    def P(x, y):
        return _pt(cx, base, u, x, y)

    # tracks
    cv.poly([P(-80, -36), P(70, -36), P(84, -16), P(74, 0), P(-74, 0), P(-88, -16)], P_DARK)
    for k in range(9):
        c = P(-64 + k * 16, -16)
        cv.ellipse([c[0] - 6 * u, c[1] - 6 * u, c[0] + 6 * u, c[1] + 6 * u], P_METAL)
    # hull
    if style == "land_raider":
        cv.poly([P(-84, -40), P(-60, -70), P(56, -70), P(84, -40)], P_ARMOUR)
        cv.poly([P(-30, -70), P(30, -70), P(24, -84), P(-24, -84)], P_ARMOUR)
        for sx in (-1, 1):
            cv.poly([P(sx * 70 - 10, -58), P(sx * 70 + 10, -58), P(sx * 70 + 10, -44), P(sx * 70 - 10, -44)], P_TRIM)
            cv.poly([P(sx * 70, -54), P(sx * 70 + 30, -54), P(sx * 70 + 30, -48), P(sx * 70, -48)], P_DARK)
        cv.poly([P(-20, -60), P(20, -60), P(20, -44), P(-20, -44)], P_TRIM)
    else:
        cv.poly([P(-80, -40), P(-66, -62), P(60, -62), P(78, -40)], P_ARMOUR)
        cv.poly([P(-40, -62), P(40, -62), P(36, -72), P(-36, -72)], P_TRIM)
        # the organ of missile pipes
        for k in range(8):
            x = -28 + k * 8
            hgt = 30 + (4 - abs(k - 3.5)) * 9
            cv.poly([P(x - 3, -72), P(x + 3, -72), P(x + 3, -72 - hgt), P(x - 3, -72 - hgt)], P_TRIM)
            cv.detail([P(x - 3, -72 - hgt + 4), P(x + 3, -72 - hgt + 4)])
            cv.ellipse([*P(x - 3, -74 - hgt), *P(x + 3, -70 - hgt)], P_DARK, outline=False)
        # stained glass
        for k in range(3):
            cv.poly([P(-50 + k * 40, -58), P(-38 + k * 40, -58), P(-38 + k * 40, -46), P(-44 + k * 40, -42), P(-50 + k * 40, -46)], P_FIRE)
            cv.glow_dot(P(-44 + k * 40, -51), 3 * u)
        for k in range(4):
            c = P(-60 + k * 12, -40)
            cv.poly([c, (c[0] + 3 * u, c[1]), (c[0] + 2 * u, c[1] + 12 * u), (c[0] - 1 * u, c[1] + 11 * u)], P_PARCH)
        # missiles in flight
        for k in range(3):
            s = P(-10 + k * 14, -150 - k * 12)
            cv.poly([s, (s[0] + 4 * u, s[1] - 2 * u), (s[0] + 6 * u, s[1] + 4 * u)], P_METAL)
            cv.poly([(s[0] - 2 * u, s[1] + 3 * u), (s[0] + 2 * u, s[1] + 3 * u), (s[0] - 8 * u, s[1] + 24 * u)], P_FIRE, outline=False)
            cv.glow_dot((s[0], s[1] + 6 * u), 3 * u)


def defiler(cv, cx, base, H, rng):
    u = H / 100.0

    def P(x, y):
        return _pt(cx, base, u, x, y)

    for k in range(4):
        hip = P(-30 + k * 20, -46)
        knee = P(-60 + k * 40, -66)
        foot = P(-72 + k * 48, -2)
        _limb(cv, hip, knee, 9 * u, P_METAL)
        _limb(cv, knee, foot, 7 * u, P_ARMOUR)
        cv.poly([(foot[0] - 3 * u, foot[1] - 4 * u), (foot[0] + 3 * u, foot[1] - 4 * u), (foot[0], foot[1] + 3 * u)], P_TRIM)
    cv.ellipse([*P(-44, -66), *P(40, -32)], P_ARMOUR)
    cv.poly([P(10, -64), P(42, -80), P(52, -60), P(36, -46)], P_ARMOUR)  # head
    cv.glow_dot(P(42, -66), 3 * u)
    cv.poly([P(-30, -66), P(-10, -66), P(-12, -96), P(-28, -96)], P_TRIM)   # battle cannon
    cv.poly([P(-22, -94), P(30, -110), P(32, -102), P(-20, -86)], P_DARK)
    for k in range(5):
        cv.poly([P(-40 + k * 16, -64), P(-34 + k * 16, -64), P(-37 + k * 16 + rng.uniform(-2, 2), -78)], P_TRIM)
    for sx in (0, 1):
        c = P(46 + sx * 4, -54 + sx * 10)
        weapon(cv, "claws", c, u, 0.3 + sx * 0.4, scale=1.4, rng=rng)


def spawn(cv, cx, base, H, rng):
    u = H / 100.0

    def P(x, y):
        return _pt(cx, base, u, x, y)

    blobs = [(0, -40, 34), (-20, -60, 24), (18, -66, 22), (0, -84, 16), (-30, -28, 18), (28, -30, 20)]
    for x, y, r in blobs:
        cv.ellipse([*P(x - r, y - r * 0.9), *P(x + r, y + r * 0.9)], P_SKIN)
    for k in range(7):
        a = -math.pi * (0.1 + 0.8 * k / 6)
        start = P(math.cos(a) * 24, -50 + math.sin(a) * 30)
        pts = [start]
        x, y = start
        ang = a
        for j in range(7):
            ang += rng.uniform(-0.6, 0.6)
            x += math.cos(ang) * 6 * u
            y += math.sin(ang) * 6 * u
            pts.append((x, y))
        for j in range(len(pts) - 1):
            cv.line([pts[j], pts[j + 1]], P_SKIN, (5 - j * 0.6) * u, outline=False)
    # armour shards and a helmet fused in
    for x, y in ((-14, -50), (16, -44), (-4, -26)):
        cv.poly([P(x - 6, y - 4), P(x + 6, y - 6), P(x + 7, y + 4), P(x - 5, y + 5)], P_ARMOUR)
    cv.ellipse([*P(4, -96), *P(20, -80)], P_ARMOUR)
    for sx in (-1, 1):
        cv.poly([P(12 + sx * 6, -94), P(14 + sx * 9, -110), P(12 + sx * 2, -94)], P_TRIM)
    for k in range(7):
        c = P(rng.uniform(-24, 24), rng.uniform(-80, -30))
        cv.glow_dot(c, rng.uniform(1.4, 2.6) * u)
    for x, y in ((-10, -36), (14, -60)):
        cv.ellipse([*P(x - 6, y - 3), *P(x + 6, y + 5)], P_DARK)
        for k in range(4):
            cv.poly([P(x - 5 + k * 3, y - 2), P(x - 3.5 + k * 3, y + 2), P(x - 2 + k * 3, y - 2)], P_PARCH, outline=False)


def penitent_engine(cv, cx, base, H, rng):
    """An open frame on two thin legs with its pilot bound upright to the front,
    a saw on each arm and a flamer under the right one."""
    u = H / 100.0

    def P(x, y):
        return _pt(cx, base, u, x, y)

    for sx in (-1, 1):
        hip = P(sx * 12, -44)
        knee = P(sx * 24, -28)
        foot = P(sx * 16, -2)
        _limb(cv, hip, knee, 9 * u, P_METAL)
        _limb(cv, knee, foot, 8 * u, P_METAL)
        cv.poly([P(sx * 16 - 11, -5), P(sx * 16 + 11, -5), P(sx * 16 + 13, 2), P(sx * 16 - 13, 2)], P_DARK)
    # the frame: a boiler, a cross-beam and an upright
    cv.poly([P(-20, -84), P(20, -84), P(24, -44), P(-24, -44)], P_ARMOUR)
    for sx in (-1, 1):
        st = P(sx * 15, -84)
        cv.poly([(st[0] - 3 * u, st[1]), (st[0] + 3 * u, st[1]), (st[0] + 3 * u, st[1] - 20 * u), (st[0] - 3 * u, st[1] - 20 * u)], P_DARK)
        cv.glow_dot((st[0], st[1] - 22 * u), 2.2 * u)
    cv.poly([P(-36, -80), P(36, -80), P(36, -72), P(-36, -72)], P_METAL)
    cv.poly([P(-5, -102), P(5, -102), P(5, -40), P(-5, -40)], P_METAL)
    # the pilot, arms along the beam, eyes bound
    _limb(cv, P(-6, -72), P(-24, -76), 4.5 * u, P_SKIN)
    _limb(cv, P(6, -72), P(24, -76), 4.5 * u, P_SKIN)
    cv.poly([P(-7, -74), P(7, -74), P(5, -52), P(-5, -52)], P_SKIN)
    cv.poly([P(-6, -58), P(6, -58), P(8, -38), P(1, -34), P(-7, -38)], P_CLOTH)
    head = P(0, -82)
    cv.ellipse([head[0] - 5 * u, head[1] - 5.5 * u, head[0] + 5 * u, head[1] + 5.5 * u], P_SKIN)
    cv.poly([P(-5, -84.5), P(5, -84.5), P(5, -81), P(-5, -81)], P_CLOTH)
    for k in range(3):
        a = P(-3 + k * 3, -88)
        cv.line([a, (a[0] + (k - 1) * 7 * u, a[1] - 13 * u)], P_DARK, 1.2 * u, outline=False)
    # arms
    for sx in (-1, 1):
        sh = P(sx * 36, -76)
        cv.ellipse([sh[0] - 8 * u, sh[1] - 8 * u, sh[0] + 8 * u, sh[1] + 8 * u], P_ARMOUR)
        el = P(sx * 42, -56)
        _limb(cv, sh, el, 8 * u, P_METAL)
        saw = P(sx * 45, -42)
        cv.ellipse([saw[0] - 9 * u, saw[1] - 9 * u, saw[0] + 9 * u, saw[1] + 9 * u], P_METAL)
        for k in range(10):
            a = k / 10 * math.tau
            cv.poly([(saw[0] + math.cos(a) * 9 * u, saw[1] + math.sin(a) * 9 * u), (saw[0] + math.cos(a + 0.3) * 12 * u, saw[1] + math.sin(a + 0.3) * 12 * u), (saw[0] + math.cos(a + 0.6) * 9 * u, saw[1] + math.sin(a + 0.6) * 9 * u)], P_METAL, outline=False)
        cv.glow_dot(saw, 1.8 * u)
    cv.poly([P(34, -66), P(50, -65), P(50, -59), P(34, -60)], P_DARK)
    tip = P(50, -62)
    pts = [tip]
    for k in range(1, 5):
        pts.append((tip[0] + k * 5 * u, tip[1] - k * 1.7 * u + rng.uniform(-1.5, 1.5) * u))
    for k in range(4, 0, -1):
        pts.append((tip[0] + k * 5 * u, tip[1] + k * 1.7 * u + rng.uniform(-1.5, 1.5) * u))
    cv.poly(pts, P_FIRE, outline=False)
    for k in (1, 3):
        cv.glow_dot((tip[0] + k * 5 * u, tip[1]), (1.6 + k * 0.5) * u)
    for k in range(3):
        c = P(-17 + k * 16, -44)
        cv.poly([c, (c[0] + 3 * u, c[1]), (c[0] + 2 * u, c[1] + 12 * u), (c[0] - 1 * u, c[1] + 11 * u)], P_PARCH)


def _chain(cv, a, b, u, sag=0.0, link=3.2):
    """A hanging chain from a to b: oval links along a curve that sags in the middle."""
    n = max(3, int(math.hypot(b[0] - a[0], b[1] - a[1]) / (link * 1.5 * u)))
    for k in range(n + 1):
        t = k / n
        x = a[0] + (b[0] - a[0]) * t
        y = a[1] + (b[1] - a[1]) * t + math.sin(t * math.pi) * sag * u
        w, h = (link, link * 0.62) if k % 2 == 0 else (link * 0.62, link)
        cv.ellipse([x - w * u, y - h * u, x + w * u, y + h * u], P_METAL)


def chained_one(cv, cx, base, H, rng):
    """A walking shell far too big for the one inside it: plates of forge-iron hung on a
    frame that was never finished, a helm sunk in the chest, a furnace where the belly
    should be, and the broken chains of three centuries on its wrists and collar."""
    u = H / 100.0

    def P(x, y):
        return _pt(cx, base, u, x, y)

    # legs: wide apart, pistons showing
    for sx in (-1, 1):
        hip = P(sx * 18, -44)
        knee = P(sx * 30, -24)
        foot = P(sx * 26, -2)
        _limb(cv, hip, knee, 17 * u, P_METAL)
        _limb(cv, knee, foot, 16 * u, P_ARMOUR)
        cv.detail([P(sx * 20, -40), P(sx * 30, -26)])
        cv.poly([P(sx * 26 - 16, -7), P(sx * 26 + 16, -7), P(sx * 26 + 19, 2), P(sx * 26 - 19, 2)], P_DARK)
    # the frame: hunched, wider at the shoulders, plates that do not meet
    cv.poly([P(-40, -100), P(38, -104), P(46, -70), P(30, -40), P(-30, -40), P(-46, -68)], P_METAL)
    cv.poly([P(-38, -98), P(-8, -101), P(-10, -62), P(-42, -66)], P_ARMOUR)
    cv.poly([P(4, -102), P(36, -102), P(44, -70), P(8, -64)], P_ARMOUR)
    cv.poly([P(-36, -60), P(-12, -58), P(-14, -42), P(-28, -42)], P_ARMOUR)
    cv.poly([P(12, -60), P(40, -64), P(30, -42), P(14, -42)], P_ARMOUR)
    for x, y in ((-34, -94), (-14, -96), (10, -98), (32, -98), (-36, -70), (38, -74), (-30, -46), (26, -46)):
        cv.ellipse([*P(x - 1.6, y - 1.6), *P(x + 1.6, y + 1.6)], P_TRIM, outline=False)
    # the furnace in the belly, behind bars
    cv.poly([P(-12, -60), P(12, -62), P(12, -42), P(-12, -42)], P_FIRE, outline=False)
    for k in range(4):
        cv.line([P(-9 + k * 6, -61), P(-9 + k * 6, -42)], P_DARK, 1.8 * u, outline=False)
    cv.glow_dot(P(0, -52), 6 * u)
    # the helm, sunk into the chest and held by a collar
    head = P(-1, -84)
    cv.ellipse([head[0] - 9 * u, head[1] - 10 * u, head[0] + 9 * u, head[1] + 9 * u], P_TRIM)
    cv.poly([P(-7, -82), P(5, -82), P(4, -74), P(-6, -74)], P_DARK)
    cv.glow_dot(P(-4, -85), 1.6 * u)
    cv.glow_dot(P(3, -85), 1.6 * u)
    cv.poly([P(-14, -74), P(12, -75), P(13, -70), P(-15, -69)], P_DARK)
    # stacks on the back
    for x, top in ((-30, -128), (-18, -120), (26, -124)):
        cv.poly([P(x - 4, -100), P(x + 4, -100), P(x + 3.4, top), P(x - 3.4, top)], P_DARK)
        cv.glow_dot(P(x, top - 2), 2.6 * u)
    # arms: one down with its fist on the ground, one raised
    for sx in (-1, 1):
        sh = P(sx * 46, -90)
        cv.ellipse([sh[0] - 17 * u, sh[1] - 15 * u, sh[0] + 17 * u, sh[1] + 15 * u], P_ARMOUR)
        cv.detail([(sh[0] - 12 * u, sh[1] + 2 * u), (sh[0] + 12 * u, sh[1] - 2 * u)])
    el_l, fist_l = P(-60, -56), P(-58, -22)
    _limb(cv, P(-48, -84), el_l, 15 * u, P_METAL)
    _limb(cv, el_l, fist_l, 16 * u, P_ARMOUR)
    cv.ellipse([fist_l[0] - 13 * u, fist_l[1] - 12 * u, fist_l[0] + 13 * u, fist_l[1] + 13 * u], P_ARMOUR)
    for k in range(3):
        cv.detail([(fist_l[0] - 10 * u + k * 8 * u, fist_l[1] + 2 * u), (fist_l[0] - 10 * u + k * 8 * u, fist_l[1] + 12 * u)])
    el_r, fist_r = P(66, -104), P(58, -134)
    _limb(cv, P(50, -92), el_r, 15 * u, P_METAL)
    _limb(cv, el_r, fist_r, 16 * u, P_ARMOUR)
    cv.ellipse([fist_r[0] - 13 * u, fist_r[1] - 13 * u, fist_r[0] + 13 * u, fist_r[1] + 12 * u], P_ARMOUR)
    # manacles, and what is left of the chains
    for c in (P(-59, -38), P(62, -118)):
        cv.poly([(c[0] - 10 * u, c[1] - 4 * u), (c[0] + 10 * u, c[1] - 4 * u), (c[0] + 10 * u, c[1] + 4 * u), (c[0] - 10 * u, c[1] + 4 * u)], P_DARK)
    _chain(cv, P(-66, -36), P(-84, 0), u, sag=4)
    _chain(cv, P(68, -116), P(88, -70), u, sag=10)
    _chain(cv, P(88, -70), P(80, -30), u, sag=-4)
    _chain(cv, P(14, -72), P(24, -8), u, sag=6, link=2.6)
    _chain(cv, P(-14, -72), P(-40, -8), u, sag=-6, link=2.6)
    # old seals, burnt to rags
    for k in range(3):
        c = P(-34 + k * 9, -40)
        cv.poly([c, (c[0] + 3 * u, c[1]), (c[0] + 2 * u + rng.uniform(-1, 1) * u, c[1] + 11 * u), (c[0] - 1 * u, c[1] + 9 * u)], P_PARCH)

