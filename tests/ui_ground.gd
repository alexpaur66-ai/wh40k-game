extends RefCounted
## Part of tests/ui_tactical.gd for decisions 0062 and 0063, on the real battlefield
## screen: the standard in the middle of the field is drawn and named when a person
## hovers it, one click takes it, the forecast over an enemy behind rubble says that the
## target is in cover, and an enemy behind a wreck cannot be shot at all. With "-- shots=DIR" under xvfb it saves stills. `t` is ui_tactical.gd, which
## has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 9, "title": "Ground Worth Holding",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "seraphim", "count": 12}, {"unit": "battle_sisters", "count": 20}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var centre := Vector2i(tb.cols / 2, tb.rows / 2)
	t._check(tb.objectives.has(centre) and scene._objectives.has(centre) and scene._objectives[centre] == "", "the screen knows the standard in the middle, and that it is nobody's")
	var wings: Dictionary = tb.active()
	t._check(String(wings.get("unit", "")) == "seraphim", "the Seraphim act first")
	if not scene._reach.has(centre):
		t._check(false, "the Seraphim can leap onto the standard this turn")
		return false

	# Hovering it says what it is; one click takes it.
	scene._mouse = scene._cell_pos(centre)
	scene._set_hover(centre)
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "move" and String(plan.get("head", "")) == "Ground worth holding" and String(plan.get("text", "")).contains("%d%%" % int(tb.rule("hold_pct", 0))), "the plan over the standard says what holding it gives")
	await t._shot_as("ground_standard_plan")
	scene.click_cell(centre)
	await t._until(func(): return String(scene._objectives.get(centre, "")) == "attacker" or tb.over, 6000)
	t._check(tb.objectives[centre] == "attacker" and String(scene._objectives.get(centre, "")) == "attacker", "one click: the standard is the attacker's, in the rules and on the screen")
	await t._until(func(): return (scene._awaiting and tb.active()["uid"] != wings["uid"]) or tb.over, 6000)
	await t._shot_as("ground_standard_taken")

	# A target behind wreckage: the forecast says so.
	if tb.over:
		return true
	var u: Dictionary = tb.active()
	if String(u["side"]) != "attacker" or not tb.can_shoot(u) or tb.has_trait(u, "ignores_cover"):
		return true
	var target := {}
	for f in tb.living("defender"):
		if Hex.distance(u["cell"], f["cell"]) >= 3 and not tb.in_cover(u["cell"], f["cell"]):
			target = f
			break
	if target.is_empty():
		return true
	var open_fc: Dictionary = tb.forecast(u, target, true, u["cell"])
	var line: Array = Hex.line(u["cell"], target["cell"])
	var wreck: Vector2i = line[line.size() / 2 - 1]
	if not tb.is_free(wreck):
		return true
	tb.obstacles[wreck] = "rubble"
	scene._obstacles[wreck] = "rubble"
	scene._grid.queue_redraw()
	scene._hover = Vector2i(-1, -1)
	scene._mouse = scene._cell_pos(target["cell"])
	scene._set_hover(target["cell"])
	await t._frames(3)
	var shot: Dictionary = scene._plan
	t._check(String(shot.get("kind", "")) == "shoot" and String(shot.get("text", "")).contains("the target is in cover"), "the forecast over an enemy behind wreckage says the target is in cover (%s)" % String(shot.get("text", "")).replace("\n", " / "))
	t._check(int(tb.forecast(u, target, true, u["cell"])["max"]) < int(open_fc["max"]), "and counts less damage than in the open")
	await t._shot_as("ground_target_in_cover")

	# Something tall on that line hides the target altogether (decision 0063): no order,
	# the reason, and the hex in the way for the picture.
	tb.obstacles[wreck] = "wreck"
	scene._obstacles[wreck] = "wreck"
	scene._grid.queue_redraw()
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(target["cell"])
	await t._frames(3)
	var hidden: Dictionary = scene._plan
	if tb.fires_on_the_move(u) and not tb.fire_cells(u, target, scene._reach).is_empty():
		t._check(String(hidden.get("kind", "")) == "shoot" and tb.sees(hidden.get("from", u["cell"]), target["cell"]), "troops that fire on the move walk to a hex that sees the target")
	else:
		t._check(String(hidden.get("kind", "")) == "" and String(hidden.get("why", "")).contains("hides that enemy") and hidden.get("blocker") == wreck, "an enemy behind a wreck cannot be shot: the plan says what hides it (%s)" % str(hidden.get("why", hidden)))
		t._check(tb.can({"type": "shoot", "target": target["uid"]}) != "", "and the rules refuse the shot")
	await t._shot_as("ground_target_hidden")
	scene._reach.erase(wreck)   # the test stood the wreck there after the unit's reach was worked out
	scene._mouse = scene._cell_pos(wreck)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(wreck)
	await t._frames(2)
	t._check(String(scene._plan.get("why", "")).contains("and the view"), "hovering the wreck says it blocks the view as well (%s)" % String(scene._plan.get("why", "")))
	return true
