extends RefCounted
## Part of tests/ui_tactical.gd for decision 0084, on the real battlefield screen: more
## powers that work the ground. A Canoness's Purge the Unclean leaves burning ground and
## Boyz who walk onto it are told what waits there and catch fire; a Warboss sends his
## Deff Dreads through the Tellyporta; a Hospitaller's Divine Ministration leaves hallowed
## ground that mends her Retributors when the round ends; a Chaos Lord lays Dark
## Obscuration over his Havocs and the Retributors far off are told the darkness hides
## them. With "-- shots=DIR" under xvfb it saves stills. `t` is ui_tactical.gd, which has
## the helpers; `g` is the part for decision 0082, whose helpers this one borrows.

const Groundwork := preload("res://tests/ui_groundwork.gd")

var g = Groundwork.new()


func run(t) -> bool:
	if not await _fire_and_tellyporta(t):
		return false
	return await _hallowed_and_dark(t)


func _fire_and_tellyporta(t) -> bool:
	var fire := TacticalBattle.ground_of("purge_the_unclean")
	var gate := TacticalBattle.gate_of("tellyporta")
	var battle := {"context": "field", "seed": 5, "title": "Holy fire and the Tellyporta",
		"attacker": {"player": 0, "hero": g._master("canoness", 12), "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 30}, {"unit": "seraphim", "count": 10}]},
		"defender": {"player": 1, "hero": g._master("warboss", 12), "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 60}, {"unit": "nobz", "count": 10}, {"unit": "deff_dread", "count": 2}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	tb._waaagh["defender"] = 1000    # no Waaagh! in the way
	tb._miracles["attacker"] = 0
	var can: Dictionary = g._hero(tb, "attacker")
	var boss: Dictionary = g._hero(tb, "defender")
	var sis: Dictionary = g._unit(tb, "battle_sisters")
	var wings: Dictionary = g._unit(tb, "seraphim")
	var mob: Dictionary = g._unit(tb, "boyz")
	var ladz: Dictionary = g._unit(tb, "nobz")
	var dread: Dictionary = g._unit(tb, "deff_dread")
	tb.obstacles.clear()
	scene._obstacles.clear()
	g._put(tb, scene, can, Vector2i(0, 4))
	g._put(tb, scene, sis, Vector2i(2, 2))
	g._put(tb, scene, wings, Vector2i(2, 6))
	g._put(tb, scene, mob, Vector2i(8, 4))
	g._put(tb, scene, ladz, Vector2i(10, 2))
	g._put(tb, scene, boss, Vector2i(12, 0))
	g._put(tb, scene, dread, Vector2i(12, 7))
	scene._grid.queue_redraw()

	# Purge the Unclean: the ground burns on.
	await g._wait_for(t, scene, can)
	if tb.over or tb.active()["uid"] != can["uid"]:
		t._check(false, "the Canoness's turn comes")
		return false
	can["pp"] = int(can["pp_max"])
	scene._begin_turn(can)
	await t._frames(2)
	var ab: Dictionary = g._ability(tb, can, "purge_the_unclean")
	t._check(not ab.is_empty() and String(ab["why"]) == "", "the Canoness's powers list Purge the Unclean")
	scene._choose_power(ab)
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(mob["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and String(plan.get("text", "")).contains("The ground burns on for %d rounds" % int(fire["rounds"])), "the plate says the ground burns on (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("hallowed_holy_fire_plan")
	scene.click_cell(mob["cell"])
	await t._until(func(): return not tb.zones.is_empty() or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 8000)
	t._check(tb.zones.size() == 1 and scene._zones.size() == 1 and String(scene._zones.values()[0]["kind"]) == "fire", "the ground burns, in the rules and on the screen")
	await t._frames(20)
	await t._shot_as("hallowed_holy_fire_burns")

	# The Nobz walk onto it: told first, then alight.
	await g._wait_for(t, scene, ladz)
	if tb.over or tb.active()["uid"] != ladz["uid"]:
		t._check(false, "the Nobz' turn comes")
		return false
	scene._begin_turn(ladz)
	await t._frames(2)
	var step := Vector2i(-1, -1)
	for c in scene._reach:
		if tb.hazard_at(ladz, c) > 0:
			step = c
			break
	t._check(step.x >= 0, "burning ground lies within their walk")
	if step.x >= 0:
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(step)
		await t._frames(3)
		plan = scene._plan
		t._check(String(plan.get("kind", "")) == "move" and String(plan.get("head", "")) == "Burning ground" and String(plan.get("text", "")).contains("sets them alight"), "the plate over it says what waits there (%s)" % String(plan.get("text", "")).replace("\n", " / "))
		scene.click_cell(step)
		await t._until(func(): return ladz["cell"] == step or tb.over, 6000)
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		t._check(ladz["cell"] == step and (ladz.get("burns", {}) as Dictionary).has("purge_the_unclean"), "they walk onto it and catch fire")
		t._check(tb.log_lines.any(func(l): return String(l).contains("fire on the burning ground")), "the log says so")

	# The Tellyporta: the Deff Dreads first, then the hex.
	await g._wait_for(t, scene, boss)
	if tb.over or tb.active()["uid"] != boss["uid"]:
		t._check(false, "the Warboss's turn comes")
		return false
	boss["pp"] = int(boss["pp_max"])
	scene._begin_turn(boss)
	await t._frames(2)
	ab = g._ability(tb, boss, "tellyporta")
	t._check(not ab.is_empty() and String(ab["why"]) == "" and String(ab["target"]) == "ally", "the Warboss's orders list the Tellyporta, aimed at his own")
	scene._choose_power(ab)
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(dread["cell"])
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "gate_pick" and String(scene._plan.get("text", "")).contains("At least %d hexes from every enemy" % int(gate["keep"])), "over the Deff Dreads the plate says to click them, then a marked hex (%s)" % String(scene._plan.get("text", "")).replace("\n", " / "))
	scene.click_cell(dread["cell"])
	await t._frames(3)
	t._check(scene._awaiting and scene._gating == int(dread["uid"]) and not scene._gate.is_empty(), "a click picks the machines and their hexes are marked (%d)" % scene._gate.size())
	var land := Vector2i(-1, -1)
	for c in scene._gate:
		if Hex.distance(c, sis["cell"]) == int(gate["keep"]) and c.x > land.x:
			land = c   # behind the Sisters' line, as near to them as the Tellyporta sets down
	t._check(land.x >= 0, "a marked hex lies %d hexes from the Battle Sisters" % int(gate["keep"]))
	if land.x >= 0:
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(land)
		await t._frames(3)
		t._check(String(scene._plan.get("kind", "")) == "cast" and scene._plan.get("to", Vector2i(-1, -1)) == land, "over a marked hex the plan sets them down there")
		await t._shot_as("hallowed_tellyporta_plan")
		scene.click_cell(land)
		await t._until(func(): return dread["cell"] == land or tb.over, 6000)
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		t._check(dread["cell"] == land and scene._tok_of(dread).cell == land and scene._gating == -1, "the Deff Dreads stand there, in the rules and on the screen")
		t._check(tb.log_lines.any(func(l): return String(l).contains("Tellyporta")), "the log names the Tellyporta")
		await t._shot_as("hallowed_tellyporta_done")
	await g._finish(t, scene, playing, [mob, ladz, dread, boss])
	return true


func _hallowed_and_dark(t) -> bool:
	var hallow := TacticalBattle.ground_of("divine_ministration")
	var dark := TacticalBattle.ground_of("dark_obscuration")
	var battle := {"context": "field", "seed": 6, "title": "Hallowed ground and darkness",
		"attacker": {"player": 0, "hero": g._master("hospitaller", 12), "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 40}, {"unit": "retributors", "count": 10}]},
		"defender": {"player": 1, "hero": g._master("chaos_lord", 12), "defense_bonus": 0,
			"stacks": [{"unit": "havocs", "count": 8}, {"unit": "cultists", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	tb._miracles["attacker"] = 0
	var hos: Dictionary = g._hero(tb, "attacker")
	var lord: Dictionary = g._hero(tb, "defender")
	var sis: Dictionary = g._unit(tb, "battle_sisters")
	var heavy: Dictionary = g._unit(tb, "retributors")
	var guns: Dictionary = g._unit(tb, "havocs")
	var cult: Dictionary = g._unit(tb, "cultists")
	tb.obstacles.clear()
	scene._obstacles.clear()
	g._put(tb, scene, hos, Vector2i(0, 4))
	g._put(tb, scene, sis, Vector2i(3, 4))
	g._put(tb, scene, heavy, Vector2i(3, 3))
	g._put(tb, scene, lord, Vector2i(12, 0))
	g._put(tb, scene, guns, Vector2i(11, 4))
	g._put(tb, scene, cult, Vector2i(12, 7))
	for c in [sis, heavy]:
		c["total_hp"] = int(c["start_hp"]) / 2
		c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
	scene._grid.queue_redraw()

	# Divine Ministration: the ground under the Sisters stays hallowed.
	await g._wait_for(t, scene, hos)
	if tb.over or tb.active()["uid"] != hos["uid"]:
		t._check(false, "the Hospitaller's turn comes")
		return false
	hos["pp"] = int(hos["pp_max"])
	scene._begin_turn(hos)
	await t._frames(2)
	var ab: Dictionary = g._ability(tb, hos, "divine_ministration")
	t._check(not ab.is_empty() and String(ab["why"]) == "", "the Hospitaller's hymns list Divine Ministration")
	scene._choose_power(ab)
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sis["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and (plan.get("cells", []) as Array).size() == 7 and String(plan.get("text", "")).contains("The ground stays hallowed for %d rounds" % int(hallow["rounds"])), "the plate says the ground stays hallowed and the hexes light up (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("hallowed_ground_plan")
	var round_laid := tb.round_no
	scene.click_cell(sis["cell"])
	await t._until(func(): return not tb.zones.is_empty() or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 8000)
	t._check(tb.zones.size() == 1 and scene._zones.size() == 1 and String(scene._zones.values()[0]["kind"]) == "hallowed" and not tb.hallowed_for(heavy, heavy["cell"]).is_empty(), "the ground is hallowed, in the rules and on the screen")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(heavy["cell"])
	await t._frames(3)
	var cards: String = g._text_under(scene._hover_card) + g._text_under(scene._active_card)
	t._check(cards.contains("Hallowed ground"), "the Retributors' card says Hallowed ground (%s)" % cards.replace("\n", " / "))
	await t._frames(20)
	await t._shot_as("hallowed_ground_laid")

	# Dark Obscuration: over the Havocs.
	await g._wait_for(t, scene, lord)
	if tb.over or tb.active()["uid"] != lord["uid"]:
		t._check(false, "the Chaos Lord's turn comes")
		return false
	lord["pp"] = int(lord["pp_max"])
	scene._begin_turn(lord)
	await t._frames(2)
	ab = g._ability(tb, lord, "dark_obscuration")
	t._check(not ab.is_empty() and String(ab["why"]) == "", "the Chaos Lord's powers list Dark Obscuration")
	scene._choose_power(ab)
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(guns["cell"])
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and (plan.get("cells", []) as Array).size() == 7 and String(plan.get("text", "")).contains("Darkness over these hexes for %d rounds" % int(dark["rounds"])), "the plate says what the darkness does and the hexes light up (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	scene.click_cell(guns["cell"])
	await t._until(func(): return tb.dark_at(guns["cell"]) > 0 or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 8000)
	t._check(tb.dark_at(guns["cell"]) == int(dark["within"]) and scene._zones.values().any(func(z): return String(z["kind"]) == "dark"), "darkness lies over them, in the rules and on the screen")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(guns["cell"])
	await t._frames(3)
	cards = g._text_under(scene._hover_card) + g._text_under(scene._active_card)
	t._check(cards.contains("In darkness"), "the Havocs' card says In darkness (%s)" % cards.replace("\n", " / "))

	# The Retributors far off cannot see them.
	await g._wait_for(t, scene, heavy)
	if tb.over or tb.active()["uid"] != heavy["uid"]:
		t._check(false, "the Retributors' turn comes")
		return false
	scene._begin_turn(heavy)
	await t._frames(2)
	if tb.dark_at(guns["cell"]) > 0:
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(guns["cell"])
		await t._frames(3)
		plan = scene._plan
		t._check(String(plan.get("kind", "")) == "" and String(plan.get("head", "")) == "Out of sight" and String(plan.get("why", "")).contains("Darkness hides"), "the Retributors are told the darkness hides them (%s)" % String(plan.get("why", "")))
		await t._frames(20)
		await t._shot_as("hallowed_darkness_hides")
	else:
		t._check(false, "the darkness still lies when the Retributors' turn comes")

	# When a round ends the hallowed ground mends who stands on it.
	if tb.round_no == round_laid:
		await g._next_round(t, scene, heavy)
	t._check(tb.log_lines.any(func(l): return String(l).contains("hallowed ground mends")), "when the round ends the hallowed ground mends the troops on it")
	await g._finish(t, scene, playing, [guns, cult, lord])
	return true
