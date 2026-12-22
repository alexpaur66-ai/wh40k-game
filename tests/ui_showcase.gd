extends RefCounted
## What's new and its showcases through the screens (decision 0056): the title's entry, the
## window with a card for every showcase and a button for every variant, and each showcase
## started as a player starts it, up to what it opens (a battle's question, the stronghold, an
## ambush, the map) with its note over the map; a showcase is never autosaved. Run by
## tests/ui_smoke.gd from the title screen; it ends on the title screen.

var t
var main: Node


func run(smoke) -> bool:
	t = smoke
	main = t.main
	if main.gs != null or main.setup_root == null:
		_to_title()
		await t._frames(3)
	t._check(main.gs == null and main.setup_root != null, "the showcase part starts on the title screen")
	await _window()
	await ShowcaseWindow.start(main, "films", 0)   # under a script no film plays: it returns at once
	t._check(main.gs == null and main.setup_root != null and main.modal_count == 0, "a film's showcase leaves the title as it was")
	var autos := _autosaves()
	await _play("black_iron", "hero")
	await _play("liveries", "map")
	t._check(_autosaves() == autos, "a showcase is not autosaved when a turn begins (%d autosaves, %d before)" % [_autosaves(), autos])
	await _play("hosts", "Battle in the field?")
	await _play("powers", "Assault the lair?")
	await _play("lords", "Assault the lair?")
	await _play("triumph", "Storm the stronghold?")
	await _play("stronghold", "town")
	await _play("places", "map")
	await _play("bands", "ambush")
	_to_title()
	await t._frames(3)
	t._check(main.get_node_or_null("ShowcaseNote") == null or main.get_node("ShowcaseNote").is_queued_for_deletion(), "the note goes with the game")
	return main.gs == null and main.setup_root != null


func _window() -> void:
	var entry: Button = main.setup_root.find_child("WhatsNew", true, false)
	t._check(entry != null and not entry.disabled and entry.text.begins_with("What's new"), "the title offers What's new")
	if entry == null:
		return
	entry.pressed.emit()
	await t._frames(3)
	var w: ShowcaseWindow = main.setup_root.find_child("ShowcaseWindow", true, false)
	t._check(w != null, "What's new opens its window")
	if w == null:
		return
	var missing: Array = []
	for e in Showcase.all():
		if w.find_child("Showcase_" + String(e["id"]), true, false) == null:
			missing.append(e["id"])
		for vi in Showcase.variants(e).size():
			if w.find_child("Try_%s_%d" % [e["id"], vi], true, false) == null:
				missing.append("%s[%d]" % [e["id"], vi])
	t._check(missing.is_empty(), "a card for every showcase and a button for every variant (missing %s)" % str(missing))
	t._check(ShowcaseWindow.group_title("2026-12-13").ends_with("13 December)") or ShowcaseWindow.group_title("2026-12-13") == "In the build of 13 December",
		"a group says its build's day (%s)" % ShowcaseWindow.group_title("2026-12-13"))
	# The morning build of 14 December carries a commit CI built at 13:16 the day before.
	var running := BuildInfo.morning_build_of("2026-12-13", "13:16")
	t._check(ShowcaseWindow.group_title("2026-12-14", running) == "New in this build (14 December)" and ShowcaseWindow.group_title("2026-12-13", running) == "In the build of 13 December",
		"the running build's own showcases are the new ones, named by the morning build (%s, %s)" % [ShowcaseWindow.group_title("2026-12-14", running), ShowcaseWindow.group_title("2026-12-13", running)])
	# A variant's button starts its showcase: the window goes and the game comes.
	var b: Button = w.find_child("Try_places_0", true, false)
	b.pressed.emit()
	await _wait_for(func(): return _map_free(), 30)
	t._check(main.gs != null and Showcase.of(main.gs).get("id", "") == "places" and _map_free(), "the button starts the showcase")
	t._check(not is_instance_valid(w) or w.is_queued_for_deletion(), "the window goes when a showcase starts")
	_to_title()
	await t._frames(3)


## Starts showcase `id` (its first variant) and waits for what it opens: "map" (the turn on an
## idle map), "town" (the stronghold), "hero" (the hero's window), "ambush" (a band falling upon
## the hero), or the title of the battle question its hero's march asks.
func _play(id: String, opens: String) -> void:
	ShowcaseWindow.start(main, id, 0)
	# The title is freed at the end of this frame: its buttons ("Continue saved game") must not
	# be pressed for the showcase's own.
	await t._frames(2)
	var gs: GameState = null
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		gs = main.gs
		if gs != null and Showcase.of(gs).get("id", "") == id:
			break
		await t._frames(1)
	t._check(gs != null and Showcase.of(gs).get("id", "") == id, "%s: the showcase's game is up" % id)
	if gs == null:
		return
	match opens:
		"map":
			var until_map := Time.get_ticks_msec() + 45000
			while Time.get_ticks_msec() < until_map and not _map_free():
				if t._has_button("Begin turn"):
					t._press("Begin turn")
				await t._frames(1)
			await t._frames(30)
			t._check(_map_free(), "%s: the turn begins on the map" % id)
		"town":
			await _wait_for(func(): return main.town_window != null and is_instance_valid(main.town_window), 45)
			t._check(main.town_window != null, "%s: the stronghold opens" % id)
			if main.town_window != null:
				main._close_town()
				await t._frames(3)
		"hero":
			await _wait_for(func(): return main.hero_window != null and is_instance_valid(main.hero_window), 45)
			t._check(main.hero_window != null and is_instance_valid(main.hero_window), "%s: the hero's window opens" % id)
			# The window wears the side's livery: its winged title plate is that faction's (decision 0083).
			var faction := String(gs.player(0)["faction"])
			var crown: Texture2D = UIKit.ui_tex("title_crown")
			t._check(UIKit.side() == faction and crown != null and crown.resource_path.contains("/liveries/%s/" % faction),
				"%s: the window wears its side's livery (%s, %s)" % [id, UIKit.side(), crown.resource_path if crown != null else "no plate"])
			if main.hero_window != null and is_instance_valid(main.hero_window):
				main._close_hero()
				await t._frames(3)
		"ambush":
			await _wait_for(func(): return t._has_button("Take command") and _shows("falls upon"), 45)
			t._check(t._has_button("Take command") and _shows("falls upon"), "%s: a band falls upon the hero as the turn begins" % id)
			# The hero escapes to its stronghold (or the officers fight it out), and the turn goes on.
			if not t._press("Retreat"):
				t._press("Quick battle")
			var until_free := Time.get_ticks_msec() + 90000
			while Time.get_ticks_msec() < until_free and not _map_free():
				for word in ["Continue", "OK", "Got it", "Take it"]:
					if _press_exact(word):
						break
				await t._frames(2)
			t._check(_map_free(), "%s: after the ambush the turn goes on (buttons %s, modal %d, busy %s)" % [id, _button_texts(), int(main.modal_count), main.busy])
		_:
			await _wait_for(func(): return t._has_button("Attack!") and _shows(opens), 45)
			t._check(t._has_button("Attack!") and _shows(opens), "%s: the hero marches on its target and is asked %s" % [id, opens])
			t._press("Withdraw")
			await _wait_for(func(): return _map_free(), 15)
			t._check(_map_free(), "%s: withdrawing leaves the map idle" % id)
	var note = main.get_node_or_null("ShowcaseNote")
	t._check(note != null and note is ShowcaseWindow.Note, "%s: its note is pinned over the map" % id)
	if note != null and _map_free():
		await t._frames(2)
		t._check(note.panel.visible and note.body is RichTextLabel and String(note.body.text).contains("1."), "%s: the note shows what to try" % id)
	_to_title()
	await t._frames(3)


## Waits until `cond` holds, `secs` seconds at most (frames run faster with no screen).
func _wait_for(cond: Callable, secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < until and not cond.call():
		await t._frames(1)


## Presses the shown button whose text is `word` (not one that only begins with it), skipping
## what is being freed. True if there was one.
func _press_exact(word: String) -> bool:
	var all: Array = []
	t._buttons(main, all)
	for b in all:
		if b.text == word and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false


func _button_texts() -> Array:
	var all: Array = []
	t._buttons(main, all)
	return all.map(func(b): return b.text)


func _map_free() -> bool:
	return main.gs != null and main.map_view != null and main.map_view.visible and main.hud != null and main.hud.visible \
		and main.modal_count == 0 and not main.busy


## True when a label or text on the screen's windows holds `text`.
func _shows(text: String) -> bool:
	for c in main.overlay.find_children("*", "Control", true, false):
		if (c is Label or c is RichTextLabel) and c.is_visible_in_tree() and String(c.text).contains(text):
			return true
	return false


func _autosaves() -> int:
	return SaveSlots.list().filter(func(i): return bool(i.get("auto", false))).size()


## Back to the title from wherever the part is, as the main menu's Leave does.
func _to_title() -> void:
	main.gs = null
	for c in main.overlay.get_children():
		if c.has_meta("modal"):
			c.queue_free()
		elif c is TacticalScene or c is BattleScene:
			c.abort()
	main.show_setup()
	main.modal_count = 0
	main.busy = false
