class_name ScreenFade
extends RefCounted
## Soft ways for screens to arrive (decision 0021): a window, a stronghold or a message
## fades in over the map instead of snapping into place, and its frame settles from a
## little smaller, as a book's page settles. Neither waits for anything nor blocks the
## mouse, so the game and its tests go on at once.

const FADE := 0.16
const POP := 0.2
const POP_FROM := 0.95


## Fades `c` (and all it holds) in from nothing.
static func fade_in(c: CanvasItem, sec := FADE) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Lets a window settle from a little smaller to its size, about its middle. Waits a
## frame for its container to lay it out, so the middle is known.
static func pop(c: Control, sec := POP) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.scale = Vector2(POP_FROM, POP_FROM)
	await c.get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
