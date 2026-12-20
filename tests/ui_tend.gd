extends RefCounted
## Part of tests/ui_tactical.gd for decision 0065, on the real battlefield screen: a person's
## Hospitaller sees which of her wounded troops she can tend, the forecast says what a click
## gives back, the click tends them and leaves her turn to her, and a stack too far away
## says why not. With "-- shots=DIR" under xvfb it saves stills. `t` is ui_tactical.gd,
## which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 6, "title": "The Wounded",
		"attacker": {"player": 0, "hero": Balance.typical_hero("hospitaller", 6), "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 80}, {"unit": "seraphim", "count": 16}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 20}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var hero: Dictionary = tb._hero("attacker")
	var sisters := _unit(tb, "battle_sisters")
	var wings := _unit(tb, "seraphim")
	var tend := int(hero["tend"])
	var hexes := int(tb.rule("tend_reach", 0))
	t._check(tend > 0 and hexes > 0, "the Hospitaller tends (%d health within %d hexes)" % [tend, hexes])
	# Her troops hold until it is her turn.
	var guard := 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == hero["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == hero["uid"], "the Hospitaller's turn comes")
	if tb.over or tb.active()["uid"] != hero["uid"]:
		return false
	# Stand her behind a wounded line on bare ground, with a second wounded stack far off.
	tb.obstacles.clear()
	tb.objectives.clear()
	_put(tb, scene, hero, Vector2i(2, 4))
	_put(tb, scene, sisters, Vector2i(2 + hexes, 4))
	_put(tb, scene, wings, Vector2i(3 + hexes, 1))
	for c in [sisters, wings]:
		c["total_hp"] = int(c["start_hp"]) - tend - 2 * int(c["hp_each"])
		c["count"] = int(ceil(float(c["total_hp"]) / float(c["hp_each"])))
		var tok = scene._tok_of(c)
		tok.count = int(c["count"])
		tok.hp_now = int(c["total_hp"])
		tok.hp_frac = float(c["total_hp"]) / float(c["start_hp"])
	hero["tended"] = false
	scene._begin_turn(hero)
	await t._frames(3)
	t._check(scene._may_tend(hero) and tb.tend_targets(hero, hero["cell"]) == [sisters], "she may tend the Sisters beside her, and only them")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sisters["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and String(plan.get("power", "")) == TacticalBattle.TEND and int(plan.get("target", -1)) == int(sisters["uid"]),
		"over her wounded Sisters, a click tends them")
	t._check(String(plan.get("head", "")) == "Tend the wounded" and String(plan.get("text", "")).contains("Restores %d health" % tend) and String(plan.get("text", "")).contains("stand up again"),
		"the forecast says what they get back (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("tend_plan")
	scene._set_hover(wings["cell"])
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "x")) == "" and String(scene._plan.get("why", "")).contains("Too far to tend"), "a wounded stack too far away says so (%s)" % String(scene._plan.get("why", "")))
	# The list of powers has it too, free.
	scene._on_cast()
	await t._frames(2)
	t._check(t._has_button("Tend the wounded  ·  free"), "the powers' list offers tending for free")
	scene._close_power_menu()
	await t._frames(2)
	# One click tends; the hero still has its turn.
	var hp := int(sisters["total_hp"])
	var count := int(sisters["count"])
	scene._set_hover(sisters["cell"])
	await t._frames(2)
	scene.click_cell(sisters["cell"])
	await t._until(func(): return (scene._awaiting and hero["tended"]) or tb.over, 6000)
	t._check(int(sisters["total_hp"]) == hp + tend and int(sisters["count"]) > count, "the Sisters get their health back and their fallen stand up (%d to %d)" % [count, sisters["count"]])
	t._check(scene._tok_of(sisters).count == int(sisters["count"]), "the screen shows the stack's new count")
	t._check(scene._awaiting and tb.active()["uid"] == hero["uid"] and not hero["acted"], "and the Hospitaller still has her turn")
	await t._shot_as("tend_after")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sisters["cell"])
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "x")) == "" and String(scene._plan.get("why", "")).contains("tended the wounded this round"), "a second click this round says she has tended already")
	t._check(not scene._may_tend(hero), "nobody is offered for tending until the next round")

	# Hand the rest to the officers and end it.
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		t._press("Automate")
		await t._frames(1)
		t._press("Finish now")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	t._check(t._press("Continue  [Space]"), "the battle ends with Continue")
	await t._until(func(): return playing[0], 600)
	t._check(playing[0] and scene.result.has("winner"), "the battle screen closes with a result")
	scene.queue_free()
	await t._frames(3)
	return true


func _unit(tb: TacticalBattle, id: String) -> Dictionary:
	for u in tb.units:
		if not u["is_hero"] and String(u["unit"]) == id:
			return u
	return {}


## Stands a unit on a hex in the rules and on the screen.
func _put(tb: TacticalBattle, scene: Node, u: Dictionary, cell: Vector2i) -> void:
	tb._occ.erase(u["cell"])
	u["cell"] = cell
	tb._occ[cell] = u["uid"]
	var tok = scene._tok_of(u)
	tok.cell = cell
	tok.pos = scene._cell_pos(cell)
