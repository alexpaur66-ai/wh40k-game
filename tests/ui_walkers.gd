extends RefCounted
## Part of tests/ui_tactical.gd for decision 0081, on the real battlefield screen: the
## last troops without a rule of their own. The Tactical Marines' card says Wisdom beside
## their Dreadnought; the Raptors' plate says the Marines will strike back weaker
## (Terrifying Assault); a pact the Chaos Space Marines make beside the Helbrute names
## its Dark Ascension; the Defiler walks over its own Lord; when the next round begins
## the Cultists swear the ground they stand by, it is ringed in violet, and the Scouts
## who step onto it are told it is sworn and take nothing (For the Dark Gods). With
## "-- shots=DIR" under xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var wis := TacticalBattle.trait_info("wisdom_of_the_ancients")
	var asc := TacticalBattle.trait_info("dark_ascension")
	var terror := int(TacticalBattle.trait_info("terrifying_assault").get("pct", 0))
	var forge := int(TacticalBattle.trait_info("daemonforge").get("pct", 0))
	var pact := int(TacticalBattle.trait_info("dark_pact").get("pct", 0))
	var battle := {"context": "field", "seed": 6, "title": "Ancients, zealots and daemon engines",
		"attacker": {"player": 0, "hero": Balance.typical_hero("chaos_lord", 6), "defense_bonus": 0,
			"stacks": [{"unit": "cultists", "count": 60}, {"unit": "raptors", "count": 30}, {"unit": "chaos_marines", "count": 20}, {"unit": "helbrute", "count": 1}, {"unit": "defiler", "count": 1}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "tactical_marines", "count": 30}, {"unit": "dreadnought", "count": 1}, {"unit": "scouts", "count": 20}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	tb._oath["defender"] = 1000   # no Oath of Moment in the way of the plate's numbers
	var round_then := tb.round_no
	var cultists := _unit(tb, "cultists")
	var raptors := _unit(tb, "raptors")
	var csm := _unit(tb, "chaos_marines")
	var brute := _unit(tb, "helbrute")
	var defiler := _unit(tb, "defiler")
	var tac := _unit(tb, "tactical_marines")
	var dread := _unit(tb, "dreadnought")
	var scouts := _unit(tb, "scouts")
	var lord: Dictionary = {}
	for u in tb.sides["attacker"]:
		if u["is_hero"]:
			lord = u
	tb.obstacles.clear()
	scene._obstacles.clear()
	var mid := Vector2i(tb.cols / 2, tb.rows / 2)
	t._check(tb.objectives.has(mid) and not lord.is_empty(), "the field has its objective and Chaos its Lord")
	if not tb.objectives.has(mid) or lord.is_empty():
		return false
	_put(tb, scene, cultists, Vector2i(mid.x - 1, mid.y))
	_put(tb, scene, raptors, Vector2i(mid.x - 2, 1))
	_put(tb, scene, csm, Vector2i(3, tb.rows - 3))
	_put(tb, scene, brute, Vector2i(2, tb.rows - 3))
	_put(tb, scene, defiler, Vector2i(1, 2))
	_put(tb, scene, lord, Vector2i(2, 2))
	_put(tb, scene, tac, Vector2i(mid.x + 3, 1))
	_put(tb, scene, dread, Vector2i(mid.x + 4, 1))
	_put(tb, scene, scouts, Vector2i(mid.x + 2, mid.y))
	tb.objectives[mid] = "attacker"
	tb.ground_pct[mid] = tb.ground_worth(cultists)
	scene._objectives[mid] = "attacker"
	scene._grid.queue_redraw()

	# Wisdom of the Ancients: the Tactical Marines' card beside their Dreadnought.
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(tac["cell"])
	await t._frames(3)
	t._check(int(tac.get("wisdom_pct", 0)) == int(wis.get("pct", 0)) and _text_under(scene._hover_card).contains("Wisdom +%d%%" % int(wis.get("pct", 0))), "the Tactical Marines' card says Wisdom +%d%%" % int(wis.get("pct", 0)))
	t._check(_tips_under(scene._hover_card).contains(String(wis.get("name", ""))) and _tips_under(scene._hover_card).contains("within %d hexes" % int(wis.get("reach", 0))), "and its tooltip names Wisdom of the Ancients and its reach")
	await t._shot_as("walkers_wisdom_card")

	# Terrifying Assault: the Raptors fall on the Tactical Marines.
	await _wait_for(t, scene, raptors)
	t._check(scene._awaiting and tb.active()["uid"] == raptors["uid"], "the Raptors' turn comes")
	if tb.over or tb.active()["uid"] != raptors["uid"]:
		return false
	scene._begin_turn(raptors)
	await t._frames(3)
	scene._reach = tb.reach(raptors)
	scene._mouse = scene._cell_pos(tac["cell"]) + Vector2(-scene._hex * 0.4, scene._hex * 0.3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(tac["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	var words := String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "attack" and words.contains("Terrifying Assault: its blow back is %d%% weaker" % terror), "the Raptors' plate says the answer is weaker (%s)" % words.replace("\n", " / "))
	await t._shot_as("walkers_terrifying_assault_plan")
	if String(plan.get("kind", "")) == "attack":
		var from: Vector2i = plan.get("from", raptors["cell"])
		var fc: Dictionary = tb.forecast(raptors, tac, false, from)
		var hp := int(raptors["total_hp"])
		var theirs := int(tac["total_hp"])
		scene.click_cell(tac["cell"])
		await t._until(func(): return int(tac["total_hp"]) < theirs or tb.over, 6000)
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		var lost := hp - int(raptors["total_hp"])
		t._check(lost <= int(fc["back_max"]) + int(fc["ow_max"]), "what comes back is no more than the forecast said (%d, at most %d and %d on the way in)" % [lost, int(fc["back_max"]), int(fc["ow_max"])])

	# Dark Ascension: the Chaos Space Marines' pact beside the Helbrute.
	await _wait_for(t, scene, csm)
	if tb.over or tb.active()["uid"] != csm["uid"]:
		t._check(false, "the Chaos Space Marines' turn comes")
		return false
	scene._begin_turn(csm)
	await t._frames(3)
	var cards := _text_under(scene._active_card)
	t._check(tb.ascension_pct(csm) == int(asc.get("pct", 0)) and cards.contains("Ascension +%d%%" % int(asc.get("pct", 0))), "their card says Ascension +%d%% (%s)" % [int(asc.get("pct", 0)), cards.replace("\n", " / ")])
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(scouts["cell"])
	await t._frames(3)
	_key(scene, KEY_P)
	await t._frames(2)
	plan = scene._plan
	words = String(plan.get("text", ""))
	t._check(String(plan.get("kind", "")) == "shoot" and plan.get("pact", false) and words.contains("Dark Pact: +%d%%" % (pact + int(asc.get("pct", 0)))) and words.contains("Dark Ascension: %d%% of that beside the Helbrute" % int(asc.get("pct", 0))), "their pact's plate names the Dark Ascension (%s)" % words.replace("\n", " / "))
	await t._shot_as("walkers_dark_ascension_plan")
	if String(plan.get("kind", "")) == "shoot":
		var hp2 := int(scouts["total_hp"])
		scene.click_cell(scouts["cell"])
		await t._until(func(): return int(scouts["total_hp"]) < hp2 or tb.over, 6000)
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		t._check(int(scouts["total_hp"]) < hp2 and int(scouts["total_hp"]) > 0, "the shot lands and the Scouts still stand")

	# Scuttling Walker and Daemonforge: the Defiler walks over its own Lord.
	await _wait_for(t, scene, defiler)
	if tb.over or tb.active()["uid"] != defiler["uid"]:
		t._check(false, "the Defiler's turn comes")
		return false
	scene._begin_turn(defiler)
	await t._frames(3)
	var named := _text_under(scene._active_card) + _tips_under(scene._active_card)
	t._check(named.contains("Scuttling Walker") and named.contains("Daemonforge"), "the Defiler's card names Scuttling Walker and Daemonforge")
	t._check(_text_under(scene).contains("+%d%%" % forge), "the line under the field offers its pact at +%d%%" % forge)
	var beyond := Vector2i(int(lord["cell"].x) + 2, int(lord["cell"].y))
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(beyond)
	await t._frames(3)
	t._check(String(scene._plan.get("kind", "")) == "move", "a hex beyond the Lord is within its walk")
	scene.click_cell(beyond)
	await t._until(func(): return defiler["cell"] == beyond or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	t._check(defiler["cell"] == beyond, "the Defiler walks over him and stands beyond")
	await t._shot_as("walkers_defiler_scuttles")

	# For the Dark Gods: a round begins with the Cultists next to ground their side holds.
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(cultists["cell"])
	await t._frames(3)
	cards = _text_under(scene._hover_card) + _text_under(scene._active_card)
	t._check(cards.contains("For the Dark Gods"), "the Cultists' card says For the Dark Gods while they stand by the ground")
	await _wait_for(t, scene, scouts)
	if tb.over or tb.active()["uid"] != scouts["uid"]:
		t._check(false, "the Scouts' turn comes")
		return false
	t._check(tb.round_no == round_then + 1 and tb.sworn_ground(mid) and scene._sworn.has(mid), "the next round begins and the ground is sworn, in the rules and on the screen (round %d after %d)" % [tb.round_no, round_then])
	t._check(tb.log_lines.any(func(l): return String(l).contains("For the Dark Gods!")), "the log says who swore it")
	scene._begin_turn(scouts)
	await t._frames(3)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(mid)
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "move" and String(plan.get("head", "")) == String(TacticalBattle.trait_info("for_the_dark_gods").get("name", "")) and String(plan.get("text", "")).contains("sworn to the Dark Gods"), "over the ground the plate says it is sworn (%s: %s)" % [String(plan.get("head", "")), String(plan.get("text", "")).replace("\n", " / ")])
	await t._shot_as("walkers_sworn_ground_plan")
	scene.click_cell(mid)
	await t._until(func(): return scouts["cell"] == mid or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	t._check(scouts["cell"] == mid and tb.objectives[mid] == "attacker" and String(scene._objectives[mid]) == "attacker" and scene._sworn.has(mid), "the Scouts stand on it and it is still Chaos's, in the rules and on the screen")
	t._check(tb.log_lines.any(func(l): return String(l).contains("is sworn to the Dark Gods")), "the log says why")
	await t._shot_as("walkers_sworn_ground_held")
	# Both sides are a person's here, so the enemy only stood: the battle ends when they are gone.
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		for u in [tac, dread, scouts]:
			tb._auto._apply_damage(u, int(u["total_hp"]))
		scene._pick({"type": "defend"})
	await _end(t, scene, playing)
	return true


func _key(scene: Node, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	scene._unhandled_input(ev)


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
