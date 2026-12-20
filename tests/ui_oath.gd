extends RefCounted
## Part of tests/ui_tactical.gd for decision 0071, on the real battlefield screen: a
## person's Tactical Marines are offered the Oath of Moment under the field and by a
## button, O aims it, a click on the Boyz swears it, the Marines keep their turn, the
## Boyz carry the mark, the plate names what the oath adds, and the shot lands. Then a
## Librarian's line is told that his Mental Fortress wards it. With "-- shots=DIR" under
## xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var pct := int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "The Oath of Moment",
		"attacker": {"player": 0, "hero": Balance.typical_hero("captain", 8), "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 30}, {"unit": "scouts", "count": 30}, {"unit": "terminators", "count": 5}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 60}, {"unit": "nobz", "count": 10}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var tacs := _unit(tb, "tactical_marines")
	var boyz := _unit(tb, "boyz")
	var nobz := _unit(tb, "nobz")
	await _wait_for(t, scene, tacs)
	t._check(scene._awaiting and tb.active()["uid"] == tacs["uid"], "the Tactical Marines' turn comes")
	if tb.over or tb.active()["uid"] != tacs["uid"] or boyz["total_hp"] <= 0:
		return false
	t._check(not tb.oath_sworn("attacker"), "no oath is sworn yet this round")
	scene._begin_turn(tacs)
	await t._frames(3)
	var under := _text_under(scene)
	t._check(under.contains("O: swear the Oath of Moment against an enemy, once a round: +%d%% damage to it until the round ends" % pct), "the line under the field offers the oath with the data's numbers")
	t._check(t._has_button("Oath  [O]"), "and so does a button")
	t._check(_text_under(scene._active_card).contains("Oath of Moment"), "their card names it")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var plain := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "shoot" and not plain.contains("Oath of Moment"), "before it is sworn the plate over the Boyz is a plain shot")
	await t._shot_as("oath_offer")
	_key(scene, KEY_O)
	await t._frames(3)
	t._check(scene._swearing and _text_under(scene).contains("click the enemy to swear it against"), "O asks for the enemy")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	t._check(String(scene._plan.get("kind", "")) == "oath" and String(scene._plan.get("head", "")) == "Oath of Moment" and String(scene._plan.get("text", "")).contains("deal %d%% more" % pct), "the plate over the Boyz says what the oath would do")
	await t._shot_as("oath_aim")
	scene._set_hover(tacs["cell"])
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "" and String(scene._plan.get("why", "")) != "", "it cannot be sworn against their own")
	_key(scene, KEY_ESCAPE)
	await t._frames(2)
	t._check(not scene._swearing and not tb.oath_sworn("attacker"), "Escape takes the aim back, and nothing is sworn")
	_key(scene, KEY_O)
	await t._frames(2)
	scene.click_cell(boyz["cell"])
	if t.shots_dir != "":
		await t._frames(12)
		await t._shot_as("oath_sworn")
	await t._until(func(): return (tb.oath_sworn("attacker") and scene._awaiting) or tb.over, 6000)
	await t._frames(3)
	t._check(tb.oath_sworn("attacker") and tb.oath_target("attacker") == boyz and scene._awaiting and tb.active()["uid"] == tacs["uid"], "the click swears it against the Boyz, and the Marines still have their turn")
	t._check(scene._oath_keys.size() == 1 and not scene._swearing, "the Boyz carry the mark")
	under = _text_under(scene)
	t._check(under.contains("Oath of Moment: sworn against") and not t._has_button("Oath  [O]"), "the line under the field says against whom, and the button is gone")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(boyz["cell"])
	await t._frames(3)
	var words := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "shoot" and words.contains("Oath of Moment: +%d%% against the sworn enemy" % pct), "now the plate names what the oath adds (%s)" % words.replace("\n", " / "))
	t._check(_text_under(scene._hover_card).contains("Sworn enemy"), "and the Boyz' card says Sworn enemy")
	await t._shot_as("oath_plan")
	scene._set_hover(nobz["cell"])
	await t._frames(2)
	t._check(not String(scene._plan.get("text", "")).contains("Oath of Moment"), "the plate over the Nobz names no oath")
	var theirs := int(boyz["total_hp"])
	scene.click_cell(boyz["cell"])
	await t._until(func(): return int(boyz["total_hp"]) < theirs or tb.over, 6000)
	t._check(int(boyz["total_hp"]) < theirs, "the shot lands (%d)" % (theirs - int(boyz["total_hp"])))
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	if not tb.over and tb.oath_sworn("attacker") and tb.has_trait(tb.active(), "oath_of_moment"):
		_key(scene, KEY_O)
		await t._frames(2)
		t._check(not scene._swearing and _text_under(scene).contains("has been sworn this round"), "a second oath in the round is refused, and says why")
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
	return await _fortress(t)


## A Librarian among his men: the line under the field, his card and the words of a
## shot at a warded stack name the Mental Fortress.
func _fortress(t) -> bool:
	var aura: Dictionary = TacticalBattle.cfg()["auras"]["librarian"]
	var ward := int(aura["ward"])
	var hexes := int(aura["reach"])
	var battle := {"context": "field", "seed": 6, "title": "Mental Fortress",
		"attacker": {"player": 0, "hero": Balance.typical_hero("librarian", 8), "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 30}, {"unit": "scouts", "count": 30}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 60}, {"unit": "gretchin", "count": 60}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	var lib: Dictionary = tb._hero("attacker")
	var tacs := _unit(tb, "tactical_marines")
	var scouts := _unit(tb, "scouts")
	var grots := _unit(tb, "gretchin")
	await _wait_for(t, scene, lib)
	t._check(scene._awaiting and tb.active()["uid"] == lib["uid"], "the Librarian's turn comes")
	if tb.over or tb.active()["uid"] != lib["uid"] or tacs["total_hp"] <= 0 or scouts["total_hp"] <= 0 or grots["total_hp"] <= 0:
		return false
	# The Marines beside him, the Scouts far off.
	for move in [[lib, Vector2i(2, 4)], [tacs, Vector2i(3, 4)], [scouts, Vector2i(1, 0)]]:
		if tb.is_free(move[1]) and not tb.objectives.has(move[1]):
			_put(tb, scene, move[0], move[1])
	t._check(Hex.distance(tacs["cell"], lib["cell"]) <= hexes and int(tacs.get("aura_ward_pct", 0)) == ward and int(lib.get("aura_ward_pct", 0)) == ward, "the Tactical Marines beside the Librarian are warded, and so is he (%d%%)" % ward)
	t._check(Hex.distance(scouts["cell"], lib["cell"]) > hexes and int(scouts.get("aura_ward_pct", 0)) == 0, "the Scouts beyond his reach are not")
	scene._begin_turn(lib)
	await t._frames(3)
	var under := _text_under(scene)
	t._check(under.contains("%s: its troops inside the blue line take %d%% less damage, and so does it among them" % [String(aura["name"]), ward]), "the line under the field tells the Mental Fortress with the data's numbers")
	t._check(_text_under(scene._active_card).contains("%s %d%%" % [String(aura["name"]), ward]), "his card names it")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(tacs["cell"])
	await t._frames(3)
	t._check(_text_under(scene._hover_card).contains("Warded %d%%" % ward), "the Marines' card says Warded")
	await t._shot_as("mental_fortress")
	var at_marines := String(scene._forecast_words(tb.forecast(grots, tacs, true, grots["cell"]), tacs, true, tb.range_of(grots)))
	var at_scouts := String(scene._forecast_words(tb.forecast(grots, scouts, true, grots["cell"]), scouts, true, tb.range_of(grots)))
	t._check(at_marines.contains("%s: it takes %d%% less" % [String(aura["name"]), ward]) and not at_scouts.contains(String(aura["name"])), "an enemy's plate over the warded Marines says so, and not over the Scouts (%s)" % at_marines.replace("\n", " / "))
	# One aim at a time: the oath's aim is put away when he reaches for a power.
	tb._oath["attacker"] = 0
	scene._begin_turn(lib)
	await t._frames(2)
	_key(scene, KEY_O)
	await t._frames(2)
	t._check(scene._swearing, "O on the Librarian's turn asks for the oath's enemy")
	scene._on_cast()
	await t._frames(2)
	t._check(not scene._swearing, "C puts the oath's aim away")
	var aimed: Array = tb.abilities(lib).filter(func(ab): return String(ab["target"]) == "enemy" and String(ab["why"]) == "")
	if not aimed.is_empty():
		scene._choose_power(aimed[0])
		await t._frames(2)
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(grots["cell"])
		await t._frames(2)
		t._check(scene._casting == String(aimed[0]["id"]) and String(scene._plan.get("kind", "")) != "oath" and not tb.oath_sworn("attacker"), "and a click on an enemy would cast the power, not swear the oath")
		scene._on_cast()
		await t._frames(2)
	elif scene._power_menu != null:
		scene._close_power_menu()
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
