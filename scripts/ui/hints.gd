class_name Hints
extends RefCounted
## Hints for the first games (decision 0025): a short note the first time something new
## happens (data/hints.json). Each player sees each hint once, by the name they play under
## (Prefs); the settings panel switches them off or shows them all again. A hint is a card
## at the top left that does not stop the game; "Got it" puts it away.

const LAYER := 115

static var _texts: Dictionary = {}
static var _queue: Array = []
static var _card: Control = null


static func texts() -> Dictionary:
	if _texts.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints.json"))
		_texts = parsed if parsed is Dictionary else {"_": {}}
	return _texts


## Shows hint `id` to the person whose turn it is, unless they have seen it, hints are off
## or the computer is playing.
static func show(main: Node, id: String) -> void:
	if not Prefs.hints_on() or main == null or main.gs == null or not texts().has(id):
		return
	var gs: GameState = main.gs
	if AIPlayer.is_ai(gs, gs.current_index()):
		return
	var who := String(gs.current_player()["name"])
	if Prefs.hints_seen(who).has(id) or _queue.any(func(q): return q[1] == id):
		return
	Prefs.mark_hint_seen(who, id)
	_queue.append([main, id])
	if _card == null or not is_instance_valid(_card):
		_next()


## Puts away the hint on screen and any waiting.
static func clear() -> void:
	_queue.clear()
	if _card != null and is_instance_valid(_card):
		_card.get_parent().queue_free()
	_card = null


static func _next() -> void:
	_card = null
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		var main: Node = q[0]
		if is_instance_valid(main) and main.is_inside_tree():
			_build(main, String(q[1]))
			return


static func _build(main: Node, id: String) -> void:
	var h: Dictionary = texts()[id]
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	main.add_child(layer)
	var card := UIKit.parchment()
	card.theme = UIKit.theme()
	card.add_theme_stylebox_override("panel", UIKit.piece("parchment", Color.WHITE, [28, 24, 28, 22]))
	card.position = Vector2(24, 72)
	card.custom_minimum_size = Vector2(420, 0)
	layer.add_child(card)
	var v := UIKit.vbox(6)
	card.add_child(v)
	var head := UIKit.label(String(h["title"]), 19, UIKit.PARCHMENT_INK)
	head.add_theme_font_override("font", UIKit.caps_font(1))
	v.add_child(head)
	var t := UIKit.label(String(h["text"]), 16, UIKit.PARCHMENT_INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(364, 0)
	v.add_child(t)
	var row := UIKit.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	var off := UIKit.button("No more hints", func():
		Prefs.set_value("hints", false)
		_close(layer, true), "Switch hints off. The settings panel (F10) switches them on again.")
	off.focus_mode = Control.FOCUS_NONE
	row.add_child(off)
	var ok := UIKit.button("Got it", func(): _close(layer, false))
	ok.focus_mode = Control.FOCUS_NONE
	row.add_child(ok)
	v.add_child(row)
	_card = card
	ScreenFade.fade_in(card)
	Audio.sfx("ui_open")


static func _close(layer: Node, all: bool) -> void:
	if is_instance_valid(layer):
		layer.queue_free()
	if all:
		_queue.clear()
	_next()
