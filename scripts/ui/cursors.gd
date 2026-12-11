class_name Cursors
extends RefCounted
## The forged mouse cursors (decision 0021). tools/ui/make_ui.py forges them into
## assets/ui/cursors/ (group "cursors"); this puts each on one of Godot's cursor shapes,
## so a control or the map only has to name the shape.
##
## The pointer replaces the arrow everywhere. The others say what a click would do, as
## on an old strategy map: march, attack, shoot, enter, claim, cast, nothing (blocked),
## or wait while the computer or a march is busy. The map sets them with `on_map` (the
## map is no Control, so it is Input's default shape); the battlefield sets its own
## field's `mouse_default_cursor_shape` with `shape`.

const _DIR := "res://assets/ui/cursors/"
## name -> [the Godot shape it stands on, its hot spot as a share of the picture]
const KINDS := {
	"pointer": [Input.CURSOR_ARROW, Vector2(0.1, 0.06)],
	"move": [Input.CURSOR_MOVE, Vector2(0.5, 0.55)],
	"attack": [Input.CURSOR_DRAG, Vector2(0.5, 0.5)],
	"shoot": [Input.CURSOR_CROSS, Vector2(0.5, 0.5)],
	"enter": [Input.CURSOR_CAN_DROP, Vector2(0.5, 0.55)],
	"visit": [Input.CURSOR_HELP, Vector2(0.22, 0.9)],
	"cast": [Input.CURSOR_BDIAGSIZE, Vector2(0.5, 0.5)],
	"blocked": [Input.CURSOR_FORBIDDEN, Vector2(0.5, 0.5)],
	"busy": [Input.CURSOR_BUSY, Vector2(0.5, 0.5)],
}
## The pointer's size at a 1600 × 900 window; the others are a little larger, since they
## stand on the thing they name.
const POINTER_PX := 32
const SIGN_PX := 40

static var installed := false
static var _on_map := "pointer"


## Puts the forged pictures on the shapes, sized for a window `scale` times 1600 × 900.
## Does nothing without a display (headless tests).
static func install(scale := 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for kind in KINDS:
		var tex: Texture2D = load(_DIR + kind + ".png")
		if tex == null:
			continue
		var img := tex.get_image()
		if img == null:
			continue
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		var px := clampi(roundi((POINTER_PX if kind == "pointer" else SIGN_PX) * clampf(scale, 1.0, 2.0)), 24, 96)
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
		var hot: Vector2 = KINDS[kind][1] * px
		var s: int = KINDS[kind][0]
		Input.set_custom_mouse_cursor(img, s as Input.CursorShape, hot)
		if kind == "busy":
			Input.set_custom_mouse_cursor(img, Input.CURSOR_WAIT, hot)
		if kind == "pointer":
			Input.set_custom_mouse_cursor(img, Input.CURSOR_POINTING_HAND, hot)
	installed = true


## The Godot shape a cursor kind stands on (for a Control's mouse_default_cursor_shape).
static func shape(kind: String) -> Control.CursorShape:
	var s: int = KINDS.get(kind, KINDS["pointer"])[0]
	return s as Control.CursorShape


## Shows `kind` wherever the mouse is over no control: the adventure map.
static func on_map(kind: String) -> void:
	if kind == _on_map:
		return
	_on_map = kind
	var s: int = KINDS.get(kind, KINDS["pointer"])[0]
	Input.set_default_cursor_shape(s as Input.CursorShape)


## What the map shows now (for tests).
static func map_kind() -> String:
	return _on_map


## Calls `check` a few times a second while it is in the tree: the map asks again what
## the cursor should be when nothing moved the mouse (a march ends, the computer's turn
## starts).
class Watcher:
	extends Node
	var check: Callable
	var _t := 0.0

	func _process(delta: float) -> void:
		_t -= delta
		if _t <= 0.0:
			_t = 0.12
			if check.is_valid():
				check.call()
