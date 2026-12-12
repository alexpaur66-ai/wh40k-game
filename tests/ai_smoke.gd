extends SceneTree
## Drives the real UI through a game of one person against the computer: the setup
## picker, the computer's turn on the open map, its assault on the person's stronghold
## fought on screen, and the defeat screen; then a game that opens on the computer's
## move. Fails on script errors. With a display it also saves screenshots.
##   Headless (CI):   godot --headless --path . -s res://tests/ai_smoke.gd
##   Screenshots:     xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ai_smoke.gd -- shots=/some/dir

const TestEnv := preload("res://tests/test_env.gd")

var main: Node
var env
var shots_dir := ""
var _shot := 0
var _ok := true
var _only := ""   # "only=retreat" runs just the hidden-map retreat, to check it many times quickly


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5)
	if DisplayServer.get_name() == "headless":
		shots_dir = ""
	# Saves and settings of the test go to an empty folder of its own (tests/test_env.gd).
	env = TestEnv.new("ai_smoke")
	env.watchdog(self, 600)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	main.battle_time_scale = 3.0 if shots_dir != "" else 40.0
	if _only == "retreat":
		await _hidden_map_retreat()
		return _finish()

	# Setup: both sides to the computer blocks the start; one side is fine.
	var pickers: Array = []
	_who_pickers(main, pickers)
	_check(pickers.size() == 2, "each player has a 'played by' picker")
	_check(pickers[0].item_count == 1 + AIPlayer.level_ids().size(), "the picker lists every difficulty level")
	_pick(pickers[0], 1)
	_pick(pickers[1], 2)
	await _frames(2)
	_check(not _has_button("Begin the Crusade"), "a game needs at least one person")
	_pick(pickers[0], 0)
	await _frames(2)
	await _shot_as("setup_computer")
	_check(_press("Begin the Crusade"), "start against the computer")
	await _frames(5)
	_check(_press("Begin turn"), "the first day opens with the usual screen")
	await _frames(5)
	var gs: GameState = main.gs
	_check(gs != null and AIPlayer.is_ai(gs, 1) and not AIPlayer.is_ai(gs, 0), "player 2 is the computer")
	_check(String(gs.player(1)["ai"]) == String(AIPlayer.level_ids()[1]), "at the level that was picked")

	# The computer's first turn: no look-away screen, and the person is back in charge.
	main._end_turn()
	await _until(func(): return gs.current_index() == 0 and not main.busy and int(gs.data["day"]) == 2, 2000)
	await _frames(5)
	_check(int(gs.data["day"]) == 2 and gs.current_index() == 0, "the computer played its turn and ended it")
	_check(main.modal_count == 0 and main.map_view.visible, "no look-away screen against the computer")
	_check(main.map_view.viewer == 0, "the map stays on the person's side")
	var foe: Dictionary = gs.heroes_of(1)[0]
	var built: int = gs.towns_of(1)[0]["buildings"].size()
	_check(built > gs.towns_of(0)[0]["buildings"].size() or foe["pos"] != gs.towns_of(1)[0]["pos"], "the computer built or marched")
	await _shot_as("my_turn_again")

	# Stage the end: the person's hero holds the stronghold nearly alone, a strong enemy
	# stands three hexes away, and the day it may strike has passed.
	var mine: Dictionary = gs.heroes_of(0)[0]
	var home: Dictionary = gs.towns_of(0)[0]
	home["garrison"] = []
	mine["pos"] = home["pos"]
	mine["army"] = [{"unit": mine["army"][0]["unit"], "count": 1}]
	foe["army"] = [{"unit": foe["army"][0]["unit"], "count": 80}]
	gs.data["day"] = 40
	for y in gs.height():
		for x in gs.width():
			gs.player(1)["explored"][Vector2i(x, y)] = true
	var spot = _spot_near(gs, home["pos"], 3)
	_check(spot != null, "a place to stand near the stronghold")
	if spot == null:
		return _finish()
	foe["pos"] = spot
	gs.update_explored(0)
	main._select_hero(mine["id"], true)
	await _frames(3)
	main._end_turn()
	await _until(func(): return _find_label(root, "on the march"), 300)
	_check(_find_label(root, "on the march"), "a banner says whose turn it is")
	await _shot_as("computer_marches")
	# Played battles (decision 0012): a person who is attacked is asked to take command.
	await _until(func(): return _has_button("Quick battle") or _find_label(main, "Round"), 600)
	if _has_button("Quick battle"):
		_check(_press("Quick battle"), "the person leaves the defence to a quick battle")
	await _until(func(): return _find_label(main, "Round"), 600)
	_check(_find_label(main, "Round"), "the computer's attack is fought on screen")
	await _frames(20)
	await _shot_as("computer_attacks")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	_check(_press("Continue  [Space]"), "the battle ends in its summary")
	await _until(func(): return _has_button("Show battle log"), 300)
	await _shot_as("attack_report")
	_check(_find_exact(main, "Defeat") and not _find_exact(main, "Victory!"), "the report is worded for the person who lost")
	_check(_press("Continue"), "the person gets the battle report")
	await _until(func(): return _find_exact(main, "Defeat"), 600)
	_check(_find_exact(main, "Defeat"), "losing the last stronghold to the computer reads Defeat")
	await _shot_as("defeat")
	_check(_press("Main menu"), "back to the main menu")
	await _until(func(): return main.gs == null and not main.busy, 120)
	_check(main.gs == null and not main.busy, "the game is over and the screen is free")

	# A game that opens on the computer's move: the screen is the person's from the start.
	await _frames(5)
	pickers = []
	_who_pickers(main, pickers)
	_check(pickers.size() == 2, "the setup is back")
	if pickers.size() != 2:
		return _finish()
	_pick(pickers[0], 2)
	await _frames(2)
	_check(_press("Begin the Crusade"), "start with the computer as the first player")
	# Its turn began inside that press.
	gs = main.gs
	_check(gs != null and main.busy and AIPlayer.is_ai(gs, 0) and gs.current_index() == 0, "the computer moves first")
	if gs == null:
		return _finish()
	var fort: Dictionary = gs.towns_of(1)[0]
	_check(main.map_view.visible and main.map_view.viewer == 1 and main.top_name.text == String(gs.player(1)["name"]), "on the open map, under the person's own bars")
	_check(gs.player(1)["explored"].has(fort["pos"]) and main.camera.position.distance_to(main.map_view.cell_center(fort["pos"]) + main._field_offset()) < 400.0, "the map shows the person's own stronghold, not a blank")
	_check(_find_label(main.hero_body, "Your heroes") and _has_button(String(gs.heroes_of(1)[0]["name"])) and not _has_button(String(gs.heroes_of(0)[0]["name"])), "and the side panel lists the person's heroes, not the computer's")
	await _shot_as("computer_moves_first")
	await _until(func(): return gs.current_index() == 1 and not main.busy, 2000)
	await _frames(5)
	_check(int(gs.data["day"]) == 1 and _press("Begin turn"), "then the person's first day opens with the usual screen")
	await _frames(5)
	_check(main.map_view.visible and main.modal_count == 0 and main.map_view.viewer == 1, "and the map is theirs to play")
	await _hidden_map_retreat()
	_finish()


## Two people of different teams and a computer (decision 0029): the map stays hidden
## while the computer moves, yet a person it attacks is asked whether to retreat.
func _hidden_map_retreat() -> void:
	if main.gs != null:
		main._on_main_menu()
		await _frames(5)
		_press("Leave")
		_press("Yes")
		await _until(func(): return main.gs == null and not main.busy, 120)
	main._start_new("four_spires", [
		{"name": "Ana", "faction": "sororitas", "seat": 0, "team": 0},
		{"name": "Iron", "faction": "orks", "seat": 2, "team": 2, "ai": "normal"},
		{"name": "Ben", "faction": "chaos", "seat": 1, "team": 1}])
	await _frames(5)
	_check(_press("Begin turn"), "a game of two people and a computer opens")
	await _frames(5)
	var gs: GameState = main.gs
	if gs == null:
		return
	_check(AIPlayer.watcher(gs) == -1, "people of different teams do not share a view")
	var mine: Dictionary = gs.heroes_of(0)[0]
	var foe: Dictionary = gs.heroes_of(1)[0]
	var home: Dictionary = gs.towns_of(0)[0]
	# No mines, lairs or places (the map's places crowd a stronghold's surroundings since
	# decision 0050): the attack is staged on open ground, and nothing else tempts the computer.
	gs.data["objects"] = []
	gs.data["bands"] = []   # nor a roaming band (decision 0049)
	var spot = _spot_near(gs, home["pos"], 5)
	var beside = _spot_near(gs, spot, 1) if spot != null else null
	_check(spot != null and beside != null, "room to stage the attack")
	if spot == null or beside == null:
		return
	# The computer's one clear aim must be this hero (with 120 Gretchin it went for a mine
	# and then a lair's guards about one game in four): an army that wins the fight beyond
	# doubt, no mines or lairs to tempt it, and strongholds held by more than it could storm.
	mine["pos"] = spot
	foe["pos"] = beside
	foe["army"] = [{"unit": GameData.factions["orks"]["units"][2], "count": 40}]
	for t in [home, gs.towns_of(2)[0]]:
		t["garrison"] = [{"unit": GameData.factions[gs.player(t["owner"])["faction"]]["units"][3], "count": 200}]
	gs.data["day"] = 40
	gs.update_explored(0)
	gs.update_explored(1)
	main._end_turn()
	await _until(func(): return _has_button("Retreat") or (gs.current_index() == 2 and not main.busy), 3000)
	_check(_has_button("Retreat") and _has_button("Stand and fight"), "the person attacked behind the hidden map is asked to stand or retreat")
	await _shot_as("hidden_map_retreat")
	_check(_press("Retreat"), "they retreat")
	await _until(func(): return gs.current_index() == 2 and not main.busy, 3000)
	_check(mine["alive"] and mine["pos"] == home["pos"] and mine["army"].is_empty(), "the hero is home without the army")


func _finish() -> void:
	_ok = env.finish() and _ok
	print("AI SMOKE %s" % ("PASSED" if _ok else "FAILED"))
	quit(0 if _ok else 1)


## A free cell in open land, `far` hexes from `from`.
func _spot_near(gs: GameState, from: Vector2i, far: int) -> Variant:
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if Hex.distance(from, c) != far or gs.move_cost(c) < 0:
				continue
			if gs.hero_at(c) != null or gs.town_at(c) != null or gs.object_at(c) != null:
				continue
			var ok := true
			for n in Hex.neighbors(c):
				if gs.move_cost(n) < 0 or gs.object_at(n) != null:
					ok = false
			if ok:
				return c
	return null


func _who_pickers(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is OptionButton and c.item_count > 0 and c.get_item_text(0) == "Human":
			out.append(c)
		_who_pickers(c, out)


func _pick(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		printerr("UI FAIL: " + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame


func _shot_as(name: String) -> void:
	if shots_dir == "":
		return
	await _frames(2)
	_shot += 1
	var img := root.get_texture().get_image()
	img.save_png("%s/%02d_%s.png" % [shots_dir, _shot, name])


func _buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		_buttons(c, out)


func _has_button(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	return all.any(func(b): return b.text.begins_with(prefix))


func _press(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _find_label(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	for c in node.get_children():
		if _find_label(c, text):
			return true
	return false


func _find_exact(node: Node, text: String) -> bool:
	if node is Label and node.text == text and node.is_visible_in_tree():
		return true
	for c in node.get_children():
		if _find_exact(c, text):
			return true
	return false
