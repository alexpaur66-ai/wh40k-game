extends RefCounted
## Part of tests/ui_tactical.gd for decision 0074, on the real battlefield screen: a person's
## Canoness stands among her Sisters, her card and the line under the field name her Rod
## of Office and her Null Rod, the stack inside her reach is told what the Rod adds to its
## shot, the plate of an enemy psyker's warp blast says what the Null Rod turns aside,
## and the shot lands as forecast. With "-- shots=DIR" under xvfb it saves stills. `t` is
## ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 6, "title": "Rod of Office and Null Rod",
		"attacker": {"player": 0, "hero": Balance.typical_hero("canoness", 6), "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 40}, {"unit": "retributors", "count": 6}]},
		"defender": {"player": 1, "hero": Balance.typical_hero("weirdboy", 6), "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 300}, {"unit": "gretchin", "count": 20}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var can: Dictionary = tb._hero("attacker")
	var weird: Dictionary = tb._hero("defender")
	var sisters := _unit(tb, "battle_sisters")
	var rets := _unit(tb, "retributors")
	var boyz := _unit(tb, "boyz")
	var aura: Dictionary = can.get("aura", {})
	t._check(not aura.is_empty() and int(aura.get("pct", 0)) > 0 and int(aura.get("null", 0)) > 0 and int(aura.get("reach", 0)) > 0, "the Canoness's presence is an aura that adds damage and turns the warp aside (%s)" % str(aura))
	if aura.is_empty():
		return false
	var pct := int(aura["pct"])
	var nulled := int(aura["null"])
	var hexes := int(aura["reach"])
	var rod := String(aura["name"])
	var null_rod := String(aura["null_name"])
	# On the Canoness's own turn the line says what her presence does.
	var guard := 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == can["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == can["uid"], "the Canoness's turn comes")
	var under := _text_under(scene)
	t._check(under.contains("inside the gilt line") and under.contains("%d%% more damage" % pct), "the line under the field says what her %s does" % rod)
	t._check(under.contains(null_rod) and under.contains("take %d%% less harm from powers and warp blasts" % nulled) and under.contains("as does it among them"), "and what her %s turns aside" % null_rod)
	t._check(_text_under(scene._active_card).contains("%s +%d%%" % [rod, pct]) and _text_under(scene._active_card).contains("%s %d%%" % [null_rod, nulled]), "her card names both (%s +%d%%, %s %d%%)" % [rod, pct, null_rod, nulled])
	await t._shot_as("rod_canoness")
	# Then her troops' turn: the Battle Sisters.
	guard = 0
	while not tb.over and guard < 12 and not (scene._awaiting and tb.active()["uid"] == sisters["uid"]):
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._until(func(): return scene._awaiting or tb.over, 3000)
	t._check(scene._awaiting and tb.active()["uid"] == sisters["uid"], "the Battle Sisters' turn comes")
	if tb.over or tb.active()["uid"] != sisters["uid"]:
		return false
	# Stand them at the edge of her reach on bare ground, the Retributors beyond it, the
	# Boyz in the bolters' reach.
	tb.obstacles.clear()
	tb.objectives.clear()
	_put(tb, scene, can, Vector2i(2, 4))
	_put(tb, scene, sisters, Vector2i(2 + hexes, 4))
	_put(tb, scene, rets, Vector2i(3 + hexes, 1))
	_put(tb, scene, boyz, Vector2i(2 + hexes + 4, 4))
	scene._begin_turn(sisters)
	await t._frames(3)
	t._check(int(sisters.get("aura_pct", 0)) == pct and int(sisters.get("aura_null_pct", 0)) == nulled and int(rets.get("aura_pct", 0)) == 0 and int(rets.get("aura_null_pct", 0)) == 0, "the Sisters stand inside her reach, the Retributors beyond it")
	t._check(_text_under(scene._active_card).contains("%s +%d%%" % [rod, pct]) and _text_under(scene._active_card).contains("%s %d%%" % [null_rod, nulled]), "the Sisters' card says what she gives them")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "shoot" and String(plan.get("text", "")).contains("%s: +%d%%" % [rod, pct]), "over the Boyz, the forecast says what the %s adds (%s)" % [rod, String(plan.get("text", "")).replace("\n", " / ")])
	await t._shot_as("rod_plan")
	scene._set_hover(rets["cell"])
	await t._frames(2)
	t._check(not _text_under(scene._hover_card).contains(rod) and not _text_under(scene._hover_card).contains(null_rod), "the Retributors' card says nothing of either")
	# The plate of the Weirdboy's warp blast says what the Null Rod turns aside.
	var blast := {}
	for ab in tb.abilities(weird):
		if String(ab["id"]) == TacticalBattle.WARP_BLAST:
			blast = ab
	t._check(not blast.is_empty(), "the Weirdboy has his warp blast")
	if not blast.is_empty():
		var words: String = scene._power_words(weird, blast, sisters)
		var bare: String = scene._power_words(weird, blast, rets)
		t._check(words.contains("%s: powers take %d%% less from it" % [null_rod, nulled]) and not bare.contains(null_rod), "the plate of his blast says what the %s turns aside near her, and nothing beyond her reach (%s)" % [null_rod, words.replace("\n", " / ")])
	# The shot lands as forecast.
	var fc: Dictionary = tb.forecast(sisters, boyz, true, sisters["cell"])
	var hp := int(boyz["total_hp"])
	scene._set_hover(boyz["cell"])
	await t._frames(2)
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < hp or tb.over, 6000)
	var dealt := hp - int(boyz["total_hp"])
	t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "the shot deals what the forecast said (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	await t._shot_as("rod_after")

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
