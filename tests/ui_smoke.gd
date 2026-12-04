extends SceneTree
## Drives the real UI through a short game: setup, handover, town, movement, battle,
## level-up, end turn. Fails on script errors. With a display it also saves screenshots.
##   Headless (CI):   godot --headless --path . -s res://tests/ui_smoke.gd
##   Screenshots:     xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ui_smoke.gd -- shots=/some/dir

var main: Node
var shots_dir := ""
var _shot := 0
var _ok := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots_dir = a.substr(6)
	if DisplayServer.get_name() == "headless":
		shots_dir = ""
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	await _shot_as("setup")
	# Skirmish: a staged battle straight from the title screen, then back.
	main.battle_time_scale = 3.0 if shots_dir != "" else 40.0
	_check(_press("Skirmish"), "skirmish button")
	await _frames(3)
	await _shot_as("skirmish_menu")
	_check(_press("Warzone"), "skirmish stage")
	await _until(func(): return _find_label(main, "Round"), 300)
	await _frames(20)
	await _shot_as("skirmish_battle")
	# The battlefield waits for the player's orders (tests/ui_tactical.gd plays it by
	# hand); here the officers finish it.
	_check(_press("Automate"), "skirmish opens the battlefield")
	await _frames(2)
	_check(_press("Finish now"), "an automated battle can be finished at once")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	await _frames(10)
	await _shot_as("skirmish_summary")
	_check(_press("Continue  [Space]"), "skirmish summary in the scene")
	await _until(func(): return _has_button("Fight again"), 300)
	await _shot_as("skirmish_report")
	_check(_press("Back to menu"), "skirmish result shown")
	await _frames(5)
	_check(main.gs == null and main.modal_count == 0, "skirmish closes cleanly")
	_check(_press("Begin the Crusade"), "start button")
	await _frames(5)
	await _shot_as("handover")
	_check(_press("Begin turn"), "begin turn button")
	await _frames(5)
	await _shot_as("map")

	var gs: GameState = main.gs
	_check(gs != null, "game created")
	main._open_first_town()
	await _frames(5)
	await _shot_as("town")
	_check(_press("Build Barracks"), "build barracks")
	await _frames(3)
	_check(_press("Recruit"), "recruit")
	await _frames(3)
	await _shot_as("town_after_recruit")
	main._close_town()
	await _frames(3)

	# Walk the hero somewhere open.
	var h: Dictionary = gs.heroes_of(0)[0]
	main._select_hero(h["id"], true)
	var target := Vector2i(-1, -1)
	var reach: Dictionary = gs.reachable(h)
	for c in reach:
		if not gs._is_stop(c) and reach[c] >= 8:
			target = c
			break
	main._on_hex_clicked(target)
	await _frames(3)
	await _shot_as("path_preview")
	main._on_hex_clicked(target)
	await _until(func(): return not main.busy, 300)
	_check(h["pos"] == target, "hero walked to target")

	# Stage a battle next to a weak enemy so the report and level-up dialogs show.
	var enemy: Dictionary = gs.heroes_of(1)[0]
	# The fight marker on a planned path must not give away a hero the player cannot see.
	main.map_view.path_preview = [enemy["pos"]]
	_check(not gs.battle_preview(h, enemy["pos"]).is_empty() and not gs.visible_cells(0).has(enemy["pos"]), "the enemy hero starts out of sight")
	_check(not main.map_view.path_ends_in_fight(), "path marker hides a hero out of sight")
	main.map_view.path_preview = []
	var spot: Vector2i = h["pos"]
	var next_to: Array = Hex.neighbors(spot).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))
	enemy["pos"] = next_to[0]
	enemy["army"] = [{"unit": "gretchin", "count": 3}]
	h["army"] = [{"unit": "terminators", "count": 10}]
	h["xp"] = 900
	h["move_left"] = 10
	main.map_view.reach = gs.reachable(h)
	main.map_view.invalidate()
	main.map_view.path_preview = [enemy["pos"]]
	_check(main.map_view.path_ends_in_fight(), "path marker shows a fight with a hero in sight")
	main.map_view.path_preview = []
	main.battle_time_scale = 3.0 if shots_dir != "" else 40.0
	main._move_selected([enemy["pos"]])
	await _frames(5)
	await _shot_as("battle_preview")
	_check(_has_button("Attack!"), "attack-or-withdraw preview shown")
	_check(_press("Quick battle"), "a quick battle is offered beside the played one")
	await _until(func(): return _find_label(main, "Round"), 300)
	await _frames(20)
	await _shot_as("battle_scene")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	await _frames(10)
	await _shot_as("battle_summary")
	_check(_press("Continue  [Space]"), "casualty summary in the battle scene")
	await _until(func(): return _has_button("Show battle log"), 300)
	await _shot_as("battle_report")
	_check(_press("Show battle log"), "battle report shown")
	await _frames(3)
	await _shot_as("battle_log")
	_press("Close")
	await _frames(3)
	_check(_press("Continue"), "hero slain message")
	await _frames(3)
	await _shot_as("level_up")
	_check(_press_first_dialog_option(), "level-up choice")
	await _until(func(): return not main.busy, 300)
	_check(not enemy["alive"], "enemy hero defeated")
	_check(h["level"] == 2, "hero reached level 2")
	await _shot_as("after_battle")

	h["skills"] = {"close_combat": 2, "fortitude": 2}
	main.refresh_hud()
	await _frames(3)
	_check(_find_label(main, "Chapter Champion"), "hero panel shows the advanced title")
	await _shot_as("hero_title")

	main._end_turn()
	await _frames(5)
	_check(_press("Begin turn"), "second player's handover")
	await _frames(5)
	_check(gs.current_index() == 1, "player 2's turn")
	await _shot_as("player2_news")
	_check(_find_label(main, "While you were away"), "player 2 is told their hero fell")
	_check(_press("Watch the battle"), "player 2 can watch the battle they lost")
	await _until(func(): return _find_label(main, "Round"), 300)
	await _frames(10)
	await _shot_as("player2_replay")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	await _shot_as("player2_replay_summary")
	_check(_press("Continue  [Space]"), "replay ends in its summary")
	await _frames(5)
	_check(main.modal_count == 0, "no dialog left after the replay")
	await _shot_as("player2")

	print("UI SMOKE %s" % ("PASSED" if _ok else "FAILED"))
	quit(0 if _ok else 1)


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


## Presses the first option of the newest dialog.
func _press_first_dialog_option() -> bool:
	var overlay: Node = main.overlay
	if overlay.get_child_count() == 0:
		return false
	var all: Array = []
	_buttons(overlay.get_child(overlay.get_child_count() - 1), all)
	if all.is_empty():
		return false
	all[0].pressed.emit()
	return true


func _find_label(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	for c in node.get_children():
		if _find_label(c, text):
			return true
	return false
