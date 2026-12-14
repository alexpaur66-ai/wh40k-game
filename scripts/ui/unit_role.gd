class_name UnitRole
## What a unit is for on the battlefield, at a glance (decision 0058): its role, read from the data
## the game already has (hero, vehicle, jump packs, its weapon and whether it shoots), a short name
## for it and a small sign drawn beside its count, so that stacks that look alike can still be told
## apart. Drawn in code, like the count plate it sits on.

const NAMES := {
	"hero": "Hero", "machine": "War machine", "jump": "Jump troops", "flame": "Flame troops",
	"heavy": "Heavy weapons", "shoot": "Shooters", "melee": "Close combat",
}
const HEAVY_SFX := ["heavy", "rokkit", "plasma", "gauss"]
const FLAME_SFX := ["flamer", "burna"]


## The role of unit `unit_id` ("" for a hero's token: pass is_hero).
static func of(unit_id: String, is_hero := false) -> String:
	if is_hero:
		return "hero"
	var u: Dictionary = GameData.units.get(unit_id, {})
	if u.is_empty():
		return "melee"
	if u.get("vehicle", false):
		return "machine"
	if TacticalBattle.unit_traits(unit_id).has("jump"):
		return "jump"
	var sfx := String(u.get("sfx", ""))
	if sfx in FLAME_SFX:
		return "flame"
	if not u.get("ranged", false):
		return "melee"
	return "heavy" if sfx in HEAVY_SFX else "shoot"


static func name_of(role: String) -> String:
	return String(NAMES.get(role, ""))


## Draws the sign of `role` inside `r` (a square a little smaller than the count plate is tall).
static func draw(ci: CanvasItem, r: Rect2, role: String, col: Color) -> void:
	var c := r.get_center()
	var k := minf(r.size.x, r.size.y) / 2.0
	var w := maxf(1.4, k * 0.2)
	match role:
		"hero":
			# A five-pointed star.
			var pts := PackedVector2Array()
			for i in 10:
				var rad := k * (1.0 if i % 2 == 0 else 0.44)
				pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * float(i) / 10.0) * rad)
			ci.draw_colored_polygon(pts, col)
		"machine":
			# A cog, solid: six teeth and a hole.
			ci.draw_circle(c, k * 0.66, col)
			for i in 6:
				var d := Vector2.from_angle(TAU * float(i) / 6.0)
				ci.draw_line(c + d * k * 0.5, c + d * k * 1.02, col, w * 1.9)
			ci.draw_circle(c, k * 0.26, Color(0.05, 0.04, 0.035))
		"jump":
			# Two chevrons pointing up: it leaps.
			for dy: float in [-0.3, 0.3]:
				var top := c + Vector2(0, (dy - 0.3) * k)
				ci.draw_polyline(PackedVector2Array([top + Vector2(-0.75, 0.55) * k, top, top + Vector2(0.75, 0.55) * k]), col, w * 1.2, true)
		"flame":
			# A tongue of flame.
			var pts := PackedVector2Array([c + Vector2(0, -1.0) * k, c + Vector2(0.62, 0.1) * k, c + Vector2(0.42, 0.78) * k,
				c + Vector2(0, 1.0) * k, c + Vector2(-0.42, 0.78) * k, c + Vector2(-0.62, 0.1) * k, c + Vector2(-0.18, -0.25) * k])
			ci.draw_colored_polygon(pts, col)
		"heavy":
			# A crosshair with a solid heart: the big guns.
			ci.draw_arc(c, k * 0.72, 0.0, TAU, 20, col, w, true)
			ci.draw_circle(c, k * 0.32, col)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ci.draw_line(c + d * k * 0.72, c + d * k * 1.05, col, w)
		"shoot":
			# A crosshair: a thin ring and four hairs that stop short of its heart.
			ci.draw_arc(c, k * 0.6, 0.0, TAU, 20, col, maxf(1.0, w * 0.75), true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ci.draw_line(c + d * k * 0.28, c + d * k * 1.08, col, maxf(1.0, w * 0.9))
		_:
			# Crossed blades.
			ci.draw_line(c + Vector2(-0.85, 0.85) * k, c + Vector2(0.85, -0.85) * k, col, w * 1.2, true)
			ci.draw_line(c + Vector2(0.85, 0.85) * k, c + Vector2(-0.85, -0.85) * k, col, w * 1.2, true)
			ci.draw_line(c + Vector2(-0.8, 0.3) * k, c + Vector2(-0.3, 0.8) * k, col, w, true)
			ci.draw_line(c + Vector2(0.8, 0.3) * k, c + Vector2(0.3, 0.8) * k, col, w, true)
