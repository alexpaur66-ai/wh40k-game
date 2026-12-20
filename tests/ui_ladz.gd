extends RefCounted
## Part of tests/ui_tactical.gd for decision 0077, on the real battlefield screen: three
## troops with a rule of their own. A person's Chaos Space Marines are told under the
## field how seldom the warp takes its toll under their Chaos Icon, where the Havocs
## are told the pact's ordinary price; the plate over the Warboss's Nobz and their card
## say what Da Boss' Ladz wards off them, and the shot lands as forecast. Then a
## person's Boyz are told what the ground is worth in their hands, on free ground and
## on ground the Nobz took, and take it. With "-- shots=DIR" under xvfb it saves stills.
## `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var fail := int(TacticalBattle.trait_info("dark_pact").get("fail_pct", 0))
	var ward := int(TacticalBattle.trait_info("da_boss_ladz").get("ward_pct", 0))
	var ladz := String(TacticalBattle.trait_info("da_boss_ladz").get("name", ""))
	var battle := {"context": "field", "seed": 6, "title": "The Chaos Icon and Da Boss' Ladz",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "chaos_marines", "count": 30}, {"unit": "havocs", "count": 10}]},
		"defender": {"player": 1, "hero": Balance.typical_hero("warboss", 6), "defense_bonus": 0,
			"stacks": [{"unit": "nobz", "count": 14}, {"unit": "boyz", "count": 60}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var csm := _unit(tb, "chaos_marines")
	var hav := _unit(tb, "havocs")
	var nobz := _unit(tb, "nobz")
	var boyz := _unit(tb, "boyz")
	var boss: Dictionary = tb._hero("defender")
	var icon := tb.pact_fail(csm)
	t._check(icon > 0 and icon < fail and tb.pact_fail(hav) == fail, "the Chaos Space Marines' pact fails %d times in 100, the Havocs' %d" % [icon, fail])
	t._check(int(nobz.get("lead_ward_pct", 0)) == ward and ward > 0 and int(boyz.get("lead_ward_pct", 0)) == 0, "the Warboss's Nobz are warded %d%%, his Boyz are not" % ward)
	# The Havocs' turn: the pact's ordinary price.
	await _wait_for(t, scene, hav)
	t._check(scene._awaiting and tb.active()["uid"] == hav["uid"], "the Havocs' turn comes")
	t._check(_text_under(scene).contains("%d times in 100" % fail), "the line under the field names the Havocs' price (%d in 100)" % fail)
	scene._pick({"type": "defend"})
	# The Chaos Space Marines' turn: bare ground, the Nobz in the bolters' reach.
	await _wait_for(t, scene, csm)
	t._check(scene._awaiting and tb.active()["uid"] == csm["uid"], "the Chaos Space Marines' turn comes")
	if tb.over or tb.active()["uid"] != csm["uid"]:
		return false
	tb.obstacles.clear()
	tb.objectives.clear()
	_put(tb, scene, csm, Vector2i(3, 4))
	_put(tb, scene, hav, Vector2i(1, 1))
	_put(tb, scene, nobz, Vector2i(7, 4))
	_put(tb, scene, boyz, Vector2i(11, 7))
	_put(tb, scene, boss, Vector2i(12, 1))
	scene._begin_turn(csm)
	await t._frames(3)
	var under := _text_under(scene)
	t._check(under.contains("P: make a dark pact") and under.contains("%d times in 100" % icon) and not under.contains("%d times in 100" % fail), "the line under the field names theirs (%d in 100)" % icon)
	t._check(_text_under(scene._active_card).contains(String(TacticalBattle.trait_info("chaos_icon")["name"])), "their card names the Chaos Icon")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(nobz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	var words := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and words.contains("%s: it takes %d%% less" % [ladz, ward]), "over the Nobz, the plate says what %s wards off (%s)" % [ladz, words.replace("\n", " / ")])
	t._check(_text_under(scene._hover_card).contains("Warded %d%%" % ward) and _text_under(scene._hover_card).contains(ladz), "the Nobz' card says Warded %d%% and names the rule" % ward)
	await t._shot_as("ladz_plan")
	var fc: Dictionary = tb.forecast(csm, nobz, true, csm["cell"])
	var hp := int(nobz["total_hp"])
	scene.click_cell(nobz["cell"])
	await t._until(func(): return int(nobz["total_hp"]) < hp or tb.over, 6000)
	var dealt := hp - int(nobz["total_hp"])
	t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]), "the shot deals what the forecast said (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	# The Warboss falls: the ward is gone from the card and the plate.
	if not tb.over and scene._awaiting:
		tb._auto._apply_damage(boss, int(boss["total_hp"]))
		tb._refresh_auras()
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(nobz["cell"])
		await t._frames(3)
		t._check(int(nobz.get("lead_ward_pct", 0)) == 0 and not _text_under(scene._hover_card).contains("Warded"), "with the Warboss dead the Nobz' card says nothing of a ward")
	await _end(t, scene, playing)

	# A person's Boyz and the ground worth holding.
	var per := int(tb.rule("hold_pct", 0))
	var bitz := int(TacticalBattle.trait_info("good_bitz").get("pct", 0))
	var battle2 := {"context": "field", "seed": 6, "title": "Get Da Good Bitz",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "nobz", "count": 10}, {"unit": "boyz", "count": 60}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 20}]}}
	scene = t._open(battle2, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	playing = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	tb = scene.tb
	nobz = _unit(tb, "nobz")
	boyz = _unit(tb, "boyz")
	var tac := _unit(tb, "tactical_marines")
	var centre := Vector2i(tb.cols / 2, tb.rows / 2)
	t._check(tb.objectives.has(centre) and bitz > per, "a standard stands in the centre; in the Boyz' hands it is worth %d%%, not %d%%" % [bitz, per])
	await _wait_for(t, scene, nobz)
	if tb.over or tb.active()["uid"] != nobz["uid"]:
		t._check(false, "the Nobz' turn comes")
		return false
	tb.obstacles.clear()
	_put(tb, scene, nobz, centre + Vector2i(-2, 0))
	_put(tb, scene, boyz, centre + Vector2i(-2, 2))
	_put(tb, scene, tac, Vector2i(tb.cols - 1, 0))
	scene._begin_turn(nobz)
	await t._frames(3)
	scene._mouse = scene._cell_pos(centre)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(centre)
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("head", "")) == "Ground worth holding" and String(plan.get("text", "")).contains("%d%% harder" % per) and not String(plan.get("text", "")).contains("Good Bitz"), "for the Nobz the plan over the standard says %d%%" % per)
	scene.click_cell(centre)
	await t._until(func(): return String(tb.objectives[centre]) == "attacker" or tb.over, 6000)
	t._check(tb.held_pct("attacker") == per, "the Nobz take it for %d%%" % per)
	await _wait_for(t, scene, boyz)
	if tb.over or tb.active()["uid"] != boyz["uid"]:
		t._check(false, "the Boyz' turn comes")
		return false
	# The Nobz walk on; the Boyz are offered the ground their side holds already.
	_put(tb, scene, nobz, centre + Vector2i(-1, -1))
	_put(tb, scene, boyz, centre + Vector2i(-2, 0))
	scene._begin_turn(boyz)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains(String(TacticalBattle.trait_info("good_bitz")["name"])), "the Boyz' card names Get Da Good Bitz")
	scene._mouse = scene._cell_pos(centre)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(centre)
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "move" and String(plan.get("head", "")) == "Get Da Good Bitz" and String(plan.get("text", "")).contains("for %d%%" % per) and String(plan.get("text", "")).contains("%d%% from the next round" % bitz),
		"over ground the Orks hold, the Boyz' plan says what they would make it worth (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("ladz_good_bitz_plan")
	scene.click_cell(centre)
	await t._until(func(): return tb.held_pct("attacker") == bitz or tb.over, 6000)
	t._check(tb.held_pct("attacker") == bitz and tb.held("attacker") == 1, "one click: the ground is worth %d%% to the Orks" % bitz)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	await t._shot_as("ladz_good_bitz_taken")
	await _end(t, scene, playing)
	return true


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
