class_name HeroHonours
extends RefCounted
## Heroes who look their legend (idea M2, decision 0036). Looks only: nothing here changes a rule.
## Every five levels a hero stands a little larger on the battlefield and gains one honour:
##   level 5   a gilded frame: a gold ring with studs at its feet, a richer plate and portrait frame;
##   level 10  an aura: a glow in its faction's light on the battlefield and on the map, motes rising;
##   level 15  a banner bearer: one of its faction's elite figures behind it with its standard;
##   level 20  two honour guards of the same elite figures at its sides.
## The elite figure and the standard's colours are each faction's "honour_guard" and "banner" in
## data/factions.json. FigureRig draws the escort and the standard; this file says who stands there
## and draws the ring, the aura and the frame.

const STEP := 5        # levels to an honour
const TOP := 4         # honours there are

const RING_GOLD := Color(0.86, 0.68, 0.3)


## How many honours the hero has earned, 0 to TOP.
static func tier(hero) -> int:
	if not (hero is Dictionary):
		return 0
	return clampi(int(hero.get("level", 1)) / STEP, 0, TOP)


## How much larger than a plain hero this one stands.
static func size_k(hero) -> float:
	return 1.0 + 0.06 * tier(hero)


## What the next honour is and at which level, for the hero window ("" at the top).
static func next_words(hero: Dictionary) -> String:
	var t := tier(hero)
	if t >= TOP:
		return ""
	return "At level %d: %s." % [(t + 1) * STEP, ["a gilded frame", "an aura", "a banner bearer", "two honour guards"][t]]


## The honours the hero has, in words ("" for none).
static func words(hero: Dictionary) -> String:
	var t := tier(hero)
	if t <= 0:
		return ""
	var got: Array = ["Gilded frame", "Aura", "Banner bearer", "Honour guard"].slice(0, t)
	return ", ".join(got)


## Who walks with the hero: [{poses, masks, dx, dy, k, phase, delay, rank, banner}] for FigureRig's
## escort, dx and dy in hexes from the hero's feet (dx toward the foe), empty below level 15
## or when the faction's elite has no battle model.
static func escort(hero: Dictionary) -> Array:
	var t := tier(hero)
	if t < 3:
		return []
	var fac := _faction(hero)
	var id := String(GameData.factions.get(fac, {}).get("honour_guard", ""))
	var fig := Art.figure(id) if id != "" else {}
	if fig.is_empty():
		return []
	var masks := Art.figure_masks(id)
	var out: Array = []
	# The bearer stands behind the hero, the standard over both.
	out.append({"poses": fig, "masks": masks, "dx": 0.5, "dy": -0.5, "k": 0.6, "phase": randf() * TAU, "delay": 0.08, "rank": 1, "banner": true})
	if t >= 4:
		out.append({"poses": fig, "masks": masks, "dx": -0.66, "dy": -0.16, "k": 0.58, "phase": randf() * TAU, "delay": 0.05, "rank": 1})
		out.append({"poses": fig, "masks": masks, "dx": 1.0, "dy": -0.12, "k": 0.58, "phase": randf() * TAU, "delay": 0.11, "rank": 1})
	return out


## The bearer's standard: {"col", "trim", "emblem"} from the faction's "banner".
static func banner(hero: Dictionary) -> Dictionary:
	return faction_banner(_faction(hero))


## A faction's standard, as banner() gives it; {} for a side with no faction (the neutral
## monsters carry none). A great host carries it in its ranks (decision 0052).
static func faction_banner(fac: String) -> Dictionary:
	if not GameData.factions.has(fac):
		return {}
	var b: Dictionary = GameData.factions.get(fac, {}).get("banner", {})
	return {"col": Color(String(b.get("cloth", "#5e1420"))), "trim": Color(String(b.get("trim", "#c9a227"))),
		"emblem": Art.emblem(fac)}


## The light a hero of renown stands in: its faction's colour, warmed so even the Orks' green and
## the Sisters' bone read as a glow.
static func aura_color(hero) -> Color:
	var fac := _faction(hero) if hero is Dictionary else ""
	match fac:
		"sororitas":
			return Color(1.0, 0.82, 0.45)
		"space_marines":
			return Color(0.55, 0.75, 1.0)
		"orks":
			return Color(0.6, 1.0, 0.35)
		"chaos":
			return Color(1.0, 0.35, 0.3)
	return Color(1.0, 0.8, 0.45)


static func _faction(hero: Dictionary) -> String:
	var cls: Dictionary = GameData.hero_classes.get(String(hero.get("class_id", "")), {})
	return String(cls.get("faction", ""))


## The ring at a hero's feet, drawn flat on the ground at `at` (rx across, the ground squashes it):
## the side's colour; from level 5 a gold ring outside it with four studs, from level 10 slow
## turning marks between them, at level 20 a crown of short rays.
static func draw_ring(ci: CanvasItem, at: Vector2, rx: float, side_col: Color, t: int, now: float, a: float) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.34))
	ci.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 40, Color(side_col.darkened(0.2), 0.9 * a), 4.0, true)
	ci.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 40, Color(side_col.lightened(0.35), a), 1.5, true)
	if t >= 1:
		var g := rx * 1.14
		ci.draw_arc(Vector2.ZERO, g, 0.0, TAU, 48, Color(0.15, 0.1, 0.04, 0.8 * a), 5.0, true)
		ci.draw_arc(Vector2.ZERO, g, 0.0, TAU, 48, Color(RING_GOLD, a), 2.6, true)
		ci.draw_arc(Vector2.ZERO, g + 4.0, 0.0, TAU, 48, Color(RING_GOLD.lightened(0.3), 0.55 * a), 1.0, true)
		for k in 4:
			var ang := TAU * k / 4.0 + PI / 4.0
			var p := Vector2(cos(ang), sin(ang)) * g
			var d := 6.0
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d * 0.7, 0), p + Vector2(0, d), p + Vector2(-d * 0.7, 0)]), Color(RING_GOLD.lightened(0.25), a))
	if t >= 2:
		var turn := now * 0.25
		for k in 8:
			var ang := turn + TAU * k / 8.0
			var p := Vector2(cos(ang), sin(ang)) * rx * 0.86
			ci.draw_line(p * 0.94, p * 1.06, Color(RING_GOLD.lightened(0.2), 0.7 * a), 2.0, true)
	if t >= 4:
		for k in 24:
			var ang := TAU * k / 24.0
			var p := Vector2(cos(ang), sin(ang))
			var len := (7.0 if k % 2 == 0 else 4.0) * (1.0 + 0.15 * sin(now * 2.0 + k))
			ci.draw_line(p * (rx * 1.14 + 6.0), p * (rx * 1.14 + 6.0 + len), Color(RING_GOLD, 0.6 * a), 1.4, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The aura of a hero from level 10: a soft glow behind it, `h` tall at `feet`, breathing slowly,
## with motes of light rising around it. Drawn under the figure (glow) or over it (motes).
static func draw_aura(ci: CanvasItem, feet: Vector2, h: float, col: Color, now: float, a: float, motes: bool) -> void:
	var soft := FxLayer.soft_tex()
	if not motes:
		var b := 0.85 + 0.15 * sin(now * 1.6)
		var gw := h * 0.62
		var mid := feet - Vector2(0, h * 0.5)
		ci.draw_texture_rect(soft, Rect2(mid - Vector2(gw, h * 0.72), Vector2(gw, h * 0.72) * 2.0), false, Color(col, 0.34 * b * a))
		ci.draw_texture_rect(soft, Rect2(feet - Vector2(gw * 1.1, gw * 0.3), Vector2(gw * 1.1, gw * 0.3) * 2.0), false, Color(col.lightened(0.2), 0.4 * b * a))
		return
	var spark := FxLayer.spark_tex()
	for k in 9:
		var life := fmod(now * 0.45 + k * 0.37, 1.0)
		var x := sin(k * 12.9898) * h * 0.34 + sin(now * 1.3 + k) * h * 0.03
		var y := -life * h * 1.05
		var s := (1.0 - life) * h * 0.05 + 2.0
		var fade := sin(life * PI)
		ci.draw_texture_rect(spark, Rect2(feet + Vector2(x, y) - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(col.lightened(0.4), 0.8 * fade * a))


## A richer plate frame from level 5: a second gilt line inside and studs at the corners.
static func draw_frame(ci: CanvasItem, r: Rect2, t: int, a: float) -> void:
	if t < 1:
		return
	ci.draw_rect(r.grow(2.0), Color(RING_GOLD.darkened(0.2), a), false, 1.0)
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		ci.draw_circle(c, 2.6, Color(RING_GOLD.lightened(0.3), a))


## Gilds a hero's portrait card from level 5 (decision 0035): a second gold line inside the frame,
## studs at its corners, and one gold diamond at its top for each honour earned.
static func dress_portrait(card: Control, hero) -> void:
	var t := tier(hero)
	if t < 1:
		return
	var o := Control.new()
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.draw.connect(func():
		var r := Rect2(Vector2.ZERO, o.size).grow(-3.0)
		o.draw_rect(r, Color(RING_GOLD, 0.85), false, 1.4)
		o.draw_rect(r.grow(-3.0), Color(RING_GOLD.darkened(0.35), 0.6), false, 1.0)
		var s := clampf(o.size.x / 40.0, 1.6, 4.0)
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			o.draw_circle(c, s + 0.8, Color(0.12, 0.08, 0.03, 0.9))
			o.draw_circle(c, s, RING_GOLD.lightened(0.3))
		var d := clampf(o.size.x / 22.0, 2.5, 7.0)
		for k in t:
			var p := Vector2(o.size.x * 0.5 + (k - (t - 1) * 0.5) * d * 2.6, r.position.y + d * 0.2)
			o.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d * 0.7, 0), p + Vector2(0, d), p + Vector2(-d * 0.7, 0)]), RING_GOLD.lightened(0.25))
			o.draw_polyline(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d * 0.7, 0), p + Vector2(0, d), p + Vector2(-d * 0.7, 0), p + Vector2(0, -d)]), Color(0.1, 0.07, 0.03), 1.0, true))
	card.add_child(o)

