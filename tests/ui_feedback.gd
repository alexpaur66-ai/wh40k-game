extends RefCounted
## Part of the UI smoke test for decision 0040: the build number on the title screen and in
## a save's summary, F8 feedback on the title, the map, in a stronghold, on the battlefield,
## over a dialog and over the codex (which takes every key), what a note holds and keeps out
## (the players' own names, the PC's paths), "Send feedback", and the self-test's tour run
## quick to its end. Run by tests/ui_smoke.gd at its end; `t` is that script, which has the
## helpers. The title screen is open.

## An invented player name: a note calls the player by the seat instead.
const PERSON := "Ilsabet Varn"

var t
var main: Node
var fb: Node
## Where the notes of this run go: the run's own folder (tests/test_env.gd).
var dir := "user://test_feedback"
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
	fb = main.get_node("/root/Feedback")
	if t.get("env") != null:
		dir = t.env.path("feedback")
	OS.add_logger(_errors)
	var real_dir := FeedbackFiles.dir
	FeedbackFiles.dir = dir
	FeedbackFiles.open_folders = false
	SelfTest._remove_tree(dir)
	t._check(main.gs == null and main.modal_count == 0 and main.setup_root != null, "the feedback part starts on the title screen")

	_build_number()
	_scrubbing()
	await _f8_on_title()
	await _f8_in_a_game()
	await _send_feedback()
	await _self_test()

	t._check(_errors.count == 0, "no script errors in the feedback part (%d)" % _errors.count)
	OS.remove_logger(_errors)
	SelfTest._remove_tree(dir)
	FeedbackFiles.dir = real_dir
	return true


func _build_number() -> void:
	var label: Label = main.setup_root.find_child("BuildLabel", true, false)
	t._check(label != null and label.text == BuildInfo.label() and label.is_visible_in_tree(), "the title screen shows the build (%s)" % BuildInfo.label())
	if BuildInfo.stamped():
		t._check(BuildInfo.label().begins_with("Build ") and BuildInfo.short().length() >= 7, "a build CI stamped says its date, commit and run")
	else:
		t._check(BuildInfo.label() == "Development build" and BuildInfo.short() == "dev", "the repo's own copy says dev")
	t._check(BuildInfo.stamp().begins_with("Crusade of Embers, "), "the stamp names the game and its build")
	# A save's summary keeps the build that made it.
	var gs := GameState.new_game("ember_reach", [{"faction": "orks"}, {"faction": "chaos"}])
	t._check(SaveSlots.write(gs, "test_build", "A save that says its build") == OK and String(SaveSlots.read_info("test_build").get("build", "")) == BuildInfo.short(), "a save's summary says the build that made it")
	SaveSlots.remove("test_build")


## What a note may not hold, on any PC.
func _scrubbing() -> void:
	var win := FeedbackFiles.scrub("C:\\Users\\Someone\\AppData\\Roaming\\Godot\\app_userdata\\x.log")
	t._check(not win.contains("Someone") and not win.contains("C:\\"), "a Windows home folder is taken out (%s)" % win)
	var unix := FeedbackFiles.scrub("ERROR at /home/someone/games/coe/x.gd and /Users/someone/x")
	t._check(not unix.contains("someone"), "a Linux or Mac home folder is taken out (%s)" % unix)
	t._check(FeedbackFiles.scrub(OS.get_user_data_dir() + "/feedback/a.png") == "user://feedback/a.png", "the game's own folder becomes user://")
	t._check(FeedbackFiles.scrub("res://scripts/ui/main.gd:12 and user://saves") == "res://scripts/ui/main.gd:12 and user://saves", "the game's own paths are kept")
	var aliases := FeedbackFiles.name_aliases({"players": [{"name": PERSON, "ai": ""}, {"name": "Player 2", "ai": ""}, {"name": "Goff Klan", "ai": "hard"}]})
	t._check(aliases.size() == 1 and aliases[0] == [PERSON, "Player 1"], "a person's own name is replaced by the seat, a computer's colours are not")
	# A person may be called by a word the save uses for its keys or ids: the copy keeps its shape.
	var odd := GameState.new_game("ember_reach", [{"name": "version", "faction": "sororitas"}, {"name": "orks", "faction": "orks"}])
	var copy = str_to_var(FeedbackFiles.game_copy(odd))
	t._check(copy is Dictionary and int(copy.get("version", -1)) == GameState.SAVE_VERSION, "a person called \"version\" leaves the save's version key alone")
	t._check(copy is Dictionary and String(copy["players"][1]["faction"]) == "orks" and String(copy["players"][1]["name"]) == "Player 2" and String(copy["players"][0]["name"]) == "Player 1", "a person called \"orks\" is the seat, the faction stays the Orks")
	var odd_path := dir + "_odd.tres"
	var f := FileAccess.open(odd_path, FileAccess.WRITE)
	f.store_string(FeedbackFiles.game_copy(odd))
	f.close()
	t._check(GameState.save_problem(odd_path) == "", "that copy loads (%s)" % GameState.save_problem(odd_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(odd_path))


func _f8_on_title() -> void:
	var before: int = main.modal_count
	await _press_f8()
	t._check(fb.is_open(), "F8 on the title opens the feedback panel")
	t._check(main.modal_count == before + 1, "the screen under the panel takes no input meanwhile")
	await _type("the title glows")
	await _key(KEY_ENTER, 0)
	await t._frames(2)
	t._check(not fb.is_open() and main.modal_count == before, "Enter writes the note and closes the panel")
	var note := _read(fb.last_note, "note.txt")
	t._check(note.begins_with(BuildInfo.stamp()), "the note begins with the build")
	t._check(note.contains("Note: the title glows") and note.contains("screen: title") and note.contains("Kind: Bug"), "the note says what was typed, its kind and the screen")
	t._check(not FileAccess.file_exists(fb.last_note + "/game.tres") and FileAccess.file_exists(fb.last_note + "/log.txt"), "on the title there is no game to copy, the log is kept")
	var send: Button = main.setup_root.find_child("SendFeedback", true, false)
	t._check(send != null and not send.disabled and send.text == "Send feedback (1)", "the title's Send feedback counts the note at once (%s)" % (send.text if send != null else "none"))


func _f8_in_a_game() -> void:
	var setups := [{"name": PERSON, "faction": "orks", "hero_class": "warboss"}, {"name": "Player 2", "faction": "sororitas", "hero_class": "canoness"}]
	main._start_new("ember_reach", setups)
	await t._frames(5)
	t._check(t._press("Begin turn"), "a game for the notes")
	await t._frames(5)

	# On the map: an idea, with a copy of the game.
	await _press_f8()
	t._check(fb.is_open(), "F8 on the map opens the panel")
	t._check(t._press("Idea"), "the kind can be chosen")
	await t._frames(1)
	fb._line.text = "a road to the far spire"
	t._check(t._press("Write it"), "the note is written with its button")
	await t._frames(2)
	var folder: String = fb.last_note
	t._check(folder.ends_with("-idea"), "the note's folder says its kind (%s)" % folder.get_file())
	var note := _read(folder, "note.txt")
	t._check(note.contains("screen: map") and note.contains("Kind: Idea") and note.contains("map: The Ember Reach"), "the note says the map and the screen")
	t._check(note.contains("Player 1: Orks (a person)") and note.contains("day: 1"), "it names the sides by their seats and the day")
	var copy := _read(folder, "game.tres")
	var loaded := GameState.load_from(folder + "/game.tres")
	t._check(loaded != null and String(loaded.data["players"][0]["name"]) == "Player 1" and String(loaded.data.get("feedback_build", "")) == BuildInfo.short(), "the copy of the game loads, the player called by the seat, the build kept")
	t._check(copy != "" and loaded != null and int(loaded.data["day"]) == int(main.gs.data["day"]), "the copy is the game on screen")
	_check_private(folder)

	# In a stronghold.
	main._open_first_town()
	await t._frames(3)
	await _press_f8()
	await _type("a gate")
	await _key(KEY_ENTER, 0)
	await t._frames(2)
	note = _read(fb.last_note, "note.txt")
	t._check(note.contains("screen: stronghold") and note.contains("Note: a gate"), "F8 in a stronghold says so")
	t._check(main.town_window != null and main.modal_count == 1, "the stronghold is still open after the note")
	main._close_town()
	await t._frames(2)

	# Over the codex, which takes every key: what is typed still reaches the panel, and Esc
	# closes only the panel.
	main.open_codex()
	await t._frames(3)
	var codex_modal: int = main.modal_count
	await _press_f8()
	t._check(fb.is_open(), "F8 opens the panel over the codex")
	await _type("abc")
	t._check(fb._line != null and fb._line.text == "abc", "typing over the codex reaches the panel (%s)" % (fb._line.text if fb._line != null else "no panel"))
	var notes_before := FeedbackFiles.unsent().size()
	await _key(KEY_ESCAPE, 0)
	await t._frames(2)
	t._check(not fb.is_open() and main._codex != null and main.modal_count == codex_modal, "Esc closes the panel and leaves the codex open")
	t._check(FeedbackFiles.unsent().size() == notes_before, "a cancelled note writes nothing")
	await _key(KEY_ESCAPE, 0)
	await t._frames(3)
	t._check(main._codex == null and main.modal_count == 0, "the codex closes on the next Esc")

	# Over a dialog.
	main.dialog("A test dialog", "Nothing to read.", ["OK"])
	await t._frames(3)
	await _press_f8()
	fb.write_note("the dialog's words")
	await t._frames(2)
	t._check(_read(fb.last_note, "note.txt").contains("dialog \"A test dialog\""), "a note says which dialog was open")
	t._check(t._press("OK"), "the dialog is still there after the note")
	await t._frames(3)

	# On the battlefield, while the battle AI fights.
	var battle := Balance.skirmish([{"faction": "orks", "hero_class": "warboss"}, {"faction": "chaos", "hero_class": "chaos_lord"}], 1, 3)
	main._play_battle(battle, {"attacker": "ai", "defender": "ai"})
	await t._until(func(): return not main.overlay.find_children("*", "TacticalScene", true, false).is_empty(), 300)
	await t._frames(5)
	await _press_f8()
	fb.write_note("a shot went wide")
	await t._frames(2)
	note = _read(fb.last_note, "note.txt")
	t._check(note.contains("screen: battlefield") and note.contains("battle: field; attacker orks"), "a note on the battlefield says the battle (%s)" % note.get_slice("battle:", 1).get_slice("\n", 0))
	t._check(t._press("Finish now"), "the battle goes on after the note")
	await t._until(func(): return t._has_button("Continue  [Space]"), 3000)
	t._check(t._press("Continue  [Space]"), "the battle ends")
	await t._until(func(): return main.modal_count == 0, 300)
	for f in FeedbackFiles.unsent():
		_check_private(dir + "/" + f)

	# Out of the game, to the title.
	main.gs = null
	main.show_setup()
	await t._frames(3)


func _send_feedback() -> void:
	var waiting := FeedbackFiles.unsent()
	t._check(waiting.size() == 5, "five notes wait to be sent (%d)" % waiting.size())
	t._check(t._has_button("Send feedback (5)"), "the title says how many notes wait")
	t._check(t._press("Send feedback"), "Send feedback")
	await t._frames(3)
	var zips := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.begins_with("crusade-feedback-") and f.ends_with(".zip"))
	t._check(zips.size() == 1, "one zip is packed")
	if zips.size() == 1:
		var z := ZIPReader.new()
		t._check(z.open(dir + "/" + zips[0]) == OK, "the zip opens")
		var inside := z.get_files()
		t._check(inside.has("README.txt") and waiting.all(func(d): return inside.has(d + "/note.txt")), "it holds a readme and every note")
		t._check(String(z.read_file("README.txt").get_string_from_utf8()).begins_with(BuildInfo.stamp()), "its readme begins with the build")
		z.close()
	t._check(FeedbackFiles.unsent().is_empty(), "the packed notes count as sent")
	t._check(t._find_label(main, "Feedback packed") and t._press("OK"), "the title says where the file is")
	await t._frames(3)
	var send: Button = main.setup_root.find_child("SendFeedback", true, false)
	t._check(send != null and send.disabled, "with nothing left to send the entry waits")


func _self_test() -> void:
	t._check(not SelfTest.asked_on_command_line(), "the tests are not a self-test from the command line")
	t._check(t._press("Self-test"), "the title offers the self-test")
	await t._frames(3)
	t._check(t._press("Not now"), "it asks before it starts")
	await t._frames(3)
	t._check(main.modal_count == 0 and SelfTest.current == null, "and starts nothing when not wanted")
	var slots_before: Array = SaveSlots.list().map(func(i): return String(i["id"]))
	var settings_before := FileAccess.get_file_as_string(Prefs.path)
	var kept := [SaveSlots.dir, SaveSlots.legacy_path, Campaign.save_path, Prefs.path, main.battle_time_scale]
	var st: SelfTest = SelfTest.start(main, {"quick": true})
	var limit := Time.get_ticks_msec() + 240000
	while not st.done and Time.get_ticks_msec() < limit:
		await t.process_frame
	t._check(st.done and st.reached_end, "the self-test's tour reaches its end (%s)" % ("; ".join(PackedStringArray(st.notes)) if st.done else "still running"))
	var names := st.screen_names()
	var want: Array = ["title", "new game, first handover", "map, camera gliding", "field battle", "siege", "victory", "campaign chapter card"]
	for f in SelfTest.FACTIONS:
		want.append("stronghold: %s" % GameData.factions[f]["name"])
	for w in want:
		t._check(names.has(w), "the tour measures \"%s\"" % w)
	t._check(st.screens.all(func(s): return (s["frames"] as PackedFloat32Array).size() > 0), "every screen of the tour has its frame times")
	t._check(st.script_errors().is_empty(), "the tour meets no script error")
	for f in ["report.txt", "report.html", "log.txt"]:
		t._check(FileAccess.file_exists(st.out_dir + "/" + f), "the self-test writes %s" % f)
	var report := _read(st.out_dir, "report.txt")
	t._check(report.begins_with(BuildInfo.stamp()) and report.contains("the tour reached its end") and report.contains("95th"), "the report begins with the build and gives the frame times")
	t._check(st.zip_path != "" and FileAccess.file_exists(st.zip_path), "the report is zipped")
	if st.zip_path != "":
		var z := ZIPReader.new()
		t._check(z.open(st.zip_path) == OK and z.get_files().has(st.out_dir.get_file() + "/report.txt"), "the zip holds the report")
		z.close()
	_check_private(st.out_dir)
	await t._frames(3)
	t._check(main.gs == null and main.setup_root != null and is_instance_valid(main.setup_root), "the tour ends on the title screen")
	t._check(t._press("Close"), "the title says the self-test is done")
	await t._frames(3)
	t._check(main.modal_count == 0, "nothing left open after the self-test")
	t._check([SaveSlots.dir, SaveSlots.legacy_path, Campaign.save_path, Prefs.path, main.battle_time_scale] == kept, "the tour puts back where saves and settings go")
	t._check(SaveSlots.list().map(func(i): return String(i["id"])) == slots_before, "the tour leaves the saves as they were")
	t._check(FileAccess.get_file_as_string(Prefs.path) == settings_before, "and the settings")
	t._check(not fb.busy and not DirAccess.dir_exists_absolute(SelfTest.TMP), "and nothing of its own behind")


## No file of a note or report holds the invented player's name, the game's folder on the
## PC or a home folder.
func _check_private(folder: String) -> void:
	var home := OS.get_environment("HOME")
	for f in DirAccess.get_files_at(folder):
		if not (f.ends_with(".txt") or f.ends_with(".tres") or f.ends_with(".html")):
			continue
		var text := FileAccess.get_file_as_string(folder + "/" + f)
		t._check(not text.contains(PERSON), "%s/%s keeps the player's own name out" % [folder.get_file(), f])
		t._check(not text.contains(OS.get_user_data_dir()), "%s/%s keeps the game's folder out" % [folder.get_file(), f])
		if home.count("/") >= 2:
			t._check(not text.contains(home), "%s/%s keeps the home folder out" % [folder.get_file(), f])


func _read(folder: String, file: String) -> String:
	return FileAccess.get_file_as_string(folder + "/" + file)


func _press_f8() -> void:
	await _key(KEY_F8, 0)
	await t._frames(2)


## A key pressed and let go through the Input singleton, as a person would.
func _key(k: int, uni: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k as Key
		e.physical_keycode = k as Key
		e.unicode = uni if down else 0
		e.pressed = down
		Input.parse_input_event(e)
		await t.process_frame


func _type(text: String) -> void:
	for ch in text:
		var k: int = KEY_SPACE if ch == " " else KEY_A + (ch.unicode_at(0) - "a".unicode_at(0))
		await _key(k, ch.unicode_at(0))
