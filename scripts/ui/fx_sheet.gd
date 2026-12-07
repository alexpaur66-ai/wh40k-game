class_name FxSheet
extends Node2D
## Plays one effect baked from pixelfx (tools/fx/import_pixelfx.py, decision 0018): its colour frames
## drawn normally and its light frames added on top, so fire, magic and sparks glow over the paintings.
##
##   var fx := FxSheet.new()
##   add_child(fx)
##   fx.position = where
##   fx.play("brazier", true, true)    # loop, starting on a random frame
##   fx.finished.connect(fx.queue_free) # one-shots say when they are done
##
## The statics read the same sheets for code that draws effects itself (FxLayer on the battlefield):
## FxSheet.has(name), FxSheet.info(name), FxSheet.frame_at(name, t), FxSheet.draw_frame(canvas, ...).
## A missing sheet is no error: has() says false and play() does nothing, so a game without the
## baked files still runs.

signal finished

const DIR := "res://assets/fx/"

static var _info := {}
static var _tex := {}


## Lets go of every loaded sheet (a battle calls it when it closes, so its effects leave video memory).
static func forget() -> void:
	_tex.clear()

var sheet := ""
var loop := false
var speed := 1.0
var t := 0.0
## Mirror it (pixelfx draws directional effects facing right).
var flip := false
## Draw size in screen pixels per sheet pixel; 0 uses the sheet's own "scale".
var px_scale := 0.0
var tint := Color.WHITE
var light_strength := 1.0
var playing := false

var _light: Node2D


func _init() -> void:
	_light = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(_draw_light)
	add_child(_light)


## Starts `name` from its first frame, or from a random one (loops only), so that many copies of
## one loop do not flicker in step.
func play(name: String, looped := false, random_start := false) -> void:
	sheet = name
	loop = looped
	t = 0.0
	playing = has(name)
	var inf := info(name)
	if playing:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if inf.get("smooth", false) else CanvasItem.TEXTURE_FILTER_NEAREST
		# Light is soft and stored smaller: always filtered smoothly.
		_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if random_start and looped:
			t = randf() * float(inf["duration"])
	set_process(playing)
	queue_redraw()
	_light.queue_redraw()


func stop() -> void:
	playing = false
	set_process(false)
	queue_redraw()
	_light.queue_redraw()


func _process(delta: float) -> void:
	if not playing:
		return
	t += delta * speed
	if not loop and frame_at(sheet, t, false) < 0:
		playing = false
		set_process(false)
		queue_redraw()
		_light.queue_redraw()
		finished.emit()
		return
	queue_redraw()
	_light.queue_redraw()


func _scale() -> float:
	return px_scale if px_scale > 0.0 else float(info(sheet).get("scale", 2.0))


func _draw() -> void:
	if playing:
		draw_frame(self, sheet, frame_at(sheet, t, loop), Vector2.ZERO, _scale(), flip, 0.0, tint, false)


func _draw_light() -> void:
	if playing:
		draw_frame(_light, sheet, frame_at(sheet, t, loop), Vector2.ZERO, _scale(), flip, 0.0, Color(tint, tint.a * light_strength), true)


# --- Reading sheets ---------------------------------------------------------------------------

## The sheet's JSON (frames, columns, size, pivot, fps, loop, light, scale, act), or {} if missing.
static func info(name: String) -> Dictionary:
	if _info.has(name):
		return _info[name]
	var d := {}
	var path := DIR + name + ".json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and ResourceLoader.exists(DIR + name + ".png"):
			d = parsed
	_info[name] = d
	return d


static func has(name: String) -> bool:
	return not info(name).is_empty()


## The colour sheet, or with `light` the light sheet (null when the effect gives off no light).
static func tex(name: String, light := false) -> Texture2D:
	var key := name + ("_light" if light else "")
	if _tex.has(key):
		return _tex[key]
	var t: Texture2D = null
	if has(name) and (not light or info(name).get("light", false)):
		var p := DIR + key + ".png"
		if ResourceLoader.exists(p):
			t = load(p)
	_tex[key] = t
	return t


## How long one pass of the sheet lasts, in seconds.
static func duration(name: String) -> float:
	return float(info(name).get("duration", 0.0))


## The frame shown `t` seconds in; -1 once a one-shot is over.
static func frame_at(name: String, t: float, looped := false) -> int:
	var inf := info(name)
	if inf.is_empty():
		return -1
	var n := int(inf["frames"])
	var f := int(floor(t * float(inf["fps"])))
	if looped:
		return posmod(f, n)
	return f if f < n and t >= 0.0 else -1


## Where frame `i` sits in the sheet (`light`: in the light sheet, which is `light_div` times smaller).
static func region(name: String, i: int, light := false) -> Rect2:
	var inf := info(name)
	var size: Array = inf["size"]
	var cols := int(inf["columns"])
	var w := float(size[0])
	var h := float(size[1])
	if light:
		var div := float(inf.get("light_div", 1))
		w = ceilf(w / div)
		h = ceilf(h / div)
	return Rect2(Vector2(float(i % cols) * w, float(i / cols) * h), Vector2(w, h))


## Draws frame `i` of `name` on `ci` with its pivot at `pos`, `scale` screen pixels per sheet pixel,
## turned by `angle` (radians) and mirrored by `flip`. `light` draws the light sheet instead (give
## it a canvas item with additive blend). Draws nothing for a missing sheet or frame.
static func draw_frame(ci: CanvasItem, name: String, i: int, pos: Vector2, scale: float, flip := false, angle := 0.0, modulate := Color.WHITE, light := false, stretch := 1.0) -> void:
	if i < 0:
		return
	var t := tex(name, light)
	if t == null:
		return
	var inf := info(name)
	var pivot: Array = inf["pivot"]
	var src := region(name, i, light)
	# A light sheet is smaller (light_div); it covers the same ground as the colour frame.
	var k := float(inf.get("light_div", 1)) if light else 1.0
	ci.draw_set_transform(pos, angle, Vector2(scale * stretch * (-1.0 if flip else 1.0), scale))
	ci.draw_texture_rect_region(t, Rect2(Vector2(-float(pivot[0]), -float(pivot[1])), src.size * k), src, modulate)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
