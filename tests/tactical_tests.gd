extends SceneTree
## Rules tests for battles played on the hex battlefield (scripts/core/tactical_battle.gd,
## battle_ai.gd, tactical_resolver.gd). Headless:
##   godot --headless --path . -s res://tests/tactical_tests.gd
## Exits with code 1 if any test fails.

var _failures: Array = []
var _checks := 0
var _current := ""


func _initialize() -> void:
	GameData.ensure_loaded()
	var tests := [
		"test_deployment",
		"test_turn_order_wait_and_defend",
		"test_moving",
		"test_jump_troops",
		"test_shooting_and_range",
		"test_weapons_reach",
		"test_cover",
		"test_objectives",
		"test_line_of_sight",
		"test_ai_and_the_ground",
		"test_fire_on_the_move",
		"test_ai_walks_into_its_weapons_reach",
		"test_ai_gathers_blades_beyond_the_guns",
		"test_a_quiet_battle_is_fought_out",
		"test_a_line_holds_only_while_its_guns_tell",
		"test_engaged_shooters",
		"test_overwatch",
		"test_tending",
		"test_a_captain_among_his_men",
		"test_teleport_strike",
		"test_indirect_fire",
		"test_infiltrators",
		"test_for_the_chapter",
		"test_shock_assault",
		"test_chosen_marauders",
		"test_braced_guns",
		"test_dark_pacts",
		"test_chance_for_glory",
		"test_oath_of_moment",
		"test_mental_fortress",
		"test_rod_and_null_rod",
		"test_miracle_dice",
		"test_waaagh",
		"test_righteous_paragons",
		"test_get_da_good_bitz",
		"test_da_boss_ladz",
		"test_chaos_icon",
		"test_combat_squads",
		"test_rapid_fire",
		"test_target_elimination",
		"test_assault_ramp",
		"test_full_throttle",
		"test_piston_brutality",
		"test_shooty_power_trip",
		"test_thievin_scavengers",
		"test_defenders_of_the_faith",
		"test_impetuous_fervour",
		"test_storm_of_retribution",
		"test_sworn_protectors",
		"test_wisdom_of_the_ancients",
		"test_for_the_dark_gods",
		"test_terrifying_assault",
		"test_dark_ascension",
		"test_the_defiler",
		"test_gates_through_the_warp",
		"test_smokescreen",
		"test_cursed_earth_stays",
		"test_vortex_stays_and_drifts",
		"test_holy_fire_stays",
		"test_hallowed_ground",
		"test_tellyporta",
		"test_dark_obscuration",
		"test_melee_charge_and_return_blow",
		"test_hero_power",
		"test_bonuses_and_wards",
		"test_powers_cost_points",
		"test_blessings_and_curses",
		"test_the_fallen_are_raised",
		"test_a_power_can_kick_back_or_end_the_battle",
		"test_illegal_orders_change_nothing",
		"test_result_fits_the_contract",
		"test_events_replay_to_the_result",
		"test_same_seed_same_battle",
		"test_round_limit_routs_the_weaker_side",
		"test_both_sides_falling_together",
		"test_siege_wall",
		"test_lair_without_a_hero",
		"test_ai_gives_legal_orders_and_finishes",
		"test_ai_casts_when_the_hero_has_no_blow_to_give",
		"test_ai_keeps_a_hero_with_troops_out_of_harm",
		"test_ai_does_not_hold_still_under_fire",
		"test_played_result_applies_to_the_map",
		"test_neutral_bosses",
		"test_retreat",
		"test_new_power_kinds",
		"test_power_aims_and_extra_turns",
	]
	for t in tests:
		_current = t
		call(t)
	print("")
	if _failures.is_empty():
		print("ALL TACTICAL TESTS PASSED (%d checks in %d tests)" % [_checks, tests.size()])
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


# --- Helpers -------------------------------------------------------------------------

func battle_of(att: Array, def: Array, att_hero = null, def_hero = null, seed := 7, context := "field") -> Dictionary:
	return {
		"context": context, "seed": seed,
		"attacker": {"player": 0, "hero": att_hero, "stacks": att.duplicate(true), "defense_bonus": 0},
		"defender": {"player": 1, "hero": def_hero, "stacks": def.duplicate(true), "defense_bonus": 0},
	}


func skirmish(stage := 1, seed := 11, a := "librarian", b := "warboss") -> Dictionary:
	var sides: Array = []
	for cls in [a, b]:
		var f: String = GameData.hero_classes[cls]["faction"]
		sides.append({"name": GameData.factions[f]["name"], "faction": f, "hero_class": cls, "subfaction": GameData.subfaction_ids(f)[0]})
	return Balance.skirmish(sides, stage, seed)


## Marks a side's Waaagh! (decision 0070) as called and long over, for tests of an
## ordinary round. Tests only.
func spend_waaagh(tb: TacticalBattle, side_key: String) -> void:
	tb._waaagh[side_key] = 1000


## Marks a side's Oath of Moment (decision 0071) as sworn for the round that is on, for
## tests that ask the battle AI for one order of Space Marines. Tests only.
func spend_oath(tb: TacticalBattle, side_key: String) -> void:
	tb._oath[side_key] = tb.round_no


## The side holds no Miracle die (decision 0072), for tests that ask the battle AI for
## a plain order of the Sororitas.
func spend_miracles(tb: TacticalBattle, side_key: String) -> void:
	tb._miracles[side_key] = 0


## Stands a unit on a hex, whatever the rules of movement say. Tests only.
func put(tb: TacticalBattle, u: Dictionary, cell: Vector2i) -> void:
	tb._occ.erase(u["cell"])
	u["cell"] = cell
	tb._occ[cell] = u["uid"]
	tb._refresh_auras()   # as the rules do whenever anyone moves (decision 0066)


func stack(tb: TacticalBattle, side: String, unit_id: String) -> Dictionary:
	for u in tb.sides[side]:
		if not u["is_hero"] and u["unit"] == unit_id:
			return u
	return {}


func hero(tb: TacticalBattle, side: String) -> Dictionary:
	for u in tb.sides[side]:
		if u["is_hero"]:
			return u
	return {}


## Lets every unit before `u` in the order hold its ground, so `u` is the one to act.
func bring_up(tb: TacticalBattle, u: Dictionary) -> void:
	var guard := 0
	while not tb.over and tb.active()["uid"] != u["uid"] and guard < 100:
		guard += 1
		tb.act({"type": "defend"})


## A bare field: no obstacles and no objectives, for tests about something else.
func clear_obstacles(tb: TacticalBattle) -> void:
	tb.obstacles.clear()
	tb.objectives.clear()


## Infiltrators (decision 0068): Scouts begin the battle before their line.
func test_infiltrators() -> void:
	var ahead := int(TacticalBattle.trait_info("infiltrate").get("ahead", 0))
	check(ahead > 0 and TacticalBattle.unit_traits("scouts").has("infiltrate"), "the data sends the Scouts ahead of their line (%d columns)" % ahead)
	var army := [{"unit": "scouts", "count": 20}, {"unit": "tactical_marines", "count": 10}, {"unit": "terminators", "count": 3}]
	var tb := TacticalBattle.new(battle_of(army, [{"unit": "scouts", "count": 20}, {"unit": "boyz", "count": 20}]))
	var front := tb.deploy_in() + 1
	var mine := stack(tb, "attacker", "scouts")
	var theirs := stack(tb, "defender", "scouts")
	check(mine["cell"].x == front + ahead, "the attacker's Scouts begin %d columns before their front rank (column %d)" % [ahead, mine["cell"].x])
	check(theirs["cell"].x == tb.cols - 1 - front - ahead, "and the defender's the same from their side (column %d)" % theirs["cell"].x)
	check(mine["cell"].x < tb.cols / 2 and theirs["cell"].x > tb.cols / 2, "both short of the middle column")
	check(not tb.obstacles.has(mine["cell"]) and not tb.obstacles.has(theirs["cell"]) and tb.unit_at(mine["cell"])["uid"] == mine["uid"], "on free ground the field knows of")
	check(stack(tb, "attacker", "tactical_marines")["cell"].x == tb.deploy_in() and stack(tb, "attacker", "terminators")["cell"].x == front, "the rest of the line stands where it always did")
	var placed: Array = tb.take_events()[0]["units"]
	check(placed.any(func(p): return p.get("cell", Vector2i(-1, -1)) == mine["cell"]), "the first event places them there")
	var siege := TacticalBattle.new(battle_of(army, [{"unit": "cultists", "count": 10}], null, null, 7, "siege"))
	check(stack(siege, "attacker", "scouts")["cell"].x <= 1, "a siege keeps the Scouts in their line (column %d)" % stack(siege, "attacker", "scouts")["cell"].x)
	var lair := TacticalBattle.new(battle_of(army, [{"unit": "plague_zombies", "count": 10}], null, null, 7, "lair"))
	check(stack(lair, "attacker", "scouts")["cell"].x == lair.deploy_in() + 1 + ahead, "before a lair they go ahead as in the open")


## For the Chapter! (decision 0068): Hellblasters a shot fells fire once more as they fall,
## where no ordinary answer comes.
func test_for_the_chapter() -> void:
	var pct := float(TacticalBattle.trait_info("last_shot").get("pct", 0))
	check(pct > 0.0 and pct < 100.0 and TacticalBattle.unit_traits("hellblasters").has("last_shot"), "the data gives the Hellblasters their last shot (%d%% of the fallen)" % int(pct))
	var tb := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 10}, {"unit": "battle_sisters", "count": 120}], [{"unit": "hellblasters", "count": 6}]))
	clear_obstacles(tb)
	var heavy := stack(tb, "attacker", "retributors")
	var line := stack(tb, "attacker", "battle_sisters")
	var hb := stack(tb, "defender", "hellblasters")
	put(tb, heavy, Vector2i(2, 2))
	put(tb, line, Vector2i(3, 6))
	put(tb, hb, Vector2i(7, 4))
	bring_up(tb, heavy)
	# The first shot of the round: the stack stands and answers in the ordinary way.
	var fc := tb.forecast(heavy, hb, true, heavy["cell"])
	check(fc["back"] and not fc["fallen"], "a shot the stack answers itself draws no last shot (%s)" % str(fc))
	tb.take_events()
	tb.act({"type": "shoot", "target": hb["uid"]})
	var ev: Array = tb.take_events()
	check(ev.any(func(e): return e["t"] == "back" and not e.get("last_shot", false)) and not ev.any(func(e): return e.get("last_shot", false)), "it fires back as any gun does")
	# The second shot of the round: no answer left, so the fallen fire.
	if tb.over or line["total_hp"] <= 0 or hb["total_hp"] <= 0:
		check(false, "the test's armies still stand")
		return
	bring_up(tb, line)
	var fc2 := tb.forecast(line, hb, true, line["cell"])
	check(not fc2["back"] and fc2["fallen"] and int(fc2["fallen_max"]) > 0, "a second shot in the round is answered by the fallen alone (%s)" % str(fc2))
	var before := int(line["total_hp"])
	tb.take_events()
	tb.act({"type": "shoot", "target": hb["uid"]})
	ev = tb.take_events()
	var hit: Dictionary = ev.filter(func(e): return e["t"] == "hit")[0]
	var last: Array = ev.filter(func(e): return e["t"] == "back" and e.get("last_shot", false))
	check(int(hit["slain"]) > 0 and hit.get("last_shot", false) and last.size() == 1, "the shot fells some and they fire as they fall (%d slain)" % int(hit["slain"]))
	if last.size() == 1:
		var dmg := int(last[0]["dmg"])
		check(dmg > 0 and int(line["total_hp"]) == before - dmg and last[0]["ranged"] and not last[0]["fell"], "their fire lands on whoever shot them (%d)" % dmg)
		var ghost := tb._fallen_of(hb, int(hit["slain"]))
		check(int(ghost["count"]) == maxi(1, int(round(int(hit["slain"]) * pct / 100.0))), "two in three of the fallen fire (%d of %d)" % [int(ghost["count"]), int(hit["slain"])])
		check(dmg >= int(fc2["fallen_min"]) and dmg <= int(fc2["fallen_max"]), "as the forecast said (%d in %d-%d)" % [dmg, int(fc2["fallen_min"]), int(fc2["fallen_max"])])
	# A shot that destroys the stack: it stands for its last shot, then falls.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "exorcist", "count": 6}], [{"unit": "hellblasters", "count": 2}]))
	clear_obstacles(tb2)
	var organ := stack(tb2, "attacker", "exorcist")
	var hb2 := stack(tb2, "defender", "hellblasters")
	put(tb2, organ, Vector2i(2, 4))
	put(tb2, hb2, Vector2i(7, 4))
	bring_up(tb2, organ)
	var fc3 := tb2.forecast(organ, hb2, true, organ["cell"])
	check(int(fc3["min"]) >= int(hb2["total_hp"]) and not fc3["back"] and fc3["fallen"], "a shot that destroys them is forecast with their last shot (%s)" % str(fc3))
	tb2.take_events()
	tb2.act({"type": "shoot", "target": hb2["uid"]})
	ev = tb2.take_events()
	var fell: Array = ev.filter(func(e): return e["t"] == "back" and e.get("last_shot", false))
	check(hb2["total_hp"] <= 0 and fell.size() == 1 and fell[0]["fell"] and int(fell[0]["dmg"]) > 0, "destroyed, they still fire once (%s)" % str(fell))
	# A shield soaks a shot before anyone falls: the forecast counts no fallen behind it.
	var tb4 := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 150}], [{"unit": "hellblasters", "count": 6}]))
	clear_obstacles(tb4)
	var sis4 := stack(tb4, "attacker", "battle_sisters")
	var hb4 := stack(tb4, "defender", "hellblasters")
	put(tb4, sis4, Vector2i(3, 4))
	put(tb4, hb4, Vector2i(7, 4))
	bring_up(tb4, sis4)
	hb4["retaliated"] = true
	var bare := tb4.forecast(sis4, hb4, true, sis4["cell"])
	check(int(bare["slain_max"]) > 0 and bare["fallen"], "the test's shot fells Hellblasters who have no answer left (%s)" % str(bare))
	hb4["shield"] = int(bare["max"])
	var held := tb4.forecast(sis4, hb4, true, sis4["cell"])
	check(int(held["slain_max"]) == 0 and not held["fallen"] and int(held["fallen_max"]) == 0, "a shield that soaks the whole shot leaves nobody to fire as they fall (%s)" % str(held))
	tb4.take_events()
	tb4.act({"type": "shoot", "target": hb4["uid"]})
	ev = tb4.take_events()
	check(int(hb4["count"]) == 6 and not ev.any(func(e): return e.get("last_shot", false)), "and none do")
	# A blow hand to hand fells them without it, and other troops have no such shot.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "nobz", "count": 12}, {"unit": "killa_kans", "count": 6}], [{"unit": "hellblasters", "count": 4}, {"unit": "retributors", "count": 10}]))
	clear_obstacles(tb3)
	var nobz := stack(tb3, "attacker", "nobz")
	var hb3 := stack(tb3, "defender", "hellblasters")
	var ret3 := stack(tb3, "defender", "retributors")
	put(tb3, nobz, Vector2i(6, 4))
	put(tb3, hb3, Vector2i(7, 4))
	put(tb3, ret3, Vector2i(11, 0))
	bring_up(tb3, nobz)
	tb3.take_events()
	tb3.act({"type": "attack", "target": hb3["uid"], "from": nobz["cell"]})
	check(not tb3.take_events().any(func(e): return e.get("last_shot", false)), "cut down hand to hand, they fire no last shot")
	ret3["retaliated"] = true
	var shooter: Dictionary = stack(tb3, "attacker", "killa_kans")
	if not shooter.is_empty():
		check(not tb3.forecast(shooter, ret3, true, shooter["cell"])["fallen"], "troops without the trait have no last shot")


## Shock Assault (decision 0068): Assault Intercessors strike harder at an objective.
func test_shock_assault() -> void:
	var pct := int(TacticalBattle.trait_info("shock_assault").get("pct", 0))
	check(pct > 0 and TacticalBattle.unit_traits("assault_intercessors").has("shock_assault"), "the data gives the Assault Intercessors Shock Assault (+%d%%)" % pct)
	var tb := TacticalBattle.new(battle_of([{"unit": "assault_intercessors", "count": 10}], [{"unit": "boyz", "count": 40}, {"unit": "nobz", "count": 10}]))
	clear_obstacles(tb)
	var ai := stack(tb, "attacker", "assault_intercessors")
	var boyz := stack(tb, "defender", "boyz")
	var nobz := stack(tb, "defender", "nobz")
	put(tb, ai, Vector2i(5, 4))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, nobz, Vector2i(12, 0))
	bring_up(tb, ai)
	var plain := tb.forecast(ai, boyz, false, ai["cell"])
	check(int(plain["shock"]) == 0 and not tb.near_objective(boyz["cell"]), "away from any objective a blow is an ordinary blow")
	tb.objectives[boyz["cell"]] = "defender"
	var on := tb.forecast(ai, boyz, false, ai["cell"])
	check(int(on["shock"]) == pct and int(on["min"]) > int(plain["min"]) and absf(float(on["max"]) / float(plain["max"]) - (1.0 + pct / 100.0)) < 0.03, "an enemy on an objective takes %d%% more (%d-%d against %d-%d)" % [pct, int(on["min"]), int(on["max"]), int(plain["min"]), int(plain["max"])])
	check(is_equal_approx(float(on["mult"]), float(plain["mult"])), "the blow's own share is told apart from it")
	tb.objectives.clear()
	tb.objectives[Vector2i(7, 4)] = ""
	check(int(tb.forecast(ai, boyz, false, ai["cell"])["shock"]) == pct, "and so does an enemy next to one")
	check(is_equal_approx(tb.shock_mult(boyz, ai["cell"]), 1.0) and int(tb.forecast(ai, nobz, false, ai["cell"])["shock"]) == 0, "other troops, and blows at enemies elsewhere, gain nothing")
	tb.take_events()
	tb.act({"type": "attack", "target": boyz["uid"], "from": ai["cell"]})
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("shock", false) and int(hits[0]["dmg"]) >= int(on["min"]) and int(hits[0]["dmg"]) <= int(on["max"]), "the blow lands as forecast and says so (%s)" % str(hits))
	# Their blow back at an enemy who strikes them from an objective is a shock assault too.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 10}], [{"unit": "assault_intercessors", "count": 20}]))
	clear_obstacles(tb2)
	var b2 := stack(tb2, "attacker", "boyz")
	var ai2 := stack(tb2, "defender", "assault_intercessors")
	put(tb2, b2, Vector2i(6, 4))
	put(tb2, ai2, Vector2i(7, 4))
	bring_up(tb2, b2)
	var back_plain := int(tb2.forecast(b2, ai2, false, b2["cell"])["back_max"])
	tb2.objectives[b2["cell"]] = "attacker"
	var back_on := int(tb2.forecast(b2, ai2, false, b2["cell"])["back_max"])
	check(back_on > back_plain, "their blow back at a striker who stands on an objective is stronger (%d against %d)" % [back_on, back_plain])


## Chosen Marauders (decision 0068): the Chosen walk out of a fight and fire.
func test_chosen_marauders() -> void:
	check(TacticalBattle.unit_traits("chosen").has("marauders"), "the data makes the Chosen marauders")
	var tb := TacticalBattle.new(battle_of([{"unit": "chosen", "count": 8}, {"unit": "havocs", "count": 6}], [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 30}]))
	clear_obstacles(tb)
	var chosen := stack(tb, "attacker", "chosen")
	var havocs := stack(tb, "attacker", "havocs")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, chosen, Vector2i(5, 4))
	put(tb, havocs, Vector2i(5, 5))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, stack(tb, "defender", "gretchin"), Vector2i(12, 8))
	check(Hex.distance(havocs["cell"], boyz["cell"]) == 1, "the test stands both stacks next to the Boyz")
	bring_up(tb, chosen)
	check(tb.engaged(chosen) and not tb.can_shoot(chosen) and tb.fires_on_the_move(chosen), "in a fight they cannot fire where they stand, but they may walk and fire")
	var cells: Array = tb.fire_cells(chosen, boyz, tb.reach(chosen))
	check(not cells.is_empty() and cells.all(func(c): return not tb._foe_beside(c, "attacker") and Hex.distance(c, boyz["cell"]) <= tb.range_of(chosen)), "from free hexes with no enemy beside them, within their reach (%d hexes)" % cells.size())
	check(tb.can({"type": "shoot", "target": boyz["uid"]}) != "", "a shot from inside the fight is refused (%s)" % tb.can({"type": "shoot", "target": boyz["uid"]}))
	if cells.is_empty():
		return
	var a := BattleAI.choose(tb, chosen)
	check(tb.can(a) == "", "the battle AI gives the Chosen a lawful order in a fight (%s)" % str(a))
	var from: Vector2i = cells[0]
	check(tb.can({"type": "shoot", "target": boyz["uid"], "from": from}) == "", "walking out first, the shot is lawful (%s)" % tb.can({"type": "shoot", "target": boyz["uid"], "from": from}))
	var hp := int(boyz["total_hp"])
	tb.take_events()
	tb.act({"type": "shoot", "target": boyz["uid"], "from": from})
	var ev: Array = tb.take_events()
	check(chosen["cell"] == from and int(boyz["total_hp"]) < hp and ev.any(func(e): return e["t"] == "move") and ev.any(func(e): return e["t"] == "hit" and e["ranged"]), "they step out and fire")
	# Guns they walk away from are free to answer: the forecast says so before the walk.
	for pinned in [false, true]:
		var tb2 := TacticalBattle.new(battle_of([{"unit": "chosen", "count": 8}, {"unit": "possessed", "count": 6}], [{"unit": "battle_sisters", "count": 60}, {"unit": "gretchin", "count": 30}]))
		clear_obstacles(tb2)
		var ch2 := stack(tb2, "attacker", "chosen")
		var sis := stack(tb2, "defender", "battle_sisters")
		put(tb2, ch2, Vector2i(5, 4))
		put(tb2, sis, Vector2i(6, 4))
		put(tb2, stack(tb2, "attacker", "possessed"), Vector2i(6, 5) if pinned else Vector2i(0, 8))
		put(tb2, stack(tb2, "defender", "gretchin"), Vector2i(12, 8))
		bring_up(tb2, ch2)
		var out2: Array = tb2.fire_cells(ch2, sis, tb2.reach(ch2))
		if out2.is_empty() or tb2.engaged(sis) != true:
			check(false, "the test's Chosen stand in a fight with the Sisters and have a hex to walk out to")
			continue
		var fc := tb2.forecast(ch2, sis, true, out2[0])
		tb2.take_events()
		tb2.act({"type": "shoot", "target": sis["uid"], "from": out2[0]})
		var answered: bool = tb2.take_events().any(func(e): return e["t"] == "back" and e["ranged"])
		if pinned:
			check(not fc["back"] and not answered, "Sisters another stack still pins fire nothing back, as the forecast said (%s)" % str(fc))
		else:
			check(fc["back"] and int(fc["back_max"]) > 0 and answered, "Sisters the Chosen walk away from fire back, as the forecast said (%s, answered %s)" % [str(fc), str(answered)])
	# Other shooters stay pinned.
	if not tb.over and havocs["total_hp"] > 0:
		bring_up(tb, havocs)
		if tb.engaged(havocs):
			var out: Array = tb.reach(havocs).keys().filter(func(c): return not tb._foe_beside(c, "attacker"))
			check(not tb.fires_on_the_move(havocs) and (out.is_empty() or tb.can({"type": "shoot", "target": boyz["uid"], "from": out[0]}) != ""), "Havocs in a fight cannot do the same")


## Braced guns (decision 0068): the Havocs' heavy weapons deal full damage at any distance.
func test_braced_guns() -> void:
	check(TacticalBattle.unit_traits("havocs").has("long_range"), "the data braces the Havocs' guns")
	var tb := TacticalBattle.new(battle_of([{"unit": "havocs", "count": 6}, {"unit": "chaos_marines", "count": 10}], [{"unit": "boyz", "count": 30}]))
	clear_obstacles(tb)
	var havocs := stack(tb, "attacker", "havocs")
	var line := stack(tb, "attacker", "chaos_marines")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, havocs, Vector2i(0, 4))
	put(tb, line, Vector2i(0, 6))
	put(tb, boyz, Vector2i(12, 4))
	check(Hex.distance(havocs["cell"], boyz["cell"]) > tb.range_of(havocs), "the test's target stands beyond the heavy weapons' reach")
	check(is_equal_approx(float(tb.forecast(havocs, boyz, true, havocs["cell"])["mult"]), 1.0), "the Havocs' shot is whole at any distance")
	check(is_equal_approx(float(tb.forecast(line, boyz, true, line["cell"])["mult"]), tb.rule("long_range_pct", 40) / 100.0), "the line's bolters lose their share beyond their reach")


## The Waaagh! (decision 0070): once a battle the Orks' side calls it, and until the
## round ends its stacks walk farther, strike harder hand to hand and take less.
## The Oath of Moment (decision 0071): once a round the Space Marines swear it against
## one enemy, and deal more damage to it until the round ends.
func test_oath_of_moment() -> void:
	var pct := int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0))
	check(pct > 0 and pct <= 50, "the data says what the oath adds (+%d%%)" % pct)
	for id in ["scouts", "tactical_marines", "terminators", "dreadnought", "intercessors", "assault_intercessors", "hellblasters", "land_raider"]:
		check(TacticalBattle.unit_traits(id).has("oath_of_moment"), "the Space Marines carry it: %s" % id)
	for id in ["battle_sisters", "boyz", "chaos_marines", "carnifex"]:
		check(not TacticalBattle.unit_traits(id).has("oath_of_moment"), "other armies do not: %s" % id)
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}, {"unit": "terminators", "count": 5}],
		[{"unit": "boyz", "count": 40}, {"unit": "nobz", "count": 10}], Balance.typical_hero("captain", 5), Balance.typical_hero("warboss", 5)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	var tacs := stack(tb, "attacker", "tactical_marines")
	var terms := stack(tb, "attacker", "terminators")
	var cap := hero(tb, "attacker")
	var boyz := stack(tb, "defender", "boyz")
	var nobz := stack(tb, "defender", "nobz")
	check(tb.has_trait(cap, "oath_of_moment") and tb.has_trait(hero(TacticalBattle.new(skirmish(1, 11, "librarian", "warboss")), "attacker"), "oath_of_moment"), "their Captain and their Librarian carry it too")
	put(tb, tacs, Vector2i(2, 4))
	put(tb, terms, Vector2i(6, 5))
	put(tb, cap, Vector2i(0, 8))   # beyond his aura's reach of both
	put(tb, boyz, Vector2i(7, 4))
	put(tb, nobz, Vector2i(7, 6))
	bring_up(tb, boyz)
	check(tb.can({"type": "oath", "target": tacs["uid"]}) != "", "Orks swear no oath")
	bring_up(tb, tacs)
	check(not tb.oath_sworn("attacker") and tb.oath_target("attacker").is_empty(), "no oath is sworn yet")
	check(tb.can({"type": "oath", "target": terms["uid"]}) != "" and tb.can({"type": "oath"}) != "", "an oath needs an enemy")
	var shot_plain := tb.forecast(tacs, boyz, true, tacs["cell"])
	var blow_plain := tb.forecast(terms, boyz, false, terms["cell"])
	var back_plain := tb.forecast(boyz, terms, false, boyz["cell"])
	var other_plain := tb.forecast(tacs, nobz, true, tacs["cell"])
	check(int(shot_plain["oath"]) == 0, "a forecast names no oath before it is sworn")
	tb.take_events()
	check(tb.act({"type": "oath", "target": boyz["uid"]}) == "", "the Tactical Marines swear it against the Boyz")
	var ev: Array = tb.take_events().filter(func(e): return e["t"] == "oath")
	check(ev.size() == 1 and ev[0]["side"] == "attacker" and ev[0]["to_side"] == "defender" and int(ev[0]["to"]) == int(boyz["index"]), "an event tells against whom (%s)" % str(ev))
	check(tb.active()["uid"] == tacs["uid"] and not tacs["acted"], "the stack that swore it still has its turn")
	check(tb.oath_sworn("attacker") and not tb.oath_sworn("defender") and tb.oath_target("attacker") == boyz, "it is sworn for the round, against the Boyz")
	check(tb.can({"type": "oath", "target": nobz["uid"]}) != "", "and no second one this round")
	var shot := tb.forecast(tacs, boyz, true, tacs["cell"])
	check(int(shot["oath"]) == pct and absi(int(shot["max"]) - int(round(int(shot_plain["max"]) * (100 + pct) / 100.0))) <= 1, "a shot at the sworn enemy deals %d%% more (%d against %d)" % [pct, int(shot["max"]), int(shot_plain["max"])])
	var blow := tb.forecast(terms, boyz, false, terms["cell"])
	check(int(blow["oath"]) == pct and absi(int(blow["max"]) - int(round(int(blow_plain["max"]) * (100 + pct) / 100.0))) <= 1, "and so does a blow (%d against %d)" % [int(blow["max"]), int(blow_plain["max"])])
	var back := tb.forecast(boyz, terms, false, boyz["cell"])
	check(int(back["back_max"]) > int(back_plain["back_max"]) and int(back["max"]) == int(back_plain["max"]), "the Marines answer the sworn enemy harder too; the enemy's own blow is as it was")
	var other_now := tb.forecast(tacs, nobz, true, tacs["cell"])
	check(int(other_now["oath"]) == 0 and int(other_now["max"]) == int(other_plain["max"]), "another enemy is shot at as before")
	tb.act({"type": "shoot", "target": boyz["uid"]})
	var hit: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(not hit.is_empty() and hit[0].get("oath", false), "and the shot is told as one of the oath")
	# It ends with the round, and may be sworn again in the next.
	var r := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no == r and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	if not tb.over:
		check(not tb.oath_sworn("attacker") and not boyz.get("sworn", false) and tb.oath_target("attacker").is_empty(), "the next round the oath is over")
		bring_up(tb, terms)
		check(tb.can({"type": "oath", "target": nobz["uid"]}) == "", "and a new one may be sworn")
		# The battle AI swears it where it adds most, then acts.
		var order := BattleAI.choose(tb, terms)
		check(String(order.get("type", "")) == "oath" and tb.can(order) == "", "the battle AI swears it first (%s)" % str(order))
		if String(order.get("type", "")) == "oath":
			tb.act(order)
			var next := BattleAI.choose(tb, terms)
			check(String(next.get("type", "")) != "oath" and tb.active()["uid"] == terms["uid"], "and then gives the stack its order (%s)" % str(next.get("type", "")))
	else:
		check(false, "the test's battle lasts into the next round")


## The Librarian's Mental Fortress (decision 0071): his troops near him take less
## damage, and so does he while he stands among them.
func test_mental_fortress() -> void:
	var aura: Dictionary = TacticalBattle.cfg().get("auras", {}).get("librarian", {})
	var ward := int(aura.get("ward", 0))
	var hexes := int(aura.get("reach", 0))
	check(ward > 0 and ward <= 40 and hexes >= 2 and bool(aura.get("self", false)), "the data says what the Librarian's presence wards off (%d%%, %d hexes)" % [ward, hexes])
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}, {"unit": "scouts", "count": 30}],
		[{"unit": "boyz", "count": 40}], Balance.typical_hero("librarian", 6), Balance.typical_hero("weirdboy", 6)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	var lib := hero(tb, "attacker")
	var weird := hero(tb, "defender")
	var tacs := stack(tb, "attacker", "tactical_marines")
	var scouts := stack(tb, "attacker", "scouts")
	var boyz := stack(tb, "defender", "boyz")
	check(int(lib["aura"]["ward"]) == ward and int(lib["aura"]["pct"]) == 0 and (weird.get("aura", {}) as Dictionary).is_empty(), "a Librarian's aura wards and adds no damage; a Weirdboy has none")
	put(tb, lib, Vector2i(2, 4))
	put(tb, tacs, Vector2i(2 + hexes, 4))
	put(tb, scouts, Vector2i(3 + hexes, 8))
	put(tb, boyz, Vector2i(9, 4))
	put(tb, weird, Vector2i(12, 4))
	check(int(tacs.get("aura_ward_pct", 0)) == ward, "troops within %d hexes of him are warded" % hexes)
	check(int(scouts.get("aura_ward_pct", 0)) == 0, "troops beyond are not")
	check(int(lib.get("aura_ward_pct", 0)) == ward, "he is warded himself while one of his stacks stands that near")
	check(int(boyz.get("aura_ward_pct", 0)) == 0 and int(tacs.get("aura_pct", 0)) == 0, "the enemy is not, and nobody strikes harder for it")
	var blow := tb._span(boyz, tacs, 1.0)
	var blast := tb.power_damage(weird, TacticalBattle.WARP_BLAST, tacs)
	var at_lib := tb._span(boyz, lib, 1.0)
	put(tb, tacs, Vector2i(3 + hexes, 4))
	check(int(tacs.get("aura_ward_pct", 0)) == 0, "one hex farther the ward is gone")
	var blow_bare := tb._span(boyz, tacs, 1.0)
	var blast_bare := tb.power_damage(weird, TacticalBattle.WARP_BLAST, tacs)
	check(absi(int(blow["max"]) - int(round(int(blow_bare["max"]) * (100 - ward) / 100.0))) <= 1 and int(blow["max"]) < int(blow_bare["max"]), "a blow deals %d%% less to the warded (%d against %d)" % [ward, int(blow["max"]), int(blow_bare["max"])])
	check(absi(blast - int(round(blast_bare * (100 - ward) / 100.0))) <= 1 and blast < blast_bare, "and so does a warp blast (%d against %d)" % [blast, blast_bare])
	check(int(lib.get("aura_ward_pct", 0)) == 0, "with no stack near him the Librarian stands unwarded")
	var at_lib_bare := tb._span(boyz, lib, 1.0)
	check(int(at_lib["max"]) < int(at_lib_bare["max"]), "and takes the whole blow (%d against %d)" % [int(at_lib_bare["max"]), int(at_lib["max"])])
	put(tb, tacs, Vector2i(2 + hexes, 4))
	check(int(tacs.get("aura_ward_pct", 0)) == ward, "back within his reach they are warded again")
	# A forecast weighs what comes back where the blow is struck from, not where the stack stands now.
	put(tb, boyz, Vector2i(3 + hexes, 4))
	var held := tb.forecast(tacs, boyz, false, tacs["cell"])
	var left := tb.forecast(tacs, boyz, false, Vector2i(4 + hexes, 4))
	check(int(held["ward"]) == ward and not held["ward_lost"] and int(left["ward"]) == 0 and left["ward_lost"], "a forecast says whether the blow is struck from inside the ward")
	check(int(held["back_max"]) > 0 and int(held["back_max"]) < int(left["back_max"]) and absi(int(held["back_max"]) - int(round(int(left["back_max"]) * (100 - ward) / 100.0))) <= 1,
		"struck from beyond it, the blow back is forecast whole (%d against %d)" % [int(left["back_max"]), int(held["back_max"])])
	put(tb, tacs, Vector2i(4 + hexes, 4))
	var back_in := tb.forecast(tacs, boyz, false, Vector2i(2 + hexes, 4))
	check(int(tacs.get("aura_ward_pct", 0)) == 0 and int(back_in["ward"]) == ward and int(back_in["back_max"]) == int(held["back_max"]), "and struck from inside it by a stack that stands outside, warded")
	put(tb, tacs, Vector2i(2 + hexes, 4))
	lib["total_hp"] = 0
	tb._refresh_auras()
	check(int(tacs.get("aura_ward_pct", 0)) == 0, "it ends the moment he falls")


## The Canoness's Rod of Office and Null Rod (decision 0074): her troops near her deal
## more damage, by her level, and powers and warp blasts take less from them, and from
## her while she stands among them.
func test_rod_and_null_rod() -> void:
	var aura: Dictionary = TacticalBattle.cfg().get("auras", {}).get("canoness", {})
	var per_level := int(aura.get("per_level", 0))
	var nulled := int(aura.get("null", 0))
	var hexes := int(aura.get("reach", 0))
	check(per_level > 0 and per_level <= 3 and int(aura.get("pct", 0)) == 0 and nulled > 0 and nulled <= 60 and hexes >= 2 and bool(aura.get("self", false)) and String(aura.get("null_name", "")) != "" and int(aura.get("ward", 0)) == 0,
		"the data says what the Canoness's presence does (%s: %d%% a level; %s: %d%%; %d hexes)" % [aura.get("name", ""), per_level, aura.get("null_name", ""), nulled, hexes])
	var tb := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 40}, {"unit": "retributors", "count": 6}],
		[{"unit": "boyz", "count": 40}], Balance.typical_hero("canoness", 6), Balance.typical_hero("weirdboy", 6)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	var can := hero(tb, "attacker")
	var weird := hero(tb, "defender")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var rets := stack(tb, "attacker", "retributors")
	var boyz := stack(tb, "defender", "boyz")
	var pct := per_level * 6
	check(int(can["aura"]["pct"]) == pct and int(can["aura"]["null"]) == nulled and int(can["aura"]["ward"]) == 0, "a Canoness of level 6 has both (+%d%%, %d%%)" % [pct, nulled])
	put(tb, can, Vector2i(2, 4))
	put(tb, sisters, Vector2i(2 + hexes, 4))
	put(tb, rets, Vector2i(3 + hexes, 8))
	put(tb, boyz, Vector2i(9, 4))
	put(tb, weird, Vector2i(12, 4))
	check(int(sisters.get("aura_pct", 0)) == pct and int(sisters.get("aura_null_pct", 0)) == nulled, "troops within %d hexes of her have both" % hexes)
	check(int(rets.get("aura_pct", 0)) == 0 and int(rets.get("aura_null_pct", 0)) == 0, "troops beyond have neither")
	check(int(can.get("aura_pct", 0)) == 0 and int(can.get("aura_null_pct", 0)) == nulled, "she strikes no harder herself, and the warp is turned aside from her while one of her stacks stands that near")
	check(int(boyz.get("aura_null_pct", 0)) == 0 and int(sisters.get("aura_ward_pct", 0)) == 0, "the enemy has nothing of it, and it wards off no blow")
	var resist := int(sisters.get("resist_pct", 0))
	var both := mini(Powers.MAX_RESIST, resist + nulled)
	var blast := tb.power_damage(weird, TacticalBattle.WARP_BLAST, sisters)
	var raw := Powers.power_damage(sisters, 1000)
	var blow := tb._span(boyz, sisters, 1.0)
	var shot := tb.forecast(sisters, boyz, true, sisters["cell"])
	var at_can := tb.power_damage(weird, TacticalBattle.WARP_BLAST, can)
	put(tb, sisters, Vector2i(3 + hexes, 4))
	check(int(sisters.get("aura_pct", 0)) == 0 and int(sisters.get("aura_null_pct", 0)) == 0, "one hex farther both are gone")
	var blast_bare := tb.power_damage(weird, TacticalBattle.WARP_BLAST, sisters)
	var raw_bare := Powers.power_damage(sisters, 1000)
	var blow_bare := tb._span(boyz, sisters, 1.0)
	var shot_bare := tb.forecast(sisters, boyz, true, sisters["cell"])
	check(raw_bare == 1000 * (100 - resist) / 100 and raw == 1000 * (100 - both) / 100 and raw < raw_bare, "a power takes %d%% less from them near her, on top of what her faith turns aside (%d against %d of 1000)" % [nulled, raw, raw_bare])
	check(blast < blast_bare and absi(blast - int(round(blast_bare * float(100 - both) / float(100 - resist)))) <= 1, "and so does a warp blast (%d against %d)" % [blast, blast_bare])
	check(int(blow["max"]) == int(blow_bare["max"]) and int(blow["min"]) == int(blow_bare["min"]), "a blow is not turned aside (%d and %d)" % [int(blow["max"]), int(blow_bare["max"])])
	check(int(shot["aura"]) == pct and int(shot_bare["aura"]) == 0 and int(shot["max"]) > int(shot_bare["max"]), "their shot deals %d%% more from within her reach (%d against %d)" % [pct, int(shot["max"]), int(shot_bare["max"])])
	check(String(shot["aura_name"]) == String(aura["name"]), "the forecast names the %s" % aura["name"])
	check(int(can.get("aura_null_pct", 0)) == 0, "with no stack near her the Canoness stands bare")
	var at_can_bare := tb.power_damage(weird, TacticalBattle.WARP_BLAST, can)
	check(at_can < at_can_bare, "and takes the whole blast (%d against %d)" % [at_can_bare, at_can])
	put(tb, sisters, Vector2i(2 + hexes, 4))
	sisters["resist_pct"] = 60
	check(Powers.power_damage(sisters, 1000) == 1000 * (100 - Powers.MAX_RESIST) / 100, "what is turned aside never passes the cap (%d%%)" % Powers.MAX_RESIST)
	sisters["resist_pct"] = resist
	can["total_hp"] = 0
	tb._refresh_auras()
	check(int(sisters.get("aura_pct", 0)) == 0 and int(sisters.get("aura_null_pct", 0)) == 0, "it ends the moment she falls")
	# A higher Canoness's Rod adds more; the Null Rod stays what it is.
	var high := hero(TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 40}], [{"unit": "boyz", "count": 40}], Balance.typical_hero("canoness", 12), Balance.typical_hero("weirdboy", 12))), "attacker")
	check(int(high["aura"]["pct"]) == per_level * 12 and int(high["aura"]["null"]) == nulled, "at level 12 her Rod adds %d%%, her Null Rod the same %d%%" % [per_level * 12, nulled])
	check((hero(TacticalBattle.new(skirmish(1, 11, "hospitaller", "warboss")), "attacker").get("aura", {}) as Dictionary).is_empty(), "a Hospitaller has neither")


## Miracle dice (decision 0072): the Sororitas gain one as each round begins and one for
## each of their stacks that is destroyed; a stack spends one on its shot or its blow,
## which then deals the most its weapons can, with no roll.
func test_miracle_dice() -> void:
	var info := TacticalBattle.trait_info("miracle_dice")
	var per_round := int(info.get("per_round", 0))
	var per_fallen := int(info.get("per_fallen", 0))
	var keep := int(info.get("keep", 0))
	var pct := int(info.get("pct", 0))
	check(per_round >= 0 and per_fallen >= 1 and keep > per_round + per_fallen and pct >= 0 and pct <= 30, "the data says how Miracle dice are gained and kept (%d a round, %d for a fallen stack, %d at most, +%d%%)" % [per_round, per_fallen, keep, pct])
	for id in ["battle_sisters", "novitiates", "seraphim", "dominions", "retributors", "celestian_sacresants", "exorcist", "paragon_warsuits"]:
		check(TacticalBattle.unit_traits(id).has("miracle_dice"), "the Adepta Sororitas carry them: %s" % id)
	for id in ["tactical_marines", "boyz", "cultists", "carnifex"]:
		check(not TacticalBattle.unit_traits(id).has("miracle_dice"), "other armies do not: %s" % id)
	var tb := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 40}, {"unit": "retributors", "count": 6}, {"unit": "novitiates", "count": 10}],
		[{"unit": "boyz", "count": 40}, {"unit": "nobz", "count": 10}], Balance.typical_hero("canoness", 5), Balance.typical_hero("warboss", 5)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var rets := stack(tb, "attacker", "retributors")
	var novs := stack(tb, "attacker", "novitiates")
	var can := hero(tb, "attacker")
	var boyz := stack(tb, "defender", "boyz")
	var nobz := stack(tb, "defender", "nobz")
	check(tb.has_trait(can, "miracle_dice") and tb.has_trait(hero(TacticalBattle.new(skirmish(1, 11, "hospitaller", "warboss")), "attacker"), "miracle_dice"), "their Canoness and their Hospitaller carry them too")
	check(tb.miracle_dice("attacker") == per_round and tb.miracle_dice("defender") == 0, "a battle begins with the dice the data gives a round (%d), and the Orks with none" % per_round)
	tb._miracles["attacker"] = 1
	put(tb, sisters, Vector2i(2, 4))
	put(tb, rets, Vector2i(1, 6))
	put(tb, novs, Vector2i(1, 2))
	put(tb, can, Vector2i(0, 8))
	put(tb, boyz, Vector2i(7, 4))
	put(tb, nobz, Vector2i(9, 6))
	check(tb.miracle_problem(boyz) != "" and tb.miracle_problem(sisters) == "", "only the Sororitas are granted miracles")
	bring_up(tb, sisters)
	var plain := tb.forecast(sisters, boyz, true, sisters["cell"])
	var sure := tb.forecast(sisters, boyz, true, sisters["cell"], false, true)
	check(not plain["miracle"] and sure["miracle"], "a forecast says whether a die is spent")
	check(int(sure["min"]) == int(sure["max"]) and int(plain["min"]) < int(plain["max"]), "with a die no roll is made (%d to %d without, %d with)" % [int(plain["min"]), int(plain["max"]), int(sure["max"])])
	check(absi(int(sure["max"]) - int(round(int(plain["max"]) * (100 + pct) / 100.0))) <= 1, "and the volley deals the most its weapons can")
	tb.take_events()
	check(tb.act({"type": "shoot", "target": boyz["uid"], "miracle": true}) == "", "the Battle Sisters spend it on their volley")
	var hit: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(not hit.is_empty() and hit[0].get("miracle", false) and int(hit[0]["dice"]) == 0, "the shot is told as a miracle, with the dice left")
	check(not hit.is_empty() and absi(int(hit[0]["dmg"]) - int(sure["max"])) <= 2, "and lands as forecast (%d)" % (int(hit[0]["dmg"]) if not hit.is_empty() else 0))
	check(tb.miracle_dice("attacker") == 0, "the die is spent")
	bring_up(tb, rets)
	check(tb.can({"type": "shoot", "target": boyz["uid"], "miracle": true}) != "" and tb.can({"type": "shoot", "target": boyz["uid"]}) == "", "with none left a stack shoots without one")
	check(not tb.forecast(rets, boyz, true, rets["cell"], false, true)["miracle"], "and a forecast with one is a plain forecast")
	# The fallen leave a die behind, once.
	var held := tb.miracle_dice("attacker")
	novs["total_hp"] = 0
	novs["count"] = 0
	tb._occ.erase(novs["cell"])
	tb.take_events()
	tb._miracles_for_the_fallen()
	var got: Array = tb.take_events().filter(func(e): return e["t"] == "miracle")
	check(tb.miracle_dice("attacker") == held + per_fallen and got.size() == 1 and got[0]["why"] == "fallen" and int(got[0]["slot"]) == int(novs["index"]) and int(got[0]["dice"]) == held + per_fallen,
		"a stack of theirs that is destroyed leaves a die (%s)" % str(got))
	tb._miracles_for_the_fallen()
	check(tb.miracle_dice("attacker") == held + per_fallen, "once")
	nobz["total_hp"] = 0
	nobz["count"] = 0
	tb._occ.erase(nobz["cell"])
	tb._miracles_for_the_fallen()
	check(tb.miracle_dice("defender") == 0, "the Orks' fallen leave none")
	# The battle AI spends a spare die at once, and keeps a lone one for the stack it is worth most to.
	tb._miracles["attacker"] = 2
	bring_up(tb, rets)
	var order := BattleAI.choose(tb, rets)
	check(String(order.get("type", "")) == "shoot" and order.get("miracle", false) and tb.can(order) == "", "the battle AI spends a spare die on the Retributors' volley (%s)" % str(order))
	tb._miracles["attacker"] = 1
	sisters["acted"] = false
	order = BattleAI.choose(tb, rets)
	check(String(order.get("type", "")) == "shoot" and not order.get("miracle", false), "it keeps a lone die for the Battle Sisters, to whom it is worth more (%s)" % str(order))
	sisters["acted"] = true
	order = BattleAI.choose(tb, rets)
	check(String(order.get("type", "")) == "shoot" and order.get("miracle", false), "and spends it once they have had their turn")
	# A new round brings what the data gives a round, up to what a side may hold.
	held = tb.miracle_dice("attacker")
	var r := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no == r and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	if not tb.over:
		check(tb.miracle_dice("attacker") == mini(keep, held + per_round), "the next round brings %d (%d held)" % [per_round, tb.miracle_dice("attacker")])
	tb._miracles["attacker"] = keep
	tb._grant_miracles("attacker", per_fallen, "fallen")
	check(tb.miracle_dice("attacker") == keep, "a side holds %d at most" % keep)
	# A stack destroyed by a unit a power has turned, whose turn plays itself, leaves its
	# die before the next unit is asked for an order.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 40}, {"unit": "novitiates", "count": 1}], [{"unit": "boyz", "count": 40}], null, null))
	clear_obstacles(tb2)
	spend_waaagh(tb2, "defender")
	spend_miracles(tb2, "attacker")
	var lone := stack(tb2, "attacker", "novitiates")
	var turned := stack(tb2, "defender", "boyz")
	put(tb2, stack(tb2, "attacker", "battle_sisters"), Vector2i(0, 0))
	put(tb2, lone, Vector2i(6, 4))
	put(tb2, turned, Vector2i(7, 4))
	turned["controlled"] = 1
	turned["control_mode"] = "confuse"
	guard = 0
	while not tb2.over and lone["total_hp"] > 0 and guard < 20:
		guard += 1
		tb2.act({"type": "defend"})
	check(lone["total_hp"] <= 0 and not tb2.over, "a confused stack of Boyz destroys the lone Novitiate beside it on its own turn")
	check(tb2.miracle_dice("attacker") == per_fallen, "and her side holds the die before anyone else is asked for an order (%d)" % tb2.miracle_dice("attacker"))


func test_waaagh() -> void:
	var info := TacticalBattle.trait_info("waaagh")
	var more := int(info.get("move", 0))
	var pct := int(info.get("pct", 0))
	var ward := int(info.get("ward_pct", 0))
	check(more > 0 and pct > 0 and ward >= 0 and ward < 50, "the data says what the Waaagh! gives (+%d hexes, +%d%%, %d%% less taken)" % [more, pct, ward])
	for id in ["gretchin", "boyz", "nobz", "stormboyz", "burna_boyz", "meganobz"]:
		check(TacticalBattle.unit_traits(id).has("waaagh"), "the Orks on foot carry it: %s" % id)
	for id in ["deff_dread", "killa_kans", "tactical_marines", "cultists"]:
		check(not TacticalBattle.unit_traits(id).has("waaagh"), "the Orks' machines and other armies do not: %s" % id)
	var krump := int(TacticalBattle.trait_info("krumpin_time").get("ward_pct", 0))
	var biggest := int(TacticalBattle.trait_info("da_biggest").get("pct", 0))
	check(krump > ward and TacticalBattle.unit_traits("meganobz").has("krumpin_time"), "Meganobz are warded better while it is on (%d%%)" % krump)
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 40}, {"unit": "meganobz", "count": 4}, {"unit": "gretchin", "count": 30}], [{"unit": "tactical_marines", "count": 30}, {"unit": "scouts", "count": 20}], Balance.typical_hero("warboss", 5)))
	clear_obstacles(tb)
	var boyz := stack(tb, "attacker", "boyz")
	var mega := stack(tb, "attacker", "meganobz")
	var grots := stack(tb, "attacker", "gretchin")
	var boss := hero(tb, "attacker")
	var marines := stack(tb, "defender", "tactical_marines")
	var scouts := stack(tb, "defender", "scouts")
	check(tb.has_trait(boss, "waaagh") and tb.has_trait(boss, "da_biggest") and biggest > pct, "the Warboss carries it, and Da Biggest and da Best (+%d%%)" % biggest)
	put(tb, boyz, Vector2i(1, 4))
	put(tb, mega, Vector2i(1, 6))
	put(tb, grots, Vector2i(0, 2))
	put(tb, boss, Vector2i(0, 4))
	put(tb, marines, Vector2i(9, 4))
	put(tb, scouts, Vector2i(12, 8))
	bring_up(tb, marines)
	check(tb.can({"type": "waaagh"}) != "", "Marines call no Waaagh!")
	bring_up(tb, boyz)
	var walk := int(boyz["move"])
	check(tb.melee_cells(boyz, marines, tb.reach(boyz)).is_empty(), "the Marines are beyond the Boyz' charge")
	var shot_before := tb.forecast(marines, boyz, true, marines["cell"])
	check(not tb.waaagh_on("attacker") and not tb.waaagh_called("attacker") and tb.can({"type": "waaagh"}) == "", "the Waaagh! may be called on the Boyz' turn")
	tb.take_events()
	check(tb.act({"type": "waaagh"}) == "", "and is")
	var ev: Array = tb.take_events().filter(func(e): return e["t"] == "waaagh")
	check(ev.size() == 1 and ev[0]["side"] == "attacker" and (ev[0]["slots"] as Array).size() == 4, "an event tells whom it carries (%s)" % str(ev))
	check(tb.active()["uid"] == boyz["uid"] and not boyz["acted"], "the stack that raised the shout still has its turn")
	check(tb.waaagh_on("attacker") and tb.waaagh_called("attacker") and not tb.waaagh_on("defender"), "it is on for the Orks' side alone")
	check(tb.can({"type": "waaagh"}) != "", "and cannot be called twice")
	check(int(boyz["move"]) == walk + more, "the Boyz walk %d hexes farther" % more)
	var cells := tb.melee_cells(boyz, marines, tb.reach(boyz))
	check(not cells.is_empty(), "so the charge reaches the Marines now")
	var shot_after := tb.forecast(marines, boyz, true, marines["cell"])
	check(absi(int(shot_after["max"]) - int(round(int(shot_before["max"]) * (100 - ward) / 100.0))) <= 1, "they take %d%% less of a shot (%d against %d)" % [ward, int(shot_after["max"]), int(shot_before["max"])])
	var at_mega_before := tb._span(marines, mega, 1.0, true)
	mega["field_ward_pct"] = 0
	var at_mega_bare := tb._span(marines, mega, 1.0, true)
	mega["field_ward_pct"] = krump
	check(absi(int(at_mega_before["max"]) - int(round(int(at_mega_bare["max"]) * (100 - krump) / 100.0))) <= 1 and int(at_mega_before["max"]) < int(at_mega_bare["max"]), "the Meganobz take %d%% less of one (%d against %d)" % [krump, int(at_mega_before["max"]), int(at_mega_bare["max"])])
	check(int(mega["field_ward_pct"]) == krump and int(boyz["field_ward_pct"]) == ward, "Meganobz take %d%% less: Krumpin' Time" % krump)
	check(is_equal_approx(tb.waaagh_mult(boss), 1.0 + biggest / 100.0) and is_equal_approx(tb.waaagh_mult(boyz), 1.0 + pct / 100.0) and is_equal_approx(tb.waaagh_mult(marines), 1.0), "the Boyz strike %d%% harder, the Warboss %d%%" % [pct, biggest])
	if not cells.is_empty():
		var f := tb.forecast(boyz, marines, false, cells[0])
		var steps := tb._steps(boyz, cells[0])
		boyz.erase("waaagh_pct")
		var plain := tb.melee_mult(boyz, steps)
		boyz["waaagh_pct"] = pct
		check(int(f["waaagh"]) == pct and is_equal_approx(float(f["mult"]), plain * (100 + pct) / 100.0), "the forecast of a blow says so (%s against %s)" % [str(f["mult"]), str(plain)])
		tb.act({"type": "attack", "target": marines["uid"], "from": cells[0]})
		var hit: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
		check(not hit.is_empty() and hit[0].get("waaagh", false), "and the blow is told as one of the Waaagh!")
	# It ends with the round.
	var r := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no == r and guard < 100:
		guard += 1
		if tb.act(BattleAI.choose(tb, tb.active())) != "":
			tb.act({"type": "defend"})
	if not tb.over:
		check(not tb.waaagh_on("attacker") and tb.waaagh_called("attacker"), "the next round it is over, and spent")
		check(int(boyz["move"]) == walk and int(boyz.get("field_ward_pct", 0)) == 0 and int(mega.get("field_ward_pct", 0)) == 0 and is_equal_approx(tb.waaagh_mult(boyz), 1.0), "and the Orks are as they were")
	else:
		check(false, "the test's battle lasts into the next round")
	# A power cast while it is on sets every unit's walk again by its speed: the Waaagh!'s
	# hexes stay, and are taken off once when the round ends.
	var tb3 := TacticalBattle.new(skirmish(1, 11, "librarian", "warboss"))
	var boss3 := hero(tb3, "defender")
	var boyz3 := stack(tb3, "defender", "boyz")
	bring_up(tb3, boss3)
	var round3 := tb3.round_no
	check(tb3.act({"type": "waaagh"}) == "" and tb3.active()["uid"] == boss3["uid"], "in another battle the Warboss calls it, and still has his turn")
	check(int(boyz3["move"]) == maxi(1, int(boyz3["speed"])) + more, "his Boyz walk %d hexes farther" % more)
	var order: Array = tb3.abilities(boss3).filter(func(ab): return ab["target"] == "ally" and String(ab["why"]) == "")
	check(not order.is_empty() and tb3.act({"type": "cast", "power": String(order[0]["id"]), "target": boyz3["uid"]}) == "", "then he casts one of his orders on them")
	check(tb3.round_no == round3 and tb3.waaagh_on("defender") and int(boyz3["move"]) == maxi(1, int(boyz3["speed"])) + more, "a power cast while it is on leaves the Boyz their longer walk (%d, speed %d)" % [int(boyz3["move"]), int(boyz3["speed"])])
	tb3._end_waaagh()
	check(int(boyz3["move"]) == maxi(1, int(boyz3["speed"])), "and when it ends they walk as their speed says (%d)" % int(boyz3["move"]))
	# The battle AI calls it in the round its blades can land their blows with it.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 40}, {"unit": "gretchin", "count": 30}], [{"unit": "tactical_marines", "count": 10}]))
	clear_obstacles(tb2)
	var boyz2 := stack(tb2, "attacker", "boyz")
	var marines2 := stack(tb2, "defender", "tactical_marines")
	put(tb2, boyz2, Vector2i(0, 4))
	put(tb2, stack(tb2, "attacker", "gretchin"), Vector2i(0, 0))
	put(tb2, marines2, Vector2i(12, 4))
	bring_up(tb2, boyz2)
	check(not BattleAI._calls_waaagh(tb2, boyz2) and BattleAI.choose(tb2, boyz2)["type"] != "waaagh", "the battle AI keeps the Waaagh! while the enemy is out of its reach")
	put(tb2, boyz2, Vector2i(3, 4))
	put(tb2, marines2, Vector2i(11, 4))
	check(tb2.melee_cells(boyz2, marines2, tb2.reach(boyz2)).is_empty() and BattleAI.choose(tb2, boyz2)["type"] == "waaagh", "and calls it when the Waaagh! brings the Boyz' charge home")
	tb2.act({"type": "waaagh"})
	var next := BattleAI.choose(tb2, boyz2)
	check(next["type"] == "attack", "then the Boyz charge (%s)" % str(next))


## Righteous Paragons (decision 0070): the Paragon Warsuits' blows at vehicles and monsters.
func test_righteous_paragons() -> void:
	var pct := int(TacticalBattle.trait_info("righteous_paragons").get("pct", 0))
	check(pct > 0 and TacticalBattle.unit_traits("paragon_warsuits").has("righteous_paragons"), "the Paragon Warsuits carry Righteous Paragons (+%d%%)" % pct)
	for id in ["helbrute", "deff_dread", "dreadnought", "land_raider", "carnifex", "hive_tyrant", "great_unclean_one"]:
		check(Powers.is_big({"unit": id, "is_hero": false}), "a vehicle or a monster: %s" % id)
	for id in ["boyz", "chaos_marines", "patriarch", "necron_overlord"]:
		check(not Powers.is_big({"unit": id, "is_hero": false}), "neither: %s" % id)
	var tb := TacticalBattle.new(battle_of([{"unit": "paragon_warsuits", "count": 4}], [{"unit": "helbrute", "count": 3}, {"unit": "chaos_marines", "count": 20}]))
	clear_obstacles(tb)
	var par := stack(tb, "attacker", "paragon_warsuits")
	var hel := stack(tb, "defender", "helbrute")
	var csm := stack(tb, "defender", "chaos_marines")
	put(tb, par, Vector2i(5, 4))
	put(tb, hel, Vector2i(6, 4))
	put(tb, csm, Vector2i(5, 5))
	bring_up(tb, par)
	var at_engine := tb.forecast(par, hel, false, par["cell"])
	var at_men := tb.forecast(par, csm, false, par["cell"])
	check(int(at_engine["big_game"]) == pct and int(at_men["big_game"]) == 0, "a forecast names it against the Helbrute, not against Chaos Space Marines")
	var bare := par.duplicate()
	bare.erase("big_game_pct")
	var plain := tb._span(bare, hel, tb.melee_mult(par))
	check(absi(int(at_engine["max"]) - int(round(int(plain["max"]) * (100 + pct) / 100.0))) <= 1 and int(at_engine["max"]) > int(plain["max"]), "the blow at the engine is %d%% heavier (%d against %d)" % [pct, int(at_engine["max"]), int(plain["max"])])
	check(int(at_men["max"]) == int(tb._span(bare, csm, tb.melee_mult(par))["max"]), "the blow at men is as it was")
	check(AutoResolver.special_pct(bare, 1, hel) == AutoResolver.special_pct(par, 1, hel) - pct, "a quick battle, which never sets it, counts nothing")
	bring_up(tb, hel)
	var back := tb.forecast(hel, par, false, hel["cell"])
	check(int(back["back_max"]) >= int(round(int(plain["max"]) * (100 + pct) / 100.0)) - 1, "their blow back at the engine is as heavy (%d)" % int(back["back_max"]))


## Decision 0077: three troops that had no rule of their own. The Boyz: Get Da Good Bitz.
func test_get_da_good_bitz() -> void:
	var per := int(TacticalBattle.cfg()["rules"]["hold_pct"])
	var bitz := int(TacticalBattle.trait_info("good_bitz").get("pct", 0))
	check(bitz > per and TacticalBattle.unit_traits("boyz").has("good_bitz"), "the Boyz carry Get Da Good Bitz (%d%% for ground they take, %d%% for anyone else's)" % [bitz, per])
	check(String(TacticalBattle.trait_info("good_bitz")["text"]).contains("%d%% more damage instead of %d%%" % [bitz, per]), "the trait's words carry the data's numbers")
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}, {"unit": "nobz", "count": 8}], [{"unit": "tactical_marines", "count": 10}], Balance.typical_hero("warboss", 5)))
	tb.obstacles.clear()
	var centre := Vector2i(tb.cols / 2, tb.rows / 2)
	var boyz := stack(tb, "attacker", "boyz")
	var nobz := stack(tb, "attacker", "nobz")
	var boss := hero(tb, "attacker")
	var marines := stack(tb, "defender", "tactical_marines")
	check(tb.ground_worth(boyz) == bitz and tb.ground_worth(nobz) == per and tb.ground_worth(boss) == per and tb.ground_worth(marines) == per, "ground is worth more in the Boyz' hands alone")
	put(tb, boyz, centre + Vector2i(-3, 0))
	put(tb, nobz, centre + Vector2i(-1, 0))
	put(tb, boss, Vector2i(0, 0))
	put(tb, marines, Vector2i(tb.cols - 1, 0))
	# The Nobz take it first: it is worth what any ground is.
	bring_up(tb, nobz)
	check(BattleAI._ground_worth(tb, boyz, centre) > BattleAI._ground_worth(tb, nobz, centre) and BattleAI._ground_worth(tb, nobz, centre) > 0.0, "the battle AI weighs free ground higher for the Boyz")
	check(tb.act({"type": "move", "to": centre}) == "" and tb.objectives[centre] == "attacker" and tb.held_pct("attacker") == per, "ground the Nobz take is worth %d%%" % per)
	check(BattleAI._ground_worth(tb, nobz, centre) == 0.0 and BattleAI._ground_worth(tb, boyz, centre) > 0.0, "ground the Orks hold is still worth something to the Boyz, who would make it worth more")
	# The Boyz come after them and get da good bitz.
	put(tb, nobz, centre + Vector2i(-1, 1))
	put(tb, boyz, centre + Vector2i(-1, 0))
	bring_up(tb, boyz)
	tb.take_events()
	check(tb.act({"type": "move", "to": centre}) == "" and tb.held_pct("attacker") == bitz and tb.held("attacker") == 1, "the Boyz step onto it and it is worth %d%%" % bitz)
	var told: Array = tb.take_events().filter(func(e): return e["t"] == "objective")
	check(told.size() == 1 and int(told[0]["pct"]) == bitz and told[0]["bitz"] and told[0]["again"], "the screen is told (%s)" % str(told))
	var before := int(nobz.get("dmg_pct", 0)) - int(nobz.get("hold_pct", 0))
	var round_then := tb.round_no
	var guard := 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	check(int(nobz.get("hold_pct", 0)) == bitz and int(nobz.get("dmg_pct", 0)) == before + bitz and int(boss.get("hold_pct", 0)) == bitz, "from the next round every Ork strikes %d%% harder, the Warboss too" % bitz)
	check(tb.take_events().any(func(e): return e["t"] == "hold" and int(e["pct"]) == bitz and int(e["held"]) == 1), "the hold event says so")
	# It stays worth that after they walk off, until an enemy stands there.
	put(tb, boyz, centre + Vector2i(-2, 0))
	check(tb.objectives[centre] == "attacker" and tb.held_pct("attacker") == bitz, "the ground keeps its worth when the Boyz walk off")
	put(tb, nobz, centre + Vector2i(-1, 0))
	bring_up(tb, nobz)
	check(tb.act({"type": "move", "to": centre}) == "" and tb.held_pct("attacker") == bitz, "and when other Orks stand on it")
	put(tb, nobz, centre + Vector2i(-1, 1))
	put(tb, marines, centre + Vector2i(1, 0))
	bring_up(tb, marines)
	check(BattleAI._ground_worth(tb, marines, centre) > 2.0 * per / 100.0 * BattleAI._threat(marines) * BattleAI.GROUND_ROUNDS - 0.001, "the battle AI weighs taking it from the Orks by what they lose as well")
	check(tb.act({"type": "move", "to": centre}) == "" and tb.objectives[centre] == "defender" and tb.held_pct("defender") == per and tb.held_pct("attacker") == 0, "the Marines take it, and it is worth %d%% to them" % per)
	# The battle AI sends the Boyz onto ground their side already holds for less.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}, {"unit": "nobz", "count": 8}], [{"unit": "plague_zombies", "count": 20}]))
	tb2.obstacles.clear()
	var c2 := Vector2i(tb2.cols / 2, tb2.rows / 2)
	var b2 := stack(tb2, "attacker", "boyz")
	var n2 := stack(tb2, "attacker", "nobz")
	put(tb2, b2, c2 + Vector2i(-3, 0))
	put(tb2, n2, c2 + Vector2i(-1, 0))
	put(tb2, stack(tb2, "defender", "plague_zombies"), Vector2i(tb2.cols - 1, tb2.rows / 2))
	spend_waaagh(tb2, "attacker")
	bring_up(tb2, n2)
	tb2.act({"type": "move", "to": c2})
	put(tb2, n2, c2 + Vector2i(-1, 1))
	bring_up(tb2, b2)
	var a2 := BattleAI.choose(tb2, b2)
	check(a2["type"] == "move" and a2["to"] == c2, "the AI's Boyz go for the good bitz on ground the Nobz took (%s)" % str(a2))


## The Nobz: Da Boss' Ladz.
func test_da_boss_ladz() -> void:
	var info := TacticalBattle.trait_info("da_boss_ladz")
	var ward := int(info.get("ward_pct", 0))
	check(ward > 0 and ward < 50 and TacticalBattle.unit_traits("nobz").has("da_boss_ladz") and (info.get("leaders", []) as Array).has("warboss"), "the Nobz carry Da Boss' Ladz (%d%% less damage while a Warboss leads them)" % ward)
	check(String(info["text"]).contains("%d%% less damage" % ward), "the trait's words carry the data's number")
	var marines := [{"unit": "tactical_marines", "count": 30}]
	var orks := [{"unit": "nobz", "count": 10}, {"unit": "boyz", "count": 30}]
	var tb := TacticalBattle.new(battle_of(marines, orks, null, Balance.typical_hero("warboss", 5)))
	clear_obstacles(tb)
	var tac := stack(tb, "attacker", "tactical_marines")
	var nobz := stack(tb, "defender", "nobz")
	var boyz := stack(tb, "defender", "boyz")
	var boss := hero(tb, "defender")
	put(tb, tac, Vector2i(3, 4))
	put(tb, nobz, Vector2i(7, 4))
	put(tb, boyz, Vector2i(7, 6))
	put(tb, boss, Vector2i(tb.cols - 1, 0))
	check(tb.lead_ward(nobz) == ward and int(nobz.get("lead_ward_pct", 0)) == ward, "with their Warboss alive, wherever he stands, the Nobz are warded %d%%" % ward)
	check(tb.lead_ward(boyz) == 0 and not boyz.has("lead_ward_pct") and tb.lead_ward(boss) == 0, "the Boyz and the Warboss himself are not")
	bring_up(tb, tac)
	var led := tb.forecast(tac, nobz, true, tac["cell"])
	# The same battle with a Weirdboy at its head, and with no hero: no ward.
	for other in [Balance.typical_hero("weirdboy", 5), null]:
		var tb2 := TacticalBattle.new(battle_of(marines, orks, null, other))
		clear_obstacles(tb2)
		var tac2 := stack(tb2, "attacker", "tactical_marines")
		var nobz2 := stack(tb2, "defender", "nobz")
		put(tb2, tac2, Vector2i(3, 4))
		put(tb2, nobz2, Vector2i(7, 4))
		put(tb2, stack(tb2, "defender", "boyz"), Vector2i(7, 6))
		if other != null:
			put(tb2, hero(tb2, "defender"), Vector2i(tb2.cols - 1, 0))
		check(tb2.lead_ward(nobz2) == 0 and int(nobz2.get("lead_ward_pct", 0)) == 0, "no ward %s" % ("under a Weirdboy" if other != null else "without a hero"))
		bring_up(tb2, tac2)
		var bare := tb2.forecast(tac2, nobz2, true, tac2["cell"])
		check(absi(int(led["max"]) - int(round(int(bare["max"]) * (100 - ward) / 100.0))) <= 1 and int(led["max"]) < int(bare["max"]), "a shot at the Warboss's Nobz deals %d%% less (%d against %d)" % [ward, int(led["max"]), int(bare["max"])])
	# A power's harm is warded as well, and the ward ends when the Warboss falls.
	check(absf(Powers.taken_multiplier(nobz) - (100 - ward) / 100.0) < 0.001 and absf(Powers.taken_multiplier(boyz) - 1.0) < 0.001, "powers harm them %d%% less too" % ward)
	tb._auto._apply_damage(boss, int(boss["total_hp"]))
	tb._refresh_auras()
	check(int(nobz.get("lead_ward_pct", 0)) == 0 and tb.lead_ward(nobz) == 0, "the Warboss falls, and the ward with him")
	var after := tb.forecast(tac, nobz, true, tac["cell"])
	check(int(after["max"]) > int(led["max"]), "the same shot now deals more (%d against %d)" % [int(after["max"]), int(led["max"])])


## Combat Squads (decision 0078): the Tactical Marines answer two attacks in a round.
func test_combat_squads() -> void:
	var answers := int(TacticalBattle.trait_info("combat_squads").get("answers", 0))
	check(answers == 1 and TacticalBattle.unit_traits("tactical_marines").has("combat_squads"), "the Tactical Marines fight as two Combat Squads (%d more answer a round)" % answers)
	check(String(TacticalBattle.trait_info("combat_squads")["text"]).contains("two attacks"), "the trait's words say so")
	for id in ["intercessors", "scouts", "terminators", "battle_sisters"]:
		check(not TacticalBattle.unit_traits(id).has("combat_squads"), "one answer as ever: %s" % id)
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "boyz", "count": 20}, {"unit": "nobz", "count": 5}, {"unit": "gretchin", "count": 20}],
		[{"unit": "tactical_marines", "count": 40}, {"unit": "intercessors", "count": 60}]))
	clear_obstacles(tb)
	spend_waaagh(tb, "attacker")
	var boyz := stack(tb, "attacker", "boyz")
	var nobz := stack(tb, "attacker", "nobz")
	var grots := stack(tb, "attacker", "gretchin")
	var tac := stack(tb, "defender", "tactical_marines")
	var ints := stack(tb, "defender", "intercessors")
	put(tb, tac, Vector2i(7, 4))
	put(tb, ints, Vector2i(7, 8))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, nobz, Vector2i(8, 4))
	put(tb, grots, Vector2i(7, 3) if Hex.distance(Vector2i(7, 3), Vector2i(7, 4)) == 1 else Vector2i(7, 5))
	check(int(tac.get("counters", 0)) == answers and int(ints.get("counters", 0)) == 0, "the stack carries its second answer from the battle's first moment")
	# The three Ork stacks strike in the order the battle gives them, within one round.
	var began := tb.round_no
	var struck := 0
	var guard0 := 0
	while struck < 3 and guard0 < 20 and not tb.over:
		guard0 += 1
		var striker: Dictionary = tb.active()
		if striker["side"] != "attacker":
			tb.act({"type": "defend"})
			continue
		var third := struck == 2
		var fc := tb.forecast(striker, tac, false, striker["cell"])
		var hp := int(striker["total_hp"])
		check(bool(fc["back"]) != third, "attack %d (%s): the forecast names %s in return" % [struck + 1, striker["name"], "no blow" if third else "a blow"])
		tb.act({"type": "attack", "target": tac["uid"], "from": striker["cell"]})
		check((int(striker["total_hp"]) < hp) != third, "attack %d: %s" % [struck + 1, "no third answer comes" if third else "the Marines strike back"])
		check(bool(tac["retaliated"]) == (struck >= 1), "after it the Marines %s" % ("have an answer left" if struck == 0 else "have none left"))
		struck += 1
	check(struck == 3 and tb.round_no == began, "all three blows fell in one round")
	# A new round gives both answers back.
	var guard := 0
	var was := tb.round_no
	while not tb.over and tb.round_no == was and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	check(not tac["retaliated"] and int(tac.get("back_used", 0)) == 0, "a new round gives both answers back")


## Rapid fire (decision 0078): the Tactical Marines' boltguns at close range.
func test_rapid_fire() -> void:
	var info := TacticalBattle.trait_info("rapid_fire")
	var pct := int(info.get("pct", 0))
	var within := int(info.get("within", 0))
	check(pct > 0 and pct <= 100 and within >= 1 and within < int(TacticalBattle.cfg()["rules"]["range_full"]) and TacticalBattle.unit_traits("tactical_marines").has("rapid_fire"), "the Tactical Marines' boltguns fire rapidly (%d%% more within %d hexes)" % [pct, within])
	check(String(info["text"]).contains("within %d hexes deals %d%% more" % [within, pct]), "the trait's words carry the data's numbers")
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "tactical_marines", "count": 20}, {"unit": "intercessors", "count": 20}],
		[{"unit": "boyz", "count": 200}, {"unit": "gretchin", "count": 30}]))
	clear_obstacles(tb)
	var tac := stack(tb, "attacker", "tactical_marines")
	var ints := stack(tb, "attacker", "intercessors")
	var boyz := stack(tb, "defender", "boyz")
	var grots := stack(tb, "defender", "gretchin")
	for d in range(1, 9):
		var want := 1.0 + pct / 100.0 if d <= within else (1.0 if d <= tb.range_of(tac) else tb.rule("long_range_pct", 40) / 100.0)
		check(is_equal_approx(tb.shot_mult(tac, d), want) and tb.rapid_pct(tac, d) == (pct if d <= within else 0), "boltguns at %d hexes: %d%%" % [d, int(round(want * 100.0))])
		check(tb.rapid_pct(ints, d) == 0, "bolt rifles at %d hexes gain nothing" % d)
	put(tb, tac, Vector2i(3, 4))
	put(tb, ints, Vector2i(3, 8))
	put(tb, boyz, Vector2i(3 + within + 1, 4))
	put(tb, grots, Vector2i(tb.cols - 1, 0))
	bring_up(tb, tac)
	var far := tb.forecast(tac, boyz, true, tac["cell"])
	put(tb, boyz, Vector2i(3 + within, 4))
	var near := tb.forecast(tac, boyz, true, tac["cell"])
	check(int(far["rapid"]) == 0 and int(near["rapid"]) == pct, "the forecast names it at %d hexes and not at %d" % [within, within + 1])
	check(absi(int(near["max"]) - int(round(int(far["max"]) * (100 + pct) / 100.0))) <= 1, "the shot deals %d%% more (%d against %d)" % [pct, int(near["max"]), int(far["max"])])
	tb.take_events()
	tb.act({"type": "shoot", "target": boyz["uid"]})
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("rapid", false) and not hits[0].get("charge", false) and not hits[0].get("weak", false), "the hit is told as rapid fire, neither a charge nor a weak shot")
	check(int(hits[0]["dmg"]) >= int(near["min"]) and int(hits[0]["dmg"]) <= int(near["max"]), "and deals what the forecast said (%d in %d-%d)" % [int(hits[0]["dmg"]), int(near["min"]), int(near["max"])])
	# The fire they answer with gains it too: it is the same boltgun.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 30}], [{"unit": "tactical_marines", "count": 20}]))
	clear_obstacles(tb2)
	var sis := stack(tb2, "attacker", "battle_sisters")
	var tac2 := stack(tb2, "defender", "tactical_marines")
	put(tb2, sis, Vector2i(3, 4))
	put(tb2, tac2, Vector2i(3 + within + 1, 4))
	bring_up(tb2, sis)
	var back_far := tb2.forecast(sis, tac2, true, sis["cell"])
	put(tb2, tac2, Vector2i(3 + within, 4))
	var back_near := tb2.forecast(sis, tac2, true, sis["cell"])
	check(int(back_near["back_max"]) > int(back_far["back_max"]) and int(back_near["rapid"]) == 0, "their answering fire is heavier at %d hexes (%d against %d)" % [within, int(back_near["back_max"]), int(back_far["back_max"])])


## Target Elimination (decision 0078): the Intercessors' shots at the enemy they fired at last.
func test_target_elimination() -> void:
	var pct := int(TacticalBattle.trait_info("target_elimination").get("pct", 0))
	check(pct > 0 and pct <= 100 and TacticalBattle.unit_traits("intercessors").has("target_elimination"), "the Intercessors carry Target Elimination (%d%% more at the enemy they fired at last)" % pct)
	check(String(TacticalBattle.trait_info("target_elimination")["text"]).contains("%d%% more" % pct), "the trait's words carry the data's number")
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "intercessors", "count": 20}, {"unit": "tactical_marines", "count": 20}],
		[{"unit": "boyz", "count": 400}, {"unit": "nobz", "count": 60}, {"unit": "battle_sisters", "count": 200}]))
	clear_obstacles(tb)
	spend_oath(tb, "attacker")
	var ints := stack(tb, "attacker", "intercessors")
	var tac := stack(tb, "attacker", "tactical_marines")
	var boyz := stack(tb, "defender", "boyz")
	var nobz := stack(tb, "defender", "nobz")
	var sis := stack(tb, "defender", "battle_sisters")
	put(tb, ints, Vector2i(2, 4))
	put(tb, tac, Vector2i(2, 8))
	put(tb, boyz, Vector2i(6, 3))
	put(tb, nobz, Vector2i(6, 5))
	put(tb, sis, Vector2i(tb.cols - 1, 9))
	bring_up(tb, ints)
	var first := tb.forecast(ints, boyz, true, ints["cell"])
	check(int(first["focus"]) == 0 and tb.focus_pct(ints, boyz) == 0, "their first shot at an enemy gains nothing")
	tb.take_events()
	tb.act({"type": "shoot", "target": boyz["uid"]})
	var hit1: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hit1.size() == 1 and not hit1[0].get("focus", false) and int(ints.get("focus", -1)) == int(boyz["uid"]), "the shot marks the Boyz")
	spend_oath(tb, "attacker")
	bring_up(tb, ints)
	spend_oath(tb, "attacker")
	var again := tb.forecast(ints, boyz, true, ints["cell"])
	var other := tb.forecast(ints, nobz, true, ints["cell"])
	check(int(again["focus"]) == pct and int(other["focus"]) == 0, "the next shot at the Boyz is forecast with it, a shot at the Nobz without")
	ints_same(tb, ints, boyz, first, again, pct)
	check(tb.forecast(ints, boyz, false, ints["cell"]).get("focus", 0) == 0, "a blow hand to hand gains nothing")
	check(tb.focus_pct(tac, boyz) == 0, "the Tactical Marines beside them have no such rule")
	tb.take_events()
	tb.act({"type": "shoot", "target": boyz["uid"]})
	var hit2: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hit2.size() == 1 and hit2[0].get("focus", false) and int(hit2[0]["dmg"]) >= int(again["min"]) and int(hit2[0]["dmg"]) <= int(again["max"]), "the hit is told as Target Elimination and deals what the forecast said")
	# Another target is a new mark; fire they answer with marks nobody.
	spend_oath(tb, "attacker")
	bring_up(tb, ints)
	tb.act({"type": "shoot", "target": nobz["uid"]})
	check(int(ints["focus"]) == int(nobz["uid"]) and tb.focus_pct(ints, boyz) == 0 and tb.focus_pct(ints, nobz) == pct, "a shot at the Nobz marks them instead")
	bring_up(tb, sis)
	put(tb, sis, Vector2i(6, 4))
	tb.act({"type": "shoot", "target": ints["uid"]})
	check(int(ints["focus"]) == int(nobz["uid"]), "the fire they answer with changes no mark")


func ints_same(tb: TacticalBattle, ints: Dictionary, boyz: Dictionary, first: Dictionary, again: Dictionary, pct: int) -> void:
	# The stack may have lost troops to the answering fire: compare a shot of one count.
	var bare := ints.duplicate()
	bare.erase("focus")
	var plain := tb.forecast(bare, boyz, true, ints["cell"])
	check(absi(int(again["max"]) - int(round(int(plain["max"]) * (100 + pct) / 100.0))) <= 1 and int(again["max"]) > int(plain["max"]), "it deals %d%% more (%d against %d; the first shot %d)" % [pct, int(again["max"]), int(plain["max"]), int(first["max"])])


## Assault Ramp (decision 0078): Marines on foot beside a Land Raider walk farther.
func test_assault_ramp() -> void:
	var more := int(TacticalBattle.trait_info("assault_ramp").get("move", 0))
	check(more > 0 and TacticalBattle.unit_traits("land_raider").has("assault_ramp"), "the Land Raider has its Assault Ramp (%d hexes farther)" % more)
	check(String(TacticalBattle.trait_info("assault_ramp")["text"]).contains("%d hexes farther" % more), "the trait's words carry the data's number")
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "land_raider", "count": 1}, {"unit": "terminators", "count": 5}, {"unit": "dreadnought", "count": 1}, {"unit": "scouts", "count": 10}],
		[{"unit": "boyz", "count": 30}], Balance.typical_hero("captain", 5)))
	clear_obstacles(tb)
	var raider := stack(tb, "attacker", "land_raider")
	var term := stack(tb, "attacker", "terminators")
	var dread := stack(tb, "attacker", "dreadnought")
	var scouts := stack(tb, "attacker", "scouts")
	var cap := hero(tb, "attacker")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, raider, Vector2i(3, 4))
	put(tb, term, Vector2i(2, 4))
	put(tb, dread, Vector2i(4, 4))
	put(tb, cap, Vector2i(3, 5) if Hex.distance(Vector2i(3, 5), Vector2i(3, 4)) == 1 else Vector2i(3, 3))
	put(tb, scouts, Vector2i(1, 8))
	put(tb, boyz, Vector2i(tb.cols - 1, 9))
	check(Hex.distance(term["cell"], raider["cell"]) == 1 and Hex.distance(dread["cell"], raider["cell"]) == 1 and Hex.distance(cap["cell"], raider["cell"]) == 1, "the test stands three units next to the Land Raider")
	check(tb.ramp_move(term) == more and tb.ramp_move(cap) == more, "Terminators and the Captain beside it walk %d hexes farther" % more)
	check(tb.ramp_move(dread) == 0 and tb.ramp_move(raider) == 0, "a Dreadnought rides in nothing, and the Land Raider gains nothing itself")
	check(tb.ramp_move(scouts) == 0, "Scouts far from it walk as ever")
	var farthest := 0
	for c in tb.reach(term):
		farthest = maxi(farthest, Hex.distance(term["cell"], c))
	check(farthest == int(term["move"]) + more, "their reach this turn is %d hexes (%d and %d)" % [farthest, int(term["move"]), more])
	bring_up(tb, term)
	var goal := Vector2i(2 + int(term["move"]) + more, 4)
	if Hex.distance(term["cell"], goal) == int(term["move"]) + more and tb.reach(term).has(goal):
		check(tb.can({"type": "move", "to": goal}) == "", "the walk is a lawful order")
		tb.act({"type": "move", "to": goal})
		check(term["cell"] == goal and tb.ramp_move(term) == 0, "they walk it, and away from the ramp they walk as ever")
	# The ramp is gone with the Land Raider.
	put(tb, scouts, Vector2i(3, 3) if Hex.distance(Vector2i(3, 3), Vector2i(3, 4)) == 1 and tb.unit_at(Vector2i(3, 3)).is_empty() else Vector2i(2, 5))
	if Hex.distance(scouts["cell"], raider["cell"]) == 1:
		check(tb.ramp_move(scouts) == more, "Scouts brought beside it gain it")
		tb._auto._apply_damage(raider, int(raider["total_hp"]))
		check(tb.ramp_move(scouts) == 0, "a wrecked Land Raider carries nobody")
	var orks := TacticalBattle.new(battle_of([{"unit": "land_raider", "count": 1}], [{"unit": "boyz", "count": 30}]))
	clear_obstacles(orks)
	put(orks, stack(orks, "defender", "boyz"), Vector2i(5, 4))
	put(orks, stack(orks, "attacker", "land_raider"), Vector2i(4, 4))
	check(orks.ramp_move(stack(orks, "defender", "boyz")) == 0, "an enemy beside it gains nothing")
	# Troops of another faction in the same army (recruited in a taken stronghold) ride in nothing.
	var mixed := TacticalBattle.new(battle_of(
		[{"unit": "land_raider", "count": 1}, {"unit": "battle_sisters", "count": 10}, {"unit": "tactical_marines", "count": 10}],
		[{"unit": "boyz", "count": 30}]))
	clear_obstacles(mixed)
	put(mixed, stack(mixed, "attacker", "land_raider"), Vector2i(3, 4))
	put(mixed, stack(mixed, "attacker", "battle_sisters"), Vector2i(2, 4))
	put(mixed, stack(mixed, "attacker", "tactical_marines"), Vector2i(4, 4))
	put(mixed, stack(mixed, "defender", "boyz"), Vector2i(mixed.cols - 1, 9))
	check(mixed.ramp_move(stack(mixed, "attacker", "battle_sisters")) == 0, "Battle Sisters in a Captain's army beside it walk as ever")
	check(mixed.ramp_move(stack(mixed, "attacker", "tactical_marines")) == more, "the Tactical Marines on its other side gain it")


## The Chaos Space Marines: their Chaos Icon.
func test_chaos_icon() -> void:
	var info := TacticalBattle.trait_info("dark_pact")
	var fail := int(info.get("fail_pct", 0))
	var again := int(round(fail * fail / 100.0))
	check(TacticalBattle.unit_traits("chaos_marines").has("chaos_icon") and bool(TacticalBattle.trait_info("chaos_icon").get("reroll", false)), "the Chaos Space Marines carry a Chaos Icon")
	check(String(TacticalBattle.trait_info("chaos_icon")["text"]).contains("%d times in 100 instead of %d" % [again, fail]), "the trait's words carry the data's numbers (%d instead of %d)" % [again, fail])
	for id in ["cultists", "possessed", "helbrute", "raptors", "havocs", "chosen", "defiler"]:
		check(not TacticalBattle.unit_traits(id).has("chaos_icon"), "no icon: %s" % id)
	var tb := TacticalBattle.new(battle_of([{"unit": "chaos_marines", "count": 30}, {"unit": "havocs", "count": 10}], [{"unit": "boyz", "count": 80}], Balance.typical_hero("chaos_lord", 5)))
	clear_obstacles(tb)
	var csm := stack(tb, "attacker", "chaos_marines")
	var hav := stack(tb, "attacker", "havocs")
	var lord := hero(tb, "attacker")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, csm, Vector2i(3, 4))
	put(tb, hav, Vector2i(3, 6))
	put(tb, boyz, Vector2i(7, 4))
	check(again > 0 and again < fail and tb.pact_fail(csm) == again and tb.pact_fail(hav) == fail and tb.pact_fail(lord) == fail, "the warp takes its toll from them %d times in 100, from the Havocs and the Lord %d" % [again, fail])
	bring_up(tb, csm)
	check(int(tb.forecast(csm, boyz, true, csm["cell"], true)["pact_fail"]) == again and int(tb.forecast(csm, boyz, true, csm["cell"])["pact_fail"]) == 0, "a forecast of their pact names their own chance")
	bring_up(tb, hav)
	check(int(tb.forecast(hav, boyz, true, hav["cell"], true)["pact_fail"]) == fail, "and of the Havocs' theirs")
	# Over many pacts the toll comes about that often.
	var tolls := 0
	var n := 2000
	for i in n:
		var c := csm.duplicate()
		c["total_hp"] = int(csm["start_hp"])
		var hp := int(c["total_hp"])
		tb._make_pact(c)
		if int(c["total_hp"]) < hp:
			tolls += 1
	tb.take_events()
	check(absf(tolls * 100.0 / n - again) < 2.5, "of %d pacts the warp took its toll for %d (%d in 100 expected)" % [n, tolls, again])
	# A pact that is sure to fail fails for them too, and one that never fails never does.
	info["fail_pct"] = 100
	check(tb.pact_fail(csm) == 100, "a test that cannot be passed is failed twice")
	info["fail_pct"] = 0
	check(tb.pact_fail(csm) == 0, "and one that cannot be failed is not")
	info["fail_pct"] = fail


## Full Throttle (decision 0079): every leap of the Stormboyz ends in a charge.
func test_full_throttle() -> void:
	var run := int(TacticalBattle.trait_info("full_throttle").get("run", 0))
	var need := int(TacticalBattle.cfg()["rules"]["charge_min"])
	var charge := float(TacticalBattle.cfg()["rules"]["charge_pct"])
	check(run >= 1 and run < need and TacticalBattle.unit_traits("stormboyz").has("full_throttle"), "the Stormboyz charge after %d hex, others after %d" % [run, need])
	check(String(TacticalBattle.trait_info("full_throttle")["text"]).contains("%d hex or more" % run) and String(TacticalBattle.trait_info("full_throttle")["text"]).contains("others need %d" % need), "the trait's words carry the data's numbers")
	for id in ["boyz", "nobz", "seraphim", "raptors"]:
		check(not TacticalBattle.unit_traits(id).has("full_throttle"), "no full throttle: %s" % id)
	var tb := TacticalBattle.new(battle_of([{"unit": "stormboyz", "count": 60}, {"unit": "boyz", "count": 20}], [{"unit": "nobz", "count": 10}]))
	clear_obstacles(tb)
	spend_waaagh(tb, "attacker")
	var storm := stack(tb, "attacker", "stormboyz")
	var boyz := stack(tb, "attacker", "boyz")
	var foe := stack(tb, "defender", "nobz")
	put(tb, storm, Vector2i(3, 4))
	put(tb, boyz, Vector2i(3, 7))
	put(tb, foe, Vector2i(5, 4))
	check(tb.charge_run(storm) == run and tb.charge_run(boyz) == need, "the battle knows each stack's run")
	check(is_equal_approx(tb.melee_mult(storm, 0), 1.0) and is_equal_approx(tb.melee_mult(storm, run), 1.0 + charge / 100.0), "a leap of %d hex is a charge (+%d%%), a blow from where they stand is not" % [run, int(charge)])
	check(is_equal_approx(tb.melee_mult(boyz, need - 1), 1.0) and is_equal_approx(tb.melee_mult(boyz, need), 1.0 + charge / 100.0), "Boyz still need their %d hexes" % need)
	bring_up(tb, storm)
	var from := Vector2i(4, 4)
	check(Hex.distance(storm["cell"], from) == 1 and Hex.distance(from, foe["cell"]) == 1, "the test leaps one hex to strike")
	var fc: Dictionary = tb.forecast(storm, foe, false, from)
	check(is_equal_approx(float(fc["mult"]), 1.0 + charge / 100.0), "the forecast of a blow after one hex is a charge (x%.2f)" % float(fc["mult"]))
	check(is_equal_approx(float(tb.forecast(storm, foe, false, storm["cell"])["mult"]), 1.0) or Hex.distance(storm["cell"], foe["cell"]) != 1, "and from where they stand there is none")
	tb.take_events()
	tb.act({"type": "attack", "target": foe["uid"], "from": from})
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("charge", false) and int(hits[0]["dmg"]) >= int(fc["min"]) and int(hits[0]["dmg"]) <= int(fc["max"]), "the blow is told as a charge and deals what was forecast")
	# Beside the enemy, a hop to another hex next to it is a charge again; a blow from
	# where they stand is not.
	bring_up(tb, storm)
	if not tb.over and storm["total_hp"] > 0 and foe["total_hp"] > 0 and Hex.distance(storm["cell"], foe["cell"]) == 1:
		check(is_equal_approx(float(tb.forecast(storm, foe, false, storm["cell"])["mult"]), 1.0), "next round a blow from where they stand is no charge")
		var hop := Vector2i(-1, -1)
		for nb in Hex.neighbors(foe["cell"]):
			if nb != storm["cell"] and tb.is_free(nb) and tb.reach(storm).has(nb):
				hop = nb
				break
		check(hop.x >= 0, "there is a free hex beside the enemy to hop to")
		if hop.x >= 0:
			check(is_equal_approx(float(tb.forecast(storm, foe, false, hop)["mult"]), 1.0 + charge / 100.0), "a hop to another hex beside it is a charge again")
			tb.take_events()
			tb.act({"type": "attack", "target": foe["uid"], "from": hop})
			check(tb.take_events().any(func(e): return e["t"] == "hit" and e.get("charge", false)), "and is told as one")


## Piston-driven Brutality (decision 0079): on a charge the Deff Dread rams its klaws
## home first, whatever the armour.
func test_piston_brutality() -> void:
	var d: Array = TacticalBattle.trait_info("piston_brutality").get("damage", [0, 0])
	var lo := int(d[0])
	var hi := int(d[1])
	check(lo > 0 and hi >= lo and TacticalBattle.unit_traits("deff_dread").has("piston_brutality"), "the Deff Dread has its pistons (%d to %d a machine)" % [lo, hi])
	check(String(TacticalBattle.trait_info("piston_brutality")["text"]).contains("%d to %d more" % [lo, hi]), "the trait's words carry the data's numbers")
	check(not TacticalBattle.unit_traits("killa_kans").has("piston_brutality") and not TacticalBattle.unit_traits("dreadnought").has("piston_brutality"), "Killa Kans and a Dreadnought have none")
	var tb := TacticalBattle.new(battle_of([{"unit": "deff_dread", "count": 2}], [{"unit": "nobz", "count": 30}]))
	clear_obstacles(tb)
	var dread := stack(tb, "attacker", "deff_dread")
	var foe := stack(tb, "defender", "nobz")
	put(tb, dread, Vector2i(3, 4))
	put(tb, foe, Vector2i(3 + int(dread["move"]) + 1, 4))
	var from := Vector2i(3 + int(dread["move"]), 4)
	var need := tb.charge_run(dread)
	check(int(dread["move"]) >= need, "the test's walk is long enough for a charge")
	check(tb.pistons(dread, need) == [2 * lo, 2 * hi] and tb.pistons(dread, need - 1) == [0, 0], "two machines ram home %d to %d on a charge, nothing without one" % [2 * lo, 2 * hi])
	bring_up(tb, dread)
	check(tb.reach(dread).has(from) and tb._steps(dread, from) >= need, "they can charge from %s" % str(from))
	var plain: Dictionary = tb._span(dread, foe, tb.melee_mult(dread, tb._steps(dread, from)))
	var fc: Dictionary = tb.forecast(dread, foe, false, from)
	check(fc["pistons"] == [2 * lo, 2 * hi], "the forecast names what the pistons add")
	check(int(fc["min"]) == int(plain["min"]) + 2 * lo and int(fc["max"]) == int(plain["max"]) + 2 * hi, "and counts it in the blow (%d to %d, of which the blow %d to %d)" % [int(fc["min"]), int(fc["max"]), int(plain["min"]), int(plain["max"])])
	# No armour turns it.
	var armour := int(foe["defense"])
	foe["defense"] = 500
	var hard: Dictionary = tb.forecast(dread, foe, false, from)
	var hard_plain: Dictionary = tb._span(dread, foe, tb.melee_mult(dread, tb._steps(dread, from)))
	check(int(hard_plain["max"]) < int(plain["min"]) and int(hard["min"]) - int(hard_plain["min"]) == 2 * lo and int(hard["max"]) - int(hard_plain["max"]) == 2 * hi, "against armour that turns most of the blow the pistons deal the same")
	foe["defense"] = armour
	tb.take_events()
	tb.act({"type": "attack", "target": foe["uid"], "from": from})
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and int(hits[0].get("pistons", 0)) >= 2 * lo and int(hits[0].get("pistons", 0)) <= 2 * hi, "the hit says what the pistons dealt (%d)" % (int(hits[0].get("pistons", 0)) if hits.size() == 1 else -1))
	check(hits.size() == 1 and hits[0].get("charge", false) and int(hits[0]["dmg"]) >= int(fc["min"]) and int(hits[0]["dmg"]) <= int(fc["max"]), "and the whole blow is what was forecast")
	# Beside the enemy there is no charge and no ramming.
	bring_up(tb, dread)
	if not tb.over and dread["total_hp"] > 0 and foe["total_hp"] > 0:
		var still: Dictionary = tb.forecast(dread, foe, false, dread["cell"])
		check(still["pistons"] == [0, 0], "a blow from where it stands rams nothing home")
		tb.take_events()
		tb.act({"type": "attack", "target": foe["uid"]})
		check(tb.take_events().any(func(e): return e["t"] == "hit" and not e.has("pistons")), "and the hit says nothing of pistons")


## Shooty Power Trip (decision 0079): the Killa Kans' die, rolled with every shot of
## their own turn.
func test_shooty_power_trip() -> void:
	var info := TacticalBattle.trait_info("shooty_power_trip")
	var harm := int(info.get("harm", 0))
	var more := int(info.get("more", 0))
	var pct := int(info.get("pct", 0))
	var more_pct := int(info.get("more_pct", 0))
	var toll_pct := int(info.get("toll_pct", 0))
	check(harm > 0 and more > 0 and harm + more < 6 and pct > 0 and more_pct > pct and toll_pct > 0 and TacticalBattle.unit_traits("killa_kans").has("shooty_power_trip"), "the Killa Kans roll their die: %d faces wound them (%d%%), %d give +%d%%, the rest +%d%%" % [harm, toll_pct, more, more_pct, pct])
	var words := String(info["text"])
	check(words.contains("%d%% of their health" % toll_pct) and words.contains("%d%% more" % pct) and words.contains("%d%% more" % more_pct), "the trait's words carry the data's numbers")
	check(not TacticalBattle.unit_traits("deff_dread").has("shooty_power_trip") and not TacticalBattle.unit_traits("gretchin").has("shooty_power_trip"), "the Deff Dread and the Gretchin roll none")
	var tb := TacticalBattle.new(battle_of([{"unit": "killa_kans", "count": 6}], [{"unit": "nobz", "count": 100}]))
	clear_obstacles(tb)
	var kans := stack(tb, "attacker", "killa_kans")
	var foe := stack(tb, "defender", "nobz")
	put(tb, kans, Vector2i(2, 4))
	put(tb, foe, Vector2i(tb.cols - 2, 4))
	bring_up(tb, kans)
	var toll := tb.trip_toll(kans)
	check(toll == int(round(int(kans["total_hp"]) * toll_pct / 100.0)) and toll > 0, "a bad die takes %d of their %d health" % [toll, int(kans["total_hp"])])
	var mult := tb.range_mult(kans, kans["cell"], foe)
	var fc: Dictionary = tb.forecast(kans, foe, true, kans["cell"])
	var best: Dictionary = tb._span(kans, foe, mult * (1.0 + more_pct / 100.0), true)
	var hurt := kans.duplicate()
	Powers.take(hurt, toll)
	var worst: Dictionary = tb._span(hurt, foe, mult, true)
	check(int(fc["trip"]) == pct and int(fc["trip_more"]) == more_pct and int(fc["trip_toll"]) == toll, "the forecast names the die: +%d%% or +%d%%, or %d of their own health" % [pct, more_pct, toll])
	check(int(fc["max"]) == int(best["max"]) and int(fc["min"]) == int(worst["min"]), "it runs from the wounded stack's plain shot to the luckiest die (%d to %d)" % [int(fc["min"]), int(fc["max"])])
	# The three faces, one after another.
	info["harm"] = 6
	info["more"] = 0
	var hp := int(kans["total_hp"])
	tb.take_events()
	tb.act({"type": "shoot", "target": foe["uid"]})
	var evs: Array = tb.take_events()
	var ticks: Array = evs.filter(func(e): return e["t"] == "tick" and e.has("trip"))
	var hits: Array = evs.filter(func(e): return e["t"] == "hit")
	check(ticks.size() == 1 and int(ticks[0]["targets"][0]["dmg"]) == toll and String(ticks[0]["targets"][0]["why"]) == "trip", "a bad die: the guns kick back for %d before the shot" % toll)
	check(hits.size() == 1 and not hits[0].has("trip") and int(hits[0]["dmg"]) >= int(worst["min"]) and int(hits[0]["dmg"]) <= int(worst["max"]), "and the shot gains nothing")
	check(int(kans["total_hp"]) <= hp - toll, "the stack is that much the poorer")
	info["harm"] = 0
	info["more"] = 6
	bring_up(tb, kans)
	var top: Dictionary = tb._span(kans, foe, tb.range_mult(kans, kans["cell"], foe) * (1.0 + more_pct / 100.0), true)
	var sure: Dictionary = tb.forecast(kans, foe, true, kans["cell"])
	check(int(sure["trip_toll"]) == 0 and int(sure["min"]) == int(top["min"]) and int(sure["max"]) == int(top["max"]), "with only lucky faces the forecast is the lucky shot")
	hp = int(kans["total_hp"])
	tb.take_events()
	tb.act({"type": "shoot", "target": foe["uid"]})
	evs = tb.take_events()
	hits = evs.filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and int(hits[0].get("trip", 0)) == more_pct and int(hits[0]["dmg"]) >= int(top["min"]) and int(hits[0]["dmg"]) <= int(top["max"]), "the luckiest die: +%d%%" % more_pct)
	check(not evs.any(func(e): return e["t"] == "tick" and e.has("trip")) and int(kans["total_hp"]) == hp, "and nothing kicks back")
	info["more"] = 0
	bring_up(tb, kans)
	var mid: Dictionary = tb._span(kans, foe, tb.range_mult(kans, kans["cell"], foe) * (1.0 + pct / 100.0), true)
	tb.take_events()
	tb.act({"type": "shoot", "target": foe["uid"]})
	hits = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and int(hits[0].get("trip", 0)) == pct and int(hits[0]["dmg"]) >= int(mid["min"]) and int(hits[0]["dmg"]) <= int(mid["max"]), "the middle faces: +%d%%" % pct)
	info["harm"] = harm
	info["more"] = more
	# Over many dice each face comes as often as the data says.
	var bad := 0
	var good := 0
	var n := 3000
	for i in n:
		var c := kans.duplicate()
		var before := int(c["total_hp"])
		var m := tb._power_trip(c)
		if int(c["total_hp"]) < before:
			bad += 1
		elif m > 1.0 + pct / 100.0 + 0.001:
			good += 1
	tb.take_events()
	check(absf(bad * 6.0 / n - harm) < 0.2 and absf(good * 6.0 / n - more) < 0.2, "of %d dice %d wounded them and %d were the luckiest (%d and %d faces of six)" % [n, bad, good, harm, more])
	# The fire they answer with rolls no die.
	info["harm"] = 6
	var other := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 4}], [{"unit": "killa_kans", "count": 6}]))
	clear_obstacles(other)
	spend_miracles(other, "attacker")
	var guns := stack(other, "attacker", "retributors")
	var theirs := stack(other, "defender", "killa_kans")
	put(other, guns, Vector2i(3, 4))
	put(other, theirs, Vector2i(6, 4))
	bring_up(other, guns)
	other.take_events()
	other.act({"type": "shoot", "target": theirs["uid"]})
	evs = other.take_events()
	check(evs.any(func(e): return e["t"] == "back") and not evs.any(func(e): return e["t"] == "tick" and e.has("trip")), "Killa Kans who fire back roll no die")
	info["harm"] = harm


## Thievin' Scavengers (decision 0079): Gretchin by ground their side holds bring their
## hero points for its powers.
func test_thievin_scavengers() -> void:
	var info := TacticalBattle.trait_info("thievin_scavengers")
	var chance := int(info.get("chance", 0))
	var points := int(info.get("points", 0))
	check(chance > 0 and chance < 100 and points > 0 and TacticalBattle.unit_traits("gretchin").has("thievin_scavengers"), "the Gretchin scavenge: %d in 100 for %d points" % [chance, points])
	check(String(info["text"]).contains("%d points" % points), "the trait's words carry the data's number")
	check(not TacticalBattle.unit_traits("boyz").has("thievin_scavengers"), "Boyz do not")
	var tb := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 40}, {"unit": "boyz", "count": 30}], [{"unit": "chaos_marines", "count": 30}], Balance.typical_hero("warboss", 5)))
	tb.obstacles.clear()
	var grots := stack(tb, "attacker", "gretchin")
	var boyz := stack(tb, "attacker", "boyz")
	var boss := hero(tb, "attacker")
	var foe := stack(tb, "defender", "chaos_marines")
	var mid := Vector2i(tb.cols / 2, tb.rows / 2)
	check(tb.objectives.has(mid) and int(boss.get("pp_max", 0)) > points * 3, "the field has its objective and the Warboss a pool of %d" % int(boss.get("pp_max", 0)))
	var beside: Vector2i = Hex.neighbors(mid)[0]
	put(tb, foe, Vector2i(tb.cols - 1, 0))
	put(tb, boyz, mid)
	tb._take_ground(boyz)
	put(tb, grots, beside)
	tb.take_events()
	check(tb.objectives[mid] == "attacker" and tb.scavengers_at(mid, "attacker") == [grots] and tb.scavenging(grots) and not tb.scavenging(boyz), "Gretchin beside ground the Boyz hold are scavenging")
	info["chance"] = 100
	var top := int(boss["pp_max"])
	boss["pp"] = top - 2 * points - 1
	tb._scavenge()
	var evs: Array = tb.take_events().filter(func(e): return e["t"] == "scavenge")
	check(int(boss["pp"]) == top - points - 1 and evs.size() == 1 and int(evs[0]["points"]) == points and int(evs[0]["pp"]) == int(boss["pp"]) and evs[0]["cell"] == mid and int(evs[0]["slot"]) == int(grots["index"]), "the Warboss gets %d points back, and the battle tells it" % points)
	tb._scavenge()
	tb._scavenge()
	evs = tb.take_events().filter(func(e): return e["t"] == "scavenge")
	check(int(boss["pp"]) == top and evs.size() == 2 and int(evs[1]["points"]) == 1, "never past its pool: the last find is worth 1")
	tb._scavenge()
	check(tb.take_events().filter(func(e): return e["t"] == "scavenge").is_empty() and int(boss["pp"]) == top, "a full pool takes nothing")
	# Who does not scavenge.
	boss["pp"] = 0
	put(tb, grots, Vector2i(1, 0))
	tb._scavenge()
	check(int(boss["pp"]) == 0 and not tb.scavenging(grots), "Gretchin far from the ground bring nothing")
	put(tb, grots, beside)
	tb.objectives[mid] = "defender"
	tb._scavenge()
	check(int(boss["pp"]) == 0 and not tb.scavenging(grots), "nor by ground the enemy holds")
	tb.objectives[mid] = "attacker"
	info["chance"] = 0
	tb._scavenge()
	check(int(boss["pp"]) == 0, "nor when the die says no")
	info["chance"] = 100
	var hp := int(boss["total_hp"])
	boss["total_hp"] = 0
	tb._scavenge()
	check(int(boss["pp"]) == 0, "a fallen Warboss gets nothing")
	boss["total_hp"] = hp
	# Standing on the ground themselves counts too, and the round's beginning does it.
	put(tb, boyz, Vector2i(1, 2))
	put(tb, grots, mid)
	tb._take_ground(grots)
	tb.take_events()
	var round_now := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no == round_now and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	evs = tb.take_events().filter(func(e): return e["t"] == "scavenge")
	check(tb.round_no == round_now + 1 and int(boss["pp"]) == points and evs.size() == 1, "when the next round begins the Gretchin on the ground bring %d points" % points)
	# Over many rounds it comes as often as the data says.
	info["chance"] = chance
	var found := 0
	var n := 2000
	for i in n:
		boss["pp"] = 0
		tb._scavenge()
		if int(boss["pp"]) > 0:
			found += 1
	tb.take_events()
	check(absf(found * 100.0 / n - chance) < 3.5, "of %d rounds they found something in %d (%d in 100 expected)" % [n, found, chance])
	# A side without a hero loses nothing by it.
	var bare := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 40}], [{"unit": "chaos_marines", "count": 30}]))
	bare.obstacles.clear()
	put(bare, stack(bare, "attacker", "gretchin"), mid)
	bare._take_ground(stack(bare, "attacker", "gretchin"))
	info["chance"] = 100
	bare._scavenge()
	check(not bare.take_events().any(func(e): return e["t"] == "scavenge"), "with no hero there is nobody to bring it to")
	info["chance"] = chance


## Defenders of the Faith (decision 0080): ground the Sororitas hold stays theirs while
## Battle Sisters stand next to it.
func test_defenders_of_the_faith() -> void:
	var info := TacticalBattle.trait_info("defenders_of_the_faith")
	var near := int(info.get("reach", 0))
	check(near == 1 and TacticalBattle.unit_traits("battle_sisters").has("defenders_of_the_faith"), "the Battle Sisters carry Defenders of the Faith (next to the ground: %d hex)" % near)
	var tb := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 30}, {"unit": "seraphim", "count": 10}], [{"unit": "nobz", "count": 20}, {"unit": "boyz", "count": 30}], Balance.typical_hero("canoness", 5)))
	tb.obstacles.clear()
	var centre := Vector2i(tb.cols / 2, tb.rows / 2)
	var sisters := stack(tb, "attacker", "battle_sisters")
	var seraphim := stack(tb, "attacker", "seraphim")
	var lady := hero(tb, "attacker")
	var nobz := stack(tb, "defender", "nobz")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, sisters, centre + Vector2i(-1, 0))
	put(tb, seraphim, centre + Vector2i(-2, 1))
	put(tb, lady, Vector2i(0, 0))
	put(tb, nobz, centre + Vector2i(2, 0))
	put(tb, boyz, Vector2i(tb.cols - 1, tb.rows - 1))
	check(tb.can_take(nobz, centre) and tb.can_take(seraphim, centre) and not tb.defending_ground(sisters), "free ground is anyone's, whoever stands beside it")
	bring_up(tb, seraphim)
	check(tb.act({"type": "move", "to": centre}) == "" and tb.objectives[centre] == "attacker", "the Seraphim take the ground")
	put(tb, seraphim, centre + Vector2i(-3, 2))
	check(tb.defenders_at(centre, "attacker") == [sisters] and tb.defending_ground(sisters) and not tb.defending_ground(seraphim), "the Battle Sisters beside it defend it; the Seraphim who took it do not")
	check(not tb.can_take(nobz, centre) and not tb.can_take(sisters, centre), "an enemy cannot take it now (and nobody takes what is theirs)")
	check(BattleAI._ground_worth(tb, nobz, centre) == 0.0, "the battle AI sees nothing to gain by standing there")
	bring_up(tb, nobz)
	tb.take_events()
	check(tb.act({"type": "move", "to": centre}) == "" and nobz["cell"] == centre and tb.objectives[centre] == "attacker" and tb.held("attacker") == 1 and tb.held("defender") == 0, "the Nobz step onto it and it stays the Sisters'")
	var told: Array = tb.take_events().filter(func(e): return e["t"] == "defended")
	check(told.size() == 1 and told[0]["cell"] == centre and told[0]["side"] == "attacker" and int(told[0]["slot"]) == int(sisters["index"]) and int(told[0]["by"]) == int(nobz["index"]), "the screen is told who defended it against whom (%s)" % str(told))
	# A round begins with the Nobz still on it: nothing changes while the Sisters stand there.
	var round_then := tb.round_no
	var guard := 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.round_no == round_then + 1 and tb.objectives[centre] == "attacker" and not tb.take_events().any(func(e): return e["t"] == "defended" or e["t"] == "objective"), "a new round begins and the ground is still theirs, without another word")
	# The Sisters walk off: when the next round begins the Nobz have it.
	put(tb, sisters, centre + Vector2i(-3, 0))
	check(tb.can_take(nobz, centre) and BattleAI._ground_worth(tb, boyz, centre) > 0.0, "once the Sisters leave its side it can be taken")
	round_then = tb.round_no
	guard = 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.objectives[centre] == "defender" and tb.take_events().any(func(e): return e["t"] == "objective" and e["side"] == "defender"), "the next round begins and the Nobz standing on it take it")
	# Ground the Orks hold is not defended by Sisters, and the fallen defend nothing.
	check(tb.defenders_at(centre, "attacker").is_empty() and tb.defenders_at(centre, "defender").is_empty(), "nobody defends ground their side does not hold")
	var tb2 := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 30}, {"unit": "seraphim", "count": 10}], [{"unit": "nobz", "count": 20}]))
	tb2.obstacles.clear()
	var s2 := stack(tb2, "attacker", "battle_sisters")
	var n2 := stack(tb2, "defender", "nobz")
	put(tb2, stack(tb2, "attacker", "seraphim"), Vector2i(0, 0))
	put(tb2, s2, centre + Vector2i(-1, 0))
	put(tb2, n2, centre + Vector2i(2, 0))
	tb2.objectives[centre] = "attacker"
	check(not tb2.can_take(n2, centre), "ground the Sisters hold and stand beside")
	tb2._auto._apply_damage(s2, int(s2["total_hp"]))
	tb2._bury(s2)
	check(tb2.can_take(n2, centre) and tb2.defenders_at(centre, "attacker").is_empty(), "is anyone's again once they have fallen")
	bring_up(tb2, n2)
	check(tb2.act({"type": "move", "to": centre}) == "" and tb2.objectives[centre] == "defender", "and the Nobz take it")


## Impetuous Fervour (decision 0080): the Novitiates' every attack deals a little more,
## and much more at an enemy on or next to an objective; they begin before their line.
func test_impetuous_fervour() -> void:
	var info := TacticalBattle.trait_info("impetuous_fervour")
	var pct := int(info.get("pct", 0))
	var near_pct := int(info.get("near_pct", 0))
	check(pct > 0 and near_pct > pct and TacticalBattle.unit_traits("novitiates").has("impetuous_fervour"), "the Novitiates carry Impetuous Fervour (+%d%%, +%d%% at the ground)" % [pct, near_pct])
	check(String(info["text"]).contains("%d%% more damage" % pct) and String(info["text"]).contains("%d%% more to an enemy" % near_pct), "the trait's words carry the data's numbers")
	var army := [{"unit": "novitiates", "count": 30}, {"unit": "battle_sisters", "count": 10}]
	var tb := TacticalBattle.new(battle_of(army, [{"unit": "boyz", "count": 40}, {"unit": "nobz", "count": 10}], Balance.typical_hero("canoness", 5)))
	var ahead := int(TacticalBattle.trait_info("infiltrate").get("ahead", 0))
	check(TacticalBattle.unit_traits("novitiates").has("infiltrate") and stack(tb, "attacker", "novitiates")["cell"].x == tb.deploy_in() + 1 + ahead, "they are Infiltrators: they begin %d columns before their front rank" % ahead)
	clear_obstacles(tb)
	var nov := stack(tb, "attacker", "novitiates")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var boyz := stack(tb, "defender", "boyz")
	var nobz := stack(tb, "defender", "nobz")
	put(tb, nov, Vector2i(5, 4))
	put(tb, sisters, Vector2i(1, 1))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, nobz, Vector2i(12, 0))
	check(tb.fervour_pct(nov, boyz["cell"]) == pct and tb.fervour_pct(sisters, boyz["cell"]) == 0 and tb.fervour_pct(hero(tb, "attacker"), boyz["cell"]) == 0 and tb.fervour_pct(boyz, nov["cell"]) == 0, "away from any ground their attacks gain %d%%; nobody else's gain anything" % pct)
	bring_up(tb, nov)
	var plain := tb.forecast(nov, boyz, false, nov["cell"])
	check(int(plain["fervour"]) == pct and not plain["fervour_near"], "the forecast names the lesser fervour")
	# The same blow without the trait, for the size of it.
	nov["traits"] = (nov["traits"] as Array).filter(func(t): return t != "impetuous_fervour")
	var bare := tb.forecast(nov, boyz, false, nov["cell"])
	nov["traits"] = TacticalBattle.unit_traits("novitiates")
	check(int(bare["fervour"]) == 0 and absf(float(plain["max"]) / float(bare["max"]) - (1.0 + pct / 100.0)) < 0.03, "a blow deals %d%% more than it would without (%d against %d)" % [pct, int(plain["max"]), int(bare["max"])])
	tb.objectives[Vector2i(7, 4)] = ""
	var on := tb.forecast(nov, boyz, false, nov["cell"])
	check(int(on["fervour"]) == near_pct and on["fervour_near"] and absf(float(on["max"]) / float(bare["max"]) - (1.0 + near_pct / 100.0)) < 0.03, "at an enemy next to an objective it deals %d%% more (%d against %d)" % [near_pct, int(on["max"]), int(bare["max"])])
	tb.take_events()
	check(tb.act({"type": "attack", "target": boyz["uid"], "from": nov["cell"]}) == "", "they strike")
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("fervour", false) == true and int(hits[0]["dmg"]) >= int(on["min"]) and int(hits[0]["dmg"]) <= int(on["max"]), "the blow lands as forecast and says so (%s)" % str(hits))
	# Their blow back at whoever strikes them from the ground carries it too.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 10}], [{"unit": "novitiates", "count": 40}]))
	clear_obstacles(tb2)
	var b2 := stack(tb2, "attacker", "boyz")
	var n2 := stack(tb2, "defender", "novitiates")
	put(tb2, b2, Vector2i(6, 4))
	put(tb2, n2, Vector2i(7, 4))
	bring_up(tb2, b2)
	var back_plain := int(tb2.forecast(b2, n2, false, b2["cell"])["back_max"])
	tb2.objectives[b2["cell"]] = "attacker"
	var back_on := int(tb2.forecast(b2, n2, false, b2["cell"])["back_max"])
	check(back_on > back_plain and absf(float(back_on) / float(back_plain) - (100.0 + near_pct) / (100.0 + pct)) < 0.05, "their blow back at a striker who stands on an objective is the greater one (%d against %d)" % [back_on, back_plain])
	tb2.take_events()
	tb2.act({"type": "attack", "target": n2["uid"], "from": b2["cell"]})
	var backs: Array = tb2.take_events().filter(func(e): return e["t"] == "back")
	check(backs.size() == 1 and int(backs[0]["dmg"]) <= back_on and int(backs[0]["dmg"]) > 0, "and it is struck within what the forecast said (%s)" % str(backs))


## Storm of Retribution (decision 0080): the Retributors deal more to an enemy that has
## destroyed a stack of Sisters.
func test_storm_of_retribution() -> void:
	var pct := int(TacticalBattle.trait_info("storm_of_retribution").get("pct", 0))
	check(pct > 0 and TacticalBattle.unit_traits("retributors").has("storm_of_retribution"), "the Retributors carry Storm of Retribution (+%d%%)" % pct)
	check(String(TacticalBattle.trait_info("storm_of_retribution")["text"]).contains("%d%% more damage" % pct), "the trait's words carry the data's number")
	var tb := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 10}, {"unit": "battle_sisters", "count": 4}, {"unit": "scouts", "count": 2}], [{"unit": "nobz", "count": 40}, {"unit": "boyz", "count": 60}, {"unit": "meganobz", "count": 6}]))
	clear_obstacles(tb)
	tb._martyred["attacker"] = true   # no martyr's last blow in this test
	var ret := stack(tb, "attacker", "retributors")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var scouts := stack(tb, "attacker", "scouts")
	var nobz := stack(tb, "defender", "nobz")
	var boyz := stack(tb, "defender", "boyz")
	var mega := stack(tb, "defender", "meganobz")
	put(tb, ret, Vector2i(2, 4))
	put(tb, sisters, Vector2i(6, 4))
	put(tb, scouts, Vector2i(6, 7))
	put(tb, nobz, Vector2i(7, 4))
	put(tb, boyz, Vector2i(7, 7))
	put(tb, mega, Vector2i(7, 1))
	check(int(ret.get("storm_pct", 0)) == pct and not sisters.has("storm_pct"), "the Retributors carry the percent, other Sisters do not")
	var before := tb.forecast(ret, nobz, true, ret["cell"])
	check(int(before["storm"]) == 0 and not tb.marked_for_retribution(nobz), "nobody has fallen: a shot is an ordinary shot")
	# The Nobz destroy the Battle Sisters, the Boyz the Scouts.
	bring_up(tb, nobz)
	check(tb.act({"type": "attack", "target": sisters["uid"], "from": nobz["cell"]}) == "" and sisters["total_hp"] <= 0, "the Nobz destroy the Battle Sisters")
	bring_up(tb, boyz)
	check(tb.act({"type": "attack", "target": scouts["uid"], "from": boyz["cell"]}) == "" and scouts["total_hp"] <= 0, "the Boyz destroy the Scouts who march with them")
	check((nobz.get("felled", []) as Array) == ["sororitas"] and (boyz.get("felled", []) as Array) == ["space_marines"] and not mega.has("felled"), "each is remembered for whom it destroyed")
	check(tb.marked_for_retribution(nobz) and not tb.marked_for_retribution(boyz) and not tb.marked_for_retribution(mega), "the Nobz are marked for retribution; whoever felled other troops is not")
	check(tb.storm_pct(ret, nobz) == pct and tb.storm_pct(ret, boyz) == 0 and tb.storm_pct(ret, mega) == 0, "the storm is for the Nobz alone")
	var after := tb.forecast(ret, nobz, true, ret["cell"])
	check(int(after["storm"]) == pct and absf(float(after["max"]) / float(before["max"]) - (1.0 + pct / 100.0)) < 0.03, "a shot at them deals %d%% more (%d against %d)" % [pct, int(after["max"]), int(before["max"])])
	check(int(tb.forecast(ret, boyz, true, ret["cell"])["storm"]) == 0, "a shot at the Boyz gains nothing")
	bring_up(tb, ret)
	tb.take_events()
	check(tb.act({"type": "shoot", "target": nobz["uid"]}) == "", "the Retributors fire")
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("storm", false) and int(hits[0]["dmg"]) >= int(after["min"]) and int(hits[0]["dmg"]) <= int(after["max"]), "the shot lands as forecast and says so (%s)" % str(hits))
	# A stack raised from the dead and destroyed again marks its new destroyer.
	sisters["total_hp"] = int(sisters["hp_each"])
	sisters["count"] = 1
	sisters["cell"] = Vector2i(6, 7)
	tb._stand_up(sisters)
	bring_up(tb, boyz)
	check(tb.act({"type": "attack", "target": sisters["uid"], "from": boyz["cell"]}) == "" and sisters["total_hp"] <= 0, "the Battle Sisters are raised and the Boyz destroy them")
	check((boyz.get("felled", []) as Array).has("sororitas") and tb.marked_for_retribution(boyz), "whoever destroys them the second time is marked as well")
	# A hero who destroys Sisters with a power is marked as well.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 10}, {"unit": "battle_sisters", "count": 1}], [{"unit": "boyz", "count": 30}], null, Balance.typical_hero("weirdboy", 8)))
	clear_obstacles(tb2)
	tb2._martyred["attacker"] = true
	var s2 := stack(tb2, "attacker", "battle_sisters")
	var weird := hero(tb2, "defender")
	put(tb2, s2, Vector2i(6, 4))
	put(tb2, weird, Vector2i(9, 4))
	bring_up(tb2, weird)
	check(tb2.act({"type": "cast", "power": TacticalBattle.WARP_BLAST, "target": s2["uid"]}) == "" and s2["total_hp"] <= 0, "a Weirdboy's warp blast destroys a lone Sister")
	check(tb2.marked_for_retribution(weird) and tb2.storm_pct(stack(tb2, "attacker", "retributors"), weird) == pct, "and the Retributors' storm is for him")
	# The mark is nothing once no Retributors live.
	tb2._auto._apply_damage(stack(tb2, "attacker", "retributors"), 100000)
	check(not tb2.marked_for_retribution(weird), "with no Retributors left nobody is marked")


## Sworn Protectors (decision 0080): the Celestian Sacresants take less while their
## Canoness or Hospitaller lives.
func test_sworn_protectors() -> void:
	var info := TacticalBattle.trait_info("sworn_protectors")
	var ward := int(info.get("ward_pct", 0))
	check(ward > 0 and ward < 50 and TacticalBattle.unit_traits("celestian_sacresants").has("sworn_protectors") and (info.get("leaders", []) as Array).has("canoness") and (info.get("leaders", []) as Array).has("hospitaller"), "the Celestian Sacresants carry Sworn Protectors (%d%% less damage while a Canoness or a Hospitaller leads them)" % ward)
	check(String(info["text"]).contains("%d%% less damage" % ward), "the trait's words carry the data's number")
	var sisters := [{"unit": "celestian_sacresants", "count": 10}, {"unit": "battle_sisters", "count": 20}, {"unit": "nobz", "count": 5}]
	var marines := [{"unit": "tactical_marines", "count": 30}]
	var led := {}
	for cls in ["canoness", "hospitaller"]:
		var tb := TacticalBattle.new(battle_of(marines, sisters, null, Balance.typical_hero(cls, 5)))
		clear_obstacles(tb)
		var tac := stack(tb, "attacker", "tactical_marines")
		var sac := stack(tb, "defender", "celestian_sacresants")
		var bs := stack(tb, "defender", "battle_sisters")
		var nobz := stack(tb, "defender", "nobz")
		var lady := hero(tb, "defender")
		put(tb, tac, Vector2i(3, 4))
		put(tb, sac, Vector2i(7, 4))
		put(tb, bs, Vector2i(7, 6))
		put(tb, nobz, Vector2i(7, 2))
		put(tb, lady, Vector2i(tb.cols - 1, 0))
		check(tb.lead_ward(sac) == ward and int(sac.get("lead_ward_pct", 0)) == ward and tb.lead_trait(sac) == "sworn_protectors", "with their %s alive, wherever she stands, the Sacresants are warded %d%%" % [cls, ward])
		check(tb.lead_ward(bs) == 0 and tb.lead_ward(lady) == 0 and tb.lead_ward(nobz) == 0 and tb.lead_trait(nobz) == "", "the Battle Sisters and she herself are not, nor Nobz who march under her")
		bring_up(tb, tac)
		led = tb.forecast(tac, sac, true, tac["cell"])
		check(absf(Powers.taken_multiplier(sac) - (100 - ward) / 100.0) < 0.001, "powers harm them %d%% less too" % ward)
		tb._auto._apply_damage(lady, int(lady["total_hp"]))
		tb._refresh_auras()
		check(int(sac.get("lead_ward_pct", 0)) == 0 and tb.lead_ward(sac) == 0, "the %s falls, and the ward with her" % cls)
		var after := tb.forecast(tac, sac, true, tac["cell"])
		check(int(after["max"]) > int(led["max"]) and absi(int(led["max"]) - int(round(int(after["max"]) * (100 - ward) / 100.0))) <= 1, "the same shot now deals more (%d against %d)" % [int(after["max"]), int(led["max"])])
	var tb3 := TacticalBattle.new(battle_of(marines, sisters, null, Balance.typical_hero("warboss", 5)))
	clear_obstacles(tb3)
	check(tb3.lead_ward(stack(tb3, "defender", "celestian_sacresants")) == 0 and tb3.lead_trait(stack(tb3, "defender", "nobz")) == "da_boss_ladz", "under a Warboss the Sacresants have no ward, and the Nobz have theirs")


## Wisdom of the Ancients (decision 0081): Space Marines on foot near a Dreadnought deal more.
func test_wisdom_of_the_ancients() -> void:
	var info := TacticalBattle.trait_info("wisdom_of_the_ancients")
	var pct := int(info.get("pct", 0))
	var near := int(info.get("reach", 0))
	check(pct > 0 and near > 0 and TacticalBattle.unit_traits("dreadnought").has("wisdom_of_the_ancients"), "the Dreadnought carries Wisdom of the Ancients (+%d%% within %d hexes)" % [pct, near])
	check(String(info["text"]).contains("%d hexes" % near) and String(info["text"]).contains("%d%% more damage" % pct), "the trait's words carry the data's numbers")
	var tb := TacticalBattle.new(battle_of([{"unit": "dreadnought", "count": 1}, {"unit": "tactical_marines", "count": 20}, {"unit": "land_raider", "count": 1}, {"unit": "battle_sisters", "count": 10}], [{"unit": "boyz", "count": 200}], Balance.typical_hero("captain", 1)))
	clear_obstacles(tb)
	spend_oath(tb, "attacker")
	var dread := stack(tb, "attacker", "dreadnought")
	var tac := stack(tb, "attacker", "tactical_marines")
	var raider := stack(tb, "attacker", "land_raider")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var captain := hero(tb, "attacker")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, captain, Vector2i(0, 0))
	put(tb, dread, Vector2i(3, 4))
	put(tb, tac, Vector2i(3 + near, 4))
	put(tb, raider, Vector2i(2, 4))
	put(tb, sisters, Vector2i(3, 5))
	put(tb, boyz, Vector2i(9, 4))
	check(tb.wisdom_at(tac, tac["cell"]) == pct and int(tac.get("wisdom_pct", 0)) == pct, "Tactical Marines %d hexes from it have its wisdom" % near)
	check(tb.wisdom_at(tac, Vector2i(4 + near, 4)) == 0, "and not one hex farther")
	check(int(raider.get("wisdom_pct", 0)) == 0 and int(sisters.get("wisdom_pct", 0)) == 0 and int(dread.get("wisdom_pct", 0)) == 0 and int(captain.get("wisdom_pct", 0)) == 0, "a Land Raider beside it, Sisters who march with it, the Dreadnought itself and a Captain far off have none")
	check(tb.wisdom_at(captain, Vector2i(3, 3)) == pct, "the Captain would have it next to the Dreadnought")
	var with := tb.forecast(tac, boyz, true, tac["cell"])
	check(int(with["wisdom"]) == pct and not with["wisdom_lost"], "the forecast names it")
	var beyond := tb.forecast(tac, boyz, true, Vector2i(4 + near, 4))
	check(int(beyond["wisdom"]) == 0 and beyond["wisdom_lost"], "a shot from beyond its reach goes without it, and the forecast says so")
	bring_up(tb, tac)
	with = tb.forecast(tac, boyz, true, tac["cell"])
	tb.take_events()
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) == "", "the Tactical Marines fire")
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("wisdom", false) and int(hits[0]["dmg"]) >= int(with["min"]) and int(hits[0]["dmg"]) <= int(with["max"]), "the shot lands as forecast and says so (%s)" % str(hits))
	# The Dreadnought walks away, then falls.
	put(tb, dread, Vector2i(0, 8))
	var without := tb.forecast(tac, boyz, true, tac["cell"])
	check(int(tac.get("wisdom_pct", 0)) == 0 and int(without["wisdom"]) == 0 and absf(float(with["max"]) / float(without["max"]) - (1.0 + pct / 100.0)) < 0.03, "without it the same shot deals %d%% less (%d against %d)" % [pct, int(without["max"]), int(with["max"])])
	put(tb, dread, Vector2i(3, 4))
	check(int(tac.get("wisdom_pct", 0)) == pct, "it comes back with the Dreadnought")
	tb._auto._apply_damage(dread, int(dread["total_hp"]))
	tb._bury(dread)
	tb._refresh_auras()
	check(int(tac.get("wisdom_pct", 0)) == 0 and tb.wisdom_at(tac, tac["cell"]) == 0, "and is gone when it is destroyed")


## For the Dark Gods (decision 0081): ground the Cultists stand by when a round begins is
## sworn, and falls to an enemy only when a round begins with it standing there.
func test_for_the_dark_gods() -> void:
	var info := TacticalBattle.trait_info("for_the_dark_gods")
	check(int(info.get("reach", 0)) == 1 and TacticalBattle.unit_traits("cultists").has("for_the_dark_gods"), "the Cultists carry For the Dark Gods")
	var tb := TacticalBattle.new(battle_of([{"unit": "cultists", "count": 40}, {"unit": "raptors", "count": 10}], [{"unit": "nobz", "count": 20}, {"unit": "boyz", "count": 30}]))
	tb.obstacles.clear()
	var centre := Vector2i(tb.cols / 2, tb.rows / 2)
	var cultists := stack(tb, "attacker", "cultists")
	var raptors := stack(tb, "attacker", "raptors")
	var nobz := stack(tb, "defender", "nobz")
	var boyz := stack(tb, "defender", "boyz")   # faster than the Nobz: the round does not end with their step
	put(tb, cultists, centre + Vector2i(-1, 0))
	put(tb, raptors, centre + Vector2i(-2, 1))
	put(tb, boyz, centre + Vector2i(3, 0))
	put(tb, nobz, Vector2i(tb.cols - 1, tb.rows - 1))
	bring_up(tb, raptors)
	check(tb.act({"type": "move", "to": centre}) == "" and tb.objectives[centre] == "attacker" and not tb.sworn_ground(centre), "the Raptors take the ground; nothing is sworn yet")
	put(tb, raptors, Vector2i(0, 0))
	check(tb.can_take(boyz, centre), "until a round begins it can be taken like any ground")
	tb.take_events()
	var round_then := tb.round_no
	var guard := 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	var told: Array = tb.take_events().filter(func(e): return e["t"] == "sworn")
	check(tb.sworn_ground(centre) and told.size() == 1 and told[0]["cell"] == centre and told[0]["side"] == "attacker" and int(told[0]["slot"]) == int(cultists["index"]), "a round begins with the Cultists next to it: the ground is sworn to the Dark Gods (%s)" % str(told))
	check(not tb.can_take(boyz, centre) and tb.takes_later(boyz, centre) and not tb.takes_later(cultists, centre), "an enemy cannot take it by stepping onto it, only by standing there when a round begins")
	var later := BattleAI._ground_worth(tb, boyz, centre)
	tb.ground_sworn.erase(centre)
	var at_once := BattleAI._ground_worth(tb, boyz, centre)
	tb.ground_sworn[centre] = "attacker"
	check(later > 0.0 and absf(later - at_once * BattleAI.SWORN_LATER) < 0.001, "the battle AI still sees something to gain by standing there, less than by taking it at once (%.1f against %.1f)" % [later, at_once])
	# The Cultists walk off and fall: the ground stays sworn.
	put(tb, cultists, Vector2i(0, 4))
	tb._auto._apply_damage(cultists, int(cultists["total_hp"]))
	tb._bury(cultists)
	check(tb.sworn_ground(centre) and not tb.can_take(boyz, centre), "it stays sworn when they have left it and fallen")
	bring_up(tb, boyz)
	tb.take_events()
	var why := tb.act({"type": "move", "to": centre})
	check(why == "" and boyz["cell"] == centre and tb.objectives[centre] == "attacker" and tb.held("defender") == 0, "the Boyz step onto it and it stays with Chaos (%s, at %s, held by %s, round %d)" % [why, str(boyz["cell"]), str(tb.objectives[centre]), tb.round_no])
	var refused: Array = tb.take_events().filter(func(e): return e["t"] == "defended")
	check(refused.size() == 1 and refused[0].get("sworn", false) and refused[0]["side"] == "attacker" and int(refused[0]["by"]) == int(boyz["index"]), "the screen is told the ground is sworn (%s)" % str(refused))
	round_then = tb.round_no
	guard = 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.objectives[centre] == "defender" and not tb.sworn_ground(centre) and tb.take_events().any(func(e): return e["t"] == "objective" and e["side"] == "defender"), "the next round begins with the Boyz on it: they take it, and the oath is over")
	# Ground nobody holds is not sworn, and Cultists do not swear the enemy's.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "cultists", "count": 40}], [{"unit": "nobz", "count": 20}]))
	tb2.obstacles.clear()
	put(tb2, stack(tb2, "attacker", "cultists"), centre + Vector2i(-1, 0))
	tb2._swear_ground()
	check(not tb2.sworn_ground(centre), "free ground is not sworn")
	tb2.objectives[centre] = "defender"
	tb2._swear_ground()
	check(not tb2.sworn_ground(centre) and tb2.can_take(stack(tb2, "attacker", "cultists"), centre), "nor the enemy's")


## Terrifying Assault (decision 0081): whoever the Raptors strike hand to hand strikes back weaker.
func test_terrifying_assault() -> void:
	var pct := int(TacticalBattle.trait_info("terrifying_assault").get("pct", 0))
	check(pct > 0 and pct < 100 and TacticalBattle.unit_traits("raptors").has("terrifying_assault"), "the Raptors carry Terrifying Assault (%d%%)" % pct)
	check(String(TacticalBattle.trait_info("terrifying_assault")["text"]).contains("%d%% weaker" % pct), "the trait's words carry the data's number")
	var tb := TacticalBattle.new(battle_of([{"unit": "raptors", "count": 20}, {"unit": "possessed", "count": 4}], [{"unit": "nobz", "count": 40}, {"unit": "boyz", "count": 60}]))
	clear_obstacles(tb)
	var raptors := stack(tb, "attacker", "raptors")
	var possessed := stack(tb, "attacker", "possessed")
	var nobz := stack(tb, "defender", "nobz")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, raptors, Vector2i(5, 4))
	put(tb, possessed, Vector2i(5, 7))
	put(tb, nobz, Vector2i(6, 4))
	put(tb, boyz, Vector2i(6, 7))
	check(tb.terror_mult(raptors, false) == (100 - pct) / 100.0 and tb.terror_mult(raptors, true) == 1.0 and tb.terror_mult(possessed, false) == 1.0, "their blows hand to hand carry it; nobody else's")
	bring_up(tb, raptors)
	var f := tb.forecast(raptors, nobz, false, raptors["cell"])
	raptors["traits"] = (raptors["traits"] as Array).filter(func(t): return t != "terrifying_assault")
	var plain := tb.forecast(raptors, nobz, false, raptors["cell"])
	raptors["traits"].append("terrifying_assault")
	check(int(f["terror"]) == pct and int(plain["terror"]) == 0 and int(f["max"]) == int(plain["max"]), "the forecast names it; the blow itself is no heavier")
	check(absi(int(f["back_max"]) - int(round(int(plain["back_max"]) * (100 - pct) / 100.0))) <= 1 and int(f["back_max"]) < int(plain["back_max"]), "the Nobz would strike back %d%% weaker (%d against %d)" % [pct, int(f["back_max"]), int(plain["back_max"])])
	tb.take_events()
	check(tb.act({"type": "attack", "target": nobz["uid"], "from": raptors["cell"]}) == "", "the Raptors strike")
	var ev: Array = tb.take_events()
	var hits: Array = ev.filter(func(e): return e["t"] == "hit")
	var backs: Array = ev.filter(func(e): return e["t"] == "back")
	check(hits.size() == 1 and hits[0].get("terror", false) and backs.size() == 1 and backs[0].get("terror", false) and int(backs[0]["dmg"]) >= int(f["back_min"]) and int(backs[0]["dmg"]) <= int(f["back_max"]), "the blow back lands as forecast and both say so (%s)" % str(backs))
	# When the Nobz strike the Raptors on their own turn, nothing is taken from the Raptors' answer or the Nobz' blow.
	var theirs := tb.forecast(nobz, raptors, false, nobz["cell"])
	check(int(theirs["terror"]) == 0, "the Nobz' own blow at them is an ordinary blow")
	bring_up(tb, possessed)
	check(int(tb.forecast(possessed, boyz, false, possessed["cell"])["terror"]) == 0, "the Possessed terrify nobody by this rule")


## Dark Ascension (decision 0081): a dark pact made near a Helbrute adds more.
func test_dark_ascension() -> void:
	var info := TacticalBattle.trait_info("dark_ascension")
	var pct := int(info.get("pct", 0))
	var near := int(info.get("reach", 0))
	var base := int(TacticalBattle.trait_info("dark_pact").get("pct", 0))
	check(pct > 0 and near > 0 and TacticalBattle.unit_traits("helbrute").has("dark_ascension"), "the Helbrute carries Dark Ascension (+%d%% within %d hexes)" % [pct, near])
	check(String(info["text"]).contains("%d hexes" % near) and String(info["text"]).contains("%d%% more damage" % pct), "the trait's words carry the data's numbers")
	var tb := TacticalBattle.new(battle_of([{"unit": "helbrute", "count": 1}, {"unit": "chaos_marines", "count": 20}, {"unit": "boyz", "count": 10}], [{"unit": "nobz", "count": 60}], Balance.typical_hero("chaos_lord", 3)))
	clear_obstacles(tb)
	var brute := stack(tb, "attacker", "helbrute")
	var csm := stack(tb, "attacker", "chaos_marines")
	var boyz := stack(tb, "attacker", "boyz")
	var lord := hero(tb, "attacker")
	var nobz := stack(tb, "defender", "nobz")
	put(tb, lord, Vector2i(3, 3))
	put(tb, brute, Vector2i(3, 4))
	put(tb, csm, Vector2i(3 + near, 4))
	put(tb, boyz, Vector2i(3, 5))
	put(tb, nobz, Vector2i(9, 4))
	check(tb.ascension_pct(csm) == pct and tb.pact_pct(csm) == base + pct, "Chaos Space Marines %d hexes from it: a pact adds %d%% and %d%% more" % [near, base, pct])
	check(tb.ascension_pct(csm, Vector2i(4 + near, 4)) == 0 and tb.pact_pct(csm, Vector2i(4 + near, 4)) == base, "one hex farther it adds the plain %d%%" % base)
	check(tb.ascension_pct(brute) == pct and tb.pact_pct(brute, Vector2i(12, 8)) == base + pct, "the Helbrute's own pacts carry it wherever it strikes from")
	check(tb.ascension_pct(lord) == pct and tb.ascension_pct(boyz) == 0 and tb.pact_pct(boyz) == 0, "the Chaos Lord beside it gains it too; Boyz make no pacts")
	bring_up(tb, csm)
	var plain := tb.forecast(csm, nobz, true, csm["cell"])
	var sworn := tb.forecast(csm, nobz, true, csm["cell"], true)
	check(int(sworn["pact"]) == base + pct and int(sworn["ascension"]) == pct and int(plain["ascension"]) == 0 and absf(float(sworn["max"]) / float(plain["max"]) - (1.0 + (base + pct) / 100.0)) < 0.03, "the forecast names it (%d against %d)" % [int(sworn["max"]), int(plain["max"])])
	var far := tb.forecast(csm, nobz, true, Vector2i(4 + near, 4), true)
	check(int(far["pact"]) == base and int(far["ascension"]) == 0, "a pact made after walking out of its reach is a plain pact")
	tb.take_events()
	check(tb.act({"type": "shoot", "target": nobz["uid"], "pact": true}) == "", "they fire with a pact")
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("pact", false) and hits[0].get("ascension", false), "the hit says so (%s)" % str(hits))
	tb._auto._apply_damage(brute, int(brute["total_hp"]))
	tb._bury(brute)
	check(tb.ascension_pct(csm) == 0 and tb.pact_pct(csm) == base and tb.ascension_pct(lord) == 0, "with the Helbrute destroyed a pact is a plain pact again")


## Scuttling Walker and Daemonforge (decision 0081): the Defiler walks over troops and
## wreckage, and its dark pacts are worth more.
func test_the_defiler() -> void:
	var forge := int(TacticalBattle.trait_info("daemonforge").get("pct", 0))
	var base := int(TacticalBattle.trait_info("dark_pact").get("pct", 0))
	check(forge > base and TacticalBattle.unit_traits("defiler").has("daemonforge") and TacticalBattle.unit_traits("defiler").has("scuttling_walker"), "the Defiler carries Scuttling Walker and Daemonforge (%d%%)" % forge)
	check(String(TacticalBattle.trait_info("daemonforge")["text"]).contains("%d%% damage" % forge) and String(TacticalBattle.trait_info("daemonforge")["text"]).contains("%d%%" % base), "the trait's words carry the data's numbers")
	var tb := TacticalBattle.new(battle_of([{"unit": "defiler", "count": 1}, {"unit": "helbrute", "count": 1}, {"unit": "cultists", "count": 30}], [{"unit": "nobz", "count": 60}]))
	tb.objectives.clear()
	tb.obstacles.clear()
	var defiler := stack(tb, "attacker", "defiler")
	var brute := stack(tb, "attacker", "helbrute")
	var cultists := stack(tb, "attacker", "cultists")
	var nobz := stack(tb, "defender", "nobz")
	put(tb, defiler, Vector2i(2, 4))
	put(tb, brute, Vector2i(0, 8))
	put(tb, nobz, Vector2i(10, 4))
	# A wall of wreckage and its own Cultists stand before it.
	for y in tb.rows:
		if y != 4:
			tb.obstacles[Vector2i(3, y)] = "wreck"
	put(tb, cultists, Vector2i(3, 4))
	check(tb.has_trait(defiler, "jump") and not tb.has_trait(brute, "jump"), "it moves as jump troops do; a Helbrute walks")
	check(tb.reach(defiler).has(Vector2i(4, 4)) and not tb.reach(defiler).has(Vector2i(3, 4)) and not tb.reach(defiler).has(Vector2i(3, 3)), "it may end its move beyond the wreckage and its own troops, never on them")
	put(tb, brute, Vector2i(2, 5))
	check(not tb.reach(brute).has(Vector2i(4, 5)), "the Helbrute beside it is shut in")
	put(tb, brute, Vector2i(0, 8))
	bring_up(tb, defiler)
	tb.take_events()
	check(tb.act({"type": "move", "to": Vector2i(4, 4)}) == "" and defiler["cell"] == Vector2i(4, 4), "the Defiler walks over them")
	var moves: Array = tb.take_events().filter(func(e): return e["t"] == "move")
	check(moves.size() == 1 and moves[0].get("jump", false) and moves[0].get("scuttle", false) and not moves[0].get("flight", false), "the move event says it scuttled over (%s)" % str(moves))
	check(tb.pact_pct(defiler) == forge and tb.pact_pct(cultists) == base, "its dark pact adds %d%%, the Cultists' %d%%" % [forge, base])
	var plain := tb.forecast(defiler, nobz, true, defiler["cell"])
	var sworn := tb.forecast(defiler, nobz, true, defiler["cell"], true)
	check(int(sworn["pact"]) == forge and absf(float(sworn["max"]) / float(plain["max"]) - (1.0 + forge / 100.0)) < 0.03, "the forecast shows it (%d against %d)" % [int(sworn["max"]), int(plain["max"])])
	put(tb, brute, Vector2i(4, 5))
	check(tb.pact_pct(defiler) == forge + int(TacticalBattle.trait_info("dark_ascension").get("pct", 0)), "and a Helbrute beside it adds its Dark Ascension on top")


## Dark pacts (decision 0069): the troops of Chaos strike harder at a price the warp
## may ask first.
func test_dark_pacts() -> void:
	var info := TacticalBattle.trait_info("dark_pact")
	var pct := int(info.get("pct", 0))
	var fail := int(info.get("fail_pct", 0))
	var toll_pct := int(info.get("toll_pct", 0))
	check(pct > 0 and fail > 0 and fail < 100 and toll_pct > 0 and toll_pct < 50, "the data prices the pact (+%d%%, %d in 100, %d%% of the stack)" % [pct, fail, toll_pct])
	for id in ["cultists", "chaos_marines", "possessed", "helbrute", "raptors", "havocs", "chosen", "defiler"]:
		check(TacticalBattle.unit_traits(id).has("dark_pact"), "the troops of Chaos make pacts: %s" % id)
	var blood := int(TacticalBattle.trait_info("unholy_bloodshed").get("pct", 0))
	check(blood > pct and TacticalBattle.unit_traits("possessed").has("unholy_bloodshed"), "the Possessed's first pact is worth more (+%d%%)" % blood)
	for failing in [false, true]:
		info["fail_pct"] = 100 if failing else 0
		var tb := TacticalBattle.new(battle_of([{"unit": "chaos_marines", "count": 30}, {"unit": "possessed", "count": 10}], [{"unit": "boyz", "count": 80}, {"unit": "nobz", "count": 12}]))
		clear_obstacles(tb)
		var csm := stack(tb, "attacker", "chaos_marines")
		var pos := stack(tb, "attacker", "possessed")
		var boyz := stack(tb, "defender", "boyz")
		var nobz := stack(tb, "defender", "nobz")
		put(tb, csm, Vector2i(3, 4))
		put(tb, pos, Vector2i(7, 2))
		put(tb, boyz, Vector2i(7, 4))
		put(tb, nobz, Vector2i(8, 2))
		bring_up(tb, csm)
		var plain := tb.forecast(csm, boyz, true, csm["cell"])
		var sworn := tb.forecast(csm, boyz, true, csm["cell"], true)
		var toll := tb.pact_toll(csm)
		if not failing:
			check(int(plain["pact"]) == 0 and int(sworn["pact"]) == pct and int(sworn["pact_toll"]) == toll and toll == int(round(int(csm["total_hp"]) * toll_pct / 100.0)), "a forecast names the pact's price (%s)" % str(sworn))
			check(absi(int(sworn["max"]) - int(round(int(plain["max"]) * (100 + pct) / 100.0))) <= 1 and int(sworn["min"]) < int(round(int(plain["min"]) * (100 + pct) / 100.0)) and int(sworn["min"]) > int(plain["min"]), "at best the whole stack strikes %d%% harder, at worst the thinned one (%d-%d against %d-%d)" % [pct, int(sworn["min"]), int(sworn["max"]), int(plain["min"]), int(plain["max"])])
			check(tb.can({"type": "shoot", "target": boyz["uid"], "pact": true}) == "", "the order is lawful")
		var hp := int(csm["total_hp"])
		tb.take_events()
		tb.act({"type": "shoot", "target": boyz["uid"], "pact": true})
		var ev: Array = tb.take_events()
		var due: Array = ev.filter(func(e): return e["t"] == "tick" and e.has("pact"))
		var hit: Dictionary = ev.filter(func(e): return e["t"] == "hit")[0]
		check(hit.get("pact", false) and int(hit["dmg"]) >= int(sworn["min"]) and int(hit["dmg"]) <= int(sworn["max"]), "the blow lands as forecast (%d in %d-%d)" % [int(hit["dmg"]), int(sworn["min"]), int(sworn["max"])])
		if failing:
			check(due.size() == 1 and int(due[0]["targets"][0]["dmg"]) == toll and ev.find(due[0]) < ev.find(hit), "the warp takes its due before the blow (%s)" % str(due))
			check(int(hit["dmg"]) <= int(round(int(plain["max"]) * (100 + pct) / 100.0 * (hp - toll) / hp)) + 1, "and the thinned stack strikes (%d)" % int(hit["dmg"]))
		else:
			check(due.is_empty() and int(hit["dmg"]) >= int(round(int(plain["min"]) * (100 + pct) / 100.0)) - 1, "the warp asks nothing and the whole stack strikes (%d)" % int(hit["dmg"]))
		# The Possessed: their first pact of the battle, then the ordinary one.
		if tb.over or pos["total_hp"] <= 0 or nobz["total_hp"] <= 0:
			check(false, "the test's armies still stand")
			continue
		bring_up(tb, pos)
		var first := tb.forecast(pos, nobz, false, pos["cell"], true)
		check(int(first["pact"]) == blood and not pos.get("bloodshed", false), "Unholy Bloodshed is forecast for the first pact (+%d%%)" % int(first["pact"]))
		tb.act({"type": "attack", "target": nobz["uid"], "from": pos["cell"], "pact": true})
		check(pos.get("bloodshed", false) and (pos["total_hp"] <= 0 or tb.pact_pct(pos) == pct), "and is spent by it")
		# Others make none, and the warp never takes the last of a stack.
		if not tb.over and boyz["total_hp"] > 0:
			bring_up(tb, boyz)
			check(tb.pact_pct(boyz) == 0 and tb.can({"type": "attack", "target": csm["uid"], "from": boyz["cell"], "pact": true}) != "", "Boyz make no pacts")
		var one := csm.duplicate()
		one["total_hp"] = 1
		one["count"] = 1
		check(tb.pact_toll(one) == 0, "the warp does not take the last of a stack")
	info["fail_pct"] = fail
	# The battle AI makes a pact for a blow that tells, not for a scratch.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "chaos_marines", "count": 30}], [{"unit": "boyz", "count": 80}, {"unit": "land_raider", "count": 4}]))
	clear_obstacles(tb2)
	var csm2 := stack(tb2, "attacker", "chaos_marines")
	var boyz2 := stack(tb2, "defender", "boyz")
	var tank := stack(tb2, "defender", "land_raider")
	put(tb2, csm2, Vector2i(3, 4))
	put(tb2, boyz2, Vector2i(6, 4))
	put(tb2, tank, Vector2i(12, 8))
	bring_up(tb2, csm2)
	var told: Dictionary = BattleAI._with_pact(tb2, csm2, {"type": "shoot", "target": boyz2["uid"]})
	var scratch: Dictionary = BattleAI._with_pact(tb2, csm2, {"type": "shoot", "target": tank["uid"]})
	check(told.get("pact", false) and not scratch.get("pact", false), "the battle AI swears for a volley into the Boyz and not for a scratch on a Land Raider (%s, %s)" % [str(told), str(scratch)])
	check(BattleAI._with_pact(tb2, csm2, {"type": "defend"}) == {"type": "defend"}, "and leaves other orders as they are")
	# The lords of Chaos make pacts of their own.
	check(TacticalBattle.hero_traits({"class_id": "chaos_lord"}) == ["dark_pact", "chance_for_glory"] and TacticalBattle.hero_traits({"class_id": "sorcerer"}) == ["dark_pact"] and TacticalBattle.hero_traits({"class_id": "captain"}) == ["oath_of_moment"] and TacticalBattle.hero_traits(null).is_empty(),
		"the data gives the lords of Chaos their pacts and the Chaos Lord his Chance for Glory")
	var tb3 := TacticalBattle.new(battle_of([{"unit": "cultists", "count": 20}], [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 40}], master("chaos_lord")))
	clear_obstacles(tb3)
	var lord := hero(tb3, "attacker")
	var boyz3 := stack(tb3, "defender", "boyz")
	put(tb3, lord, Vector2i(5, 4))
	put(tb3, boyz3, Vector2i(6, 4))
	put(tb3, stack(tb3, "defender", "gretchin"), Vector2i(12, 8))
	bring_up(tb3, lord)
	var blow := tb3.forecast(lord, boyz3, false, lord["cell"])
	var sworn3 := tb3.forecast(lord, boyz3, false, lord["cell"], true)
	check(int(sworn3["pact"]) == pct and int(sworn3["pact_toll"]) == tb3.pact_toll(lord) and int(sworn3["pact_slain"]) == 0 and int(sworn3["max"]) > int(blow["max"]), "a Chaos Lord may swear a pact with his own blow, at the price of his own blood (%s)" % str(sworn3))


## Decision 0073: the Chaos Lord takes his Chance for Glory when he chooses, once a
## battle, and it lasts the round: the blows he strikes and the ones he answers with.
func test_chance_for_glory() -> void:
	var glory := int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))
	check(glory > 0, "the data says what the chance adds (+%d%%)" % glory)
	var tb := TacticalBattle.new(battle_of([{"unit": "cultists", "count": 20}], [{"unit": "boyz", "count": 60}, {"unit": "gretchin", "count": 40}], master("chaos_lord")))
	clear_obstacles(tb)
	var lord := hero(tb, "attacker")
	var cultists := stack(tb, "attacker", "cultists")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, lord, Vector2i(5, 4))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, cultists, Vector2i(0, 0))
	put(tb, stack(tb, "defender", "gretchin"), Vector2i(12, 8))
	bring_up(tb, lord)
	check(tb.glory_problem(lord) == "" and tb.glory_problem(cultists) != "" and tb.glory_problem(boyz) != "" and tb.can({"type": "glory"}) == "",
		"the Chaos Lord may take it on his turn; his troops and the Orks have none to take")
	var plain := tb.forecast(lord, boyz, false, lord["cell"])
	check(int(plain["glory"]) == 0 and is_equal_approx(tb.glory_mult(lord), 1.0), "until he takes it his blow is an ordinary one")
	tb.take_events()
	tb.act({"type": "glory"})
	var said: Array = tb.take_events().filter(func(e): return e["t"] == "glory")
	check(said.size() == 1 and int(said[0]["from"]) == -1 and int(said[0]["pct"]) == glory and tb.active()["uid"] == lord["uid"] and int(lord.get("glory_pct", 0)) == glory,
		"taking it is told and leaves him his turn")
	check(tb.glory_problem(lord) != "" and tb.can({"type": "glory"}) != "", "and it is taken once a battle (%s)" % tb.glory_problem(lord))
	var blow := tb.forecast(lord, boyz, false, lord["cell"])
	check(int(blow["glory"]) == glory and absi(int(blow["max"]) - int(round(int(plain["max"]) * (100 + glory) / 100.0))) <= 2 and is_equal_approx(float(blow["mult"]), float(plain["mult"]) * (100 + glory) / 100.0),
		"his blow hand to hand is forecast with it (%d-%d against %d-%d)" % [int(blow["min"]), int(blow["max"]), int(plain["min"]), int(plain["max"])])
	check(int(tb.forecast(lord, boyz, true, lord["cell"])["glory"]) == 0, "a shot is not")
	tb.act({"type": "attack", "target": boyz["uid"], "from": lord["cell"]})
	var hit: Dictionary = tb.take_events().filter(func(e): return e["t"] == "hit")[0]
	check(hit.get("glory", false) and not hit.get("charge", false) and not hit.get("waaagh", false) and int(hit["dmg"]) >= int(blow["min"]) and int(hit["dmg"]) <= int(blow["max"]),
		"the blow lands as forecast and is told as his chance (%d in %d-%d)" % [int(hit["dmg"]), int(blow["min"]), int(blow["max"])])
	# Until the round ends the blows he answers with are struck with it too.
	var gretchin := stack(tb, "defender", "gretchin")
	put(tb, gretchin, Vector2i(5, 5))
	var back_with := tb.forecast(gretchin, lord, false, gretchin["cell"])
	lord.erase("glory_pct")
	var back_plain := tb.forecast(gretchin, lord, false, gretchin["cell"])
	lord["glory_pct"] = glory
	check(back_with["back"] and int(back_plain["back_max"]) > 0 and absi(int(back_with["back_max"]) - int(round(int(back_plain["back_max"]) * (100 + glory) / 100.0))) <= 2,
		"the blow he answers with in that round is struck with it as well (%d against %d)" % [int(back_with["back_max"]), int(back_plain["back_max"])])
	var round_now := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no == round_now and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	check(not tb.over and not lord.has("glory_pct") and lord.get("gloried", false) and tb.glory_problem(lord) != "", "the chance ends with the round and does not come again")
	bring_up(tb, lord)
	check(int(tb.forecast(lord, boyz, false, lord["cell"])["glory"]) == 0 and BattleAI.choose(tb, lord).get("type", "") != "glory", "his next blow is an ordinary one, and the battle AI asks for no second chance")

	# The battle AI takes the chance with a blow that uses it, and not to fell a stack
	# that falls anyway; while the enemy's champion lives it is kept for him.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "cultists", "count": 20}], [{"unit": "boyz", "count": 60}, {"unit": "gretchin", "count": 3}], master("chaos_lord")))
	clear_obstacles(tb2)
	var lord2 := hero(tb2, "attacker")
	var boyz2 := stack(tb2, "defender", "boyz")
	var few := stack(tb2, "defender", "gretchin")
	put(tb2, lord2, Vector2i(5, 4))
	put(tb2, stack(tb2, "attacker", "cultists"), Vector2i(0, 0))
	put(tb2, boyz2, Vector2i(12, 8))
	put(tb2, few, Vector2i(6, 4))
	lord2["powers"] = []
	bring_up(tb2, lord2)
	check(not BattleAI._takes_glory(tb2, lord2), "the battle AI does not take the chance to fell three Gretchin")
	put(tb2, few, Vector2i(12, 0))
	put(tb2, boyz2, Vector2i(6, 4))
	check(BattleAI._takes_glory(tb2, lord2) and BattleAI.choose(tb2, lord2) == {"type": "glory"}, "it takes it for a blow at sixty Boyz")
	# With little health left any blow that uses some of it will do.
	put(tb2, boyz2, Vector2i(12, 8))
	put(tb2, few, Vector2i(6, 4))
	var fc_few := tb2.forecast(lord2, few, false, lord2["cell"])
	few["count"] = int(fc_few["max"]) * 6 / 5 / int(few["hp_each"])   # a little more health than his blow takes
	few["total_hp"] = int(few["count"]) * int(few["hp_each"])
	check(int(fc_few["max"]) < int(few["total_hp"]) and not BattleAI._takes_glory(tb2, lord2), "a blow that would waste most of it is struck without it (%d-%d at %d health)" % [int(fc_few["min"]), int(fc_few["max"]), int(few["total_hp"])])
	lord2["total_hp"] = int(lord2["start_hp"]) / 4
	check(BattleAI._takes_glory(tb2, lord2), "unless the Chaos Lord has little health left: then he takes it before it is lost with him")


## A hero who has mastered its discipline and knows every battle power of it.
func master(class_id: String, level := 8) -> Dictionary:
	var h := Balance.typical_hero(class_id, level)
	h["skills"][String(Powers.discipline(h)["skill"])] = 4
	Powers.learn_all(h)
	return h


# --- Tests ---------------------------------------------------------------------------

func test_deployment() -> void:
	var b := skirmish(2, 3)
	var tb := TacticalBattle.new(b)
	check(tb.units.size() == b["attacker"]["stacks"].size() + b["defender"]["stacks"].size() + 2, "every stack and both heroes take the field")
	# In the open both lines begin one column in from their edges (decision 0060).
	var inward := tb.deploy_in()
	check(inward == int(TacticalBattle.cfg()["field"]["deploy_in"]["field"]) and inward == 1, "in the open the lines stand one column in")
	var seen := {}
	for u in tb.units:
		var c: Vector2i = u["cell"]
		check(tb.in_field(c), "%s stands on the field" % u["name"])
		check(not seen.has(c), "one unit per hex")
		check(not tb.obstacles.has(c), "nobody starts on wreckage")
		seen[c] = true
		var back := inward if u["side"] == "attacker" else tb.cols - 1 - inward
		var front := inward + 1 if u["side"] == "attacker" else tb.cols - 2 - inward
		if tb.has_trait(u, "infiltrate"):
			continue   # Infiltrators begin before the line (test_infiltrators)
		check(c.x == back or c.x == front, "%s deploys on its own side" % u["name"])
		if u["is_hero"] or u["ranged"]:
			check(c.x == back, "%s (shooter or hero) stands in the rear rank" % u["name"])
		check(tb.unit_at(c)["uid"] == u["uid"], "the field knows who stands where")
	for c in tb.obstacles:
		check(tb.obstacles.has(Vector2i(tb.cols - 1 - c.x, c.y)), "wreckage is mirrored, so the ground favours nobody")
		check(c.x >= 3 and c.x <= tb.cols - 4, "wreckage lies in the middle of the field")
	var ev: Array = tb.take_events()
	check(ev[0]["t"] == "deploy" and ev[0]["units"].size() == tb.units.size(), "the first event places everyone")
	check(ev[1]["t"] == "round" and int(ev[1]["n"]) == 1, "then round 1 begins")
	check(not tb.active().is_empty() and not tb.over, "somebody is ready to act")
	# A siege keeps its lines on the edges, so the garrison stays behind its wall; a lair's
	# guards stand as an army in the open does.
	var siege := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 10}], [{"unit": "cultists", "count": 10}], null, null, 7, "siege"))
	check(siege.deploy_in() == 0, "a siege's lines stay on the field's edges")
	for u in siege.units:
		check(u["cell"].x <= 1 or u["cell"].x >= siege.cols - 2, "%s stands on its edge in a siege" % u["name"])
	var lair := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 10}], [{"unit": "plague_zombies", "count": 10}], null, null, 7, "lair"))
	check(lair.deploy_in() == int(TacticalBattle.cfg()["field"]["deploy_in"]["lair"]), "a lair's lines stand as the data says")
	for c in lair.obstacles:
		check(c.x > lair.deploy_in() + 1 and c.x < lair.cols - 2 - lair.deploy_in(), "wreckage never lies in a line's own columns")


func test_turn_order_wait_and_defend() -> void:
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "seraphim", "count": 5}, {"unit": "terminators", "count": 3}],
		[{"unit": "boyz", "count": 10}, {"unit": "deff_dread", "count": 1}]))
	var fast := stack(tb, "attacker", "seraphim")
	var boyz := stack(tb, "defender", "boyz")
	check(tb.active()["uid"] == fast["uid"], "the fastest unit acts first")
	var order := tb.turn_order(8)
	check(order[0] == fast["uid"] and order[1] == boyz["uid"], "the order list starts with who acts now, then the next fastest")
	check(order.has(-1), "the list runs on into the next round")
	# Equal speed: the attacker's unit goes before the defender's.
	var term := stack(tb, "attacker", "terminators")
	var dread := stack(tb, "defender", "deff_dread")
	check(order.find(term["uid"]) < order.find(dread["uid"]), "equal speeds: the attacker goes first")
	# Wait: act after everyone else.
	check(tb.act({"type": "wait"}) == "", "the fastest unit waits")
	check(tb.active()["uid"] == boyz["uid"], "and the next unit acts")
	tb.act({"type": "defend"})
	check(boyz["defending"], "defending is remembered")
	var d_plain := int(boyz["defense"])
	check(tb._defense_of(boyz) == d_plain + maxi(1, int(ceil(d_plain * tb.rule("defend_pct", 30) / 100.0))), "a defending unit has more defence")
	tb.act({"type": "defend"})
	tb.act({"type": "defend"})
	check(tb.active()["uid"] == fast["uid"] and tb.round_no == 1, "the unit that waited acts last in the same round")
	check(tb.act({"type": "wait"}) != "", "nobody waits twice in one round")
	tb.act({"type": "defend"})
	check(tb.round_no == 2 and tb.active()["uid"] == fast["uid"], "then the next round starts with the fastest again")
	check(not fast["defending"], "defending ends when the unit's next turn comes")
	tb.act({"type": "defend"})
	check(tb.active()["uid"] == boyz["uid"] and not boyz["defending"], "and so for the others")


func test_moving() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 10}], [{"unit": "terminators", "count": 3}]))
	clear_obstacles(tb)
	var boyz := tb.active()
	var start: Vector2i = boyz["cell"]
	tb.obstacles[Vector2i(start.x + 1, start.y)] = "rubble"
	var r := tb.reach(boyz)
	check(not r.has(Vector2i(start.x + 1, start.y)), "wreckage cannot be entered")
	check(not r.has(start), "staying put is not a move")
	var far := 0
	for c in r:
		check(tb.is_free(c), "only free hexes are in reach")
		far = maxi(far, tb.path_to(boyz, c, r).size())
	check(far == int(boyz["move"]) and int(boyz["move"]) == int(boyz["speed"]), "a unit walks as many hexes as its speed")
	var beyond := Vector2i(start.x + 2, start.y)
	check(r.has(beyond) and tb.path_to(boyz, beyond, r).size() > 2, "the way round wreckage is longer")
	var path := tb.path_to(boyz, beyond, r)
	check(tb.act({"type": "move", "to": beyond}) == "", "it moves")
	check(boyz["cell"] == beyond and tb.unit_at(beyond)["uid"] == boyz["uid"] and tb.unit_at(start).is_empty(), "and stands on the new hex")
	var ev: Array = tb.take_events()
	var mv: Dictionary = ev[-1]
	check(mv["t"] == "move" and mv["from"] == start and mv["path"] == path and mv["path"][-1] == beyond, "the move event carries the path walked")
	var prev := start
	for c in path:
		check(Hex.distance(prev, c) == 1, "each step goes to a neighbouring hex")
		prev = c
	# Units block the way too.
	var term := tb.active()
	check(not tb.reach(term).has(beyond), "nobody can stand on another unit")


func test_jump_troops() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "stormboyz", "count": 10}], [{"unit": "terminators", "count": 3}]))
	clear_obstacles(tb)
	var jumpers := tb.active()
	check(tb.has_trait(jumpers, "jump"), "stormboyz have jump packs (data/tactics.json)")
	var start: Vector2i = jumpers["cell"]
	# A ring of wreckage that would pen in anyone on foot.
	for nb in Hex.neighbors(start):
		if tb.in_field(nb):
			tb.obstacles[nb] = "rubble"
	var r := tb.reach(jumpers)
	check(not r.is_empty(), "jump troops leap over wreckage")
	var ok := true
	for c in r:
		ok = ok and tb.is_free(c) and Hex.distance(start, c) <= int(jumpers["move"])
	check(ok, "they land on a free hex within their speed")
	var count := 0
	for x in tb.cols:
		for y in tb.rows:
			var c := Vector2i(x, y)
			if c != start and tb.is_free(c) and Hex.distance(start, c) <= int(jumpers["move"]):
				count += 1
	check(r.size() == count, "every free hex in range can be reached")
	var to: Vector2i = r.keys()[0]
	check(tb.path_to(jumpers, to, r) == [to], "a jump is one leap")
	tb.act({"type": "move", "to": to})
	check(tb.take_events()[-1].get("jump", false), "the move event says it was a jump")
	# On foot the same ring holds a unit in place.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 10}], [{"unit": "terminators", "count": 3}]))
	clear_obstacles(tb2)
	for nb in Hex.neighbors(tb2.active()["cell"]):
		if tb2.in_field(nb):
			tb2.obstacles[nb] = "rubble"
	check(tb2.reach(tb2.active()).is_empty(), "troops on foot are penned in by it")


func test_shooting_and_range() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 4}], [{"unit": "boyz", "count": 30}, {"unit": "burna_boyz", "count": 6}]))
	clear_obstacles(tb)
	var guns := stack(tb, "attacker", "retributors")
	var boyz := stack(tb, "defender", "boyz")
	var burnas := stack(tb, "defender", "burna_boyz")
	var full := tb.range_of(guns)
	var beyond: float = tb.rule("long_range_pct", 40) / 100.0
	check(full == TacticalBattle.unit_range("retributors") and full > int(tb.rule("range_full", 5)), "heavy weapons reach further than the guns of the line")
	put(tb, guns, Vector2i(0, 4))
	put(tb, boyz, Vector2i(full, 4))
	put(tb, burnas, Vector2i(tb.cols - 1, 4))
	bring_up(tb, guns)
	check(tb.can_shoot(guns), "a free shooter can shoot")
	check(tb.range_mult(guns, guns["cell"], boyz) == 1.0, "full damage within the weapon's reach")
	check(is_equal_approx(tb.range_mult(guns, guns["cell"], burnas), beyond) and beyond < 1.0, "reduced damage beyond it")
	var near := tb.forecast(guns, boyz, true, guns["cell"])
	var ratio := AutoResolver.damage_multiplier(int(guns["attack"]), tb._defense_of(boyz))
	check(int(near["min"]) == int(round(14 * 4 * ratio)) and int(near["max"]) == int(round(20 * 4 * ratio)), "the forecast is the quick battle's damage formula")
	check(not near["back"], "troops without guns cannot fire back")
	var far := tb.forecast(guns, burnas, true, guns["cell"])
	check(far["back"] and int(far["back_max"]) > 0, "a free enemy shooter fires back")
	check(is_equal_approx(float(far["mult"]), beyond), "the forecast shows the long-range penalty")
	var hp_before := int(boyz["total_hp"])
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) == "", "it shoots")
	var dealt := hp_before - int(boyz["total_hp"])
	check(dealt >= int(near["min"]) and dealt <= int(near["max"]), "damage falls inside the forecast (%d in %d-%d)" % [dealt, near["min"], near["max"]])
	var ev: Array = tb.take_events()
	check(ev[-1]["t"] == "hit" and ev[-1]["ranged"] and int(ev[-1]["dmg"]) == dealt, "a ranged hit event")
	check(not guns["retaliated"] and int(guns["total_hp"]) == int(guns["start_hp"]), "and no blow comes back")
	# Return fire happens once a round.
	bring_up(tb, guns)
	var mine := int(guns["total_hp"])
	tb.act({"type": "shoot", "target": burnas["uid"]})
	if int(burnas["total_hp"]) > 0:
		check(int(guns["total_hp"]) < mine and burnas["retaliated"], "shooters trade fire")
	check(not stack(tb, "attacker", "retributors").is_empty() and tb.act({"type": "shoot", "target": 99}) != "", "a shot needs a living enemy")


func test_weapons_reach() -> void:
	# Decision 0060: every shooter's weapon has its reach; the data lists the short and the heavy.
	var ranges: Dictionary = TacticalBattle.cfg()["ranges"]
	var line := int(TacticalBattle.cfg()["rules"]["range_full"])
	for id in ranges:
		check(GameData.units.has(id) and bool(GameData.units[id].get("ranged", false)), "%s in 'ranges' is a troop that shoots" % id)
		check(int(ranges[id]) >= 2 and int(ranges[id]) != line, "%s has a reach of its own (%d)" % [id, ranges[id]])
	check(TacticalBattle.unit_range("seraphim") < line and line < TacticalBattle.unit_range("retributors"), "pistols reach less than bolters, heavy weapons more")
	check(TacticalBattle.unit_range("tactical_marines") == line and TacticalBattle.unit_range("battle_sisters") == line, "a shooter not listed has the reach of the line")
	for id in TacticalBattle.cfg()["units"]:
		if "assault" in TacticalBattle.unit_traits(id):
			check(bool(GameData.units[id].get("ranged", false)) and TacticalBattle.unit_range(id) < line, "%s fires on the move, so it shoots, and short" % id)
	var tb := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 4}, {"unit": "boyz", "count": 5}], [{"unit": "seraphim", "count": 10}, {"unit": "battle_sisters", "count": 10}]))
	clear_obstacles(tb)
	var heavy := stack(tb, "attacker", "retributors")
	var pistols := stack(tb, "defender", "seraphim")
	var bolters := stack(tb, "defender", "battle_sisters")
	var beyond: float = tb.rule("long_range_pct", 40) / 100.0
	check(tb.range_of(heavy) == 7 and tb.range_of(pistols) == 3 and tb.range_of(bolters) == 5, "each stack carries its weapon's reach (7, 3, 5)")
	check(not stack(tb, "attacker", "boyz").has("range"), "troops without guns have none")
	for d in range(2, 12):
		check(is_equal_approx(tb.shot_mult(pistols, d), 1.0 if d <= 3 else beyond), "pistols at %d hexes" % d)
		check(is_equal_approx(tb.shot_mult(bolters, d), 1.0 if d <= 5 else beyond), "bolters at %d hexes" % d)
		check(is_equal_approx(tb.shot_mult(heavy, d), 1.0 if d <= 7 else beyond), "heavy weapons at %d hexes" % d)
	# The answer to a shot flies by the answering weapon's own reach, not the shooter's.
	put(tb, heavy, Vector2i(1, 4))
	put(tb, pistols, Vector2i(6, 4))
	put(tb, bolters, Vector2i(6, 6))
	var at_pistols := tb.forecast(heavy, pistols, true, heavy["cell"])
	check(is_equal_approx(float(at_pistols["mult"]), 1.0), "five hexes are within the heavy weapons' reach")
	put(tb, pistols, Vector2i(4, 4))
	var close := tb.forecast(heavy, pistols, true, heavy["cell"])
	check(at_pistols["back"] and close["back"] and int(at_pistols["back_max"]) < int(close["back_max"]), "pistols answer weakly from five hexes and fully from three (%d against %d)" % [at_pistols["back_max"], close["back_max"]])
	check(is_equal_approx(float(at_pistols["back_max"]), round(float(close["back_max"]) * beyond)) or absi(int(at_pistols["back_max"]) - int(round(float(close["back_max"]) * beyond))) <= 1, "by the share a shot keeps beyond its reach")
	# A power that makes every shot sure reaches as far as it likes.
	pistols["sure_shot"] = 1
	check(is_equal_approx(tb.shot_mult(pistols, 11), 1.0), "a sure shot keeps its strength at any distance")


## Cover (the battlefield rebuild): an obstacle on the straight line between a shooter
## and its target takes cover_pct off the shot, both ways; troops off that line and a sure shot are not touched.
func test_cover() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 20}]))
	clear_obstacles(tb)
	var guns := stack(tb, "attacker", "tactical_marines")
	var boyz := stack(tb, "defender", "boyz")
	var grots := stack(tb, "defender", "gretchin")
	put(tb, guns, Vector2i(2, 4))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, grots, Vector2i(6, 1))
	var open_shot := tb.forecast(guns, boyz, true, guns["cell"])
	check(not tb.in_cover(guns["cell"], boyz["cell"]) and is_equal_approx(tb.range_mult(guns, guns["cell"], boyz), 1.0), "an open line: the shot keeps its strength")
	tb.obstacles[Vector2i(4, 4)] = "rubble"
	var keeps := 1.0 - tb.rule("cover_pct", 0) / 100.0
	check(keeps < 1.0, "the data sets a cover")
	check(tb.in_cover(guns["cell"], boyz["cell"]) and tb.in_cover(boyz["cell"], guns["cell"]), "rubble on the line puts each in cover from the other")
	check(is_equal_approx(tb.range_mult(guns, guns["cell"], boyz), keeps), "and takes cover_pct off the shot")
	var covered := tb.forecast(guns, boyz, true, guns["cell"])
	check(int(covered["max"]) < int(open_shot["max"]), "the forecast says so (%d against %d)" % [covered["max"], open_shot["max"]])
	check(not tb.in_cover(guns["cell"], grots["cell"]), "troops off that line are in the open")
	check(not tb.in_cover(Vector2i(3, 4), Vector2i(4, 4)), "next to each other there is no cover")
	guns["sure_shot"] = 1
	check(is_equal_approx(tb.range_mult(guns, guns["cell"], boyz), 1.0), "a sure shot finds its mark behind cover")
	guns["sure_shot"] = 0
	# Flame weapons wash over it.
	check(tb.has_trait({"traits": TacticalBattle.unit_traits("dominions")}, "ignores_cover") and not "ignores_cover" in TacticalBattle.unit_traits("battle_sisters"), "the data gives flamers the trait and bolters not")
	guns["traits"] = guns.get("traits", []) + ["ignores_cover"]
	check(is_equal_approx(tb.range_mult(guns, guns["cell"], boyz), 1.0), "troops with flame weapons ignore cover")
	guns["traits"] = (guns["traits"] as Array).filter(func(x): return x != "ignores_cover")
	# A psyker's free blast flies straight like a shot.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 20}], Balance.typical_hero("librarian", 6)))
	clear_obstacles(tb3)
	var seer := hero(tb3, "attacker")
	var mob := stack(tb3, "defender", "boyz")
	put(tb3, seer, Vector2i(2, 4))
	put(tb3, mob, Vector2i(6, 4))
	var open_blast := tb3.power_damage(seer, TacticalBattle.WARP_BLAST, mob)
	tb3.obstacles[Vector2i(4, 4)] = "rubble"
	var covered_blast := tb3.power_damage(seer, TacticalBattle.WARP_BLAST, mob)
	check(open_blast > 0 and absi(covered_blast - int(open_blast * keeps)) <= 1, "cover takes the same share off a warp blast (%d against %d)" % [covered_blast, open_blast])
	# The battle AI would rather shoot the troops it sees whole, other things equal.
	put(tb, grots, Vector2i(11, 8))
	var twin := stack(tb, "defender", "boyz")
	put(tb, twin, Vector2i(6, 4))
	bring_up(tb, guns)
	check(BattleAI._exposure(tb, twin, Vector2i(6, 4), [guns]) < BattleAI._exposure(tb, twin, Vector2i(6, 2), [guns]), "the AI counts on less harm behind cover than in the open")



## Line of sight (decision 0063): a tall obstacle (a wreck, a ruin: "tall" in
## data/tactics.json) on the straight line between two hexes hides each from the other.
## No shot, no answering fire and no free warp blast flies past it; the other obstacles
## still only give cover.
func test_line_of_sight() -> void:
	var tall: Array = TacticalBattle.cfg().get("tall", [])
	check(tall.has("wreck") and tall.has("ruin") and not tall.has("rubble") and not tall.has("wall"), "the data says which obstacles are tall (%s)" % str(tall))
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}, {"unit": "seraphim", "count": 5}], [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 20}]))
	clear_obstacles(tb)
	var guns := stack(tb, "attacker", "tactical_marines")
	var wings := stack(tb, "attacker", "seraphim")
	var boyz := stack(tb, "defender", "boyz")
	var grots := stack(tb, "defender", "gretchin")
	put(tb, guns, Vector2i(2, 4))
	put(tb, wings, Vector2i(0, 8))
	put(tb, boyz, Vector2i(6, 4))
	put(tb, grots, Vector2i(6, 1))
	bring_up(tb, guns)
	check(tb.sees(guns["cell"], boyz["cell"]) and tb.blocker(guns["cell"], boyz["cell"]).x < 0, "an open line: each sees the other")
	tb.obstacles[Vector2i(4, 4)] = "rubble"
	check(tb.sees(guns["cell"], boyz["cell"]) and tb.in_cover(guns["cell"], boyz["cell"]), "rubble is cover, not a wall to the eye")
	tb.obstacles[Vector2i(4, 4)] = "wreck"
	check(not tb.sees(guns["cell"], boyz["cell"]) and not tb.sees(boyz["cell"], guns["cell"]), "a wreck on the line hides each from the other")
	check(tb.blocker(guns["cell"], boyz["cell"]) == Vector2i(4, 4), "and the rules name the hex in the way")
	check(tb.range_mult(guns, guns["cell"], boyz) == 0.0, "a shot at the hidden does nothing")
	var fc := tb.forecast(guns, boyz, true, guns["cell"])
	check(fc["hidden"] and int(fc["max"]) == 0 and not fc["back"], "the forecast says so, and nothing comes back")
	check(tb.can({"type": "shoot", "target": boyz["uid"]}) != "", "the order is refused (%s)" % tb.can({"type": "shoot", "target": boyz["uid"]}))
	check(tb.sees(guns["cell"], grots["cell"]) and tb.can({"type": "shoot", "target": grots["uid"]}) == "", "troops off that line can be shot as before")
	check(tb.seen_from(guns, guns["cell"]) == [grots], "seen_from lists who is in sight")
	check(tb.sees(Vector2i(3, 4), Vector2i(4, 4)) and tb.sees(Vector2i(3, 4), Vector2i(5, 4)) == false, "hexes next to each other always see; past the wreck they do not")
	guns["sure_shot"] = 1
	check(tb.range_mult(guns, guns["cell"], boyz) == 0.0, "a sure shot still needs to see its mark")
	guns["sure_shot"] = 0
	# The battle AI gives no order the rules refuse, and walks to where it sees.
	put(tb, boyz, Vector2i(10, 4))
	put(tb, grots, Vector2i(11, 4))
	check(tb.seen_from(guns, guns["cell"]).is_empty(), "with both enemies far behind the wreck the Marines see nobody")
	var a := BattleAI.choose(tb, guns)
	check(tb.can(a) == "" and a["type"] == "move" and not tb.seen_from(guns, a["to"]).is_empty(), "the AI's Marines step to where they see an enemy (%s)" % str(a))
	# Troops that fire on the move find a hex with a line, or none.
	put(tb, wings, Vector2i(1, 4))
	bring_up(tb, wings)
	put(tb, boyz, Vector2i(6, 4))
	var cells: Array = tb.fire_cells(wings, boyz, tb.reach(wings))
	check(not cells.is_empty() and cells.all(func(c): return tb.sees(c, boyz["cell"])), "flamers on the move fire only from hexes that see the target (%d hexes)" % cells.size())
	var b := BattleAI.choose(tb, wings)
	check(tb.can(b) == "", "the AI's Seraphim give a lawful order (%s)" % str(b))
	# A siege's wall is cover, not a blindfold: its defenders fire from the battlements.
	tb.obstacles[Vector2i(4, 4)] = "wall"
	check(tb.sees(guns["cell"], boyz["cell"]) and tb.in_cover(guns["cell"], boyz["cell"]), "a wall gives cover and leaves the line open")
	# A hero who guards a stack steps in front of it where it stands: a shot at a stack
	# in sight lands on the guard at its strength, even if the hero stood behind a wreck.
	var tb4 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 20}], null, Balance.typical_hero("warboss", 6)))
	clear_obstacles(tb4)
	var bolters := stack(tb4, "attacker", "tactical_marines")
	var ward := stack(tb4, "defender", "boyz")
	var boss := hero(tb4, "defender")
	put(tb4, bolters, Vector2i(2, 4))
	put(tb4, ward, Vector2i(6, 4))
	put(tb4, boss, Vector2i(8, 0))
	var to_boss: Array = Hex.line(bolters["cell"], boss["cell"])
	var between: Vector2i = to_boss[to_boss.size() / 2]
	tb4.obstacles[between] = "wreck"
	ward["guarded"] = 1
	bring_up(tb4, bolters)
	check(tb4.sees(bolters["cell"], ward["cell"]) and not tb4.sees(bolters["cell"], boss["cell"]), "the mob is in sight, its guard behind a wreck")
	check(Powers.guard_for(ward, tb4.sides["defender"]) == boss, "the Warboss guards the mob")
	var least := int(tb4._span(bolters, boss, 1.0, true)["min"])
	var boss_hp := int(boss["total_hp"])
	var mob_hp := int(ward["total_hp"])
	check(tb4.act({"type": "shoot", "target": ward["uid"]}) == "", "the shot at the mob is lawful")
	check(int(ward["total_hp"]) == mob_hp and boss_hp - int(boss["total_hp"]) >= least and least > 1, "it lands on the guard at full strength, not as a scratch (%d lost, at least %d)" % [boss_hp - int(boss["total_hp"]), least])
	check(tb4._roll(bolters, ward, 0.0, true) == 0, "and a multiplier of nothing rolls nothing")
	# A psyker's free blast needs the line too.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 20}], Balance.typical_hero("librarian", 6)))
	clear_obstacles(tb3)
	var seer := hero(tb3, "attacker")
	var mob := stack(tb3, "defender", "boyz")
	put(tb3, seer, Vector2i(2, 4))
	put(tb3, stack(tb3, "attacker", "tactical_marines"), Vector2i(0, 0))
	put(tb3, mob, Vector2i(8, 4))
	bring_up(tb3, seer)
	check(tb3.power_targets(seer, TacticalBattle.WARP_BLAST) == [mob], "in the open the blast can be aimed at the mob")
	tb3.obstacles[Vector2i(5, 4)] = "ruin"
	check(tb3.power_targets(seer, TacticalBattle.WARP_BLAST).is_empty(), "behind a ruin it cannot")
	var blast: Dictionary = tb3.abilities(seer)[0]
	check(blast["id"] == TacticalBattle.WARP_BLAST and String(blast["why"]) != "", "and the power says why (%s)" % blast["why"])
	check(tb3.can({"type": "cast", "power": TacticalBattle.WARP_BLAST, "target": mob["uid"]}) != "", "the order is refused")
	spend_oath(tb3, "attacker")   # the order after the round's oath (decision 0071)
	var c := BattleAI.choose(tb3, seer)
	check(tb3.can(c) == "" and c["type"] == "move" and tb3.sees(c["to"], mob["cell"]), "the AI's psyker steps to where it sees the mob (%s)" % str(c))


## The battle AI and ground worth holding: troops give up a shot worth less than the
## ground for it, and stay on ground they hold while an enemy could walk onto it.
func test_ai_and_the_ground() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}, {"unit": "tactical_marines", "count": 10}, {"unit": "tactical_marines", "count": 10}], [{"unit": "gretchin", "count": 2}, {"unit": "plague_zombies", "count": 30}]))
	tb.obstacles.clear()
	var mid := tb.cols / 2
	var centre := Vector2i(mid, tb.rows / 2)
	var guns: Dictionary = tb.sides["attacker"][0]
	var grots := stack(tb, "defender", "gretchin")
	var dead := stack(tb, "defender", "plague_zombies")
	put(tb, guns, Vector2i(mid - 3, tb.rows / 2))
	put(tb, tb.sides["attacker"][1], Vector2i(0, 0))
	put(tb, tb.sides["attacker"][2], Vector2i(0, 8))
	put(tb, grots, Vector2i(12, 0))
	put(tb, dead, Vector2i(12, 8))
	bring_up(tb, guns)
	check(tb.can({"type": "shoot", "target": grots["uid"]}) == "", "the Marines have a shot")
	var a := BattleAI.choose(tb, guns)
	check(a["type"] == "move" and a["to"] == centre, "but the free ground within reach is worth more than a shot at two gretchin (%s)" % str(a))
	check(tb.act(a) == "" and tb.objectives[centre] == "attacker", "they take it")
	# Next round they hold it and shoot from it.
	put(tb, grots, Vector2i(mid + 4, tb.rows / 2))
	bring_up(tb, guns)
	spend_oath(tb, "attacker")   # the order after the round's oath (decision 0071)
	var b := BattleAI.choose(tb, guns)
	check(b["type"] == "shoot", "and shoot from it afterwards (%s)" % str(b))
	# Blades with no good blow stay on held ground while an enemy could walk onto it.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 3}, {"unit": "boyz", "count": 30}], [{"unit": "plague_zombies", "count": 40}, {"unit": "plague_zombies", "count": 40}]))
	tb2.obstacles.clear()
	var few := stack(tb2, "attacker", "boyz")
	var c2 := Vector2i(tb2.cols / 2, tb2.rows / 2)
	put(tb2, few, c2)
	tb2.objectives[c2] = "attacker"
	check(BattleAI._ground_at_stake(tb2, few, [tb2.sides["defender"][0]]) == (Hex.distance(tb2.sides["defender"][0]["cell"], c2) <= int(tb2.sides["defender"][0]["move"])), "ground is at stake when an enemy is one walk away")
	put(tb2, tb2.sides["defender"][0], Vector2i(c2.x + int(tb2.sides["defender"][0]["move"]), c2.y))
	check(BattleAI._ground_at_stake(tb2, few, tb2.living("defender")), "an enemy one walk away puts it at stake")
	put(tb2, tb2.sides["defender"][0], Vector2i(12, 0))
	put(tb2, tb2.sides["defender"][1], Vector2i(12, 8))
	check(not BattleAI._ground_at_stake(tb2, few, tb2.living("defender")), "enemies far off do not")
	tb2.objectives[c2] = "defender"
	check(not BattleAI._ground_at_stake(tb2, few, tb2.living("defender")), "nor is the enemy's ground ours to keep")


## Objectives (the battlefield rebuild): marked hexes down the middle column. A unit that
## ends its move on one takes it for its side until an enemy stands there, and from the
## next round each objective held gives the side's troops hold_pct more damage.
func test_objectives() -> void:
	var cfg: Dictionary = TacticalBattle.cfg()
	var tb := TacticalBattle.new(battle_of([{"unit": "nobz", "count": 8}, {"unit": "gretchin", "count": 20}], [{"unit": "tactical_marines", "count": 10}]))
	tb.obstacles.clear()
	var want := int(cfg["objectives"]["field"])
	check(want >= 1 and tb.objectives.size() == want, "a field battle marks its objectives (%d)" % tb.objectives.size())
	var mid := tb.cols / 2
	var centre := Vector2i(mid, tb.rows / 2)
	check(tb.objectives.has(centre), "one of them in the very centre")
	for c in tb.objectives:
		check(c.x == mid and tb.objectives[c] == "" and not tb.obstacles.has(c), "each on the middle column, nobody's, and free of wreckage")
	check(tb.held("attacker") == 0 and tb.held("defender") == 0, "nobody holds any at the start")
	var ev0: Array = tb.take_events()
	check(ev0[0]["t"] == "deploy" and ev0[0]["objectives"].size() == want, "the deploy event names them for the screen")
	check(TacticalBattle.new(battle_of([{"unit": "boyz", "count": 20}], [{"unit": "tactical_marines", "count": 10}], null, null, 7, "siege")).objectives.size() == int(cfg["objectives"]["siege"]), "a siege has as many as the data says")
	var boyz := stack(tb, "attacker", "nobz")   # not the Boyz, whose ground is worth more (test_get_da_good_bitz)
	var marines := stack(tb, "defender", "tactical_marines")
	put(tb, boyz, Vector2i(mid - 2, tb.rows / 2))
	put(tb, marines, Vector2i(11, 0))
	bring_up(tb, boyz)
	var before := int(boyz.get("dmg_pct", 0))
	check(tb.act({"type": "move", "to": centre}) == "", "the nobz walk onto the centre")
	check(tb.objectives[centre] == "attacker" and tb.held("attacker") == 1, "and hold it")
	var kinds: Array = tb.take_events().map(func(e): return e["t"])
	check("objective" in kinds, "an event tells the screen")
	check(int(boyz.get("dmg_pct", 0)) == before, "nothing changes in the round they take it")
	var round_then := tb.round_no
	var guard := 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	var per := int(tb.rule("hold_pct", 0))
	check(per > 0, "the data sets what holding gives")
	check(tb.round_no == round_then + 1 and int(boyz.get("dmg_pct", 0)) == before + per, "from the next round their side strikes %d%% harder" % per)
	var grots := stack(tb, "attacker", "gretchin")
	check(int(grots.get("hold_pct", 0)) == per, "all of it, the gretchin too")
	check(int(marines.get("hold_pct", 0)) == 0, "the enemy gets nothing")
	# The enemy takes it back by standing there; the old holder loses the bonus next round.
	put(tb, boyz, Vector2i(1, 1))
	put(tb, marines, Vector2i(mid + 1, tb.rows / 2))
	bring_up(tb, marines)
	check(tb.objectives[centre] == "attacker", "it stays theirs after they walk off")
	check(tb.act({"type": "move", "to": centre}) == "", "the Marines step onto it")
	check(tb.objectives[centre] == "defender" and tb.held("attacker") == 0, "and it is theirs")
	round_then = tb.round_no
	guard = 0
	while tb.round_no == round_then and tb.winner == "" and guard < 40:
		guard += 1
		tb.act({"type": "defend"})
	check(int(boyz.get("dmg_pct", 0)) == before and int(marines.get("hold_pct", 0)) == per, "next round the bonus has changed sides")
	# Whoever comes to stand there takes it, hurled there by a power as well.
	put(tb, marines, Vector2i(11, 0))
	var beside := Vector2i(mid - 1, tb.rows / 2)
	put(tb, boyz, beside)
	for nb in Hex.neighbors(beside):
		if nb != centre:
			tb.obstacles[nb] = true
	tb.take_events()
	tb._push(boyz, Vector2i(mid - 2, tb.rows / 2), 1)
	check(boyz["cell"] == centre and tb.objectives[centre] == "attacker", "a mob hurled onto it takes it from its holder")
	check(tb.take_events().any(func(e): return e["t"] == "objective"), "and the screen is told")
	# The battle AI: troops with nothing to strike step onto free ground within reach.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}], [{"unit": "plague_zombies", "count": 20}]))
	tb2.obstacles.clear()
	var b2 := stack(tb2, "attacker", "boyz")
	var z := stack(tb2, "defender", "plague_zombies")
	put(tb2, b2, Vector2i(1, tb2.rows / 2))
	put(tb2, z, Vector2i(12, tb2.rows / 2))
	bring_up(tb2, b2)
	var a2 := BattleAI.choose(tb2, b2)
	check(a2["type"] == "move" and tb2.objectives.has(a2["to"]), "the AI's boyz take an objective on their way when it costs them no turn (%s)" % str(a2))



func test_fire_on_the_move() -> void:
	# Decision 0060: pistols and flamers walk and fire in the same turn.
	var tb := TacticalBattle.new(battle_of([{"unit": "seraphim", "count": 10}, {"unit": "battle_sisters", "count": 20}], [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 20}]))
	clear_obstacles(tb)
	var wings := stack(tb, "attacker", "seraphim")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var boyz := stack(tb, "defender", "boyz")
	var grots := stack(tb, "defender", "gretchin")
	put(tb, wings, Vector2i(1, 4))
	put(tb, sisters, Vector2i(1, 6))
	put(tb, boyz, Vector2i(9, 4))
	put(tb, grots, Vector2i(12, 0))
	bring_up(tb, wings)
	check(tb.fires_on_the_move(wings) and not tb.fires_on_the_move(sisters) and not tb.fires_on_the_move(boyz), "Seraphim fire on the move; Battle Sisters and Boyz do not")
	var r := tb.reach(wings)
	var cells := tb.fire_cells(wings, boyz, r)
	check(not cells.is_empty(), "there are hexes to fire on the Boyz from")
	for c in cells:
		check(r.has(c) and Hex.distance(c, boyz["cell"]) <= tb.range_of(wings), "%s is a hex in its walk and within its weapon's reach" % str(c))
		check(Hex.distance(c, boyz["cell"]) > 1 and Hex.distance(c, grots["cell"]) > 1, "and beside no enemy, where it could not shoot")
	check(tb.fire_cells(wings, grots, r).is_empty(), "the Gretchin in the far corner are out of this turn's walk")
	check(tb.fire_cells(sisters, boyz, tb.reach(sisters)).is_empty(), "troops who do not fire on the move have no such hexes")
	var before := var_to_str([tb.units, tb.round_no, tb.events.size()])
	check(tb.act({"type": "shoot", "target": grots["uid"], "from": Vector2i(5, 4)}) != "", "refused: a hex that does not bring the target into reach")
	check(tb.act({"type": "shoot", "target": boyz["uid"], "from": Vector2i(8, 4)}) != "", "refused: a hex beside the enemy")
	check(tb.act({"type": "shoot", "target": boyz["uid"], "from": "there"}) != "", "refused: no hex at all")
	check(var_to_str([tb.units, tb.round_no, tb.events.size()]) == before, "a refused order changes nothing")
	var from: Vector2i = cells[0]
	var fc := tb.forecast(wings, boyz, true, from)
	check(is_equal_approx(float(fc["mult"]), 1.0), "from there the shot is at full strength")
	check(is_equal_approx(float(tb.forecast(wings, boyz, true, wings["cell"])["mult"]), tb.rule("long_range_pct", 40) / 100.0), "from where it stands it is not")
	var hp := int(boyz["total_hp"])
	tb.take_events()
	check(tb.act({"type": "shoot", "target": boyz["uid"], "from": from}) == "", "it walks and fires")
	check(wings["cell"] == from and tb.unit_at(from)["uid"] == wings["uid"], "it stands where it fired from")
	var dealt := hp - int(boyz["total_hp"])
	check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "the shot falls inside the forecast from that hex (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	var ev: Array = tb.take_events()
	var kinds: Array = ev.map(func(e): return e["t"])
	check(kinds.find("move") >= 0 and kinds.find("hit") > kinds.find("move"), "the events tell of a move, then a hit")
	var hits: Array = ev.filter(func(e): return e["t"] == "hit")
	check(hits[0]["ranged"] and int(hits[0]["dmg"]) == dealt, "a ranged hit")
	check(wings["acted"] and tb.active()["uid"] != wings["uid"], "and its turn is spent")
	# Troops with the guns of the line may not.
	bring_up(tb, sisters)
	var spot := Vector2i(4, 6)
	check(tb.reach(sisters).has(spot), "the Battle Sisters could walk to %s" % str(spot))
	check(tb.act({"type": "shoot", "target": boyz["uid"], "from": spot}) != "", "but not fire in the same turn")
	check(tb.act({"type": "shoot", "target": boyz["uid"], "from": sisters["cell"]}) == "", "naming its own hex is an ordinary shot")
	# Pinned, nobody fires, on the move or not.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "seraphim", "count": 10}], [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 20}]))
	clear_obstacles(tb2)
	var w2 := stack(tb2, "attacker", "seraphim")
	put(tb2, w2, Vector2i(4, 4))
	put(tb2, stack(tb2, "defender", "boyz"), Vector2i(5, 4))
	put(tb2, stack(tb2, "defender", "gretchin"), Vector2i(9, 4))
	bring_up(tb2, w2)
	check(not tb2.fires_on_the_move(w2) and tb2.fire_cells(w2, stack(tb2, "defender", "gretchin"), tb2.reach(w2)).is_empty(), "with an enemy beside it, it cannot walk away and fire")
	check(tb2.act({"type": "shoot", "target": stack(tb2, "defender", "gretchin")["uid"], "from": Vector2i(6, 6)}) != "", "the order is refused")


func test_ai_walks_into_its_weapons_reach() -> void:
	# Guns against weaker guns out of reach: it walks up instead of plinking from afar.
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}], [{"unit": "cultists", "count": 30}]))
	clear_obstacles(tb)
	var marines := stack(tb, "attacker", "tactical_marines")
	var cultists := stack(tb, "defender", "cultists")
	put(tb, marines, Vector2i(1, 4))
	put(tb, cultists, Vector2i(11, 4))
	bring_up(tb, marines)
	var a := BattleAI.choose(tb, marines)
	check(tb.can(a) == "", "a legal order (%s)" % str(a))
	check(a["type"] == "move" and Hex.distance(a["to"], cultists["cell"]) < Hex.distance(marines["cell"], cultists["cell"]), "the Marines walk towards an enemy beyond their bolters' reach")
	# With the enemy in reach it shoots.
	put(tb, cultists, Vector2i(6, 4))
	check(BattleAI.choose(tb, marines) == {"type": "shoot", "target": cultists["uid"]}, "with the enemy in reach they fire from where they stand")
	# Blades that would reach it if it stepped up: it lets them come.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 60}]))
	clear_obstacles(tb2)
	var m2 := stack(tb2, "attacker", "tactical_marines")
	var boyz := stack(tb2, "defender", "boyz")
	put(tb2, m2, Vector2i(0, 4))
	put(tb2, boyz, Vector2i(12, 4))
	bring_up(tb2, m2)
	var a2 := BattleAI.choose(tb2, m2)
	check(tb2.can(a2) == "", "a legal order (%s)" % str(a2))
	var stands: Vector2i = a2["to"] if a2["type"] == "move" else m2["cell"]
	check(Hex.distance(stands, boyz["cell"]) > int(boyz["move"]) + 1, "ten Marines do not walk into sixty Boyz' charge (they stand %d hexes off)" % Hex.distance(stands, boyz["cell"]))
	# Troops that fire on the move take the hex they can fire from at once.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "seraphim", "count": 10}], [{"unit": "cultists", "count": 30}]))
	clear_obstacles(tb3)
	var wings := stack(tb3, "attacker", "seraphim")
	var c3 := stack(tb3, "defender", "cultists")
	put(tb3, wings, Vector2i(1, 4))
	put(tb3, c3, Vector2i(12, 4))   # too far to charge this turn, near enough to walk into reach
	bring_up(tb3, wings)
	check(tb3.melee_cells(wings, c3, tb3.reach(wings)).is_empty(), "the Cultists are beyond this turn's charge")
	var a3 := BattleAI.choose(tb3, wings)
	check(a3["type"] == "shoot" and a3.has("from") and tb3.fire_cells(wings, c3, tb3.reach(wings)).has(a3["from"]), "Seraphim walk into their pistols' reach and fire in one turn (%s)" % str(a3))
	check(tb3.act(a3) == "" and Hex.distance(wings["cell"], c3["cell"]) <= tb3.range_of(wings), "and the order is carried out")
	# Whole battles with the new orders still end, by the rules.
	for seed in [3, 4, 5]:
		var b := battle_of([{"unit": "seraphim", "count": 12}, {"unit": "dominions", "count": 12}, {"unit": "retributors", "count": 3}], [{"unit": "gretchin", "count": 60}, {"unit": "burna_boyz", "count": 10}, {"unit": "boyz", "count": 20}], null, null, seed)
		var t := TacticalBattle.new(b)
		var moved_and_fired := 0
		var guard := 0
		while not t.over and guard < 2000:
			guard += 1
			var o := BattleAI.choose(t, t.active())
			if o["type"] == "shoot" and o.has("from") and o["from"] != t.active()["cell"]:
				moved_and_fired += 1
			check(t.act(o) == "", "seed %d: the battle AI's order is legal (%s)" % [seed, str(o)])
		check(t.over, "seed %d: the battle ends" % seed)
		check(moved_and_fired > 0, "seed %d: somebody fired on the move" % seed)
		_check_result(b, t.result(), "fire on the move, seed %d" % seed)


func test_ai_gathers_blades_beyond_the_guns() -> void:
	# Decision 0060: troops who cannot reach the enemy this turn stop where its guns hurt
	# them least, as long as the charge can still be made from there next turn.
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}], [{"unit": "tactical_marines", "count": 20}]))
	clear_obstacles(tb)
	var boyz := stack(tb, "attacker", "boyz")
	var marines := stack(tb, "defender", "tactical_marines")
	put(tb, boyz, Vector2i(2, 4))
	put(tb, marines, Vector2i(11, 4))
	bring_up(tb, boyz)
	spend_waaagh(tb, "attacker")   # an ordinary round's walk: the Waaagh! (decision 0070) would bring this charge home
	check(tb.melee_cells(boyz, marines, tb.reach(boyz)).is_empty(), "the Marines are beyond this turn's charge")
	var a := BattleAI.choose(tb, boyz)
	check(a["type"] == "move", "the Boyz advance (%s)" % str(a))
	if a["type"] == "move":
		var to: Vector2i = a["to"]
		check(Hex.distance(to, marines["cell"]) > tb.range_of(marines), "and stop beyond the bolters' reach (%d hexes off)" % Hex.distance(to, marines["cell"]))
		check(is_equal_approx(BattleAI._fire_on(tb, boyz, to, [marines]), BattleAI._fire_on(tb, boyz, boyz["cell"], [marines])) and BattleAI._fire_on(tb, boyz, Vector2i(8, 4), [marines]) > BattleAI._fire_on(tb, boyz, to, [marines]), "where the Marines' fire is no worse than where they stood, and less than further on")
		check(tb.act(a) == "", "they go there")
		bring_up(tb, boyz)
		if tb.active()["uid"] == boyz["uid"] and marines["cell"] == Vector2i(11, 4):
			check(not tb.melee_cells(boyz, marines, tb.reach(boyz)).is_empty(), "from there the charge reaches the Marines next turn")
	# With the enemy's guns no nearer danger anywhere, it simply closes the distance.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}], [{"unit": "plague_zombies", "count": 20}], null, null, 7, "lair"))
	clear_obstacles(tb2)
	var b2 := stack(tb2, "attacker", "boyz")
	var z := stack(tb2, "defender", "plague_zombies")
	put(tb2, b2, Vector2i(1, 4))
	put(tb2, z, Vector2i(11, 4))
	bring_up(tb2, b2)
	spend_waaagh(tb2, "attacker")
	var a2 := BattleAI.choose(tb2, b2)
	check(a2["type"] == "move" and Hex.distance(a2["to"], z["cell"]) == Hex.distance(b2["cell"], z["cell"]) - int(b2["move"]), "against troops without guns it goes as far as it can (%s)" % str(a2))


func test_a_quiet_battle_is_fought_out() -> void:
	# Decision 0060: the battle knows when it has gone quiet, and the battle AI then stops bracing.
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}], [{"unit": "tactical_marines", "count": 20}]))
	clear_obstacles(tb)
	check(tb.quiet_rounds() == 0, "a battle does not begin quiet")
	var guard := 0
	while tb.round_no < 4 and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.round_no == 4 and tb.quiet_rounds() == 3, "three rounds in which everyone braced are three quiet rounds (%d)" % tb.quiet_rounds())
	var marines := stack(tb, "defender", "tactical_marines")
	bring_up(tb, marines)
	check(tb.act({"type": "shoot", "target": stack(tb, "attacker", "boyz")["uid"]}) == "", "then the Marines fire")
	guard = 0
	while tb.round_no < 5 and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.quiet_rounds() == 0, "and the battle is quiet no longer")
	# Two heroes each locked with the other's last shooters: every blow on offer is a losing one,
	# and all four braced to the round limit. Now somebody strikes.
	for seed in [7, 8]:
		var r := TacticalResolver.new().resolve_now(skirmish(0, seed, "chaos_lord", "captain"))
		check(int(r["rounds"]) < int(TacticalBattle.cfg()["rules"]["max_rounds"]), "Chaos Lord against Captain at Border clash, seed %d, is fought out (%d rounds)" % [seed, int(r["rounds"])])


func test_a_line_holds_only_while_its_guns_tell() -> void:
	# Decision 0061: how much a side was worn down over the last rounds, healing counted.
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}], [{"unit": "tactical_marines", "count": 20}]))
	clear_obstacles(tb)
	check(tb.worn("attacker", 2) < 0.0, "a battle two rounds young cannot say yet how its sides wear")
	var marines := stack(tb, "defender", "tactical_marines")
	var boyz := stack(tb, "attacker", "boyz")
	var before := int(boyz["total_hp"])
	bring_up(tb, marines)
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) == "", "the Marines fire in the first round")
	var lost := before - int(boyz["total_hp"])
	var guard := 0
	while tb.round_no < 3 and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	check(lost > 0 and is_equal_approx(tb.worn("attacker", 2), float(lost) / before), "what the Boyz lost since the first round began is how far they are worn (%.3f)" % tb.worn("attacker", 2))
	check(is_zero_approx(tb.worn("defender", 2)), "the Marines lost nothing")
	guard = 0
	while tb.round_no < 5 and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	check(is_zero_approx(tb.worn("attacker", 2)), "two rounds without a shot and they are worn no further")
	# A Weirdboy's warp blast on a Hospitaller who heals as much each round wins nothing. The
	# Nobz and Deff Dreads used to hold their line beside him to the round limit; now they
	# close and end it.
	for seed in [7, 8]:
		var r := TacticalResolver.new().resolve_now(skirmish(2, seed, "hospitaller", "weirdboy"))
		check(int(r["rounds"]) < int(TacticalBattle.cfg()["rules"]["max_rounds"]), "Hospitaller against Weirdboy at Apocalypse, seed %d, is fought out (%d rounds)" % [seed, int(r["rounds"])])
	# Locked in a fight where every blow costs more than it gains, troops brace, unless their
	# side outweighs the enemy by half: then bracing only spares him, and they press.
	for with_guns in [false, true]:
		var mine: Array = [{"unit": "battle_sisters", "count": 36}]
		if with_guns:
			mine.append({"unit": "retributors", "count": 20})
		var tb2 := TacticalBattle.new(battle_of(mine, [{"unit": "nobz", "count": 3}, {"unit": "boyz", "count": 20}]))
		clear_obstacles(tb2)
		var sisters := stack(tb2, "attacker", "battle_sisters")
		var nobz := stack(tb2, "defender", "nobz")
		put(tb2, nobz, Vector2i(int(sisters["cell"].x) + 1, int(sisters["cell"].y)))
		bring_up(tb2, sisters)
		var fc := tb2.forecast(sisters, nobz, false, sisters["cell"])
		check(tb2.engaged(sisters) and BattleAI._exchange(fc, sisters, nobz, 1.0) < 0.0, "the Sisters are locked with the Nobz, and their blow would cost them more than it gains")
		var heavier := BattleAI._weight(tb2.living("attacker")) >= BattleAI.PRESS_RATIO * BattleAI._weight(tb2.living("defender"))
		check(heavier == with_guns, "with the Retributors their side outweighs the Orks by half, without them it does not")
		var order := BattleAI.choose(tb2, sisters)
		check(String(order["type"]) == ("attack" if with_guns else "defend"), "so they %s (%s)" % ["press" if with_guns else "brace", order["type"]])


func test_engaged_shooters() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "retributors", "count": 4}], [{"unit": "boyz", "count": 30}]))
	clear_obstacles(tb)
	var guns := stack(tb, "attacker", "retributors")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, guns, Vector2i(3, 4))
	put(tb, boyz, Vector2i(4, 4))
	bring_up(tb, guns)
	check(tb.engaged(guns) and not tb.can_shoot(guns), "a shooter with an enemy next to it cannot shoot")
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) != "", "the order is refused")
	check(is_equal_approx(tb.melee_mult(guns), tb.rule("shooter_melee_pct", 75) / 100.0), "shooters fight worse hand to hand")
	check(is_equal_approx(tb.melee_mult(boyz), 1.0), "melee troops fight at full strength")
	var fc := tb.forecast(guns, boyz, false, guns["cell"])
	check(fc["back"] and float(fc["mult"]) < 1.0, "hand to hand it strikes weakly and takes a blow back")
	check(tb.act({"type": "attack", "target": boyz["uid"], "from": guns["cell"]}) == "", "but it may fight hand to hand")
	var ev: Array = tb.take_events()
	var hits: Array = ev.filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("weak", false) and not hits[0]["ranged"], "the event marks the weak blow")


## Guns answer a charge (decision 0064): a stack of shooters free to shoot fires at the
## enemy that runs in to strike it, before the blow lands; once a round, and never once
## an enemy stands next to it.
func test_overwatch() -> void:
	var pct: float = TacticalBattle.cfg()["rules"]["overwatch_pct"]
	var flame: float = TacticalBattle.cfg()["rules"]["overwatch_flame_pct"]
	check(pct > 0.0 and pct <= 100.0 and flame >= pct and flame <= 100.0, "the data gives the share of a shot fired at a charger (%d%%, flame weapons %d%%)" % [pct, flame])
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "boyz", "count": 30}, {"unit": "nobz", "count": 6}, {"unit": "gretchin", "count": 10}],
		[{"unit": "battle_sisters", "count": 100}, {"unit": "dominions", "count": 6}]))
	clear_obstacles(tb)
	var boyz := stack(tb, "attacker", "boyz")
	var nobz := stack(tb, "attacker", "nobz")
	var grots := stack(tb, "attacker", "gretchin")
	var sisters := stack(tb, "defender", "battle_sisters")
	var flamers := stack(tb, "defender", "dominions")
	put(tb, boyz, Vector2i(2, 4))
	put(tb, nobz, Vector2i(3, 6))
	put(tb, grots, Vector2i(0, 0))
	put(tb, sisters, Vector2i(6, 4))
	put(tb, flamers, Vector2i(11, 8))
	bring_up(tb, boyz)
	var from := Vector2i(5, 4)
	check(from in tb.melee_cells(boyz, sisters, tb.reach(boyz)), "the mob can run in this turn")
	check(is_equal_approx(tb.overwatch(boyz, sisters, from), pct / 100.0), "shooters free to shoot fire at the enemy that runs in, at the data's share")
	check(is_equal_approx(tb.overwatch(boyz, flamers, Vector2i(10, 8)), flame / 100.0), "flame weapons at theirs")
	check(tb.overwatch(sisters, boyz, Vector2i(3, 4)) == 0.0, "troops without guns fire at nobody")
	var fc := tb.forecast(boyz, sisters, false, from)
	check(fc["overwatch"] and int(fc["ow_min"]) > 0 and int(fc["ow_max"]) >= int(fc["ow_min"]), "the forecast names the fire it runs into (%d-%d)" % [fc["ow_min"], fc["ow_max"]])
	sisters["overwatched"] = true
	var bare := tb.forecast(boyz, sisters, false, from)
	sisters["overwatched"] = false
	check(not bare["overwatch"] and int(bare["ow_max"]) == 0, "a stack that has fired at a charger this round fires at no other")
	check(int(fc["max"]) < int(bare["max"]), "those who fall on the way in strike no blow (%d against %d at most)" % [fc["max"], bare["max"]])
	check(BattleAI._exchange(fc, boyz, sisters, 1.0) < BattleAI._exchange(bare, boyz, sisters, 1.0), "the battle AI weighs the fire a charge runs into")
	# A shield soaks the fire before anybody falls, in the forecast as in the fight.
	boyz["shield"] = int(fc["ow_max"])
	var shielded := tb.forecast(boyz, sisters, false, from)
	check(shielded["overwatch"] and int(shielded["max"]) == int(bare["max"]) and int(shielded["min"]) == int(bare["min"]), "a charger whose shield soaks the fire strikes at full strength (%d-%d)" % [shielded["min"], shielded["max"]])
	check(int(boyz["shield"]) == int(fc["ow_max"]) and int(boyz["total_hp"]) == 750, "and asking costs it nothing")
	boyz.erase("shield")
	var boyz_hp := int(boyz["total_hp"])
	var sisters_hp := int(sisters["total_hp"])
	tb.take_events()
	check(tb.act({"type": "attack", "target": sisters["uid"], "from": from}) == "", "the charge goes in")
	var ev: Array = tb.take_events()
	var kinds: Array = ev.map(func(e): return e["t"])
	check(kinds == ["move", "back", "hit", "back"], "events: the move, the guns' answer, the blow, the blow back (%s)" % str(kinds))
	if kinds.size() >= 3:
		var shot: Dictionary = ev[1]
		check(shot.get("overwatch", false) and shot["ranged"] and shot["side"] == "defender", "the answer is marked as overwatch, a shot")
		check(int(shot["dmg"]) >= int(fc["ow_min"]) and int(shot["dmg"]) <= int(fc["ow_max"]), "inside the forecast (%d in %d-%d)" % [shot["dmg"], fc["ow_min"], fc["ow_max"]])
		check(int(ev[2]["dmg"]) <= int(bare["max"]) and sisters_hp - int(sisters["total_hp"]) == int(ev[2]["dmg"]), "then the blow lands")
		check(boyz_hp - int(boyz["total_hp"]) >= int(shot["dmg"]), "the charger pays for the fire and for the blow back")
	check(sisters["overwatched"] and sisters["retaliated"], "the stack has fired and struck back")
	# Locked in combat it fires at nobody: not at a second charger, not in the rounds after.
	bring_up(tb, nobz)
	var second := Vector2i(5, 5)
	check(second in tb.melee_cells(nobz, sisters, tb.reach(nobz)), "a second mob can reach it")
	check(tb.overwatch(nobz, sisters, second) == 0.0 and not tb.forecast(nobz, sisters, false, second)["overwatch"], "no fire at a second charger")
	sisters["overwatched"] = false
	check(tb.overwatch(nobz, sisters, second) == 0.0, "nor from a stack with an enemy already next to it")
	# An enemy that strikes without taking a step is already upon it.
	put(tb, boyz, Vector2i(0, 8))
	put(tb, nobz, Vector2i(5, 5))
	check(tb.overwatch(nobz, sisters, nobz["cell"]) == 0.0, "nor at an enemy that strikes from where it stands")
	check(is_equal_approx(tb.overwatch(grots, flamers, Vector2i(10, 8)), flame / 100.0), "a charger that shoots is fired at like any other")
	# The round's end gives the guns their answer back.
	var guard := 0
	var round_was := tb.round_no
	put(tb, nobz, Vector2i(0, 6))
	while not tb.over and tb.round_no == round_was and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	check(not sisters["overwatched"] and is_equal_approx(tb.overwatch(boyz, sisters, Vector2i(5, 4)), pct / 100.0), "a new round, a new answer")
	# A charger the fire destroys strikes nothing, and draws no blow back.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 1}], [{"unit": "dominions", "count": 10}, {"unit": "battle_sisters", "count": 5}]))
	clear_obstacles(tb2)
	var grot := stack(tb2, "attacker", "gretchin")
	var dom := stack(tb2, "defender", "dominions")
	put(tb2, grot, Vector2i(3, 4))
	put(tb2, dom, Vector2i(6, 4))
	put(tb2, stack(tb2, "defender", "battle_sisters"), Vector2i(12, 0))
	bring_up(tb2, grot)
	var dom_hp := int(dom["total_hp"])
	tb2.take_events()
	check(tb2.act({"type": "attack", "target": dom["uid"], "from": Vector2i(5, 4)}) == "", "one grot runs at the flamers")
	var ev2: Array = tb2.take_events().filter(func(e): return e["t"] in ["hit", "back"])
	check(int(grot["total_hp"]) <= 0 and ev2.size() == 1 and ev2[0].get("overwatch", false), "and falls to their fire before it strikes")
	check(int(dom["total_hp"]) == dom_hp and not dom["retaliated"], "they are untouched and keep their blow back")
	check(tb2.over and tb2.result()["winner"] == "defender", "the battle ends with it")
	# A hero has no guns of its own to answer with.
	var tb3 := TacticalBattle.new(skirmish(1, 5, "canoness", "warboss"))
	var canoness := hero(tb3, "attacker")
	var mob: Dictionary = tb3.living("defender").filter(func(u): return not u["is_hero"])[0]
	check(tb3.overwatch(mob, canoness, Vector2i(int(canoness["cell"].x) + 1, int(canoness["cell"].y))) == 0.0, "a hero fires at no charger")


## Decision 0065: a Hospitaller tends the wounded by hand. Once a round, free, she gives
## one wounded stack of her own troops within reach its health back and its fallen stand
## up; the hero keeps its turn. Nobody else tends, and the battle AI does it first.
func test_tending() -> void:
	var rules: Dictionary = TacticalBattle.cfg()["rules"]
	var hexes := int(rules["tend_reach"])
	check(TacticalBattle.cfg()["tenders"].has("hospitaller") and int(rules["tend_base"]) > 0 and int(rules["tend_per_level"]) > 0 and hexes >= 1,
		"the data says who tends, how much and how far (%d + %d a level, %d hexes)" % [rules["tend_base"], rules["tend_per_level"], hexes])
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "battle_sisters", "count": 100}, {"unit": "seraphim", "count": 20}], [{"unit": "boyz", "count": 30}],
		Balance.typical_hero("hospitaller", 4), Balance.typical_hero("canoness", 4)))
	clear_obstacles(tb)
	var hero := tb._hero("attacker")
	var other_hero := tb._hero("defender")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var wings := stack(tb, "attacker", "seraphim")
	var boyz := stack(tb, "defender", "boyz")
	var tend := int(hero["tend"])
	check(tend == int(rules["tend_base"]) + int(rules["tend_per_level"]) * int(hero["level"]), "a Hospitaller tends more with every level (%d at level %d)" % [tend, hero["level"]])
	check(int(other_hero.get("tend", 0)) == 0 and tb._ability(other_hero, TacticalBattle.TEND).is_empty(), "a Canoness tends nobody, whatever her skills")
	put(tb, hero, Vector2i(2, 4))
	put(tb, sisters, Vector2i(2 + hexes, 4))
	put(tb, wings, Vector2i(3 + hexes, 5))
	put(tb, boyz, Vector2i(12, 8))
	put(tb, other_hero, Vector2i(12, 0))
	check(Hex.distance(hero["cell"], sisters["cell"]) == hexes and Hex.distance(hero["cell"], wings["cell"]) > hexes, "one stack stands within her reach, one beyond it")
	bring_up(tb, hero)
	hero["pp"] = 0   # the powers she pays for are not this test's business
	var ab := tb._ability(hero, TacticalBattle.TEND)
	check(not ab.is_empty() and int(ab["cost"]) == 0 and String(ab["target"]) == "ally" and String(ab["kind"]) == "heal", "tending is on her list of powers, free, aimed at one of her own")
	check(String(ab.get("why", "")) != "" and tb.tend_targets(hero, hero["cell"]).is_empty(), "with nobody wounded there is nobody to tend (%s)" % String(ab.get("why", "")))
	# Wound both stacks by more than she can give back at once.
	var each := int(sisters["hp_each"])
	for c in [sisters, wings]:
		c["total_hp"] = int(c["start_hp"]) - tend - 2 * int(c["hp_each"])
		c["count"] = int(ceil(float(c["total_hp"]) / float(c["hp_each"])))
	check(int(sisters["total_hp"]) > 0 and int(wings["total_hp"]) > 0, "both stacks still stand")
	check(tb.tend_targets(hero, hero["cell"]) == [sisters] and tb.power_targets(hero, TacticalBattle.TEND) == [sisters], "she can tend the wounded within reach, and only them")
	check(tb.act({"type": "cast", "power": TacticalBattle.TEND, "target": wings["uid"]}) != "", "a stack beyond her reach is refused")
	check(tb.act({"type": "cast", "power": TacticalBattle.TEND, "target": hero["uid"]}) != "", "and so is the hero herself")
	check(tb.act({"type": "cast", "power": TacticalBattle.TEND, "target": boyz["uid"]}) != "", "and an enemy")
	check(tb.tend_amount(hero, sisters) == tend and tb.power_healing(hero, TacticalBattle.TEND) == tend, "a deep wound gets all she gives")
	var hp := int(sisters["total_hp"])
	var count := int(sisters["count"])
	tb.take_events()
	check(tb.act({"type": "cast", "power": TacticalBattle.TEND, "target": sisters["uid"]}) == "", "she tends the stack")
	var ev: Array = tb.take_events()
	check(int(sisters["total_hp"]) == hp + tend and int(sisters["count"]) == int(ceil(float(hp + tend) / float(each))) and int(sisters["count"]) > count,
		"its health comes back and its fallen stand up again (%d to %d Sisters)" % [count, sisters["count"]])
	check(ev.size() == 1 and ev[0]["t"] == "heal" and ev[0].get("tend", false) and int(ev[0]["amount"]) == tend and int(ev[0]["from"]) == -1 and int(ev[0]["slot"]) == int(sisters["index"]),
		"one event: a heal marked as tending, from the hero to the stack")
	if ev.size() == 1:
		check(int(ev[0]["left"][sisters["index"]]) == int(sisters["count"]) and int(ev[0]["raised"]) == int(sisters["count"]) - count and int(ev[0]["hp"][sisters["index"]]) == int(sisters["total_hp"]), "with the stack's new numbers for the screen and the replay")
	check(tb.active()["uid"] == hero["uid"] and not hero["acted"] and hero["tended"], "tending leaves the hero its turn")
	check(String(tb._ability(hero, TacticalBattle.TEND)["why"]) != "" and tb.act({"type": "cast", "power": TacticalBattle.TEND, "target": sisters["uid"]}) != "", "but only once a round")
	check(BattleAI.choose(tb, hero).get("power", "") != TacticalBattle.TEND, "and the battle AI does not ask twice")
	# The round's end gives it back.
	var guard := 0
	var round_was := tb.round_no
	while not tb.over and tb.round_no == round_was and guard < 50:
		guard += 1
		tb.act({"type": "defend"})
	bring_up(tb, hero)
	hero["pp"] = 0
	check(not hero["tended"] and String(tb._ability(hero, TacticalBattle.TEND)["why"]) == "", "a new round, and she may tend again")
	# The battle AI tends first, where the health given back is worth most.
	put(tb, wings, Vector2i(2, 4 - hexes))
	check(tb.tend_targets(hero, hero["cell"]).size() == 2, "now both wounded stacks stand within reach")
	var order := BattleAI.choose(tb, hero)
	check(order.get("type", "") == "cast" and order.get("power", "") == TacticalBattle.TEND, "the battle AI tends before anything else")
	var pick: Dictionary = tb.units[int(order.get("target", sisters["uid"]))]
	var rest: Dictionary = wings if pick == sisters else sisters
	check(BattleAI._mend_worth(pick, float(tb.tend_amount(hero, pick))) >= BattleAI._mend_worth(rest, float(tb.tend_amount(hero, rest))), "the stack the health is worth most to (%s)" % pick["name"])
	# A light wound takes only what is missing, and nothing rises above what the stack began with.
	sisters["total_hp"] = int(sisters["start_hp"]) - 1
	sisters["count"] = int(sisters["start_count"])
	check(tb.tend_amount(hero, sisters) == 1, "a scratch takes one point")
	check(tb.act({"type": "cast", "power": TacticalBattle.TEND, "target": sisters["uid"]}) == "" and int(sisters["total_hp"]) == int(sisters["start_hp"]) and int(sisters["count"]) == int(sisters["start_count"]), "and the stack is whole, no more")
	hero["tended"] = false
	check(not tb.tend_targets(hero, hero["cell"]).has(sisters), "a whole stack needs no tending")
	# What cannot be healed cannot be tended; nor can the dead.
	wings["no_heal"] = 1
	check(not tb.tend_targets(hero, hero["cell"]).has(wings), "a stack that nothing can heal is not tended")
	wings.erase("no_heal")
	# With the wounded out of reach, the battle AI walks her to them.
	put(tb, wings, Vector2i(2 + hexes + 4, 4))
	check(tb.tend_targets(hero, hero["cell"]).is_empty(), "the wounded stand beyond her reach")
	var walk := BattleAI.choose(tb, hero)
	check(walk.get("type", "") == "move" and Hex.distance(walk.get("to", hero["cell"]), wings["cell"]) <= hexes, "the battle AI walks her to where she can tend them (%s)" % str(walk))
	# With nobody wounded she keeps with her troops rather than walk at the enemy.
	wings["total_hp"] = int(wings["start_hp"])
	wings["count"] = int(wings["start_count"])
	put(tb, sisters, Vector2i(7, 4))
	put(tb, wings, Vector2i(7, 5))
	var keep := BattleAI.choose(tb, hero)
	var stands: Vector2i = keep.get("to", hero["cell"])
	check(keep.get("type", "") in ["move", "defend"] and Hex.distance(stands, sisters["cell"]) <= hexes and Hex.distance(stands, wings["cell"]) <= hexes, "with nobody wounded she keeps both stacks within her reach (%s)" % str(keep))
	# Alone on the field she has nobody to tend and fights like any hero.
	var lone := TacticalBattle.new(battle_of([], [{"unit": "boyz", "count": 5}], Balance.typical_hero("hospitaller", 4)))
	var she := lone._hero("attacker")
	check(int(she["tend"]) == tend and String(lone._ability(she, TacticalBattle.TEND)["why"]) != "" and BattleAI._tend_post(lone, she, lone.reach(she)).x < 0, "alone, she has nobody to tend or to keep with")


## Decision 0066: a Captain's troops within his aura's reach deal more damage, and the
## Space Marines' bolter infantry and Dreadnought fight hand to hand at full strength.
func test_a_captain_among_his_men() -> void:
	var aura: Dictionary = TacticalBattle.cfg()["auras"]["captain"]
	var hexes := int(aura["reach"])
	check(int(aura["pct"]) > 0 and int(aura["per_level"]) > 0 and hexes >= 1 and String(aura["name"]) != "",
		"the data says whose presence is an aura, how strong and how far (%s: %d%% + %d%% a level, %d hexes)" % [aura["name"], aura["pct"], aura["per_level"], hexes])
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "tactical_marines", "count": 20}, {"unit": "scouts", "count": 30}],
		[{"unit": "boyz", "count": 300}],
		Balance.typical_hero("captain", 6), Balance.typical_hero("librarian", 6)))
	clear_obstacles(tb)
	var cap := tb._hero("attacker")
	var lib := tb._hero("defender")
	var tacs := stack(tb, "attacker", "tactical_marines")
	var scouts := stack(tb, "attacker", "scouts")
	var boyz := stack(tb, "defender", "boyz")
	var pct := int(cap["aura"]["pct"])
	check(pct == int(aura["pct"]) + int(aura["per_level"]) * int(cap["level"]), "a Captain's aura grows with his level (%d%% at level %d)" % [pct, cap["level"]])
	check(int((lib.get("aura", {}) as Dictionary).get("pct", 0)) == 0, "a Librarian's presence adds no damage (his wards: decision 0071)")
	put(tb, cap, Vector2i(2, 4))
	put(tb, tacs, Vector2i(2 + hexes, 4))
	put(tb, scouts, Vector2i(3 + hexes, 5))
	put(tb, boyz, Vector2i(2 + hexes + 4, 4))
	put(tb, lib, Vector2i(12, 0))
	check(Hex.distance(cap["cell"], tacs["cell"]) == hexes and Hex.distance(cap["cell"], scouts["cell"]) > hexes, "one stack stands within his reach, one beyond it")
	check(int(tacs.get("aura_pct", 0)) == pct and int(scouts.get("aura_pct", 0)) == 0, "the stack within it carries the aura, the one beyond does not")
	check(int(cap.get("aura_pct", 0)) == 0 and tb.aura_at(cap, cap["cell"]) == 0, "the Captain gains nothing by it himself")
	check(tb.aura_at(boyz, tacs["cell"]) == 0, "nor does an enemy who stands there")
	# The forecast and the blow count it.
	bring_up(tb, tacs)
	var fc := tb.forecast(tacs, boyz, true, tacs["cell"])
	var bare := tacs.duplicate()
	bare["aura_pct"] = 0
	var plain := tb._span(bare, boyz, float(fc["mult"]), true)
	check(int(fc["aura"]) == pct and not fc["aura_lost"] and String(fc["aura_name"]) == String(aura["name"]), "the forecast names the aura and what it adds")
	check(absf(float(fc["min"]) - float(plain["min"]) * (100.0 + pct) / 100.0) <= 1.5 and int(fc["min"]) > int(plain["min"]),
		"its shot deals that much more (%d-%d, %d-%d without)" % [fc["min"], fc["max"], plain["min"], plain["max"]])
	var beyond := Vector2i(2 + hexes + 1, 4)
	var far := tb.forecast(tacs, boyz, true, beyond)
	check(Hex.distance(cap["cell"], beyond) > hexes and int(far["aura"]) == 0 and far["aura_lost"], "a blow struck from beyond his reach goes without it, and the forecast says so")
	var mine := tb.forecast(scouts, boyz, true, scouts["cell"])
	check(int(mine["aura"]) == 0 and not mine["aura_lost"], "a stack that never stood in it has nothing to lose")
	tb.take_events()
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) == "", "the Tactical Marines fire")
	var dealt := 0
	for e in tb.take_events():
		if e["t"] == "hit":
			dealt = int(e["dmg"])
	check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]) and dealt > int(plain["max"]), "and the shot lands within the forecast, above what it would without him (%d)" % dealt)
	# It follows him: when he walks away it ends, and where he comes to stand it begins.
	bring_up(tb, cap)
	var away := Vector2i(0, 4)
	check(tb.reach(cap).has(away) and Hex.distance(away, tacs["cell"]) > hexes, "the Captain may walk out of his line's reach")
	check(tb.act({"type": "move", "to": away}) == "" and int(tacs.get("aura_pct", 0)) == 0, "when he does, his troops fight without it")
	put(tb, scouts, Vector2i(1, 5))
	check(int(scouts.get("aura_pct", 0)) == pct, "troops who come to stand near him gain it")
	# It ends with him.
	cap["total_hp"] = 0
	tb._bury(cap)
	tb.act({"type": "defend"})
	check(int(scouts.get("aura_pct", 0)) == 0 and tb.aura_hero("attacker").is_empty(), "and it ends the moment he falls")
	# Also when it is the round's end that takes him: a burn, with nobody's order.
	var fire := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}], [{"unit": "boyz", "count": 300}], Balance.typical_hero("captain", 6)))
	clear_obstacles(fire)
	var burnt := fire._hero("attacker")
	var line := stack(fire, "attacker", "tactical_marines")
	put(fire, burnt, Vector2i(2, 4))
	put(fire, line, Vector2i(3, 4))
	put(fire, stack(fire, "defender", "boyz"), Vector2i(12, 8))
	check(int(line.get("aura_pct", 0)) == pct, "a second Captain's line stands in his aura")
	burnt["total_hp"] = 1
	burnt["burns"] = {"test": {"dmg": 500, "rounds": 1}}
	var was := fire.round_no
	var turns := 0
	while not fire.over and fire.round_no == was and turns < 20:
		turns += 1
		fire.act({"type": "defend"})
	check(burnt["total_hp"] <= 0 and fire.round_no == was + 1, "he burns to death as the round ends")
	check(int(line.get("aura_pct", 0)) == 0 and int(fire.forecast(line, stack(fire, "defender", "boyz"), true, line["cell"])["aura"]) == 0, "and his line begins the next round without it, as the forecast says")
	# Close quarters: the Marines' bolter infantry and Dreadnought strike at full strength.
	var shooter_pct := float(TacticalBattle.cfg()["rules"]["shooter_melee_pct"]) / 100.0
	check(shooter_pct < 1.0 and is_equal_approx(tb.melee_mult(tacs), 1.0) and is_equal_approx(tb.melee_mult(scouts), shooter_pct),
		"Tactical Marines fight hand to hand at full strength, Scouts like other shooters (%d%%)" % int(shooter_pct * 100.0))
	for id in ["tactical_marines", "intercessors", "dreadnought"]:
		check(TacticalBattle.unit_traits(id).has("normal_melee") and bool(GameData.units[id]["ranged"]), "%s: a shooter with Close quarters" % GameData.units[id]["name"])
	# The quick battle has no ground and knows no aura.
	var quick := AutoResolver.new()._build_side(tb.battle["attacker"], "attacker")
	check(quick.all(func(c): return not c.has("aura_pct") and not c.has("aura")), "the quick battle knows no aura")


## Teleport strike (decision 0067): Terminators vanish and appear near the enemy, once.
func test_teleport_strike() -> void:
	var keep := int(TacticalBattle.trait_info("teleport").get("keep", 0))
	check(keep >= 2 and TacticalBattle.unit_traits("terminators").has("teleport"), "the data gives Terminators teleporters and says how far from the enemy they land (%d)" % keep)
	var tb := TacticalBattle.new(battle_of([{"unit": "terminators", "count": 5}, {"unit": "scouts", "count": 10}], [{"unit": "retributors", "count": 5}, {"unit": "battle_sisters", "count": 20}]))
	clear_obstacles(tb)
	var term := stack(tb, "attacker", "terminators")
	var scouts := stack(tb, "attacker", "scouts")
	var heavy := stack(tb, "defender", "retributors")
	var line := stack(tb, "defender", "battle_sisters")
	put(tb, term, Vector2i(1, 4))
	put(tb, scouts, Vector2i(1, 6))
	put(tb, heavy, Vector2i(11, 4))
	put(tb, line, Vector2i(11, 7))
	tb.obstacles[Vector2i(8, 2)] = "rubble"
	bring_up(tb, term)
	var cells: Array = tb.teleport_cells(term)
	check(not cells.is_empty() and cells.all(func(c): return tb.is_free(c) and Hex.distance(c, heavy["cell"]) >= keep and Hex.distance(c, line["cell"]) >= keep),
		"they may appear on any free hex at least %d from every enemy (%d hexes)" % [keep, cells.size()])
	check(not cells.has(Vector2i(8, 2)) and not cells.has(scouts["cell"]) and not cells.has(Vector2i(10, 4)), "never on wreckage, on troops or closer than that")
	var land := Vector2i(11 - keep, 4)
	check(cells.has(land) and not tb.reach(term).has(land), "a hex far beyond their walk is among them")
	check(tb.teleport_cells(scouts).is_empty() and tb.teleport_cells(heavy).is_empty(), "troops without teleporters have none")
	check(tb.can({"type": "teleport", "to": Vector2i(10, 4)}) != "", "the order is refused next to the enemy (%s)" % tb.can({"type": "teleport", "to": Vector2i(10, 4)}))
	tb.take_events()
	check(tb.act({"type": "teleport", "to": land}) == "", "the order is carried out")
	check(term["cell"] == land and tb.unit_at(land) == term and tb.unit_at(Vector2i(1, 4)).is_empty(), "they stand on the hex they picked and have left their own")
	check(term["teleported"] and (tb.round_no == 2 or (term["acted"] and tb.active()["uid"] != term["uid"])), "it cost them their turn")
	var evs: Array = tb.take_events().filter(func(e): return e["t"] == "move" and e.get("teleport", false))
	check(evs.size() == 1 and evs[0]["path"] == [land] and evs[0]["from"] == Vector2i(1, 4), "told as a move marked teleport (%s)" % str(evs))
	# Next round they are on the enemy's guns in one walk; and they have teleported for the battle.
	while not tb.over and tb.round_no == 1:
		tb.act({"type": "defend"})
	bring_up(tb, term)
	check(not tb.melee_cells(term, heavy, tb.reach(term)).is_empty(), "next round they walk onto the guns")
	check(tb.teleport_cells(term).is_empty() and tb.can({"type": "teleport", "to": Vector2i(5, 1)}) != "", "once a battle: no second time (%s)" % tb.can({"type": "teleport", "to": Vector2i(5, 1)}))
	# Not out of a fight; and onto an objective takes it.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "terminators", "count": 5}], [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 20}]))
	clear_obstacles(tb2)
	var t2 := stack(tb2, "attacker", "terminators")
	var boyz := stack(tb2, "defender", "boyz")
	put(tb2, t2, Vector2i(1, 4))
	put(tb2, boyz, Vector2i(2, 4))
	put(tb2, stack(tb2, "defender", "gretchin"), Vector2i(12, 0))
	bring_up(tb2, t2)
	check(tb2.teleport_cells(t2).is_empty() and tb2.can({"type": "teleport", "to": Vector2i(6, 8)}) != "", "with an enemy next to them they cannot teleport away (%s)" % tb2.can({"type": "teleport", "to": Vector2i(6, 8)}))
	put(tb2, boyz, Vector2i(12, 8))
	tb2.objectives[Vector2i(6, 4)] = ""
	check(tb2.act({"type": "teleport", "to": Vector2i(6, 4)}) == "" and tb2.held("attacker") == 1, "landing on an objective takes it")
	# The battle AI: its Terminators, too far to strike anyone, teleport to where they
	# strike next turn; the order is lawful, and they do not teleport twice.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "terminators", "count": 8}], [{"unit": "retributors", "count": 5}, {"unit": "battle_sisters", "count": 30}]))
	clear_obstacles(tb3)
	var t3 := stack(tb3, "attacker", "terminators")
	var guns := stack(tb3, "defender", "retributors")
	put(tb3, t3, Vector2i(0, 4))
	put(tb3, guns, Vector2i(12, 2))
	put(tb3, stack(tb3, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb3, t3)
	var a := BattleAI.choose(tb3, t3)
	check(tb3.can(a) == "" and a["type"] == "teleport", "the AI's Terminators teleport instead of walking under the guns (%s)" % str(a))
	if a["type"] == "teleport":
		var near := false
		for f in tb3.living("defender"):
			if Hex.distance(a["to"], f["cell"]) <= int(t3["move"]) + 1:
				near = true
		check(near, "to a hex from which they strike next turn (%s)" % str(a["to"]))
		# Terminators have no guns: the fire they would stand under counts in full, with
		# no answering fire of theirs taken off it.
		var foes3: Array = tb3.living("defender")
		var bare := BattleAI._standing_risk(tb3, t3, a["to"], foes3, false)
		check(bare <= BattleAI.TELEPORT_RISK * BattleAI._threat(t3), "where the enemy's guns, unanswered, take less than the limit of them (%.0f of %.0f)" % [bare, BattleAI.TELEPORT_RISK * BattleAI._threat(t3)])
		var open_cell := Vector2i(8, 2)
		check(BattleAI._standing_risk(tb3, t3, open_cell, foes3, false) > BattleAI._standing_risk(tb3, t3, open_cell, foes3), "troops without guns are not credited with fire in return (%.0f against %.0f)" % [BattleAI._standing_risk(tb3, t3, open_cell, foes3, false), BattleAI._standing_risk(tb3, t3, open_cell, foes3)])
		tb3.act(a)
		while not tb3.over and tb3.round_no == 1:
			tb3.act(BattleAI.choose(tb3, tb3.active()))
		if not tb3.over and t3["total_hp"] > 0:
			bring_up(tb3, t3)
			var b := BattleAI.choose(tb3, t3)
			check(tb3.can(b) == "" and b["type"] != "teleport", "and the round after they give a lawful order that is no second teleport (%s)" % str(b))
	# Twice the guns: every hex from which they would strike next turn lies under more
	# fire than the limit, and they have no guns to answer it with, so they walk and
	# keep the teleport.
	var tb4 := TacticalBattle.new(battle_of([{"unit": "terminators", "count": 8}], [{"unit": "retributors", "count": 10}, {"unit": "battle_sisters", "count": 30}]))
	clear_obstacles(tb4)
	var t4 := stack(tb4, "attacker", "terminators")
	put(tb4, t4, Vector2i(0, 4))
	put(tb4, stack(tb4, "defender", "retributors"), Vector2i(12, 2))
	put(tb4, stack(tb4, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb4, t4)
	var c := BattleAI.choose(tb4, t4)
	var limit := BattleAI.TELEPORT_RISK * BattleAI._threat(t4)
	var under := 0.0
	if c["type"] == "teleport":
		under = BattleAI._standing_risk(tb4, t4, c["to"], tb4.living("defender"), false)
	check(tb4.can(c) == "" and under <= limit, "the AI's Terminators do not land under guns that take more than the limit of them (%s: %.0f of %.0f)" % [str(c), under, limit])


## Indirect fire (decision 0067): the Exorcist's missiles fall on what a ruin hides.
func test_indirect_fire() -> void:
	var pct := float(TacticalBattle.trait_info("indirect").get("pct", 0)) / 100.0
	check(pct > 0.0 and pct < 1.0 and TacticalBattle.unit_traits("exorcist").has("indirect"), "the data gives the Exorcist indirect fire at a share of its strength (%d%%)" % int(pct * 100))
	var tb := TacticalBattle.new(battle_of([{"unit": "exorcist", "count": 2}, {"unit": "retributors", "count": 5}], [{"unit": "havocs", "count": 10}, {"unit": "boyz", "count": 20}]))
	clear_obstacles(tb)
	var organ := stack(tb, "attacker", "exorcist")
	var heavy := stack(tb, "attacker", "retributors")
	var havocs := stack(tb, "defender", "havocs")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, organ, Vector2i(2, 4))
	put(tb, heavy, Vector2i(2, 6))
	put(tb, havocs, Vector2i(7, 4))
	put(tb, boyz, Vector2i(12, 0))
	bring_up(tb, organ)
	var open := tb.forecast(organ, havocs, true, organ["cell"])
	check(is_equal_approx(tb.shot_at(organ, organ["cell"], havocs["cell"]), 1.0) and not open["indirect"] and not open["hidden"] and open["back"], "in the open it fires as any gun, and the Havocs answer")
	tb.obstacles[Vector2i(5, 4)] = "ruin"
	check(not tb.sees(organ["cell"], havocs["cell"]) and tb.aims(organ, organ["cell"], havocs["cell"]), "behind a ruin it does not see them, and may fire all the same")
	check(is_equal_approx(tb.shot_at(organ, organ["cell"], havocs["cell"]), pct), "its blind shot keeps %d%% of its strength" % int(pct * 100))
	var fc := tb.forecast(organ, havocs, true, organ["cell"])
	check(fc["indirect"] and not fc["hidden"] and int(fc["max"]) > 0 and int(fc["max"]) < int(open["max"]), "the forecast says indirect, with less harm than in the open (%d against %d)" % [int(fc["max"]), int(open["max"])])
	check(not fc["back"] and int(fc["back_max"]) == 0, "and no answering fire: the Havocs do not see it")
	check(tb.seen_from(organ, organ["cell"]).has(havocs) and tb.can({"type": "shoot", "target": havocs["uid"]}) == "", "the order is allowed")
	# Other guns behind the same ruin are blind as before, and the Havocs cannot shoot back on their turn.
	put(tb, heavy, Vector2i(3, 4))
	check(not tb.aims(heavy, heavy["cell"], havocs["cell"]) and tb.shot_at(heavy, heavy["cell"], havocs["cell"]) == 0.0, "the Retributors beside it see nothing past the ruin")
	check(tb.shot_at(havocs, havocs["cell"], organ["cell"]) == 0.0, "nor do the Havocs see the Exorcist")
	var before := int(havocs["total_hp"])
	var mine := int(organ["total_hp"])
	tb.take_events()
	check(tb.act({"type": "shoot", "target": havocs["uid"]}) == "", "it fires")
	check(int(havocs["total_hp"]) < before and int(organ["total_hp"]) == mine, "the missiles land and nothing comes back (%d health taken)" % (before - int(havocs["total_hp"])))
	var hits: Array = tb.take_events().filter(func(e): return e["t"] == "hit")
	check(hits.size() == 1 and hits[0].get("weak", false) and hits[0].get("indirect", false), "the hit is told as a weak, indirect one (%s)" % str(hits))
	# The battle AI fires over the ruin rather than driving round it when the blind shot is all it has.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "exorcist", "count": 2}], [{"unit": "havocs", "count": 10}]))
	clear_obstacles(tb2)
	var o2 := stack(tb2, "attacker", "exorcist")
	var h2 := stack(tb2, "defender", "havocs")
	put(tb2, o2, Vector2i(2, 4))
	put(tb2, h2, Vector2i(7, 4))
	tb2.obstacles[Vector2i(5, 4)] = "ruin"
	bring_up(tb2, o2)
	var a := BattleAI.choose(tb2, o2)
	check(tb2.can(a) == "" and a["type"] in ["shoot", "move"], "the AI's Exorcist gives a lawful order (%s)" % str(a))


## Powers that work the ground (decision 0082): a gate sets a stack down elsewhere.
func test_gates_through_the_warp() -> void:
	var gate: Dictionary = TacticalBattle.gate_of("gate_of_infinity")
	var jump: Dictionary = TacticalBattle.gate_of("da_jump")
	check(int(gate.get("keep", 0)) >= 2 and bool(gate.get("hero", false)) and int(jump.get("keep", 0)) >= 2 and not jump.get("hero", false),
		"the data says how far from the enemy a gate sets troops down, and that a Librarian may go himself (%s, %s)" % [str(gate), str(jump)])
	check(Powers.field_only("gate_of_infinity") and Powers.field_only("da_jump") and Powers.field_only("smokescreen") and not Powers.field_only("vortex_of_doom") and not Powers.field_only("smite"),
		"gates and smoke work the battlefield alone; a blast that leaves a vortex is still a blast")
	check(Powers.works_in("gate_of_infinity", "battle") and Powers.works_in("gate_of_infinity", "map") and String(Powers.map_fx("da_jump")["type"]) == "teleport", "both still carry the army across the map")
	var tb := TacticalBattle.new(battle_of([{"unit": "assault_intercessors", "count": 12}, {"unit": "tactical_marines", "count": 10}, {"unit": "dreadnought", "count": 1}],
		[{"unit": "retributors", "count": 6}, {"unit": "battle_sisters", "count": 20}], master("librarian", 12)))
	clear_obstacles(tb)
	var lib := hero(tb, "attacker")
	var blades := stack(tb, "attacker", "assault_intercessors")
	var tacs := stack(tb, "attacker", "tactical_marines")
	var dread := stack(tb, "attacker", "dreadnought")
	var heavy := stack(tb, "defender", "retributors")
	var line := stack(tb, "defender", "battle_sisters")
	put(tb, lib, Vector2i(0, 4))
	put(tb, blades, Vector2i(1, 2))
	put(tb, tacs, Vector2i(1, 6))
	put(tb, dread, Vector2i(1, 8))
	put(tb, heavy, Vector2i(11, 2))
	put(tb, line, Vector2i(11, 7))
	tb.obstacles[Vector2i(8, 0)] = "rubble"
	bring_up(tb, lib)
	lib["blasted"] = true   # the free warp blast is not this test's business
	var keep := int(gate["keep"])
	var cells: Array = tb.gate_cells(lib, "gate_of_infinity", blades)
	check(not cells.is_empty() and cells.all(func(c): return tb.is_free(c) and Hex.distance(c, heavy["cell"]) >= keep and Hex.distance(c, line["cell"]) >= keep),
		"a gate may set them down on any free hex at least %d from every enemy (%d hexes)" % [keep, cells.size()])
	check(not cells.has(Vector2i(8, 0)) and not cells.has(tacs["cell"]) and not cells.has(Vector2i(10, 2)), "never on wreckage, on troops or closer than that")
	check(tb.gate_cells(lib, "gate_of_infinity", dread).is_empty() and tb.gate_cells(lib, "gate_of_infinity", heavy).is_empty(), "not a Dreadnought, and never an enemy")
	check(not tb.gate_cells(lib, "gate_of_infinity", lib).is_empty(), "the Librarian may step through himself")
	var pool: Array = tb.power_targets(lib, "gate_of_infinity")
	check(pool.has(blades) and pool.has(tacs) and pool.has(lib) and not pool.has(dread), "the power may be aimed at his troops on foot and at himself")
	var land := Vector2i(11 - keep, 2)
	check(cells.has(land) and not tb.reach(blades).has(land), "a hex far beyond their walk is among them")
	check(tb.can({"type": "cast", "power": "gate_of_infinity", "target": blades["uid"]}) != "", "the order needs the hex (%s)" % tb.can({"type": "cast", "power": "gate_of_infinity", "target": blades["uid"]}))
	check(tb.can({"type": "cast", "power": "gate_of_infinity", "target": blades["uid"], "to": Vector2i(10, 2)}) != "", "and is refused next to the enemy")
	var points := int(lib["pp"])
	tb.take_events()
	check(tb.act({"type": "cast", "power": "gate_of_infinity", "target": blades["uid"], "to": land}) == "", "the order is carried out")
	check(blades["cell"] == land and tb.unit_at(land) == blades and tb.unit_at(Vector2i(1, 2)).is_empty(), "they stand on the hex he picked and have left their own")
	check(int(lib["pp"]) == points - Powers.cost("gate_of_infinity") and lib["acted"], "it cost him his points and his turn")
	check(not blades["effects"].has("gate_of_infinity") and not blades["acted"], "it leaves no mark on them, and their own turn is still theirs")
	var evs: Array = tb.take_events()
	var cast_at := -1
	var moved_at := -1
	for i in evs.size():
		if evs[i]["t"] == "power" and evs[i]["power"] == "gate_of_infinity":
			cast_at = i
		if evs[i]["t"] == "move" and evs[i].get("teleport", false) and String(evs[i].get("gate", "")) == "gate_of_infinity":
			moved_at = i
	check(cast_at >= 0 and moved_at > cast_at and evs[moved_at]["path"] == [land] and evs[moved_at]["from"] == Vector2i(1, 2), "told as the power, then a move marked teleport and gate")
	bring_up(tb, blades)
	check(not tb.over and tb.active()["uid"] == blades["uid"] and not tb.melee_cells(blades, heavy, tb.reach(blades)).is_empty(), "on their own turn of the same round they walk onto the guns")
	# Nobody leaves a fight through a gate; an objective they land on is taken.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "assault_intercessors", "count": 12}], [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 20}], master("librarian", 12)))
	clear_obstacles(tb2)
	var lib2 := hero(tb2, "attacker")
	var b2 := stack(tb2, "attacker", "assault_intercessors")
	var boyz := stack(tb2, "defender", "boyz")
	put(tb2, lib2, Vector2i(0, 0))
	put(tb2, b2, Vector2i(1, 4))
	put(tb2, boyz, Vector2i(2, 4))
	put(tb2, stack(tb2, "defender", "gretchin"), Vector2i(12, 0))
	bring_up(tb2, lib2)
	check(tb2.gate_cells(lib2, "gate_of_infinity", b2).is_empty() and not tb2.power_targets(lib2, "gate_of_infinity").has(b2), "with an enemy next to them they cannot be taken away")
	put(tb2, boyz, Vector2i(12, 8))
	tb2.objectives[Vector2i(6, 4)] = ""
	check(tb2.act({"type": "cast", "power": "gate_of_infinity", "target": b2["uid"], "to": Vector2i(6, 4)}) == "" and tb2.held("attacker") == 1, "troops set down on an objective take it")
	# Da Jump: the Weirdboy's mobs on foot, never himself, never a machine.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}, {"unit": "deff_dread", "count": 1}], [{"unit": "retributors", "count": 6}, {"unit": "battle_sisters", "count": 30}], master("weirdboy", 12)))
	clear_obstacles(tb3)
	spend_waaagh(tb3, "attacker")
	var weird := hero(tb3, "attacker")
	var mob := stack(tb3, "attacker", "boyz")
	var guns := stack(tb3, "defender", "retributors")
	put(tb3, weird, Vector2i(0, 4))
	put(tb3, mob, Vector2i(0, 2))
	put(tb3, stack(tb3, "attacker", "deff_dread"), Vector2i(0, 7))
	put(tb3, guns, Vector2i(12, 2))
	put(tb3, stack(tb3, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb3, weird)
	weird["blasted"] = true
	var far := int(jump["keep"])
	var jumps: Array = tb3.gate_cells(weird, "da_jump", mob)
	check(not jumps.is_empty() and jumps.all(func(c): return Hex.distance(c, guns["cell"]) >= far), "Da Jump sets a mob down at least %d hexes from every enemy" % far)
	check(tb3.power_targets(weird, "da_jump") == [mob], "only a mob on foot: not the Weirdboy, not the Deff Dread")
	# The battle AI: a mob too far to land a blow is sent across the field, to a hex it
	# strikes from; the order is lawful.
	var a := BattleAI.choose(tb3, weird)
	check(tb3.can(a) == "" and a["type"] == "cast" and String(a.get("power", "")) == "da_jump" and a.get("target", -1) == mob["uid"], "the AI's Weirdboy sends his Boyz through (%s)" % str(a))
	if a.has("to"):
		var near := false
		for f in tb3.living("defender"):
			if Hex.distance(a["to"], f["cell"]) <= int(mob["move"]) + 1:
				near = true
		check(near, "to a hex from which they strike with their next walk (%s)" % str(a["to"]))
	# With the mob already in reach of a blow, he keeps his points for something else.
	put(tb3, mob, Vector2i(8, 2))
	var b := BattleAI.choose(tb3, weird)
	check(String(b.get("power", "")) != "da_jump", "not when they get there on foot (%s)" % str(b))
	# Weighing a gate changes nothing on the troops: with the Waaagh! on, the Boyz keep it.
	var tb5 := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}], [{"unit": "retributors", "count": 6}, {"unit": "battle_sisters", "count": 30}], master("weirdboy", 12)))
	clear_obstacles(tb5)
	var weird5 := hero(tb5, "attacker")
	var mob5 := stack(tb5, "attacker", "boyz")
	put(tb5, weird5, Vector2i(0, 4))
	put(tb5, mob5, Vector2i(0, 2))
	put(tb5, stack(tb5, "defender", "retributors"), Vector2i(12, 2))
	put(tb5, stack(tb5, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb5, weird5)
	weird5["blasted"] = true
	check(tb5.act({"type": "waaagh"}) == "" and int(mob5.get("waaagh_pct", 0)) > 0, "the Weirdboy calls the Waaagh!")
	var on_pct := int(mob5["waaagh_pct"])
	var on_move := int(mob5["move"])
	var c5 := BattleAI.choose(tb5, weird5)
	check(int(mob5.get("waaagh_pct", 0)) == on_pct and int(mob5["move"]) == on_move, "and the Boyz still have it after he has weighed Da Jump (%s)" % str(c5))
	# Terminators have teleporters of their own: the Librarian keeps his points.
	var tb4 := TacticalBattle.new(battle_of([{"unit": "terminators", "count": 6}], [{"unit": "retributors", "count": 8}, {"unit": "battle_sisters", "count": 30}], master("librarian", 12)))
	clear_obstacles(tb4)
	spend_oath(tb4, "attacker")
	var lib4 := hero(tb4, "attacker")
	var termis := stack(tb4, "attacker", "terminators")
	put(tb4, lib4, Vector2i(0, 4))
	put(tb4, termis, Vector2i(0, 2))
	put(tb4, stack(tb4, "defender", "retributors"), Vector2i(12, 2))
	put(tb4, stack(tb4, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb4, lib4)
	check(not tb4.teleport_cells(termis).is_empty() and tb4.power_targets(lib4, "gate_of_infinity").has(termis) and BattleAI._field_power(tb4, lib4, tb4.living("defender")).is_empty(),
		"the AI's Librarian opens no gate for Terminators who have teleporters of their own")
	# A quick battle has no ground: there the power finds nothing to work on.
	var own_q := [{"total_hp": 10, "is_hero": false, "ranged": false, "effects": [], "unit": "boyz", "side": "attacker"}]
	var caster_q := {"total_hp": 10, "is_hero": true, "ranged": false, "effects": [], "side": "attacker", "powers": ["da_jump"], "pp": 20, "cast": {}}
	check(Powers.targets("da_jump", caster_q, own_q, []).is_empty() and Powers.targets("smokescreen", caster_q, own_q, []).is_empty(), "in a quick battle a gate and smoke have nothing to work on")


## Powers that work the ground (decision 0082): smoke nothing is seen through.
func test_smokescreen() -> void:
	var g: Dictionary = TacticalBattle.ground_of("smokescreen")
	check(String(g.get("kind", "")) == "smoke" and int(g.get("radius", 0)) == 1 and int(g.get("rounds", 0)) >= 2, "the data says how wide the smoke lies and how long (%s)" % str(g))
	var tb := TacticalBattle.new(battle_of([{"unit": "assault_intercessors", "count": 12}, {"unit": "tactical_marines", "count": 10}, {"unit": "scouts", "count": 10}],
		[{"unit": "retributors", "count": 6}, {"unit": "battle_sisters", "count": 30}, {"unit": "exorcist", "count": 1}], master("captain", 12), Balance.typical_hero("canoness", 3)))
	check(not Powers.works_in("smokescreen", "map") and int(GameData.powers["smokescreen"]["level"]) == 1, "Smokescreen is a first Rite of Battle, for the battlefield")
	clear_obstacles(tb)
	spend_oath(tb, "attacker")
	spend_miracles(tb, "defender")
	var cap := hero(tb, "attacker")
	var blades := stack(tb, "attacker", "assault_intercessors")
	var tacs := stack(tb, "attacker", "tactical_marines")
	var scouts := stack(tb, "attacker", "scouts")
	var heavy := stack(tb, "defender", "retributors")
	var line := stack(tb, "defender", "battle_sisters")
	put(tb, cap, Vector2i(0, 8))
	put(tb, blades, Vector2i(6, 4))
	put(tb, tacs, Vector2i(2, 4))
	put(tb, scouts, Vector2i(6, 8))
	put(tb, heavy, Vector2i(11, 4))
	put(tb, line, Vector2i(11, 8))
	put(tb, hero(tb, "defender"), Vector2i(12, 0))
	var exo := stack(tb, "defender", "exorcist")
	put(tb, exo, Vector2i(12, 2))
	bring_up(tb, cap)
	# Smoke over the blades would lie between his own Tactical Marines and the guns they
	# fire at: the battle AI does not blind its own guns.
	check(BattleAI._smoke_worth(tb, cap, "smokescreen", blades, tb.living("defender")) == 0.0 and BattleAI._field_power(tb, cap, tb.living("defender")).is_empty(), "the AI's Captain pops no smoke that would cost his own guns a shot")
	check(tb.sees(heavy["cell"], blades["cell"]) and tb.shot_at(heavy, heavy["cell"], blades["cell"]) > 0.0 and tb.sees(tacs["cell"], heavy["cell"]), "before the smoke the guns see them")
	var points := int(cap["pp"])
	tb.take_events()
	check(tb.act({"type": "cast", "power": "smokescreen", "target": blades["uid"]}) == "", "the order is carried out")
	check(tb.zones.size() == 1 and String(tb.zones[0]["kind"]) == "smoke" and (tb.zones[0]["cells"] as Array).size() == 7 and int(cap["pp"]) == points - Powers.cost("smokescreen"), "smoke lies on their hex and the six around it")
	check(not blades["effects"].has("smokescreen"), "it is on the ground, not on them")
	var laid: Array = tb.take_events().filter(func(e): return e["t"] == "ground" and e["what"] == "laid")
	check(laid.size() == 1 and String(laid[0]["kind"]) == "smoke" and (laid[0]["cells"] as Array).has(Vector2i(6, 4)) and int(laid[0]["rounds"]) == int(g["rounds"]), "the event names the hexes and the rounds")
	check(tb.smoke_at(Vector2i(6, 4)) and tb.smoke_at(Vector2i(7, 4)) and not tb.smoke_at(Vector2i(8, 4)), "the field knows which hexes are under it")
	check(not tb.sees(heavy["cell"], blades["cell"]) and tb.shot_at(heavy, heavy["cell"], blades["cell"]) == 0.0 and tb.blocker(heavy["cell"], blades["cell"]) != Vector2i(-1, -1), "the guns no longer see the stack in the smoke")
	check(not tb.sees(tacs["cell"], heavy["cell"]) and not tb.sees(heavy["cell"], tacs["cell"]), "nor each other through it")
	check(tb.sees(line["cell"], scouts["cell"]), "a line that crosses no smoke is as clear as before")
	check(tb.reach(blades).has(Vector2i(7, 4)) or blades["acted"], "troops walk through it freely")
	var fc := tb.forecast(heavy, blades, true, heavy["cell"])
	check(fc.get("hidden", false), "a forecast says the target is hidden")
	# Indirect fire falls into the smoke as it falls behind a ruin.
	var arc := tb.forecast(exo, blades, true, exo["cell"])
	check(tb.aims(exo, exo["cell"], blades["cell"]) and not tb.sees(exo["cell"], blades["cell"]) and arc.get("indirect", false) and not arc.get("hidden", false) and int(arc["max"]) > 0, "the Exorcist's missiles still fall into it, as indirect fire")
	bring_up(tb, heavy)
	if not tb.over and tb.active()["uid"] == heavy["uid"]:
		check(tb.can({"type": "shoot", "target": blades["uid"]}) != "", "a shot at them is refused (%s)" % tb.can({"type": "shoot", "target": blades["uid"]}))
	# An enemy one hex from a stack in the smoke sees it; a blow goes in as ever.
	put(tb, line, Vector2i(6, 5))
	check(Hex.distance(line["cell"], blades["cell"]) == 1 and tb.sees(line["cell"], blades["cell"]), "at one hex they see each other")
	put(tb, line, Vector2i(11, 8))
	# Guns in the smoke still answer a charge: that fire is at one hex.
	put(tb, scouts, Vector2i(5, 4))
	check(tb.smoke_at(scouts["cell"]) and tb.shot_at(scouts, scouts["cell"], heavy["cell"]) == 0.0 and tb.overwatch(line, scouts, Vector2i(4, 4)) > 0.0, "Scouts in the smoke fire at nobody far off, and still fire at whoever runs in at them")
	put(tb, scouts, Vector2i(6, 8))
	# The battle AI: blades alone under the guns, and the Captain behind them.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "assault_intercessors", "count": 12}], [{"unit": "retributors", "count": 8}, {"unit": "celestian_sacresants", "count": 4}], master("captain", 12)))
	clear_obstacles(tb3)
	spend_oath(tb3, "attacker")
	spend_miracles(tb3, "defender")
	var cap3 := hero(tb3, "attacker")
	var blades3 := stack(tb3, "attacker", "assault_intercessors")
	put(tb3, cap3, Vector2i(0, 4))
	put(tb3, blades3, Vector2i(6, 4))
	put(tb3, stack(tb3, "defender", "retributors"), Vector2i(12, 4))
	put(tb3, stack(tb3, "defender", "celestian_sacresants"), Vector2i(12, 8))
	bring_up(tb3, cap3)
	var a := BattleAI.choose(tb3, cap3)
	check(tb3.can(a) == "" and a["type"] == "cast" and String(a.get("power", "")) == "smokescreen" and a.get("target", -1) == blades3["uid"], "the AI's Captain pops smoke over his blades under the guns (%s)" % str(a))
	check(BattleAI._smoke_worth(tb3, cap3, "smokescreen", blades3, tb3.living("defender")) > 0.0, "it spares them fire")
	tb3.act({"type": "cast", "power": "smokescreen", "target": blades3["uid"]})
	check(BattleAI._smoke_worth(tb3, cap3, "smokescreen", blades3, tb3.living("defender")) <= 0.0, "and a second smoke over the first would spare nothing")
	# With no gun to hide from, none at all.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "assault_intercessors", "count": 12}], [{"unit": "boyz", "count": 30}], master("captain", 12)))
	clear_obstacles(tb2)
	spend_oath(tb2, "attacker")
	spend_waaagh(tb2, "defender")
	var cap2 := hero(tb2, "attacker")
	put(tb2, cap2, Vector2i(0, 8))
	put(tb2, stack(tb2, "attacker", "assault_intercessors"), Vector2i(5, 4))
	put(tb2, stack(tb2, "defender", "boyz"), Vector2i(11, 4))
	bring_up(tb2, cap2)
	var b := BattleAI.choose(tb2, cap2)
	check(String(b.get("power", "")) != "smokescreen", "the AI pops no smoke where no gun fires (%s)" % str(b))
	# It thins when its rounds are over.
	var began := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no < began + int(g["rounds"]) and guard < 200:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.zones.is_empty() and not tb.smoke_at(Vector2i(6, 4)) and (tb.over or tb.sees(heavy["cell"], blades["cell"])), "after %d rounds the smoke is gone" % int(g["rounds"]))
	check(tb.take_events().any(func(e): return e["t"] == "ground" and e["what"] == "ends" and String(e["kind"]) == "smoke"), "and the event says so")


## Powers that work the ground (decision 0082): cursed earth that stays.
func test_cursed_earth_stays() -> void:
	var g: Dictionary = TacticalBattle.ground_of("cursed_earth")
	check(String(g.get("kind", "")) == "cursed" and int(g.get("rounds", 0)) >= 2, "the data says how long the earth stays cursed (%s)" % str(g))
	var tb := TacticalBattle.new(battle_of([{"unit": "cultists", "count": 30}], [{"unit": "boyz", "count": 60}, {"unit": "boyz", "count": 60}, {"unit": "nobz", "count": 8}], master("sorcerer", 12)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	var sorc := hero(tb, "attacker")
	var cult := stack(tb, "attacker", "cultists")
	var foes: Array = tb.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb, sorc, Vector2i(0, 4))
	put(tb, cult, Vector2i(4, 4))
	put(tb, foes[0], Vector2i(8, 4))
	put(tb, foes[1], Vector2i(10, 1))
	put(tb, foes[2], Vector2i(12, 8))
	bring_up(tb, sorc)
	tb.take_events()
	check(tb.act({"type": "cast", "power": "cursed_earth", "target": foes[0]["uid"]}) == "", "Cursed Earth is aimed at an enemy")
	check(foes[0]["effects"].has("cursed_earth") and not foes[1]["effects"].has("cursed_earth"), "the enemy on it is cursed as before, one far off is not")
	check(tb.zones.size() == 1 and String(tb.zones[0]["kind"]) == "cursed" and String(tb.zones[0]["side"]) == "attacker" and (tb.zones[0]["cells"] as Array).size() == 7 and (tb.zones[0]["cells"] as Array).has(Vector2i(7, 4)),
		"and the ground under it and around it stays cursed")
	check(tb.take_events().any(func(e): return e["t"] == "ground" and e["what"] == "laid" and String(e["kind"]) == "cursed"), "the event says so")
	var burn := Powers.burn_strength("cursed_earth", sorc) * int(GameData.powers["cursed_earth"]["effect"]["burn_rounds"])
	check(tb.hazard_at(foes[1], Vector2i(7, 4)) == burn and burn > 0, "an enemy that would end its move there has that to fear (%d)" % tb.hazard_at(foes[1], Vector2i(7, 4)))
	check(tb.hazard_at(foes[0], Vector2i(7, 4)) == 0 and tb.hazard_at(cult, Vector2i(7, 4)) == 0 and tb.hazard_at(foes[1], Vector2i(5, 4)) == 0, "not one cursed already, not the Sorcerer's own, not beside it")
	# The battle AI walks nobody onto it while other ground is in reach.
	put(tb, foes[1], Vector2i(9, 2))
	bring_up(tb, foes[1])
	var r := tb.reach(foes[1])
	var safe := BattleAI._safe_reach(tb, foes[1], r)
	check(r.has(Vector2i(8, 3)) and not safe.has(Vector2i(8, 3)) and safe.size() < r.size() and BattleAI._hazard(tb, foes[1], Vector2i(8, 3)) > 0.0, "the AI counts the cursed hexes out of its walks")
	# The Boyz walk onto it all the same: the curse takes hold of them.
	tb.take_events()
	check(tb.act({"type": "move", "to": Vector2i(8, 3)}) == "", "the Boyz walk onto it")
	check(foes[1]["effects"].has("cursed_earth") and not (foes[1].get("burns", {}) as Dictionary).is_empty(), "the curse takes hold of them")
	var took: Array = tb.take_events().filter(func(e): return e["t"] == "ground" and e["what"] == "takes")
	check(took.size() == 1 and int(took[0]["slot"]) == int(foes[1]["index"]) and took[0]["cell"] == Vector2i(8, 3) and (took[0]["status"] as Array).has("burn"), "told as the ground taking hold of them (%s)" % str(took))
	# The Sorcerer's own troops walk over it unharmed.
	put(tb, cult, Vector2i(6, 3))
	bring_up(tb, cult)
	if not tb.over and tb.active()["uid"] == cult["uid"]:
		tb.act({"type": "move", "to": Vector2i(7, 3)})
		check(not cult["effects"].has("cursed_earth"), "his own Cultists stand on it unharmed")
	# It wears off.
	var began := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no < began + int(g["rounds"]) and guard < 300:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.over or (tb.zones.is_empty() and tb.hazard_at(foes[2], Vector2i(7, 4)) == 0), "after %d rounds the ground is clean again" % int(g["rounds"]))


## More powers that work the ground (decision 0084): Purge the Unclean leaves burning ground.
func test_holy_fire_stays() -> void:
	var g: Dictionary = TacticalBattle.ground_of("purge_the_unclean")
	check(String(g.get("kind", "")) == "fire" and int(g.get("rounds", 0)) >= 2, "the data says how long the ground burns (%s)" % str(g))
	var tb := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 20}], [{"unit": "boyz", "count": 60}, {"unit": "boyz", "count": 60}, {"unit": "nobz", "count": 8}], master("canoness", 12)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	spend_miracles(tb, "attacker")
	var can := hero(tb, "attacker")
	var sis := stack(tb, "attacker", "battle_sisters")
	var foes: Array = tb.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb, can, Vector2i(0, 4))
	put(tb, sis, Vector2i(4, 4))
	put(tb, foes[0], Vector2i(8, 4))
	put(tb, foes[1], Vector2i(10, 1))
	put(tb, foes[2], Vector2i(12, 8))
	bring_up(tb, can)
	tb.take_events()
	check(tb.act({"type": "cast", "power": "purge_the_unclean", "target": foes[0]["uid"]}) == "", "Purge the Unclean is aimed at an enemy")
	check((foes[0].get("burns", {}) as Dictionary).has("purge_the_unclean") and (foes[1].get("burns", {}) as Dictionary).is_empty(), "the enemy under it burns as before, one far off does not")
	check(tb.zones.size() == 1 and String(tb.zones[0]["kind"]) == "fire" and (tb.zones[0]["cells"] as Array).size() == 7 and (tb.zones[0]["cells"] as Array).has(Vector2i(7, 4)), "and the ground under it and around it burns on")
	check(tb.take_events().any(func(e): return e["t"] == "ground" and e["what"] == "laid" and String(e["kind"]) == "fire"), "the event says so")
	var burn := Powers.burn_strength("purge_the_unclean", can) * int(GameData.powers["purge_the_unclean"]["effect"]["burn_rounds"])
	check(tb.hazard_at(foes[1], Vector2i(7, 4)) == burn and burn > 0, "an enemy that would end its move there has that to fear (%d)" % tb.hazard_at(foes[1], Vector2i(7, 4)))
	check(tb.hazard_at(foes[0], Vector2i(7, 4)) == 0 and tb.hazard_at(sis, Vector2i(7, 4)) == 0 and tb.hazard_at(foes[1], Vector2i(5, 4)) == 0, "not one that burns already, not the Canoness's own, not beside it")
	put(tb, foes[1], Vector2i(9, 2))
	bring_up(tb, foes[1])
	var r := tb.reach(foes[1])
	check(r.has(Vector2i(8, 3)) and not BattleAI._safe_reach(tb, foes[1], r).has(Vector2i(8, 3)), "the AI counts the burning hexes out of its walks")
	tb.take_events()
	check(tb.act({"type": "move", "to": Vector2i(8, 3)}) == "", "the Boyz walk onto it")
	check((foes[1].get("burns", {}) as Dictionary).has("purge_the_unclean"), "and catch fire")
	var took: Array = tb.take_events().filter(func(e): return e["t"] == "ground" and e["what"] == "takes")
	check(took.size() == 1 and String(took[0]["kind"]) == "fire" and int(took[0]["slot"]) == int(foes[1]["index"]) and (took[0]["status"] as Array).has("burn"), "told as the ground setting them alight (%s)" % str(took))
	put(tb, sis, Vector2i(6, 3))
	bring_up(tb, sis)
	if not tb.over and tb.active()["uid"] == sis["uid"]:
		tb.act({"type": "move", "to": Vector2i(7, 3)})
		check((sis.get("burns", {}) as Dictionary).is_empty(), "her own Sisters walk through it unharmed")
	var began := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no < began + int(g["rounds"]) and guard < 300:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.over or (tb.zones.is_empty() and tb.hazard_at(foes[2], Vector2i(7, 4)) == 0), "after %d rounds the fire is out" % int(g["rounds"]))


## Decision 0084: Divine Ministration leaves hallowed ground.
func test_hallowed_ground() -> void:
	var g: Dictionary = TacticalBattle.ground_of("divine_ministration")
	check(String(g.get("kind", "")) == "hallowed" and int(g.get("rounds", 0)) >= 2 and int(g.get("pct", 0)) > 0 and int(g.get("pct", 0)) <= 100, "the data says how long the ground stays hallowed and what it gives back (%s)" % str(g))
	var tb := TacticalBattle.new(battle_of([{"unit": "battle_sisters", "count": 40}, {"unit": "retributors", "count": 10}, {"unit": "seraphim", "count": 10}], [{"unit": "boyz", "count": 30}], master("hospitaller", 12)))
	clear_obstacles(tb)
	spend_waaagh(tb, "defender")
	spend_miracles(tb, "attacker")
	var hos := hero(tb, "attacker")
	var sis := stack(tb, "attacker", "battle_sisters")
	var ret := stack(tb, "attacker", "retributors")
	var ser := stack(tb, "attacker", "seraphim")
	var boyz := stack(tb, "defender", "boyz")
	put(tb, hos, Vector2i(0, 4))
	put(tb, sis, Vector2i(3, 4))
	put(tb, ret, Vector2i(3, 3))
	put(tb, ser, Vector2i(3, 7))
	put(tb, boyz, Vector2i(12, 4))
	for c in [sis, ret, ser, boyz]:
		c["total_hp"] = int(c["start_hp"]) / 2
		c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
	bring_up(tb, hos)
	hos["tended"] = true
	tb.take_events()
	var was := int(sis["total_hp"])
	check(tb.act({"type": "cast", "power": "divine_ministration", "target": sis["uid"]}) == "" and int(sis["total_hp"]) > was, "Divine Ministration heals a stack as before")
	check(tb.zones.size() == 1 and String(tb.zones[0]["kind"]) == "hallowed" and (tb.zones[0]["cells"] as Array).size() == 7 and (tb.zones[0]["cells"] as Array).has(ret["cell"]) and not (tb.zones[0]["cells"] as Array).has(ser["cell"]),
		"and the ground under it and beside it stays hallowed")
	check(not tb.hallowed_for(ret, ret["cell"]).is_empty() and tb.hallowed_for(ser, ser["cell"]).is_empty() and tb.hallowed_for(boyz, ret["cell"]).is_empty(), "for her own troops who stand on it, nobody else")
	var z: Dictionary = tb.zones[0]
	var give := tb.hallow_amount(z, ret)
	check(give > 0 and give == mini(int(ret["start_hp"]) - int(ret["total_hp"]), int(Powers.strength("divine_ministration", hos) * int(g["pct"]) / 100.0)), "it gives back %d%% of the heal (%d)" % [int(g["pct"]), give])
	# A burn on the Retributors is lifted with it, before it bites.
	Powers._set_burn(ret, "test_fire", 5, 2, "defender")
	var ret_hp := int(ret["total_hp"])
	var ser_hp := int(ser["total_hp"])
	var began := tb.round_no
	var guard := 0
	tb.take_events()
	while not tb.over and tb.round_no == began and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	var mends: Array = tb.take_events().filter(func(e): return e["t"] == "ground" and e["what"] == "mends")
	# (Her skill Acts of Faith heals the whole army a little first, on the ground or off it.)
	var full := int(Powers.strength("divine_ministration", hos) * int(g["pct"]) / 100.0)
	var got: Array = []
	if mends.size() == 1:
		got = (mends[0]["targets"] as Array).filter(func(t): return int(t["slot"]) == int(ret["index"]))
	check(got.size() == 1 and int(got[0]["healed"]) == full and (got[0].get("status", []) as Array).has("cleansed"), "when the round ends the ground mends the Retributors on it by %d and cleanses them (%s)" % [full, str(mends)])
	check(int(ret["total_hp"]) >= ret_hp + full and (ret.get("burns", {}) as Dictionary).is_empty(), "their health is back and the burn is gone before it bites (%d -> %d)" % [ret_hp, int(ret["total_hp"])])
	check(mends.size() == 1 and not (mends[0]["targets"] as Array).any(func(t): return int(t["slot"]) == int(ser["index"])) and int(ser["total_hp"]) - ser_hp < full, "the Seraphim off it get nothing from it")
	guard = 0
	while not tb.over and tb.round_no < began + int(g["rounds"]) and guard < 300:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.over or tb.zones.is_empty(), "after %d rounds the ground is plain earth again" % int(g["rounds"]))


## Decision 0084: the Warboss's Tellyporta takes machines too.
func test_tellyporta() -> void:
	var gate: Dictionary = TacticalBattle.gate_of("tellyporta")
	check(int(gate.get("keep", 0)) >= 2 and bool(gate.get("big", false)) and not gate.get("hero", false) and Powers.field_only("tellyporta"), "the data says the Tellyporta takes machines and never the Warboss (%s)" % str(gate))
	var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 30}, {"unit": "deff_dread", "count": 2}], [{"unit": "retributors", "count": 6}, {"unit": "battle_sisters", "count": 30}], master("warboss", 12)))
	clear_obstacles(tb)
	spend_waaagh(tb, "attacker")
	spend_miracles(tb, "defender")
	var boss := hero(tb, "attacker")
	var mob := stack(tb, "attacker", "boyz")
	var dread := stack(tb, "attacker", "deff_dread")
	var guns := stack(tb, "defender", "retributors")
	put(tb, boss, Vector2i(0, 4))
	put(tb, mob, Vector2i(0, 2))
	put(tb, dread, Vector2i(0, 6))
	put(tb, guns, Vector2i(12, 2))
	put(tb, stack(tb, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb, boss)
	var far := int(gate["keep"])
	var cells: Array = tb.gate_cells(boss, "tellyporta", dread)
	check(not cells.is_empty() and cells.all(func(c): return Hex.distance(c, guns["cell"]) >= far), "the Tellyporta sets a Deff Dread down at least %d hexes from every enemy" % far)
	var who: Array = tb.power_targets(boss, "tellyporta")
	check(who.has(dread) and who.has(mob) and not who.has(boss), "machines and mobs, never the Warboss")
	check(tb.gate_cells(boss, "da_jump", dread).is_empty(), "Da Jump still takes no machine")
	tb.take_events()
	check(tb.act({"type": "cast", "power": "tellyporta", "target": dread["uid"], "to": Vector2i(9, 3)}) == "" and dread["cell"] == Vector2i(9, 3), "the Deff Dreads go through")
	check(tb.take_events().any(func(e): return e["t"] == "move" and e.get("teleport", false) and String(e.get("gate", "")) == "tellyporta"), "told as a move through the Tellyporta")
	# The battle AI: Deff Dreads too far to land a blow are sent through, to a hex they
	# strike from.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "deff_dread", "count": 3}], [{"unit": "retributors", "count": 8}, {"unit": "battle_sisters", "count": 30}], master("warboss", 12)))
	clear_obstacles(tb2)
	spend_waaagh(tb2, "attacker")
	spend_miracles(tb2, "defender")
	var boss2 := hero(tb2, "attacker")
	var dread2 := stack(tb2, "attacker", "deff_dread")
	put(tb2, boss2, Vector2i(0, 4))
	put(tb2, dread2, Vector2i(0, 2))
	put(tb2, stack(tb2, "defender", "retributors"), Vector2i(12, 2))
	put(tb2, stack(tb2, "defender", "battle_sisters"), Vector2i(12, 7))
	bring_up(tb2, boss2)
	var a := BattleAI.choose(tb2, boss2)
	check(tb2.can(a) == "" and a["type"] == "cast" and String(a.get("power", "")) == "tellyporta" and a.get("target", -1) == dread2["uid"], "the AI's Warboss sends his Deff Dreads through (%s)" % str(a))
	# In a quick battle it has nothing to work on.
	var own_q := [{"total_hp": 50, "start_hp": 50, "is_hero": false, "ranged": false, "effects": [], "side": "attacker", "unit": "deff_dread", "count": 1, "hp_each": 50}]
	var caster_q := {"total_hp": 10, "is_hero": true, "ranged": false, "effects": [], "side": "attacker", "powers": ["tellyporta"], "pp": 20, "cast": {}}
	check(Powers.targets("tellyporta", caster_q, own_q, []).is_empty() and Powers.targets("dark_obscuration", caster_q, own_q, []).is_empty(), "in a quick battle the Tellyporta and the darkness have nothing to work on")


## Decision 0084: the Chaos Lord's Dark Obscuration.
func test_dark_obscuration() -> void:
	var g: Dictionary = TacticalBattle.ground_of("dark_obscuration")
	check(String(g.get("kind", "")) == "dark" and int(g.get("rounds", 0)) >= 1 and int(g.get("within", 0)) >= 1 and Powers.field_only("dark_obscuration"), "the data says how long the darkness stays and from how near troops in it are seen (%s)" % str(g))
	var near := int(g["within"])
	var tb := TacticalBattle.new(battle_of([{"unit": "havocs", "count": 6}, {"unit": "cultists", "count": 30}], [{"unit": "retributors", "count": 6}, {"unit": "battle_sisters", "count": 20}, {"unit": "exorcist", "count": 1}], master("chaos_lord", 12)))
	clear_obstacles(tb)
	spend_miracles(tb, "defender")
	var lord := hero(tb, "attacker")
	var hav := stack(tb, "attacker", "havocs")
	var cult := stack(tb, "attacker", "cultists")
	var ret := stack(tb, "defender", "retributors")
	var sis := stack(tb, "defender", "battle_sisters")
	var exo := stack(tb, "defender", "exorcist")
	put(tb, lord, Vector2i(0, 4))
	put(tb, hav, Vector2i(3, 4))
	put(tb, cult, Vector2i(3, 7))
	put(tb, ret, Vector2i(10, 4))
	put(tb, sis, Vector2i(3 + near, 4))
	put(tb, exo, Vector2i(12, 8))
	bring_up(tb, lord)
	check(tb.sees(ret["cell"], hav["cell"]) and tb.shot_at(ret, ret["cell"], hav["cell"]) > 0.0, "before it the Retributors see the Havocs across the field")
	tb.take_events()
	check(tb.act({"type": "cast", "power": "dark_obscuration", "target": hav["uid"]}) == "", "Dark Obscuration is laid over the Havocs")
	check(tb.zones.size() == 1 and String(tb.zones[0]["kind"]) == "dark" and (tb.zones[0]["cells"] as Array).size() == 7 and tb.dark_at(hav["cell"]) == near and tb.dark_at(cult["cell"]) == 0, "darkness lies on their hex and the six around it")
	check(tb.take_events().any(func(e): return e["t"] == "ground" and e["what"] == "laid" and String(e["kind"]) == "dark"), "the event says so")
	check(not tb.sees(ret["cell"], hav["cell"]) and tb.shot_at(ret, ret["cell"], hav["cell"]) == 0.0 and tb.blocker(ret["cell"], hav["cell"]) == hav["cell"], "the Retributors far off no longer see them")
	check(tb.sees(hav["cell"], ret["cell"]) and tb.shot_at(hav, hav["cell"], ret["cell"]) > 0.0, "the Havocs fire out of it as ever")
	check(tb.sees(sis["cell"], hav["cell"]), "Sisters %d hexes away still see them" % near)
	check(tb.sees(ret["cell"], cult["cell"]), "and troops beside the darkness are seen as ever")
	var fc := tb.forecast(ret, hav, true, ret["cell"])
	check(fc["hidden"], "a shot at them from afar is a shot at nothing")
	check(tb.aims(exo, exo["cell"], hav["cell"]) and tb.shot_at(exo, exo["cell"], hav["cell"]) > 0.0, "the Exorcist's missiles fall into it blind")
	var back := tb.forecast(hav, ret, true, hav["cell"])
	check(not back["hidden"] and not back["back"], "and the Retributors do not answer fire they cannot see (%s)" % str(back.get("back")))
	bring_up(tb, ret)
	if not tb.over and tb.active()["uid"] == ret["uid"]:
		check(tb.can({"type": "shoot", "target": hav["uid"]}) != "", "the order to fire at them is refused")
	# The battle AI: its Chaos Lord lays the darkness over Havocs the enemy's guns reach,
	# and not where nobody is shot at.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "havocs", "count": 6}], [{"unit": "retributors", "count": 10}, {"unit": "retributors", "count": 10}], master("chaos_lord", 12)))
	clear_obstacles(tb2)
	spend_miracles(tb2, "defender")
	var lord2 := hero(tb2, "attacker")
	var hav2 := stack(tb2, "attacker", "havocs")
	var guns: Array = tb2.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb2, lord2, Vector2i(0, 7))
	put(tb2, hav2, Vector2i(2, 2))
	put(tb2, guns[0], Vector2i(8, 2))
	put(tb2, guns[1], Vector2i(8, 4))
	bring_up(tb2, lord2)
	for f in guns:
		f["acted"] = false
	var a := BattleAI.choose(tb2, lord2)
	check(tb2.can(a) == "" and a["type"] == "cast" and String(a.get("power", "")) == "dark_obscuration" and a.get("target", -1) == hav2["uid"], "the AI's Chaos Lord lays the darkness over Havocs under the guns (%s)" % str(a))
	for f in guns:
		f["acted"] = true
	var b := BattleAI.choose(tb2, lord2)
	check(String(b.get("power", "")) != "dark_obscuration", "and keeps his points when the guns have fired (%s)" % str(b))
	var began := tb.round_no
	var guard := 0
	while not tb.over and tb.round_no < began + int(g["rounds"]) and guard < 300:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.over or (tb.zones.is_empty() and tb.sees(ret["cell"], hav["cell"])), "after %d rounds the darkness lifts" % int(g["rounds"]))


## Powers that work the ground (decision 0082): a vortex that stays and drifts.
func test_vortex_stays_and_drifts() -> void:
	var g: Dictionary = TacticalBattle.ground_of("vortex_of_doom")
	check(String(g.get("kind", "")) == "vortex" and int(g.get("rounds", 0)) >= 2 and int(g.get("pct", 0)) > 0 and int(g.get("pct", 0)) < 100, "the data says how long the vortex stays and how hard it strikes (%s)" % str(g))
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}], [{"unit": "boyz", "count": 80}, {"unit": "boyz", "count": 80}, {"unit": "nobz", "count": 8}], master("librarian", 12)))
	clear_obstacles(tb)
	spend_oath(tb, "attacker")
	spend_waaagh(tb, "defender")
	var lib := hero(tb, "attacker")
	var tacs := stack(tb, "attacker", "tactical_marines")
	var foes: Array = tb.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb, lib, Vector2i(0, 4))
	put(tb, tacs, Vector2i(7, 4))
	put(tb, foes[0], Vector2i(8, 4))
	put(tb, foes[1], Vector2i(9, 4))
	put(tb, foes[2], Vector2i(12, 8))
	bring_up(tb, lib)
	lib["blasted"] = true
	tb.take_events()
	check(tb.act({"type": "cast", "power": "vortex_of_doom", "target": foes[0]["uid"]}) == "", "Vortex of Doom is aimed at an enemy")
	check(tb.zones.size() == 1 and String(tb.zones[0]["kind"]) == "vortex" and tb.zones[0]["centre"] == Vector2i(8, 4) and int(tb.zones[0]["rounds"]) == int(g["rounds"]), "the vortex stays on the hex it opened on")
	check(tb.zone_cells(tb.zones[0]).size() == 7 and tb.zones_at(Vector2i(9, 4)).size() == 1 and tb.zones_at(Vector2i(11, 4)).is_empty(), "it reaches its own hex and the six around it")
	var z: Dictionary = tb.zones[0]
	var due := tb.vortex_damage(z, foes[1])
	var whole := Powers.blast_damage("vortex_of_doom", lib, foes[1])
	check(due == int(whole * int(g["pct"]) / 100.0) and due > 0, "when the round ends it strikes for %d%% of the blast (%d of %d)" % [int(g["pct"]), due, whole])
	check(tb.hazard_at(foes[1], Vector2i(9, 4)) == due and tb.hazard_at(tacs, Vector2i(7, 4)) == tb.vortex_damage(z, tacs) and tb.hazard_at(foes[2], Vector2i(12, 8)) == 0, "friend and foe beside it have that to fear, troops far off nothing")
	check(BattleAI._hazard(tb, tacs, Vector2i(7, 4)) > 0.0 and BattleAI._hazard(tb, tacs, Vector2i(3, 4)) == 0.0, "the battle AI weighs it")
	# The battle AI takes the Librarian's own troops out of it when they have nothing better to do there.
	bring_up(tb, foes[2])
	var before := {}
	for c in [tacs, foes[0], foes[1], foes[2]]:
		before[c["uid"]] = int(c["total_hp"])
	var began := tb.round_no
	var guard := 0
	tb.take_events()
	while not tb.over and tb.round_no == began and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	var evs: Array = tb.take_events()
	var struck: Array = evs.filter(func(e): return e["t"] == "ground" and e["what"] == "strikes")
	check(struck.size() == 1 and struck[0]["cell"] == Vector2i(8, 4), "the round's end has the vortex strike")
	if struck.size() == 1:
		var slots: Array = struck[0]["targets"].map(func(t): return "%s%d" % [t["side"], int(t["slot"])])
		check(slots.has("attacker%d" % int(tacs["index"])) and slots.has("defender%d" % int(foes[0]["index"])) and slots.has("defender%d" % int(foes[1]["index"])) and not slots.has("defender%d" % int(foes[2]["index"])),
			"everyone on its hex and beside it, friend and foe, and nobody further off (%s)" % str(slots))
	check(int(tacs["total_hp"]) < int(before[tacs["uid"]]) and int(foes[1]["total_hp"]) < int(before[foes[1]["uid"]]) and int(foes[2]["total_hp"]) == int(before[foes[2]["uid"]]), "their health shows it")
	var drift: Array = evs.filter(func(e): return e["t"] == "ground" and e["what"] == "drifts")
	check(drift.size() == 1 and not tb.zones.is_empty() and Hex.distance(tb.zones[0]["centre"], Vector2i(8, 4)) == 1 and tb.in_field(tb.zones[0]["centre"]) and drift[0]["to"] == tb.zones[0]["centre"], "then it drifts one hex (%s)" % str(drift))
	check(not tb.zones.is_empty() and int(tb.zones[0]["rounds"]) == int(g["rounds"]) - 1, "and has a round less")
	began = tb.round_no
	guard = 0
	while not tb.over and tb.round_no < began + int(g["rounds"]) - 1 and guard < 300:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.over or tb.zones.is_empty(), "after %d rounds it closes" % int(g["rounds"]))
	# A unit with nothing better to do beside a vortex walks out of it.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}], [{"unit": "boyz", "count": 80}, {"unit": "gretchin", "count": 30}], master("librarian", 12)))
	clear_obstacles(tb2)
	spend_oath(tb2, "attacker")
	spend_waaagh(tb2, "defender")
	var lib2 := hero(tb2, "attacker")
	var boyz := stack(tb2, "defender", "boyz")
	var grots := stack(tb2, "defender", "gretchin")
	put(tb2, lib2, Vector2i(0, 4))
	put(tb2, stack(tb2, "attacker", "tactical_marines"), Vector2i(0, 0))
	put(tb2, boyz, Vector2i(10, 4))
	put(tb2, grots, Vector2i(11, 4))
	bring_up(tb2, lib2)
	lib2["blasted"] = true
	tb2.act({"type": "cast", "power": "vortex_of_doom", "target": boyz["uid"]})
	if not tb2.over and grots["total_hp"] > 0:
		bring_up(tb2, grots)
		var a := BattleAI.choose(tb2, grots)
		check(tb2.can(a) == "" and (a["type"] != "defend") and (not a.has("to") or tb2.hazard_at(grots, a["to"]) == 0) and (a.has("to") or a.has("from") or a["type"] == "shoot"),
			"the AI's Gretchin do not brace beside the vortex (%s)" % str(a))


func test_melee_charge_and_return_blow() -> void:
	var tb := TacticalBattle.new(battle_of(
		[{"unit": "boyz", "count": 20}, {"unit": "nobz", "count": 6}],
		[{"unit": "terminators", "count": 5}]))
	clear_obstacles(tb)
	var boyz := stack(tb, "attacker", "boyz")
	var nobz := stack(tb, "attacker", "nobz")
	var term := stack(tb, "defender", "terminators")
	put(tb, boyz, Vector2i(2, 4))
	put(tb, nobz, Vector2i(6, 5))
	put(tb, term, Vector2i(7, 4))
	bring_up(tb, boyz)
	var r := tb.reach(boyz)
	var cells := tb.melee_cells(boyz, term, r)
	check(not cells.is_empty(), "the enemy is within a charge")
	for c in cells:
		check(Hex.distance(c, term["cell"]) == 1 and (r.has(c) or c == boyz["cell"]), "a blow is struck from a hex next to the target")
	var from := Vector2i(6, 4)
	check(from in cells, "the hex straight ahead is one of them")
	var steps := tb.path_to(boyz, from, r).size()
	check(steps >= int(tb.rule("charge_min", 3)), "it is a long enough run to count as a charge")
	var fc := tb.forecast(boyz, term, false, from)
	check(is_equal_approx(float(fc["mult"]), 1.0 + tb.rule("charge_pct", 25) / 100.0), "a charge hits harder")
	check(fc["back"] and int(fc["back_min"]) > 0, "melee draws a blow in return")
	var term_hp := int(term["total_hp"])
	var boyz_hp := int(boyz["total_hp"])
	check(tb.act({"type": "attack", "target": term["uid"], "from": from}) == "", "the charge goes in")
	check(boyz["cell"] == from, "the attacker ends next to its target")
	var dealt := term_hp - int(term["total_hp"])
	var taken := boyz_hp - int(boyz["total_hp"])
	check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "damage inside the forecast (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	check(taken >= int(fc["back_min"]) and taken <= int(fc["back_max"]), "return blow inside the forecast (%d in %d-%d)" % [taken, fc["back_min"], fc["back_max"]])
	var ev: Array = tb.take_events()
	var kinds: Array = ev.map(func(e): return e["t"])
	check(kinds.slice(kinds.size() - 3) == ["move", "hit", "back"], "events: the move, the blow, the blow back")
	check(ev[-2].get("charge", false), "the hit is marked as a charge")
	check(term["retaliated"], "the defender has used its return blow")
	# A second attacker in the same round is not struck back.
	bring_up(tb, nobz)
	if not tb.over and int(term["total_hp"]) > 0:
		var fc2 := tb.forecast(nobz, term, false, nobz["cell"])
		check(not fc2["back"] and is_equal_approx(float(fc2["mult"]), 1.0), "one return blow a round; no charge bonus without a run-up")
		var nobz_hp := int(nobz["total_hp"])
		tb.act({"type": "attack", "target": term["uid"], "from": nobz["cell"]})
		check(int(nobz["total_hp"]) == nobz_hp, "the second attacker takes nothing back")
	check(tb.act({"type": "attack", "target": term["uid"], "from": Vector2i(0, 0)}) != "" or tb.over, "a blow cannot be struck from afar")


func test_hero_power() -> void:
	var lib := Balance.typical_hero("librarian", 6)
	var boss := Balance.typical_hero("warboss", 6)
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 5}], [{"unit": "boyz", "count": 40}], lib, boss))
	var psyker := hero(tb, "attacker")
	var warboss := hero(tb, "defender")
	var boyz := stack(tb, "defender", "boyz")
	check(int(psyker["psy"]) > 0, "a librarian is a psyker")
	var abs := tb.abilities(psyker)
	check(abs.size() >= 1 and abs[0]["target"] == "enemy", "who has a power to aim at an enemy")
	check(not tb.abilities(warboss).any(func(ab): return ab["id"] == TacticalBattle.WARP_BLAST), "a warboss is no psyker: no warp blast")
	check(tb.abilities(warboss).all(func(ab): return int(ab["cost"]) > 0), "his orders cost Waaagh! energy")
	check(tb.abilities(boyz).is_empty(), "troops have none")
	bring_up(tb, psyker)
	var power := String(abs[0]["id"])
	var want := tb.power_damage(psyker, power, boyz)
	check(want == int(int(psyker["psy"]) * tb.rule("warp_blast_pct", 100) / 100.0), "the blast deals the hero's psychic damage")
	check(tb.power_damage(psyker, power, warboss) < want, "heroes take less from it")
	var hp := int(boyz["total_hp"])
	var mine := int(psyker["total_hp"])
	check(tb.act({"type": "cast", "power": power, "target": boyz["uid"]}) == "", "the hero casts across the whole field")
	check(hp - int(boyz["total_hp"]) == mini(want, hp), "it lands in full, armour or not")
	check(int(psyker["total_hp"]) == mine and not boyz["retaliated"], "and draws no blow in return")
	var ev: Array = tb.take_events()
	check(ev[-1]["t"] == "psy" and int(ev[-1]["dmg"]) == want, "a psy event")
	# As in the quick battle, the warp blast comes on top of the hero's turn, once a round.
	check(not psyker["acted"] and tb.active()["uid"] == psyker["uid"], "the blast is free: the hero still has its turn")
	check(tb.can({"type": "cast", "power": power, "target": boyz["uid"]}) == "Already unleashed this round.", "but only one blast a round")
	check(tb.abilities(psyker)[0]["why"] != "", "the list says so")
	check(tb.act({"type": "defend"}) == "" and psyker["acted"], "then the hero takes its turn")
	bring_up(tb, psyker)
	check(tb.round_no == 2 and tb.can({"type": "cast", "power": power, "target": boyz["uid"]}) == "", "the next round brings the next blast")
	check(tb.act({"type": "cast", "power": power, "target": boyz["uid"]}) == "" and tb.act({"type": "wait"}) == "", "a hero can blast, then wait")
	bring_up(tb, psyker)
	check(tb.round_no == 2 and psyker["waited"] and tb.can({"type": "cast", "power": power, "target": boyz["uid"]}) != "", "when its turn comes again that round the blast is spent")
	check(tb.act({"type": "defend"}) == "", "and it still has its turn")
	bring_up(tb, boyz)
	check(tb.act({"type": "cast", "power": power, "target": psyker["uid"]}) != "", "troops cannot cast")


## Damage bonuses and wards (sub-factions, relics) count in the forecast and in the warp
## blast exactly as they do in the strike (AutoResolver._roll_damage) and in the quick
## battle's blast (Powers.power_damage), so the screen and the battle AI see true numbers.
func test_bonuses_and_wards() -> void:
	var lib := Balance.typical_hero("librarian", 6)
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 40}], lib, null))
	clear_obstacles(tb)
	var marines := stack(tb, "attacker", "tactical_marines")
	var boyz := stack(tb, "defender", "boyz")
	var psyker := hero(tb, "attacker")
	bring_up(tb, marines)
	var plain := tb.forecast(marines, boyz, true, marines["cell"])
	marines["dmg_pct"] = 20
	var harder := tb.forecast(marines, boyz, true, marines["cell"])
	check(absf(float(harder["max"]) / float(plain["max"]) - 1.2) < 0.03, "a damage bonus shows in the forecast")
	boyz["ward_pct"] = 25
	var warded := tb.forecast(marines, boyz, true, marines["cell"])
	check(absf(float(warded["max"]) / float(harder["max"]) - 0.75) < 0.03, "and so does the target's ward")
	var hp := int(boyz["total_hp"])
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) == "", "the marines shoot")
	var dealt := hp - int(boyz["total_hp"])
	check(dealt >= int(warded["min"]) and dealt <= int(warded["max"]), "the volley lands inside that forecast (%d in %d-%d)" % [dealt, warded["min"], warded["max"]])
	# The warp blast: a ward turns aside its share, as in the quick battle.
	var raw := int(int(psyker["psy"]) * tb.rule("warp_blast_pct", 100) / 100.0)
	var blast := tb.power_damage(psyker, "warp_blast", boyz)
	check(blast == Powers.power_damage(boyz, raw, AutoResolver.PSY_VS_HERO_PCT), "the blast follows the quick battle's rule")
	boyz["ward_pct"] = 0
	check(blast < tb.power_damage(psyker, "warp_blast", boyz), "a ward softens the warp blast")
	boyz["resist_pct"] = 50
	check(tb.power_damage(psyker, "warp_blast", boyz) == int(raw * 50 / 100), "and protection from powers still does")


## The powers of the spell rules (scripts/core/powers.gd) on the battlefield: listed
## with their price, aimed like the free warp blast, paid for in points.
func test_powers_cost_points() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 60}, {"unit": "gretchin", "count": 30}], master("librarian"), Balance.typical_hero("warboss", 6)))
	var psyker := hero(tb, "attacker")
	var marines := stack(tb, "attacker", "tactical_marines")
	var boyz := stack(tb, "defender", "boyz")
	var abs := tb.abilities(psyker)
	check(abs[0]["id"] == TacticalBattle.WARP_BLAST and int(abs[0]["cost"]) == 0, "the free warp blast comes first")
	check(abs.size() == 1 + psyker["powers"].size() and psyker["powers"].size() >= 4, "then every battle power the hero brought (%d)" % psyker["powers"].size())
	for ab in abs.slice(1):
		var nothing: bool = ab["why"] == "Nothing here for it to work on."  # Machine Curse with no vehicle in sight
		check(int(ab["cost"]) > 0 and ab["points"] == "Warp Charge" and (ab["why"] == "" or nothing), "%s has a price in Warp Charge and can be cast" % ab["name"])
		check(ab["target"] in ["enemy", "enemies", "ally", "allies", "self", "area", "line", "chain", "near"] and ab["kind"] in ["blast", "buff", "curse", "heal"], "%s says what it is and whom it is for" % ab["name"])
	check(abs.any(func(ab): return ab["id"] == "machine_curse" and ab["why"] == "Nothing here for it to work on."), "a power with nothing to work on says so")
	bring_up(tb, psyker)
	var pool := int(psyker["pp"])
	var want := tb.power_damage(psyker, "smite", boyz)
	check(want > 0 and tb.power_damage(psyker, "smite", hero(tb, "defender")) < want, "Smite has a forecast, and heroes take less")
	check(tb.power_damage(psyker, "might_of_heroes", boyz) == 0, "a blessing does no damage")
	check(tb.power_targets(psyker, "smite").size() == 3 and tb.power_targets(psyker, "might_of_heroes").has(marines), "the rules say whom a power can be aimed at")
	var hp := int(boyz["total_hp"])
	check(tb.act({"type": "cast", "power": "smite", "target": boyz["uid"]}) == "", "Smite is cast at the chosen enemy")
	check(hp - int(boyz["total_hp"]) == mini(want, hp), "and does what the forecast promised")
	check(int(psyker["pp"]) == pool - Powers.cost("smite"), "the points are spent")
	var ev: Dictionary = tb.take_events()[-1]
	check(ev["t"] == "power" and ev["power"] == "smite" and ev["kind"] == "blast" and int(ev["pp"]) == int(psyker["pp"]), "a power event for the screen and replays")
	check(ev["targets"].size() == 1 and ev["targets"][0]["side"] == "defender" and int(ev["targets"][0]["slot"]) == int(boyz["index"]) and int(ev["targets"][0]["left"]) == int(boyz["count"]), "which names the target and what is left of it")
	check(psyker["acted"] and tb.log_lines[-1].contains("Smite"), "casting is the hero's turn and is written in the log")
	# Orders the rules refuse.
	bring_up(tb, psyker)
	var before := var_to_str([tb.units, tb.events.size()])
	check(tb.can({"type": "cast", "power": "smite", "target": marines["uid"]}) != "", "a blast cannot be aimed at one's own troops")
	check(tb.can({"type": "cast", "power": "might_of_heroes", "target": boyz["uid"]}) != "", "nor a blessing at the enemy")
	check(tb.can({"type": "cast", "power": "might_of_heroes"}) != "", "an aimed power needs a target")
	check(tb.can({"type": "cast", "power": "frazzle", "target": boyz["uid"]}) != "", "a hero cannot cast another discipline's power")
	var left := int(psyker["pp"])
	psyker["pp"] = 0
	check(tb.can({"type": "cast", "power": "smite", "target": boyz["uid"]}) == "Not enough Warp Charge.", "without the points the power is refused, with the reason")
	check(tb.abilities(psyker).slice(1).all(func(ab): return ab["why"] != ""), "and the list says so for every power with a price")
	check(tb.can({"type": "cast", "power": TacticalBattle.WARP_BLAST, "target": boyz["uid"]}) == "", "the warp blast stays free")
	psyker["pp"] = left
	check(var_to_str([tb.units, tb.events.size()]) == before, "asking changes nothing")
	# What is left goes home with the hero.
	tb.auto_finish()
	var r := tb.result()
	check(r["attacker"].has("hero_pp") and int(r["attacker"]["hero_pp"]) == int(psyker["pp"]) and int(r["attacker"]["hero_pp"]) < pool, "the result reports the points the hero has left")
	# Powers switched off on the hero screen are held back from battles fought for the
	# player: the person at the controls still has them, the officers leave them alone.
	var lib := master("librarian")
	var spent := 0
	for held in [false, true]:
		lib["powers_off"] = Powers.usable(lib, "battle") if held else []
		var tb2 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 60}, {"unit": "gretchin", "count": 30}], lib, Balance.typical_hero("warboss", 6)))
		var psyker2 := hero(tb2, "attacker")
		bring_up(tb2, psyker2)
		if held:
			check(tb2.abilities(psyker2).slice(1).all(func(ab): return ab["held"] and (ab["why"] == "" or ab["why"] == "Nothing here for it to work on.")), "held-back powers are still on the player's list")
			check(tb2.can({"type": "cast", "power": "smite", "target": stack(tb2, "defender", "boyz")["uid"]}) == "", "and the player can cast them")
		else:
			check(not tb2.abilities(psyker2).any(func(ab): return ab["held"]), "nothing is held back unless the player says so")
		tb2.auto_finish()
		var casts := 0
		for e in tb2.events:
			if e["t"] == "power" and e["side"] == "attacker":
				casts += 1
		if held:
			check(casts == 0 and int(psyker2["pp"]) == int(psyker2["pp_max"]), "the officers never cast what is held back")
		else:
			spent = casts
	check(spent > 0, "left to themselves they do cast (%d powers)" % spent)


## Blessings and curses change what the forecast shows and what the dice do, and a
## blessing of speed lets troops move further at once.
func test_blessings_and_curses() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 60}], master("librarian")))
	clear_obstacles(tb)
	var psyker := hero(tb, "attacker")
	var marines := stack(tb, "attacker", "tactical_marines")
	var boyz := stack(tb, "defender", "boyz")
	var fx: Dictionary = GameData.powers["might_of_heroes"]["effect"]
	var dealt := float(tb._span(marines, boyz, 1.0)["max"])
	var taken := float(tb._span(boyz, marines, 1.0)["max"])
	bring_up(tb, psyker)
	check(tb.act({"type": "cast", "power": "might_of_heroes", "target": marines["uid"]}) == "", "Might of Heroes is cast on one's own unit")
	check(marines["effects"].has("might_of_heroes") and not psyker["effects"].has("might_of_heroes"), "and blesses that unit alone")
	check(absf(float(tb._span(marines, boyz, 1.0)["max"]) / dealt - (100 + int(fx["damage_pct"])) / 100.0) < 0.03, "the forecast shows the blessed unit hitting harder")
	check(absf(float(tb._span(boyz, marines, 1.0)["max"]) / taken - (100 - int(fx["ward_pct"])) / 100.0) < 0.03, "and taking less")
	# The dice agree with the forecast.
	bring_up(tb, marines)
	var fc := tb.forecast(marines, boyz, true, marines["cell"])
	var hp := int(boyz["total_hp"])
	check(tb.act({"type": "shoot", "target": boyz["uid"]}) == "", "the blessed unit shoots")
	check(hp - int(boyz["total_hp"]) >= int(fc["min"]) and hp - int(boyz["total_hp"]) <= int(fc["max"]), "inside the forecast (%d in %d-%d)" % [hp - int(boyz["total_hp"]), int(fc["min"]), int(fc["max"])])
	# A power never stacks on a unit that already has it.
	bring_up(tb, psyker)
	check(tb.can({"type": "cast", "power": "might_of_heroes", "target": marines["uid"]}) != "", "the same blessing is refused on the same unit")
	check(tb.can({"type": "cast", "power": "might_of_heroes", "target": psyker["uid"]}) == "", "but can go to another")
	# Speed: further at once, earlier from the next round.
	var move := int(marines["move"])
	var reach := tb.reach(marines).size()
	var gain := int(GameData.powers["veil_of_time"]["effect"]["speed"])
	check(tb.act({"type": "cast", "power": "veil_of_time"}) == "", "a power for the whole army needs no target")
	check(int(marines["move"]) == move + gain and int(psyker["move"]) == int(psyker["speed"]), "Veil of Time: every unit moves %d further" % gain)
	check(tb.reach(marines).size() > reach, "and reaches more hexes at once")
	check(int(boyz["move"]) == int(boyz["speed"]), "the enemy is as fast as before")
	var ev: Dictionary = tb.take_events()[-1]
	check(ev["t"] == "power" and ev["kind"] == "buff" and ev["targets"].size() == 2, "the event lists everyone blessed")
	bring_up(tb, psyker)
	check(tb.can({"type": "cast", "power": "veil_of_time"}) == "Nothing here for it to work on.", "cast twice it would do nothing, and the rules say so")
	# A curse on the enemy.
	var smite := tb.power_damage(psyker, "smite", boyz)
	dealt = float(tb._span(marines, boyz, 1.0)["max"])
	check(tb.act({"type": "cast", "power": "null_zone"}) == "", "Null Zone curses the whole enemy army")
	check(boyz["effects"].has("null_zone") and float(tb._span(marines, boyz, 1.0)["max"]) > dealt and tb.power_damage(psyker, "smite", boyz) > smite, "who now take more from weapons and from powers")


## A power that raises the fallen puts the stack back on the field: where it fell, or
## on the nearest free hex if somebody stands there now.
func test_the_fallen_are_raised() -> void:
	var b := battle_of([{"unit": "battle_sisters", "count": 20}, {"unit": "seraphim", "count": 6}], [{"unit": "boyz", "count": 60}], master("canoness"))
	var tb := TacticalBattle.new(b)
	clear_obstacles(tb)
	var canoness := hero(tb, "attacker")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var seraphim := stack(tb, "attacker", "seraphim")
	var boyz := stack(tb, "defender", "boyz")
	check(canoness["powers"].has("spirit_of_the_martyr"), "a Canoness who has mastered her faith knows Spirit of the Martyr")
	# The sisters fall, and the boyz take the hex they held.
	var grave: Vector2i = sisters["cell"]
	sisters["total_hp"] = 0
	sisters["count"] = 0
	tb._bury(sisters)
	put(tb, boyz, grave)
	seraphim["total_hp"] = int(seraphim["total_hp"]) - 2 * int(seraphim["hp_each"])
	seraphim["count"] = 4
	bring_up(tb, canoness)
	var hit := tb.power_targets(canoness, "spirit_of_the_martyr")
	check(hit.has(sisters) and hit.has(seraphim) and not hit.has(canoness), "the fallen and the wounded are its targets")
	check(tb.power_healing(canoness, "spirit_of_the_martyr") > 0, "the forecast says how much health it restores")
	check(tb.act({"type": "cast", "power": "spirit_of_the_martyr"}) == "", "Spirit of the Martyr is cast")
	check(int(sisters["total_hp"]) > 0 and int(sisters["count"]) > 0 and int(sisters["count"]) <= 20, "the fallen stand again (%d of 20)" % int(sisters["count"]))
	check(int(seraphim["count"]) > 4, "the wounded are restored")
	check(sisters["cell"] != grave and Hex.distance(sisters["cell"], grave) == 1, "beside the hex where they fell, which the enemy holds")
	check(tb.unit_at(sisters["cell"]).get("uid", -1) == sisters["uid"] and tb.unit_at(grave).get("uid", -1) == boyz["uid"], "everybody on a hex of their own")
	var ev: Dictionary = tb.take_events()[-1]
	var entry := {}
	for t in ev["targets"]:
		if t["side"] == "attacker" and int(t["slot"]) == int(sisters["index"]):
			entry = t
	check(ev["kind"] == "heal" and int(entry.get("raised", 0)) == int(sisters["count"]) and entry.get("cell") == sisters["cell"], "the event says how many rose and where they stand")
	check(sisters["acted"], "they gather themselves for the rest of this round")
	bring_up(tb, sisters)
	check(not tb.over and tb.active()["uid"] == sisters["uid"] and tb.round_no == 2, "and take their turn in the next")
	bring_up(tb, canoness)
	check(tb.can({"type": "cast", "power": "spirit_of_the_martyr"}) == "Already used in this battle.", "once per battle means once")
	# Raised where they fell when the hex is still free.
	var tb2 := TacticalBattle.new(b)
	var sisters2 := stack(tb2, "attacker", "battle_sisters")
	var grave2: Vector2i = sisters2["cell"]
	sisters2["total_hp"] = 0
	sisters2["count"] = 0
	tb2._bury(sisters2)
	bring_up(tb2, hero(tb2, "attacker"))
	tb2.act({"type": "cast", "power": "spirit_of_the_martyr"})
	check(int(sisters2["count"]) > 0 and sisters2["cell"] == grave2 and tb2.unit_at(grave2).get("uid", -1) == sisters2["uid"], "on a free hex they rise where they fell")
	tb2.auto_finish()
	_check_result(b, tb2.result(), "a battle with the fallen raised")


func test_a_power_can_kick_back_or_end_the_battle() -> void:
	# A Weirdboy's head sometimes takes the strain. It never kills him.
	var kicked := false
	for seed in range(1, 80):
		var tb := TacticalBattle.new(battle_of([{"unit": "boyz", "count": 20}], [{"unit": "tactical_marines", "count": 10}], master("weirdboy"), null, seed))
		var weirdboy := hero(tb, "attacker")
		bring_up(tb, weirdboy)
		var hp := int(weirdboy["total_hp"])
		tb.act({"type": "cast", "power": "frazzle", "target": stack(tb, "defender", "tactical_marines")["uid"]})
		var ev: Dictionary = tb.take_events()[-1]
		if ev.has("backfire"):
			kicked = true
			check(int(ev["backfire"]) > 0 and hp - int(weirdboy["total_hp"]) == int(ev["backfire"]) and int(ev["caster_hp"]) == int(weirdboy["total_hp"]), "the kick is in the event and in the Weirdboy's health")
			check(int(weirdboy["total_hp"]) > 0, "he lives")
			break
	check(kicked, "the Waaagh! kicks back now and then")
	# A power that fells the last enemy ends the battle like any other blow.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 5}], [{"unit": "gretchin", "count": 1}], master("librarian")))
	var psyker := hero(tb2, "attacker")
	bring_up(tb2, psyker)
	check(tb2.act({"type": "cast", "power": "smite", "target": stack(tb2, "defender", "gretchin")["uid"]}) == "", "Smite on the last gretchin")
	check(tb2.over and tb2.winner == "attacker", "ends the battle")
	var evs: Array = tb2.take_events()
	check(evs[-1]["t"] == "end" and evs[-2]["t"] == "power" and evs[-2].get("last", false), "and the event is marked as the last blow")
	check(tb2.can({"type": "cast", "power": "smite", "target": 0}) != "", "nothing is cast after the end")


func test_illegal_orders_change_nothing() -> void:
	var tb := TacticalBattle.new(skirmish(1, 5))
	var u := tb.active()
	var before := var_to_str([tb.units, tb.round_no, tb.events.size()])
	for a in [
		{"type": "move", "to": Vector2i(-3, 2)},
		{"type": "move", "to": u["cell"]},
		{"type": "move", "to": tb.living(TacticalBattle.other(String(u["side"])))[0]["cell"]},
		{"type": "attack", "target": u["uid"], "from": u["cell"]},
		{"type": "attack", "target": 999},
		{"type": "shoot", "target": -1},
		{"type": "cast", "power": "no_such_power", "target": 0},
		{"type": "dance"},
		{},
	]:
		check(tb.act(a) != "", "refused: %s" % str(a))
	check(var_to_str([tb.units, tb.round_no, tb.events.size()]) == before, "a refused order changes nothing")
	check(tb.active()["uid"] == u["uid"], "and the same unit still waits for its order")


func _check_result(b: Dictionary, r: Dictionary, what: String) -> void:
	check(r["winner"] in ["attacker", "defender"], "%s: somebody wins" % what)
	check(r.get("tactical", false), "%s: marked as a played battle" % what)
	check(int(r["rounds"]) >= 1 and not r["log"].is_empty(), "%s: rounds and a log" % what)
	for side in ["attacker", "defender"]:
		var sr: Dictionary = r[side]
		check(sr["stacks"].size() == b[side]["stacks"].size(), "%s: %s keeps the number of stacks" % [what, side])
		for i in sr["stacks"].size():
			var st: Dictionary = sr["stacks"][i]
			check(st["unit"] == b[side]["stacks"][i]["unit"], "%s: %s stacks stay in order" % [what, side])
			check(int(st["count"]) >= 0 and int(st["count"]) <= int(b[side]["stacks"][i]["count"]), "%s: nobody ends with more than they brought" % what)
		check(sr.has("hero_alive") and sr.has("kills_xp"), "%s: %s has hero_alive and kills_xp" % [what, side])
		if b[side]["hero"] == null:
			check(not sr["hero_alive"], "%s: no hero, so none alive" % what)
	var loser: String = "defender" if r["winner"] == "attacker" else "attacker"
	var left := 0
	for st in r[loser]["stacks"]:
		left += int(st["count"])
	check(left == 0 and not r[loser]["hero_alive"], "%s: the loser is wiped out" % what)
	var won := 0
	for st in r[r["winner"]]["stacks"]:
		won += int(st["count"])
	check(won > 0 or r[r["winner"]]["hero_alive"], "%s: the winner has somebody left" % what)
	check(r["events"][0]["t"] == "deploy" and r["events"][-1]["t"] == "end" and r["events"][-1]["winner"] == r["winner"], "%s: events run from deploy to end" % what)


func test_result_fits_the_contract() -> void:
	for stage in 3:
		for seed in [1, 2, 3, 4]:
			var pair: Array = [["canoness", "chaos_lord"], ["weirdboy", "captain"], ["hospitaller", "sorcerer"], ["librarian", "warboss"]][seed - 1]
			var b := skirmish(stage, seed, pair[0], pair[1])
			var r := TacticalResolver.new().resolve_now(b)
			_check_result(b, r, "%s vs %s, stage %d" % [pair[0], pair[1], stage])
			# The battle AI brings its troops to the fight. One end it cannot yet force: two heroes
			# left alone, one healing as fast as the other harms (a Hospitaller's Acts of Faith
			# against a psyker's warp blast), fight on to the round limit.
			check(int(r["rounds"]) < int(TacticalBattle.cfg()["rules"]["max_rounds"]) or _ends_as_a_duel(b), "the battle AI finishes the fight (%d rounds)" % int(r["rounds"]))
	# The resolver is a BattleResolver like the quick one: start() answers by signal.
	var res := TacticalResolver.new()
	var got: Array = []
	res.finished.connect(func(_b, r): got.append(r))
	res.start(skirmish(0, 9))
	check(got.size() == 1 and got[0].get("tactical", false), "TacticalResolver works behind the BattleResolver seam")


## Does the battle, fought by the battle AI on both sides, come down to the two heroes alone
## before the round limit ends it?
func _ends_as_a_duel(b: Dictionary) -> bool:
	var tb := TacticalBattle.new(b.duplicate(true))
	var limit := int(TacticalBattle.cfg()["rules"]["max_rounds"])
	var guard := 0
	while not tb.over and tb.round_no < limit and guard < 5000:
		guard += 1
		if tb.act(BattleAI.choose(tb, tb.active())) != "":
			return false
	if tb.over:
		return false
	for side in ["attacker", "defender"]:
		var left: Array = tb.living(side)
		if left.size() != 1 or not left[0]["is_hero"]:
			return false
	return true


## Plays the events back the way the battle screen does and compares the counts it
## ends with to the result: a replay must show the true outcome.
func test_events_replay_to_the_result() -> void:
	var powers := 0
	for seed in [3, 8, 21, 5, 14]:
		# The last two are late-game fights, where the fallen are raised.
		var b := skirmish(seed % 3, seed, "hospitaller", "weirdboy") if seed != 5 and seed != 14 else skirmish(2, seed, "canoness", "warboss")
		var r := TacticalResolver.new().resolve_now(b)
		var count := {}
		var cell := {}
		for e in r["events"]:
			match String(e["t"]):
				"deploy":
					for d in e["units"]:
						var key := "%s:%d" % [d["side"], int(d["slot"])]
						cell[key] = d["cell"]
						count[key] = 1 if int(d["slot"]) < 0 else int(b[d["side"]]["stacks"][int(d["slot"])]["count"])
				"move":
					var key := "%s:%d" % [e["side"], int(e["slot"])]
					check(cell[key] == e["from"], "a move starts where the unit stood")
					cell[key] = e["path"][-1]
				"hit", "back", "psy":
					count["%s:%d" % [e["to_side"], int(e["to"])]] = int(e["left"])
					check(int(e["dmg"]) > 0, "every blow does damage")
				"heal":
					for slot in e["left"]:
						count["%s:%d" % [e["side"], int(slot)]] = int(e["left"][slot])
				"rout":
					for slot in e["slots"]:
						count["%s:%d" % [e["side"], int(slot)]] = 0
				"tick":
					for t in e["targets"]:
						count["%s:%d" % [t["side"], int(t["slot"])]] = int(t["left"])
				"power":
					powers += 1
					for t in e["targets"]:
						var key := "%s:%d" % [t["side"], int(t["slot"])]
						count[key] = int(t["left"])
						if int(t.get("raised", 0)) > 0:
							check(t.has("cell"), "a raised stack's event says where it stands")
							cell[key] = t.get("cell", cell[key])
		for side in ["attacker", "defender"]:
			for i in r[side]["stacks"].size():
				check(count["%s:%d" % [side, i]] == int(r[side]["stacks"][i]["count"]), "seed %d: the replay ends at the result's count for %s stack %d" % [seed, side, i])
			check((count["%s:-1" % side] > 0) == bool(r[side]["hero_alive"]), "seed %d: and at the hero's fate" % seed)
		var seen := {}
		for key in cell:
			if count[key] > 0:
				check(not seen.has(cell[key]), "seed %d: survivors stand on different hexes" % seed)
				seen[cell[key]] = true
	check(powers > 0, "the replays include hero powers (%d)" % powers)


## At the round limit the side with less health left is wiped out. The events must say
## so, or a replay would leave the beaten army standing under a DEFEAT banner.
func test_round_limit_routs_the_weaker_side() -> void:
	var b := battle_of([{"unit": "terminators", "count": 5}, {"unit": "scouts", "count": 10}], [{"unit": "boyz", "count": 10}], Balance.typical_hero("captain", 2))
	var tb := TacticalBattle.new(b)
	tb._rules = tb._rules.duplicate()
	tb._rules["max_rounds"] = 2
	# One shot so the two sides are not level, then everybody holds until the limit.
	var scouts := stack(tb, "attacker", "scouts")
	var boyz := stack(tb, "defender", "boyz")
	bring_up(tb, scouts)
	tb.act({"type": "shoot", "target": boyz["uid"]})
	check(int(boyz["total_hp"]) > 0 and int(boyz["total_hp"]) < int(boyz["start_hp"]), "the defenders are hurt but stand")
	var guard := 0
	while not tb.over and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	check(tb.over and tb.round_no == 2, "the battle stops at the round limit")
	var r := tb.result()
	check(r["winner"] == "attacker", "the side with more health left holds the field")
	_check_result(b, r, "round limit")
	var routs: Array = r["events"].filter(func(e): return e["t"] == "rout")
	check(routs.size() == 1 and routs[0]["side"] == "defender" and routs[0]["slots"] == [0], "a rout event names the stacks that quit the field")
	check(r["events"][-1]["t"] == "end" and r["events"][-2]["t"] == "rout", "the rout comes just before the end")
	check(r["log"].any(func(l): return "routed" in l), "and the log says so")
	# Replayed from its events, the beaten side ends at zero.
	var left := int(b["defender"]["stacks"][0]["count"])
	for e in r["events"]:
		if e["t"] in ["hit", "back", "psy"] and e["to_side"] == "defender" and int(e["to"]) == 0:
			left = int(e["left"])
		elif e["t"] == "rout" and e["side"] == "defender" and 0 in e["slots"]:
			left = 0
	check(left == int(r["defender"]["stacks"][0]["count"]) and left == 0, "the replay ends with the routed stack gone")


## The last blow and the blow struck back can empty the field together. The attacker then
## has the field, exactly as a quick battle rules it, so the lair it came for is purged.
func test_both_sides_falling_together() -> void:
	# A stack destroyed by the blow strikes nothing back (decision 0052).
	var tb0 := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 1}], [{"unit": "gretchin", "count": 1}], null, null, 3, "lair"))
	clear_obstacles(tb0)
	var a0 := stack(tb0, "attacker", "gretchin")
	var d0 := stack(tb0, "defender", "gretchin")
	put(tb0, a0, Vector2i(5, 4))
	put(tb0, d0, Vector2i(6, 4))
	a0["damage"] = [50, 50]
	d0["damage"] = [50, 50]
	bring_up(tb0, a0)
	var fc0 := tb0.forecast(a0, d0, false, a0["cell"])
	check(not fc0["back"] and int(fc0["back_max"]) == 0, "the forecast knows a stack the blow destroys strikes nothing back")
	d0["first_strike"] = 1
	var fc1 := tb0.forecast(a0, d0, false, a0["cell"])
	check(fc1["back"] and int(fc1["back_min"]) > 0, "but a first strike lands before the blow, and the forecast warns of it")
	d0.erase("first_strike")
	check(tb0.act({"type": "attack", "target": d0["uid"], "from": a0["cell"]}) == "", "the blow is struck")
	check(tb0.over and int(a0["total_hp"]) > 0 and int(d0["total_hp"]) <= 0, "the gretchin destroyed by the blow strike nothing back")
	check(tb0.take_events().filter(func(e): return e["t"] == "back").is_empty(), "and no blow back is shown")
	# A Sister's stack strikes a martyr's last blow as it falls: both sides fall together.
	var tb := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 1}], [{"unit": "novitiates", "count": 1}], null, null, 3, "lair"))
	clear_obstacles(tb)
	var a := stack(tb, "attacker", "gretchin")
	var d := stack(tb, "defender", "novitiates")
	put(tb, a, Vector2i(5, 4))
	put(tb, d, Vector2i(6, 4))
	# One blow each way is enough to kill, whatever the dice say.
	a["damage"] = [50, 50]
	d["damage"] = [50, 50]
	bring_up(tb, a)
	var fc := tb.forecast(a, d, false, a["cell"])
	check(fc["back"] and fc.get("martyr", false) and int(fc["back_min"]) > 0, "the forecast warns of the martyr's last blow")
	check(tb.act({"type": "attack", "target": d["uid"], "from": a["cell"]}) == "", "the blow is struck")
	check(tb.over and int(a["total_hp"]) <= 0 and int(d["total_hp"]) <= 0, "both units fall to the blow and the martyr's last blow")
	var marked := tb.events.filter(func(e): return e.get("martyr", false))
	check(marked.size() == 2 and marked[0]["t"] == "hit" and marked[1]["t"] == "back", "the blow and the last blow are marked for the screen")
	check(tb.winner == "attacker", "the attacker has the field when nobody is left (%s)" % tb.winner)
	var r := tb.result()
	check(r["events"][-1] == {"t": "end", "winner": "attacker"}, "and the events end the same way")
	# On the map the lair is purged, and nothing is left to walk into an empty fight.
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "orks"}], 5)
	var h: Dictionary = gs.heroes_of(0)[0]
	var lair = null
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair":
			lair = o
			break
	var b := gs._lair_battle(h, lair)
	var res := {"winner": "attacker", "rounds": 1, "log": [],
		"attacker": {"stacks": b["attacker"]["stacks"].map(func(st): return {"unit": st["unit"], "count": 0}), "hero_alive": false, "kills_xp": 0},
		"defender": {"stacks": b["defender"]["stacks"].map(func(st): return {"unit": st["unit"], "count": 0}), "hero_alive": false, "kills_xp": 0}}
	gs.finish_battle(b, res)
	check(lair["cleared"] and not h["alive"], "a lair whose guards and attackers all fell is purged")
	check(gs.battle_preview(gs.heroes_of(1)[0], lair["pos"]).is_empty(), "and the next hero meets no battle there")


func test_same_seed_same_battle() -> void:
	var a := TacticalResolver.new().resolve_now(skirmish(1, 42))
	var b := TacticalResolver.new().resolve_now(skirmish(1, 42))
	check(var_to_str(a) == var_to_str(b), "the same battle with the same seed plays out the same")
	var c := TacticalResolver.new().resolve_now(skirmish(1, 43))
	check(var_to_str(a["events"]) != var_to_str(c["events"]), "another seed, another battle")
	# The battle does not change the armies it was given.
	var battle := skirmish(1, 42)
	var before := var_to_str(battle)
	TacticalResolver.new().resolve_now(battle)
	check(var_to_str(battle["attacker"]["stacks"]) == var_to_str(str_to_var(before)["attacker"]["stacks"]), "the battle leaves its input armies alone")


func test_siege_wall() -> void:
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "chaos"}], 77)
	var h: Dictionary = gs.heroes_of(0)[0]
	h["army"] = [{"unit": "tactical_marines", "count": 12}, {"unit": "assault_intercessors", "count": 10}, {"unit": "scouts", "count": 20}]
	var town: Dictionary = gs.towns_of(1)[0]
	town["garrison"] = [{"unit": "cultists", "count": 40}, {"unit": "chaos_marines", "count": 8}, {"unit": "raptors", "count": 12}]
	var b := gs._siege_battle(h, town)
	var tb := TacticalBattle.new(b)
	var wall_col := tb.cols - 1 - int(tb.rule("siege_wall_col_from_right", 3))
	var walls: Array = []
	for c in tb.obstacles:
		if tb.obstacles[c] == "wall":
			walls.append(c)
			check(c.x == wall_col, "the wall stands in front of the defenders")
	check(walls.size() == TacticalBattle.cfg()["siege_wall_rows"].size(), "the wall has its sections")
	check(walls.size() < tb.rows, "and breaches to storm through")
	for u in tb.living("defender"):
		check(u["cell"].x > wall_col, "the garrison starts behind the wall")
	# The breaches let troops on foot through.
	var from: Vector2i = tb.living("attacker")[0]["cell"]
	var steps := tb.flood(from)
	var through := false
	for c in steps:
		if c.x > wall_col:
			through = true
	check(through, "the attackers can reach the far side on foot")
	tb.auto_finish()
	_check_result(b, tb.result(), "siege")


func test_lair_without_a_hero() -> void:
	var b := battle_of([{"unit": "terminators", "count": 4}, {"unit": "tactical_marines", "count": 10}], [{"unit": "genestealers", "count": 12}, {"unit": "necron_warriors", "count": 8}], Balance.typical_hero("captain", 3), null, 5, "lair")
	b["defender"]["player"] = -1
	var tb := TacticalBattle.new(b)
	check(hero(tb, "defender").is_empty(), "guards have no hero")
	check(tb.units.size() == 5, "four stacks and the attacking hero")
	tb.auto_finish()
	var r := tb.result()
	_check_result(b, r, "lair")
	# Stacks alone, no heroes at all.
	var b2 := battle_of([{"unit": "boyz", "count": 20}], [{"unit": "battle_sisters", "count": 20}])
	var r2 := TacticalResolver.new().resolve_now(b2)
	_check_result(b2, r2, "no heroes")


## The battle AI may only give orders the rules accept, for every unit, all battle long.
func test_ai_gives_legal_orders_and_finishes() -> void:
	var classes: Array = []
	for f in GameData.faction_ids():
		classes.append_array(GameData.factions[f]["hero_classes"])
	var stalemates := 0
	var battles := 0
	var kinds := {}
	var paid := {}
	for i in classes.size():
		var a: String = classes[i]
		var b: String = classes[(i + 3) % classes.size()]
		if GameData.hero_classes[a]["faction"] == GameData.hero_classes[b]["faction"]:
			b = classes[(i + 4) % classes.size()]
		var battle := skirmish(i % 3, 100 + i, a, b)
		var tb := TacticalBattle.new(battle)
		var guard := 0
		var legal := true
		while not tb.over and guard < 5000:
			guard += 1
			var u := tb.active()
			var act := BattleAI.choose(tb, u)
			kinds[String(act["type"])] = true
			if act["type"] == "cast" and act["power"] != TacticalBattle.WARP_BLAST:
				paid[String(u["discipline"])] = true
			var why := tb.can(act)
			if why != "":
				legal = false
				check(false, "%s vs %s: the AI ordered %s for %s: %s" % [a, b, str(act), u["name"], why])
				break
			tb.act(act)
		check(legal and tb.over, "%s vs %s: fought to the end with legal orders" % [a, b])
		battles += 1
		if tb.round_no >= int(tb.rule("max_rounds", 40)):
			stalemates += 1
	check(stalemates == 0, "no battle drags to the round limit (%d of %d did)" % [stalemates, battles])
	for k in ["move", "attack", "shoot", "cast", "defend"]:
		check(kinds.has(k), "the AI uses the '%s' order" % k)
	check(paid.size() >= 5, "heroes of most disciplines spend points on their powers (%s)" % ", ".join(paid.keys()))
	check(BattleAI.choose(TacticalBattle.new(skirmish(0, 1)), {})["type"] == "defend", "with nobody to command it does nothing rash")


## The spell rules weigh a power against the hero's own blow. A hero with no good blow
## to give this turn (nobody within reach, or kept out of harm) has nothing to weigh it
## against, and casts any power that is worth its points.
func test_ai_casts_when_the_hero_has_no_blow_to_give() -> void:
	var classes: Array = []
	for f in GameData.faction_ids():
		classes.append_array(GameData.factions[f]["hero_classes"])
	var casts := 0
	var only_idle := 0
	for i in classes.size():
		var a: String = classes[i]
		var b: String = classes[(i + 3) % classes.size()]
		if GameData.hero_classes[a]["faction"] == GameData.hero_classes[b]["faction"]:
			b = classes[(i + 4) % classes.size()]
		var tb := TacticalBattle.new(skirmish(1, 300 + i, a, b))
		var lord := hero(tb, "attacker")
		bring_up(tb, lord)
		spend_oath(tb, "attacker")   # the Space Marines' orders after the round's oath (decision 0071)
		if int(lord.get("psy", 0)) > 0:
			tb.act(BattleAI.choose(tb, lord))  # the free warp blast comes first
		var with_blow := BattleAI._paid_power(tb, lord, true)
		var without := BattleAI._paid_power(tb, lord, false)
		check(with_blow.is_empty() or not without.is_empty(), "%s: a power worth more than a blow is worth casting without one" % a)
		if without.is_empty():
			continue
		casts += 1
		if with_blow.is_empty():
			only_idle += 1
		var reach := tb.reach(lord)
		var in_reach := tb.living("defender").any(func(f): return not tb.melee_cells(lord, f, reach).is_empty())
		if not in_reach and not tb.over:
			var order := BattleAI.choose(tb, lord)
			# A power that works the ground is weighed by the battle AI itself (decision 0082).
			check(order["type"] == "cast" and (order["power"] == without["power"] or Powers.field_only(String(order["power"]))), "%s has nobody to strike and casts %s: %s" % [a, without["power"], str(order)])
	check(casts >= 4, "at the opening most heroes have a power worth its points (%d of %d)" % [casts, classes.size()])
	check(only_idle >= 1, "and some cast it only because they have no blow to give (%d)" % only_idle)


## A fallen hero's survivors scatter even if they win, so the AI does not stake a hero
## whose troops can win without it: no blow whose return costs a fifth of its health, no
## step to where the enemy can take half of it in a round. A hero whose troops cannot
## win alone is needed in the fight, and fights.
func test_ai_keeps_a_hero_with_troops_out_of_harm() -> void:
	var orders := {}
	for marines_n in [30, 2]:
		var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": marines_n}], [{"unit": "boyz", "count": 4}], Balance.typical_hero("captain", 1)))
		clear_obstacles(tb)
		var lord := hero(tb, "attacker")
		var marines := stack(tb, "attacker", "tactical_marines")
		var boyz := stack(tb, "defender", "boyz")
		put(tb, lord, Vector2i(4, 4))
		put(tb, marines, Vector2i(1, 1))
		put(tb, boyz, Vector2i(7, 4))
		bring_up(tb, lord)
		spend_oath(tb, "attacker")   # his order after the round's oath (decision 0071)
		var hp := float(lord["total_hp"])
		var reach := tb.reach(lord)
		check(not tb.melee_cells(lord, boyz, reach).is_empty(), "the boyz are within the Captain's reach")
		var blow := tb.forecast(lord, boyz, false, tb.melee_cells(lord, boyz, reach)[0])
		var back := (float(blow["back_min"]) + float(blow["back_max"])) / 2.0
		check(back > BattleAI.HERO_BLOW * hp, "and their return blow would cost him over a fifth of his health (%d of %d)" % [int(back), int(hp)])
		check(BattleAI._troops_suffice(tb, lord, [boyz]) == (marines_n == 30), "%d marines %s win without him" % [marines_n, "can" if marines_n == 30 else "cannot"])
		var order := BattleAI.choose(tb, lord)
		orders[marines_n] = order["type"]
		if marines_n == 30 and order["type"] == "move":
			var here := BattleAI._exposure(tb, lord, lord["cell"], [boyz])
			var there := BattleAI._exposure(tb, lord, order["to"], [boyz])
			check(there <= maxf(here, BattleAI.HERO_SAFE * hp), "and if he moves, not to where they can take half his life")
		if marines_n == 2:
			# With nobody left to lead he fights on.
			marines["total_hp"] = 0
			marines["count"] = 0
			tb._bury(marines)
			check(BattleAI.choose(tb, lord)["type"] in ["attack", "move"], "alone, he fights")
	check(orders[30] != "attack", "with thirty marines to do the work the AI does not send him in: %s" % orders[30])
	check(orders[2] == "attack", "with two marines he is needed, and strikes: %s" % orders[2])
	# A hero the enemy cannot hurt much still leads from the front.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 8}], [{"unit": "gretchin", "count": 6}], Balance.typical_hero("captain", 8)))
	clear_obstacles(tb2)
	var veteran := hero(tb2, "attacker")
	var grots := stack(tb2, "defender", "gretchin")
	put(tb2, veteran, Vector2i(4, 4))
	put(tb2, grots, Vector2i(7, 4))
	bring_up(tb2, veteran)
	check(BattleAI.choose(tb2, veteran)["type"] == "attack", "a veteran Captain charges six gretchin")
	# Whole battles: the hero of the winning side seldom falls. Thirteen Boyz, not the
	# fourteen of before decision 0070: fourteen stood at the edge of what a level 1
	# Captain's health bears (he fell in 1 battle of 20), and since they call the Waaagh!
	# they fell him in 2 of 20; the decision says so.
	var fell := 0
	var won := 0
	for seed in range(1, 21):
		var b := battle_of([{"unit": "scouts", "count": 22}, {"unit": "tactical_marines", "count": 8}], [{"unit": "boyz", "count": 13}, {"unit": "gretchin", "count": 30}], Balance.typical_hero("captain", 1), null, seed, "lair")
		var r := TacticalResolver.new().resolve_now(b)
		if r["winner"] == "attacker":
			won += 1
			if not r["attacker"]["hero_alive"]:
				fell += 1
	check(won >= 18 and fell <= 1, "a level 1 Captain lives through the fights his army wins (%d won, fell in %d)" % [won, fell])


## Holding the line is for a side whose guns are doing their work. When every shot it
## has would lose more to the return fire than it does, holding would mean standing
## still under the enemy's fire until the round limit.
func test_ai_does_not_hold_still_under_fire() -> void:
	var b := battle_of([{"unit": "gretchin", "count": 80}, {"unit": "boyz", "count": 10}], [{"unit": "scouts", "count": 30}], Balance.typical_hero("warboss", 1), null, 3, "lair")
	var tb := TacticalBattle.new(b)
	var boyz := stack(tb, "attacker", "boyz")
	check(not BattleAI._guns_tell(tb, "attacker", tb.living("defender")), "eighty gretchin have no shot worth taking at thirty scouts")
	check(not BattleAI._holds(tb, boyz), "so their side does not hold its line, though it has more guns")
	bring_up(tb, boyz)
	var order := BattleAI.choose(tb, boyz)
	if order["type"] == "waaagh":
		# They may raise the Waaagh! first (decision 0070): the stack keeps its turn.
		tb.act(order)
		order = BattleAI.choose(tb, boyz)
	check(order["type"] in ["move", "attack"], "its boyz go for the enemy's guns")
	# Troops who must come to it can be shot without return fire: there it holds.
	var tb2 := TacticalBattle.new(battle_of([{"unit": "gretchin", "count": 80}, {"unit": "boyz", "count": 10}], [{"unit": "scouts", "count": 10}, {"unit": "plague_zombies", "count": 20}], null, null, 3, "lair"))
	check(BattleAI._holds(tb2, stack(tb2, "attacker", "boyz")), "it still holds while the enemy has troops who must come to it")
	# A side that truly out-shoots an enemy of shooters holds as well.
	var tb3 := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 20}, {"unit": "assault_intercessors", "count": 5}], [{"unit": "cultists", "count": 20}], null, null, 3, "lair"))
	check(BattleAI._holds(tb3, stack(tb3, "attacker", "assault_intercessors")), "twenty marines hold their line against twenty cultists")
	var longest := 0
	for seed in range(1, 13):
		b["seed"] = seed
		var r := TacticalResolver.new().resolve_now(b.duplicate(true))
		longest = maxi(longest, int(r["rounds"]))
	check(longest < 20, "such a battle is fought out, not sat out (longest %d rounds)" % longest)


func test_played_result_applies_to_the_map() -> void:
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "orks"}], 5)
	var h: Dictionary = gs.heroes_of(0)[0]
	var foe: Dictionary = gs.heroes_of(1)[0]
	h["army"] = [{"unit": "terminators", "count": 10}, {"unit": "tactical_marines", "count": 10}]
	foe["army"] = [{"unit": "gretchin", "count": 5}]
	var b := gs._field_battle(h, foe)
	var r := TacticalResolver.new().resolve_now(b)
	_check_result(b, r, "map battle")
	check(r["winner"] == "attacker", "ten terminators beat five gretchin")
	var events := gs.finish_battle(b, r)
	check(not foe["alive"] and h["alive"], "the played result is applied: the loser's hero falls")
	check(events.any(func(e): return e["type"] == "battle_report" and e["result"].get("tactical", false)), "the battle report carries the played result")
	check(h["army"].size() >= 1 and int(h["army"][0]["count"]) <= 10, "survivors come home")
	check(int(h["pp"]) == int(r["attacker"]["hero_pp"]), "and the hero keeps the power points the battle left")
	var replays := gs.take_replays(1)
	check(replays.size() == 1 and replays[0]["result"]["events"][0]["t"] == "deploy", "the defender can watch the played battle")
	# A played battle survives a save: its events hold hex positions.
	var back = str_to_var(var_to_str(r))
	check(typeof(back) == TYPE_DICTIONARY and back["events"][0]["units"][0]["cell"] is Vector2i, "the result survives a save file")


## The neutral bosses' rules (scripts/core/monsters.gd, decision 0023) on the battlefield;
## the quick battle runs the same code.
func test_neutral_bosses() -> void:
	var foes := [{"unit": "terminators", "count": 4}, {"unit": "tactical_marines", "count": 10}]
	# Disgustingly resilient: the Great Unclean One closes a tenth of its wounds each round.
	var b := battle_of(foes, [{"unit": "great_unclean_one", "count": 1}], Balance.typical_hero("captain", 3), null, 5, "lair")
	b["defender"]["player"] = -1
	var tb := TacticalBattle.new(b)
	var guo := stack(tb, "defender", "great_unclean_one")
	var full: int = guo["start_hp"]
	guo["total_hp"] = full - 500
	var guard := 0
	while not tb.over and tb.round_no == 1 and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	check(int(guo["total_hp"]) == full - 500 + int(ceil(full * Monsters.pct("regenerate") / 100.0)), "the Great Unclean One regains a tenth of its health at the round's end (%d of %d)" % [int(guo["total_hp"]), full])
	var heals: Array = tb.events.filter(func(e): return e["t"] == "heal" and e.get("rule", "") == "regenerate")
	check(heals.size() == 1 and heals[0]["side"] == "defender" and int(heals[0]["hp"][guo["index"]]) == int(guo["total_hp"]), "a heal event shows it to the screen")
	check(tb.log_lines.any(func(l): return "wounds close" in l), "and the log says so")
	# It never heals past its full health.
	guo["total_hp"] = full - 5
	guard = 0
	while not tb.over and tb.round_no == 2 and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	check(int(guo["total_hp"]) == full, "no more than it lost")

	# Reanimation protocols: fallen necron warriors stand up again while the Overlord stands.
	b = battle_of(foes, [{"unit": "necron_overlord", "count": 1}, {"unit": "necron_warriors", "count": 10}], Balance.typical_hero("captain", 3), null, 5, "lair")
	b["defender"]["player"] = -1
	tb = TacticalBattle.new(b)
	var warriors := stack(tb, "defender", "necron_warriors")
	var each: int = warriors["hp_each"]
	warriors["total_hp"] = 4 * each
	warriors["count"] = 4
	guard = 0
	while not tb.over and tb.round_no == 1 and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	var back := int(ceil(int(warriors["start_hp"]) * Monsters.pct("reanimate") / 100.0))
	check(int(warriors["total_hp"]) == 4 * each + back and int(warriors["count"]) == int(ceil(float(4 * each + back) / each)), "the warriors regain a tenth of their health: %d of 10 stand" % int(warriors["count"]))
	check(tb.log_lines.any(func(l): return "Reanimation protocols" in l and "stand up again" in l), "the log names those who stood up")
	var ev: Array = tb.events.filter(func(e): return e["t"] == "heal" and e.get("rule", "") == "reanimate")
	check(ev.size() == 1 and int(ev[0]["left"][warriors["index"]]) == int(warriors["count"]), "the heal event carries the new count")
	# Once the Overlord falls, nothing stands up.
	var overlord := stack(tb, "defender", "necron_overlord")
	overlord["total_hp"] = 0
	overlord["count"] = 0
	var before: int = warriors["total_hp"]
	warriors["total_hp"] = before - each
	guard = 0
	while not tb.over and tb.round_no == 2 and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
	check(int(warriors["total_hp"]) == before - each, "without the Overlord the warriors stay down")

	# Brood mind: the cult hits harder while its Patriarch stands; the Patriarch itself does not.
	b = battle_of(foes, [{"unit": "patriarch", "count": 1}, {"unit": "genestealers", "count": 10}, {"unit": "necron_warriors", "count": 5}], Balance.typical_hero("captain", 3), null, 5, "lair")
	b["defender"]["player"] = -1
	tb = TacticalBattle.new(b)
	var stealers := stack(tb, "defender", "genestealers")
	var patriarch := stack(tb, "defender", "patriarch")
	check(int(stealers["dmg_pct"]) == Monsters.pct("brood_mind"), "genestealers deal a third more damage (%d%%)" % int(stealers["dmg_pct"]))
	check(int(patriarch["dmg_pct"]) == 0 and int(stack(tb, "defender", "necron_warriors")["dmg_pct"]) == 0, "the Patriarch and other families do not")
	patriarch["total_hp"] = 0
	patriarch["count"] = 0
	tb.act({"type": "defend"})
	check(tb.round_no == 1 and int(stealers["dmg_pct"]) == 0, "once the Patriarch falls the bonus is gone at once, not at the next round")

	# Shadow in the Warp: the Hive Tyrant halves the enemy hero's warp blast and powers.
	var lib := master("librarian")
	var plain := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "carnifex", "count": 2}], lib, null, 5, "lair"))
	var shadowed := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "hive_tyrant", "count": 1}], lib, null, 5, "lair"))
	var h0 := hero(plain, "attacker")
	var h1 := hero(shadowed, "attacker")
	check(int(h0["psy"]) > 0 and int(h1["psy"]) == int(round(int(h0["psy"]) * (100 - Monsters.pct("shadow_warp")) / 100.0)), "the Librarian's warp blast is halved (%d against %d)" % [int(h1["psy"]), int(h0["psy"])])
	check(absi((100 + int(h1["power_pct"])) * 2 - (100 + int(h0["power_pct"]))) <= 1, "its powers are half as strong (%d%% against %d%%)" % [int(h1["power_pct"]), int(h0["power_pct"])])
	check(shadowed.log_lines.any(func(l): return "Shadow in the Warp" in l), "the log says so")

	# Every boss battle, played out, ends where its events say.
	for boss in ["great_unclean_one", "patriarch", "necron_overlord", "hive_tyrant"]:
		var fam := GameData.family(String(GameData.unit(boss)["family"]))
		var guards := [{"unit": boss, "count": 1}, {"unit": fam["units"][1], "count": 12}, {"unit": fam["units"][2], "count": 3}]
		var bb := battle_of([{"unit": "terminators", "count": 8}, {"unit": "tactical_marines", "count": 20}, {"unit": "assault_intercessors", "count": 12}], guards, master("captain", 8), null, 9, "lair")
		bb["defender"]["player"] = -1
		var r := TacticalResolver.new().resolve_now(bb)
		_check_result(bb, r, boss)
		var left := {}
		for i in guards.size():
			left[i] = int(guards[i]["count"])
		for e in r["events"]:
			if e["t"] in ["hit", "back", "psy"] and e["to_side"] == "defender":
				left[int(e["to"])] = int(e["left"])
			elif e["t"] == "heal" and e["side"] == "defender":
				for slot in e["left"]:
					if int(slot) >= 0:
						left[int(slot)] = int(e["left"][slot])
			elif e["t"] == "power":
				for t in e["targets"]:
					if t["side"] == "defender":
						left[int(t["slot"])] = int(t["left"])
			elif e["t"] == "rout" and e["side"] == "defender":
				for slot in e["slots"]:
					left[int(slot)] = 0
		for i in guards.size():
			check(left[i] == int(r["defender"]["stacks"][i]["count"]), "%s: the replay ends at the result's count for stack %d" % [boss, i])
		# The quick battle knows the same rules.
		var q := AutoResolver.new().resolve_now(bb)
		check(q["winner"] in ["attacker", "defender"] and q["defender"]["stacks"].size() == guards.size(), "%s: the quick battle finishes" % boss)
		for i in guards.size():
			check(int(q["defender"]["stacks"][i]["count"]) <= int(guards[i]["count"]), "%s: nobody stands up beyond what was there" % boss)


## A hero may quit the field (decision 0029): the troops still standing are lost, the
## hero escapes, and the other side wins. Defenders of a stronghold never retreat, and a
## computer's side does so only when the fight is lost beyond saving.
func test_retreat() -> void:
	var att := [{"unit": "tactical_marines", "count": 6}, {"unit": "scouts", "count": 8}]
	var def := [{"unit": "chaos_marines", "count": 14}, {"unit": "havocs", "count": 6}]
	var b := battle_of(att, def, Balance.typical_hero("captain", 4), Balance.typical_hero("chaos_lord", 4), 9)
	var tb := TacticalBattle.new(b)
	check(tb.retreat_problem("attacker") != "", "no stronghold to run to: no retreat")
	check(tb.can({"type": "retreat"}) != "", "and the order is refused")
	b["attacker"]["retreat"] = "Fortress Monastery"
	var h := hero(tb, "attacker")
	bring_up(tb, h)
	check(tb.retreat_problem("attacker") == "", "with a stronghold the attacker may retreat")
	var lost_before := 0
	for u in tb.living("defender"):
		if not u["is_hero"]:
			lost_before += int(u["count"])
	check(tb.act({"type": "retreat"}) == "", "the retreat is sounded")
	check(tb.over and tb.winner == "defender" and tb.retreated() == "attacker", "the battle ends, won by the side that stayed")
	check(tb.act({"type": "defend"}) != "" and tb.retreat_problem("defender") != "", "nothing more happens after it")
	var r := tb.result()
	check(r.get("retreat", "") == "attacker", "the result says who retreated")
	check(r["attacker"]["hero_alive"], "the hero escapes alive")
	for st in r["attacker"]["stacks"]:
		check(int(st["count"]) == 0, "the army that followed is lost")
	var left := 0
	for st in r["defender"]["stacks"]:
		left += int(st["count"])
	check(left == lost_before, "the defenders stand as they were")
	check(int(r["defender"]["kills_xp"]) == 0, "nobody was slain, so the victor earns nothing for the fled troops")
	var ev: Dictionary = r["events"][-2] if r["events"][-1]["t"] == "end" else r["events"][-1]
	check(ev["t"] == "retreat" and ev["side"] == "attacker" and ev["slots"].size() == 2 and ev["to"] == "Fortress Monastery", "a retreat event names the slots lost and the refuge")
	check(r["log"].any(func(l): return "retreat" in String(l)), "the log says so")

	# Without a hero, or behind the walls, there is no retreat.
	var b2 := battle_of(att, def, null, Balance.typical_hero("chaos_lord", 4))
	b2["attacker"]["retreat"] = "Fortress Monastery"
	check("hero" in TacticalBattle.new(b2).retreat_problem("attacker"), "only a hero leads a retreat")
	var b3 := battle_of(att, def, Balance.typical_hero("captain", 4), Balance.typical_hero("chaos_lord", 4), 7, "siege")
	check("walls" in TacticalBattle.new(b3).retreat_problem("defender"), "the defenders of a stronghold stand or fall with its walls")

	# The battle AI retreats only for a computer player, with a seasoned hero, in a lost fight.
	var tiny := [{"unit": "scouts", "count": 2}]
	var horde := [{"unit": "chaos_marines", "count": 40}, {"unit": "havocs", "count": 14}]
	var b4 := battle_of(tiny, horde, Balance.typical_hero("captain", 4), Balance.typical_hero("chaos_lord", 4), 3)
	b4["attacker"]["retreat"] = "Fortress Monastery"
	var tb4 := TacticalBattle.new(b4)
	check(not BattleAI.should_retreat(tb4, "attacker"), "a person's side is never retreated by the officers")
	b4["attacker"]["retreat_auto"] = true
	check(BattleAI.should_retreat(tb4, "attacker"), "a computer's hero quits a hopeless fight")
	check(not BattleAI.should_retreat(tb4, "defender"), "the winning side stays")
	b4["attacker"]["hero"]["level"] = 1
	var tb5 := TacticalBattle.new(b4)
	check(not BattleAI.should_retreat(tb5, "attacker"), "a fresh hero fights to the end")
	b4["attacker"]["hero"]["level"] = 4
	var tb6 := TacticalBattle.new(b4)
	tb6.auto_finish()
	var r6 := tb6.result()
	check(r6.get("retreat", "") == "attacker" and r6["attacker"]["hero_alive"], "the automated side sounds the retreat (%s)" % r6.get("retreat", "none"))
	var fair := battle_of(def, def, Balance.typical_hero("chaos_lord", 4), Balance.typical_hero("chaos_lord", 4), 4)
	fair["attacker"]["retreat"] = "Dark Citadel"
	fair["attacker"]["retreat_auto"] = true
	fair["defender"]["retreat"] = "Dark Citadel"
	fair["defender"]["retreat_auto"] = true
	check(not BattleAI.should_retreat(TacticalBattle.new(fair), "attacker"), "an even fight is fought")


## The kinds of decision 0046 on the battlefield: an area takes everyone beside the aimed
## enemy, a line runs from the caster through it, a stunned unit loses its turn, a power
## that grants another action gives it at once, a guarding hero steps in front of the
## blow, and a burn bites at the end of the round.
func test_new_power_kinds() -> void:
	var make := func(cls: String) -> TacticalBattle:
		var b := TacticalBattle.new(battle_of([{"unit": "tactical_marines" if cls == "librarian" else "battle_sisters", "count": 10}],
			[{"unit": "boyz", "count": 60}, {"unit": "boyz", "count": 60}, {"unit": "nobz", "count": 8}], master(cls, 12)))
		clear_obstacles(b)
		return b
	# Area: Vortex of Doom on one mob takes the mob beside it, not the Nobz far off.
	var tb: TacticalBattle = make.call("librarian")
	var psyker := hero(tb, "attacker")
	var foes: Array = tb.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb, psyker, Vector2i(2, 4))
	put(tb, foes[0], Vector2i(8, 4))
	var beside: Vector2i = Hex.neighbors(Vector2i(8, 4)).filter(func(c): return tb.is_free(c))[0]
	put(tb, foes[1], beside)
	put(tb, foes[2], Vector2i(12, 0))
	bring_up(tb, psyker)
	tb.take_events()
	check(tb.act({"type": "cast", "power": "vortex_of_doom", "target": foes[0]["uid"]}) == "", "Vortex of Doom is aimed at an enemy")
	var ev: Dictionary = tb.take_events().filter(func(e): return e["t"] == "power")[0]
	var slots: Array = ev["targets"].map(func(t): return int(t["slot"]))
	check(slots.has(int(foes[0]["index"])) and slots.has(int(foes[1]["index"])) and not slots.has(int(foes[2]["index"])), "it takes everyone beside the aimed enemy and nobody further off")
	check(ev.has("cells") and ev["cells"].has(Vector2i(8, 4)) and ev["cells"].has(beside) and ev.has("anchor"), "the event names the hexes it covers, for the screen")
	# Line: Fury of the Ancients runs from the caster through the aimed enemy and beyond.
	tb = make.call("librarian")
	psyker = hero(tb, "attacker")
	foes = tb.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb, psyker, Vector2i(2, 4))
	put(tb, foes[0], Vector2i(5, 4))
	var path: Array = Hex.line(Vector2i(2, 4), Vector2i(5, 4), 8)
	check(path.size() == 8 and path.has(Vector2i(5, 4)) and not path.has(Vector2i(2, 4)), "a line of 8 hexes from the caster through the aim")
	var behind: Vector2i = path[5]
	put(tb, foes[1], behind)
	put(tb, foes[2], Vector2i(5, 0))
	bring_up(tb, psyker)
	tb.take_events()
	check(tb.act({"type": "cast", "power": "fury_of_the_ancients", "target": foes[0]["uid"]}) == "", "Fury of the Ancients is aimed")
	ev = tb.take_events().filter(func(e): return e["t"] == "power")[0]
	slots = ev["targets"].map(func(t): return int(t["slot"]))
	check(slots.has(int(foes[0]["index"])) and slots.has(int(foes[1]["index"])) and not slots.has(int(foes[2]["index"])), "it hits the aim and whoever stands behind it in the line, not those beside it")
	# Another action at once: Quickening gives the Librarian his turn again.
	bring_up(tb, psyker)
	check(tb.act({"type": "cast", "power": "quickening"}) == "" and tb.active()["uid"] == psyker["uid"] and not psyker["acted"], "Quickening: the Librarian acts again at once")
	# Stunned: the unit loses its next turn and nothing else.
	var mob: Dictionary = foes[0]
	mob["stunned"] = 1
	tb.take_events()
	var was_up := false
	var seen := false
	for i in 60:
		if seen or tb.over:
			break
		if tb.active()["uid"] == mob["uid"]:
			was_up = true
		tb.act({"type": "defend"})
		for e in tb.take_events():
			if e["t"] == "stunned" and e["side"] == "defender" and int(e["slot"]) == int(mob["index"]):
				seen = true
	check(seen and not was_up and int(mob["stunned"]) == 0, "a stunned unit loses its next turn (and the screen is told)")
	# Burn: The Avenger sets the line alight; it bites at the end of the round.
	tb = make.call("librarian")
	psyker = hero(tb, "attacker")
	foes = tb.sides["defender"].filter(func(u): return not u["is_hero"])
	put(tb, psyker, Vector2i(2, 4))
	put(tb, foes[0], Vector2i(4, 4))
	bring_up(tb, psyker)
	check(tb.act({"type": "cast", "power": "the_avenger", "target": foes[0]["uid"]}) == "", "The Avenger is aimed")
	check(foes[0].get("burns", {}).size() > 0, "the mob burns")
	tb.take_events()
	var bitten := false
	for i in 60:
		if bitten or tb.over:
			break
		tb.act({"type": "defend"})
		for e in tb.take_events():
			if e["t"] == "tick":
				for t in e["targets"]:
					if t["side"] == "defender" and int(t["slot"]) == int(foes[0]["index"]) and t["why"] == "burn" and int(t["dmg"]) > 0:
						bitten = true
	check(bitten, "the burn bites at the end of the round, and a tick event shows it")
	# Guard: Suffering and Sacrifice, and the Hospitaller takes the blow meant for her Sisters.
	tb = make.call("hospitaller")
	var hosp := hero(tb, "attacker")
	var sisters := stack(tb, "attacker", "battle_sisters")
	var brute: Dictionary = tb.sides["defender"].filter(func(u): return not u["is_hero"])[2]
	put(tb, sisters, Vector2i(5, 4))
	put(tb, hosp, Vector2i(4, 4))
	put(tb, brute, Vector2i(6, 4))
	bring_up(tb, hosp)
	check(tb.act({"type": "cast", "power": "suffering_and_sacrifice", "target": sisters["uid"]}) == "", "Suffering and Sacrifice is cast on the Sisters")
	bring_up(tb, brute)
	var sisters_hp := int(sisters["total_hp"])
	var hosp_hp := int(hosp["total_hp"])
	check(tb.act({"type": "attack", "target": sisters["uid"]}) == "", "the Nobz strike at the Sisters")
	check(int(sisters["total_hp"]) == sisters_hp and int(hosp["total_hp"]) < hosp_hp, "the Hospitaller takes the blow instead")
	check(tb.log_lines.any(func(l): return String(l).contains("steps in front")), "and the log says so")


## Raising powers pick the fallen, chains are cast by the computer, and a unit that
## waited still takes the extra action a power gave it.
func test_power_aims_and_extra_turns() -> void:
	var tb := TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}, {"unit": "terminators", "count": 3}, {"unit": "scouts", "count": 10}],
		[{"unit": "boyz", "count": 60}, {"unit": "boyz", "count": 40}, {"unit": "nobz", "count": 8}], master("captain", 12), master("weirdboy", 12)))
	var cap := hero(tb, "attacker")
	var marines := stack(tb, "attacker", "tactical_marines")
	var termies := stack(tb, "attacker", "terminators")
	var scouts := stack(tb, "attacker", "scouts")
	marines["total_hp"] = int(marines["start_hp"]) / 2  # wounded, alive
	for u in [termies, scouts]:
		u["total_hp"] = 0
		u["count"] = 0
	var raise: Array = Powers.targets("combat_revival", cap, tb.sides["attacker"], tb.sides["defender"])
	check(not raise.has(marines) and raise.has(termies) and raise.has(scouts), "Combat Revival is offered only the destroyed units, not the wounded living")
	var rng := RandomNumberGenerator.new()
	var pick = Powers.auto_target("combat_revival", raise, rng)
	var greater: Dictionary = termies if int(termies["start_hp"]) > int(scouts["start_hp"]) else scouts
	check(pick == greater, "and the computer raises the greatest of them")
	# A chain is weighed and cast by the computer like the other aimed powers.
	var boss := hero(tb, "defender")
	boss["powers"] = ["jabbin_fingerz"]
	boss["pp"] = 99
	var best: Dictionary = Powers.auto_pick(boss, tb.sides["defender"], tb.sides["attacker"], rng, false)
	check(String(best.get("power", "")) == "jabbin_fingerz" and best.get("target") != null, "the computer casts Jabbin' Fingerz at an enemy")
	# Waiting, then an extra action from a power: the unit acts again at once.
	tb = TacticalBattle.new(battle_of([{"unit": "tactical_marines", "count": 10}], [{"unit": "boyz", "count": 60}], master("captain", 12)))
	marines = stack(tb, "attacker", "tactical_marines")
	bring_up(tb, marines)
	check(tb.act({"type": "wait"}) == "", "the Marines wait")
	bring_up(tb, marines)
	check(tb.active()["uid"] == marines["uid"] and marines["waited"], "and come up again at the end of the round")
	marines["again"] = 1
	check(tb.act({"type": "defend"}) == "" and not tb.over and tb.active()["uid"] == marines["uid"], "an extra action after waiting is taken at once, not lost")
