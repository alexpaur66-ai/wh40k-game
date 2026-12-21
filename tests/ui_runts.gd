extends RefCounted
## Part of tests/ui_tactical.gd for decision 0079, on the real battlefield screen: four
## more Ork troops with a rule of their own. A person's Gretchin beside ground the Boyz
## hold are told Scavenging on their card, and when the next round begins the Warboss
## has his points back; Stormboyz beside an enemy are shown that a hop to another hex
## next to it is a charge (Full Throttle); a Deff Dread's charge is forecast with what
## its pistons ram home; the Killa Kans' shot names their die. With "-- shots=DIR" under
## xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var loot := TacticalBattle.trait_info("thievin_scavengers")
	var trip := TacticalBattle.trait_info("shooty_power_trip")
	var chance := int(loot.get("chance", 0))
	var points := int(loot.get("points", 0))
	var harm := int(trip.get("harm", 0))
	var more := int(trip.get("more", 0))
	var d: Array = TacticalBattle.trait_info("piston_brutality").get("damage", [0, 0])
	var battle := {"context": "field", "seed": 6, "title": "Runts and machines",
		"attacker": {"player": 0, "hero": Balance.typical_hero("warboss", 6), "defense_bonus": 0,
			"stacks": [{"unit": "gretchin", "count": 60}, {"unit": "boyz", "count": 40}, {"unit": "stormboyz", "count": 120}, {"unit": "deff_dread", "count": 2}, {"unit": "killa_kans", "count": 6}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "terminators", "count": 8}, {"unit": "possessed", "count": 12}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	tb._waaagh["attacker"] = 1000   # no Waaagh! in the way of the plate's numbers
	var grots := _unit(tb, "gretchin")
	var boyz := _unit(tb, "boyz")
	var storm := _unit(tb, "stormboyz")
	var dread := _unit(tb, "deff_dread")
	var kans := _unit(tb, "killa_kans")
	var term := _unit(tb, "terminators")
	var poss := _unit(tb, "possessed")
	var boss: Dictionary = {}
	for u in tb.sides["attacker"]:
		if u["is_hero"]:
			boss = u
	tb.obstacles.clear()
	var mid := Vector2i(tb.cols / 2, tb.rows / 2)
	t._check(tb.objectives.has(mid) and not boss.is_empty() and int(boss.get("pp_max", 0)) > points, "the field has its objective and the Warboss his pool")
	if not tb.objectives.has(mid) or boss.is_empty():
		return false
	_stand(tb, scene, mid, grots, boyz, storm, dread, kans, term, poss, boss)
	tb.objectives[mid] = "attacker"
	tb.ground_pct[mid] = tb.ground_worth(boyz)
	scene._objectives[mid] = "attacker"

	# The Stormboyz, fastest on the field: beside the Possessed, a hop is a charge.
	await _wait_for(t, scene, storm)
	t._check(scene._awaiting and tb.active()["uid"] == storm["uid"], "the Stormboyz' turn comes")
	if tb.over or tb.active()["uid"] != storm["uid"]:
		return false
	_stand(tb, scene, mid, grots, boyz, storm, dread, kans, term, poss, boss)
	scene._begin_turn(storm)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains("Full Throttle") or _tips_under(scene._active_card).contains("Full Throttle"), "their card names Full Throttle")
	# From where they stand: no charge.
	scene._mouse = scene._cell_pos(poss["cell"]) + Vector2(-scene._hex * 0.4, 0.0)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(poss["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "attack" and plan.get("from", storm["cell"]) == storm["cell"] and not String(plan.get("text", "")).contains("Full Throttle"), "a blow from where they stand is no charge (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	# From the far side of the enemy: a hop, and a charge.
	scene._mouse = scene._cell_pos(poss["cell"]) + Vector2(scene._hex * 0.4, 0.0)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(poss["cell"])
	await t._frames(3)
	plan = scene._plan
	var words := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "attack" and plan.has("from") and plan["from"] != storm["cell"] and Hex.distance(storm["cell"], plan["from"]) < int(tb.rule("charge_min", 3)), "aimed from the enemy's far side they plan a short hop")
	t._check(words.contains("Full Throttle: a charge after any leap: +%d%%" % int(tb.rule("charge_pct", 0))), "and the plate calls it a charge by Full Throttle (%s)" % words.replace("\n", " / "))
	await t._shot_as("runts_full_throttle_plan")
	if String(plan.get("kind", "")) == "attack" and plan.has("from"):
		var from: Vector2i = plan["from"]
		var fc: Dictionary = tb.forecast(storm, poss, false, from)
		var hp := int(poss["total_hp"])
		scene.click_cell(poss["cell"])
		await t._until(func(): return int(poss["total_hp"]) < hp or tb.over, 6000)
		var dealt := hp - int(poss["total_hp"])
		t._check(dealt >= int(fc["min"]) and dealt <= int(fc["max"]) and storm["cell"] == from, "the blow after the hop deals what the forecast said (%d in %d-%d)" % [dealt, fc["min"], fc["max"]])
		await t._until(func(): return scene._awaiting or tb.over, 6000)

	# The Gretchin beside the ground the Boyz hold.
	await _wait_for(t, scene, grots)
	if tb.over or tb.active()["uid"] != grots["uid"]:
		t._check(false, "the Gretchin's turn comes")
		return false
	_stand(tb, scene, mid, grots, boyz, storm, dread, kans, term, poss, boss, false)
	scene._begin_turn(grots)
	await t._frames(3)
	t._check(tb.scavenging(grots) and _text_under(scene._active_card).contains("Scavenging"), "beside ground their side holds the Gretchin's card says Scavenging")
	t._check(_tips_under(scene._active_card).contains("%d times in 100 their hero gets %d points" % [chance, points]), "and its tooltip has the data's numbers")
	await t._shot_as("runts_scavenging_card")

	# The Deff Dread: a charge with its pistons.
	await _wait_for(t, scene, dread)
	if tb.over or tb.active()["uid"] != dread["uid"]:
		t._check(false, "the Deff Dread's turn comes")
		return false
	_stand(tb, scene, mid, grots, boyz, storm, dread, kans, term, poss, boss, false)
	scene._begin_turn(dread)
	await t._frames(3)
	scene._reach = tb.reach(dread)
	scene._mouse = scene._cell_pos(term["cell"]) + Vector2(-scene._hex * 0.4, 0.0)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(term["cell"])
	await t._frames(3)
	plan = scene._plan
	words = String(plan.get("text", ""))
	var n := int(dread["count"])
	t._check(String(plan.get("kind", "")) == "attack" and plan.has("from") and tb._steps(dread, plan["from"]) >= tb.charge_run(dread), "the Deff Dread plans a charge")
	t._check(words.contains("Piston-driven Brutality: %s of it no armour turns" % scene._range_words(n * int(d[0]), n * int(d[1]))) and words.contains("Charge: +"), "and the plate names what its pistons ram home (%s)" % words.replace("\n", " / "))
	await t._shot_as("runts_piston_brutality_plan")
	if String(plan.get("kind", "")) == "attack" and plan.has("from"):
		var fc2: Dictionary = tb.forecast(dread, term, false, plan["from"])
		var hp2 := int(term["total_hp"])
		scene.click_cell(term["cell"])
		await t._until(func(): return int(term["total_hp"]) < hp2 or tb.over, 6000)
		var dealt2 := hp2 - int(term["total_hp"])
		t._check(dealt2 >= int(fc2["min"]) and dealt2 <= int(fc2["max"]), "the charge deals what the forecast said, pistons and all (%d in %d-%d)" % [dealt2, fc2["min"], fc2["max"]])
		await t._until(func(): return scene._awaiting or tb.over, 6000)

	# The Killa Kans: the die on the plate, and the luckiest face.
	await _wait_for(t, scene, kans)
	if tb.over or tb.active()["uid"] != kans["uid"]:
		t._check(false, "the Killa Kans' turn comes")
		return false
	scene._begin_turn(kans)
	await t._frames(3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(poss["cell"])
	await t._frames(3)
	plan = scene._plan
	words = String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and words.contains("Shooty Power Trip: a die adds %d%% or %d%%, or their guns kick back (%d)" % [int(trip.get("pct", 0)), int(trip.get("more_pct", 0)), tb.trip_toll(kans)]), "the Killa Kans' plate names their die (%s)" % words.replace("\n", " / "))
	await t._shot_as("runts_power_trip_plan")
	trip["harm"] = 0
	trip["more"] = 6
	var fc3: Dictionary = tb.forecast(kans, poss, true, kans["cell"])
	var hp3 := int(poss["total_hp"])
	var kans_hp := int(kans["total_hp"])
	scene.click_cell(poss["cell"])
	await t._until(func(): return int(poss["total_hp"]) < hp3 or tb.over, 6000)
	var dealt3 := hp3 - int(poss["total_hp"])
	t._check(dealt3 >= int(fc3["min"]) and dealt3 <= int(fc3["max"]) and int(kans["total_hp"]) == kans_hp, "with the luckiest face the shot deals its most and nothing kicks back (%d in %d-%d)" % [dealt3, fc3["min"], fc3["max"]])
	trip["harm"] = harm
	trip["more"] = more
	await t._until(func(): return scene._awaiting or tb.over, 6000)

	# The round ends: the Gretchin bring the Warboss what they stole.
	if not tb.over:
		loot["chance"] = 100
		boss["pp"] = int(boss["pp_max"]) - points - 2
		var before := int(boss["pp"])
		var round_now := tb.round_no
		var guard := 0
		while not tb.over and tb.round_no == round_now and guard < 30:
			guard += 1
			await t._until(func(): return scene._awaiting or tb.over, 6000)
			if scene._awaiting and tb.round_no == round_now:
				scene._pick({"type": "defend"})
			await t._frames(2)
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		loot["chance"] = chance
		t._check(tb.round_no == round_now + 1 and int(boss["pp"]) == before + points, "when the next round begins the Warboss has %d points more (%d, was %d)" % [points, int(boss["pp"]), before])
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(boss["cell"])
		await t._frames(3)
		t._check(_text_under(scene._hover_card).contains("%d of %d" % [int(boss["pp"]), int(boss["pp_max"])]), "and his card shows the pool as it is now")
		await t._shot_as("runts_scavenged")
	# Both sides are a person's here, so the enemy only stood: the battle ends when they are gone.
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		for u in [term, poss]:
			tb._auto._apply_damage(u, int(u["total_hp"]))
		scene._pick({"type": "defend"})
	await _end(t, scene, playing)
	return true


## Where this part's units stand: the Boyz on the objective and the Gretchin beside it,
## the Stormboyz next to the Possessed (unless they have hopped: `all` false leaves them),
## the Deff Dread a charge away from the Terminators, the Killa Kans at their guns' reach
## from the Possessed.
func _stand(tb: TacticalBattle, scene: Node, mid: Vector2i, grots: Dictionary, boyz: Dictionary, storm: Dictionary, dread: Dictionary, kans: Dictionary, term: Dictionary, poss: Dictionary, boss: Dictionary, all := true) -> void:
	_put(tb, scene, boyz, mid)
	_put(tb, scene, grots, Vector2i(mid.x - 1, mid.y))
	_put(tb, scene, poss, Vector2i(mid.x + 3, 1))
	if all:
		_put(tb, scene, storm, Vector2i(mid.x + 2, 1))
	_put(tb, scene, term, Vector2i(mid.x + 3, tb.rows - 2))
	_put(tb, scene, dread, Vector2i(mid.x + 2 - int(dread["move"]), tb.rows - 2))
	_put(tb, scene, kans, Vector2i(mid.x + 3 - tb.range_of(kans), 1))
	_put(tb, scene, boss, Vector2i(0, mid.y))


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
