extends RefCounted
## Part of tests/ui_tactical.gd for decision 0078, on the real battlefield screen: the
## Space Marines' line. A person's Tactical Marines are told on the plate what rapid fire
## adds at close range and their card counts the answers of their two Combat Squads; the
## Intercessors' second shot at one enemy is forecast with Target Elimination and their
## card names the enemy they have marked; Terminators who begin their turn next to a Land
## Raider are shown the longer walk and take it. With "-- shots=DIR" under xvfb it saves
## stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var rapid := int(TacticalBattle.trait_info("rapid_fire").get("pct", 0))
	var within := int(TacticalBattle.trait_info("rapid_fire").get("within", 0))
	var focus := int(TacticalBattle.trait_info("target_elimination").get("pct", 0))
	var more := int(TacticalBattle.trait_info("assault_ramp").get("move", 0))
	var battle := {"context": "field", "seed": 6, "title": "The Space Marines' line",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 20}, {"unit": "intercessors", "count": 30}, {"unit": "land_raider", "count": 1}, {"unit": "terminators", "count": 4}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 300}, {"unit": "nobz", "count": 60}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	tb._waaagh["defender"] = 1000   # no Waaagh! in this battle: the Orks only stand
	var tac := _unit(tb, "tactical_marines")
	var ints := _unit(tb, "intercessors")
	var raider := _unit(tb, "land_raider")
	var term := _unit(tb, "terminators")
	var boyz := _unit(tb, "boyz")
	var nobz := _unit(tb, "nobz")
	tb.obstacles.clear()
	tb.objectives.clear()
	_stand(tb, scene, tac, ints, raider, term, boyz, nobz, within)
	# The Tactical Marines' turn: boltguns at close range.
	await _wait_for(t, scene, tac)
	t._check(scene._awaiting and tb.active()["uid"] == tac["uid"], "the Tactical Marines' turn comes")
	if tb.over or tb.active()["uid"] != tac["uid"]:
		return false
	_stand(tb, scene, tac, ints, raider, term, boyz, nobz, within)
	scene._begin_turn(tac)
	await t._frames(3)
	var card := _text_under(scene._active_card)
	t._check(card.contains(String(TacticalBattle.trait_info("combat_squads")["name"])) or String(scene._active_card.tooltip_text).contains("Combat Squads") or _tips_under(scene._active_card).contains("Combat Squads"), "their card names the Combat Squads")
	t._check(card.contains(String(TacticalBattle.trait_info("rapid_fire")["name"])) or _tips_under(scene._active_card).contains("Rapid fire"), "and rapid fire")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	var words := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and words.contains("Rapid fire: +%d%% within %d hexes" % [rapid, within]) and not words.contains("Charge"), "at %d hexes the plate names rapid fire (%s)" % [within, words.replace("\n", " / ")])
	await t._shot_as("squads_rapid_fire_plan")
	var fc: Dictionary = tb.forecast(tac, boyz, true, tac["cell"])
	var hp := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < hp or tb.over, 6000)
	var dealt := hp - int(boyz["total_hp"])
	t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "the volley deals what the forecast said (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	# Their card counts the two squads' answers.
	Powers.used_strike_back(tac)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(tac["cell"])
	await t._frames(3)
	t._check(not tac["retaliated"] and _text_under(scene._hover_card).contains("Struck back once"), "after one answer their card says Struck back once")
	Powers.used_strike_back(tac)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(tac["cell"])
	await t._frames(3)
	t._check(tac["retaliated"] and _text_under(scene._hover_card).contains("Struck back") and not _text_under(scene._hover_card).contains("Struck back once"), "after the second, Struck back")
	# The Intercessors: the first shot marks the Nobz, the second is forecast with Target Elimination.
	for shot in 2:
		await _wait_for(t, scene, ints)
		if tb.over or tb.active()["uid"] != ints["uid"]:
			t._check(false, "the Intercessors' turn comes")
			return false
		_stand(tb, scene, tac, ints, raider, term, boyz, nobz, within)
		tb._oath["attacker"] = tb.round_no   # no Oath of Moment in the way of the plate's numbers
		scene._begin_turn(ints)
		await t._frames(3)
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(nobz["cell"])
		await t._frames(3)
		plan = scene._plan
		words = String(plan.get("text", ""))
		if shot == 0:
			t._check(String(plan.get("kind", "")) == "shoot" and not words.contains("Target Elimination") and not _text_under(scene._active_card).contains("Marked"), "the Intercessors' first shot at the Nobz is a plain one")
		else:
			t._check(words.contains("Target Elimination: +%d%% at the enemy they fired at last" % focus), "their next shot at the Nobz is forecast with Target Elimination (%s)" % words.replace("\n", " / "))
			t._check(_text_under(scene._active_card).contains("Marked: %s" % nobz["name"]), "and their card names the enemy they have marked")
			scene._hover = Vector2i(-1, -1)
			scene._set_hover(boyz["cell"])
			await t._frames(3)
			t._check(not String(scene._plan.get("text", "")).contains("Target Elimination"), "a shot at the Boyz would gain nothing")
			scene._hover = Vector2i(-1, -1)
			scene._set_hover(nobz["cell"])
			await t._frames(3)
			await t._shot_as("squads_target_elimination_plan")
		fc = tb.forecast(ints, nobz, true, ints["cell"])
		hp = int(nobz["total_hp"])
		scene.click_cell(nobz["cell"])
		await t._until(func(): return int(nobz["total_hp"]) < hp or tb.over, 6000)
		dealt = hp - int(nobz["total_hp"])
		t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]) and int(ints.get("focus", -1)) == int(nobz["uid"]), "shot %d deals what the forecast said (%d in %d-%d) and marks the Nobz" % [shot + 1, dealt, fc["min"], fc["max"]])
		await t._until(func(): return scene._awaiting or tb.over, 6000)
	# Terminators beside the Land Raider: the Assault Ramp.
	await _wait_for(t, scene, term)
	if tb.over or tb.active()["uid"] != term["uid"]:
		t._check(false, "the Terminators' turn comes")
		return false
	_stand(tb, scene, tac, ints, raider, term, boyz, nobz, within)
	scene._begin_turn(term)
	await t._frames(3)
	var walk := int(term["move"])
	t._check(tb.ramp_move(term) == more and _text_under(scene._active_card).contains("%d+%d" % [int(term["speed"]), more]), "next to the Land Raider the Terminators' card says %d+%d" % [int(term["speed"]), more])
	var goal := Vector2i(-1, -1)
	for c in tb.reach(term):
		if Hex.distance(term["cell"], c) == walk + more and (goal.x < 0 or c.x > goal.x):
			goal = c
	t._check(goal.x >= 0, "a hex %d away is within their walk this turn" % (walk + more))
	if goal.x >= 0:
		scene._mouse = scene._cell_pos(goal)
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(goal)
		await t._frames(3)
		t._check(String(scene._plan.get("kind", "")) == "move", "the screen plans the walk there")
		await t._shot_as("squads_assault_ramp")
		scene.click_cell(goal)
		await t._until(func(): return term["cell"] == goal or tb.over, 6000)
		t._check(term["cell"] == goal, "one click: they walk %d hexes" % (walk + more))
		await t._until(func(): return scene._awaiting or tb.over, 6000)
	# Both sides are a person's here, so the Orks only stood: the battle ends when they are gone.
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		for u in [boyz, nobz]:
			tb._auto._apply_damage(u, int(u["total_hp"]))
		scene._pick({"type": "defend"})
	await _end(t, scene, playing)
	return true


## Where this part's units stand: the Boyz at rapid-fire distance before the Tactical
## Marines, the Nobz in the bolt rifles' reach, the Terminators beside the Land Raider.
func _stand(tb: TacticalBattle, scene: Node, tac: Dictionary, ints: Dictionary, raider: Dictionary, term: Dictionary, boyz: Dictionary, nobz: Dictionary, within: int) -> void:
	_put(tb, scene, tac, Vector2i(3, 2))
	_put(tb, scene, boyz, Vector2i(3 + within, 2))
	_put(tb, scene, ints, Vector2i(3, 5))
	_put(tb, scene, nobz, Vector2i(7, 5))
	_put(tb, scene, raider, Vector2i(2, 8))
	_put(tb, scene, term, Vector2i(3, 8))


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
