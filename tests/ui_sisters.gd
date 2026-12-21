extends RefCounted
## Part of tests/ui_tactical.gd for decision 0080, on the real battlefield screen: four
## troops of the Sororitas with a rule of their own. The Celestian Sacresants' card says
## Warded while their Canoness lives (Sworn Protectors); a person's Nobz are told that
## ground the Battle Sisters stand beside stays theirs, step onto it and take nothing
## (Defenders of the Faith); the Novitiates' blow at the Nobz on that ground is forecast
## with their greater fervour; Boyz who destroy the Seraphim are marked for retribution,
## and the Retributors' shot at them names the storm. With "-- shots=DIR" under xvfb it
## saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var ward := int(TacticalBattle.trait_info("sworn_protectors").get("ward_pct", 0))
	var near_pct := int(TacticalBattle.trait_info("impetuous_fervour").get("near_pct", 0))
	var storm_pct := int(TacticalBattle.trait_info("storm_of_retribution").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Sisters of the line",
		"attacker": {"player": 0, "hero": Balance.typical_hero("canoness", 6), "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 40}, {"unit": "novitiates", "count": 60}, {"unit": "retributors", "count": 8}, {"unit": "celestian_sacresants", "count": 10}, {"unit": "seraphim", "count": 1}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "nobz", "count": 20}, {"unit": "boyz", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	tb._waaagh["defender"] = 1000   # no Waaagh! in the way of the plate's numbers
	tb._martyred["attacker"] = true  # nor a martyr's last blow
	var sisters := _unit(tb, "battle_sisters")
	var nov := _unit(tb, "novitiates")
	var ret := _unit(tb, "retributors")
	var sac := _unit(tb, "celestian_sacresants")
	var sera := _unit(tb, "seraphim")
	var nobz := _unit(tb, "nobz")
	var boyz := _unit(tb, "boyz")
	var lady: Dictionary = {}
	for u in tb.sides["attacker"]:
		if u["is_hero"]:
			lady = u
	tb.obstacles.clear()
	scene._obstacles.clear()
	var mid := Vector2i(tb.cols / 2, tb.rows / 2)
	t._check(tb.objectives.has(mid) and not lady.is_empty(), "the field has its objective and the Sisters their Canoness")
	if not tb.objectives.has(mid) or lady.is_empty():
		return false
	_put(tb, scene, sisters, Vector2i(mid.x - 1, mid.y))
	_put(tb, scene, nov, Vector2i(mid.x - 3, mid.y + 2))
	_put(tb, scene, ret, Vector2i(mid.x - 3, 1))
	_put(tb, scene, sac, Vector2i(0, tb.rows - 2))
	_put(tb, scene, sera, Vector2i(mid.x + 3, 1))
	_put(tb, scene, boyz, Vector2i(mid.x + 4, 1))
	_put(tb, scene, nobz, Vector2i(mid.x + 2, mid.y))
	_put(tb, scene, lady, Vector2i(0, mid.y))
	tb.objectives[mid] = "attacker"
	tb.ground_pct[mid] = tb.ground_worth(sisters)
	scene._objectives[mid] = "attacker"
	scene._grid.queue_redraw()

	# Sworn Protectors: the Sacresants' card.
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sac["cell"])
	await t._frames(3)
	var name := String(TacticalBattle.trait_info("sworn_protectors").get("name", ""))
	t._check(int(sac.get("lead_ward_pct", 0)) == ward and _text_under(scene._hover_card).contains("Warded %d%%" % ward), "the Sacresants' card says Warded %d%%" % ward)
	t._check(_tips_under(scene._hover_card).contains(name) and _tips_under(scene._hover_card).contains("%s lives" % String(lady["name"])), "and its tooltip names Sworn Protectors and their Canoness")
	await t._shot_as("sisters_sworn_protectors_card")

	# Defenders of the Faith: the Nobz step onto ground the Battle Sisters stand beside.
	await _wait_for(t, scene, nobz)
	t._check(scene._awaiting and tb.active()["uid"] == nobz["uid"], "the Nobz' turn comes")
	if tb.over or tb.active()["uid"] != nobz["uid"]:
		return false
	scene._begin_turn(nobz)
	await t._frames(3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(mid)
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "move" and String(plan.get("head", "")) == String(TacticalBattle.trait_info("defenders_of_the_faith").get("name", "")) and String(plan.get("text", "")).contains("Battle Sisters stand beside this ground"), "over the ground the plate says the Battle Sisters defend it (%s: %s)" % [String(plan.get("head", "")), String(plan.get("text", "")).replace("\n", " / ")])
	await t._shot_as("sisters_defenders_plan")
	scene.click_cell(mid)
	await t._until(func(): return nobz["cell"] == mid or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	t._check(nobz["cell"] == mid and tb.objectives[mid] == "attacker" and String(scene._objectives[mid]) == "attacker", "the Nobz stand on it and it is still the Sisters', in the rules and on the screen")
	t._check(tb.log_lines.any(func(l): return String(l).contains("defend the ground")), "the log says who defended it")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sisters["cell"])
	await t._frames(3)
	# (Their own turn may be the one that is on: then the card is the active one.)
	var cards := _text_under(scene._hover_card) + _text_under(scene._active_card)
	t._check(tb.defending_ground(sisters) and cards.contains("Defends the ground"), "the Battle Sisters' card says Defends the ground (%s)" % cards.replace("\n", " / "))
	await t._shot_as("sisters_defended_ground")

	# Impetuous Fervour: the Novitiates' blow at the Nobz on the objective.
	await _wait_for(t, scene, nov)
	if tb.over or tb.active()["uid"] != nov["uid"]:
		t._check(false, "the Novitiates' turn comes")
		return false
	scene._begin_turn(nov)
	await t._frames(3)
	scene._reach = tb.reach(nov)
	scene._mouse = scene._cell_pos(nobz["cell"]) + Vector2(-scene._hex * 0.4, scene._hex * 0.3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(nobz["cell"])
	await t._frames(3)
	plan = scene._plan
	var words := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "attack" and words.contains("Impetuous Fervour: +%d%% at the objective" % near_pct), "the Novitiates' plate names their greater fervour at the ground (%s)" % words.replace("\n", " / "))
	await t._shot_as("sisters_impetuous_fervour_plan")
	if String(plan.get("kind", "")) == "attack":
		var from: Vector2i = plan.get("from", nov["cell"])
		var fc: Dictionary = tb.forecast(nov, nobz, false, from)
		var hp := int(nobz["total_hp"])
		scene.click_cell(nobz["cell"])
		await t._until(func(): return int(nobz["total_hp"]) < hp or tb.over, 6000)
		var dealt := hp - int(nobz["total_hp"])
		t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "their blow deals what the forecast said (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
		await t._until(func(): return scene._awaiting or tb.over, 6000)

	# The Boyz destroy the Seraphim and are marked for retribution.
	await _wait_for(t, scene, boyz)
	if tb.over or tb.active()["uid"] != boyz["uid"]:
		t._check(false, "the Boyz' turn comes")
		return false
	scene._begin_turn(boyz)
	await t._frames(3)
	scene._mouse = scene._cell_pos(sera["cell"]) + Vector2(scene._hex * 0.4, 0.0)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(sera["cell"])
	await t._frames(3)
	scene.click_cell(sera["cell"])
	await t._until(func(): return int(sera["total_hp"]) <= 0 or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	t._check(int(sera["total_hp"]) <= 0 and tb.marked_for_retribution(boyz), "the Boyz destroy the Seraphim and are marked")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	t._check(_text_under(scene._hover_card).contains("Marked for retribution") and _tips_under(scene._hover_card).contains("the Retributors deal %d%% more damage" % storm_pct), "the Boyz' card says Marked for retribution, with the data's number")

	# Storm of Retribution: the Retributors' shot at them.
	await _wait_for(t, scene, ret)
	if tb.over or tb.active()["uid"] != ret["uid"]:
		t._check(false, "the Retributors' turn comes")
		return false
	scene._begin_turn(ret)
	await t._frames(3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	plan = scene._plan
	words = String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and words.contains("Storm of Retribution: +%d%% at those who destroyed Sisters" % storm_pct), "the Retributors' plate names the storm (%s)" % words.replace("\n", " / "))
	await t._shot_as("sisters_storm_of_retribution_plan")
	if String(plan.get("kind", "")) == "shoot":
		var fc2: Dictionary = tb.forecast(ret, boyz, true, ret["cell"])
		var hp2 := int(boyz["total_hp"])
		scene.click_cell(boyz["cell"])
		await t._until(func(): return int(boyz["total_hp"]) < hp2 or tb.over, 6000)
		var dealt2 := hp2 - int(boyz["total_hp"])
		t._check(dealt2 >= int(fc2["min"]) and dealt2 <= int(fc2["max"]), "the shot deals what the forecast said, storm and all (%d in %d-%d)" % [dealt2, fc2["min"], fc2["max"]])
		await t._until(func(): return scene._awaiting or tb.over, 6000)
	# Both sides are a person's here, so the enemy only stood: the battle ends when they are gone.
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		for u in [nobz, boyz]:
			tb._auto._apply_damage(u, int(u["total_hp"]))
		scene._pick({"type": "defend"})
	await _end(t, scene, playing)
	return true


## Every tooltip under a node.
func _tips_under(n: Node) -> String:
	var out := ""
	if n is Control:
		out += String(n.tooltip_text) + "\n"
	for c in n.get_children():
		out += _tips_under(c)
	return out


## Hands the rest to the officers and ends the battle.
func _end(t, scene: Node, playing: Array) -> void:
	var tb: TacticalBattle = scene.tb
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


func _wait_for(t, scene: Node, u: Dictionary) -> void:
	var tb: TacticalBattle = scene.tb
	var guard := 0
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	while not tb.over and u["total_hp"] > 0 and guard < 24 and not (scene._awaiting and tb.active()["uid"] == u["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._frames(2)
		await t._until(func(): return scene._awaiting or tb.over, 6000)


func _unit(tb: TacticalBattle, id: String) -> Dictionary:
	for u in tb.units:
		if not u["is_hero"] and String(u["unit"]) == id:
			return u
	return {}


## Every word shown under a node: labels, rich text and buttons.
func _text_under(n: Node) -> String:
	var out := ""
	if n is Label or n is Button:
		out += String(n.text) + "\n"
	elif n is RichTextLabel:
		out += String(n.get_parsed_text()) + "\n"
	for c in n.get_children():
		out += _text_under(c)
	return out


## Stands a unit on a hex in the rules and on the screen.
func _put(tb: TacticalBattle, scene: Node, u: Dictionary, cell: Vector2i) -> void:
	tb._occ.erase(u["cell"])
	u["cell"] = cell
	tb._occ[cell] = u["uid"]
	tb._refresh_auras()
	var tok = scene._tok_of(u)
	tok.cell = cell
	tok.pos = scene._cell_pos(cell)
