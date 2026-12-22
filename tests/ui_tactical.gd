extends SceneTree
## Plays battles on the hex battlefield through the real battle screen: one staged
## fight with a person's orders (given the way the mouse gives them), Automate and
## Finish now, a two-player fight, a siege, a replay, and the great scenes (a great power,
## a hero's fall, a monster lord's entrance). Fails on script errors.
##   Headless (CI):   godot --headless --path . -s res://tests/ui_tactical.gd
##   Screenshots:     xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ui_tactical.gd -- shots=/some/dir
##   One game's dice: ... -s res://tests/ui_tactical.gd -- seed=1200       (the game started through the title, with that seed)
##   One part alone:  ... -s res://tests/ui_tactical.gd -- only=looks      (tests/ui_battle_looks.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=reach      (tests/ui_reach.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=ground     (tests/ui_ground.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=overwatch  (tests/ui_overwatch.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=tend       (tests/ui_tend.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=rites      (tests/ui_rites.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=teleport   (tests/ui_teleport.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=specialists (tests/ui_specialists.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=pacts      (tests/ui_pacts.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=waaagh     (tests/ui_waaagh.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=oath       (tests/ui_oath.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=miracles   (tests/ui_miracles.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=rod        (tests/ui_rod.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=ladz       (tests/ui_ladz.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=squads     (tests/ui_squads.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=runts      (tests/ui_runts.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=sisters    (tests/ui_sisters.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=walkers    (tests/ui_walkers.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=groundwork (tests/ui_groundwork.gd)
##                    ... -s res://tests/ui_tactical.gd -- only=hallowed   (tests/ui_hallowed.gd)

## Loaded at run time: the scene uses the Audio autoload, which does not exist yet
## when a -s script is compiled.
const SCENE := "res://scripts/ui/tactical_scene.gd"

const TestEnv := preload("res://tests/test_env.gd")

var main: Node
var env
var shots_dir := ""
var only := ""                    # "-- only=looks" runs the battle looks' part alone, "only=reach" the weapons' reach
var game_seed := 0                # "-- seed=N" gives the game started through the title that seed (a failure names its game's)
var _shot := 0
var _ok := true


func _initialize() -> void:
	# Saves and settings of the test go to an empty folder of its own, and a script error
	# fails the run (tests/test_env.gd).
	env = TestEnv.new("ui_tactical")
	env.watchdog(self, 600)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots_dir = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5)
		elif a.begins_with("seed="):
			game_seed = int(a.substr(5))
	if DisplayServer.get_name() == "headless":
		shots_dir = ""
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	if only == "looks":
		await _looks()
		_finish()
		return
	if only == "reach":
		await _reach()
		_finish()
		return
	if only == "ground":
		await _ground()
		_finish()
		return
	if only == "overwatch":
		await _overwatch()
		_finish()
		return
	if only == "tend":
		await _tend()
		_finish()
		return
	if only == "rites":
		await _rites()
		_finish()
		return
	if only == "rod":
		await _rod()
		_finish()
		return
	if only == "ladz":
		await _ladz()
		_finish()
		return
	if only == "squads":
		await _squads()
		_finish()
		return
	if only == "runts":
		await _runts()
		_finish()
		return
	if only == "sisters":
		await _sisters()
		_finish()
		return
	if only == "walkers":
		await _walkers()
		_finish()
		return
	if only == "groundwork":
		await _groundwork()
		_finish()
		return
	if only == "hallowed":
		await _hallowed()
		_finish()
		return
	if only == "teleport":
		await _teleport()
		_finish()
		return
	if only == "specialists":
		await _specialists()
		_finish()
		return
	if only == "pacts":
		await _pacts()
		_finish()
		return
	if only == "waaagh":
		await _waaagh()
		_finish()
		return
	if only == "oath":
		await _oath()
		_finish()
		return
	if only == "miracles":
		await _miracles()
		_finish()
		return
	var speed := 3.0 if shots_dir != "" else 40.0
	var sides := [
		{"name": "Space Marines", "faction": "space_marines", "hero_class": "librarian", "subfaction": "ultramarines"},
		{"name": "Orks", "faction": "orks", "hero_class": "warboss", "subfaction": "goffs"},
	]

	# 1. A person commands the attacker against the battle AI.
	var battle := Balance.skirmish(sides, 1, 11)
	var scene: Node = _open(battle, {"attacker": "human", "defender": "ai"}, "attacker", speed)
	var playing := _start(scene)
	await _until(func(): return scene._awaiting, 2000)
	_check(scene._awaiting, "the first unit waits for an order")
	_check(scene._toks.size() == scene.tb.units.size(), "every stack and hero stands on the field")
	_check_figures(scene)
	await _shot_as("tactical_start")
	# Hover an enemy: the plan and its forecast show.
	var u: Dictionary = scene.tb.active()
	var foe: Dictionary = scene.tb.living("defender")[0]
	scene._mouse = scene._cell_pos(foe["cell"])
	scene._set_hover(foe["cell"])
	await _frames(3)
	_check(String(scene._plan.get("kind", "")) in ["shoot", "attack", "cast"], "hovering an enemy plans a shot, a charge or the hero's power")
	await _shot_as("tactical_aim")
	# Play some turns by "clicking" what the battle AI would pick.
	var orders := 0
	var shot_move := false
	var shot_melee := false
	var shot_cast := false
	var shot_menu := false
	var casts := 0
	var tried_blessing := false
	while not scene.tb.over and orders < 14:
		await _until(func(): return scene._awaiting or scene.tb.over, 4000)
		if scene.tb.over:
			break
		u = scene.tb.active()
		if u["is_hero"] and not tried_blessing and scene.tb.abilities(u).any(func(ab): return ab["id"] == "might_of_heroes" and ab["why"] == ""):
			# A blessing is aimed at one of the hero's own units, and can be put away.
			tried_blessing = true
			_check(_press("Powers"), "the Powers button")
			await _frames(2)
			_check(_press("Might of Heroes  ·"), "a blessing is picked from the list")
			await _frames(2)
			var friend: Dictionary = scene.tb.living("attacker").filter(func(x): return not x["is_hero"])[0]
			scene._mouse = scene._cell_pos(friend["cell"])
			scene._set_hover(friend["cell"])
			await _frames(2)
			_check(String(scene._plan.get("kind", "")) == "cast" and int(scene._plan.get("target", -1)) == int(friend["uid"]), "a blessing is aimed at one of the hero's own units")
			await _shot_as("tactical_blessing")
			var enemy: Dictionary = scene.tb.living("defender")[0]
			scene._mouse = scene._cell_pos(enemy["cell"])
			scene._set_hover(enemy["cell"])
			await _frames(2)
			_check(scene._plan.has("why"), "and not at the enemy")
			scene._on_cast()
			await _frames(2)
			_check(scene._casting == "" and scene._awaiting, "C again puts the power away and the turn goes on")
		var a: Dictionary = BattleAI.choose(scene.tb, u)
		if orders == 1:
			a = {"type": "wait"} if not u["waited"] else {"type": "defend"}
		elif orders == 2:
			a = {"type": "defend"}
		match String(a["type"]):
			"move":
				scene._mouse = scene._cell_pos(a["to"])
				scene._set_hover(a["to"])
				if not shot_move:
					shot_move = true
					await _frames(2)
					await _shot_as("tactical_move_plan")
				scene.click_cell(a["to"])
			"shoot":
				scene.click_cell(scene.tb.unit(int(a["target"]))["cell"])
			"attack":
				var tc: Vector2i = scene.tb.unit(int(a["target"]))["cell"]
				scene._mouse = scene._cell_pos(a["from"])
				scene._hover = Vector2i(-1, -1)
				scene._set_hover(tc)
				if not shot_melee:
					shot_melee = true
					await _frames(2)
					await _shot_as("tactical_charge_plan")
				scene.click_cell(tc)
			"cast":
				# The Powers button opens the list; a power aimed at one unit then waits
				# for a click on its target, any other is cast at once.
				var ab: Dictionary = scene.tb._ability(u, String(a["power"]))
				_check(_press("Powers"), "the hero's Powers button")
				await _frames(2)
				_check(scene._power_menu != null, "which lists the hero's powers")
				if not shot_menu:
					shot_menu = true
					await _shot_as("tactical_powers_list")
				_check(_press(String(ab["name"]) + "  ·"), "%s is on the list and can be cast" % ab["name"])
				await _frames(2)
				_check(scene._power_menu == null, "picking a power closes the list")
				if a.has("target"):
					_check(scene._casting == String(a["power"]), "an aimed power waits for its target")
					var pc: Vector2i = scene.tb.unit(int(a["target"]))["cell"]
					scene._mouse = scene._cell_pos(pc)
					scene._set_hover(pc)
					await _frames(2)
					_check(String(scene._plan.get("kind", "")) == "cast", "hovering a target shows what the power will do")
					if not shot_cast:
						shot_cast = true
						await _shot_as("tactical_power")
					scene.click_cell(pc)
				casts += 1
			"wait":
				_check(_press("Wait"), "wait button")
			"oath":
				# The Space Marines' oath keeps the stack's turn: sworn as a person swears it,
				# it is no order of the stack's own.
				_check(_press("Oath"), "the Oath button")
				await _frames(2)
				scene.click_cell(scene.tb.unit(int(a["target"]))["cell"])
				await _frames(2)
				_check(scene.tb.oath_sworn("attacker"), "a click on an enemy swears the oath")
				if not scene.tb.oath_sworn("attacker"):
					break
				continue
			_:
				_check(_press("Defend"), "defend button")
		orders += 1
		await _frames(2)
		if orders == 8:
			await _frames(8)
			await _shot_as("tactical_fight")
	_check(orders >= 5, "a person's orders were carried out (%d)" % orders)
	_check(casts >= 1, "among them a hero's power, cast from the list")
	_check(tried_blessing, "and a blessing was aimed at a friend")
	# Hand the rest to the officers, then end it at once.
	if not scene.tb.over:
		await _until(func(): return scene._awaiting or scene.tb.over, 4000)
		_check(_press("Automate"), "automate button")
		await _frames(1)
		_check(_has_button("Take over"), "automate can be taken back")
		_check(_has_button("Finish now"), "finish now is offered once nobody gives orders")
		if shots_dir != "":
			await _frames(30)
			await _shot_as("tactical_automated")
		_press("Finish now")
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	await _frames(10)
	await _shot_as("tactical_outcome")
	_check(_press("Continue  [Space]"), "the battle ends with Continue")
	await _until(func(): return playing[0], 600)
	_check(playing[0], "the battle screen closes")
	_check(scene.result.has("winner") and scene.result.get("tactical", false), "the played battle returns a result")
	_check_result(battle, scene.result)
	var first_result: Dictionary = scene.result
	scene.queue_free()
	await _frames(3)

	# 2. The same battle watched again from its events (the defender's replay).
	var again: Node = load(SCENE).new()
	main.overlay.add_child(again)
	again.setup_replay(battle, first_result, "defender")
	again.time_scale = speed * 3.0
	var watching := _start(again)
	await _frames(40)
	await _shot_as("tactical_replay")
	_check(_press("Skip"), "replay can be skipped")
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	_check(_press("Continue  [Space]"), "the replay ends with Continue")
	await _until(func(): return watching[0], 600)
	for side in ["attacker", "defender"]:
		for i in first_result[side]["stacks"].size():
			var tok = again._tok(side, i)
			_check(tok != null and tok.count == int(first_result[side]["stacks"][i]["count"]), "replay ends at the result's counts (%s %d)" % [side, i])
	again.queue_free()
	await _frames(3)

	# 3. Two people at one PC: both sides wait for orders; Automate ends it.
	battle = Balance.skirmish([sides[1], {"name": "Adepta Sororitas", "faction": "sororitas", "hero_class": "canoness", "subfaction": GameData.subfaction_ids("sororitas")[0]}], 2, 5)
	scene = _open(battle, {"attacker": "human", "defender": "human"}, "attacker", speed)
	playing = _start(scene)
	var seen := {}
	for i in 12:
		await _until(func(): return scene._awaiting or scene.tb.over, 4000)
		if scene.tb.over:
			break
		seen[scene.tb.active()["side"]] = true
		scene._pick(BattleAI.choose(scene.tb, scene.tb.active()))
		await _frames(2)
	_check(seen.size() == 2, "both players get to give orders")
	await _frames(10)
	await _shot_as("tactical_two_players")
	for i in 4:
		await _until(func(): return scene._awaiting or scene.tb.over, 4000)
		if scene.tb.over or not _has_button("Automate"):
			break
		_press("Automate")
		await _frames(3)
	_check(scene._auto["attacker"] and scene._auto["defender"], "each player hands over their own side")
	_check(_press("Finish now"), "finish now once both have")
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	await _shot_as("tactical_two_players_outcome")
	_check(_press("Continue  [Space]"), "two-player battle ends")
	await _until(func(): return playing[0], 600)
	_check(playing[0], "the battle screen closes")
	_check_result(battle, scene.result)
	scene.queue_free()
	await _frames(3)

	# 4. A siege: the wall stands in front of the defenders.
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "chaos"}], 77)
	var hero: Dictionary = gs.heroes_of(0)[0]
	hero["army"] = [{"unit": "tactical_marines", "count": 12}, {"unit": "assault_intercessors", "count": 10}, {"unit": "scouts", "count": 20}]
	var town: Dictionary = gs.towns_of(1)[0]
	town["garrison"] = [{"unit": "cultists", "count": 40}, {"unit": "chaos_marines", "count": 8}, {"unit": "raptors", "count": 12}]
	battle = gs._siege_battle(hero, town)
	scene = _open(battle, {"attacker": "human", "defender": "ai"}, "attacker", speed)
	playing = _start(scene)
	await _until(func(): return scene._awaiting or scene.tb.over, 4000)
	var walls := 0
	for c in scene._obstacles:
		if scene._obstacles[c] == "wall":
			walls += 1
	_check(walls >= 3, "a siege has a wall")
	await _shot_as("tactical_siege")
	_press("Automate")
	await _frames(60)
	await _shot_as("tactical_siege_fight")
	_press("Finish now")
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	_check(_press("Continue  [Space]"), "siege ends")
	await _until(func(): return playing[0], 600)
	_check(playing[0], "the battle screen closes")
	_check_result(battle, scene.result)
	scene.queue_free()
	await _frames(3)

	# 4b. Effects and battle models (decision 0018). Every effect the battlefield and the map
	# ask for is baked; a stack or hero with a battle model stands as its figure and goes
	# through its poses (blank stand-in poses here, put in Art's cache for this battle only).
	var missing: Array = FxRecipes.all_names().filter(func(n): return FxSheet.tex(String(n)) == null)
	_check(missing.is_empty(), "every effect asked for is baked (missing: %s)" % ", ".join(missing))
	var stand_in := ImageTexture.create_from_image(Image.create(48, 80, false, Image.FORMAT_RGBA8))
	var fig_keys: Array = []
	var model_ids: Array = GameData.units.keys() + GameData.hero_classes.keys().map(func(c): return "hero_" + c)
	for id in model_ids:
		for p in Art.POSES:
			var key := "figures/%s_%s" % [id, p]
			if Art.tex("figures", "%s_%s" % [id, p]) == null:
				Art._cache[key] = stand_in
				fig_keys.append(key)
	battle = Balance.skirmish(sides, 2, 21)
	scene = _open(battle, {"attacker": "ai", "defender": "ai"}, "attacker", speed)
	playing = _start(scene)
	var poses := {}
	for i in 8000:
		if playing[0] or scene._ended:
			break
		for t in scene._toks.values():
			poses[t.pose] = true
		await process_frame
	_check(scene._toks.values().all(func(t): return not t.fig.is_empty()), "every stack and hero with a battle model stands as its figure")
	_check(poses.has("move") and poses.has("attack") and poses.has("hit"), "figures march, strike and take blows in their poses (seen: %s)" % [poses.keys()])
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	await _shot_as("tactical_figures")
	_check(_press("Continue  [Space]"), "the battle of figures ends")
	await _until(func(): return playing[0], 600)
	_check_result(battle, scene.result)
	scene.queue_free()
	for key in fig_keys:
		Art._cache.erase(key)
	await _frames(3)

	# 5. Through the game itself: Attack! opens the battlefield, the attacked player is
	# asked to take command, the result lands on the map, and the battle can be watched
	# again at the start of the defender's turn. Here the defender lets the officers
	# fight; one who takes command saw the battle and is not offered it again.
	main.battle_time_scale = speed
	_check(_press("Begin the Crusade"), "start a game")
	await _frames(5)
	_check(_press("Begin turn"), "begin the first turn")
	await _frames(5)
	var game: GameState = main.gs
	if game_seed != 0:
		game.data["seed"] = game_seed   # the battle below takes its dice from the game's seed
	var h: Dictionary = game.heroes_of(0)[0]
	var enemy: Dictionary = game.heroes_of(1)[0]
	main._select_hero(h["id"], true)
	var next_to: Array = Hex.neighbors(h["pos"]).filter(func(c): return game.move_cost(c) > 0 and not game._is_stop(c))
	enemy["pos"] = next_to[0]
	enemy["army"] = [{"unit": "gretchin", "count": 30}, {"unit": "boyz", "count": 4}]
	h["army"] = [{"unit": "terminators", "count": 10}, {"unit": "tactical_marines", "count": 8}]
	h["move_left"] = 10
	main.map_view.reach = game.reachable(h)
	main.map_view.invalidate()
	# A hint about the map that still waits to be closed (decision 0076).
	# (Hints is loaded by path: it names the Audio autoload, and a -s script is compiled
	# before the autoloads exist.)
	var hints = load("res://scripts/ui/hints.gd")
	hints.clear()
	hints.show(main, "new_week")
	await _frames(2)
	var map_card: Control = hints._card
	_check(hints.showing() and hints._owner == null, "a hint about the map is on the screen before the attack")
	main._move_selected([enemy["pos"]])
	await _frames(5)
	await _shot_as("tactical_attack_or_quick")
	_check(_has_button("Quick battle") and _has_button("Withdraw"), "quick battle and withdraw are offered beside Attack!")
	_check(_press("Attack!"), "attack")
	await _until(func(): return _has_button("Take command"), 300)
	await _shot_as("tactical_defender_asked")
	_check(_has_button("Take command"), "the attacked player is asked to take command")
	var asked: Dictionary = {"defender": {"player": 1}, "attacker": {"player": 0}}
	_check(main.defender_saw(asked, {"attacker": "human", "defender": "human"}), "a defender who takes command saw the battle")
	_check(not main.defender_saw(asked, {"attacker": "human", "defender": "ai"}), "one who lets the officers fight did not")
	_check(_press("Let the officers fight"), "the attacked player lets the officers fight")
	await _until(func(): return _field() != null and _field()._awaiting, 2000)
	scene = _field()
	_check(scene != null and not scene._two_humans(), "the attacker commands, the defender's officers fight")
	_check(not is_instance_valid(map_card) or map_card.is_queued_for_deletion() or not map_card.is_inside_tree(), "the map's hint does not lie over the battlefield")
	_check(not hints.showing() or hints._owner == scene, "only a hint about the battlefield shows there")
	if scene != null:
		for i in 6:
			await _until(func(): return scene._awaiting or scene.tb.over, 4000)
			if scene.tb.over:
				break
			scene._pick(BattleAI.choose(scene.tb, scene.tb.active()))
			await _frames(2)
		await _shot_as("tactical_from_the_map")
		for i in 4:
			await _until(func(): return scene._awaiting or scene.tb.over, 4000)
			if scene.tb.over or not _has_button("Automate"):
				break
			_press("Automate")
			await _frames(3)
		_press("Finish now")
		await _until(func(): return _has_button("Continue  [Space]"), 6000)
		# What the battle itself decided. The map must tell the same of both heroes below: the
		# loser's falls with its army, and now and then (about one game in 1,400 with these
		# armies) the victor's falls too, to the Canoness's charges, while his troops win.
		var decided: Dictionary = scene.result.duplicate(true) if is_instance_valid(scene) else {}
		var fought := "no result"
		if not decided.is_empty():
			fought = "%s won in round %d, the attacker's hero %s, the defender's %s%s" % [decided["winner"], int(decided["rounds"]),
				"lives" if decided["attacker"]["hero_alive"] else "fell", "lives" if decided["defender"]["hero_alive"] else "fell",
				", the %s retreated" % decided["retreat"] if decided.has("retreat") else ""]
		_check(_press("Continue  [Space]"), "the map battle ends with Continue")
		await _until(func(): return _has_button("Show battle log"), 600)
		_check(_has_button("Show battle log"), "the battle report follows a played battle")
		for i in 12:
			# Close the report and whatever follows it (a fallen hero, a level-up).
			if main.modal_count == 0 and not main.busy:
				break
			var all: Array = []
			_buttons(main.overlay, all)
			var close: Array = all.filter(func(b): return not b.text.begins_with("Show battle log"))
			if not close.is_empty():
				close[0].pressed.emit()
			await _frames(4)
		await _until(func(): return not main.busy, 600)
		_check(not main.busy and main.modal_count == 0, "the game carries on after the battle")
		var as_fought: bool = not decided.is_empty() \
			and h["alive"] == bool(decided["attacker"]["hero_alive"]) and enemy["alive"] == bool(decided["defender"]["hero_alive"]) \
			and (decided.has("retreat") or not (h["alive"] and enemy["alive"]))
		_check(as_fought, "the played battle decided who lives: the heroes on the map are as it left them (attacker's %s, defender's %s; game seed %d; %s)" % [h["alive"], enemy["alive"], int(game.data["seed"]), fought])
		_check(_field() == null, "the battlefield is gone")
		# The defender's turn: the news offers the battle again, on the battlefield.
		if game.current_index() == 0 and not main.gs.is_game_over():
			main._end_turn()
			await _frames(5)
			_check(_press("Begin turn"), "second player's handover")
			await _frames(5)
			_check(_press("Watch the battle"), "the defender can watch the played battle")
			await _until(func(): return _field() != null, 300)
			await _frames(30)
			await _shot_as("tactical_watch_again")
			_check(_field() != null and _field()._replay, "the replay opens on the battlefield")
			_check(_press("Skip"), "a watched battle can be skipped")
			await _until(func(): return _has_button("Continue  [Space]"), 6000)
			_check(_press("Continue  [Space]"), "the watched battle ends")
			await _frames(5)
			_check(main.modal_count == 0, "no dialog left after the replay")

	# 6. Great scenes and the battle's music (decision 0036).
	await _great_scenes()

	# The muster shot cut short, orders and names while a battle opens (decision 0035).
	var muster_part = TestEnv.part("res://tests/ui_muster.gd")
	_check(muster_part != null, "tests/ui_muster.gd compiles")
	var muster = false
	if muster_part != null:
		muster = await muster_part.run(self)
	_check(muster == true, "the muster's part (tests/ui_muster.gd) ran to its end")

	# The deaths that still strike, the fallen left on the field, volleys, standards, cheers (decision 0052).
	var throes_part = TestEnv.part("res://tests/ui_death_throes.gd")
	_check(throes_part != null, "tests/ui_death_throes.gd compiles")
	var throes = false
	if throes_part != null:
		throes = await throes_part.run(self)
	_check(throes == true, "the death throes' part (tests/ui_death_throes.gd) ran to its end")

	await _looks()
	await _reach()
	await _overwatch()
	await _tend()
	await _rites()
	await _rod()
	await _ladz()
	await _squads()
	await _runts()
	await _sisters()
	await _walkers()
	await _groundwork()
	await _hallowed()
	await _teleport()
	await _specialists()
	await _pacts()
	await _waaagh()
	await _oath()
	await _miracles()
	await _ground()   # last: it leaves its battle open

	_finish()


func _finish() -> void:
	_ok = env.finish() and _ok
	print("UI TACTICAL %s" % ("PASSED" if _ok else "FAILED"))
	quit(0 if _ok else 1)


## Blasts and powers that look like themselves, the roles on the plates, the hosts' styles
## (decision 0058).
func _looks() -> void:
	var looks_part = TestEnv.part("res://tests/ui_battle_looks.gd")
	_check(looks_part != null, "tests/ui_battle_looks.gd compiles")
	var looks = false
	if looks_part != null:
		looks = await looks_part.run(self)
	_check(looks == true, "the battle looks' part (tests/ui_battle_looks.gd) ran to its end")


## Cover and the standard in the middle of the field, as a person gives the orders (decision 0062).
func _ground() -> void:
	var ground_part = TestEnv.part("res://tests/ui_ground.gd")
	_check(ground_part != null, "tests/ui_ground.gd compiles")
	var ground = false
	if ground_part != null:
		ground = await ground_part.run(self)
	_check(ground == true, "the cover and objectives part (tests/ui_ground.gd) ran to its end")


## Guns that answer a charge, as a person gives the orders (decision 0064).
func _overwatch() -> void:
	var part = TestEnv.part("res://tests/ui_overwatch.gd")
	_check(part != null, "tests/ui_overwatch.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the overwatch part (tests/ui_overwatch.gd) ran to its end")


## A Hospitaller who tends the wounded, as a person gives the orders (decision 0065).
func _tend() -> void:
	var part = TestEnv.part("res://tests/ui_tend.gd")
	_check(part != null, "tests/ui_tend.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the tending part (tests/ui_tend.gd) ran to its end")


## A Captain among his troops, as a person gives the orders (decision 0066).
func _rites() -> void:
	var part = TestEnv.part("res://tests/ui_rites.gd")
	_check(part != null, "tests/ui_rites.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the Captain's part (tests/ui_rites.gd) ran to its end")


## A Canoness among her Sisters, as a person gives the orders (decision 0074).
func _rod() -> void:
	var part = TestEnv.part("res://tests/ui_rod.gd")
	_check(part != null, "tests/ui_rod.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the Canoness's part (tests/ui_rod.gd) ran to its end")


## The Boyz, the Nobz and the Chaos Space Marines' rules of their own (decision 0077).
func _ladz() -> void:
	var part = TestEnv.part("res://tests/ui_ladz.gd")
	_check(part != null, "tests/ui_ladz.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for the Boyz, the Nobz and the Chaos Icon (tests/ui_ladz.gd) ran to its end")


## The Space Marines' line: Combat Squads, rapid fire, Target Elimination and the Assault
## Ramp (decision 0078).
func _squads() -> void:
	var part = TestEnv.part("res://tests/ui_squads.gd")
	_check(part != null, "tests/ui_squads.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for the Space Marines' line (tests/ui_squads.gd) ran to its end")


## Four more Ork troops with a rule of their own: Thievin' Scavengers, Full Throttle,
## Piston-driven Brutality and the Shooty Power Trip (decision 0079).
func _runts() -> void:
	var part = TestEnv.part("res://tests/ui_runts.gd")
	_check(part != null, "tests/ui_runts.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for the Gretchin, the Stormboyz, the Deff Dread and the Killa Kans (tests/ui_runts.gd) ran to its end")


## Four troops of the Sororitas with a rule of their own: Defenders of the Faith,
## Impetuous Fervour, Storm of Retribution and Sworn Protectors (decision 0080).
func _sisters() -> void:
	var part = TestEnv.part("res://tests/ui_sisters.gd")
	_check(part != null, "tests/ui_sisters.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for the Battle Sisters, the Novitiates, the Retributors and the Celestian Sacresants (tests/ui_sisters.gd) ran to its end")


## The last troops without a rule of their own: Wisdom of the Ancients, For the Dark
## Gods, Terrifying Assault, Dark Ascension, Scuttling Walker and Daemonforge (decision 0081).
func _walkers() -> void:
	var part = TestEnv.part("res://tests/ui_walkers.gd")
	_check(part != null, "tests/ui_walkers.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for the Dreadnought, the Cultists, the Raptors, the Helbrute and the Defiler (tests/ui_walkers.gd) ran to its end")


## Powers that work the ground: the Gate of Infinity, Vortex of Doom, Smokescreen and
## Cursed Earth (decision 0082).
func _groundwork() -> void:
	var part = TestEnv.part("res://tests/ui_groundwork.gd")
	_check(part != null, "tests/ui_groundwork.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for powers that work the ground (tests/ui_groundwork.gd) ran to its end")


## More powers that work the ground: holy fire, hallowed ground, the Tellyporta and Dark
## Obscuration (decision 0084).
func _hallowed() -> void:
	var part = TestEnv.part("res://tests/ui_hallowed.gd")
	_check(part != null, "tests/ui_hallowed.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the part for holy fire, hallowed ground, the Tellyporta and the darkness (tests/ui_hallowed.gd) ran to its end")


## Miracle dice, as a person spends one (decision 0072).
func _miracles() -> void:
	var part = TestEnv.part("res://tests/ui_miracles.gd")
	_check(part != null, "tests/ui_miracles.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the miracles' part (tests/ui_miracles.gd) ran to its end")


## The Oath of Moment, as a person swears it, and a Librarian's Mental Fortress (decision 0071).
func _oath() -> void:
	var part = TestEnv.part("res://tests/ui_oath.gd")
	_check(part != null, "tests/ui_oath.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the oath's part (tests/ui_oath.gd) ran to its end")


## The Waaagh!, as a person calls it, and the Paragon Warsuits before an engine (decision 0070).
func _waaagh() -> void:
	var part = TestEnv.part("res://tests/ui_waaagh.gd")
	_check(part != null, "tests/ui_waaagh.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the Waaagh!'s part (tests/ui_waaagh.gd) ran to its end")


## Dark pacts, as a person swears them (decision 0069).
func _pacts() -> void:
	var part = TestEnv.part("res://tests/ui_pacts.gd")
	_check(part != null, "tests/ui_pacts.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the dark pacts' part (tests/ui_pacts.gd) ran to its end")


## Specialists of the line, as a person gives the orders (decision 0068).
func _specialists() -> void:
	var part = TestEnv.part("res://tests/ui_specialists.gd")
	_check(part != null, "tests/ui_specialists.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the specialists' part (tests/ui_specialists.gd) ran to its end")


## Teleport strike and indirect fire, as a person gives the orders (decision 0067).
func _teleport() -> void:
	var part = TestEnv.part("res://tests/ui_teleport.gd")
	_check(part != null, "tests/ui_teleport.gd compiles")
	var ran = false
	if part != null:
		ran = await part.run(self)
	_check(ran == true, "the teleporters' part (tests/ui_teleport.gd) ran to its end")


## Weapons' reach and firing on the move, as a person gives the orders (decision 0060).
func _reach() -> void:
	var reach_part = TestEnv.part("res://tests/ui_reach.gd")
	_check(reach_part != null, "tests/ui_reach.gd compiles")
	var reach = false
	if reach_part != null:
		reach = await reach_part.run(self)
	_check(reach == true, "the weapons' reach part (tests/ui_reach.gd) ran to its end")


## Decision 0036: a great power's scene plays and leaves the field as it found it, but for its
## mark; a scene can be skipped; a monster lord makes its entrance to its own music; the
## battle's music picks muster, clash or last stand.
func _great_scenes() -> void:
	var audio: Node = root.get_node("Audio")
	var prefs: Script = load("res://scripts/ui/prefs.gd")
	var bm: Script = load("res://scripts/ui/battle_music.gd")
	var has := func(id: String) -> bool: return id in ["battle", "battle_orks", "battle_muster", "battle_orks_last", "lord_hive_tyrant"]
	_check(bm.track_for("muster", "orks", "", has) == "battle_muster", "an Ork muster falls back to the shared one")
	_check(bm.track_for("last", "orks", "", has) == "battle_orks_last", "an Ork last stand has its own")
	_check(bm.track_for("clash", "orks", "", has) == "battle_orks", "the clash is the faction's battle music")
	_check(bm.track_for("clash", "orks", "hive_tyrant", has) == "lord_hive_tyrant", "a living lord's theme wins")
	_check(bm.track_for("clash", "chaos", "", has) == "battle", "and the plain battle music is the last resort")
	_check(bm.state_for(false, [1.0, 1.0]) == "muster" and bm.state_for(true, [0.8, 0.9]) == "clash" and bm.state_for(true, [0.8, 0.2]) == "last", "muster, clash and last stand follow the fight")
	for f in ["sororitas", "space_marines", "orks", "chaos"]:
		for st in ["muster", "last"]:
			_check(audio.has_music("battle_%s_%s" % [f, st]), "battle_%s_%s ships" % [f, st])
	for lord in ["great_unclean_one", "patriarch", "necron_overlord", "hive_tyrant"]:
		_check(audio.has_music("lord_" + lord), "lord_%s ships" % lord)

	# A great power: the captain calls the Orbital Bombardment.
	var sides := [
		{"name": "Space Marines", "faction": "space_marines", "hero_class": "captain", "subfaction": GameData.subfaction_ids("space_marines")[0]},
		{"name": "Orks", "faction": "orks", "hero_class": "warboss", "subfaction": GameData.subfaction_ids("orks")[0]},
	]
	var battle := Balance.skirmish(sides, 2, 5)
	var scene: Node = _open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0)
	var closed := _start(scene)
	var cast := false
	for i in 30:
		await _until(func(): return scene._awaiting or scene.tb.over, 4000)
		if scene.tb.over:
			break
		var u: Dictionary = scene.tb.active()
		if u["is_hero"] and scene.tb.abilities(u).any(func(ab): return ab["id"] == "orbital_bombardment" and ab["why"] == ""):
			var aim: Array = scene.tb.power_targets(u, "orbital_bombardment")
			scene._pick({"type": "cast", "power": "orbital_bombardment", "target": aim[0]["uid"]})
			cast = true
			break
		scene._pick(BattleAI.choose(scene.tb, u))
		await _frames(2)
	_check(cast, "the captain calls the Orbital Bombardment")
	if cast:
		await _until(func(): return scene._pieces.playing(), 600)
		_check(scene._pieces.playing(), "a great power plays its scene")
		_check(scene._pieces.veil.visible and audio.hushed(), "the field darkens and the music stops")
		await _frames(4)
		await _shot_as("great_power")
		await _until(func(): return not scene._pieces.playing(), 3000)
		_check(not scene._pieces.playing(), "the scene ends")
		await _frames(60)
		_check(not scene._pieces.veil.visible, "the dark lifts")
		_check(not audio.hushed(), "the music comes back")
		_check(Engine.time_scale == 1.0, "time runs at its pace again")
		_check(not scene._pieces.scars.items.is_empty(), "the ground keeps the mark")
		_check(scene._pieces._bars.is_empty() and scene._pieces._card == null, "the bars and the title are gone")
		# The hero's fall, cut short with Space.
		var hero: Variant = null
		for k in scene._toks:
			if scene._toks[k].is_hero and scene._toks[k].side == "defender":
				hero = scene._toks[k]
		_check(hero != null, "the warboss stands on the field")
		if hero != null and not scene.tb.over:
			await _until(func(): return scene._awaiting or scene.tb.over, 4000)
			scene._pieces.hero_fall(hero)
			await _frames(3)
			_check(scene._pieces.playing(), "a hero's fall plays")
			var key := InputEventKey.new()
			key.keycode = KEY_SPACE
			key.pressed = true
			scene._unhandled_input(key)
			await _until(func(): return not scene._pieces.playing(), 60)
			_check(not scene._pieces.playing(), "Space skips the scene")
			await _frames(30)
			_check(not scene._pieces.veil.visible and Engine.time_scale == 1.0, "a skipped scene leaves the field as it was")
			# A great power skipped while its caster is in the air: the caster comes down.
			var cap: Variant = null
			for k in scene._toks:
				if scene._toks[k].is_hero and scene._toks[k].side == "attacker":
					cap = scene._toks[k]
			if cap != null and not scene.tb.over:
				scene._pieces.power({"type": "power", "power": "orbital_bombardment", "side": "attacker", "from": cap.slot, "targets": [{"side": "defender", "slot": hero.slot}]})
				await _until(func(): return cap.lift > 1.0, 120)
				_check(cap.lift > 1.0, "the caster rises")
				scene._unhandled_input(key)
				await _until(func(): return not scene._pieces.playing(), 60)
				await _frames(5)
				_check(is_equal_approx(cap.lift, 0.0) and cap.pose != "attack", "a skipped power puts its caster back down (%.1f, %s)" % [cap.lift, cap.pose])
				_check(is_zero_approx(scene._tint.color.a), "and no flash is left over the field")
	if not scene.tb.over:
		await _until(func(): return scene._awaiting or scene.tb.over, 4000)
		_press("Automate")
		await _frames(1)
		_press("Finish now")
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	_check(_press("Continue  [Space]"), "the battle with a great power ends")
	await _until(func(): return closed[0], 600)
	_check(not audio.hushed(), "no hush left after the battle")
	scene.queue_free()
	await _frames(3)

	# A monster lord's entrance, in the short cut (no bars), with its theme after it.
	prefs.set_value("short_scenes", true)
	battle = Balance.skirmish(sides, 2, 5)
	battle["defender"]["hero"] = null
	battle["defender"]["player"] = -1
	battle["defender"].erase("name")
	battle["defender_hero_id"] = -1
	battle["defender"]["stacks"] = [{"unit": "hive_tyrant", "count": 1}, {"unit": "termagants", "count": 20}]
	scene = _open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0)
	closed = _start(scene)
	var bars := false
	for i in 600:
		if scene._pieces.playing() and not scene._pieces._bars.is_empty():
			bars = true
		if scene._awaiting or scene.tb.over:
			break
		await process_frame
	_check(not bars, "the short cut has no bars")
	_check(scene._awaiting, "the battle goes on after the lord's entrance")
	var lord: Variant = null
	for k in scene._toks:
		if scene._toks[k].unit_id == "hive_tyrant":
			lord = scene._toks[k]
	_check(lord != null and is_equal_approx(lord.alpha, 1.0) and is_equal_approx(lord.lift, 0.0), "the Hive Tyrant has landed")
	_check(audio.current_music() == "lord_hive_tyrant", "the lord's theme plays (%s)" % audio.current_music())
	await _shot_as("lord_entrance")
	prefs.set_value("short_scenes", false)
	_press("Automate")
	await _frames(1)
	_press("Finish now")
	await _until(func(): return _has_button("Continue  [Space]"), 6000)
	_check(_press("Continue  [Space]"), "the battle with a lord ends")
	await _until(func(): return closed[0], 600)
	scene.queue_free()
	await _frames(3)


## The battlefield the game itself has opened, if any.
func _field() -> Node:
	for c in main.overlay.get_children():
		var sc: Script = c.get_script()
		if sc != null and sc.get_global_name() == "TacticalScene" and not c.is_queued_for_deletion():
			return c
	return null


## Starts the scene's play() without waiting for it; the returned [bool] turns true
## when the scene has closed.
func _start(scene: Node) -> Array:
	var closed := [false]
	scene.done.connect(func(): closed[0] = true)
	scene.play.call_deferred()
	return closed


func _open(battle: Dictionary, ctl: Dictionary, viewer: String, speed: float) -> Node:
	var scene: Node = load(SCENE).new()
	main.overlay.add_child(scene)
	scene.setup(battle, ctl, viewer)
	scene.time_scale = speed
	return scene


## The result must fit docs/battle-interface.md: same stacks in the same order, and
## the loser wiped out.
func _check_result(battle: Dictionary, r: Dictionary) -> void:
	for side in ["attacker", "defender"]:
		_check(r[side]["stacks"].size() == battle[side]["stacks"].size(), "%s stacks keep their order and number" % side)
	var loser: String = "defender" if r["winner"] == "attacker" else "attacker"
	var left := 0
	for st in r[loser]["stacks"]:
		left += int(st["count"])
	_check(left == 0 and not r[loser]["hero_alive"], "the losing side is wiped out")


## Figures (decision 0020): a unit with no battle model stands as the figure cut out of its painting,
## a painted battle model wins over that, and a squad's figures fall as it loses models.
func _check_figures(scene: Node) -> void:
	var cut: Array = scene._toks.values().filter(func(t): return not t.is_hero and Art.figure(t.unit_id).is_empty() and Art.cutout(t.unit_id) != null)
	_check(cut.all(func(t): return t.rig != null and t.rig.cutout), "units without a battle model stand as the figures cut from their paintings")
	# The armies above may all have battle models by now, so a squad of a unit with a three-figure
	# cut-out is stood up on its own, without a sheet, the way _make_tokens stands one.
	var cut_id := ""
	for uid in GameData.units:
		if Art.cutout(uid) != null and int(Art.cutout_row(uid).get("squad", 1)) == 3:
			cut_id = String(uid)
			break
	_check(cut_id != "", "some unit has a three-figure cut-out")
	if cut_id == "":
		return
	var squad = load(SCENE).Tok.new()
	squad.unit_id = cut_id
	squad.start = 12
	squad.count = 12
	scene._make_rig(squad, cut_id)
	_check(squad.rig != null and squad.rig.cutout and squad.rig.squad == FigureRig.host_pictures(12, 1), "a squad with no battle model stands as a host of figures cut from its painting, one a model (decision 0035)")
	var hero: Array = scene._toks.values().filter(func(t): return t.is_hero and Art.cutout(Art.hero_cutout_id(scene.battle[t.side]["hero"])) != null)
	_check(not hero.is_empty() and hero.all(func(t): return t.rig != null and t.rig.squad == 1), "and heroes as theirs, alone")
	var tok = load(SCENE).Tok.new()
	var tex: Texture2D = Art.cutout(cut_id)
	tok.fig = {"idle": tex, "move": tex, "attack": tex, "hit": tex, "death": tex}
	tok.start = 12
	tok.count = 12
	scene._make_rig(tok, cut_id)
	_check(tok.rig != null and not tok.rig.cutout and tok.rig.squad == FigureRig.host_pictures(12, 3), "a painted battle model wins over the cut-out (each picture of its sheet shows three)")
	var sheets: Array = scene._toks.values().filter(func(t): return not Art.figure("hero_" + String(scene.battle[t.side]["hero"]["class_id"]) if t.is_hero else t.unit_id).is_empty())
	_check(sheets.all(func(t): return t.rig != null and not t.rig.cutout), "units and heroes with a pose sheet stand as their battle models")
	_check(not sheets.is_empty() and sheets.all(func(t): return t.rig.masks.size() == Art.POSES.size()), "with a silhouette for every pose: the outline, the gold rim and the white flash of a blow")
	_check(FigureRig.standing(3, 12, 12) == 3 and FigureRig.standing(3, 8, 12) == 2 and FigureRig.standing(3, 1, 12) == 1 and FigureRig.standing(3, 0, 12) == 0, "a squad's figures fall as it loses models")
	var rig := FigureRig.from_cutout(tex, null, 1.0, 3)
	rig.sync_losses(4, 12)
	var after_losses := rig.shown()
	rig.sync_losses(12, 12)
	_check(after_losses == 1 and rig.shown() == 3, "and stand again when it is healed or raised")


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
