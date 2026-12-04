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
		"test_engaged_shooters",
		"test_melee_charge_and_return_blow",
		"test_hero_power",
		"test_bonuses_and_wards",
		"test_illegal_orders_change_nothing",
		"test_result_fits_the_contract",
		"test_events_replay_to_the_result",
		"test_same_seed_same_battle",
		"test_round_limit_routs_the_weaker_side",
		"test_siege_wall",
		"test_lair_without_a_hero",
		"test_ai_gives_legal_orders_and_finishes",
		"test_ai_keeps_a_hero_with_troops_out_of_harm",
		"test_ai_does_not_hold_still_under_fire",
		"test_played_result_applies_to_the_map",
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


## Stands a unit on a hex, whatever the rules of movement say. Tests only.
func put(tb: TacticalBattle, u: Dictionary, cell: Vector2i) -> void:
	tb._occ.erase(u["cell"])
	u["cell"] = cell
	tb._occ[cell] = u["uid"]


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


func clear_obstacles(tb: TacticalBattle) -> void:
	tb.obstacles.clear()


# --- Tests ---------------------------------------------------------------------------

func test_deployment() -> void:
	var b := skirmish(2, 3)
	var tb := TacticalBattle.new(b)
	check(tb.units.size() == b["attacker"]["stacks"].size() + b["defender"]["stacks"].size() + 2, "every stack and both heroes take the field")
	var seen := {}
	for u in tb.units:
		var c: Vector2i = u["cell"]
		check(tb.in_field(c), "%s stands on the field" % u["name"])
		check(not seen.has(c), "one unit per hex")
		check(not tb.obstacles.has(c), "nobody starts on wreckage")
		seen[c] = true
		var back := 0 if u["side"] == "attacker" else tb.cols - 1
		var front := 1 if u["side"] == "attacker" else tb.cols - 2
		check(c.x == back or c.x == front, "%s deploys on its own edge" % u["name"])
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
	var full := int(tb.rule("range_full", 4))
	put(tb, guns, Vector2i(0, 4))
	put(tb, boyz, Vector2i(full, 4))
	put(tb, burnas, Vector2i(tb.cols - 1, 4))
	bring_up(tb, guns)
	check(tb.can_shoot(guns), "a free shooter can shoot")
	check(tb.range_mult(guns, guns["cell"], boyz) == 1.0, "full damage within range_full hexes")
	check(is_equal_approx(tb.range_mult(guns, guns["cell"], burnas), tb.rule("long_range_pct", 50) / 100.0), "reduced damage beyond it")
	var near := tb.forecast(guns, boyz, true, guns["cell"])
	var ratio := AutoResolver.damage_multiplier(int(guns["attack"]), tb._defense_of(boyz))
	check(int(near["min"]) == int(round(14 * 4 * ratio)) and int(near["max"]) == int(round(20 * 4 * ratio)), "the forecast is the quick battle's damage formula")
	check(not near["back"], "troops without guns cannot fire back")
	var far := tb.forecast(guns, burnas, true, guns["cell"])
	check(far["back"] and int(far["back_max"]) > 0, "a free enemy shooter fires back")
	check(is_equal_approx(float(far["mult"]), 0.5), "the forecast shows the long-range penalty")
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
	check(tb.abilities(warboss).is_empty() or int(warboss["psy"]) > 0, "a warboss has none")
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
	check(psyker["acted"], "casting is the hero's turn")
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
			check(int(r["rounds"]) < int(TacticalBattle.cfg()["rules"]["max_rounds"]), "the battle AI finishes the fight (%d rounds)" % int(r["rounds"]))
	# The resolver is a BattleResolver like the quick one: start() answers by signal.
	var res := TacticalResolver.new()
	var got: Array = []
	res.finished.connect(func(_b, r): got.append(r))
	res.start(skirmish(0, 9))
	check(got.size() == 1 and got[0].get("tactical", false), "TacticalResolver works behind the BattleResolver seam")


## Plays the events back the way the battle screen does and compares the counts it
## ends with to the result: a replay must show the true outcome.
func test_events_replay_to_the_result() -> void:
	for seed in [3, 8, 21]:
		var b := skirmish(seed % 3, seed, "hospitaller", "weirdboy")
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
		for side in ["attacker", "defender"]:
			for i in r[side]["stacks"].size():
				check(count["%s:%d" % [side, i]] == int(r[side]["stacks"][i]["count"]), "seed %d: the replay ends at the result's count for %s stack %d" % [seed, side, i])
			check((count["%s:-1" % side] > 0) == bool(r[side]["hero_alive"]), "seed %d: and at the hero's fate" % seed)
		var seen := {}
		for key in cell:
			if count[key] > 0:
				check(not seen.has(cell[key]), "seed %d: survivors stand on different hexes" % seed)
				seen[cell[key]] = true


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
	check(BattleAI.choose(TacticalBattle.new(skirmish(0, 1)), {})["type"] == "defend", "with nobody to command it does nothing rash")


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
	# Whole battles: the hero of the winning side seldom falls.
	var fell := 0
	var won := 0
	for seed in range(1, 21):
		var b := battle_of([{"unit": "scouts", "count": 22}, {"unit": "tactical_marines", "count": 8}], [{"unit": "boyz", "count": 14}, {"unit": "gretchin", "count": 30}], Balance.typical_hero("captain", 1), null, seed, "lair")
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
	check(BattleAI.choose(tb, boyz)["type"] in ["move", "attack"], "its boyz go for the enemy's guns")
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
	var replays := gs.take_replays(1)
	check(replays.size() == 1 and replays[0]["result"]["events"][0]["t"] == "deploy", "the defender can watch the played battle")
	# A played battle survives a save: its events hold hex positions.
	var back = str_to_var(var_to_str(r))
	check(typeof(back) == TYPE_DICTIONARY and back["events"][0]["units"][0]["cell"] is Vector2i, "the result survives a save file")
