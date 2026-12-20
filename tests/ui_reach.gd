extends RefCounted
## Part of tests/ui_tactical.gd for decision 0060, on the real battlefield screen: a person's
## Seraphim, aimed at an enemy beyond their pistols' reach, plan a walk into reach and the shot
## from there, and one click carries both out; a heavy weapon's card and prompt say how far it
## reaches, and its forecast says when an enemy stands beyond that. With "-- shots=DIR" under
## xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 9, "title": "Into Reach",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "seraphim", "count": 12}, {"unit": "retributors", "count": 4}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var wings: Dictionary = tb.active()
	t._check(String(wings.get("unit", "")) == "seraphim", "the Seraphim, fastest on the field, act first")
	var boyz := _unit(tb, "boyz")
	var grots := _unit(tb, "gretchin")
	var guns := _unit(tb, "retributors")
	t._check(tb.deploy_in() == 1 and wings["cell"].x == 1 and grots["cell"].x == tb.cols - 2, "both lines stand one column in from their edges")

	# The prompt and the card say how far the weapon reaches.
	t._check(String(scene._message.text).contains("walks into its weapon's reach of %d hexes" % tb.range_of(wings)), "the prompt says the Seraphim walk into their reach of %d hexes and fire" % tb.range_of(wings))
	t._check(_has_text(scene._active_card, "Reach %d" % tb.range_of(wings)), "the acting unit's card names its reach")
	t._check(_has_text(scene._active_card, String(TacticalBattle.trait_info("assault")["name"])), "and that it fires on the move")

	# Aimed at the Boyz across the field: a walk into reach, then the shot from there.
	scene._mouse = scene._cell_pos(boyz["cell"])
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "shoot" and plan.has("from"), "aiming beyond the pistols' reach plans a walk and a shot")
	if not plan.has("from"):
		return false
	var from: Vector2i = plan["from"]
	t._check(tb.fire_cells(wings, boyz, tb.reach(wings)).has(from), "from a hex within reach of the target and beside no enemy")
	t._check(not plan.get("path", []).is_empty() and plan["path"][-1] == from, "the way there is drawn")
	t._check(String(plan["text"]).begins_with("Walks into reach, then fires") and not String(plan["text"]).contains("beyond"), "the forecast is the full shot from there")
	await t._shot_as("reach_walk_and_fire_plan")
	var hp := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return (scene._awaiting and tb.active()["uid"] != wings["uid"]) or tb.over, 6000)
	t._check(wings["cell"] == from and scene._tok_of(wings).cell == from, "one click: the Seraphim stand where they fired from")
	t._check(int(boyz["total_hp"]) < hp, "and the Boyz took the shot")

	# The heavy weapons' turn: no walking shot for them, and the forecast names the reach.
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
	if not tb.over and tb.active()["uid"] == guns["uid"] and tb.can_shoot(guns):
		t._check(String(scene._message.text).contains("full strength within %d hexes" % tb.range_of(guns)), "the prompt says the Retributors' reach of %d hexes" % tb.range_of(guns))
		t._check(_has_text(scene._active_card, "Reach %d" % tb.range_of(guns)), "their card names it too")
		var far := {}
		var near := {}
		for f in tb.living("defender"):
			if not tb.sees(guns["cell"], f["cell"]):
				continue   # behind a wreck: not a shot at all (decision 0063, tests/ui_ground.gd)
			if tb.range_mult(guns, guns["cell"], f) < 1.0:
				far = f
			else:
				near = f
		for f in [far, near]:
			if f.is_empty():
				continue
			scene._mouse = scene._cell_pos(f["cell"])
			scene._hover = Vector2i(-1, -1)
			scene._set_hover(f["cell"])
			await t._frames(2)
			var p: Dictionary = scene._plan
			t._check(String(p.get("kind", "")) == "shoot" and not p.has("from"), "troops with the guns of the line and heavier fire from where they stand")
			var says := String(p.get("text", "")).contains("beyond its weapon's reach of %d hexes" % tb.range_of(guns))
			t._check(says == (f == far), "the forecast says when the target stands beyond the weapon's reach (%s)" % f["name"])
			await t._shot_as("reach_heavy_%s" % ("beyond" if f == far else "within"))
	else:
		t._check(false, "the Retributors get their turn with a shot to take")
	# The words of a shot beyond reach, whoever stands where by now.
	var fc := {"min": 4, "max": 8, "mult": tb.rule("long_range_pct", 40) / 100.0, "back": false}
	var words: String = scene._forecast_words(fc, boyz, true, 7)
	t._check(words.contains("%d%%: beyond its weapon's reach of 7 hexes" % int(tb.rule("long_range_pct", 40))), "a shot beyond reach is told with its share and the reach")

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


func _has_text(node: Node, what: String) -> bool:
	if node == null:
		return false
	if (node is Label or node is RichTextLabel) and String(node.text).contains(what):
		return true
	for c in node.get_children():
		if _has_text(c, what):
			return true
	return false
