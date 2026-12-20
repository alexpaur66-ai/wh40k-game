extends RefCounted
## Part of tests/ui_tactical.gd for decision 0072, on the real battlefield screen: a
## person's Adepta Sororitas are told under the field how many Miracle dice they hold,
## the button and the plate offer one, E spends it on the shot and takes it back, the
## plate then names one sure number, and the shot lands with exactly that; a stack that
## is destroyed leaves a die. With "-- shots=DIR" under xvfb it saves stills. `t` is
## ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var info := TacticalBattle.trait_info("miracle_dice")
	var battle := {"context": "field", "seed": 6, "title": "Miracle dice",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "battle_sisters", "count": 30}, {"unit": "retributors", "count": 4}, {"unit": "novitiates", "count": 12}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 80}, {"unit": "nobz", "count": 14}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var sisters := _unit(tb, "battle_sisters")
	var novices := _unit(tb, "novitiates")
	var boyz := _unit(tb, "boyz")
	var nobz := _unit(tb, "nobz")
	await _wait_for(t, scene, sisters)
	t._check(scene._awaiting and tb.active()["uid"] == sisters["uid"], "the Battle Sisters' turn comes")
	if tb.over or tb.active()["uid"] != sisters["uid"]:
		return false
	# The Boyz stand in the open before the Sisters' guns; the Nobz wait far off.
	var spot := _open_ground(tb)
	t._check(not spot.is_empty(), "the field has open ground for the shot")
	if spot.is_empty():
		return false
	_put(tb, scene, nobz, Vector2i(12, 8))
	_put(tb, scene, sisters, spot[0])
	var far := _in_sight(tb, spot[0], 3)
	t._check(far != TacticalBattle.NOWHERE, "and a hex in sight three hexes off for the Boyz")
	if far == TacticalBattle.NOWHERE:
		return false
	_put(tb, scene, boyz, far)
	# No die held: the line under the field says how one comes, and nothing is offered.
	tb._miracles["attacker"] = 0
	scene._begin_turn(sisters)
	await t._frames(3)
	var under := _text_under(scene)
	t._check(under.contains("No Miracle die is held.") and (int(info.get("per_fallen", 0)) <= 0 or under.contains("whenever one of your stacks is destroyed")), "with no die held the line under the field says how one comes")
	t._check(not (scene._buttons["miracle"] as Button).visible, "and the Miracle button is put away")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	t._check(String(scene._plan.get("kind", "")) == "shoot" and not String(scene._plan.get("text", "")).contains("Miracle"), "the plate of the shot offers none")
	# Two dice held.
	tb._miracles["attacker"] = 2
	scene._begin_turn(sisters)
	await t._frames(3)
	under = _text_under(scene)
	t._check(under.contains("E: spend a Miracle die on its shot or blow (2 held)") and under.contains("every one of them deals the most its weapon can"), "with two held the line under the field offers one and says what it does")
	t._check((scene._buttons["miracle"] as Button).visible, "the Miracle button is shown")
	t._check(_text_under(scene._active_card).contains("Miracle dice"), "their card names the rule")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	var bare := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and not plan.get("miracle", false) and bare.contains("[E] to spend a Miracle die"), "the plate of a plain shot offers the die (%s)" % bare.replace("\n", " / "))
	var plain := tb.forecast(sisters, boyz, true, sisters["cell"])
	_key(scene, KEY_E)
	await t._frames(2)
	plan = scene._plan
	var words := String(plan.get("text", ""))
	var sure := tb.forecast(sisters, boyz, true, sisters["cell"], false, true)
	t._check(plan.get("miracle", false) and words.contains("Miracle die: no roll, every one deals its most") and words.contains("[E] to keep the die"), "E calls the miracle, and the plate says so (%s)" % words.replace("\n", " / "))
	t._check(int(sure["min"]) == int(sure["max"]) and int(sure["max"]) >= int(plain["max"]) and int(sure["min"]) > int(plain["min"]) and words.contains("%d damage" % int(sure["max"])), "with the one number the shot will deal (%d against %d-%d)" % [int(sure["max"]), int(plain["min"]), int(plain["max"])])
	t._check(_text_under(scene).contains("Miracle called") and _text_under(scene).contains("Dice held: 2"), "the line under the field says it is called")
	await t._shot_as("miracle_plan")
	_key(scene, KEY_E)
	await t._frames(2)
	t._check(not scene._plan.get("miracle", false) and String(scene._plan.get("text", "")) == bare, "E again keeps the die")
	t._check(t._press("Miracle"), "the Miracle button calls it as well")
	await t._frames(2)
	t._check(scene._plan.get("miracle", false), "and the plan is the sure shot again")
	var theirs := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < theirs or tb.over, 6000)
	t._check(absi(theirs - int(boyz["total_hp"]) - int(sure["max"])) <= 2 and tb.miracle_dice("attacker") == 1, "a click fires it: the Boyz take what the plate said (%d of %d) and one die is left" % [theirs - int(boyz["total_hp"]), int(sure["max"])])
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("miracle_lands")
	# A stack of theirs is destroyed: it leaves the side a die.
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	if not tb.over and novices["total_hp"] > 0 and int(info.get("per_fallen", 0)) > 0:
		var held := tb.miracle_dice("attacker")
		novices["total_hp"] = 0
		novices["count"] = 0
		tb._miracles_for_the_fallen()
		t._check(tb.miracle_dice("attacker") == mini(held + int(info["per_fallen"]), int(info.get("keep", 6))), "the Novitiates fall and leave their side a Miracle die (%d held)" % tb.miracle_dice("attacker"))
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


## [a hex for our stack, the hex beside it for the enemy's]: in the middle rows, with
## free hexes about ours. [] if the field has no such place.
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


## A free hex `dist` hexes from `from` that it sees, with no cover between them.
func _in_sight(tb: TacticalBattle, from: Vector2i, dist: int) -> Vector2i:
	for x in tb.cols:
		for y in tb.rows:
			var c := Vector2i(x, y)
			if x > from.x and Hex.distance(from, c) == dist and tb.is_free(c) and not tb.objectives.has(c) and tb.sees(from, c) and not tb.in_cover(from, c):
				return c
	return TacticalBattle.NOWHERE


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
