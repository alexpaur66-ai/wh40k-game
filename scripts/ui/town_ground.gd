class_name TownGround
extends RefCounted
## The town's painted ground and sky (decision 0026), made by tools/town/make_ground.py
## from the terrain paintings and the faction's battle painting:
##   ground_<faction>_base     the ground under the town and the far hills
##   ground_<faction>_sky      the sky, in the faction's colours
##   ground_<faction>_skyline  a far skyline (spires, a fortress, ruins) drowned in haze
##   ground_<faction>_clouds   a cloud band that tiles left to right
## Each falls back to the older picture (<faction>_base, _sky, _clouds) when it is missing,
## and a painting of the same name in assets/art/town wins over all of them (Art.tex).
##
## The sky is drawn in three layers that move at their own pace: high clouds drift slowly,
## the skyline stands still, and a low band of haze rolls along its foot a little faster.
## The light shifts a little from warm to cold over the days of the week, and the shadows
## of clouds slide over the ground and everything on it (shadow_material).

const SIZE := Vector2(1600, 900)
## Where the far skyline stands: its top, and its height, in the 1600 x 900 screen.
const SKYLINE_TOP := 14.0
const SKYLINE_H := 190.0
## How fast the two cloud layers drift (pixels a second).
const DRIFT_HIGH := 2.2
const DRIFT_LOW := 6.5
## The shade of a passing cloud's shadow in each town (decision 0026).
const SHADE := {
	"sororitas": Color(0.62, 0.48, 0.52),
	"space_marines": Color(0.52, 0.6, 0.76),
	"orks": Color(0.6, 0.52, 0.42),
	"chaos": Color(0.5, 0.32, 0.52),
}
## The light on the first day of a week and on the last.
const WARM := Color(1.06, 1.0, 0.9)
const COLD := Color(0.9, 0.96, 1.07)


## The picture for one part of a faction's town ("base", "sky", "skyline" or "clouds").
static func picture(faction: String, part: String) -> Texture2D:
	var t := Art.tex("town", "ground_%s_%s" % [faction, part])
	if t == null and part != "skyline":
		t = Art.tex("town", "%s_%s" % [faction, part])
	return t


static var _shadow_mats := {}


## The material that slides cloud shadows over everything standing on the town's ground
## (cloud_shadow.gdshader). One per faction, shared by all its pieces.
static func shadow_material(faction: String) -> ShaderMaterial:
	if _shadow_mats.has(faction):
		return _shadow_mats[faction]
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.009
	fn.fractal_octaves = 3
	fn.seed = 11 + faction.length()
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = fn
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/ui/cloud_shadow.gdshader")
	m.set_shader_parameter("noise", nt)
	m.set_shader_parameter("shade", SHADE.get(faction, SHADE["sororitas"]))
	_shadow_mats[faction] = m
	return m


## The light of a day: warm on the first day of the week, colder towards its end.
static func day_tint(day: int) -> Color:
	var w := float(posmod(day - 1, 7)) / 6.0
	return WARM.lerp(COLD, w)


## Draws the sky's layers on `ci`; `t` is the scene's clock, `off` its shake.
static func draw_sky(ci: CanvasItem, faction: String, t: float, off: Vector2, tint := Color.WHITE) -> void:
	ci.draw_set_transform(off, 0.0, Vector2.ONE)
	var sky := picture(faction, "sky")
	if sky != null:
		ci.draw_texture_rect(sky, Rect2(Vector2(-8, -8), SIZE + Vector2(16, 16)), false, tint)
	else:
		ci.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.08, 0.07, 0.07))
	var clouds := picture(faction, "clouds")
	var painted := Art.tex("town", "ground_%s_sky" % faction) != null
	if clouds != null:
		var h := float(clouds.get_height()) / 1.2
		if painted:
			_band(ci, clouds, -h * 0.28, h * 1.15, t * DRIFT_HIGH, Color(tint, 0.55))
		else:
			_band(ci, clouds, 0.0, h, t * 5.0, Color(tint, 0.9))
	var skyline := picture(faction, "skyline")
	if skyline != null:
		ci.draw_texture_rect(skyline, Rect2(Vector2(-8, SKYLINE_TOP), Vector2(SIZE.x + 16, SKYLINE_H)), false, tint)
	if clouds != null and painted:
		var h2 := float(clouds.get_height()) / 1.2
		_band(ci, clouds, SKYLINE_TOP + SKYLINE_H - h2 * 0.72, h2 * 0.8, 400.0 + t * DRIFT_LOW, Color(tint, 0.45))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A band that tiles left to right, `x` pixels along.
static func _band(ci: CanvasItem, tex: Texture2D, y: float, h: float, x: float, col: Color) -> void:
	var w := SIZE.x
	var at := fmod(x, w)
	ci.draw_texture_rect(tex, Rect2(Vector2(at - w, y), Vector2(w, h)), false, col)
	ci.draw_texture_rect(tex, Rect2(Vector2(at, y), Vector2(w, h)), false, col)
