class_name FxLayer
extends Control
## Short-lived effects drawn over a battlefield or the map: dust and smoke puffs, embers,
## muzzle flashes, sword arcs, impact bursts, flames, debris and rings. Light (flashes,
## fire, embers) is added on top of the picture; smoke and debris are painted normally.
## Everything is plain data advanced in _process, so hundreds of particles cost little.
##
##   var fx := FxLayer.new()
##   add_child(fx)                      # full-rect, ignores the mouse
##   fx.dust(foot, 1.0)
##   fx.muzzle(gun, dir, Color(1, 0.8, 0.4))
##   fx.slash(at, dir, Color.WHITE)
##
## Times are in seconds of real time; `time_scale` slows or speeds everything (a battle at
## 2x speed sets it to 2). Positions are in this control's coordinates.

var time_scale := 1.0
## How many screen pixels a pixelfx sheet pixel takes, times the sheet's own scale (the battlefield
## sets it from its hex size, so effects fit units however large the window is).
var sheet_scale := 1.0
## Held still (a hit-stop): nothing moves until this runs out.
var _frozen := 0.0
var _light: Control
var _shade: Control
var _px: Control                # pixelfx sheets, colour (crisp pixels)
var _px_light: Control          # pixelfx sheets, light (additive, smooth)
var _items: Array = []          # every live particle: Dictionary with "k" (kind)
var _spots: Array = []          # lasting firelight that flickers until clear_spots()
var _smokers: Array = []        # lasting smoke that rises from a wreck until clear_spots()
var _decals: Array = []         # scorch and blood on the ground until clear_decals()
var _t := 0.0
## Where smoke, plumes and drifting ash are carried (pixels a second).
var wind := Vector2(14.0, 0.0)

static var _soft: Texture2D     # round, soft-edged blot
static var _spark: Texture2D    # bright core with a glow


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade = Control.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(_draw_kind.bind(_shade, false))
	add_child(_shade)
	_light = Control.new()
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(_draw_kind.bind(_light, true))
	_px = Control.new()
	_px.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_px.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_px.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_px.draw.connect(_draw_sheets.bind(_px, false))
	add_child(_px)
	_px_light = Control.new()
	_px_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_px_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_px_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add2 := CanvasItemMaterial.new()
	add2.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_px_light.material = add2
	_px_light.draw.connect(_draw_sheets.bind(_px_light, true))
	add_child(_px_light)
	add_child(_light)


static func soft_tex() -> Texture2D:
	if _soft == null:
		_soft = _radial(64, 2.2)
	return _soft


static func spark_tex() -> Texture2D:
	if _spark == null:
		_spark = _radial(32, 4.0)
	return _spark


## A white disc that fades to clear at its rim; `sharp` > 2 gives a brighter core.
static func _radial(n: int, sharp: float) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(a, sharp * 0.5) * a))
	return ImageTexture.create_from_image(img)


## Ends every running effect at once (the lasting firelight stays).
func clear() -> void:
	_items.clear()
	_frozen = 0.0
	_shade.queue_redraw()
	_light.queue_redraw()
	_px.queue_redraw()
	_px_light.queue_redraw()


## Holds every effect still for `sec` seconds: the freeze on contact that sells a blow.
func freeze(sec: float) -> void:
	_frozen = maxf(_frozen, sec)


func clear_spots() -> void:
	_spots.clear()
	_smokers.clear()
	_light.queue_redraw()


func clear_decals() -> void:
	_decals.clear()
	_shade.queue_redraw()


func busy() -> bool:
	return not _items.is_empty()


## A lasting, flickering firelight: a burning wreck, a brazier, a lit window.
func spot(at: Vector2, col := Color(1.0, 0.5, 0.15), r := 30.0) -> void:
	_spots.append({"p": at, "col": col, "r": r, "ph": randf() * TAU, "f": randf_range(0.8, 1.3)})
	_light.queue_redraw()


func spot_points() -> Array:
	return _spots.map(func(s): return s["p"])


# --- Effects ---------------------------------------------------------------------

## Dust kicked up at a figure's feet. `size` 1 suits a man-sized stack.
func dust(at: Vector2, size := 1.0, col := Color(0.42, 0.36, 0.28), delay := 0.0) -> void:
	for i in 5:
		var v := Vector2(randf_range(-60, 60), randf_range(-26, -4)) * size
		_add({"k": "puff", "p": at + Vector2(randf_range(-14, 14) * size, randf_range(-3, 3)), "v": v, "r0": 7.0 * size, "r1": 22.0 * size,
			"col": Color(col, 0.42), "dur": randf_range(0.5, 0.8), "light": false, "delay": delay})


## Smoke that rises and spreads: a burnt-out stack, a chimney, a gun's breath.
func smoke(at: Vector2, size := 1.0, col := Color(0.16, 0.14, 0.13), dur := 1.6) -> void:
	for i in 6:
		var v := Vector2(randf_range(-18, 18), randf_range(-60, -30)) * size
		_add({"k": "puff", "p": at + Vector2(randf_range(-16, 16), randf_range(-8, 8)) * size, "v": v, "r0": 10.0 * size, "r1": 38.0 * size,
			"col": Color(col, 0.55), "dur": dur * randf_range(0.7, 1.1), "delay": i * 0.05, "light": false})


## Glowing motes that drift upward and flicker out.
func embers(at: Vector2, n := 10, spread := 20.0, col := Color(1.0, 0.55, 0.18)) -> void:
	for i in n:
		var v := Vector2(randf_range(-25, 25), randf_range(-90, -35))
		_add({"k": "ember", "p": at + Vector2(randf_range(-spread, spread), randf_range(-spread * 0.4, spread * 0.4)), "v": v,
			"col": col, "r": randf_range(1.6, 3.2), "dur": randf_range(0.7, 1.5), "ph": randf() * TAU, "light": true})


## One slow mote of ash or fire drifting up on the wind: the air over a battlefield.
func drift(at: Vector2, col := Color(1.0, 0.5, 0.16)) -> void:
	_add({"k": "ember", "p": at, "v": Vector2(randf_range(4, 16), randf_range(-34, -12)), "col": col, "r": randf_range(0.9, 1.7),
		"dur": randf_range(2.4, 4.4), "ph": randf() * TAU, "light": true, "slow": true})


## The flash at a gun's muzzle, pointing along `dir`.
func muzzle(at: Vector2, dir: Vector2, col := Color(1.0, 0.78, 0.4), size := 1.0, delay := 0.0) -> void:
	_add({"k": "muzzle", "p": at, "d": dir.normalized(), "col": col, "s": size, "dur": 0.12, "light": true, "delay": delay})
	_add({"k": "glow", "p": at, "col": col, "r0": 26.0 * size, "r1": 10.0 * size, "a": 0.8, "dur": 0.16, "light": true, "delay": delay})


## A blade's arc across `at`, swung toward `dir`.
func slash(at: Vector2, dir: Vector2, col := Color(1.0, 0.95, 0.8), size := 1.0) -> void:
	var ang := dir.angle()
	_add({"k": "slash", "p": at, "a0": ang - 1.2, "a1": ang + 1.2, "r": 34.0 * size, "col": col, "dur": 0.2, "w": 5.0 * size, "light": true})


## A hit landing: a flash, a ring and flying bits; flesh bleeds, armour sparks.
func impact(at: Vector2, col: Color, size := 1.0, flesh := true) -> void:
	_add({"k": "glow", "p": at, "col": col, "r0": 16.0 * size, "r1": 46.0 * size, "a": 0.75, "dur": 0.22, "light": true})
	_add({"k": "ring", "p": at, "col": col, "r0": 8.0 * size, "r1": 44.0 * size, "w": 3.0, "dur": 0.28, "light": true})
	for i in int(7 * size) + 3:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(90, 240) * size + Vector2(0, -60)
		if flesh:
			_add({"k": "drop", "p": at, "v": v, "col": Color(0.45, 0.04, 0.03, 0.9), "r": randf_range(1.5, 3.0), "dur": randf_range(0.35, 0.6), "light": false})
		else:
			_add({"k": "drop", "p": at, "v": v * 1.2, "col": Color(1.0, 0.75, 0.35), "r": randf_range(1.0, 2.0), "dur": randf_range(0.2, 0.4), "light": true})


## A blast: fireball, smoke and debris (big guns, deaths of machines).
func blast(at: Vector2, size := 1.0) -> void:
	_add({"k": "glow", "p": at, "col": Color(1.0, 0.6, 0.2), "r0": 20.0 * size, "r1": 70.0 * size, "a": 0.9, "dur": 0.35, "light": true})
	_add({"k": "ring", "p": at, "col": Color(1.0, 0.75, 0.4), "r0": 10.0 * size, "r1": 80.0 * size, "w": 4.0, "dur": 0.4, "light": true})
	for i in 8:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(30, 120) * size
		_add({"k": "puff", "p": at, "v": v + Vector2(0, -30), "r0": 12.0 * size, "r1": 34.0 * size, "col": Color(1.0, 0.5, 0.15, 0.75), "dur": randf_range(0.25, 0.45), "light": true})
	smoke(at, size, Color(0.12, 0.1, 0.09), 1.4)
	for i in 10:
		var v := Vector2.from_angle(randf_range(PI * 1.1, PI * 1.9)) * randf_range(120, 300) * size
		_add({"k": "drop", "p": at, "v": v, "col": Color(0.1, 0.08, 0.06), "r": randf_range(1.8, 3.4), "dur": randf_range(0.5, 0.8), "light": false})


## A gout of fire from `a` toward `b` (flamers, burnas).
func flame(a: Vector2, b: Vector2, dur := 0.35) -> void:
	var d := b - a
	for i in 26:
		var f := randf()
		var v := d / maxf(0.15, dur) * randf_range(0.8, 1.15) + Vector2(randf_range(-30, 30), randf_range(-30, 30))
		_add({"k": "puff", "p": a + d * f * 0.1, "v": v, "r0": 5.0, "r1": 24.0, "col": Color(1.0, randf_range(0.35, 0.7), 0.12, 0.85),
			"dur": dur * randf_range(0.7, 1.0), "delay": f * dur * 0.6, "light": true})


## A soft pulse of light that swells and fades: blessings, healing, the warp.
func aura(at: Vector2, col: Color, size := 1.0, dur := 0.6) -> void:
	_add({"k": "glow", "p": at, "col": col, "r0": 20.0 * size, "r1": 64.0 * size, "a": 0.55, "dur": dur, "light": true})
	_add({"k": "ring", "p": at, "col": col, "r0": 14.0 * size, "r1": 58.0 * size, "w": 2.5, "dur": dur * 0.9, "light": true})
	for i in 8:
		var v := Vector2(randf_range(-20, 20), randf_range(-70, -30))
		_add({"k": "ember", "p": at + Vector2(randf_range(-26, 26), randf_range(-10, 16)) * size, "v": v, "col": col, "r": randf_range(1.6, 2.6),
			"dur": randf_range(0.5, 0.9), "ph": randf() * TAU, "light": true})


## A ring that runs out over the ground at `at`, flattened like the ground it lies on: the
## shock of a heavy blow, a power going off, a unit taking its turn.
func ground_ring(at: Vector2, col: Color, r := 60.0, dur := 0.45, w := 3.0, squash := 0.36) -> void:
	_add({"k": "gring", "p": at, "col": col, "r0": r * 0.15, "r1": r, "w": w, "sq": squash, "dur": dur, "light": true})


## A circle of runes burning on the ground under a caster: it opens, turns and dies away.
func rune_circle(at: Vector2, col: Color, r := 50.0, dur := 1.2, squash := 0.38) -> void:
	_add({"k": "runes", "p": at, "col": col, "r": r, "sq": squash, "dur": dur, "light": true, "spin": 1.0 if randf() < 0.5 else -1.0})


## Motes of power drawn in from all about, spiralling into `at`: a power being gathered.
func gather(at: Vector2, col: Color, n := 22, radius := 90.0, dur := 0.5) -> void:
	for i in n:
		var a := randf() * TAU
		var r := radius * randf_range(0.6, 1.15)
		_add({"k": "gather", "p": at + Vector2.from_angle(a) * r, "c": at, "a": a, "r0": r, "turn": randf_range(1.2, 2.4) * (1.0 if i % 2 == 0 else -1.0),
			"col": col, "s": randf_range(1.6, 3.0), "dur": dur * randf_range(0.7, 1.0), "delay": randf() * dur * 0.3, "light": true})


## A forked stroke of lightning from `a` to `b` that flickers and is gone.
func lightning(a: Vector2, b: Vector2, col := Color(0.75, 0.85, 1.0), dur := 0.32, w := 2.5, delay := 0.0) -> void:
	var main := _jag(a, b, 10, 0.16)
	var forks: Array = []
	for i in 2:
		var from: Vector2 = main[randi_range(2, main.size() - 3)]
		var d := (b - a).rotated(randf_range(-0.9, 0.9)) * randf_range(0.2, 0.4)
		forks.append(_jag(from, from + d, 5, 0.25))
	_add({"k": "fork", "p": a, "pts": main, "forks": forks, "col": col, "w": w, "dur": dur, "light": true, "delay": delay})


## A crack torn in the ground from `a` to `b` (decision 0058: a rift crawling to its target): it
## opens dark with `col` burning inside it, stays open a moment and closes. `w` is its width open.
func rift(a: Vector2, b: Vector2, col: Color, dur := 1.1, w := 8.0, delay := 0.0) -> void:
	var pts := _jag(a, b, 4, 0.2)
	_add({"k": "rift", "p": a, "pts": pts, "col": col, "w": w, "dur": dur, "light": false, "delay": delay})
	_add({"k": "rift_glow", "p": a, "pts": pts, "col": col, "w": w, "dur": dur, "light": true, "delay": delay, "ph": randf() * TAU})


## A beam of light from `a` to `b` (decision 0048: a line power, or a thread of light to a friend): it
## shoots out from `a` over its first fifth, burns, then thins away. `w` is its width at full strength.
func beam(a: Vector2, b: Vector2, col: Color, w := 10.0, dur := 0.5, delay := 0.0) -> void:
	_add({"k": "beam", "p": a, "b": b, "col": col, "w": w, "dur": dur, "light": true, "delay": delay, "ph": randf() * TAU})


## Sends harm from `from` to one enemy at `to` the way `way` says (FxRecipes.WAYS, decision 0058), on
## the battlefield and in the quick battle alike. `o`: "unit" (the pixels of one hex: every size
## follows it), "fly" (the ball of a lob), "delay", "pillar" (a blast from above draws its column of
## light; a power that falls has its own sheet for that), "top" (the y where the sky starts),
## "foot_from" and "foot_to" (the ground under the two), "head" (the caster's eyes), "ground" (a
## layer under the figures for what runs along the ground; this one if none). Returns when it lands,
## in seconds; 0 when there is nothing to show.
func deliver(way: String, from: Vector2, to: Vector2, col: Color, o := {}) -> float:
	var unit: float = o.get("unit", 50.0)
	var delay: float = o.get("delay", 0.0)
	var foot_to: Vector2 = o.get("foot_to", to + Vector2(0, unit * 0.6))
	var ground: FxLayer = o.get("ground", self)
	match way:
		"arc":
			# Forked lightning leaps from the hand; a second tongue grounds itself beside the target.
			lightning(from, to, col.lightened(0.35), 0.38, 3.4, delay)
			lightning(from, to, col.lightened(0.7), 0.26, 1.5, delay + 0.05)
			lightning(from.lerp(to, 0.6), foot_to + Vector2(randf_range(-0.9, 0.9) * unit, 0.0), col.lightened(0.3), 0.28, 1.6, delay + 0.08)
			sheet(FxRecipes.REACH_SHEET["chain"], to, {"size": 0.6, "delay": delay + 0.06, "tint": col.lightened(0.4)})
			return delay + 0.12
		"lob":
			# Thrown high overhand, it comes down on the target's heads.
			var span := from.distance_to(to)
			var dur := clampf(span / (8.7 * unit), 0.38, 0.85)
			if sheet(String(o.get("fly", "")), from, {"to": to, "hold": dur, "delay": delay, "trail": col, "size": 1.25,
					"arc": unit * 2.2 + span * 0.14}) <= 0.0:
				return 0.0
			return delay + dur
		"crawl":
			# A rift tears along the ground from the caster's feet to the target's.
			var a0: Vector2 = o.get("foot_from", from + Vector2(0, unit * 0.6))
			var steps := clampi(int(a0.distance_to(foot_to) / (unit * 0.8)), 3, 14)
			var prev := a0
			for i in steps:
				var p := a0.lerp(foot_to, float(i + 1) / float(steps)) + Vector2(0, randf_range(-0.14, 0.14) * unit)
				var d := delay + 0.04 * i
				ground.rift(prev, p, col, 1.15, unit * 0.2, d)
				if i % 2 == 1:
					ground.sheet(FxRecipes.REACH_SHEET["chain"], p, {"size": 0.4, "delay": d, "tint": col})
				prev = p
			return delay + 0.04 * steps + 0.05
		"sky":
			# It falls from above.
			if o.get("pillar", false):
				var top := Vector2(to.x + randf_range(-0.15, 0.15) * unit, float(o.get("top", 0.0)))
				beam(top, foot_to, col.lightened(0.25), unit * 0.42, 0.6, delay)
				lightning(top, to, col.lightened(0.65), 0.3, 2.0, delay + 0.05)
				ground.ground_ring(foot_to, col, unit * 0.9, 0.5, 3.0)
				return delay + 0.14
			return delay
		"gaze":
			# Twin beams from the eyes.
			var head: Vector2 = o.get("head", from + Vector2(0, -unit * 0.5))
			for s in [-1.0, 1.0]:
				beam(head + Vector2(0, unit * 0.05 * s), to + Vector2(0, unit * 0.12 * s), col.lightened(0.3), unit * 0.075, 0.55, delay)
			return delay + 0.1
		"tether":
			# A thread of power held between the two while it drains or strips.
			# The thread itself is steady; the power crackles where it leaves its victim and where it arrives.
			beam(from, to, col, unit * 0.13, 0.95, delay)
			lightning(to.lerp(from, 0.22), to, col.lightened(0.55), 0.8, 1.3, delay + 0.05)
			lightning(from.lerp(to, 0.16), from, col.lightened(0.55), 0.7, 1.1, delay + 0.2)
			gather(from, col, 14, unit * 0.9, 0.6)
			return delay + 0.28
		"brand":
			# Nothing flies: the mark burns onto the ground under the target and closes on it.
			ground.rune_circle(foot_to, col.lightened(0.15), unit * 0.95, 1.2)
			gather(to, col, 20, unit * 1.4, 0.42)
			return delay + 0.42
	return 0.0


## A jagged line from `a` to `b` in `n` steps, each knocked aside by up to `rough` of its length.
static func _jag(a: Vector2, b: Vector2, n: int, rough: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := b - a
	var side := Vector2(-d.y, d.x).normalized() * d.length() * rough
	for i in n + 1:
		var p := a + d * (float(i) / n)
		if i > 0 and i < n:
			p += side * randf_range(-0.5, 0.5)
		pts.append(p)
	return pts


## Spent shell cases thrown from a gun at `at`, back from where it fires; they bounce on `floor_y`.
func casings(at: Vector2, dir: Vector2, floor_y: float, n := 3) -> void:
	for i in n:
		var v := Vector2(-signf(dir.x if dir.x != 0.0 else 1.0) * randf_range(40, 110), randf_range(-170, -90))
		_add({"k": "drop", "p": at + Vector2(randf_range(-6, 6), randf_range(-4, 4)), "v": v, "col": Color(0.85, 0.64, 0.28), "r": randf_range(1.2, 1.8),
			"dur": randf_range(0.7, 1.0), "delay": i * 0.05, "light": false, "floor": floor_y + randf_range(-3, 5)})


## A scorch or a splash of blood left on the ground until clear_decals(). A fresh scorch glows a while.
func decal(at: Vector2, size := 1.0, kind := "scorch") -> void:
	var blots: Array = []
	for i in (5 if kind == "scorch" else 7):
		var off := Vector2(randf_range(-1, 1), randf_range(-0.35, 0.35)) * 18.0 * size * (0.3 if i == 0 else 1.0)
		blots.append([off, randf_range(8.0, 15.0) * size * (2.0 if i == 0 else 1.0)])
	_decals.append({"p": at, "kind": kind, "blots": blots, "born": _t, "s": size})
	if _decals.size() > 60:
		_decals.pop_front()
	_shade.queue_redraw()
	_light.queue_redraw()


## Lasting smoke from a burning wreck at `at`, under its firelight, until clear_spots().
func smolder(at: Vector2, size := 1.0) -> void:
	spot(at, Color(1.0, 0.45, 0.12), 22.0 * size)
	_smokers.append({"p": at, "s": size, "next": 0.0})


## One slow puff of a column of smoke going up from `at` and leaning with the wind.
func plume(at: Vector2, size := 1.0, col := Color(0.14, 0.12, 0.11, 0.5)) -> void:
	_add({"k": "puff", "p": at + Vector2(randf_range(-3, 3), 0) * size, "v": Vector2(randf_range(-4, 4), randf_range(-26, -16)) * size,
		"r0": 4.0 * size, "r1": 24.0 * size, "col": col, "dur": randf_range(2.4, 3.6), "light": false, "wind": true, "keep": true})


## A wide, faint bank of smoke drifting low over the ground on the wind; it swells in and fades out.
func haze(at: Vector2, r := 120.0, col := Color(0.2, 0.17, 0.14, 0.12), dur := 10.0) -> void:
	_add({"k": "haze", "p": at, "v": Vector2(randf_range(-3, 3), randf_range(-2, 1)), "r": r * randf_range(0.8, 1.2), "col": col, "dur": dur * randf_range(0.8, 1.2), "light": false})


## A flake of ash falling slowly, swaying on the wind.
func flake(at: Vector2, col := Color(0.62, 0.58, 0.54, 0.75), r := 1.4) -> void:
	_add({"k": "flake", "p": at, "v": Vector2(randf_range(-6, 6), randf_range(10, 22)), "col": col, "r": r * randf_range(0.7, 1.3),
		"dur": randf_range(4.0, 7.0), "ph": randf() * TAU, "light": false})


## A bubble that swells on a pool of sludge and pops.
func bubble(at: Vector2, col := Color(0.55, 0.8, 0.3), size := 1.0) -> void:
	var dur := randf_range(0.7, 1.3)
	_add({"k": "bubble", "p": at, "col": col, "r": randf_range(2.0, 4.0) * size, "dur": dur, "light": false})
	_add({"k": "ring", "p": at, "col": Color(col.lightened(0.3), 0.6), "r0": 1.5 * size, "r1": 6.0 * size, "w": 1.0, "dur": 0.22, "delay": dur, "light": true})


## A pixelfx effect baked into a sheet (FxSheet, decision 0018), placed with its pivot at `at`.
## Returns how long it plays, delay included, in this layer's time (0 when the sheet is missing,
## so callers can fall back to the drawn effects above). Options:
##   size     times the sheet's scale (and this layer's sheet_scale)
##   flip     mirror it (pixelfx effects face right)
##   angle    turn it, radians
##   to       slide it from `at` to this point over its life (a bolt in flight)
##   hold     seconds to play a loop for (one-shots play once)
##   stretch  widen it along its own x (a flame that must reach its target)
##   speed    playback speed; delay  seconds before it starts
##   tint     multiply its colour
##   px       screen pixels per sheet pixel, instead of size x the sheet's scale x sheet_scale
##   follow   a Callable giving its position every frame (a jet under a leaping squad)
##   fade     seconds over which a held loop fades out at its end
##   trail    a colour: a streak of light follows it (a round in flight)
##   arc      pixels it rises above the straight path at mid-flight (something thrown high)
func sheet(name: String, at: Vector2, o := {}) -> float:
	var inf := FxSheet.info(name)
	if inf.is_empty():
		return 0.0
	var looped: bool = inf.get("loop", false)
	var speed: float = o.get("speed", 1.0)
	var dur: float = float(o.get("hold", 0.8)) if looped else float(inf["duration"]) / speed
	var px: float = o.get("px", float(o.get("size", 1.0)) * float(inf.get("scale", 2.0)) * sheet_scale)
	_add({"k": "sheet", "name": name, "p": at, "from": at, "to": o.get("to", at), "dur": dur, "loop": looped, "speed": speed,
		"follow": o.get("follow", Callable()), "size": px, "flip": bool(o.get("flip", false)),
		"angle": float(o.get("angle", 0.0)), "stretch": float(o.get("stretch", 1.0)), "tint": o.get("tint", Color.WHITE),
		"delay": float(o.get("delay", 0.0)), "light": false, "fade": float(o.get("fade", 0.0)), "trail": o.get("trail", Color(0, 0, 0, 0)),
		"arc": float(o.get("arc", 0.0))})
	return dur + float(o.get("delay", 0.0))


## Where a sheet in flight is at `f` of its way: the straight path, lifted by its arc.
static func _flight(it: Dictionary, f: float) -> Vector2:
	var p: Vector2 = (it["from"] as Vector2).lerp(it["to"], f)
	var arc: float = it.get("arc", 0.0)
	if arc != 0.0:
		p.y -= arc * 4.0 * f * (1.0 - f)
	return p


func _add(it: Dictionary) -> void:
	it["t"] = -float(it.get("delay", 0.0))
	_items.append(it)
	if _items.size() > 900:
		_items = _items.slice(_items.size() - 900)


# --- Running and drawing -------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not _spots.is_empty() or (not _decals.is_empty() and _t - float(_decals[-1]["born"]) < 5.0):
		_light.queue_redraw()
	var dt := delta * time_scale
	if _frozen > 0.0:
		_frozen -= delta
		return
	for sm in _smokers:
		sm["next"] -= dt
		if sm["next"] <= 0.0:
			sm["next"] = randf_range(0.22, 0.45)
			plume(sm["p"] + Vector2(randf_range(-6, 6), -4.0), 1.3 * float(sm["s"]), Color(0.1, 0.09, 0.08, 0.5))
	if _items.is_empty():
		return
	for it in _items:
		it["t"] += dt
		if it["t"] < 0.0:
			continue
		match String(it["k"]):
			"sheet":
				var follow: Callable = it["follow"]
				if follow.is_valid():
					it["p"] = follow.call()
				else:
					it["p"] = _flight(it, clampf(it["t"] / it["dur"], 0.0, 1.0))
			"puff":
				it["p"] += it["v"] * dt
				it["v"] *= pow(0.8 if it.get("keep", false) else 0.25, dt)
				if it.get("wind", false):
					it["p"] += wind * dt * minf(1.0, it["t"])
			"gather":
				var k: float = clampf(it["t"] / it["dur"], 0.0, 1.0)
				it["a"] += it["turn"] * dt * (1.0 + 3.0 * k)
				it["p"] = (it["c"] as Vector2) + Vector2.from_angle(it["a"]) * float(it["r0"]) * (1.0 - k * k)
			"flake":
				it["p"] += (it["v"] + wind * 0.7 + Vector2(sin(it["t"] * 1.3 + it["ph"]) * 12.0, 0.0)) * dt
			"haze":
				it["p"] += (it["v"] + wind * 0.8) * dt
			"ember":
				it["p"] += it["v"] * dt
				it["v"].x += sin(it["t"] * (2.0 if it.get("slow", false) else 6.0) + it["ph"]) * (12.0 if it.get("slow", false) else 40.0) * dt
			"drop":
				it["p"] += it["v"] * dt
				it["v"].y += 520.0 * dt
				it["v"] *= pow(0.5, dt)
				if it.has("floor") and it["p"].y > it["floor"] and it["v"].y > 0.0:
					it["p"].y = it["floor"]
					it["v"] = Vector2(it["v"].x * 0.5, -it["v"].y * 0.35)
	_items = _items.filter(func(it): return it["t"] < it["dur"])
	_shade.queue_redraw()
	_light.queue_redraw()
	_px.queue_redraw()
	_px_light.queue_redraw()


func _draw_sheets(ci: Control, light: bool) -> void:
	for it in _items:
		if it["k"] != "sheet" or it["t"] < 0.0:
			continue
		var name: String = it["name"]
		var f := FxSheet.frame_at(name, it["t"] * float(it["speed"]), it["loop"])
		if f < 0:
			continue
		var tint: Color = it["tint"]
		var fade: float = it["fade"]
		if fade > 0.0:
			# loops held for a while fade out over their last `fade` seconds
			tint.a *= clampf((float(it["dur"]) - float(it["t"])) / fade, 0.0, 1.0)
		FxSheet.draw_frame(ci, name, f, it["p"], it["size"], it["flip"], it["angle"], tint, light, it["stretch"])


func _draw_kind(ci: Control, light: bool) -> void:
	var soft := soft_tex()
	var spark := spark_tex()
	if light:
		for sp in _spots:
			var ph: float = sp["ph"]
			var f: float = sp["f"]
			var fl := 0.78 + 0.12 * sin(_t * 7.0 * f + ph) + 0.1 * sin(_t * 17.0 * f + ph * 2.0)
			var r: float = sp["r"] * fl
			var p: Vector2 = sp["p"]
			ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(sp["col"], 0.34 * fl))
			ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r) * 0.35, Vector2(r, r) * 0.7), false, Color(sp["col"].lightened(0.3), 0.5 * fl))
	if not _decals.is_empty():
		_draw_decals(ci, light)
	for it in _items:
		if it["k"] == "sheet":
			if light and it["t"] >= 0.0 and (it["trail"] as Color).a > 0.0:
				_draw_trail(ci, it)
			continue
		if bool(it.get("light", false)) != light or it["t"] < 0.0:
			continue
		var f: float = clampf(it["t"] / it["dur"], 0.0, 1.0)
		var col: Color = it["col"]
		var p: Vector2 = it["p"]
		match String(it["k"]):
			"puff":
				var r: float = lerpf(it["r0"], it["r1"], 1.0 - pow(1.0 - f, 2.0))
				var a: float = col.a * (1.0 - f) * minf(1.0, f * 6.0)
				ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, a))
			"ember":
				var fl := 0.6 + 0.4 * sin(it["t"] * 22.0 + it["ph"])
				var r: float = it["r"] * (1.0 - f * 0.5)
				ci.draw_texture_rect(spark, Rect2(p - Vector2(r, r) * 3.0, Vector2(r, r) * 6.0), false, Color(col, (1.0 - f) * fl))
			"glow":
				var r: float = lerpf(it["r0"], it["r1"], f)
				ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, it["a"] * (1.0 - f)))
			"ring":
				var r: float = lerpf(it["r0"], it["r1"], 1.0 - pow(1.0 - f, 2.0))
				ci.draw_arc(p, r, 0.0, TAU, 40, Color(col, 0.8 * (1.0 - f)), it["w"] * (1.0 - f * 0.6), true)
			"muzzle":
				var d: Vector2 = it["d"]
				var n := Vector2(-d.y, d.x)
				var s: float = it["s"] * (1.0 - f * 0.5)
				var len := 30.0 * s
				var pts := PackedVector2Array([p - n * 7.0 * s, p + d * len, p + n * 7.0 * s, p - d * 6.0 * s])
				ci.draw_colored_polygon(pts, Color(col, 1.0 - f))
				ci.draw_colored_polygon(PackedVector2Array([p - d * 3.0 * s - n * 3.0 * s, p + d * len * 0.6, p + n * 3.0 * s - d * 3.0 * s]), Color(1, 1, 0.9, 1.0 - f))
				ci.draw_colored_polygon(PackedVector2Array([p + n * 14.0 * s, p + d * 9.0 * s, p - n * 14.0 * s, p - d * 4.0 * s]), Color(col, 0.6 * (1.0 - f)))
			"slash":
				var a0: float = it["a0"]
				var a1: float = it["a1"]
				var head := lerpf(a0, a1, minf(1.0, f * 1.8))
				var tail := lerpf(a0, a1, maxf(0.0, f * 1.8 - 0.55))
				if head > tail:
					var r: float = it["r"]
					ci.draw_arc(p, r, tail, head, 18, Color(col, 0.9 * (1.0 - f)), it["w"], true)
					ci.draw_arc(p, r - 3.0, tail, head, 18, Color(1, 1, 1, 0.8 * (1.0 - f)), it["w"] * 0.35, true)
			"drop":
				var r: float = it["r"] * (1.0 - f * 0.4)
				if light:
					ci.draw_texture_rect(spark, Rect2(p - Vector2(r, r) * 2.0, Vector2(r, r) * 4.0), false, Color(col, 1.0 - f))
				else:
					ci.draw_circle(p, r, Color(col, col.a * (1.0 - f * f)))
			"gring":
				var r: float = lerpf(it["r0"], it["r1"], 1.0 - pow(1.0 - f, 3.0))
				ci.draw_set_transform(p, 0.0, Vector2(1.0, it["sq"]))
				ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(col, 0.9 * (1.0 - f)), it["w"] * (1.0 - f * 0.5) / float(it["sq"]) * 0.6, true)
				ci.draw_arc(Vector2.ZERO, r * 0.92, 0.0, TAU, 48, Color(col.lightened(0.4), 0.5 * (1.0 - f)), 1.2, true)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"runes":
				_draw_runes(ci, it, f)
			"gather":
				var r: float = it["s"] * (0.6 + 0.8 * f)
				var a: float = minf(1.0, f * 4.0)
				ci.draw_texture_rect(spark, Rect2(p - Vector2(r, r) * 3.0, Vector2(r, r) * 6.0), false, Color(col.lightened(0.2), a))
			"fork":
				var a := 1.0 if f < 0.15 else (0.25 if f < 0.3 else (0.9 if f < 0.45 else (1.0 - f) * 1.6))
				var w: float = it["w"]
				ci.draw_polyline(it["pts"], Color(col, 0.35 * a), w * 4.0, true)
				ci.draw_polyline(it["pts"], Color(col.lightened(0.6), a), w, true)
				for fk in it["forks"]:
					ci.draw_polyline(fk, Color(col, 0.6 * a), w * 0.6, true)
			"rift", "rift_glow":
				# Torn open in its first tenth, open, then closing over its last two fifths.
				var open := minf(1.0, f / 0.1) * (1.0 - maxf(0.0, f - 0.6) / 0.4)
				var w: float = it["w"]
				if it["k"] == "rift":
					ci.draw_polyline(it["pts"], Color(0.03, 0.01, 0.05, 0.9 * minf(1.0, open * 1.5)), maxf(1.5, w * open), true)
				else:
					# The light that tears it open goes out at once; what burns on is the glow about the dark.
					var flick := 0.8 + 0.2 * sin(it["t"] * 31.0 + it["ph"])
					var tear := maxf(0.0, 1.0 - f / 0.22)
					ci.draw_polyline(it["pts"], Color(col, 0.34 * open * flick), w * 2.6, true)
					if tear > 0.0:
						ci.draw_polyline(it["pts"], Color(col.lightened(0.6), 0.9 * tear), maxf(1.2, w * 0.35), true)
			"beam":
				var b: Vector2 = it["b"]
				var reach := minf(1.0, f * 5.0)
				var end := p.lerp(b, reach)
				var a := minf(1.0, f * 8.0) * (1.0 - maxf(0.0, f - 0.55) / 0.45)
				var w: float = it["w"] * (1.0 - 0.6 * maxf(0.0, f - 0.5)) * (0.85 + 0.15 * sin(it["t"] * 40.0 + it["ph"]))
				ci.draw_line(p, end, Color(col, 0.22 * a), w * 2.6, true)
				ci.draw_line(p, end, Color(col, 0.55 * a), w, true)
				ci.draw_line(p, end, Color(col.lightened(0.7), 0.95 * a), maxf(1.5, w * 0.3), true)
				ci.draw_texture_rect(soft, Rect2(end - Vector2(w, w) * 1.6, Vector2(w, w) * 3.2), false, Color(col.lightened(0.3), 0.8 * a))
			"haze":
				var r: float = it["r"] * (0.85 + 0.3 * f)
				ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r * 0.38), Vector2(r, r * 0.38) * 2.0), false, Color(col, col.a * sin(PI * f)))
			"flake":
				var a: float = minf(1.0, it["t"] * 2.0) * clampf((it["dur"] - it["t"]) / 1.2, 0.0, 1.0)
				ci.draw_circle(p, it["r"], Color(col, col.a * a))
			"bubble":
				var r: float = it["r"] * (0.3 + 0.7 * f)
				ci.draw_circle(p, r, Color(col.darkened(0.35), 0.55))
				ci.draw_arc(p, r, 0.0, TAU, 12, Color(col.lightened(0.2), 0.7), 0.8, true)
				ci.draw_circle(p + Vector2(-0.35, -0.35) * r, r * 0.28, Color(1, 1, 0.85, 0.6))


## The streak of light behind a round in flight.
func _draw_trail(ci: Control, it: Dictionary) -> void:
	var col: Color = it["trail"]
	var f: float = clampf(it["t"] / it["dur"], 0.0, 1.0)
	var head: Vector2 = it["p"]
	var f0 := maxf(0.0, f - 0.35)
	var a := 1.0 - maxf(0.0, f - 0.85) / 0.15
	for i in 4:
		var u0 := float(i) / 4.0
		var u1 := float(i + 1) / 4.0
		ci.draw_line(_flight(it, lerpf(f0, f, u0)), _flight(it, lerpf(f0, f, u1)), Color(col, a * 0.5 * u1), 2.0 + 5.0 * u1, true)
	ci.draw_line(_flight(it, lerpf(f0, f, 0.5)), head, Color(col.lightened(0.6), a * 0.9), 1.6, true)


## A circle of runes on the ground, flattened, turning; it opens fast and dies away slowly.
func _draw_runes(ci: Control, it: Dictionary, f: float) -> void:
	var col: Color = it["col"]
	var r: float = it["r"] * (0.6 + 0.4 * minf(1.0, f * 6.0))
	var a := minf(1.0, f * 6.0) * minf(1.0, (1.0 - f) / 0.4)
	var rot: float = float(it["t"]) * 1.4 * float(it["spin"])
	ci.draw_set_transform(it["p"], 0.0, Vector2(1.0, it["sq"]))
	var soft := soft_tex()
	ci.draw_texture_rect(soft, Rect2(-Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), false, Color(col, 0.35 * a))
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(col, 0.95 * a), 2.6, true)
	ci.draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 56, Color(col, 0.7 * a), 1.4, true)
	# glyphs ride the band between the rings
	for i in 10:
		var ang := rot + i * TAU / 10.0
		var c := Vector2.from_angle(ang) * r * 0.9
		var t := Vector2.from_angle(ang + PI / 2.0) * r * 0.05
		var n := Vector2.from_angle(ang) * r * 0.06
		if i % 2 == 0:
			ci.draw_colored_polygon(PackedVector2Array([c - t, c + n, c + t, c - n]), Color(col.lightened(0.4), a))
		else:
			ci.draw_line(c - t * 1.3, c + t * 1.3, Color(col.lightened(0.3), a), 1.4, true)
			ci.draw_line(c - n, c + n, Color(col.lightened(0.3), a), 1.4, true)
	# a turning star of two triangles inside
	for k in 2:
		var tri := PackedVector2Array()
		for j in 4:
			tri.append(Vector2.from_angle(-rot * 0.6 + k * PI / 3.0 + j * TAU / 3.0) * r * 0.78)
		ci.draw_polyline(tri, Color(col, 0.75 * a), 1.6, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Scorches and blood on the ground; a fresh scorch still glows (light pass).
func _draw_decals(ci: Control, light: bool) -> void:
	var soft := soft_tex()
	for d in _decals:
		var at: Vector2 = d["p"]
		var age: float = _t - float(d["born"])
		var scorch: bool = d["kind"] == "scorch"
		if light:
			if scorch and age < 5.0:
				var r: float = 26.0 * float(d["s"])
				var g := (1.0 - age / 5.0) * (0.8 + 0.2 * sin(_t * 9.0 + at.x))
				ci.draw_texture_rect(soft, Rect2(at - Vector2(r, r * 0.45), Vector2(r, r * 0.45) * 2.0), false, Color(1.0, 0.42, 0.1, 0.45 * g))
			continue
		var a := minf(1.0, age * 5.0)
		for b in d["blots"]:
			var o: Vector2 = b[0]
			var r: float = b[1]
			var col := Color(0.03, 0.022, 0.015, 0.6 * a) if scorch else Color(0.24, 0.02, 0.015, 0.55 * a)
			ci.draw_texture_rect(soft, Rect2(at + o - Vector2(r, r * 0.42), Vector2(r, r * 0.42) * 2.0), false, col)
