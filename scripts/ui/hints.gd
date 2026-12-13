class_name Hints
extends RefCounted
## Hints for the first games (decision 0032): a short note the first time something new
## happens (data/hints.json). Each player sees each hint once, by the name they play under
## (Prefs); the settings panel switches them off or shows them all again. A hint is a card
## at the top left that does not stop the game; "Got it" puts it away. A window that covers
## the screen (codex, settings, saves, spellbook) hides the card while it is open (`cover`),
## unless the hint is about that window; a hint about a window goes when it closes. A
## person asked something on another side's turn gets the hint under their own name
## (`show_to`); the title screen's hints are seen once on the PC (`show_at_title`). In
## hotseat a card meant for one person goes when another is asked something or begins a
## turn, and every card goes when the game ends.

const LAYER := 115
## A hint that has been on screen this long gives way to a new one.
const REPLACE_AFTER_MS := 4000
## Hints shown before any game begins (the title screen) are kept under this name: each
## is seen once on this PC.
const AT_TITLE := "_title"
## The kinds of map place whose first visit brings the "place" hint.
const PLACE_KINDS := ["shrine", "school", "blessing", "camp", "trade", "watchtower", "font"]
## A card put beside a window ("at": "right_of_window") may lie over this much of the
## window's frame; narrower than MIN_NARROW it goes to the top right instead.
const FRAME_OVERLAP := 30
const MIN_NARROW := 200

static var _texts: Dictionary = {}
static var _queue: Array = []
static var _card: Control = null
static var _owner: Node = null      # the window the hint on screen is about, if any
static var _card_who := ""          # the name the hint on screen was shown under
static var _covers: Array = []      # windows open over the game, newest last
static var _shown_at := 0           # when the card on screen appeared (msec)
static var _exiting: Node = null    # a window leaving the screen now (still "in the tree")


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
	var name := String(gs.player(who)["name"])
	_put_away_others(name)
	_offer(main, id, name, about)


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
	_put_away_others(String(gs.player(me)["name"]))
	for i in gs.data["players"].size():
		if i != me and gs.allied(me, i):
			show(main, "ally")
			break
	if int(gs.data["day"]) >= 2 and Prefs.autosave_on() and not Showcase.is_showcase(gs):   # a showcase is not autosaved (decision 0056)
		show(main, "autosave")


## A played battle opens: the person the battlefield opens for (the attacker when a person
## commands it, else the defender) learns how to retreat, if their side may. In hotseat the
## other person's hint waits for a battle that opens for them, rather than putting away the
## cards of the person at the PC now. `about` is the battlefield: the hint goes with it.
static func battle_opens(main: Node, battle: Dictionary, ctl: Dictionary, about: Node = null) -> void:
	var side := "attacker" if String(ctl.get("attacker", "")) == "human" else "defender"
	if String(ctl.get(side, "")) == "human" and GameState.can_retreat(battle, side):
		show_to(main, "retreat", int(battle[side]["player"]), about)


## The question before a battle (attack, quick battle or withdraw): what kind of fight it
## is. A guarded mine or site is not a lair. `about` is part of the question's window: the
## hint goes when the question is answered.
static func battle_question(main: Node, battle: Dictionary, about: Node = null) -> void:
	if main == null or main.gs == null:
		return
	var id := "field_battle"
	match String(battle.get("context", "")):
		"siege":
			id = "siege"
		"lair":
			id = "lair"
			if battle.get("band", false):
				show(main, "band", about)   # a roaming band (decision 0049)
				return
			var obj = main.gs.object_by_id(int(battle.get("object_id", -1)))
			if obj != null and String(GameData.object_def(obj["type"]).get("kind", "")) != "lair":
				id = "guards"
	show(main, id, about)


## An event of the map: a hero's first visit to a place (a shrine, a scholam, a camp...)
## brings the "place" hint. The events are told to the side whose turn it is: a card left
## for another person goes; the end of the game puts every card away.
static func for_event(main: Node, e: Dictionary) -> void:
	if String(e.get("type", "")) == "game_over":
		clear()
		return
	if main != null and main.gs != null:
		_put_away_others(String(main.gs.current_player()["name"]))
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
	_card_who = ""


## Puts away the card on screen, and drops those waiting, that were meant for someone
## other than `who`: in hotseat the next person at the PC does not read the last one's
## hints (those not yet shown come again at their moment).
static func _put_away_others(who: String) -> void:
	_queue = _queue.filter(func(q): return String(q[4]) == who)
	if _card != null and is_instance_valid(_card) and _card_who != who:
		_close(_card.get_parent(), false)


## A window opens over the game: the hint card hides until it closes.
static func cover(window: Node) -> void:
	if window == null or _covers.has(window):
		return
	_covers.append(window)
	window.tree_exiting.connect(func():
		_covers.erase(window)
		_refresh(), CONNECT_ONE_SHOT)
	_refresh()


## Puts away the card about `window` and drops those waiting for it: the moment they were
## about has passed (a battle's hints once its result shows, play-test F25).
static func put_away(window: Node) -> void:
	_queue = _queue.filter(func(q): return not (bool(q[5]) and is_instance_valid(q[2]) and q[2] == window))
	if _card != null and is_instance_valid(_card) and _owner != null and is_instance_valid(_owner) and _owner == window:
		_close(_card.get_parent(), false)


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
	_card_who = ""
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		var main: Node = q[0]
		if not is_instance_valid(main) or not main.is_inside_tree():
			continue
		if bool(q[5]) and not _still_open(q[2]):
			continue   # its window closed while the hint waited: it comes the next time it opens
		Prefs.mark_hint_seen(String(q[4]), String(q[1]))
		_owner = q[2] if bool(q[5]) else null
		_card_who = String(q[4])
		_build(main, String(q[1]), bool(q[3]))
		_refresh()
		return


## Whether the window a hint is about is still there: not freed, and in the screen unless
## it has not been put in one yet (a part of a question that is still being built).
static func _still_open(about: Variant) -> bool:
	if not is_instance_valid(about) or about == _exiting:
		return false
	var n: Node = about
	return n.is_inside_tree() or n.get_parent() == null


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
	var at := String(h.get("at", "top_left"))
	var width := 420
	if at == "right_of_window":
		width = _room_right_of(_owner)
		if width < MIN_NARROW:
			at = "top_right"
			width = 420
	card.custom_minimum_size = Vector2(width, 0)
	layer.add_child(card)
	_place(card, at, width)
	var v := UIKit.vbox(6)
	card.add_child(v)
	var head := UIKit.label(String(h["title"]), 19, UIKit.PARCHMENT_INK)
	head.add_theme_font_override("font", UIKit.caps_font(1))
	v.add_child(head)
	var t := UIKit.label(String(h["text"]), 16, UIKit.PARCHMENT_INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(width - 56, 0)
	v.add_child(t)
	var row: Container
	if width < 420:
		# A narrow card beside a window: the buttons go one under the other if they must.
		var flow := HFlowContainer.new()
		flow.alignment = FlowContainer.ALIGNMENT_END
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 6)
		row = flow
	else:
		var hb := UIKit.hbox(8)
		hb.alignment = BoxContainer.ALIGNMENT_END
		row = hb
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
		# A hint about a window goes when the window closes (unless put away before), and
		# so do the hints waiting about that window: while it leaves it still counts as in
		# the tree, so `_still_open` is told which window is going.
		# The card is held weakly: put away first ("Got it"), it is gone when the window
		# goes, and a lambda holding it would make Godot log an error into every
		# feedback note's log (play-test of 12 December, F26).
		var going: Node = _owner
		var card_layer: WeakRef = weakref(layer)
		going.tree_exiting.connect(func():
			var l = card_layer.get_ref()
			if l != null and not (l as Node).is_queued_for_deletion():
				_exiting = going
				_close(l, false)
				_exiting = null, CONNECT_ONE_SHOT)
	ScreenFade.fade_in(card)
	Audio.sfx("ui_open")


## How wide a card may be beside a window centred on the 1600x900 screen, in the room
## right of it (over the window's frame, not its pages).
static func _room_right_of(window: Node) -> int:
	if not window is Control:
		return 0
	var c: Control = window
	var w: float = maxf(c.size.x, c.get_combined_minimum_size().x)
	return mini(420, int(1600.0 - 8.0 - (1600.0 + w) * 0.5) + FRAME_OVERLAP)


## Puts the card in a corner of the 1600x900 screen, clear of the top bar and the bottom
## buttons; the bottom ones wait for the card's height. "bottom_middle" stands over the
## middle of the screen, above the battlefield's bottom bar and the hero screen's army row
## (the middle of the battlefield is empty when a battle opens); "right_of_window" beside
## the window the hint is about.
static func _place(card: Control, at: String, width := 420) -> void:
	card.position = Vector2(24, 72)
	if at == "right_of_window":
		card.position.x = 1600 - 8 - width
		return
	if at.ends_with("right"):
		card.position.x = 1600 - 24 - width
	elif at.ends_with("middle"):
		card.position.x = 800.0 - width * 0.5
	if at.begins_with("bottom"):
		var lift := 170 if at.ends_with("middle") else 110
		card.position.y = 900 - lift - 10 - 200
		card.resized.connect(func(): card.position.y = 900 - lift - card.size.y, CONNECT_DEFERRED)


static func _close(layer: Node, all: bool) -> void:
	if is_instance_valid(layer):
		layer.queue_free()
	if all:
		_queue.clear()
	_next()
