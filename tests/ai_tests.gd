extends SceneTree
## Tests of the computer player (scripts/core/ai_player.gd). Run from the repo root:
##   godot --headless --path . -s res://tests/ai_tests.gd
## Exits with code 1 if any test fails.

var _failures: Array = []
var _checks := 0
var _current := ""


func _initialize() -> void:
	GameData.ensure_loaded()
	var tests := [
		"test_settings",
		"test_computer_flag_and_saves",
		"test_income_by_level",
		"test_first_turn_is_legal",
		"test_first_week_progress",
		"test_takes_an_empty_stronghold",
		"test_refuses_a_deadly_fight",
		"test_comes_home_to_defend",
		"test_remembers_what_it_saw_this_turn",
		"test_strikes_the_threat",
		"test_searches_for_a_stronghold",
		"test_skill_choice",
		"test_wears_the_best_relics",
		"test_buys_and_sells_in_the_vault",
		"test_casts_map_powers",
		"test_speaks_to_people",
		"test_new_content_is_handled",
		"test_whole_games_every_faction",
		"test_hard_beats_easy",
		"test_teams_play_together",
		"test_retreats_before_a_hopeless_battle",
		"test_marches_through_a_purged_pass",   # last: it loads the campaign's units and places
	]
	for t in tests:
		_current = t
		AIPlayer.forget_forecasts()
		call(t)
	print("")
	if _failures.is_empty():
		print("ALL AI TESTS PASSED (%d checks in %d tests)" % [_checks, tests.size()])
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: " + f)
		printerr("%d failure(s)" % _failures.size())
		quit(1)


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures.append("%s: %s" % [_current, what])


func new_game(f0 := "space_marines", f1 := "orks", l0 := "normal", l1 := "normal", seed := 1234) -> GameState:
	return GameState.new_game("ember_reach", [{"name": "Red", "faction": f0, "ai": l0}, {"name": "Blue", "faction": f1, "ai": l1}], seed)


func reveal_all(gs: GameState, player: int) -> void:
	for y in gs.height():
		for x in gs.width():
			gs.player(player)["explored"][Vector2i(x, y)] = true


## A free cell in open land `far` hexes from `from`.
func spot_near(gs: GameState, from: Vector2i, far: int) -> Vector2i:
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if Hex.distance(from, c) != far or gs.move_cost(c) < 0:
				continue
			if gs.hero_at(c) != null or gs.town_at(c) != null or gs.object_at(c) != null:
				continue
			var open := true
			for n in Hex.neighbors(c):
				if gs.move_cost(n) < 0 or gs.object_at(n) != null:
					open = false
			if open:
				return c
	return Vector2i(-1, -1)


## Plays computer turns until the game ends or `last_day` has been played, step by step
## as AIPlayer.play_turn does. Checks after every turn that the computer broke no rule,
## and that no hero walked back and forth between two hexes (decision 0039: before it,
## main heroes did so for whole days, 52 to 143 steps in each game on The Ember Reach).
## Returns the slowest turn in msec.
func play(gs: GameState, last_day: int, what: String) -> int:
	var slowest := 0
	var sound := true
	var paced := 0
	while not gs.is_game_over() and int(gs.data["day"]) <= last_day:
		var pi := gs.current_index()
		var t0 := Time.get_ticks_msec()
		var ai := AIPlayer.new(gs, pi)
		var resolver := AutoResolver.new()
		var trail := {}
		ai.start_turn()
		while true:
			var step := ai.next_step()
			if step.is_empty():
				break
			if step["kind"] == "battle":
				var fled := AIPlayer.pre_battle_retreat(gs, step["battle"])
				ai.battle_done(step["battle"], fled if not fled.is_empty() else resolver.resolve_now(step["battle"]))
			elif step["kind"] == "move":
				var t: Array = trail.get(step["hero_id"], [step["from"]])
				t.append(step["to"])
				trail[step["hero_id"]] = t
				var n := t.size()
				if n >= 4 and t[n - 1] == t[n - 3] and t[n - 2] == t[n - 4]:
					paced += 1
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		if gs.current_index() != pi or not ai.is_finished():
			sound = false
		var res: Dictionary = gs.player(pi)["res"]
		for k in res:
			if int(res[k]) < 0:
				sound = false
		if gs.is_game_over():
			break   # the winning blow may leave a level-up nobody needs to choose
		for h in gs.heroes_of(pi):
			if int(h["move_left"]) < 0 or h["army"].size() > int(GameData.world["max_stacks"]) or int(h["pending_levels"]) > 0:
				sound = false
		gs.end_turn()
	check(sound, "%s: no debt, no over-full army, no skill left unchosen, turn left open" % what)
	# A step or two can be sound (out of the gate to make room, back in from danger, out
	# again); a day of pacing is dozens of steps.
	check(paced <= 2, "%s: no hero walks back and forth between two hexes (%d such steps)" % [what, paced])
	return slowest


# --- Tests -------------------------------------------------------------------

func test_settings() -> void:
	var conf := AIPlayer.config()
	var ids := AIPlayer.level_ids()
	check(ids.size() >= 2, "at least two difficulty levels")
	check(ids.has(conf["default"]), "the default level exists")
	for id: String in ids:
		var lv := AIPlayer.level(id)
		check(String(lv.get("name", "")) != "" and String(lv.get("text", "")) != "", "%s has a name and a description" % id)
		for k in conf["defaults"]:
			check(lv.has(k), "%s has %s" % [id, k])
		for want: String in lv["build_order"]:
			var known: bool = ["income", "defense", "other"].has(want) or want.begins_with("tier:") or want.begins_with("hero:")
			check(known, "%s: build order entry '%s' is one the code reads" % [id, want])
	for fid in conf["tempers"]:
		check(GameData.factions.has(fid), "temper '%s' is a faction" % fid)
		for k in conf["tempers"][fid]:
			check(conf["defaults"].has(k), "temper %s.%s changes a real setting" % [fid, k])
	var plain := AIPlayer.level("normal")
	var orks := AIPlayer.level("normal", "orks")
	check(is_equal_approx(float(orks["min_safe"]), float(plain["min_safe"]) + float(conf["tempers"]["orks"]["min_safe"])), "a faction's temper is added to the level")
	check(AIPlayer.level("no_such_level")["id"] == conf["default"], "an unknown level falls back to the default")
	check(float(AIPlayer.level("hard")["min_win_assault"]) < float(AIPlayer.level("easy")["min_win_assault"]), "hard dares more than easy")
	var hard := AIPlayer.level("hard")
	var merciless := AIPlayer.level("merciless")
	for k in ["max_heroes", "relics", "map_powers", "min_safe", "no_assault_before_day"]:
		check(merciless[k] == hard[k], "a level made 'like' another starts from it (%s)" % k)
	check(int(merciless["income_pct"]) > int(hard["income_pct"]) and merciless["name"] != hard["name"], "and keeps what it changes itself")
	check(int(hard["income_pct"]) == 100, "hard earns what a person earns")
	for fid in conf["taunts"]:
		check(GameData.factions.has(fid), "the lines of '%s' belong to a faction" % fid)
	for fid: String in GameData.faction_ids():
		for event in ["site", "battle", "march"]:
			var lines: Array = conf["taunts"].get(fid, {}).get(event, [])
			check(not lines.is_empty(), "%s has lines for '%s'" % [fid, event])
			for line: String in lines:
				var said := line.format({"site": "Manufactorum", "foe": "Captain Varn", "town": "Ork Fort"})
				check(not said.contains("{") and said.length() < 110, "%s, %s: '%s' fills in and fits a line" % [fid, event, line])


func test_computer_flag_and_saves() -> void:
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "orks", "ai": "hard"}], 5)
	check(not AIPlayer.is_ai(gs, 0) and AIPlayer.is_ai(gs, 1), "only the player set up as a computer is one")
	check(not AIPlayer.is_ai(gs, -1) and not AIPlayer.is_ai(gs, 7), "the neutral side and unknown players are not computers")
	check(AIPlayer.humans(gs) == [0], "humans() lists the people")
	gs.end_turn()
	AIPlayer.play_turn(gs)   # leaves something in its memory
	var path := "user://ai_test_save.tres"
	check(gs.save_to(path) == OK, "a game with a computer player saves")
	var back := GameState.load_from(path)
	check(back != null and String(back.player(1)["ai"]) == "hard", "the level survives save and load")
	check(back.player(1).has("ai_mem"), "and so does what it remembers")
	# A save from before computer players has no such key: everyone is a person.
	back.player(1).erase("ai")
	back.player(1).erase("ai_mem")
	check(not AIPlayer.is_ai(back, 1) and AIPlayer.humans(back).size() == 2, "a player without the key is a person")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_income_by_level() -> void:
	for pair in [["easy", 75], ["normal", 100], ["hard", 100], ["merciless", 125]]:
		var gs := new_game("space_marines", "orks", pair[0])
		var before: int = gs.player(0)["res"]["req"]
		var income: int = gs.daily_income(0)["req"]
		AIPlayer.new(gs, 0)._tithe()
		var extra: int = int(gs.player(0)["res"]["req"]) - before
		check(extra == int(round(income * (int(pair[1]) - 100) / 100.0)), "%s earns %d%% of the normal income" % pair)


func test_first_turn_is_legal() -> void:
	for fid: String in GameData.faction_ids():
		var gs := new_game(fid, "orks")
		var town: Dictionary = gs.towns_of(0)[0]
		var had: int = town["buildings"].size()
		var ai := AIPlayer.play_turn(gs)
		check(gs.current_index() == 0 and int(gs.data["day"]) == 1, "%s: play_turn does not end the turn" % fid)
		check(town["buildings"].size() == had + 1, "%s builds on day 1" % fid)
		check(not ai.log.is_empty(), "%s: it says what it did" % fid)
		var hero: Dictionary = gs.heroes_of(0)[0]
		check(hero["pos"] != town["pos"], "%s: the hero marches out" % fid)
		check(int(gs.player(0)["res"]["req"]) >= 0, "%s: no debt" % fid)
		check(ai.next_step().is_empty(), "%s: asking again after the turn does nothing" % fid)


func test_first_week_progress() -> void:
	for fid: String in GameData.faction_ids():
		var gs := new_game(fid, fid, "normal", "normal", 77)
		var seen: int = gs.player(0)["explored"].size()
		play(gs, 7, fid + " week 1")
		var sites: int = gs.data["objects"].filter(func(o): return o["owner"] == 0).size()
		check(sites >= 1, "%s holds a site after a week (has %d)" % [fid, sites])
		check(gs.player(0)["explored"].size() > seen * 2, "%s explored" % fid)
		var tiers := 0
		for town in gs.towns_of(0):
			for b in town["buildings"]:
				tiers = maxi(tiers, int(GameData.building(b).get("tier", 0)))
		check(tiers >= 2, "%s has a second dwelling after a week" % fid)


func test_takes_an_empty_stronghold() -> void:
	for early in [true, false]:
		var gs := new_game("space_marines", "orks")
		var hero: Dictionary = gs.heroes_of(0)[0]
		var prize: Dictionary = gs.towns_of(1)[0]
		prize["garrison"] = []
		gs.heroes_of(1)[0]["alive"] = false
		reveal_all(gs, 0)
		hero["pos"] = spot_near(gs, prize["pos"], 3)
		var gate := int(AIPlayer.level("normal", "space_marines")["no_assault_before_day"])
		gs.data["day"] = 2 if early else gate
		AIPlayer.play_turn(gs)
		if early:
			check(not gs.is_game_over(), "before day %d it leaves the enemy stronghold alone" % gate)
		else:
			check(gs.is_game_over() and int(gs.data["winner"]) == 0, "from day %d it walks into an empty stronghold and wins" % gate)


func test_refuses_a_deadly_fight() -> void:
	var gs := new_game("sororitas", "chaos")
	var hero: Dictionary = gs.heroes_of(0)[0]
	var foe: Dictionary = gs.heroes_of(1)[0]
	hero["army"] = [{"unit": hero["army"][0]["unit"], "count": 2}]
	foe["army"] = [{"unit": foe["army"][0]["unit"], "count": 90}]
	var before: Array = foe["army"].duplicate(true)
	reveal_all(gs, 0)
	foe["pos"] = spot_near(gs, gs.towns_of(0)[0]["pos"], 4)
	hero["pos"] = spot_near(gs, foe["pos"], 2)
	AIPlayer.play_turn(gs)
	check(hero["alive"], "a hero with two soldiers does not attack ninety")
	check(foe["army"] == before, "and the strong army is untouched")


func test_comes_home_to_defend() -> void:
	var gs := new_game("space_marines", "orks")
	var hero: Dictionary = gs.heroes_of(0)[0]
	var foe: Dictionary = gs.heroes_of(1)[0]
	var home: Dictionary = gs.towns_of(0)[0]
	reveal_all(gs, 0)
	hero["army"] = [{"unit": hero["army"][0]["unit"], "count": 40}]
	foe["army"] = [{"unit": foe["army"][0]["unit"], "count": 40}]
	home["garrison"] = []
	hero["pos"] = spot_near(gs, home["pos"], 4)
	foe["pos"] = spot_near(gs, home["pos"], 3)
	check(foe["pos"] != hero["pos"] and foe["pos"].x >= 0, "the scene is set")
	AIPlayer.play_turn(gs)
	check(hero["pos"] == home["pos"] or not foe["alive"], "with an enemy at the gate, the hero returns to the walls or kills it")
	check(home["owner"] == 0, "the stronghold is still its own")


## Nobody else moves during a player's turn, so an enemy hero the computer saw earlier in
## the turn still stands where it stood after a step takes it out of sight. Before
## decision 0039 the computer forgot it with that step: a hero sent to defend lost the
## order, turned back to its old goal, saw the enemy again and walked between two hexes
## all day. On the Sundered Bastions main heroes did that for weeks, and 3 games in 8
## were still going at day 150.
func test_remembers_what_it_saw_this_turn() -> void:
	var gs := new_game("space_marines", "orks")
	var hero: Dictionary = gs.heroes_of(0)[0]
	var foe: Dictionary = gs.heroes_of(1)[0]
	var home: Dictionary = gs.towns_of(0)[0]
	reveal_all(gs, 0)
	home["garrison"] = []
	hero["army"] = [{"unit": hero["army"][0]["unit"], "count": 40}]
	foe["army"] = [{"unit": foe["army"][0]["unit"], "count": 40}]
	foe["pos"] = spot_near(gs, home["pos"], int(GameData.world["town_sight"]) + 2)
	hero["pos"] = spot_near(gs, foe["pos"], 2)
	var ai := AIPlayer.new(gs, 0)
	ai._look()
	ai._pick_main()
	ai._plan_defence()
	check(ai._enemies_in_sight().has(foe) and ai._threats.has(home["id"]), "the scene is set: an enemy in sight threatens the empty stronghold")
	check(ai._defenders.get(hero["id"], -1) == home["id"], "and the hero is told to hold it")
	# A step takes the enemy out of sight (here: the hero stands where it cannot see it).
	var away := Vector2i(-1, -1)
	for far in range(6, 30):
		var c := spot_near(gs, foe["pos"], far)
		if c.x < 0:
			continue
		hero["pos"] = c
		if not gs.visible_cells(0).has(foe["pos"]):
			away = c
			break
	check(away.x >= 0, "the scene is set: a spot out of the enemy's sight")
	ai._seen_dirty = true
	ai._look()
	ai._plan_defence()
	check(ai._enemies_in_sight().has(foe), "the enemy seen this turn is still known after it leaves sight")
	check(ai._threats.has(home["id"]) and ai._defenders.get(hero["id"], -1) == home["id"], "so the order to hold the stronghold stands")
	var stood: Vector2i = foe["pos"]
	foe["pos"] = spot_near(gs, away, 25)
	ai._seen_dirty = true
	ai._look()
	check(gs.visible_cells(0).has(foe["pos"]) or not ai._enemies_in_sight().has(foe), "a hero that is no longer where it was seen is not assumed to be anywhere")
	foe["pos"] = stood
	foe["alive"] = false
	check(not ai._enemies_in_sight().has(foe), "nor a hero that has fallen")
	foe["alive"] = true


## The hero told to hold a stronghold strikes the enemy that threatens it when it can
## catch and beat that enemy, rather than walking home to wait for it (decision 0039).
## Before, a main hero with ten times the enemy's army walked home and the enemy lived.
func test_strikes_the_threat() -> void:
	var gs := new_game("space_marines", "orks")
	var hero: Dictionary = gs.heroes_of(0)[0]
	var foe: Dictionary = gs.heroes_of(1)[0]
	var home: Dictionary = gs.towns_of(0)[0]
	reveal_all(gs, 0)
	gs.data["objects"] = []
	home["garrison"] = []
	hero["army"] = [{"unit": "tactical_marines", "count": 40}]
	foe["army"] = [{"unit": "gretchin", "count": 6}]
	foe["pos"] = spot_near(gs, home["pos"], int(GameData.world["town_sight"]) + 2)
	# The hero stands beyond the enemy, a long day's march from home and two hexes from the foe.
	var best := Vector2i(-1, -1)
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if Hex.distance(c, foe["pos"]) != 2 or gs.move_cost(c) != 1 or gs.hero_at(c) != null or gs.town_at(c) != null:
				continue
			if best.x < 0 or Hex.distance(c, home["pos"]) > Hex.distance(best, home["pos"]):
				best = c
	hero["pos"] = best
	var ai := AIPlayer.new(gs, 0)
	ai._look()
	ai._pick_main()
	ai._plan_defence()
	check(best.x >= 0 and ai._defenders.get(hero["id"], -1) == home["id"], "the scene is set: the main hero is told to hold the empty stronghold")
	var why := String(ai._decide(hero).get("why", ""))
	check(why == "attacks %s" % foe["name"], "its choice is to strike the enemy, not to walk home (it chose: %s)" % why)
	AIPlayer.play_turn(gs)
	check(not foe["alive"] or foe["army"].is_empty(), "the enemy that threatened the stronghold is beaten")
	check(home["owner"] == 0, "and the stronghold is still its own")


## A main hero that would march over for a look at a stronghold, and knows of none, goes
## looking for one: the edge of the known land counts for `find_town` more to it, however
## far from home. Without that, retaking nearby sites can outweigh the last unknown land
## for a whole game, and two computers never meet at a wall.
func test_searches_for_a_stronghold() -> void:
	var gs := new_game("space_marines", "orks")
	var hero: Dictionary = gs.heroes_of(0)[0]
	var prize: Dictionary = gs.towns_of(1)[0]
	var cfg := AIPlayer.level("normal", "space_marines")
	var gate := int(cfg["no_assault_before_day"])
	var find := float(AIPlayer.config()["values"]["find_town"])
	hero["army"] = [{"unit": hero["army"][0]["unit"], "count": 60}]
	check(AIPlayer.army_value(hero["army"]) >= float(cfg["assault_min_value"]), "the scene is set: an army worth a march on a stronghold")
	check(not gs.player(0)["explored"].has(prize["pos"]), "and no enemy stronghold in the land it knows")
	gs.data["day"] = gate
	var edges := _edges(gs, hero)
	check(not edges.is_empty() and edges.all(func(c): return c["why"] == "searches for the enemy's stronghold" and bool(c.get("far_ok", false))), "from day %d the main hero searches the edge of the known land, however far from home" % gate)
	var plain := _edges(gs, hero, {"find_town": 0})
	check(plain.size() == edges.size() and plain.all(func(c): return c["why"] == "explores" and not c.has("far_ok")), "with find_town at 0 it only explores")
	var more := true
	for i in edges.size():
		if edges[i]["cell"] != plain[i]["cell"] or not is_equal_approx(float(edges[i]["value"]), float(plain[i]["value"]) + find):
			more = false
	check(find > 0.0 and more, "a searched edge is worth find_town more than the same edge explored")

	gs.data["day"] = gate - 1
	check(_edges(gs, hero).all(func(c): return c["why"] == "explores"), "before day %d it only explores" % gate)
	gs.data["day"] = gate
	check(_edges(gs, hero, {}, -1).all(func(c): return c["why"] == "explores"), "a hero that is not the main hero only explores")
	var army: Array = hero["army"]
	hero["army"] = [{"unit": army[0]["unit"], "count": 1}]
	check(_edges(gs, hero).all(func(c): return c["why"] == "explores"), "an army not worth the march only explores")
	hero["army"] = army
	gs.player(0)["explored"][prize["pos"]] = true
	check(_edges(gs, hero).all(func(c): return c["why"] == "explores"), "once a stronghold is known, the search is over")
	gs.player(0)["explored"].erase(prize["pos"])

	# Its choice: with nothing else to march for, it searches from that day on.
	gs.data["objects"] = []
	gs.data["day"] = gate - 1
	var early := AIPlayer.new(gs, 0)
	early._look()
	early._pick_main()
	check(String(early._decide(hero).get("why", "")) == "explores", "the day before, the main hero's choice is to explore")
	gs.data["day"] = gate
	var ai := AIPlayer.new(gs, 0)
	ai._look()
	ai._pick_main()
	var goal := ai._decide(hero)
	check(String(goal.get("why", "")) == "searches for the enemy's stronghold" and float(goal.get("value", 0.0)) >= find, "on day %d its choice is to search for the stronghold" % gate)
	var seen: int = gs.player(0)["explored"].size()
	AIPlayer.play_turn(gs)
	check(gs.player(0)["explored"].size() > seen, "and the turn lifts shroud")


## The edges of the known land that `hero` weighs, as the computer lists them. `values`
## overrides worths from data/ai.json; `main_id` says which hero is the main one (the hero
## itself when left out).
func _edges(gs: GameState, hero: Dictionary, values := {}, main_id := -2) -> Array:
	var ai := AIPlayer.new(gs, int(hero["owner"]))
	ai.val = ai.val.duplicate()
	for k in values:
		ai.val[k] = values[k]
	ai._look()
	ai._main_id = int(hero["id"]) if main_id == -2 else main_id
	var cands: Array = []
	ai._add_frontier_targets(cands, hero, ai._flood(hero["pos"], ai._stops)["dist"], AIPlayer.army_value(hero["army"]))
	return cands


## The computer's map of the land agrees with the rules about what ends a march
## (GameState._is_stop): a pass whose guards are beaten is a way through. Played on the
## second map of the campaign, a country of single-hex passes held by guards.
func test_marches_through_a_purged_pass() -> void:
	Campaign.ensure_loaded()
	var setups := [{"name": "Red", "faction": "space_marines", "ai": "normal"}, {"name": "Blue", "faction": "chaos", "ai": "normal"}]
	var gs := GameState.new_game("cindrael_2_ash_choirs", setups, 1234)
	var hero: Dictionary = gs.heroes_of(0)[0]
	var prize: Dictionary = gs.towns_of(1)[0]
	reveal_all(gs, 0)
	hero["move_left"] = 100000
	check(_march_differs(gs, hero) == 0, "with every pass held, the computer can march where the rules let a hero march, and nowhere else")
	check(gs.find_path(hero, prize["pos"]).is_empty() and not _march_field(gs, hero).has(prize["pos"]), "which is not as far as the other stronghold")
	var passes := 0
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair":
			o["cleared"] = true
			o["guards"] = []
			passes += 1
	check(passes > 0 and not gs.find_path(hero, prize["pos"]).is_empty(), "with the guards beaten, the rules let a hero march through the passes to the other stronghold")
	check(_march_field(gs, hero).has(prize["pos"]), "and the computer knows that way as well")
	check(_march_differs(gs, hero) == 0, "cell for cell and at the same cost (%d cells differ)" % _march_differs(gs, hero))
	# A relic left in a purged lair ends a march until a hero takes it, for both.
	var ruin: Dictionary = gs.data["objects"].filter(func(o): return GameData.object_def(o["type"])["kind"] == "lair")[0]
	ruin["artifact"] = GameData.artifacts.keys()[0]
	check(gs._is_stop(ruin["pos"]) and _march_differs(gs, hero) == 0, "a purged lair that still holds a relic ends a march for both")
	ruin.erase("artifact")

	# Two computers play the chapter that this map belongs to. Each has to come through
	# a pass it has purged to reach the other's stronghold.
	var game := _second_chapter(setups)
	play(game, 120, "the second chapter of the campaign")
	check(game.is_game_over(), "two computers finish a chapter whose strongholds lie behind guarded passes (day %d)" % int(game.data["day"]))


## The second chapter of a campaign between the two `setups`, the first given to the
## first player without a fight.
func _second_chapter(setups: Array) -> GameState:
	var first := Campaign.start(setups, 77)
	var c: Dictionary = first.data["campaign"]
	Campaign.chapter_finished(first, Campaign.seat_of(c, 0))
	return Campaign.next_chapter(c, 78)


## Where the computer's march field says `hero` can go, as {cell: cost}, the hero's own
## cell left out as GameState.reachable() leaves it out.
func _march_field(gs: GameState, hero: Dictionary) -> Dictionary:
	var ai := AIPlayer.new(gs, int(hero["owner"]))
	ai._look()
	var dist: Dictionary = ai._flood(hero["pos"], ai._stops)["dist"].duplicate()
	dist.erase(hero["pos"])
	return dist


## How many cells the computer's march field and the rules disagree about: cells only
## one of them reaches, or that they reach at different costs.
func _march_differs(gs: GameState, hero: Dictionary) -> int:
	var mine := _march_field(gs, hero)
	var rules := gs.reachable(hero)
	var n := 0
	for cell in mine:
		if not rules.has(cell) or int(rules[cell]) != int(mine[cell]):
			n += 1
	for cell in rules:
		if not mine.has(cell):
			n += 1
	return n


func test_skill_choice() -> void:
	var gs := new_game("space_marines", "orks")
	var hero: Dictionary = gs.heroes_of(0)[0]
	var ai := AIPlayer.new(gs, 0)
	var best := ""
	var best_gain := -INF
	for sid: String in GameData.skills:
		var g := ai.skill_gain(hero, sid)
		check(g > 0.0, "one more rank of %s is worth something (%.1f)" % [sid, g])
		if g > best_gain:
			best = sid
			best_gain = g
	var other := ""
	for sid: String in GameData.skills:
		if sid != best:
			other = sid
			break
	hero["offer"] = [other, best]
	hero["pending_levels"] = 1
	check(ai._pick_skill(hero) == 1, "it picks the skill worth more to this hero")
	# A skill with an effect nobody has taught it still counts for something.
	GameData.skills["test_mystery"] = {"name": "Mystery", "text": "", "effects": {"never_heard_of": [1, 2, 3, 4]}}
	check(is_equal_approx(ai.skill_gain(hero, "test_mystery"), float(AIPlayer.config()["skill_weights"]["unknown_key"])), "an unknown effect gets the flat value")
	GameData.skills.erase("test_mystery")
	hero["skills"][best] = GameData.skill_ranks.size()
	check(ai.skill_gain(hero, best) == 0.0, "a skill at its last rank has nothing more to give")


func test_wears_the_best_relics() -> void:
	for lv in ["normal", "easy"]:
		var gs := new_game("space_marines", "orks", lv)
		var hero: Dictionary = gs.heroes_of(0)[0]
		for id in ["power_fist", "purity_seals", "auspex", "thunder_hammer", "iron_halo", "force_staff"]:
			gs.give_artifact(hero, id)
		check(hero["artifacts"]["weapon"] == "power_fist" and hero["pack"].has("thunder_hammer"), "%s: the rules leave a second weapon in the pack" % lv)
		AIPlayer.new(gs, 0)._wear_best(hero)
		var worn: Array = hero["artifacts"].values()
		if lv == "easy":
			check(hero["artifacts"]["weapon"] == "power_fist", "easy wears what fell into a free slot")
			continue
		check(hero["artifacts"]["weapon"] == "thunder_hammer", "normal swaps the better weapon in")
		check(worn.has("iron_halo") and (worn.has("purity_seals") or worn.has("auspex")), "the better wargear takes the place of a lesser piece")
		check(hero["pack"].has("force_staff") and not worn.has("force_staff"), "what the hero cannot use stays in the pack")
		check(hero["pack"].size() == 3 and GameState.artifacts_of(hero).size() == 6, "nothing is lost in the swap")


func test_buys_and_sells_in_the_vault() -> void:
	for lv in ["hard", "normal"]:
		var gs := new_game("space_marines", "orks", lv)
		var hero: Dictionary = gs.heroes_of(0)[0]
		var town: Dictionary = gs.towns_of(0)[0]
		hero["pos"] = town["pos"]
		town["buildings"].append("relic_vault")
		town["relic_stock"] = ["chapter_banner", "purity_seals", "force_staff"]
		gs.give_artifact(hero, "sacred_standard")
		gs.give_artifact(hero, "eviscerator")
		gs.give_artifact(hero, "power_fist")   # the lesser weapon... by 100
		gs.player(0)["res"]["req"] = 20000
		var ai := AIPlayer.new(gs, 0)
		var keep := int(ai.cfg["vault_keep"])
		ai._visit_vault(hero, town, {})
		if lv == "normal":
			check(int(gs.player(0)["res"]["req"]) == 20000 and town["relic_stock"].size() == 3, "normal leaves the vault alone")
			check(hero["artifacts"]["weapon"] == "power_fist", "but still wears its best weapon")
			continue
		check(hero["artifacts"]["standard"] == "chapter_banner", "hard buys the better standard and raises it")
		check(hero["artifacts"].values().has("purity_seals"), "and a piece for a free slot")
		check(town["relic_stock"] == ["force_staff"], "it leaves what the hero cannot use")
		check(hero["pack"].is_empty(), "it sells what it no longer wears")
		check(int(gs.player(0)["res"]["req"]) == 20000 - 6000 - 1500 + 1500 + 1050, "it paid the prices and was paid half for what it sold")
		# Not rich: nothing is bought that would leave less than "vault_keep".
		town["relic_stock"] = ["iron_halo"]
		gs.player(0)["res"]["req"] = keep + 4999
		ai._visit_vault(hero, town, {})
		check(town["relic_stock"] == ["iron_halo"], "it does not buy when that would empty the coffers")
		gs.player(0)["res"]["req"] = keep + 5000 + 3500
		ai._visit_vault(hero, town, {"req": 3500})
		check(town["relic_stock"].is_empty(), "it buys once the price is spare")
		gs.player(0)["res"]["req"] = keep + 5000 + 3499
		town["relic_stock"] = ["storm_shield"]
		ai._visit_vault(hero, town, {"req": 3500})
		check(town["relic_stock"] == ["storm_shield"], "what the next building costs is not spent on relics")


func test_casts_map_powers() -> void:
	# A march power: the goal lies three points past today's march.
	for lv in ["hard", "normal"]:
		var gs := new_game("sororitas", "orks", lv)
		var hero: Dictionary = gs.heroes_of(0)[0]
		hero["powers"].append("hand_of_the_emperor")
		hero["pp"] = Powers.max_points(hero)
		var ai := AIPlayer.new(gs, 0)
		ai._main_id = -1   # not the army's leader: it may spend every point
		var left: int = hero["move_left"]
		var goal := Vector2i(9, 9)
		var step := ai._cast_for(hero, {"cell": goal}, {goal: left + 3})
		if lv == "normal":
			check(step.is_empty() and int(hero["move_left"]) == left, "normal casts no map power")
			continue
		check(step.get("kind", "") == "power" and step.get("power", "") == "hand_of_the_emperor", "hard casts the march power for a goal just out of reach")
		check(int(hero["move_left"]) == left + 6, "and marches further today")
		check(ai._cast_for(hero, {"cell": goal}, {goal: left + 40}).is_empty(), "not twice a day, and not for a goal still out of reach")
		hero["cast_today"] = []
		check(ai._cast_for(hero, {"cell": goal}, {goal: 4}).is_empty(), "and not for a goal within today's march")
		ai._main_id = hero["id"]
		hero["pp"] = Powers.cost("hand_of_the_emperor")
		check(ai._cast_for(hero, {"cell": goal}, {goal: int(hero["move_left"]) + 3}).is_empty(), "the army's leader keeps points for battle")
	# A teleport: the Weirdboy jumps towards a far goal.
	var gs := new_game("orks", "space_marines", "hard")
	var town: Dictionary = gs.towns_of(0)[0]
	gs.heroes_of(0)[0]["pos"] = spot_near(gs, town["pos"], 2)
	gs.player(0)["res"]["req"] = 9000
	check(gs.hire_hero(town, "weirdboy") == "", "a Weirdboy is hired")
	var boy: Dictionary = gs.hero_at(town["pos"])
	boy["skills"]["psychic_mastery"] = 2
	boy["powers"].append("da_jump")
	boy["pp"] = Powers.max_points(boy)
	boy["move_left"] = 18
	reveal_all(gs, 0)
	var ai := AIPlayer.new(gs, 0)
	ai._main_id = -1
	ai._look()
	var from: Vector2i = boy["pos"]
	var goal: Vector2i = gs.towns_of(1)[0]["pos"]
	var dist: Dictionary = ai._flood(from, ai._stops)["dist"]
	var before: int = dist[goal]
	var step := ai._cast_for(boy, {"cell": goal}, dist)
	check(step.get("kind", "") == "power" and step.get("power", "") == "da_jump" and step["to"] == boy["pos"], "hard steps through Da Jump towards a far goal")
	check(boy["pos"] != from and Hex.distance(from, boy["pos"]) <= 9, "it lands within the power's range")
	var after: int = ai._flood(boy["pos"], ai._stops)["dist"][goal]
	check(after <= before - int(ai.val["teleport_min_gain"]), "and the march to the goal is shorter by a good part of a day (%d to %d)" % [before, after])
	check(gs.hero_at(boy["pos"]) == boy and gs.town_at(boy["pos"]) == null and gs.object_at(boy["pos"]) == null, "on a free hex")
	# In whole turns: the powers are used and nothing breaks.
	var cast := 0
	for seed in 3:
		var g := GameState.new_game("ember_reach", [{"name": "Red", "faction": "orks", "ai": "hard"}, {"name": "Blue", "faction": "sororitas", "ai": "hard"}], 40 + seed)
		while not g.is_game_over() and int(g.data["day"]) <= 30:
			var turn := AIPlayer.new(g, g.current_index())
			turn.start_turn()
			while true:
				var st := turn.next_step()
				if st.is_empty():
					break
				if st["kind"] == "power":
					cast += 1
				elif st["kind"] == "battle":
					turn.battle_done(st["battle"], AutoResolver.new().resolve_now(st["battle"]))
			if not g.is_game_over():
				g.end_turn()
	check(cast > 0, "in three games between hard computers map powers are cast (%d times)" % cast)


func test_speaks_to_people() -> void:
	# Player 0 is a person; the computer (player 1) takes a site of theirs.
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "orks", "ai": "normal"}], 77)
	var site = null
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"]).get("kind", "")) == "site" and not GameState.is_guarded(o):
			site = o
			break
	if site == null:
		for o in gs.data["objects"]:
			if String(GameData.object_def(o["type"]).get("kind", "")) == "site":
				site = o
				o["guards"] = []
				break
	check(site != null, "the map has a site")
	site["owner"] = 0
	var ork: Dictionary = gs.heroes_of(1)[0]
	gs.end_turn()
	var ai := AIPlayer.new(gs, 1)
	gs.take_news(0)
	site["owner"] = 1
	ai._after_move(ork, site, 0)
	var news: Array = gs.take_news(0)
	check(news.size() == 1 and String(news[0]).contains("has seized your") and String(news[0]).contains("\""), "a person reads who took their site, and a line in the taker's voice")
	check(String(news[0]).contains(String(GameData.object_def(site["type"])["name"])) and not String(news[0]).contains("{"), "the line names the place")
	check(ai.take_said() != "" and ai.take_said() == "", "the screen is handed the line once")
	# It says so when it sets out for their stronghold, once a week.
	var home: Dictionary = gs.towns_of(0)[0]
	ai._announce(ork, {"town_id": home["id"]})
	ai._announce(ork, {"town_id": home["id"]})
	news = gs.take_news(0)
	check(news.size() == 1 and String(news[0]).contains("marches on your %s" % home["name"]) and String(news[0]).contains("\""), "a person is told once that it marches on their stronghold")
	gs.data["day"] = int(gs.data["day"]) + 7
	ai._announce(ork, {"town_id": home["id"]})
	check(gs.take_news(0).size() == 1, "and again a week later")
	# A line after a battle it won against a person.
	var loser: Dictionary = gs.heroes_of(0)[0]
	var fight := gs._field_battle(ork, loser, true)
	loser["alive"] = false
	ai._gloat(fight)
	news = gs.take_news(0)
	check(news.size() == 1 and String(news[0]).begins_with(String(ork["name"])) and String(news[0]).contains(String(loser["name"])), "the victor has a word for the person it beat")
	check(ai.take_said() != "" and ai.take_said() == "", "and the screen can show it beside that hero at once")
	loser["alive"] = true
	ai._gloat(fight)
	check(gs.take_news(0).is_empty(), "and none when the person's hero still stands")
	# Between two computers nothing is said: only the plain fact is noted.
	var g2 := new_game("space_marines", "orks")
	var ai2 := AIPlayer.new(g2, 1)
	ai2._tell(0, "A fact.", "site", {"site": "Manufactorum"})
	ai2._announce(g2.heroes_of(1)[0], {"town_id": g2.towns_of(0)[0]["id"]})
	check(g2.take_news(0) == ["A fact."] and ai2.take_said() == "", "a computer is not spoken to")


func test_new_content_is_handled() -> void:
	# A kind of map object and a building this code has never heard of.
	GameData.world["objects"]["test_gate"] = {"kind": "portal", "name": "Strange Gate", "text": ""}
	GameData.world["buildings"]["test_hall"] = {"name": "Strange Hall", "text": "", "cost": {"req": 100}}
	var gs := new_game("space_marines", "orks")
	var home: Dictionary = gs.towns_of(0)[0]
	var cell := spot_near(gs, home["pos"], 2)
	# The map's own places are worth more than one unknown visit; take them away, so
	# that the unknown gate is the thing to do.
	gs.data["objects"] = []
	var gate := {"id": gs._new_id(), "type": "test_gate", "pos": cell, "owner": -1, "cleared": false, "visited": []}
	gs.data["objects"].append(gate)
	gs.update_explored(0)
	var ai := AIPlayer.play_turn(gs)
	check(ai.is_finished(), "the turn ends with unknown content on the map")
	var tried: Dictionary = gs.player(0)["ai_mem"]["tried"]
	for _d in 14:
		if not tried.is_empty():
			break
		gs.end_turn()
		gs.end_turn()
		ai = AIPlayer.play_turn(gs)
	check(not tried.is_empty(), "a hero visits the unknown object within two weeks")
	for h in gs.heroes_of(0):
		if tried.has("%d:%d" % [gate["id"], h["id"]]):
			check(ai._object_worth(h, gate) == 0.0, "and that hero does not go back")
	var built := false
	for _d in 30:
		gs.end_turn()
		gs.end_turn()
		AIPlayer.play_turn(gs)
		if home["buildings"].has("test_hall") or gs.is_game_over():
			built = home["buildings"].has("test_hall")
			break
	check(built, "an unknown building is built in its turn")
	GameData.world["objects"].erase("test_gate")
	GameData.world["buildings"].erase("test_hall")


func test_whole_games_every_faction() -> void:
	var factions := GameData.faction_ids()
	var decided := 0
	var slowest := 0
	for g in factions.size():
		var gs := new_game(factions[g], factions[(g + 1) % factions.size()], "normal", "normal", 300 + g)
		slowest = maxi(slowest, play(gs, 90, "%s against %s" % [factions[g], factions[(g + 1) % factions.size()]]))
		if gs.is_game_over():
			decided += 1
		var levels := 0
		for h in gs.data["heroes"]:
			levels = maxi(levels, int(h["level"]))
		check(levels >= 2, "game %d: a hero gained a level" % g)
	check(decided >= factions.size() - 1, "computer players finish their games (%d of %d decided by day 90)" % [decided, factions.size()])
	check(slowest < 3000, "no turn takes seconds (slowest %d ms)" % slowest)


func test_hard_beats_easy() -> void:
	# Hard moves second, so going first does not help it.
	var wins := 0
	for g in 3:
		var factions := GameData.faction_ids()
		var gs := new_game(factions[g], factions[g + 1], "easy", "hard", 500 + g)
		play(gs, 120, "easy against hard")
		if gs.is_game_over() and int(gs.data["winner"]) == 1:
			wins += 1
	check(wins == 3, "hard wins every game against easy (%d of 3)" % wins)


## Records who fought whom, then resolves the battle as usual.
class WatchingResolver extends AutoResolver:
	var fights: Array = []

	func resolve_now(battle: Dictionary) -> Dictionary:
		fights.append([int(battle["attacker"]["player"]), int(battle["defender"]["player"])])
		return super.resolve_now(battle)


## Four computers, two against two on the Four Spires (decision 0029): allies never
## fight each other, and the game ends with one whole team as the winners.
func test_teams_play_together() -> void:
	var setups: Array = []
	var factions := GameData.faction_ids()
	for i in 4:
		setups.append({"name": "P%d" % i, "faction": factions[i], "ai": "normal", "seat": i, "team": 100 + int(i / 2)})
	var gs := GameState.new_game("four_spires", setups, 21)
	var watch := WatchingResolver.new()
	while not gs.is_game_over() and int(gs.data["day"]) <= 80:
		AIPlayer.play_turn(gs, watch)
		if gs.is_game_over():
			break
		gs.end_turn()
	var friendly := watch.fights.filter(func(f): return f[1] >= 0 and gs.allied(f[0], f[1]))
	check(friendly.is_empty(), "allies never fight each other (%d of %d battles)" % [friendly.size(), watch.fights.size()])
	check(watch.fights.any(func(f): return f[1] >= 0), "the teams do fight")
	check(gs.is_game_over(), "the war is decided by day 80 (day %d)" % int(gs.data["day"]))
	if gs.is_game_over():
		var w: Array = gs.data["winners"]
		check(w == [0, 1] or w == [2, 3], "one whole team wins (%s)" % str(w))
	# The screen keeps one view when the people at the PC are all allies.
	gs.data["players"][0]["ai"] = ""
	gs.data["players"][1]["ai"] = ""
	for p in gs.data["players"]:
		p["alive"] = true
	check(AIPlayer.watcher(gs) == 0, "two allied people share one view")
	gs.data["players"][2]["ai"] = ""
	check(AIPlayer.watcher(gs) == -1, "people on both teams do not")


## A computer whose seasoned hero is attacked by a far stronger army runs home before
## battle is joined, and loses only the army (decision 0029).
func test_retreats_before_a_hopeless_battle() -> void:
	var gs := new_game("space_marines", "chaos", "normal", "normal", 77)
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	a["pos"] = spot_near(gs, Vector2i(14, 10), 3)
	d["pos"] = spot_near(gs, a["pos"], 1)
	a["army"] = [{"unit": "terminators", "count": 30}, {"unit": "tactical_marines", "count": 30}]
	d["army"] = [{"unit": "cultists", "count": 10}]
	d["level"] = 4
	d["xp"] = HeroStats.xp_for_level(4)
	var b := gs._field_battle(a, d)
	var fled := AIPlayer.pre_battle_retreat(gs, b)
	check(fled.get("retreat", "") == "defender", "the beaten computer runs")
	if not fled.is_empty():
		gs.finish_battle(b, fled)
		check(d["alive"] and d["pos"] == gs.towns_of(1)[0]["pos"] and d["army"].is_empty(), "its hero is home, without the army")
	d["level"] = 1
	d["xp"] = 0
	check(AIPlayer.pre_battle_retreat(gs, gs._field_battle(a, d)).is_empty(), "a fresh hero stands")
	d["level"] = 4
	d["army"] = a["army"].duplicate(true)
	d["pos"] = spot_near(gs, a["pos"], 1)
	check(AIPlayer.pre_battle_retreat(gs, gs._field_battle(a, d)).is_empty(), "in an even fight it stands")
	d["army"] = [{"unit": "cultists", "count": 10}]
	gs.data["players"][1]["ai"] = ""
	check(AIPlayer.pre_battle_retreat(gs, gs._field_battle(a, d)).is_empty(), "a person is asked instead")
