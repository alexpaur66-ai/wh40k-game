extends RefCounted
## Part of tests/ui_tactical.gd for decision 0082, on the real battlefield screen: powers
## that work the ground. A Librarian sends his Assault Intercessors through the Gate of
## Infinity (pick the stack, then one of the hexes with a blue mark), opens a Vortex of
## Doom that stays, strikes when the round ends and drifts; a Captain pops smoke over his
## blades, the Havocs are told the smoke hides them, a Sorcerer curses the earth and the
## blades who walk onto it are told what waits there and catch the curse. With
## "-- shots=DIR" under xvfb it saves stills. `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	if not await _gate_and_vortex(t):
		return false
	return await _smoke_and_cursed_earth(t)


func _gate_and_vortex(t) -> bool:
	var gate := TacticalBattle.gate_of("gate_of_infinity")
	var vortex := TacticalBattle.ground_of("vortex_of_doom")
	var battle := {"context": "field", "seed": 4, "title": "Through the warp",
		"attacker": {"player": 0, "hero": _master("librarian", 12), "defense_bonus": 0,
			"stacks": [{"unit": "assault_intercessors", "count": 16}, {"unit": "tactical_marines", "count": 12}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "retributors", "count": 12}, {"unit": "battle_sisters", "count": 40}, {"unit": "seraphim", "count": 10}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	t._check(scene._awaiting, "the first unit waits for an order")
	tb._oath["attacker"] = 1000   # no Oath of Moment in the way
	var lib := _hero(tb, "attacker")
	var blades := _unit(tb, "assault_intercessors")
	var tacs := _unit(tb, "tactical_marines")
	var heavy := _unit(tb, "retributors")
	var line := _unit(tb, "battle_sisters")
	var wings := _unit(tb, "seraphim")
	tb.obstacles.clear()
	scene._obstacles.clear()
	_put(tb, scene, lib, Vector2i(0, 4))
	_put(tb, scene, blades, Vector2i(1, 2))
	_put(tb, scene, tacs, Vector2i(1, 6))
	_put(tb, scene, heavy, Vector2i(11, 2))
	_put(tb, scene, line, Vector2i(11, 6))
	_put(tb, scene, wings, Vector2i(12, 8))
	scene._grid.queue_redraw()

	# The Gate of Infinity: the stack first, then the hex.
	await _wait_for(t, scene, lib)
	if tb.over or tb.active()["uid"] != lib["uid"]:
		t._check(false, "the Librarian's turn comes")
		return false
	lib["blasted"] = true   # the free warp blast is not this part's business
	scene._begin_turn(lib)
	await t._frames(2)
	var ab := _ability(tb, lib, "gate_of_infinity")
	t._check(not ab.is_empty() and String(ab["why"]) == "" and String(ab["target"]) == "ally", "the Librarian's powers list the Gate of Infinity, aimed at his own")
	scene._choose_power(ab)
	await t._frames(2)
	t._check(scene._casting == "gate_of_infinity" and _text_under(scene).contains("then the hex to set it down on"), "the line under the field says to pick a stack, then its hex")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(blades["cell"])
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "gate_pick" and String(scene._plan.get("text", "")).contains("At least %d hexes from every enemy" % int(gate["keep"])), "over the Assault Intercessors the plate says to click them, then a marked hex (%s)" % String(scene._plan.get("text", "")).replace("\n", " / "))
	scene.click_cell(blades["cell"])
	await t._frames(3)
	t._check(scene._awaiting and scene._gating == int(blades["uid"]) and scene._gate.size() == tb.gate_cells(lib, "gate_of_infinity", blades).size() and not scene._gate.is_empty(), "a click picks them and their hexes are marked (%d)" % scene._gate.size())
	var land := Vector2i(11 - int(gate["keep"]), 2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(Vector2i(10, 2))
	await t._frames(2)
	t._check(String(scene._plan.get("kind", "")) == "" and not scene._gate.has(Vector2i(10, 2)), "a hex next to the enemy is not among them")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(land)
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and plan.get("to", Vector2i(-1, -1)) == land and String(plan.get("text", "")).contains("step out of the warp here"), "over a marked hex the plate says they step out of the warp there (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("groundwork_gate_of_infinity_plan")
	scene.click_cell(land)
	await t._until(func(): return blades["cell"] == land or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	var tok = scene._tok_of(blades)
	t._check(blades["cell"] == land and tok.cell == land and scene._gating == -1 and scene._casting == "", "they stand there, in the rules and on the screen")
	t._check(tb.log_lines.any(func(l): return String(l).contains("Gate of Infinity")), "the log names the power")
	await t._shot_as("groundwork_gate_of_infinity_done")

	# Vortex of Doom, the round after: it stays where it opened.
	var round_then := tb.round_no
	await _next_round(t, scene, lib)
	if tb.over or tb.active()["uid"] != lib["uid"]:
		t._check(false, "the Librarian's next turn comes")
		return false
	lib["blasted"] = true
	lib["pp"] = int(lib["pp_max"])
	_put(tb, scene, blades, Vector2i(6, 6))   # out of the vortex's way
	scene._begin_turn(lib)
	await t._frames(2)
	scene._choose_power(_ability(tb, lib, "vortex_of_doom"))
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(heavy["cell"])
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and String(plan.get("text", "")).contains("The vortex stays %d rounds" % int(vortex["rounds"])), "the plate says the vortex stays (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	var centre: Vector2i = heavy["cell"]
	scene.click_cell(centre)
	await t._until(func(): return not tb.zones.is_empty() or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 8000)
	t._check(tb.zones.size() == 1 and scene._zones.size() == 1 and String(scene._zones.values()[0]["kind"]) == "vortex" and scene._zones.values()[0]["centre"] == centre, "the vortex stands on the field, in the rules and on the screen")
	scene._set_hover(Vector2i(-1, -1))
	await t._frames(20)
	await t._shot_as("groundwork_vortex_of_doom")
	if heavy["total_hp"] > 0 and not tb.over:
		var hp := int(heavy["total_hp"])
		round_then = tb.round_no
		await _next_round(t, scene, lib)
		t._check(tb.round_no == round_then + 1 and int(heavy["total_hp"]) < hp, "when the round ends it strikes those who stood beside it (%d of %d left)" % [int(heavy["total_hp"]), hp])
		t._check(tb.log_lines.any(func(l): return String(l).contains("The vortex tears at")), "the log says so")
		if not tb.zones.is_empty():
			t._check(scene._zones.size() == 1 and scene._zones.values()[0]["centre"] == tb.zones[0]["centre"] and tb.zones[0]["centre"] != centre, "and it has drifted a hex, on the screen as in the rules")
			# A unit whose move would end beside it is told.
			var u := tb.active()
			scene._begin_turn(u)
			await t._frames(2)
			for c in scene._reach:
				if tb.hazard_at(u, c) > 0:
					scene._hover = Vector2i(-1, -1)
					scene._set_hover(c)
					await t._frames(2)
					t._check(String(scene._plan.get("head", "")) == "The vortex" and String(scene._plan.get("text", "")).contains("strikes here when the round ends"), "a move that ends beside it is told what waits there (%s)" % String(scene._plan.get("text", "")).replace("\n", " / "))
					break
		scene._set_hover(Vector2i(-1, -1))
		await t._frames(10)
		await t._shot_as("groundwork_vortex_drifts")
	await _finish(t, scene, playing, [heavy, line, wings])
	return true


func _smoke_and_cursed_earth(t) -> bool:
	var smoke := TacticalBattle.ground_of("smokescreen")
	var cursed := TacticalBattle.ground_of("cursed_earth")
	var battle := {"context": "field", "seed": 9, "title": "Smoke and cursed earth",
		"attacker": {"player": 0, "hero": _master("captain", 12), "defense_bonus": 0,
			"stacks": [{"unit": "assault_intercessors", "count": 16}, {"unit": "tactical_marines", "count": 12}]},
		"defender": {"player": 1, "hero": _master("sorcerer", 12), "defense_bonus": 0,
			"stacks": [{"unit": "havocs", "count": 8}, {"unit": "cultists", "count": 40}]}}
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "human"}, "attacker", 3.0 if t.shots_dir != "" else 40.0)
	var playing: Array = t._start(scene)
	await t._until(func(): return scene._awaiting, 2000)
	var tb: TacticalBattle = scene.tb
	tb._oath["attacker"] = 1000
	var cap := _hero(tb, "attacker")
	var sorc := _hero(tb, "defender")
	var blades := _unit(tb, "assault_intercessors")
	var tacs := _unit(tb, "tactical_marines")
	var guns := _unit(tb, "havocs")
	var cult := _unit(tb, "cultists")
	tb.obstacles.clear()
	scene._obstacles.clear()
	_put(tb, scene, cap, Vector2i(0, 8))
	_put(tb, scene, blades, Vector2i(6, 4))
	_put(tb, scene, tacs, Vector2i(4, 6))
	_put(tb, scene, sorc, Vector2i(12, 0))
	_put(tb, scene, guns, Vector2i(11, 4))
	_put(tb, scene, cult, Vector2i(12, 8))
	scene._grid.queue_redraw()

	# Smokescreen: over the blades and the hexes around them.
	await _wait_for(t, scene, cap)
	if tb.over or tb.active()["uid"] != cap["uid"]:
		t._check(false, "the Captain's turn comes")
		return false
	scene._begin_turn(cap)
	await t._frames(2)
	var ab := _ability(tb, cap, "smokescreen")
	t._check(not ab.is_empty() and String(ab["why"]) == "", "the Captain's powers list Smokescreen")
	scene._choose_power(ab)
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(blades["cell"])
	await t._frames(3)
	var plan: Dictionary = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and (plan.get("cells", []) as Array).size() == 7 and String(plan.get("text", "")).contains("Smoke over these hexes for %d rounds" % int(smoke["rounds"])), "the plate says what the smoke does and the hexes light up (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	await t._shot_as("groundwork_smokescreen_plan")
	scene.click_cell(blades["cell"])
	await t._until(func(): return not tb.zones.is_empty() or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	t._check(tb.smoke_at(blades["cell"]) and scene._zones.size() == 1 and String(scene._zones.values()[0]["kind"]) == "smoke", "smoke lies over them, in the rules and on the screen")
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(blades["cell"])
	await t._frames(3)
	var cards := _text_under(scene._hover_card) + _text_under(scene._active_card)
	t._check(cards.contains("In smoke"), "their card says In smoke (%s)" % cards.replace("\n", " / "))

	# The Havocs cannot see them.
	await _wait_for(t, scene, guns)
	if tb.over or tb.active()["uid"] != guns["uid"]:
		t._check(false, "the Havocs' turn comes")
		return false
	scene._begin_turn(guns)
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(blades["cell"])
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "" and String(plan.get("head", "")) == "Out of sight" and String(plan.get("why", "")).contains("Smoke hides"), "the Havocs are told the smoke hides them (%s)" % String(plan.get("why", "")))
	await t._frames(20)
	await t._shot_as("groundwork_smoke_hides")

	# Cursed Earth: the Sorcerer curses the Tactical Marines and the ground under them.
	await _wait_for(t, scene, sorc)
	if tb.over or tb.active()["uid"] != sorc["uid"]:
		t._check(false, "the Sorcerer's turn comes")
		return false
	sorc["blasted"] = true
	scene._begin_turn(sorc)
	await t._frames(2)
	scene._choose_power(_ability(tb, sorc, "cursed_earth"))
	await t._frames(2)
	scene._hover = Vector2i(-1, -1)
	scene._set_hover(tacs["cell"])
	await t._frames(3)
	plan = scene._plan
	t._check(String(plan.get("kind", "")) == "cast" and String(plan.get("text", "")).contains("The ground stays cursed for %d rounds" % int(cursed["rounds"])), "the plate says the ground stays cursed (%s)" % String(plan.get("text", "")).replace("\n", " / "))
	scene.click_cell(tacs["cell"])
	await t._until(func(): return tb.zones.size() == 2 or tb.over, 6000)
	await t._until(func(): return scene._awaiting or tb.over, 8000)
	t._check(tb.zones.size() == 2 and scene._zones.size() == 2 and scene._zones.values().any(func(z): return String(z["kind"]) == "cursed"), "the earth is cursed, in the rules and on the screen")

	# The blades walk onto it: told first, then cursed.
	await _next_round(t, scene, blades)
	if tb.over or tb.active()["uid"] != blades["uid"]:
		t._check(false, "the Assault Intercessors' turn comes")
		return false
	scene._begin_turn(blades)
	await t._frames(2)
	var step := Vector2i(-1, -1)
	for c in scene._reach:
		if tb.hazard_at(blades, c) > 0:
			step = c
			break
	t._check(step.x >= 0, "cursed earth lies within their walk")
	if step.x >= 0:
		scene._hover = Vector2i(-1, -1)
		scene._set_hover(step)
		await t._frames(3)
		plan = scene._plan
		t._check(String(plan.get("kind", "")) == "move" and String(plan.get("head", "")) == "Cursed earth" and String(plan.get("text", "")).contains("curses them"), "the plate over it says what waits there (%s)" % String(plan.get("text", "")).replace("\n", " / "))
		await t._shot_as("groundwork_cursed_earth_plan")
		scene.click_cell(step)
		await t._until(func(): return blades["cell"] == step or tb.over, 6000)
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		t._check(blades["cell"] == step and blades["effects"].has("cursed_earth"), "they walk onto it and the curse takes hold")
		t._check(tb.log_lines.any(func(l): return String(l).contains("cursed earth takes hold")), "the log says so")
		await t._shot_as("groundwork_cursed_earth_takes")
	await _finish(t, scene, playing, [guns, cult, sorc])
	return true


## A hero of this class who knows every power of its lists.
func _master(class_id: String, level: int) -> Dictionary:
	var h := Balance.typical_hero(class_id, level)
	h["skills"][String(Powers.discipline(h)["skill"])] = 4
	Powers.learn_all(h)
	return h


func _ability(tb: TacticalBattle, u: Dictionary, id: String) -> Dictionary:
	for ab in tb.abilities(u):
		if String(ab["id"]) == id:
			return ab
	return {}


func _hero(tb: TacticalBattle, side: String) -> Dictionary:
	for u in tb.sides[side]:
		if u["is_hero"]:
			return u
	return {}


## Everyone stands until a new round has begun and it is this unit's turn.
func _next_round(t, scene: Node, u: Dictionary) -> void:
	var tb: TacticalBattle = scene.tb
	var then := tb.round_no
	var guard := 0
	await t._until(func(): return scene._awaiting or tb.over, 6000)
	while not tb.over and tb.round_no == then and guard < 24:
		guard += 1
		if scene._awaiting:
			scene._pick({"type": "defend"})
		await t._frames(2)
		await t._until(func(): return scene._awaiting or tb.over, 8000)
	await _wait_for(t, scene, u)


## Both sides are a person's here, so the enemy only stood: the battle ends when they are gone.
func _finish(t, scene: Node, playing: Array, foes: Array) -> void:
	var tb: TacticalBattle = scene.tb
	if not tb.over:
		await t._until(func(): return scene._awaiting or tb.over, 6000)
		for u in foes:
			if int(u["total_hp"]) > 0:
				tb._auto._apply_damage(u, int(u["total_hp"]))
		scene._pick({"type": "defend"})
	await _end(t, scene, playing)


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
