extends RefCounted
## Spells stage 2 (decision 0047): the sub-faction powers and the new lasting keys
## (fear, last blow, carnage, strength from the fallen, stoic ward, cowing, a silenced
## enemy hero, a hero's last rites, slaying a share of the models, the witch-hunter's
## blast). Run by tests/run_tests.gd from test_spells_stage2.

var t  # the test runner: t.check(cond, what), t.new_game(), t.make_hero(), t._side()


func run(runner) -> void:
	t = runner
	_every_subfaction_has_two()
	_subfaction_powers_come_with_the_subfaction()
	_strength_from_the_fallen_and_cowing()
	_stoic_ward()
	_fear_and_last_blow_in_quick_battle()
	_carnage()
	_last_rites()
	_slay_and_witch()
	_silence_on_a_foe()
	_fear_and_last_blow_on_the_battlefield()


func _every_subfaction_has_two() -> void:
	var per := {}
	var bad: Array = []
	for id in GameData.powers:
		var p: Dictionary = GameData.powers[id]
		if String(p.get("flavour", "")) == "" or String(p.get("text", "")) == "" or not String(p.get("lore", "")) in ["canon", "unverified", "invented"] or String(p.get("source", "")) == "":
			bad.append(id)
		if p.has("subfaction"):
			per[p["subfaction"]] = int(per.get(p["subfaction"], 0)) + 1
	t.check(bad.is_empty(), "every power has a text, a flavour line, an honest lore field and a source: %s" % str(bad))
	var missing: Array = []
	for f in GameData.faction_ids():
		for sub in GameData.subfaction_ids(f):
			if int(per.get(sub, 0)) != 2:
				missing.append("%s %d" % [sub, int(per.get(sub, 0))])
	t.check(missing.is_empty(), "each of the 20 sub-factions has two powers of its own: %s" % str(missing))


func _subfaction_powers_come_with_the_subfaction() -> void:
	var gs: GameState = t.new_game("sororitas", "chaos")
	var can: Dictionary = t.make_hero(gs, "canoness", 4, {}, [])
	can["subfaction"] = "martyred_lady"
	can["powers"] = []
	Powers.sync(can)
	t.check(Powers.knows(can, "honour_the_martyrs"), "a Canoness of Our Martyred Lady knows Honour the Martyrs without study")
	t.check(not Powers.knows(can, "deeds_not_words"), "but not the Argent Shroud's Deeds, Not Words")
	can["subfaction"] = "argent_shroud"
	Powers.sync(can)
	t.check(Powers.knows(can, "deeds_not_words") and not Powers.knows(can, "honour_the_martyrs"), "a change of order changes the powers")
	var hosp: Dictionary = t.make_hero(gs, "hospitaller", 4, {}, [])
	hosp["subfaction"] = "martyred_lady"
	hosp["powers"] = []
	Powers.sync(hosp)
	t.check(not Powers.knows(hosp, "martyred"), "a level 2 sub-faction power waits for the rank")
	hosp["skills"] = {"acts_of_faith": 2}
	Powers.sync(hosp)
	t.check(Powers.knows(hosp, "martyred"), "and comes with it, still without study")


func _strength_from_the_fallen_and_cowing() -> void:
	var gs: GameState = t.new_game("sororitas", "orks")
	var can: Dictionary = t.make_hero(gs, "canoness", 6, {}, [])
	can["subfaction"] = "martyred_lady"
	Powers.learn_all(can)
	var own: Array = t._side(gs, can, [{"unit": "battle_sisters", "count": 10}, {"unit": "battle_sisters", "count": 10}], "attacker")
	var foes: Array = t._side(gs, null, [{"unit": "boyz", "count": 20}], "defender")
	var rng := RandomNumberGenerator.new()
	own[0]["pp"] = 99
	Powers.apply("honour_the_martyrs", own[0], own, foes, null, rng)
	var sides := {"attacker": own, "defender": foes}
	Powers.refresh(sides)
	var before := AutoResolver.special_pct(own[1], 1)
	own[2]["total_hp"] = 0
	own[2]["count"] = 0
	Powers.refresh(sides)
	t.check(AutoResolver.special_pct(own[1], 1) == before + 4, "Honour the Martyrs: 4%% more for the fallen stack (%d -> %d)" % [before, AutoResolver.special_pct(own[1], 1)])
	Powers.apply("excessive_cruelty", own[0], own, foes, null, rng)
	var boyz: Dictionary = foes[0]
	t.check(Powers.damage_bonus(boyz) == 0, "Excessive Cruelty leaves an unhurt mob as it was")
	boyz["total_hp"] = int(boyz["total_hp"]) - int(boyz["hp_each"])
	var cowed: int = GameData.powers["excessive_cruelty"]["effect"]["cowed_pct"]
	t.check(Powers.damage_bonus(boyz) == -cowed, "and takes %d%% off a mob that has lost models" % cowed)


func _stoic_ward() -> void:
	var c := {"total_hp": 100, "start_hp": 100, "low_ward_pct": 15}
	t.check(Powers.taken_multiplier(c) == 1.0, "Stoic Endurance: nothing at full strength")
	c["total_hp"] = 40
	t.check(absf(Powers.taken_multiplier(c) - 0.85) < 0.001, "15% less below half")


func _fear_and_last_blow_in_quick_battle() -> void:
	var gs: GameState = t.new_game("space_marines", "orks")
	var own: Array = t._side(gs, null, [{"unit": "assault_intercessors", "count": 10}], "attacker")
	var foes: Array = t._side(gs, null, [{"unit": "boyz", "count": 3}], "defender")
	Powers.new_round({"attacker": own, "defender": foes})
	var ar := AutoResolver.new()
	ar.round_no = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var marines: Dictionary = own[0]
	var boyz: Dictionary = foes[0]
	boyz["no_counter"] = 1
	var hp := int(marines["total_hp"])
	var log: Array = []
	var events: Array = []
	boyz["total_hp"] = 99999  # stands through the blow
	ar._blow(marines, boyz, rng, log, events)
	t.check(int(marines["total_hp"]) == hp and not events.any(func(e): return e["t"] == "back"), "a frightened unit does not strike back")
	# Last blow: the mob has struck back already this round and falls to the next blow.
	foes = t._side(gs, null, [{"unit": "boyz", "count": 3}], "defender")
	Powers.new_round({"attacker": own, "defender": foes})
	boyz = foes[0]
	boyz["last_blow"] = 1
	boyz["retaliated"] = true
	events = []
	ar._blow(marines, boyz, rng, log, events)
	var last: Array = events.filter(func(e): return e["t"] == "back" and e.get("last_blow", false))
	t.check(int(boyz["total_hp"]) <= 0 and last.size() == 1 and int(last[0]["dmg"]) > 0, "a mob with Orks is Never Beaten strikes once more as it falls")
	foes = t._side(gs, null, [{"unit": "boyz", "count": 3}], "defender")
	Powers.new_round({"attacker": own, "defender": foes})
	boyz = foes[0]
	boyz["retaliated"] = true
	events = []
	ar._blow(marines, boyz, rng, log, events)
	t.check(not events.any(func(e): return e["t"] == "back"), "without it, it does not")


func _carnage() -> void:
	var c := {"total_hp": 10, "carnage": 1, "again": 0, "carnage_spent": false}
	var dead := {"total_hp": 0}
	Powers.after_kill(c, dead, true)
	t.check(int(c["again"]) == 1, "Unbridled Carnage: a kill in close combat gives another action")
	Powers.after_kill(c, dead, true)
	t.check(int(c["again"]) == 1, "once a round")
	var d := {"total_hp": 10, "carnage": 1, "again": 0}
	Powers.after_kill(d, dead, false)
	Powers.after_kill(d, {"total_hp": 5}, true)
	t.check(int(d["again"]) == 0, "not for a shot, nor for a unit left standing")
	# A return blow in close combat that destroys the attacker counts too (both battles).
	var gs: GameState = t.new_game("space_marines", "orks")
	var own: Array = t._side(gs, null, [{"unit": "assault_intercessors", "count": 1}], "attacker")
	var foes: Array = t._side(gs, null, [{"unit": "boyz", "count": 30}], "defender")
	Powers.new_round({"attacker": own, "defender": foes})
	var mob: Dictionary = foes[0]
	mob["carnage"] = 1
	var ar := AutoResolver.new()
	ar.round_no = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	ar._blow(own[0], mob, rng, [], [])
	t.check(int(own[0]["total_hp"]) <= 0 and int(mob["again"]) == 1, "Unbridled Carnage: a mob that kills its attacker with the return blow acts again")
	var tb := TacticalBattle.new({
		"context": "field", "seed": 3,
		"attacker": {"player": 0, "hero": null, "stacks": [{"unit": "assault_intercessors", "count": 1}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "boyz", "count": 30}], "defense_bonus": 0},
	})
	var marine: Dictionary = tb.sides["attacker"][0]
	var boyz: Dictionary = tb.sides["defender"][0]
	boyz["carnage"] = 1
	boyz["acted"] = true
	tb._occ.erase(boyz["cell"])
	var next: Vector2i = Hex.neighbors(marine["cell"]).filter(func(c): return tb.is_free(c))[0]
	boyz["cell"] = next
	tb._occ[next] = boyz["uid"]
	tb._strike(marine, boyz, false)
	t.check(int(marine["total_hp"]) <= 0 and not boyz["acted"] and tb._queue.size() > 0 and int(tb._queue[0]) == int(boyz["uid"]), "on the battlefield it goes next, though it had acted")


func _last_rites() -> void:
	var gs: GameState = t.new_game("sororitas", "orks")
	var hosp: Dictionary = t.make_hero(gs, "hospitaller", 6, {"acts_of_faith": 2}, [])
	hosp["subfaction"] = "martyred_lady"
	Powers.learn_all(hosp)
	var own: Array = t._side(gs, hosp, [{"unit": "battle_sisters", "count": 10}], "attacker")
	var foes: Array = t._side(gs, null, [{"unit": "boyz", "count": 20}], "defender")
	var rng := RandomNumberGenerator.new()
	own[0]["pp"] = 99
	Powers.apply("martyred", own[0], own, foes, null, rng)
	var sisters: Dictionary = own[1]
	sisters["total_hp"] = int(sisters["start_hp"]) / 2
	var hp := int(sisters["total_hp"])
	var sides := {"attacker": own, "defender": foes}
	Powers.refresh(sides)
	t.check(int(sisters["total_hp"]) == hp, "Martyred: nothing while the Hospitaller stands")
	own[0]["total_hp"] = 0
	var events: Array = []
	var said := Powers.refresh(sides, events)
	t.check(int(sisters["total_hp"]) == hp + int(ceil(float(sisters["start_hp"]) * 0.2)) and said.size() == 1, "when she falls her Sisters heal a fifth of their strength")
	var heal: Array = events.filter(func(e): return e["t"] == "heal")
	t.check(heal.size() == 1 and String(heal[0]["side"]) == "attacker" and int(heal[0]["hp"][sisters["index"]]) == int(sisters["total_hp"]), "and the screens get a heal event with their new health")
	Powers.refresh(sides)
	t.check(int(sisters["total_hp"]) == hp + int(ceil(float(sisters["start_hp"]) * 0.2)), "once")


func _slay_and_witch() -> void:
	var gs: GameState = t.new_game("space_marines", "chaos")
	var lib: Dictionary = t.make_hero(gs, "librarian", 10, {"psychic_mastery": 4}, [])
	lib["subfaction"] = "space_wolves"
	Powers.learn_all(lib)
	var own: Array = t._side(gs, lib, [{"unit": "tactical_marines", "count": 5}], "attacker")
	var foes: Array = t._side(gs, null, [{"unit": "chaos_marines", "count": 40}], "defender")
	var csm: Dictionary = foes[0]
	var dmg := Powers.blast_damage("jaws_of_the_world_wolf", own[0], csm)
	t.check(dmg >= 4 * int(csm["hp_each"]), "Jaws of the World Wolf takes a tenth of forty models (%d damage, %d each)" % [dmg, int(csm["hp_each"])])
	var hosp: Dictionary = t.make_hero(gs, "hospitaller", 10, {"acts_of_faith": 4}, [])
	var sorc: Dictionary = t.make_hero(gs, "sorcerer", 10, {"psychic_mastery": 4}, [])
	var sis: Array = t._side(gs, hosp, [], "attacker")
	var ch: Array = t._side(gs, sorc, [], "defender")
	var quiet := Powers.blast_damage("suffer_not_the_witch", sis[0], ch[0])
	ch[0]["cast"] = ["infernal_gaze"]
	var loud := Powers.blast_damage("suffer_not_the_witch", sis[0], ch[0])
	t.check(loud > quiet, "Suffer Not the Witch strikes harder at a witch who has cast (%d against %d)" % [loud, quiet])


func _silence_on_a_foe() -> void:
	var gs: GameState = t.new_game("sororitas", "chaos")
	var can: Dictionary = t.make_hero(gs, "canoness", 6, {}, [])
	can["subfaction"] = "ebon_chalice"
	Powers.learn_all(can)
	var sorc: Dictionary = t.make_hero(gs, "sorcerer", 6, {"psychic_mastery": 3}, [])
	Powers.learn_all(sorc)
	var own: Array = t._side(gs, can, [{"unit": "battle_sisters", "count": 10}], "attacker")
	var foes: Array = t._side(gs, sorc, [{"unit": "chaos_marines", "count": 10}], "defender")
	var rng := RandomNumberGenerator.new()
	own[0]["pp"] = 99
	foes[0]["pp"] = 99
	var pick := Powers.auto_pick(own[0], own, foes, rng, false)
	t.check(String(pick.get("power", "")) == "terrible_knowledge", "the computer silences a Sorcerer with points to spend (picked %s)" % str(pick.get("power", "")))
	Powers.apply("terrible_knowledge", own[0], own, foes, foes[0], rng)
	var known: Array = Powers.usable(sorc, "battle")
	var why := Powers.can_cast(foes[0], String(known[0]))
	t.check(why != "" and not why.contains("daemon"), "Terrible Knowledge: the Sorcerer cannot cast (%s)" % why)


func _fear_and_last_blow_on_the_battlefield() -> void:
	var tb := TacticalBattle.new({
		"context": "field", "seed": 3,
		"attacker": {"player": 0, "hero": null, "stacks": [{"unit": "assault_intercessors", "count": 10}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "boyz", "count": 2}], "defense_bonus": 0},
	})
	var marines: Dictionary = tb.sides["attacker"][0]
	var boyz: Dictionary = tb.sides["defender"][0]
	boyz["no_counter"] = 1
	t.check(not tb.will_retaliate(marines, boyz, false), "on the battlefield a frightened unit does not strike back")
	boyz["no_counter"] = 0
	boyz["last_blow"] = 1
	boyz["retaliated"] = true
	tb._occ.erase(boyz["cell"])
	var next: Vector2i = Hex.neighbors(marines["cell"]).filter(func(c): return tb.is_free(c))[0]
	boyz["cell"] = next
	tb._occ[next] = boyz["uid"]
	var hp := int(marines["total_hp"])
	tb._strike(marines, boyz, false)
	t.check(int(boyz["total_hp"]) <= 0 and int(marines["total_hp"]) < hp and tb.events.any(func(e): return e["t"] == "back" and e.get("last_blow", false)), "and a mob that falls strikes as it falls")
