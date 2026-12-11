extends RefCounted
## Part of the UI smoke test for decision 0032: the autosave made when a turn begins, the
## quick save, the save and load windows, loading a slot, the settings panel and its keys,
## the codex with every section, the spellbook from the hero screen and the map, a hint,
## and the war record. Run by tests/ui_smoke.gd before the campaign part; `t` is that
## script, which has the helpers. A game is open and it is player 2's turn.

var t
var main: Node
var _errors := ErrorCounter.new()


class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func run(smoke) -> bool:
	t = smoke
	main = t.main
	OS.add_logger(_errors)
	var gs: GameState = main.gs

	# Autosaves: one was made when this turn began.
	var autos: Array = SaveSlots.list().filter(func(i): return bool(i.get("auto", false)))
	t._check(not autos.is_empty() and int(autos[0]["current"]) == gs.current_index(), "the turn that began was autosaved")

	# F5: a quick save into a slot of its own.
	main._quick_save()
	t._check(SaveSlots.problem("quick") == "" and SaveSlots.read_info("quick").get("label", "").begins_with("Quick save"), "F5 quick-saves")

	# The save window: a new named save.
	main._on_save()
	await t._frames(4)
	var sw: Node = main.overlay.find_children("*", "SaveWindow", true, false)[0] if not main.overlay.find_children("*", "SaveWindow", true, false).is_empty() else null
	t._check(sw != null and main.modal_count == 1, "the save window opens")
	await t._shot_as("save_window")
	if sw != null:
		sw._name.text = "Before the great push"
		t._check(t._press("Save as a new game"), "save as a new game")
		await t._frames(4)
	t._check(SaveSlots.list().any(func(i): return i.get("label", "") == "Before the great push"), "the named save is kept")
	t._check(main.modal_count == 0, "the save window closes once saved")

	# The load window lists every save, autosaves among them.
	main._on_load()
	await t._frames(4)
	t._check(t._has_button("Load"), "the load window lists the saves")
	await t._shot_as("load_window")
	t._check(t._press("Close"), "the load window closes")
	await t._frames(3)
	t._check(main.modal_count == 0, "nothing left open after the load window")

	# The settings panel: four pages, and every key.
	main._open_settings()
	await t._frames(4)
	t._check(Audio.settings_open(), "the settings panel opens")
	await t._shot_as("settings_sound")
	for name in ["Screen and pace", "Game", "Keys"]:
		t._check(t._press(name), "the settings page %s" % name)
		await t._frames(3)
		await t._shot_as("settings_" + name.to_lower().replace(" ", "_"))
	t._check(t._find_label(main.get_tree().root, "Spellbook of the chosen hero"), "the key list names the spellbook's key")
	Audio.close_settings()
	await t._frames(3)
	t._check(main.modal_count == 0, "the settings panel closes")

	# The codex: every section has entries and pages.
	main.open_codex()
	await t._frames(5)
	var codex: CodexWindow = main._codex
	t._check(codex != null, "the codex opens")
	if codex != null:
		for i in CodexWindow.SECTIONS.size():
			codex._tabs.select(i)
			await t._frames(3)
			var entries := codex._list.find_children("*", "Button", true, false).size()
			t._check(entries >= 3, "the codex section %s lists entries (%d)" % [CodexWindow.SECTIONS[i][1], entries])
			t._check(codex._page.get_child_count() > 0, "and shows a page")
			await t._shot_as("codex_" + String(CodexWindow.SECTIONS[i][0]))
		# A unit's page and a monster lord's.
		codex.show_section("monsters")
		var pressed := false
		for b in codex._list.find_children("*", "Button", true, false):
			if b.text == "Great Unclean One":
				b.pressed.emit()
				pressed = true
		await t._frames(3)
		t._check(pressed and t._find_label(codex._page, "Great Unclean One"), "a monster lord's page")
		await t._shot_as("codex_boss")
		codex.closed.emit()
		await t._frames(3)
	t._check(main._codex == null and main.modal_count == 0, "the codex closes")

	# The spellbook, from the hero screen (B) and from the map. Player 2's hero fell in the
	# smoke test's battle: revived in their stronghold first.
	var me := gs.current_index()
	if gs.heroes_of(me).is_empty():
		var home: Dictionary = gs.towns_of(me)[0]
		home["hired_today"] = false
		t._check(gs.revive_hero(home, gs.dead_heroes_of(me)[0]) == "", "revive player 2's hero")
		main.refresh_hud()
	var h: Dictionary = gs.heroes_of(me)[0]
	main._select_hero(h["id"], true)
	main._open_hero(h["id"])
	await t._frames(4)
	t._check(t._press("Spellbook"), "the hero screen opens the spellbook")
	await t._frames(4)
	var books: Array = main.overlay.find_children("*", "Spellbook", true, false)
	t._check(books.size() == 1, "the spellbook is open over the hero screen")
	await t._shot_as("spellbook_powers")
	if books.size() == 1:
		var book: Spellbook = books[0]
		t._check(book._tabs.count() >= 3, "the book has a tab for the discipline and each family of skills (%d)" % book._tabs.count())
		var own := GameData.faction_skill(String(gs.player(me)["faction"]))
		var all: Array = book._class_skills()
		t._check(own == "" or all.has(own), "the book shows the faction's own skill")
		t._check(GameData.other_skills(String(h["class_id"])).all(func(sid): return all.has(sid)), "and the shared skills a level-up offers now and then")
		for i in range(1, book._tabs.count()):
			book._tabs.select(i)
			await t._frames(2)
			await t._shot_as("spellbook_tab_%d" % i)
		book.closed.emit()
		await t._frames(3)
	main._close_hero()
	await t._frames(3)
	t._check(main.modal_count == 0, "the spellbook and the hero screen close")
	# A Librarian's book shows powers it has not learned yet, greyed, with what brings them.
	var lib := h.duplicate(true)
	lib["class_id"] = "librarian"
	lib["skills"] = {"psychic_mastery": 1}
	lib["powers"] = ["smite"]
	var why := Spellbook.why_unknown(lib, "null_zone") if GameData.powers.has("null_zone") else Spellbook.why_unknown(lib, Powers.discipline_powers(lib)[-1])
	t._check(why.begins_with("Needs ") and "Psychic Mastery" in why, "an unlearned power says what brings it: %s" % why)
	main.open_spellbook(h["id"])
	await t._frames(4)
	t._check(not main.overlay.find_children("*", "Spellbook", true, false).is_empty(), "B on the map opens the chosen hero's book")
	main.overlay.find_children("*", "Spellbook", true, false)[0].closed.emit()
	await t._frames(3)
	t._check(main.modal_count == 0, "and it closes")

	# A hint, once per player.
	var prefs: GDScript = load("res://scripts/ui/prefs.gd")
	prefs.reset_hints()
	prefs.set_value("hints", true)
	Hints.clear()
	Hints.show(main, "stronghold")
	await t._frames(3)
	t._check(t._has_button("Got it"), "a hint shows")
	await t._shot_as("hint")
	main.open_codex()
	await t._frames(3)
	t._check(not Hints.showing(), "a window opened over the game hides the hint")
	main._codex.closed.emit()
	await t._frames(3)
	t._check(Hints.showing(), "and the hint comes back when it closes")
	t._check(t._press("Got it"), "and is put away")
	await t._frames(3)
	Hints.show(main, "stronghold")
	await t._frames(2)
	t._check(not t._has_button("Got it"), "the same hint is not shown twice")
	# The hints and codex pages for the maps, teams, retreat and places: tests/ui_explain.gd.
	await load("res://tests/ui_explain.gd").new().run(t)

	# The war record of this game.
	main.show_war_record(0)
	await t._frames(5)
	t._check(not main.overlay.find_children("*", "WarRecordWindow", true, false).is_empty(), "the war record opens")
	await t._shot_as("war_record")
	t._check(t._press("Main menu"), "the war record closes")
	await t._frames(3)
	t._check(main.modal_count == 0, "nothing left open after the war record")

	# Loading a slot opens its game at the handover.
	var day := int(gs.data["day"])
	main.load_slot("quick")
	await t._frames(5)
	t._check(main.gs != null and main.gs != gs and int(main.gs.data["day"]) == day, "the quick save loads")
	t._check(t._press("Begin turn"), "and opens at its handover")
	await t._frames(5)
	t._check(main.modal_count == 0 or t._has_button("Continue"), "the loaded game is on screen")
	while t._has_button("Continue") and main.modal_count > 0:
		t._press("Continue")
		await t._frames(3)
	t._check(_errors.count == 0, "no script errors in this part (%d)" % _errors.count)
	OS.remove_logger(_errors)
	return true
