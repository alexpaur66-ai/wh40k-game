extends RefCounted
## Spells stage 4 (decision 0057): the five psychic schools of 7th edition. A Librarian or a
## Sorcerer takes one, for good, at the first Great Shrine it studies in (the computer takes
## its class's pick), and the school's powers come like the hero's own. Its new rules: a
## push on the battlefield, flight, flames that burn attackers, steadfast minds, stacks
## turned against their own side, and scrying on the map. Run by tests/run_tests.gd from
## test_spells_stage4.

const SCHOOLS := ["biomancy", "divination", "pyromancy", "telekinesis", "telepathy"]

var t  # the test runner: t.check(cond, what), t.new_game(), t.make_hero(), t._side()


func run(runner) -> void:
	t = runner
	_schools_in_the_data()
	_who_takes_a_school()
	_a_person_is_asked_the_computer_takes_its_pick()
	_school_powers_come_by_rank()
	_paid_from_the_casters_own_pool()
	_push_on_the_battlefield()
	_flight_leaps()
	_burn_back()
	_dominate_in_quick_battle()
	_dominate_on_the_battlefield()
	_steadfast()
	_scry()
	_computer_weighs_the_schools()


func _schools_in_the_data() -> void:
	t.check(Powers.school_ids().size() == 5 and SCHOOLS.all(func(s): return Powers.school_ids().has(s)), "the five schools of 7th edition: %s" % str(Powers.school_ids()))
	var per := {}
	for id in GameData.powers:
		var p: Dictionary = GameData.powers[id]
		if SCHOOLS.has(p["discipline"]):
			per[p["discipline"]] = int(per.get(p["discipline"], 0)) + 1
			t.check(String(p["lore"]) == "canon" and String(p.get("flavour", "")) != "", "school power %s is a canon name with a flavour line" % id)
	var total := 0
	for s in per:
		total += int(per[s])
	t.check(total == 33, "33 school powers (%d)" % total)
	for s in SCHOOLS:
		var d: Dictionary = GameData.disciplines[s]
		t.check(d.get("school", false) and (d["classes"] as Array).is_empty() and String(d.get("text", "")) != "", "%s is a school no class holds as its own" % s)
	for c in GameData.hero_classes:
		t.check(not SCHOOLS.has(GameData.class_discipline(c)), "class %s keeps its own discipline" % c)


func _who_takes_a_school() -> void:
	var gs: GameState = t.new_game("space_marines", "sororitas")
	var lib: Dictionary = t.make_hero(gs, "librarian", 5, {"psychic_mastery": 2}, [])
	var sorc: Dictionary = t.make_hero(gs, "sorcerer", 5, {"psychic_mastery": 2}, [])
	var cap: Dictionary = t.make_hero(gs, "captain", 5, {}, [])
	var can: Dictionary = t.make_hero(gs, "canoness", 5, {}, [])
	t.check(Powers.school_due(lib, 4) and Powers.school_due(sorc, 4), "a Librarian and a Sorcerer take a school at a Great Shrine")
	t.check(not Powers.school_due(lib, 2), "not at the lesser shrine")
	t.check(not Powers.school_due(cap, 4) and not Powers.school_due(can, 4), "a Captain and a Canoness never do")
	t.check(Powers.set_school(cap, "biomancy") != "", "a Captain cannot be given one")
	t.check(Powers.set_school(lib, "smite") != "", "nor anyone a school that does not exist")
	t.check(Powers.set_school(lib, "pyromancy") == "" and Powers.school_of(lib) == "pyromancy", "a Librarian takes Pyromancy")
	t.check(Powers.set_school(lib, "telepathy") != "" and Powers.school_of(lib) == "pyromancy", "for good")
	t.check(not Powers.school_due(lib, 4), "and is not asked again")


func _a_person_is_asked_the_computer_takes_its_pick() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "space_marines", "hero_class": "librarian"},
		{"name": "B", "faction": "chaos", "hero_class": "sorcerer", "ai": "normal"}], 9)
	var lib: Dictionary = gs.heroes_of(0)[0]
	var sorc: Dictionary = gs.heroes_of(1)[0]
	lib["skills"]["psychic_mastery"] = 2
	sorc["skills"]["psychic_mastery"] = 2
	var town: Dictionary = gs.towns_of(0)[0]
	gs.player(0)["res"] = {"req": 99999, "prom": 99, "relics": 99}
	t.check(gs.choose_school(lib, "biomancy")["error"] != "", "no school before the Great Shrine")
	town["buildings"].append("power_hall_1")
	town["buildings"].append("power_hall_2")
	var events: Array = gs.study(lib, town)
	var asks: Array = events.filter(func(e): return e["type"] == "school")
	t.check(asks.size() == 1 and int(asks[0]["hero_id"]) == int(lib["id"]), "a person's Librarian at the Great Shrine is asked to choose (%s)" % str(events.map(func(e): return e["type"])))
	t.check(Powers.school_of(lib) == "" and gs.school_waiting(lib), "nothing is chosen for a person; the choice waits")
	t.check(gs.study(lib, town).any(func(e): return e["type"] == "school"), "and is asked again on the next visit")
	var r: Dictionary = gs.choose_school(lib, "telekinesis")
	t.check(String(r["error"]) == "" and Powers.school_of(lib) == "telekinesis", "a person chooses Telekinesis")
	t.check(lib["powers"].has("assail") and lib["powers"].has("crush") and not lib["powers"].has("shockwave"), "and masters its powers up to the rank's level at once")
	t.check(r["events"].size() == 1 and String(r["events"][0]["text"]).contains("Assail"), "a message names them")
	t.check(not gs.school_waiting(lib) and String(gs.choose_school(lib, "biomancy")["error"]) != "", "the choice is for good")
	t.check(gs.study(lib, town).filter(func(e): return e["type"] == "school").is_empty(), "and never asked again")
	# The computer's Sorcerer studies in its own stronghold: it takes its class's pick.
	var keep: Dictionary = gs.towns_of(1)[0]
	keep["buildings"].append("power_hall_1")
	keep["buildings"].append("power_hall_2")
	var ev2: Array = gs.study(sorc, keep)
	t.check(ev2.filter(func(e): return e["type"] == "school").is_empty() and Powers.school_of(sorc) == "telekinesis", "a computer's Sorcerer takes Telekinesis without asking (%s)" % Powers.school_of(sorc))
	t.check(sorc["powers"].has("assail") and sorc["powers"].has("telekine_dome"), "and learns it at once")


func _school_powers_come_by_rank() -> void:
	var gs: GameState = t.new_game("space_marines", "orks")
	var lib: Dictionary = t.make_hero(gs, "librarian", 3, {}, [])
	lib["subfaction"] = ""
	lib["powers"] = []
	lib["studied"] = 4
	Powers.set_school(lib, "pyromancy")
	Powers.sync(lib)
	t.check(lib["powers"].has("flame_breath") and lib["powers"].has("fire_shield") and not lib["powers"].has("fiery_form"), "an untrained Librarian knows the school's level 1 powers")
	lib["skills"] = {"psychic_mastery": 4}
	var learned := Powers.sync(lib)
	t.check(learned.has("inferno") and learned.has("sunburst") and learned.has("fiery_form"), "a Master knows them all (%s)" % str(learned))
	t.check(lib["powers"].has("smite") and lib["powers"].has("vortex_of_doom"), "beside the Librarius")
	var other: Dictionary = t.make_hero(gs, "librarian", 3, {"psychic_mastery": 4}, [])
	other["powers"] = []
	other["studied"] = 4
	Powers.sync(other)
	t.check(not other["powers"].any(func(id): return SCHOOLS.has(String(GameData.powers[id]["discipline"]))), "without a school, no school power")
	var staged: Dictionary = t.make_hero(gs, "sorcerer", 10, {"psychic_mastery": 4}, [])
	staged["powers"] = []
	Powers.learn_all(staged)
	t.check(Powers.school_of(staged) == "telekinesis" and staged["powers"].has("psychic_maelstrom"), "staged battles give a Sorcerer the class's pick, Telekinesis")


func _paid_from_the_casters_own_pool() -> void:
	var gs: GameState = t.new_game("chaos", "orks")
	var sorc: Dictionary = t.make_hero(gs, "sorcerer", 10, {"psychic_mastery": 4}, [])
	Powers.learn_all(sorc)
	var own: Array = t._side(gs, sorc, [{"unit": "chaos_marines", "count": 10}], "attacker")
	var p: Dictionary = GameData.powers["psychic_maelstrom"]
	t.check(Powers.home_discipline(p, own[0]) == GameData.class_discipline("sorcerer"), "a Sorcerer pays a school power from his own discipline (%s)" % Powers.home_discipline(p, own[0]))
	own[0]["pp"] = 0
	t.check(Powers.can_cast(own[0], "psychic_maelstrom").begins_with("Not enough"), "and cannot cast it without points")


func _push_on_the_battlefield() -> void:
	var tb := TacticalBattle.new({
		"context": "field", "seed": 3,
		"attacker": {"player": 0, "hero": _hero("librarian", "telekinesis"), "stacks": [{"unit": "tactical_marines", "count": 5}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "boyz", "count": 30}], "defense_bonus": 0},
	})
	var lib: Dictionary = tb.sides["attacker"][0]
	var boyz: Dictionary = tb.sides["defender"][0]
	_stand_beside(tb, lib, boyz)
	var before := Hex.distance(lib["cell"], boyz["cell"])
	lib["pp"] = 99
	tb._cast(lib, "assail", int(boyz["uid"]))
	var pushed: Array = tb.events.filter(func(e): return e["t"] == "move" and e.get("pushed", false))
	t.check(Hex.distance(lib["cell"], boyz["cell"]) > before and pushed.size() == 1, "Assail hurls the mob back (%d -> %d hexes)" % [before, Hex.distance(lib["cell"], boyz["cell"])])
	t.check(tb._occ.get(boyz["cell"], -1) == int(boyz["uid"]) and not tb._occ.values().count(int(boyz["uid"])) > 1, "and the field knows where it stands")


func _flight_leaps() -> void:
	var tb := TacticalBattle.new({
		"context": "field", "seed": 3,
		"attacker": {"player": 0, "hero": null, "stacks": [{"unit": "tactical_marines", "count": 5}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "boyz", "count": 10}], "defense_bonus": 0},
	})
	var marines: Dictionary = tb.sides["attacker"][0]
	t.check(not tb.has_trait(marines, "jump"), "Tactical Marines walk")
	marines["flight"] = 1
	t.check(tb.has_trait(marines, "jump"), "and leap like jump troops under Levitation")


func _burn_back() -> void:
	var gs: GameState = t.new_game("space_marines", "orks")
	var own: Array = t._side(gs, null, [{"unit": "tactical_marines", "count": 10}], "defender")
	var foes: Array = t._side(gs, null, [{"unit": "boyz", "count": 20}], "attacker")
	Powers.new_round({"attacker": foes, "defender": own})
	var marines: Dictionary = own[0]
	marines["burn_back"] = 5
	var ar := AutoResolver.new()
	ar.round_no = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	ar._blow(foes[0], marines, rng, [], [])
	t.check(not (foes[0].get("burns", {}) as Dictionary).is_empty(), "boyz who strike a unit wreathed in Fire Shield catch fire")
	var shooters: Array = t._side(gs, null, [{"unit": "gretchin", "count": 20}], "attacker")
	if not shooters.is_empty() and shooters[0]["ranged"]:
		ar._blow(shooters[0], marines, rng, [], [])
		t.check((shooters[0].get("burns", {}) as Dictionary).is_empty(), "those who shoot from afar do not")


func _dominate_in_quick_battle() -> void:
	var gs: GameState = t.new_game("chaos", "space_marines")
	var foes: Array = t._side(gs, null, [{"unit": "tactical_marines", "count": 10}, {"unit": "assault_intercessors", "count": 10}], "defender")
	var own: Array = t._side(gs, null, [{"unit": "chaos_marines", "count": 10}], "attacker")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var victim: Dictionary = foes[0]
	victim["controlled"] = 1
	victim["control_mode"] = "dominate"
	var target := Powers.controlled_target(victim, foes, own, rng)
	t.check(target == foes[1], "a dominated stack turns on its own side")
	t.check(int(victim["controlled"]) == 0 and Powers.controlled_target(victim, foes, own, rng).is_empty(), "for one turn")
	victim["controlled"] = 1
	victim["control_mode"] = "confuse"
	var near := func(o): return 1 if o == own[0] else 5
	t.check(Powers.controlled_target(victim, foes, own, rng, near) == own[0], "a bewildered stack strikes whoever stands nearest")
	# The curse itself: never on a hero, and a whole quick battle with it plays through.
	var sorc: Dictionary = _hero("sorcerer", "telepathy")
	var side: Array = t._side(gs, sorc, [{"unit": "chaos_marines", "count": 10}], "attacker")
	side[0]["pp"] = 99
	var ev := Powers.apply("dominate", side[0], side, foes, foes[0], rng)
	t.check(int(foes[0].get("controlled", 0)) == 1 and String(foes[0]["control_mode"]) == "dominate", "Dominate takes a troop stack (%s)" % str(ev.get("text", "")))
	var lib_side: Array = t._side(gs, _hero("librarian", ""), [{"unit": "tactical_marines", "count": 5}], "defender")
	Powers.apply("dominate", side[0], side, lib_side, lib_side[0], rng)
	t.check(int(lib_side[0].get("controlled", 0)) == 0, "but never a hero")
	var r: Dictionary = AutoResolver.new().resolve_now({"context": "field", "seed": 11,
		"attacker": {"player": 0, "hero": _hero("sorcerer", "telepathy"), "stacks": [{"unit": "chaos_marines", "count": 10}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "tactical_marines", "count": 10}, {"unit": "scouts", "count": 10}], "defense_bonus": 0}})
	t.check(String(r.get("winner", "")) != "", "a quick battle with a Telepathy Sorcerer ends (%s)" % String(r.get("winner", "")))
	# A cleansing lifts a turn still owed to the curse.
	var cursed: Array = t._side(gs, null, [{"unit": "tactical_marines", "count": 10}], "defender")
	cursed[0]["controlled"] = 1
	cursed[0]["control_mode"] = "dominate"
	Powers._cleanse(cursed[0], true)
	t.check(int(cursed[0].get("controlled", 0)) == 0, "a cleansed stack is no longer dominated")
	# Alone on its side, a dominated stack has nobody of its own to strike: it stands
	# bewildered, as on the battlefield, and does not strike the caster's side instead.
	var bewildered := ""
	for seed in range(1, 31):
		var h := _hero("sorcerer", "telepathy")
		h["powers_off"] = h["powers"].filter(func(id): return id != "dominate")
		var r2: Dictionary = AutoResolver.new().resolve_now({"context": "field", "seed": seed,
			"attacker": {"player": 0, "hero": h, "stacks": [{"unit": "chaos_marines", "count": 10}], "defense_bonus": 0},
			"defender": {"player": 1, "hero": null, "stacks": [{"unit": "tactical_marines", "count": 60}], "defense_bonus": 0}})
		var lines: Array = r2["log"].filter(func(l): return String(l).contains("bewildered") or String(l).contains(" turn on "))
		if not lines.is_empty():
			bewildered = String(lines[0])
			break
	t.check(bewildered.contains("bewildered"), "a dominated stack alone on its side stands bewildered in a quick battle (%s)" % bewildered)


func _dominate_on_the_battlefield() -> void:
	var tb := TacticalBattle.new({
		"context": "field", "seed": 5,
		"attacker": {"player": 0, "hero": null, "stacks": [{"unit": "chaos_marines", "count": 10}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "tactical_marines", "count": 10}, {"unit": "scouts", "count": 10}], "defense_bonus": 0},
	})
	var turned: Dictionary = tb.sides["defender"][0]
	var friend: Dictionary = tb.sides["defender"][1]
	turned["controlled"] = 1
	turned["control_mode"] = "dominate"
	var hp := int(friend["total_hp"])
	var guard := 0
	while not tb.over and int(turned.get("controlled", 0)) > 0 and guard < 30:
		if tb.active().is_empty():
			break
		tb.act({"type": "defend"})
		guard += 1
	t.check(tb.events.any(func(e): return e["t"] == "controlled" and String(e["side"]) == "defender"), "on the battlefield a dominated stack's turn plays itself")
	t.check(int(friend["total_hp"]) < hp, "and it strikes its own side (%d -> %d)" % [hp, int(friend["total_hp"])])


func _steadfast() -> void:
	var gs: GameState = t.new_game("space_marines", "chaos")
	var sorc: Dictionary = _hero("sorcerer", "telepathy")
	var side: Array = t._side(gs, sorc, [{"unit": "chaos_marines", "count": 10}], "attacker")
	var foes: Array = t._side(gs, null, [{"unit": "tactical_marines", "count": 10}], "defender")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	side[0]["pp"] = 99
	foes[0]["steadfast"] = 1
	var ev := Powers.apply("dominate", side[0], side, foes, foes[0], rng)
	t.check(int(foes[0].get("controlled", 0)) == 0 and ev["targets"][0]["status"].has("denied"), "Mental Fortitude: a steadfast stack is not dominated")
	Powers.apply("terrify", side[0], side, foes, foes[0], rng)
	t.check(int(foes[0].get("no_counter", 0)) <= 0, "nor frightened")
	foes[0]["steadfast"] = 0
	Powers.apply("terrify", side[0], side, foes, foes[0], rng)
	t.check(int(foes[0].get("no_counter", 0)) > 0 or foes[0].get("effects", []).has("terrify"), "without it, Terrify takes hold")


func _scry() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "space_marines", "hero_class": "librarian"},
		{"name": "B", "faction": "orks"}], 9)
	var lib: Dictionary = gs.heroes_of(0)[0]
	Powers.set_school(lib, "divination")
	lib["skills"]["psychic_mastery"] = 2
	lib["studied"] = 4
	Powers.sync(lib)
	lib["pp"] = 99
	t.check(lib["powers"].has("scriers_gaze") and Powers.map_powers(lib).has("scriers_gaze"), "Divination's Scrier's Gaze is a map power")
	var explored: Dictionary = gs.player(0)["explored"]
	var before := explored.size()
	t.check(gs.cast_map_power(lib, "scriers_gaze") == "", "it can be cast on the map")
	t.check(explored.size() > before, "and charts land around the hero (%d -> %d hexes)" % [before, explored.size()])


## Every school weighed by the computer's power picker: each casts in a staged battle.
func _computer_weighs_the_schools() -> void:
	var gs: GameState = t.new_game("space_marines", "orks")
	var silent: Array = []
	for s in SCHOOLS:
		var lib := _hero("librarian", s)
		var own: Array = t._side(gs, lib, [{"unit": "tactical_marines", "count": 10}, {"unit": "assault_intercessors", "count": 5}], "attacker")
		var foes: Array = t._side(gs, null, [{"unit": "boyz", "count": 30}, {"unit": "gretchin", "count": 20}], "defender")
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var cast := {}
		for i in 12:
			own[0]["pp"] = 99
			own[0]["cast"] = []
			var pick := Powers.auto_pick(own[0], own, foes, rng, false)
			var pid := String(pick.get("power", ""))
			if pid != "" and String(GameData.powers[pid]["discipline"]) == s:
				cast[pid] = true
			if pid == "":
				break
			(own[0]["powers"] as Array).erase(pid)   # then the next best
		if cast.is_empty():
			silent.append(s)
	t.check(silent.is_empty(), "the computer finds a use for each school's powers (none from: %s)" % str(silent))


# --- Helpers -------------------------------------------------------------------------------

## A level 10 Master of the class with the school (none for ""), every power known.
func _hero(class_id: String, school: String) -> Dictionary:
	var gs: GameState = t.new_game("space_marines", "chaos")
	var h: Dictionary = t.make_hero(gs, class_id, 10, {"psychic_mastery": 4}, [])
	h["subfaction"] = ""
	h["powers"] = []
	if school != "":
		Powers.set_school(h, school)
	else:
		h["school"] = "none"   # keeps learn_all from choosing one
	Powers.learn_all(h)
	if school == "":
		h.erase("school")
	return h


## Puts `b` on a free hex next to `a`.
func _stand_beside(tb: TacticalBattle, a: Dictionary, b: Dictionary) -> void:
	tb._occ.erase(b["cell"])
	var next: Vector2i = Hex.neighbors(a["cell"]).filter(func(c): return tb.is_free(c))[0]
	b["cell"] = next
	tb._occ[next] = b["uid"]
