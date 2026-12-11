class_name FxNumbers
extends Control
## Words and numbers that burst over a battlefield: damage that pops out of a struck unit and
## falls away, a destroyed stack's stamp, a new round's banner, and the marker over the unit
## whose turn it is. Plain data advanced in _process and drawn over the field's effects.
##
##   var nums := FxNumbers.new()
##   stage.add_child(nums)                          # full-rect, ignores the mouse
##   nums.number(at, "-120", Color.RED, 0.6, dir, "6 slain")
##   nums.stamp(at, "Destroyed", UIKit.BAD)
##   nums.mark(func(): return token_head)           # until unmark()

## Speeds everything up or slows it down, like FxLayer.time_scale.
var time_scale := 1.0
var _items: Array = []
var _marker := {}
var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A number that pops out of a struck unit, swells, and falls off toward the side it was pushed.
## `weight` 0..1 is how heavy the blow was: heavier is bigger and stays longer. `sub` is a
## smaller second line ("6 slain").
func number(at: Vector2, text: String, col: Color, weight := 0.3, dir := Vector2.ZERO, sub := "") -> void:
	weight = clampf(weight, 0.0, 1.0)
	var side := signf(dir.x) if absf(dir.x) > 0.1 else (1.0 if randf() < 0.5 else -1.0)
	_items.append({"k": "num", "p": at, "s": text, "sub": sub, "col": col, "size": int(lerpf(22.0, 40.0, weight)), "t": 0.0,
		"dur": 1.2 + 0.4 * weight, "v": Vector2(side * randf_range(28.0, 55.0), -randf_range(150.0, 185.0)), "heavy": weight >= 0.5})
	queue_redraw()


## A word slammed down over a spot ("Destroyed"), held a moment, then gone.
func stamp(at: Vector2, text: String, col: Color, size := 30) -> void:
	_items.append({"k": "stamp", "p": at, "s": text, "col": col, "size": size, "t": 0.0, "dur": 1.35, "rot": randf_range(-0.1, 0.1)})
	queue_redraw()


## A banner across the field: a line of fire opens and the words rise out of it, then fade.
func banner(at: Vector2, text: String, col: Color, width := 600.0, size := 44) -> void:
	_items.append({"k": "banner", "p": at, "s": text, "col": col, "t": 0.0, "dur": 1.15, "w": width, "size": size})
	queue_redraw()


## The marker over the unit whose turn it is: a chevron that bobs over the point `follow` gives.
func mark(follow: Callable, col := UIKit.GOLD) -> void:
	_marker = {"follow": follow, "col": col, "born": _t}


func unmark() -> void:
	_marker = {}
	queue_redraw()


func clear() -> void:
	_items.clear()
	_marker = {}
	queue_redraw()


func busy() -> bool:
	return not _items.is_empty()


func _process(delta: float) -> void:
	_t += delta
	if _items.is_empty() and _marker.is_empty():
		return
	for it in _items:
		it["t"] += delta * time_scale
	_items = _items.filter(func(it): return it["t"] < it["dur"])
	queue_redraw()


func _draw() -> void:
	var num_font := UIKit.caps_font(1)   # numbers read clearly in it (never in the display face)
	var word_font := UIKit.display_font()
	for it in _items:
		match String(it["k"]):
			"num":
				_draw_number(it, num_font)
			"stamp":
				_draw_stamp(it, word_font)
			"banner":
				_draw_banner(it, word_font)
	if not _marker.is_empty():
		_draw_marker()


func _draw_number(it: Dictionary, font: Font) -> void:
	var t: float = it["t"]
	var v: Vector2 = it["v"]
	var p: Vector2 = it["p"] + Vector2(v.x * t, v.y * t + 0.5 * 300.0 * t * t)
	# it pops: grows past its size in a blink, then settles
	var s := 1.0
	if t < 0.07:
		s = lerpf(0.5, 1.55, t / 0.07)
	elif t < 0.22:
		s = lerpf(1.55, 1.0, (t - 0.07) / 0.15)
	var a := clampf((float(it["dur"]) - t) / 0.4, 0.0, 1.0)
	var size: int = it["size"]
	var col: Color = it["col"]
	if t < 0.06 and it["heavy"]:
		col = Color(1.0, 0.97, 0.85)   # a white-hot first instant for heavy blows
	var text: String = it["s"]
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_set_transform(p, 0.0, Vector2(s, s))
	draw_string_outline(font, Vector2(-w / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(6, size / 4), Color(0, 0, 0, 0.95 * a))
	draw_string(font, Vector2(-w / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a))
	var sub: String = it["sub"]
	if sub != "":
		var ss := maxi(14, int(size * 0.55))
		var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
		var y := ss + 4.0
		draw_string_outline(font, Vector2(-sw / 2.0, y), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, 6, Color(0, 0, 0, 0.9 * a))
		draw_string(font, Vector2(-sw / 2.0, y), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(0.93, 0.88, 0.76, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_stamp(it: Dictionary, font: Font) -> void:
	var t: float = it["t"]
	var s := 1.0
	if t < 0.1:
		s = lerpf(2.3, 0.94, t / 0.1)
	elif t < 0.2:
		s = lerpf(0.94, 1.0, (t - 0.1) / 0.1)
	var a := minf(1.0, t / 0.05) * clampf((float(it["dur"]) - t) / 0.45, 0.0, 1.0)
	var size: int = it["size"]
	var text: String = String(it["s"]).to_upper()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var jolt := Vector2.ZERO
	if t > 0.1 and t < 0.22:
		jolt = Vector2(randf_range(-2, 2), randf_range(-2, 2))
	draw_set_transform(it["p"] + jolt, it["rot"], Vector2(s, s))
	var band := Rect2(Vector2(-w / 2.0 - 16.0, -size * 0.95), Vector2(w + 32.0, size * 1.3))
	draw_rect(band, Color(0.04, 0.02, 0.015, 0.62 * a))
	draw_line(band.position, Vector2(band.end.x, band.position.y), Color(it["col"], 0.85 * a), 2.0)
	draw_line(Vector2(band.position.x, band.end.y), band.end, Color(it["col"], 0.85 * a), 2.0)
	draw_string_outline(font, Vector2(-w / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(0, 0, 0, 0.95 * a))
	draw_string(font, Vector2(-w / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(it["col"], a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_banner(it: Dictionary, font: Font) -> void:
	var t: float = it["t"]
	var dur: float = it["dur"]
	var col: Color = it["col"]
	var p: Vector2 = it["p"]
	var open := 1.0 - pow(1.0 - minf(1.0, t / 0.3), 3.0)
	var a := clampf((dur - t) / 0.4, 0.0, 1.0)
	var half: float = float(it["w"]) * 0.5 * open
	var soft := FxLayer.soft_tex()
	draw_texture_rect(soft, Rect2(p - Vector2(half * 1.1, 46.0), Vector2(half * 2.2, 92.0)), false, Color(0.0, 0.0, 0.0, 0.55 * a))
	for k in [[14.0, 0.25], [6.0, 0.5], [2.0, 1.0]]:
		draw_line(p + Vector2(-half, 22.0), p + Vector2(half, 22.0), Color(col, float(k[1]) * a * 0.8), float(k[0]))
	draw_circle(p + Vector2(-half, 22.0), 3.0, Color(col.lightened(0.4), a))
	draw_circle(p + Vector2(half, 22.0), 3.0, Color(col.lightened(0.4), a))
	var size: int = it["size"]
	var text: String = String(it["s"]).to_upper()
	var rise := 1.0 - pow(1.0 - clampf((t - 0.1) / 0.3, 0.0, 1.0), 2.0)
	var ta := rise * a
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p + Vector2(-w / 2.0, 12.0 - 10.0 * rise)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, 0.9 * ta))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UIKit.PARCHMENT.lerp(col, 0.35), ta))


func _draw_marker() -> void:
	var follow: Callable = _marker["follow"]
	if not follow.is_valid():
		return
	var head: Vector2 = follow.call()
	var col: Color = _marker["col"]
	var k := minf(1.0, (_t - float(_marker["born"])) / 0.2)
	var bob := sin(_t * 5.0) * 4.0
	var p := head + Vector2(0, -16.0 + bob - 18.0 * (1.0 - k))
	var s := 11.0
	var tri := PackedVector2Array([p + Vector2(-s, -s * 0.9), p + Vector2(s, -s * 0.9), p + Vector2(0, s * 0.5)])
	var soft := FxLayer.soft_tex()
	draw_texture_rect(soft, Rect2(p - Vector2(18, 16), Vector2(36, 30)), false, Color(col, 0.35 * k))
	draw_colored_polygon(tri, Color(col, k))
	var outline := tri.duplicate()
	outline.append(tri[0])
	draw_polyline(outline, Color(0, 0, 0, 0.85 * k), 2.0, true)
	draw_line(p + Vector2(-s * 0.55, -s * 0.55), p + Vector2(0, s * 0.1), Color(1, 1, 0.85, 0.7 * k), 1.5, true)
