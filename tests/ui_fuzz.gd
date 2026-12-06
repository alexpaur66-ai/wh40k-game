extends SceneTree
## Plays whole hotseat games through the real UI with random clicks, saves and loads.
## Catches script errors in flows the smoke test does not reach (game over, load mid-game).
##   godot --headless --path . -s res://tests/ui_fuzz.gd -- games=3

var main: Node
var rng := RandomNumberGenerator.new()
var _ok := true
var _errors := ErrorCounter.new()


## Counts script errors so the run fails on them (Godot only prints them).
class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func _initialize() -> void:
	OS.add_logger(_errors)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	var games := 3
	var first := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("games="):
			games = int(a.substr(6))
		if a.begins_with("first="):
			first = int(a.substr(6))
	var save_path: String = main.SAVE_PATH
	var won := 0
	for g in range(first, first + games):
		rng.seed = 7000 + g
		main.battle_time_scale = 20.0
		await _frames(3)
		_press("Begin the Crusade")
		var steps := 0
		while steps < 6000:
			await _frames(1)
			if main.busy and _battle_scene() == null and not _dialog_open():
				continue  # a hero is marching or a battle is resolving: not a step
			steps += 1
			if steps % 250 == 0 and main.gs != null:
				print("  step %d: day %d, player %d, heroes %s" % [steps, main.gs.data["day"], main.gs.current_index(), [main.gs.heroes_of(0).size(), main.gs.heroes_of(1).size()]])
			if main.gs == null:
				won += 1
				break
			var scene := _battle_scene()
			if scene != null:
				# Watch some battles, skip others; the summary waits for Continue.
				var sb: Array = []
				_buttons(scene, sb)
				if not sb.is_empty() and rng.randf() < 0.05:
					sb[rng.randi_range(0, sb.size() - 1)].pressed.emit()
				continue
			if _dialog_open():
				_press_dialog_option()
				continue
			if main.busy:
				continue
			if main.town_window != null:
				_town_actions()
				main._close_town()
				continue
			var gs: GameState = main.gs
			# Force the game towards an end: armies march on the enemy after a while.
			var roll := rng.randf()
			if roll < 0.01:
				main._on_save()
			elif roll < 0.015 and FileAccess.file_exists(save_path):
				main._on_load()
			elif roll < 0.06:
				main._open_first_town()
			elif roll < 0.10:
				main._next_hero()
			else:
				var h = gs.hero_by_id(main.map_view.selected_hero_id)
				if h == null or not h["alive"] or h["move_left"] <= 0 or rng.randf() < 0.08:
					if not _any_hero_can_move(gs):
						main._end_turn()
					else:
						main._next_hero()
					continue
				var target := _pick_target(gs, h)
				if target == GameState.NOWHERE:
					h["move_left"] = 0
					continue
				main._on_hex_clicked(target)
				await _frames(1)
				if not _dialog_open():
					main._on_hex_clicked(target)
					await _until(func(): return not main.busy, 600)
				if h["alive"] and main.gs != null and h["move_left"] > 0 and not main.busy:
					# Stuck next to something it cannot reach: stop trying this turn.
					if rng.randf() < 0.3:
						h["move_left"] = 0
		print("game %d: %s after %d steps" % [g, "finished" if main.gs == null else "unfinished", steps])
		if main.gs != null:
			# Leave the unfinished game the way a player would: let any battle and its
			# dialogs end first, so nothing from this game leaks into the next.
			for _i in 3000:
				var sc := _battle_scene()
				if sc != null:
					var sb: Array = []
					_buttons(sc, sb)
					# On the battlefield the way out is Automate, Finish now, Continue.
					var out: Array = sb.filter(func(b): return b.text.begins_with("Continue") or b.text.begins_with("Finish now") or b.text.begins_with("Automate"))
					if not out.is_empty():
						out[-1].pressed.emit()
					elif not sb.is_empty():
						sb[-1].pressed.emit()
				elif _dialog_open():
					_press_dialog_option()
				elif not main.busy:
					break
				await _frames(1)
			main.gs = null
			main.show_setup()
			await _frames(3)
	if _errors.count > 0:
		_ok = false
		printerr("UI FUZZ: %d script errors" % _errors.count)
	print("UI FUZZ %s (%d of %d games reached victory)" % ["PASSED" if _ok else "FAILED", won, games])
	quit(0 if _ok else 1)


func _any_hero_can_move(gs: GameState) -> bool:
	for h in gs.heroes_of(gs.current_index()):
		if h["move_left"] > 0 and not gs.reachable(h).is_empty():
			return true
	return false


func _pick_target(gs: GameState, h: Dictionary) -> Vector2i:
	var pi := gs.current_index()
	if gs.data["day"] > 12 or rng.randf() < 0.3:
		var targets: Array = []
		for t in gs.data["towns"]:
			if t["owner"] != pi:
				targets.append(t["pos"])
		for o in gs.data["objects"]:
			if not o["cleared"] and (o["owner"] != pi):
				targets.append(o["pos"])
		for e in gs.data["heroes"]:
			if e["alive"] and e["owner"] != pi:
				targets.append(e["pos"])
		if not targets.is_empty():
			var t: Vector2i = targets[rng.randi_range(0, targets.size() - 1)]
			if not gs.find_path(h, t).is_empty():
				return t
	var reach := gs.reachable(h)
	if reach.is_empty():
		return GameState.NOWHERE
	return reach.keys()[rng.randi_range(0, reach.size() - 1)]


func _town_actions() -> void:
	for i in 6:
		var all: Array = []
		_buttons(main.town_window, all)
		all = all.filter(func(b): return not b.text.begins_with("Close"))
		if all.is_empty():
			return
		all[rng.randi_range(0, all.size() - 1)].pressed.emit()
		if main.town_window == null:
			return


func _battle_scene() -> Node:
	for c in main.overlay.get_children():
		var sc: Script = c.get_script()
		if sc != null and sc.get_global_name() in ["BattleScene", "TacticalScene"] and not c.is_queued_for_deletion():
			return c
	return null


func _dialog_open() -> bool:
	var overlay: Node = main.overlay
	for c in overlay.get_children():
		if c.has_meta("modal") and not c.is_queued_for_deletion() and main.town_window == null:
			return true
	return main.town_window != null and overlay.get_child_count() > 1


func _press_dialog_option() -> void:
	var overlay: Node = main.overlay
	var top: Node = overlay.get_child(overlay.get_child_count() - 1)
	var all: Array = []
	_buttons(top, all)
	if all.is_empty():
		return
	all[rng.randi_range(0, all.size() - 1)].pressed.emit()


func _press(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		_buttons(c, out)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame
