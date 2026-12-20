extends RefCounted
## Part of tests/ui_tactical.gd for decision 0064, on the real battlefield screen: a person's
## Stormboyz, aimed at a gun line that is free to shoot, see in the forecast the fire they
## would run into; the click sends them in, the guns answer first and the blow lands after.
## With "-- shots=DIR" under xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 4, "title": "Into the Guns",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "stormboyz", "count": 30}, {"unit": "boyz", "count": 30}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 120}, {"unit": "retributors", "count": 6}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var wings: Dictionary = tb.active()
	t._check(String(wings.get("unit", "")) == "stormboyz", "the Stormboyz, fastest on the field, act first")
	var sisters := _unit(tb, "battle_sisters")
	# Stand the two lines a leap apart, on bare ground, so the plan is the same every time.
	tb.obstacles.clear()
	tb.objectives.clear()
	_put(tb, scene, wings, Vector2i(3, 4))
	_put(tb, scene, sisters, Vector2i(8, 4))
	scene._reach = tb.reach(wings)
	scene._mouse = scene._cell_pos(sisters["cell"]) + Vector2(-scene._hex * 0.4, 0.0)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sisters["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "attack" and plan.has("from") and plan["from"] != wings["cell"], "aimed at the gun line, the Stormboyz plan a charge")
	if String(plan.get("kind", "")) != "attack":
		return false
	var from: Vector2i = plan["from"]
	var fc := tb.forecast(wings, sisters, false, from)
	t._check(fc["overwatch"] and String(plan["text"]).contains("Overwatch: it fires first as they come in, %s" % scene._range_words(int(fc["ow_min"]), int(fc["ow_max"]))),
		"the forecast names the fire they would run into (%s)" % String(plan["text"]).replace("\n", " / "))
	await t._shot_as("overwatch_plan")
	var mob_hp := int(wings["total_hp"])
	var line_hp := int(sisters["total_hp"])
	var seen := tb.events.size()
	scene.click_cell(sisters["cell"])
	await t._until(func(): return (scene._awaiting and tb.active()["uid"] != wings["uid"]) or tb.over, 6000)
	var ev: Array = tb.events.slice(seen).filter(func(e): return e["t"] in ["hit", "back"])
	t._check(ev.size() >= 2 and ev[0].get("overwatch", false) and ev[0]["ranged"] and ev[1]["t"] == "hit", "one click: the guns answer first, then the blow lands")
	t._check(int(wings["total_hp"]) < mob_hp and int(sisters["total_hp"]) < line_hp and sisters["overwatched"], "both pay, and the line has given its answer for the round")
	await t._shot_as("overwatch_after")
	# Locked in the fight, the line's forecast for the next mob names no fire.
	if not tb.over and scene._awaiting:
		var next: Dictionary = tb.active()
		if next["side"] == "attacker" and not next["is_hero"]:
			var cells: Array = tb.melee_cells(next, sisters, tb.reach(next))
			if not cells.is_empty():
				var words: String = scene._forecast_words(tb.forecast(next, sisters, false, cells[0]), sisters, false)
				t._check(not words.contains("Overwatch"), "a line with an enemy beside it answers no second charge")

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
