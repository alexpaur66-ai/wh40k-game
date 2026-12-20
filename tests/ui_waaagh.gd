extends RefCounted
## Part of tests/ui_tactical.gd for decision 0070, on the real battlefield screen: a
## person's Boyz are offered the Waaagh! under the field and by a button, G calls it, the
## Boyz keep their turn and now reach the Marines, the plate names what the Waaagh! adds,
## every stack it carries is ringed, and the blow lands. Then a person's Paragon Warsuits
## are told on the plate what they add against a Helbrute. With "-- shots=DIR" under
## xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var info := TacticalBattle.trait_info("waaagh")
	var more := int(info.get("move", 0))
	var pct := int(info.get("pct", 0))
	var ward := int(info.get("ward_pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "The Waaagh!",
		"attacker": {"player": 0, "hero": Balance.typical_hero("warboss", 8), "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 60}, {"unit": "meganobz", "count": 4}, {"unit": "gretchin", "count": 40}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 30}, {"unit": "scouts", "count": 20}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	var boyz := _unit(tb, "boyz")
	var mega := _unit(tb, "meganobz")
	var marines := _unit(tb, "tactical_marines")
	await _wait_for(t, scene, boyz)
	t._check(scene._awaiting and tb.active()["uid"] == boyz["uid"], "the Boyz' turn comes")
	if tb.over or tb.active()["uid"] != boyz["uid"]:
		return false
	t._check(not tb.waaagh_called("attacker"), "nobody has called the Waaagh! yet")
	# The Marines stand just beyond the Boyz' charge, and within it once the Waaagh! is on.
	_put(tb, scene, _unit(tb, "scouts"), Vector2i(12, 8) if tb.is_free(Vector2i(12, 8)) else _unit(tb, "scouts")["cell"])
	var spot := _beyond_the_charge(tb, boyz, marines, more)
	t._check(not spot.is_empty(), "the field has a place for the charge the Waaagh! brings home")
	if spot.is_empty():
		return false
	_put(tb, scene, boyz, spot[0])
	_put(tb, scene, marines, spot[1])
	scene._begin_turn(boyz)
	await t._frames(3)
	var under := _text_under(scene)
	t._check(under.contains("G: call the Waaagh!, once a battle") and under.contains("walk %d hexes farther" % more) and under.contains("strike %d%% harder hand to hand" % pct) and (ward == 0 or under.contains("take %d%% less damage" % ward)), "the line under the field offers the Waaagh! with the data's numbers")
	t._check(t._has_button("Waaagh!  [G]"), "and so does a button")
	t._check(_text_under(scene._active_card).contains("Waaagh!"), "their card names it")
	t._check(tb.melee_cells(boyz, marines, tb.reach(boyz)).is_empty(), "the Marines are beyond the Boyz' charge")
	await t._shot_as("waaagh_offer")
	_key(scene, KEY_G)
	if t.shots_dir != "":
		await t._frames(14)
		await t._shot_as("waaagh_shout")
	await t._until(func(): return (tb.waaagh_on("attacker") and scene._awaiting) or tb.over, 6000)
	await t._frames(3)
	t._check(tb.waaagh_on("attacker") and scene._awaiting and tb.active()["uid"] == boyz["uid"], "G calls it, and the Boyz still have their turn")
	t._check(scene._waaagh_keys.size() == 4 and int(mega["field_ward_pct"]) == int(TacticalBattle.trait_info("krumpin_time").get("ward_pct", 0)), "the Boyz, the Meganobz, the Gretchin and the Warboss are ringed, the Meganobz in their Krumpin' Time")
	under = _text_under(scene)
	t._check(under.contains("The Waaagh! is on until the round ends") and not t._has_button("Waaagh!  [G]"), "the line under the field says it is on, and the button is gone")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(marines["cell"])
	await t._frames(3)
	var words := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "attack" and words.contains("Waaagh!: +%d%% hand to hand" % pct), "now the charge reaches the Marines, and the plate names what the Waaagh! adds (%s)" % words.replace("\n", " / "))
	await t._shot_as("waaagh_plan")
	var theirs := int(marines["total_hp"])
	scene.click_cell(marines["cell"])
	await t._until(func(): return int(marines["total_hp"]) < theirs or tb.over, 6000)
	t._check(int(marines["total_hp"]) < theirs, "the charge lands (%d)" % (theirs - int(marines["total_hp"])))
	if t.shots_dir != "":
		await t._frames(10)
		await t._shot_as("waaagh_lands")
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	if not tb.over:
		_key(scene, KEY_G)
		await t._frames(2)
		t._check(not tb.over and tb.waaagh_called("attacker") and _text_under(scene).contains("has been called in this battle"), "a second call is refused, and says why")
		t._press("Automate")
		await t._frames(1)
		t._press("Finish now")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	t._check(scene._waaagh_keys.is_empty() or tb.round_no == int(tb._waaagh["attacker"]), "the rings are gone with the round")
	t._check(t._press("Continue  [Space]"), "the battle ends with Continue")
	await t._until(func(): return playing[0], 600)
	t._check(playing[0] and scene.result.has("winner"), "the battle screen closes with a result")
	scene.queue_free()
	await t._frames(3)
	return await _paragons(t)


## The Paragon Warsuits before a Helbrute: the plate names Righteous Paragons.
func _paragons(t) -> bool:
	var pct := int(TacticalBattle.trait_info("righteous_paragons").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Righteous Paragons",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "paragon_warsuits", "count": 4}, {"unit": "battle_sisters", "count": 20}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "helbrute", "count": 3}, {"unit": "cultists", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	var par := _unit(tb, "paragon_warsuits")
	var hel := _unit(tb, "helbrute")
	var cult := _unit(tb, "cultists")
	await _wait_for(t, scene, par)
	t._check(scene._awaiting and tb.active()["uid"] == par["uid"], "the Paragon Warsuits' turn comes")
	if tb.over or tb.active()["uid"] != par["uid"] or hel["total_hp"] <= 0 or cult["total_hp"] <= 0:
		return false
	var spot := _open_ground(tb)
	t._check(not spot.is_empty(), "the field has open ground for their blow")
	if spot.is_empty():
		return false
	_put(tb, scene, par, spot[0])
	_put(tb, scene, hel, spot[1])
	scene._begin_turn(par)
	await t._frames(3)
	t._check(_text_under(scene._active_card).contains("Righteous Paragons"), "their card names Righteous Paragons")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(hel["cell"])
	await t._frames(3)
	var words := String(scene._plan.get("text", ""))
	t._check(String(scene._plan.get("kind", "")) == "attack" and words.contains("Righteous Paragons: +%d%% against vehicles and monsters" % pct), "the plate over the Helbrute says so (%s)" % words.replace("\n", " / "))
	await t._shot_as("righteous_paragons_plan")
	var men := tb.forecast(par, cult, false, par["cell"])
	t._check(int(men["big_game"]) == 0, "and nothing of the kind against Cultists")
	var theirs := int(hel["total_hp"])
	scene.click_cell(hel["cell"])
	await t._until(func(): return int(hel["total_hp"]) < theirs or tb.over, 6000)
	t._check(int(hel["total_hp"]) < theirs, "the blow lands (%d)" % (theirs - int(hel["total_hp"])))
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


## [a hex for our blades, a hex for the enemy] on one row: the enemy beyond this turn's
## charge, and within it once the blades walk `more` hexes farther. [] if there is none.
func _beyond_the_charge(tb: TacticalBattle, u: Dictionary, foe: Dictionary, more: int) -> Array:
	var home: Vector2i = u["cell"]
	var theirs: Vector2i = foe["cell"]
	var found: Array = []
	for y in [4, 3, 5, 2, 6]:
		for x in [1, 2, 3]:
			var a := Vector2i(x, y)
			var b := Vector2i(x + int(u["move"]) + more, y)
			if found.is_empty() and (a == home or tb.is_free(a)) and (b == theirs or tb.is_free(b)) and not tb.objectives.has(a) and not tb.objectives.has(b):
				_stand(tb, u, a)
				_stand(tb, foe, b)
				var short := tb.melee_cells(u, foe, tb.reach(u)).is_empty()
				u["move"] = int(u["move"]) + more
				var long := not tb.melee_cells(u, foe, tb.reach(u)).is_empty()
				u["move"] = int(u["move"]) - more
				if short and long:
					found = [a, b]
	_stand(tb, u, home)
	_stand(tb, foe, theirs)
	return found


func _stand(tb: TacticalBattle, u: Dictionary, cell: Vector2i) -> void:
	tb._occ.erase(u["cell"])
	u["cell"] = cell
	tb._occ[cell] = u["uid"]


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
