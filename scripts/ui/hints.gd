class_name Hints
extends RefCounted
## Hints for the first games (decision 0032): a short note the first time something new
## happens (data/hints.json). Each player sees each hint once, by the name they play under
## (Prefs); the settings panel switches them off or shows them all again. A hint is a card
## at the top left that does not stop the game; "Got it" puts it away. A window that covers
## the screen (codex, settings, saves, spellbook) hides the card while it is open (`cover`),
## unless the hint is about that window; a hint about a window goes when it closes. A
## person asked something on another side's turn gets the hint under their own name
## (`show_to`); the title screen's hints are seen once on the PC (`show_at_title`).

const LAYER := 115
## A hint that has been on screen this long gives way to a new one.
const REPLACE_AFTER_MS := 4000
## Hints shown before any game begins (the title screen) are kept under this name: each
## is seen once on this PC.
const AT_TITLE := "_title"
## The kinds of map place whose first visit brings the "place" hint.
const PLACE_KINDS := ["shrine", "school", "blessing", "camp", "trade", "watchtower", "font"]

static var _texts: Dictionary = {}
static var _queue: Array = []
static var _card: Control = null
static var _owner: Node = null      # the window the hint on screen is about, if any
static var _covers: Array = []      # windows open over the game, newest last
static var _shown_at := 0           # when the card on screen appeared (msec)


static func texts() -> Dictionary:
	if _texts.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints.json"))
		_texts = parsed if parsed is Dictionary else {"_": {}}
	return _texts


## Shows hint `id` to the person whose turn it is, unless they have seen it, hints are off
## or the computer is playing. `about` is the window the hint explains, if it has one.
static func show(main: Node, id: String, about: Node = null) -> void:
	if main == null or main.gs == null:
		return
	show_to(main, id, main.gs.current_index(), about)


## Shows hint `id` to player `who` (an index), unless the computer plays that seat: a person
## asked a question on another side's turn sees it under their own name.
static func show_to(main: Node, id: String, who: int, about: Node = null) -> void:
	if main == null or main.gs == null:
		return
	var gs: GameState = main.gs
	if who < 0 or who >= gs.data["players"].size() or AIPlayer.is_ai(gs, who):
		return
	_offer(main, id, String(gs.player(who)["name"]), about)


## Shows hint `id` before any game has begun, on the title screen: once on this PC. It goes
## with the window it is `about` when that closes.
static func show_at_title(main: Node, id: String, about: Node = null) -> void:
	if main != null:
		_offer(main, id, AT_TITLE, about, true)


## The hints a person's turn may bring once the map is open: an ally on the map, and from
## the second day the autosave.
static func turn_begins(main: Node) -> void:
	if main == null or main.gs == null:
		return
	var gs: GameState = main.gs
	var me := gs.current_index()
	for i in gs.data["players"].size():
		if i != me and gs.allied(me, i):
			show(main, "ally")
			break
	if int(gs.data["day"]) >= 2 and Prefs.autosave_on():
		show(main, "autosave")


## A played battle opens: a person whose side may retreat learns how.
static func battle_opens(main: Node, battle: Dictionary, ctl: Dictionary) -> void:
	for side in ["attacker", "defender"]:
		if String(ctl.get(side, "")) == "human" and GameState.can_retreat(battle, side):
			show_to(main, "retreat", int(battle[side]["player"]))


## An event of the map: a hero's first visit to a place (a shrine, a scholam, a camp...)
## brings the "place" hint.
static func for_event(main: Node, e: Dictionary) -> void:
	if not String(e.get("type", "")) in ["message", "choice"]:
		return
	var title := String(e.get("title", ""))
	for oid in GameData.world.get("objects", {}):
		var od: Dictionary = GameData.world["objects"][oid]
		if String(od.get("name", "")) == title and PLACE_KINDS.has(String(od.get("kind", ""))):
			show(main, "place")
			return


## `beside`: the card goes beside the window it is about, under it in the same screen,
## so that any window opened over that screen later covers the card too.
static func _offer(main: Node, id: String, who: String, about: Node, beside := false) -> void:
	if not Prefs.hints_on() or not texts().has(id):
		return
	if Prefs.hints_seen(who).has(id) or _queue.any(func(q): return q[1] == id):
		return
	# A hint counts as seen once it is on screen (`_next`): one that waits and is dropped
	# comes again.
	var entry := [main, id, about, beside, who, about != null]
	if _card != null and is_instance_valid(_card) and Time.get_ticks_msec() - _shown_at > REPLACE_AFTER_MS:
		# The card on screen has had its time: the new hint, about what is happening now,
		# takes its place. Hints that come together still wait their turn.
		_queue.push_front(entry)
		_close(_card.get_parent(), false)
		return
	_queue.append(entry)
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
		if not is_instance_valid(main) or not main.is_inside_tree():
			continue
		var about: Variant = q[2]
		if bool(q[5]) and not (is_instance_valid(about) and (about as Node).is_inside_tree()):
			continue   # its window closed while the hint waited: it comes the next time it opens
		Prefs.mark_hint_seen(String(q[4]), String(q[1]))
		_owner = about if bool(q[5]) else null
		_build(main, String(q[1]), bool(q[3]))
		_refresh()
		return


static func _build(main: Node, id: String, beside := false) -> void:
	var h: Dictionary = texts()[id]
	var layer: Node
	if beside and _owner != null and _owner.get_parent() != null:
		var holder := Control.new()
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_owner.get_parent().add_child(holder)
		layer = holder
	else:
		var top := CanvasLayer.new()
		top.layer = LAYER
		main.add_child(top)
		layer = top
	var card := UIKit.parchment()
	card.theme = UIKit.theme()
	card.add_theme_stylebox_override("panel", UIKit.piece("parchment", Color.WHITE, [28, 24, 28, 22]))
	card.custom_minimum_size = Vector2(420, 0)
	layer.add_child(card)
	_place(card, String(h.get("at", "top_left")))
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
	_shown_at = Time.get_ticks_msec()
	if _owner != null:
		# A hint about a window goes when the window closes (unless put away before).
		_owner.tree_exiting.connect(func():
			if is_instance_valid(layer) and not layer.is_queued_for_deletion():
				_close(layer, false), CONNECT_ONE_SHOT)
	ScreenFade.fade_in(card)
	Audio.sfx("ui_open")


## Puts the card in a corner of the 1600x900 screen, clear of the top bar and the bottom
## buttons; the bottom corners wait for the card's height.
static func _place(card: Control, at: String) -> void:
	card.position = Vector2(24, 72)
	if at.ends_with("right"):
		card.position.x = 1600 - 24 - 420
	if at.begins_with("bottom"):
		card.position.y = 900 - 120 - 200
		card.resized.connect(func(): card.position.y = 900 - 110 - card.size.y, CONNECT_DEFERRED)


static func _close(layer: Node, all: bool) -> void:
	if is_instance_valid(layer):
		layer.queue_free()
	if all:
		_queue.clear()
	_next()
