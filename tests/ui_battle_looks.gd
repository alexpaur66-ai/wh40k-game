extends RefCounted
## Part of tests/ui_tactical.gd for decision 0058, on the real screens: a psyker's free warp blast
## crosses the field its family's own way (a Sorcerer's as a rift along the ground), a power aimed
## at one enemy goes its own way too, every way of FxRecipes.WAYS can be played, each unit's plate
## carries the sign of its role, H stands the hosts in each of their styles, and the quick battle
## plays the same powers with their own looks. With "-- shots=DIR" under xvfb it saves stills.
## `t` is ui_tactical.gd, which has the helpers.


func run(t) -> bool:
	var battle := Balance.skirmish([_side("sorcerer"), _side("canoness")], 2, 3)
	var scene: Node = t._open(battle, {"attacker": "ai", "defender": "ai"}, "attacker", 1.0)
	var tb: TacticalBattle = scene.tb
	var opening: Array = tb.take_events()
	t._check(not opening.is_empty() and opening[0]["t"] == "deploy", "the battle opens with its deployment")
	scene._make_tokens(opening[0])
	scene._grid.modulate.a = 1.0
	scene._backdrop.modulate.a = 1.0
	await t._frames(4)

	# The ground under the troops is calmed.
	var ground_mat := scene._backdrop.ground.material as ShaderMaterial
	t._check(ground_mat != null and float(ground_mat.get_shader_parameter("calm")) > 0.3, "the ground under the troops is calmed")

	# Every unit's plate knows what the unit is for.
	var roles := {}
	for key in scene._toks:
		var tok = scene._toks[key]
		roles[UnitRole.of(tok.unit_id, tok.is_hero)] = true
	t._check(roles.has("hero") and roles.size() >= 3, "the armies show several roles on their plates (%s)" % str(roles.keys()))
	await t._shot_as("looks_plates_and_ground")

	# The Sorcerer's turn: everyone before it holds.
	var hero := {}
	for u in tb.units:
		if u["is_hero"] and String(u["side"]) == "attacker":
			hero = u
	t._check(not hero.is_empty() and int(hero.get("psy", 0)) > 0, "the Sorcerer has a warp blast")
	var guard := 0
	while not tb.over and tb.active() != hero and guard < 40:
		tb.act({"type": "defend"})
		guard += 1
	tb.take_events()
	t._check(tb.active() == hero, "the Sorcerer's turn comes")
	var foe: Dictionary = tb.living("defender")[0]
	for u in tb.living("defender"):
		if not u["is_hero"] and int(u["count"]) > int(foe.get("count", 0)):
			foe = u
	var free := ""
	for ab in tb.abilities(hero):
		if String(ab["id"]) == TacticalBattle.WARP_BLAST and String(ab["why"]) == "":
			free = String(ab["id"])
	t._check(free != "", "the free warp blast is on offer")
	var look := FxRecipes.warp_blast("chaos")
	t._check(String(look["way"]) == "crawl" and look["color"] == FxRecipes.FAMILY_COLOR["warp"], "a Sorcerer's blast is a rift along the ground in the warp's colour")
	if free != "" and tb.act({"type": "cast", "power": free, "target": foe["uid"]}) == "":
		var psy: Array = tb.take_events().filter(func(e): return e["t"] == "psy")
		t._check(psy.size() == 1, "the rules send the warp blast")
		if psy.size() == 1:
			var done := [false]
			var blow := func():
				await scene._anim_blow(psy[0])
				done[0] = true
			blow.call()
			await t._until(func(): return scene._ground_fx.busy() or done[0], 300)
			t._check(scene._ground_fx.busy(), "the rift runs along the ground under the troops")
			await _secs(t, 0.3)
			await t._shot_as("looks_warp_blast_rift")
			await t._until(func(): return done[0], 900)
			t._check(done[0], "the warp blast plays to its end")

	# A power aimed at one enemy goes its own way: Infernal Gaze is twin beams, not a ball.
	var gaze := FxRecipes.power("infernal_gaze", "blast")
	t._check(String(gaze["way"]) == "gaze" and String(gaze["fly"]) == "", "Infernal Gaze is twin beams from the eyes")
	if tb.active() == hero and tb.act({"type": "cast", "power": "infernal_gaze", "target": foe["uid"]}) == "":
		var pw: Array = tb.take_events().filter(func(e): return e["t"] == "power")
		if pw.size() == 1:
			var done2 := [false]
			var cast := func():
				await scene._anim_power(pw[0])
				done2[0] = true
			cast.call()
			await _secs(t, 0.55)
			await t._shot_as("looks_infernal_gaze")
			await t._until(func(): return done2[0], 900)
			t._check(done2[0], "the power plays to its end")

	# Every way can be played between two tokens.
	var a_tok = scene._tok_of(hero)
	var t_tok = scene._tok_of(foe)
	for way in FxRecipes.WAYS:
		var fly := "orb_warp" if way in ["orb", "lob"] else ""
		var f: float = scene._deliver(way, a_tok, t_tok, FxRecipes.FAMILY_COLOR["warp"], fly, 0.0, true)
		t._check(f > 0.0, "the way '%s' is played (%.2f s)" % [way, f])
		if way in ["arc", "lob", "sky", "tether", "brand"]:   # the others have their stills above
			await t._shot_as("looks_way_" + way)
		await _secs(t, 0.5)

	# H: the hosts stand in each of their styles, and the choice is kept.
	var was := FigureRig.host_style
	var sisters = null
	for key in scene._toks:
		var tok = scene._toks[key]
		if not tok.is_hero and tok.rig != null and (sisters == null or tok.rig.squad > sisters.rig.squad):
			sisters = tok
	t._check(sisters != null and sisters.rig.squad > FigureRig.FEW_MAX, "a great host stands on the field (%d pictures)" % (sisters.rig.squad if sisters != null else 0))
	# The stack the blast and the gaze fell on has lost models: stood again, its fallen stay where
	# they lie and nobody falls a second time.
	var hurt = scene._tok_of(foe)
	await t._frames(6)
	var lying: int = hurt.rig.fallen_count() if hurt.rig != null else 0
	t._check(hurt.alive and hurt.count < hurt.start, "the stack the powers fell on has lost models (%d of %d)" % [hurt.count, hurt.start])
	var seen := {}
	for i in FigureRig.HOST_STYLES.size():
		scene._next_host_style()
		await t._frames(4)
		seen[FigureRig.host_style] = true
		if hurt.rig != null and hurt.alive:
			t._check(hurt.rig.fallen_count() == lying, "%s: the fallen stay on the field as the host is stood again (%d, were %d)" % [FigureRig.host_style, hurt.rig.fallen_count(), lying])
			t._check(hurt.rig.shown() == FigureRig.standing(hurt.rig.squad, hurt.count, hurt.start), "%s: as many figures stand as the stack has models for (%d of %d)" % [FigureRig.host_style, hurt.rig.shown(), hurt.rig.squad])
		t._check(Prefs.host_style() == FigureRig.host_style, "the host style '%s' is kept in the settings" % FigureRig.host_style)
		if sisters != null:
			match FigureRig.host_style:
				"few":
					t._check(sisters.rig.squad <= FigureRig.FEW_MAX, "few and large: at most %d pictures (%d)" % [FigureRig.FEW_MAX, sisters.rig.squad])
				"vanguard":
					t._check(sisters.rig.lead_k() > 1.2, "vanguard: the front picture stands large (x%.2f)" % sisters.rig.lead_k())
				_:
					t._check(is_equal_approx(sisters.rig.lead_k(), 1.0), "ranks: every picture the same size")
		await t._shot_as("looks_hosts_" + FigureRig.host_style)
	t._check(seen.size() == FigureRig.HOST_STYLES.size() and FigureRig.host_style == was, "H goes round every host style and back")
	Prefs.set_value("host_style", "ranks")
	FigureRig.host_style = "ranks"
	scene.queue_free()
	await t._frames(3)

	# The quick battle plays the same armies' powers with their own looks.
	var result := AutoResolver.new().resolve_now(battle)
	var kinds := {}
	for e in result.get("events", []):
		kinds[String(e["t"])] = true
	t._check(kinds.has("psy") and kinds.has("power"), "the quick battle has a warp blast and a power to show")
	var quick: Node = load("res://scripts/ui/battle_scene.gd").new()
	t.main.overlay.add_child(quick)
	quick.setup(battle, result, "attacker")
	quick.time_scale = 6.0
	var over := [false]
	quick.done.connect(func(): over[0] = true)
	quick.play.call_deferred()
	await t._until(func(): return quick._vfx != null and quick._vfx.busy(), 1200)
	t._check(quick._vfx != null and quick._vfx.busy(), "the quick battle plays the powers' own effects")
	await t._shot_as("looks_quick_battle")
	quick._skip_now()
	await t._until(func(): return quick._in_summary, 1200)
	t._check(quick._in_summary, "skipped, the quick battle shows its summary")
	quick._close()
	await t._until(func(): return over[0], 600)
	t._check(over[0], "the quick battle ends")
	quick.queue_free()
	await t._frames(3)
	return true


func _side(cls: String) -> Dictionary:
	var f: String = GameData.hero_classes[cls]["faction"]
	return {"name": GameData.factions[f]["name"], "faction": f, "hero_class": cls, "subfaction": GameData.subfaction_ids(f)[0]}


func _secs(t, sec: float) -> void:
	await t.create_timer(sec).timeout
