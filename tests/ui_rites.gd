extends RefCounted
## Part of tests/ui_tactical.gd for decision 0066, on the real battlefield screen: a person's
## Captain stands among his troops, the stack inside his aura's reach is told what the
## aura adds to its shot, the card of each says so, a blow from beyond his reach says it
## goes without, and the shot lands as forecast. With "-- shots=DIR" under xvfb it saves
## stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 6, "title": "Rites of Battle",
		"attacker": {"player": 0, "hero": Balance.typical_hero("captain", 6), "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 20}, {"unit": "scouts", "count": 30}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 300}, {"unit": "gretchin", "count": 20}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var cap: Dictionary = tb._hero("attacker")
	var tacs := _unit(tb, "tactical_marines")
	var scouts := _unit(tb, "scouts")
	var boyz := _unit(tb, "boyz")
	var aura: Dictionary = cap.get("aura", {})
	t._check(not aura.is_empty() and int(aura["pct"]) > 0 and int(aura["reach"]) > 0, "the Captain's presence is an aura (%s)" % str(aura))
	if aura.is_empty():
		return false
	var pct := int(aura["pct"])
	var hexes := int(aura["reach"])
	var title := String(aura["name"])
	# On the Captain's own turn the line says what his presence does.
	var guard := 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == cap["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == cap["uid"], "the Captain's turn comes")
	t._check(_text_under(scene).contains("inside the gilt line") and _text_under(scene).contains("%d%% more damage" % pct), "the line under the field says what his presence does")
	t._check(_text_under(scene._active_card).contains("%s +%d%%" % [title, pct]), "his card names the aura (%s +%d%%)" % [title, pct])
	# Then his troops' turn: the Tactical Marines.
	guard = 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == tacs["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == tacs["uid"], "the Tactical Marines' turn comes")
	if tb.over or tb.active()["uid"] != tacs["uid"]:
		return false
	# Stand them at the edge of his reach on bare ground, the Scouts beyond it, the Boyz in
	# the bolters' reach.
	tb.obstacles.clear()
	tb.objectives.clear()
	_put(tb, scene, cap, Vector2i(2, 4))
	_put(tb, scene, tacs, Vector2i(2 + hexes, 4))
	_put(tb, scene, scouts, Vector2i(3 + hexes, 1))
	_put(tb, scene, boyz, Vector2i(2 + hexes + 4, 4))
	scene._begin_turn(tacs)
	await t._frames(3)
	t._check(int(tacs.get("aura_pct", 0)) == pct and int(scouts.get("aura_pct", 0)) == 0, "the Marines stand inside his reach, the Scouts beyond it")
	t._check(_text_under(scene._active_card).contains("%s +%d%%" % [title, pct]) and _text_under(scene._active_card).contains("Close quarters"), "the Marines' card says what he gives them, and Close quarters")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "shoot" and String(plan.get("text", "")).contains("%s: +%d%%" % [title, pct]), "over the Boyz, the forecast says what the aura adds (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("rites_plan")
	scene._set_hover(scouts["cell"])
	await t._frames(2)
	t._check(not _text_under(scene._hover_card).contains(title), "the Scouts' card says nothing of it")
	var far: Dictionary = tb.forecast(tacs, boyz, true, Vector2i(2 + hexes + 1, 4))
	t._check(scene._forecast_words(far, boyz, true, tb.range_of(tacs)).contains("Beyond its hero's reach: no %s" % title), "a blow from beyond his reach says it goes without")
	# The shot lands as forecast.
	var fc: Dictionary = tb.forecast(tacs, boyz, true, tacs["cell"])
	var hp := int(boyz["total_hp"])
	scene._set_hover(boyz["cell"])
	await t._frames(2)
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < hp or tb.over, 6000)
	var dealt := hp - int(boyz["total_hp"])
	t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "the shot deals what the forecast said (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	await t._shot_as("rites_after")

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
