extends SceneTree
## Plays whole games through the real UI with random clicks, saves and loads.
## Catches script errors in flows the smoke test does not reach (game over, load mid-game).
## Each game is set up in the new-game window at random (decision 0038): any skirmish map,
## who plays each seat (a person, the computer at any level, on The Four Spires nobody),
## teams, faction, hero, handicaps. On the way it answers the Stand or Retreat question at
## random, sounds the retreat on the battlefield, enters the map's places, saves into
## slots, quick-saves and loads. Saves and settings go to an empty folder of the run's own
## (tests/test_env.gd), so the first-time hints show as they would to a new player.
##   godot --headless --path . -s res://tests/ui_fuzz.gd -- games=3
##   ... -- first=5 games=1      plays game 5 again (each game prints its seed)

const TestEnv := preload("res://tests/test_env.gd")
const PLACES := ["proving_ground", "scholam", "wayside_shrine", "motor_pool", "muster_camp", "trade_post", "auspex_relay", "warp_nexus"]

var main: Node
var env
var rng := RandomNumberGenerator.new()
var _ok := true
## What the games did, printed at the end.
var tally := {}


func _initialize() -> void:
	env = TestEnv.new("ui_fuzz")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _count(key: String, n := 1) -> void:
	tally[key] = int(tally.get(key, 0)) + n


func _run() -> void:
	var games := 3
	var first := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("games="):
			games = int(a.substr(6))
		if a.begins_with("first="):
			first = int(a.substr(6))
	var won := 0
	for g in range(first, first + games):
		rng.seed = 7000 + g
		main.battle_time_scale = 20.0
		await _frames(3)
		var errors_before: int = env.errors.count
		var line := await _random_setup(g)
		print("game %d (seed %d): %s" % [g, 7000 + g, line])
		var steps := 0
		while steps < 6000:
			await _frames(1)
			if main.busy and _battle_scene() == null and not _dialog_open():
				continue  # a hero is marching or a battle is resolving: not a step
			steps += 1
			if env.errors.count > errors_before:
				printerr("  game %d step %d: a script error (seed %d): %s" % [g, steps, 7000 + g, env.errors.first.back()])
				errors_before = env.errors.count
			if steps % 250 == 0 and main.gs != null:
				var hs: Array = []
				for i in main.gs.data["players"].size():
					hs.append(main.gs.heroes_of(i).size())
				print("  step %d: day %d, player %d, heroes %s" % [steps, main.gs.data["day"], main.gs.current_index(), hs])
			if main.gs == null:
				won += 1
				break
			var scene := _battle_scene()
			if scene != null:
				# Watch some battles, skip others, now and then sound the retreat (pressed
				# twice); the summary waits for Continue.
				if _has_button_in(scene, "Retreat") and rng.randf() < 0.05:
					_press_in(scene, "Retreat")
					await _frames(1)
					if _press_in(scene, "Sound retreat"):
						_count("retreats sounded on the battlefield")
					continue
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
				await _town_actions()
				main._close_town()
				continue
			var gs: GameState = main.gs
			# Force the game towards an end: armies march on the enemy after a while.
			var roll := rng.randf()
			if roll < 0.008:
				_count("save windows")
				main._on_save()
			elif roll < 0.014:
				_count("quick saves")
				main._quick_save()
			elif roll < 0.019 and not SaveSlots.list().is_empty():
				_count("load windows")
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
				if main.gs != null and h["alive"] and h["pos"] == target:
					var o = main.gs.object_at(target)
					if o != null and PLACES.has(String(o["type"])):
						_count("entered " + String(o["type"]))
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
	print("==== WHAT THE GAMES DID ====")
	var keys := tally.keys()
	keys.sort()
	for k in keys:
		print("  %s: %d" % [k, tally[k]])
	print("  slots at the end: %d" % SaveSlots.list().size())
	_ok = env.finish() and _ok
	print("UI FUZZ %s (%d of %d games reached victory)" % ["PASSED" if _ok else "FAILED", won, games])
	quit(0 if _ok else 1)


## Sets up game `g` in the new-game window and begins it: the maps in turn, the rest at
## random, and every other game on a map of more than two seats with its last seat left
## to nobody. Returns a line saying what was picked.
func _random_setup(g: int) -> String:
	var setup = _setup_window()
	if setup == null:
		_ok = false
		printerr("UI FUZZ: no new-game window")
		return ""
	var maps: OptionButton = setup.map_pick
	_choose(maps, g % maps.item_count)
	await _frames(2)
	for r in setup.rows:
		var who: OptionButton = r["who"]
		var roll := rng.randf()
		var pick := 0
		if roll < 0.35:
			pick = rng.randi_range(1, AIPlayer.level_ids().size())
		elif roll < 0.65 and who.item_count > 1 + AIPlayer.level_ids().size():
			pick = who.item_count - 1   # Nobody
		_choose(who, pick)
		_choose(r["faction"], rng.randi_range(0, r["faction"].item_count - 1))
		for k in ["class", "subfaction", "income", "army"]:
			_choose(r[k], rng.randi_range(0, r[k].item_count - 1))
		if r["team"].visible:
			_choose(r["team"], rng.randi_range(0, r["team"].item_count - 1))
	if setup.rows.size() > 2 and (g / maps.item_count) % 2 == 0:
		var last: OptionButton = setup.rows[-1]["who"]
		_choose(last, last.item_count - 1)   # Nobody
	await _frames(1)
	if setup.begin.disabled:
		# Somebody must be at the keyboard and two sides must fight: the first seat is a
		# person, everyone else alone.
		_choose(setup.rows[0]["who"], 0)
		_choose(setup.rows[1]["who"], rng.randi_range(0, 1))
		for r in setup.rows:
			if r["team"].visible:
				_choose(r["team"], r["team"].item_count - 1)
		await _frames(1)
	var line := "%s:" % setup.map_id()
	for r in setup.rows:
		line += " [%s, %s, %s, %s, %s]" % [r["who"].get_item_text(r["who"].selected), r["faction"].get_item_text(r["faction"].selected),
			r["team"].get_item_text(r["team"].selected) if r["team"].visible else "alone", r["income"].get_item_text(r["income"].selected), r["army"].get_item_text(r["army"].selected)]
	_count("map " + setup.map_id())
	for r in setup.rows:
		if r["who"].get_item_text(r["who"].selected) == "Nobody":
			_count("seats left to nobody")
	if not _press("Begin the Crusade"):
		_ok = false
		printerr("UI FUZZ: the crusade could not begin: %s (%s)" % [line, setup.begin.tooltip_text])
	return line


func _setup_window() -> Variant:
	if main.setup_root == null:
		return null
	for p in main.setup_root.find_children("*", "PanelContainer", true, false):
		if p.has_meta("setup"):
			return p.get_meta("setup")
	return null


func _choose(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)


func _any_hero_can_move(gs: GameState) -> bool:
	for h in gs.heroes_of(gs.current_index()):
		if h["move_left"] > 0 and not gs.reachable(h).is_empty():
			return true
	return false


func _pick_target(gs: GameState, h: Dictionary) -> Vector2i:
	var pi := gs.current_index()
	var roll := rng.randf()
	if roll < 0.12:
		# One of the map's places (decision 0034).
		var places: Array = gs.data["objects"].filter(func(o): return PLACES.has(String(o["type"])))
		if not places.is_empty():
			var p: Vector2i = places[rng.randi_range(0, places.size() - 1)]["pos"]
			if not gs.find_path(h, p).is_empty():
				return p
	if gs.data["day"] > 12 or roll < 0.4:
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
	# A side with no hero left hires or revives one, so that the war goes on to its end.
	var gs: GameState = main.gs
	if gs != null and gs.heroes_of(gs.current_index()).is_empty() and _press_in(main.town_window, "Heroes"):
		await _frames(1)
		if main.town_window != null and (_press_in(main.town_window, "Revive") or _press_in(main.town_window, "Hire")):
			_count("heroes hired when none was left")
			await _frames(1)
		return
	for i in 6:
		if main.town_window == null:
			return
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
	var b: Button = all[rng.randi_range(0, all.size() - 1)]
	if b.text == "Retreat":
		_count("retreats chosen at the Stand or Retreat question")
	elif b.text.begins_with("Load"):
		_count("slots loaded")
	elif b.text.begins_with("Save"):
		_count("slots saved")
	b.pressed.emit()


func _press(prefix: String) -> bool:
	return _press_in(root, prefix)


func _press_in(node: Node, prefix: String) -> bool:
	var all: Array = []
	_buttons(node, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _has_button_in(node: Node, prefix: String) -> bool:
	var all: Array = []
	_buttons(node, all)
	return all.any(func(b): return b.text.begins_with(prefix))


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
