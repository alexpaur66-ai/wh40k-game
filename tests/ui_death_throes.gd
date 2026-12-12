extends RefCounted
## Part of tests/ui_tactical.gd for decision 0052, on the real battlefield screen: a Sister's stack
## destroyed by a blow stands for its martyr's last blow and falls only after it; a machine's
## wreck blows apart and the units beside it, friend and foe, take their wounds; the fallen stay on
## the field where they fell; a host fires a volley figure by figure, a great host carries its
## standard, and the victors cheer. With "-- shots=DIR" under xvfb it saves a still of each moment.
## `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := {"context": "field", "seed": 5, "title": "The Fallen Stay",
		"attacker": {"player": 0, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "boyz", "count": 60}, {"unit": "nobz", "count": 6}, {"unit": "gretchin", "count": 90}]},
		"defender": {"player": 1, "hero": null, "defense_bonus": 0,
			"stacks": [{"unit": "novitiates", "count": 2}, {"unit": "dreadnought", "count": 1}, {"unit": "battle_sisters", "count": 90}]}}
	var scene: Node = t._open(battle, {"attacker": "ai", "defender": "ai"}, "attacker", 1.0)
	var tb: TacticalBattle = scene.tb
	var opening: Array = tb.take_events()
	t._check(not opening.is_empty() and opening[0]["t"] == "deploy", "the battle opens with its deployment")
	scene._make_tokens(opening[0])
	scene._grid.modulate.a = 1.0
	scene._backdrop.modulate.a = 1.0
	# The field as this part wants it: no wreckage, every stack where its moment happens.
	tb.obstacles.clear()
	scene._obstacles.clear()
	var at := {"novitiates": Vector2i(6, 2), "dreadnought": Vector2i(8, 5), "gretchin": Vector2i(2, 6)}
	at["boyz"] = _beside(at["novitiates"], -1)
	at["nobz"] = _beside(at["dreadnought"], -1)
	at["battle_sisters"] = _beside(at["dreadnought"], 1)
	tb._occ.clear()
	for u in tb.units:
		u["cell"] = at[String(u["unit"])]
		tb._occ[u["cell"]] = u["uid"]
		var tok = scene._tok_of(u)
		tok.cell = u["cell"]
		tok.pos = scene._cell_pos(u["cell"])
	await t._frames(4)

	# A great host carries its standard; a small one does not.
	var sisters = scene._tok_of(_unit(tb, "battle_sisters"))
	var nobz_tok = scene._tok_of(_unit(tb, "nobz"))
	t._check(sisters.rig != null and sisters.rig.squad >= FigureRig.BANNER_AT and not sisters.rig.banner.is_empty()
		and sisters.rig._figs.any(func(f): return f.get("banner", false)), "a host of ninety Sisters carries its standard in its ranks")
	t._check(nobz_tok.rig != null and nobz_tok.rig._figs.all(func(f): return not f.get("banner", false)), "six nobz carry none")
	await t._shot_as("hosts_and_standards")

	# The martyr's last blow: the Novitiates hold on through the blow that destroys them.
	var boyz: Dictionary = _unit(tb, "boyz")
	var novs: Dictionary = _unit(tb, "novitiates")
	_bring_up(tb, boyz)
	tb.take_events()
	t._check(tb.act({"type": "attack", "target": novs["uid"], "from": boyz["cell"]}) == "", "the boyz charge the Novitiates")
	var evs: Array = tb.take_events()
	var hit: Array = evs.filter(func(e): return e["t"] == "hit" and e.get("martyr", false))
	var back: Array = evs.filter(func(e): return e["t"] == "back" and e.get("martyr", false))
	t._check(hit.size() == 1 and back.size() == 1, "the rules mark the blow and the martyr's last blow")
	var nov_tok = scene._tok_of(novs)
	if hit.size() == 1 and back.size() == 1:
		await scene._anim_blow(hit[0])
		await t._frames(2)   # the host draws (and would lay down its fallen) every frame
		var standing: int = nov_tok.rig.shown() if nov_tok.rig != null else 1
		t._check(nov_tok.alive and nov_tok.count > 0 and standing > 0, "destroyed, the Novitiates still stand for their last blow (%d figures)" % standing)
		var done := [false]
		var strike := func():
			await scene._anim_blow(back[0])
			done[0] = true
		strike.call()
		await t._until(func(): return nov_tok.flash > 0.5, 600)
		t._check(nov_tok.flash > 0.5 and nov_tok.alive, "they hold on in a pale gold light")
		await _secs(t, 0.25)
		await t._shot_as("martyrs_last_blow")
		await t._until(func(): return done[0], 900)
		t._check(not nov_tok.alive and nov_tok.count == 0, "and fall once it is struck")
	await _secs(t, 1.6)
	await t._shot_as("the_fallen_lie")
	t._check(nov_tok.rig != null and nov_tok.rig.fallen_count() > 0, "the fallen Novitiates lie on the field")

	# Deadly Demise: the wreck blows apart over its neighbours, the Orks' nobz and the Sisters beside it.
	var info: Dictionary = TacticalBattle.cfg()["traits"]["deadly_demise"]
	var chance: int = int(info["chance"])
	info["chance"] = 100
	var dread: Dictionary = _unit(tb, "dreadnought")
	var nobz: Dictionary = _unit(tb, "nobz")
	dread["total_hp"] = 5
	dread["count"] = 1
	_bring_up(tb, nobz)
	tb.take_events()
	var sis_hp := int(_unit(tb, "battle_sisters")["total_hp"])
	t._check(tb.act({"type": "attack", "target": dread["uid"], "from": nobz["cell"]}) == "", "the nobz smash the Dreadnought")
	info["chance"] = chance
	evs = tb.take_events()
	var boom: Array = evs.filter(func(e): return e["t"] == "tick" and e.has("demise"))
	t._check(boom.size() == 1, "its wreck blows apart")
	if boom.size() == 1:
		var struck: Array = boom[0]["targets"].map(func(x): return "%s:%d" % [x["side"], int(x["slot"])])
		t._check(struck.has("attacker:1") and struck.has("defender:2"), "over the nobz and the Sisters beside it (%s)" % str(struck))
		t._check(int(_unit(tb, "battle_sisters")["total_hp"]) < sis_hp, "its own side's Sisters are hurt too")
		var shown := [false]
		var play := func():
			await scene._show(evs)
			shown[0] = true
		play.call()
		await _secs(t, 0.62)
		await t._shot_as("deadly_demise")
		await t._until(func(): return shown[0], 900)
		var left: int = int(boom[0]["targets"].filter(func(x): return x["side"] == "defender")[0]["left"])
		t._check(sisters.count == left, "the screen counts the Sisters the blast killed (%d)" % sisters.count)

	# A volley: every figure of the Sisters' host fires its own shot.
	var grots: Dictionary = _unit(tb, "gretchin")
	var volley := {"t": "hit", "side": "defender", "from": 2, "to_side": "attacker", "to": 2, "dmg": 30, "slain": 10,
		"left": int(grots["count"]) - 10, "hp": int(grots["total_hp"]) - 30, "hp_max": int(grots["start_hp"]), "ranged": true}
	var fired := [false]
	var shoot := func():
		await scene._anim_blow(volley)
		fired[0] = true
	shoot.call()
	await t._until(func(): return sisters.rig._fired > 0.0, 600)
	await _secs(t, 0.08)
	await t._shot_as("volley")
	t._check(sisters.rig._fired > 0.0, "the Sisters' host fires figure by figure")
	await t._until(func(): return fired[0], 900)

	# The victors cheer.
	scene._victory_moment("defender", true)
	t._check(sisters.pose == "cheer", "the victors cheer")
	await _secs(t, 0.4)
	await t._shot_as("victors_cheer")
	scene.abort()
	scene.queue_free()
	await t._frames(3)
	return true


## The hex next to `c` on its left (`side` -1) or right (1).
func _beside(c: Vector2i, side: int) -> Vector2i:
	for nb in Hex.neighbors(c):
		if (nb as Vector2i).y == c.y and signi((nb as Vector2i).x - c.x) == side:
			return nb
	return c + Vector2i(side, 0)


func _secs(t, sec: float) -> void:
	await t.create_timer(sec).timeout


func _unit(tb: TacticalBattle, id: String) -> Dictionary:
	for u in tb.units:
		if String(u["unit"]) == id:
			return u
	return {}


## Lets every unit before `u` in the order hold its ground, so `u` is the one to act.
func _bring_up(tb: TacticalBattle, u: Dictionary) -> void:
	var guard := 0
	while not tb.over and tb.active()["uid"] != u["uid"] and guard < 100:
		guard += 1
		tb.act({"type": "defend"})
