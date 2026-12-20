extends RefCounted
## Part of tests/ui_tactical.gd for decision 0067, on the real battlefield screen: a
## person's Terminators are told of their Teleport strike, a hex far beyond their walk
## plans it, a click sends them there, and it is spent; then a person's Exorcist fires
## over a ruin at troops the Retributors beside it cannot see, the plate says indirect
## fire, and nothing comes back. With "-- shots=DIR" under xvfb it saves stills. `t` is
## ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var keep := int(TacticalBattle.trait_info("teleport").get("keep", 0))
	var battle := {"context": "field", "seed": 6, "title": "Teleport strike",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "terminators", "count": 8}, {"unit": "tactical_marines", "count": 20}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "havocs", "count": 12}, {"unit": "cultists", "count": 60}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var term := _unit(tb, "terminators")
	var tacs := _unit(tb, "tactical_marines")
	var havocs := _unit(tb, "havocs")
	var cult := _unit(tb, "cultists")
	var guard := 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == term["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == term["uid"], "the Terminators' turn comes")
	if tb.over or tb.active()["uid"] != term["uid"]:
		return false
	# The Terminators at their edge, the Havocs at the far one.
	_put(tb, scene, term, Vector2i(1, 4))
	_put(tb, scene, tacs, Vector2i(1, 6))
	_put(tb, scene, havocs, Vector2i(11, 4))
	_put(tb, scene, cult, Vector2i(11, 7))
	scene._begin_turn(term)
	await t._frames(3)
	t._check(not scene._tele.is_empty() and _text_under(scene).contains("Teleport strike") and _text_under(scene).contains("at least %d hexes from every enemy" % keep), "the line under the field tells of the Teleport strike")
	t._check(_text_under(scene._active_card).contains("Teleport strike"), "their card names it")
	# The marked hex nearest the Havocs, as near as the rule lets them land.
	var land := Vector2i(-1, -1)
	for c in scene._tele:
		if Hex.distance(c, havocs["cell"]) == keep and (land.x < 0 or absi(c.y - 4) < absi(land.y - 4)):
			land = c
	t._check(land.x >= 0 and not scene._reach.has(land), "a hex %d from the Havocs, far beyond their walk, is marked (%s)" % [keep, str(land)])
	t._check(scene._tele.keys().all(func(c): return tb.is_free(c)), "no mark lies on wreckage or on troops")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(land)
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "teleport" and String(plan.get("head", "")) == "Teleport strike" and String(plan.get("text", "")).contains("Once a battle"), "hovering it plans the teleport (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	scene._set_hover(Vector2i(10, 4))
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "" and not scene._tele.has(Vector2i(10, 4)), "a hex next to the Havocs does not")
	scene._set_hover(land)
	await t._frames(2)
	await t._shot_as("teleport_plan")
	scene.click_cell(land)
	await t._until(func(): return term["cell"] == land, 3000)
	t._check(term["cell"] == land and term["teleported"], "a click sends them there")
	if t.shots_dir != "":
		await t._frames(9)
		await t._shot_as("teleport_arrives")
	await _wait_for(t, scene, term)
	if not tb.over and term["total_hp"] > 0:
		t._check(scene._tele.is_empty() and not _text_under(scene).contains("at least %d hexes from every enemy" % keep), "next round the teleport is spent, and nothing offers it")
		await t._shot_as("teleport_after")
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
	return await _indirect(t)


## The Exorcist fires over a ruin.
func _indirect(t) -> bool:
	var pct := int(TacticalBattle.trait_info("indirect").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Indirect fire",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "exorcist", "count": 2}, {"unit": "retributors", "count": 6}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "havocs", "count": 12}, {"unit": "cultists", "count": 60}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	var organ := _unit(tb, "exorcist")
	var heavy := _unit(tb, "retributors")
	var havocs := _unit(tb, "havocs")
	var cult := _unit(tb, "cultists")
	var guard := 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == heavy["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == heavy["uid"], "the Retributors' turn comes")
	if tb.over or tb.active()["uid"] != heavy["uid"]:
		return false
	# Something tall on the field stands between our guns and the Havocs: the Exorcist and
	# the Retributors side by side, the Havocs beyond the wreck or ruin, the Cultists far off.
	_put(tb, scene, cult, Vector2i(12, 0))
	_put(tb, scene, organ, Vector2i(0, 8))
	_put(tb, scene, heavy, Vector2i(0, 7))
	_put(tb, scene, havocs, Vector2i(12, 8))
	var spot := _behind_something_tall(tb)
	t._check(not spot.is_empty(), "the field has a wreck or a ruin to fire over")
	if spot.is_empty():
		return false
	_put(tb, scene, organ, spot[0])
	_put(tb, scene, heavy, spot[1])
	_put(tb, scene, havocs, spot[2])
	scene._begin_turn(heavy)
	await t._frames(3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(havocs["cell"])
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "" and String(scene._plan.get("head", "")) == "Out of sight", "the Retributors cannot shoot the Havocs behind the ruin")
	scene._pick({"type": "defend"})
	await _wait_for(t, scene, organ)
	t._check(scene._awaiting and tb.active()["uid"] == organ["uid"], "the Exorcist's turn comes")
	if tb.over or tb.active()["uid"] != organ["uid"]:
		return false
	_put(tb, scene, organ, spot[0])
	_put(tb, scene, heavy, spot[1])
	_put(tb, scene, havocs, spot[2])
	_put(tb, scene, cult, Vector2i(12, 0))
	scene._begin_turn(organ)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains("Indirect fire"), "the Exorcist's card names its indirect fire")
	t._check(not tb.sees(organ["cell"], havocs["cell"]), "the ruin hides the Havocs from it")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(havocs["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	var words := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and words.contains("%d%%: indirect fire at troops it cannot see" % pct) and words.contains("No fire in return: it does not see them"), "and yet it may fire: the plate says indirect fire, and no fire in return (%s)" % words.replace("\n", " / "))
	await t._shot_as("indirect_plan")
	var fc: Dictionary = tb.forecast(organ, havocs, true, organ["cell"])
	var hp := int(havocs["total_hp"])
	var mine := int(organ["total_hp"])
	scene.click_cell(havocs["cell"])
	await t._until(func(): return int(havocs["total_hp"]) < hp or tb.over, 6000)
	var dealt := hp - int(havocs["total_hp"])
	t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]) and int(organ["total_hp"]) == mine, "the missiles deal what the forecast said and nothing comes back (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("indirect_fires")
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


## [a hex for the Exorcist, one beside it for the Retributors, one for the Havocs]: free
## hexes with something tall on the straight line from each of ours to the Havocs', the
## Havocs within the Exorcist's reach. [] if the field has no such place.
func _behind_something_tall(tb: TacticalBattle) -> Array:
	for bx in range(8, tb.cols):
		for by in tb.rows:
			var b := Vector2i(bx, by)
			if not tb.is_free(b):
				continue
			for ax in range(1, 5):
				for ay in tb.rows:
					var a := Vector2i(ax, ay)
					if not tb.is_free(a) or Hex.distance(a, b) > 7 or tb.sees(a, b):
						continue
					for nb in Hex.neighbors(a):
						if nb != b and tb.is_free(nb) and nb.x <= a.x and not tb.sees(nb, b):
							return [a, nb, b]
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
