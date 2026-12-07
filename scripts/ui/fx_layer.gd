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
var _t := 0.0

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
	_light.queue_redraw()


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
func dust(at: Vector2, size := 1.0, col := Color(0.42, 0.36, 0.28)) -> void:
	for i in 5:
		var v := Vector2(randf_range(-60, 60), randf_range(-26, -4)) * size
		_add({"k": "puff", "p": at + Vector2(randf_range(-14, 14) * size, randf_range(-3, 3)), "v": v, "r0": 7.0 * size, "r1": 22.0 * size,
			"col": Color(col, 0.42), "dur": randf_range(0.5, 0.8), "light": false})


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
func muzzle(at: Vector2, dir: Vector2, col := Color(1.0, 0.78, 0.4), size := 1.0) -> void:
	_add({"k": "muzzle", "p": at, "d": dir.normalized(), "col": col, "s": size, "dur": 0.12, "light": true})
	_add({"k": "glow", "p": at, "col": col, "r0": 26.0 * size, "r1": 10.0 * size, "a": 0.8, "dur": 0.16, "light": true})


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
		"delay": float(o.get("delay", 0.0)), "light": false, "fade": float(o.get("fade", 0.0))})
	return dur + float(o.get("delay", 0.0))


func _add(it: Dictionary) -> void:
	it["t"] = -float(it.get("delay", 0.0))
	_items.append(it)
	if _items.size() > 900:
		_items = _items.slice(_items.size() - 900)


# --- Running and drawing -------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not _spots.is_empty():
		_light.queue_redraw()
	if _items.is_empty():
		return
	var dt := delta * time_scale
	if _frozen > 0.0:
		_frozen -= delta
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
					it["p"] = (it["from"] as Vector2).lerp(it["to"], clampf(it["t"] / it["dur"], 0.0, 1.0))
			"puff":
				it["p"] += it["v"] * dt
				it["v"] *= pow(0.25, dt)
			"ember":
				it["p"] += it["v"] * dt
				it["v"].x += sin(it["t"] * (2.0 if it.get("slow", false) else 6.0) + it["ph"]) * (12.0 if it.get("slow", false) else 40.0) * dt
			"drop":
				it["p"] += it["v"] * dt
				it["v"].y += 520.0 * dt
				it["v"] *= pow(0.5, dt)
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
	for it in _items:
		if bool(it.get("light", false)) != light or it["t"] < 0.0 or it["k"] == "sheet":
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
