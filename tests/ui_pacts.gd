extends RefCounted
## Part of tests/ui_tactical.gd for decision 0069, on the real battlefield screen: a
## person's Chaos Space Marines are offered a dark pact on the plate and under the field,
## P swears it and takes it back, the plate then names what it adds and what the warp
## may take, and a sworn shot is paid for before it lands; the Possessed's first pact is
## their Unholy Bloodshed. Then a person's Chaos Lord is told of his Chance for Glory
## under the field and on the plate, and his first blow spends it. With "-- shots=DIR" under xvfb it saves stills. `t` is
## ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var info := TacticalBattle.trait_info("dark_pact")
	var pct := int(info.get("pct", 0))
	var fail := int(info.get("fail_pct", 0))
	var blood := int(TacticalBattle.trait_info("unholy_bloodshed").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Dark pacts",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "chaos_marines", "count": 30}, {"unit": "possessed", "count": 10}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 80}, {"unit": "nobz", "count": 14}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var csm := _unit(tb, "chaos_marines")
	var pos := _unit(tb, "possessed")
	var boyz := _unit(tb, "boyz")
	var nobz := _unit(tb, "nobz")
	await _wait_for(t, scene, csm)
	t._check(scene._awaiting and tb.active()["uid"] == csm["uid"], "the Chaos Space Marines' turn comes")
	if tb.over or tb.active()["uid"] != csm["uid"]:
		return false
	# The Boyz stand in the open before the Marines' guns; the Nobz wait far off.
	var spot := _open_ground(tb)
	t._check(not spot.is_empty(), "the field has open ground for the shot")
	if spot.is_empty():
		return false
	_put(tb, scene, nobz, Vector2i(12, 8))
	_put(tb, scene, csm, spot[0])
	var far := _in_sight(tb, spot[0], 3)
	t._check(far != TacticalBattle.NOWHERE, "and a hex in sight three hexes off for the Boyz")
	if far == TacticalBattle.NOWHERE:
		return false
	_put(tb, scene, boyz, far)
	scene._begin_turn(csm)
	await t._frames(3)
	var under := _text_under(scene)
	# The Chaos Space Marines' own chance: their Chaos Icon tests a failed pact again (decision 0077).
	var icon := tb.pact_fail(csm)
	t._check(icon > 0 and icon < fail, "under their icon the warp takes its toll less often (%d in 100, not %d)" % [icon, fail])
	t._check(under.contains("P: make a dark pact") and under.contains("+%d%%" % pct) and under.contains("%d times in 100" % icon), "the line under the field offers the pact and names its price")
	t._check(_text_under(scene._active_card).contains("Dark Pact"), "their card names it")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	var bare := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and not plan.get("pact", false) and bare.contains("[P] to make a dark pact: +%d%%" % pct), "the plate of a plain shot offers the pact (%s)" % bare.replace("\n", " / "))
	var plain := tb.forecast(csm, boyz, true, csm["cell"])
	_key(scene, KEY_P)
	await t._frames(2)
	plan = scene._plan
	var words := String(plan.get("text", ""))
	var sworn := tb.forecast(csm, boyz, true, csm["cell"], true)
	t._check(plan.get("pact", false) and words.contains("Dark Pact: +%d%%; %d in 100 the warp takes %d of them first" % [pct, icon, int(sworn["pact_slain"])]) and words.contains("[P] to strike without it"), "P swears it, and the plate names what it adds and what the warp may take (%s)" % words.replace("\n", " / "))
	t._check(int(sworn["max"]) > int(plain["max"]) and words.contains("%d-%d damage" % [int(sworn["min"]), int(sworn["max"])]), "with the blow it would then deal (%d-%d against %d-%d)" % [int(sworn["min"]), int(sworn["max"]), int(plain["min"]), int(plain["max"])])
	t._check(_text_under(scene).contains("Dark Pact sworn"), "the line under the field says it is sworn")
	await t._shot_as("pact_plan")
	_key(scene, KEY_P)
	await t._frames(2)
	t._check(not scene._plan.get("pact", false) and String(scene._plan.get("text", "")) == bare, "P again takes it back")
	# A person with the mouse has a button for it (decision 0076).
	var pact_button: Button = scene._buttons["pact"]
	t._check(pact_button.visible and pact_button.text == "Pact  [P]", "the Pact button is offered on their turn (%s)" % pact_button.text)
	pact_button.pressed.emit()
	await t._frames(2)
	t._check(scene._plan.get("pact", false) and pact_button.text == "Pact sworn  [P]" and _text_under(scene).contains("Dark Pact sworn"), "the button swears the pact and says so (%s)" % pact_button.text)
	# The warp asks its price this time: the stack pays before the shot lands.
	info["fail_pct"] = 100
	var hp := int(csm["total_hp"])
	var toll := tb.pact_toll(csm)
	var theirs := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < theirs or tb.over, 6000)
	info["fail_pct"] = fail
	t._check(toll > 0 and int(csm["total_hp"]) <= hp - toll and int(boyz["total_hp"]) < theirs, "a click fires the sworn shot: the warp takes its due (%d), then the Boyz take the volley (%d)" % [toll, theirs - int(boyz["total_hp"])])
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("pact_paid")
	# The Possessed: their first pact of the battle is their Unholy Bloodshed.
	await _wait_for(t, scene, pos)
	t._check(scene._awaiting and tb.active()["uid"] == pos["uid"], "the Possessed's turn comes")
	if tb.over or tb.active()["uid"] != pos["uid"] or nobz["total_hp"] <= 0:
		return false
	_put(tb, scene, boyz, Vector2i(0, 8) if tb.is_free(Vector2i(0, 8)) else boyz["cell"])
	var ground := _open_ground(tb)
	t._check(not ground.is_empty(), "the field has open ground for the blow")
	if ground.is_empty():
		return false
	_put(tb, scene, pos, ground[0])
	_put(tb, scene, nobz, ground[1])
	scene._begin_turn(pos)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains("Unholy Bloodshed"), "the Possessed's card names their Unholy Bloodshed")
	_key(scene, KEY_P)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(nobz["cell"])
	await t._frames(3)
	words = String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "attack" and scene._plan.get("pact", false) and words.contains("Dark Pact: +%d%%" % blood), "their first pact is forecast at +%d%% (%s)" % [blood, words.replace("\n", " / ")])
	await t._shot_as("unholy_bloodshed_plan")
	info["fail_pct"] = 0
	theirs = int(nobz["total_hp"])
	scene.click_cell(nobz["cell"])
	await t._until(func(): return int(nobz["total_hp"]) < theirs or tb.over, 6000)
	info["fail_pct"] = fail
	t._check(int(nobz["total_hp"]) < theirs and pos.get("bloodshed", false) and (pos["total_hp"] <= 0 or tb.pact_pct(pos) == pct), "the blow lands and the Unholy Bloodshed is spent")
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
	return await _lord(t)


## The Chaos Lord: G takes his Chance for Glory for the round (decision 0073), and he may
## swear a pact of his own on top of it.
func _lord(t) -> bool:
	var glory := int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))
	var pct := int(TacticalBattle.trait_info("dark_pact").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Chance for Glory",
		"attacker": {"player": 0, "hero": Balance.typical_hero("chaos_lord", 8), "defense_bonus": 0,
			"stacks": [{"unit": "cultists", "count": 40}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 40}, {"unit": "gretchin", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	var lord: Dictionary = tb._hero("attacker")
	var boyz := _unit(tb, "boyz")
	await _wait_for(t, scene, lord)
	t._check(scene._awaiting and tb.active()["uid"] == lord["uid"], "the Chaos Lord's turn comes")
	if tb.over or tb.active()["uid"] != lord["uid"]:
		return false
	var spot := _open_ground(tb)
	t._check(not spot.is_empty(), "the field has open ground for his blow")
	if spot.is_empty():
		return false
	_put(tb, scene, _unit(tb, "gretchin"), Vector2i(12, 8) if tb.is_free(Vector2i(12, 8)) else _unit(tb, "gretchin")["cell"])
	_put(tb, scene, lord, spot[0])
	_put(tb, scene, boyz, spot[1])
	scene._begin_turn(lord)
	await t._frames(3)
	var under := _text_under(scene)
	t._check(under.contains("G: take the Chance for Glory, once a battle: until the round ends his blows hand to hand, and the ones he answers with, deal %d%% more" % glory) and under.contains("P: make a dark pact"), "the line under the field offers his Chance for Glory and a pact (%s)" % under)
	t._check(_text_under(scene._active_card).contains("Chance for Glory") and _text_under(scene._active_card).contains("Dark Pact"), "his card names both")
	var button: Button = scene._buttons["glory"]
	t._check(button.visible and button.text.contains("[G]") and button.tooltip_text.contains("%d%%" % glory), "the Glory button is offered on his turn")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var before := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "attack" and before.contains("[G] to take the Chance for Glory: +%d%% until the round ends" % glory) and not before.contains("hand to hand until the round ends"), "the plate over the Boyz offers it and counts an ordinary blow (%s)" % before.replace("\n", " / "))
	await t._shot_as("chance_for_glory_offer")
	_key(scene, KEY_G)
	await t._until(func(): return (int(lord.get("glory_pct", 0)) > 0 and scene._awaiting) or tb.over, 6000)
	await t._frames(3)
	t._check(int(lord.get("glory_pct", 0)) == glory and scene._awaiting and tb.active()["uid"] == lord["uid"], "G takes the chance and leaves him his turn")
	t._check(scene._glory_keys.size() == 1 and not button.visible, "a gilt ring lies under him and the button is gone")
	under = _text_under(scene)
	t._check(under.contains("Chance for Glory is on until the round ends") and under.contains("deal %d%% more" % glory), "the line under the field says it is on (%s)" % under)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var words := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "attack" and words.contains("Chance for Glory: +%d%% hand to hand until the round ends" % glory) and not words.contains("[G]") and words.contains("[P] to make a dark pact: +%d%%" % pct), "the plate over the Boyz says so (%s)" % words.replace("\n", " / "))
	await t._shot_as("chance_for_glory_plan")
	var theirs := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < theirs or tb.over, 6000)
	t._check(int(boyz["total_hp"]) < theirs and lord.get("gloried", false), "the blow lands and the chance is spent")
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("chance_for_glory_lands")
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
