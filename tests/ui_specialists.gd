extends RefCounted
## Part of tests/ui_tactical.gd for decision 0068, on the real battlefield screen: a
## person's Chosen in a fight are offered their walk out of it, F has them strike
## instead, and a click sends them out to fire; the Havocs' card says their guns reach
## the whole field, and their second shot at Hellblasters is told of the fallen's last
## shot. Then a person's Scouts stand before their line as the battle opens and the
## Assault Intercessors' plate says Shock Assault at an objective. With "-- shots=DIR"
## under xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 6, "title": "Chosen Marauders",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "chosen", "count": 8}, {"unit": "havocs", "count": 20}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 30}, {"unit": "hellblasters", "count": 6}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var chosen := _unit(tb, "chosen")
	var havocs := _unit(tb, "havocs")
	var boyz := _unit(tb, "boyz")
	var hb := _unit(tb, "hellblasters")
	await _wait_for(t, scene, chosen)
	t._check(scene._awaiting and tb.active()["uid"] == chosen["uid"], "the Chosen's turn comes")
	if tb.over or tb.active()["uid"] != chosen["uid"]:
		return false
	# The Boyz are upon the Chosen; the Havocs and the Hellblasters face each other far off.
	var spot := _open_ground(tb)
	t._check(not spot.is_empty(), "the field has open ground for the fight")
	if spot.is_empty():
		return false
	_put(tb, scene, havocs, Vector2i(0, 0))
	_put(tb, scene, hb, Vector2i(12, 0))
	_put(tb, scene, chosen, spot[0])
	_put(tb, scene, boyz, spot[1])
	scene._begin_turn(chosen)
	await t._frames(3)
	t._check(tb.engaged(chosen) and _text_under(scene).contains("Chosen Marauders") and _text_under(scene).contains("walk out of the fight and fire"), "the line under the field tells of their walk out of the fight")
	t._check(_text_under(scene._active_card).contains("Chosen Marauders"), "their card names it")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "shoot" and plan.has("from") and String(plan.get("text", "")).contains("Walks out of the fight, then fires"), "hovering the Boyz beside them plans the walk out and the shot (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("marauders_plan")
	_key(scene, KEY_F)
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "attack", "F plans a blow hand to hand instead (%s)" % String(scene._plan.get("kind", "")))
	_key(scene, KEY_F)
	await t._frames(2)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "shoot" and plan.has("from"), "and F again the walk out")
	# A person with the mouse has a button for it (decision 0076).
	var strike: Button = scene._buttons["strike"]
	t._check(strike.visible and strike.text == "Strike  [F]", "the Strike button is offered to the Chosen in a fight (%s)" % strike.text)
	strike.pressed.emit()
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "attack" and strike.text == "Fire  [F]", "the button plans the blow and then offers the shot (%s)" % strike.text)
	strike.pressed.emit()
	await t._frames(2)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "shoot" and plan.has("from") and strike.text == "Strike  [F]", "and pressed again the walk out")
	var from: Vector2i = plan.get("from", chosen["cell"])
	var hp := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < hp or tb.over, 6000)
	t._check(chosen["cell"] == from and not tb.engaged(chosen) and int(boyz["total_hp"]) < hp, "a click sends them out of the fight, and they fire")
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("marauders_fire")
	# The Havocs: braced guns, and Hellblasters who have already answered a shot this round.
	await _wait_for(t, scene, havocs)
	t._check(scene._awaiting and tb.active()["uid"] == havocs["uid"], "the Havocs' turn comes")
	if tb.over or tb.active()["uid"] != havocs["uid"] or hb["total_hp"] <= 0:
		return false
	_put(tb, scene, boyz, Vector2i(6, 8))
	_put(tb, scene, havocs, Vector2i(0, 0))
	_put(tb, scene, hb, Vector2i(12, 0))
	hb["retaliated"] = true
	scene._begin_turn(havocs)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains("Reach: the whole field") and _text_under(scene._active_card).contains("Long range"), "the Havocs' card says their guns reach the whole field")
	t._check(Hex.distance(havocs["cell"], hb["cell"]) > tb.range_of(havocs) and tb.sees(havocs["cell"], hb["cell"]), "the Hellblasters stand in sight, beyond the heavy weapons' reach")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(hb["cell"])
	await t._frames(3)
	var words := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "shoot" and not words.contains("beyond its weapon's reach"), "their shot across the field is a whole one (%s)" % words.replace("\n", " / "))
	t._check(words.contains("For the Chapter!: its fallen fire as they drop") and not words.contains("No blow in return"), "and the plate warns of the Hellblasters' last shot")
	await t._shot_as("for_the_chapter_plan")
	var mine := int(havocs["total_hp"])
	var theirs := int(hb["total_hp"])
	scene.click_cell(hb["cell"])
	await t._until(func(): return int(hb["total_hp"]) < theirs or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	t._check(int(hb["total_hp"]) < theirs and int(havocs["total_hp"]) < mine, "the Havocs' shot fells Hellblasters, and the fallen fire back (%d lost)" % (mine - int(havocs["total_hp"])))
	if not tb.over:
		t._press("Automate")
		await t._frames(1)
		t._press("Finish now")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	t._check(t._press("Continue  [Space]"), "the battle ends with Continue")
	await t._until(func(): return playing[0], 600)
	t._check(playing[0] and scene.result.has("winner"), "the battle screen closes with a result")
	scene.queue_free()
	await t._frames(3)
	return await _marines(t)


## Scouts before the line, and a Shock Assault at the objective.
func _marines(t) -> bool:
	var ahead := int(TacticalBattle.trait_info("infiltrate").get("ahead", 0))
	var pct := int(TacticalBattle.trait_info("shock_assault").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Specialists of the line",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "scouts", "count": 20}, {"unit": "assault_intercessors", "count": 12}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	var scouts := _unit(tb, "scouts")
	var ai := _unit(tb, "assault_intercessors")
	var boyz := _unit(tb, "boyz")
	var grots := _unit(tb, "gretchin")
	t._check(tb.round_no == 1 and scouts["cell"].x == tb.deploy_in() + 1 + ahead and scene._tok_of(scouts).cell == scouts["cell"], "the Scouts stand %d columns before their line as the battle opens (column %d)" % [ahead, scouts["cell"].x])
	await t._shot_as("infiltrators_open")
	await _wait_for(t, scene, scouts)
	if scene._awaiting and tb.active()["uid"] == scouts["uid"]:
		t._check(_text_under(scene._active_card).contains("Infiltrators"), "their card names it")
	await _wait_for(t, scene, ai)
	t._check(scene._awaiting and tb.active()["uid"] == ai["uid"], "the Assault Intercessors' turn comes")
	if tb.over or tb.active()["uid"] != ai["uid"] or tb.objectives.is_empty():
		return false
	# The Boyz on the ground worth holding, the Assault Intercessors two hexes from them.
	var obj: Vector2i = tb.objectives.keys()[0]
	_put(tb, scene, grots, Vector2i(12, 8))
	_put(tb, scene, scouts, Vector2i(1, 8))
	_put(tb, scene, boyz, obj)
	_put(tb, scene, ai, Vector2i(obj.x - 3, obj.y))
	tb.objectives[obj] = "defender"
	scene._begin_turn(ai)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains("Shock Assault"), "the Assault Intercessors' card names their Shock Assault")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var words := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "attack" and words.contains("Shock Assault: +%d%% at the objective" % pct), "a blow at the Boyz on the objective is planned as a Shock Assault (%s)" % words.replace("\n", " / "))
	await t._shot_as("shock_assault_plan")
	var hp := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < hp or tb.over, 6000)
	t._check(int(boyz["total_hp"]) < hp, "and a click strikes it")
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("shock_assault_lands")
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	if not tb.over:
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


func _key(scene: Node, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	scene._unhandled_input(ev)


## Lets our other units hold until it is `u`'s turn (or the battle ends, or `u` falls).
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


## [a hex for the Chosen, the hex beside it for the Boyz]: in the middle rows, with free
## hexes behind the Chosen to walk out to. [] if the field has no such place.
func _open_ground(tb: TacticalBattle) -> Array:
	for y in [4, 3, 5, 2, 6]:
		for x in [4, 3, 5]:
			var a := Vector2i(x, y)
			var b := Vector2i(x + 1, y)
			if tb.obstacles.has(a) or tb.obstacles.has(b) or tb.objectives.has(a) or tb.objectives.has(b):
				continue
			if not tb.unit_at(a).is_empty() or not tb.unit_at(b).is_empty():
				continue
			var clear := 0
			for nb in Hex.neighbors(a):
				if tb.is_free(nb):
					clear += 1
			if clear >= 4:
				return [a, b]
	return []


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
