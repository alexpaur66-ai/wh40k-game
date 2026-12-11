class_name Hints
extends RefCounted
## Hints for the first games (decision 0031): a short note the first time something new
## happens (data/hints.json). Each player sees each hint once, by the name they play under
## (Prefs); the settings panel switches them off or shows them all again. A hint is a card
## at the top left that does not stop the game; "Got it" puts it away. A window that covers
## the screen (codex, settings, saves, spellbook) hides the card while it is open (`cover`),
## unless the hint is about that window.

const LAYER := 115

static var _texts: Dictionary = {}
static var _queue: Array = []
static var _card: Control = null
static var _owner: Node = null      # the window the hint on screen is about, if any
static var _covers: Array = []      # windows open over the game, newest last


static func texts() -> Dictionary:
	if _texts.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints.json"))
		_texts = parsed if parsed is Dictionary else {"_": {}}
	return _texts


## Shows hint `id` to the person whose turn it is, unless they have seen it, hints are off
## or the computer is playing. `about` is the window the hint explains, if it has one.
static func show(main: Node, id: String, about: Node = null) -> void:
	if not Prefs.hints_on() or main == null or main.gs == null or not texts().has(id):
		return
	var gs: GameState = main.gs
	if AIPlayer.is_ai(gs, gs.current_index()):
		return
	var who := String(gs.current_player()["name"])
	if Prefs.hints_seen(who).has(id) or _queue.any(func(q): return q[1] == id):
		return
	Prefs.mark_hint_seen(who, id)
	_queue.append([main, id, about])
	if _card == null or not is_instance_valid(_card):
		_next()


## Puts away the hint on screen and any waiting.
static func clear() -> void:
	_queue.clear()
	if _card != null and is_instance_valid(_card):
		_card.get_parent().queue_free()
	_card = null
	_owner = null


## A window opens over the game: the hint card hides until it closes.
static func cover(window: Node) -> void:
	if window == null or _covers.has(window):
		return
	_covers.append(window)
	window.tree_exiting.connect(func():
		_covers.erase(window)
		_refresh(), CONNECT_ONE_SHOT)
	_refresh()


## Whether the hint card is on screen now (for the tests).
static func showing() -> bool:
	return _card != null and is_instance_valid(_card) and _card.visible


static func _refresh() -> void:
	_covers = _covers.filter(func(w): return is_instance_valid(w))
	if _card != null and is_instance_valid(_card):
		_card.visible = _covers.is_empty() or (_owner != null and is_instance_valid(_owner) and _covers.back() == _owner)


static func _next() -> void:
	_card = null
	_owner = null
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		var main: Node = q[0]
		if is_instance_valid(main) and main.is_inside_tree():
			var about: Variant = q[2]
			_owner = about if about != null and is_instance_valid(about) else null
			_build(main, String(q[1]))
			_refresh()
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
