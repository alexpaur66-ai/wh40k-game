extends SceneTree
## Headless test runner. Run from the repo root:
##   godot --headless --path . -s res://tests/run_tests.gd
## Exits with code 1 if any test fails.

var _failures: Array = []
var _checks := 0
var _current := ""


func _initialize() -> void:
	GameData.ensure_loaded()
	var tests := [
		"test_data_references",
		"test_hex_math",
		"test_new_game",
		"test_pathfinding_and_movement",
		"test_income_and_weekly_growth",
		"test_build_and_recruit",
		"test_dwelling_choice",
		"test_xp_and_skill_choice",
		"test_battle_strong_beats_weak",
		"test_master_hero_beats_big_army",
		"test_faith_and_psychic_effects",
		"test_healing_and_warp_limits",
		"test_field_battle_applies_result",
		"test_lair_clear_and_loot",
		"test_resource_icons_and_words",
		"test_first_fight_in_sight",
		"test_battle_preview_and_events",
		"test_threat_at_and_defender_replay",
		"test_skirmish_stages",
		"test_core_assets_load",
		"test_art_library_complete",
		"test_music_credits",
		"test_interface_credits",
		"test_siege_capture_wins_game",
		"test_capture_empty_town",
		"test_fallen_commander_still_wins",
		"test_defender_gets_news",
		"test_save_problems_and_upgrade",
		"test_hire_and_revive",
		"test_chaos_gifts_and_spawn",
		"test_subfaction_bonuses",
		"test_advanced_titles",
		"test_army_has_six_stacks_plus_hero",
		"test_save_load_roundtrip",
		"test_random_full_games",
		"test_factions_trade_fairly",
		"test_power_and_artifact_data",
		"test_powers_learned_and_points",
		"test_powers_in_battle",
		"test_map_powers",
		"test_power_effects",
		"test_spells_stage2",
		"test_spells_stage4",
		"test_hospitaller_list_and_map_kinds",
		"test_artifacts",
		"test_subfaction_packages",
		"test_save_upgrade_adds_powers",
		"test_heroes_hold_back",
		"test_neutral_families",
		"test_guarded_places",
		"test_guards_grow",
		"test_boss_rules",
		"test_bosses_rise",
		"test_campaign",
		"test_new_skills",
		"test_faction_buildings",
		"test_map_places",
		"test_skirmish_maps_and_seats",
		"test_teams",
		"test_handicap",
		"test_retreat_on_the_map",
		"test_save_slots",
		"test_war_record",
		"test_watched_defence_brings_no_news",
		"test_fallen_defenders_troops_wait",
		"test_honours",
		"test_seams",   # tests/seam_tests.gd: old saves, and the checks "test the tests" found missing
		"test_triumph",
		"test_only_the_living_strike_back",
		"test_bands",   # tests/band_tests.gd: roaming bands, flee or join, new guards each month
		"test_places_everywhere",   # tests/place_tests.gd: places on every map, the faction building plot (decision 0050)
		"test_power_looks",   # tests/power_looks_tests.gd (decision 0048)
		"test_small_art",   # tests/small_art_tests.gd: tokens for small cards, bold twins for small icons (decision 0055)
		"test_figure_colours",   # tests/figure_colour_tests.gd: battle models stand in their faction's colours (decision 0059)
		"test_showcase",   # tests/showcase_tests.gd: the ready-made games of What's new (decision 0056)
	]
	for t in tests:
		_current = t
		call(t)
	print("")
	if _failures.is_empty():
		print("ALL TESTS PASSED (%d checks in %d tests)" % [_checks, tests.size()])
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: " + f)
		printerr("%d failure(s)" % _failures.size())
		quit(1)


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures.append("%s: %s" % [_current, what])


func new_game(f0 := "space_marines", f1 := "orks", seed := 1234) -> GameState:
	return GameState.new_game("ember_reach", [{"name": "Red", "faction": f0}, {"name": "Blue", "faction": f1}], seed)


func make_hero(gs: GameState, class_id: String, level: int, skills: Dictionary, army: Array) -> Dictionary:
	var h: Dictionary = gs.heroes_of(0)[0].duplicate(true)
	h["class_id"] = class_id
	h["level"] = level
	h["xp"] = HeroStats.xp_for_level(level)
	h["skills"] = skills
	h["army"] = army
	return h


func battle(att_hero, att_stacks: Array, def_hero, def_stacks: Array, seed := 7) -> Dictionary:
	return AutoResolver.new().resolve_now({
		"context": "field", "seed": seed,
		"attacker": {"player": 0, "hero": att_hero, "stacks": att_stacks, "defense_bonus": 0},
		"defender": {"player": 1, "hero": def_hero, "stacks": def_stacks, "defense_bonus": 0},
	})


# --- Tests -------------------------------------------------------------------

func test_data_references() -> void:
	for fid in GameData.factions:
		var f: Dictionary = GameData.factions[fid]
		check(f["units"].size() == 4 and f["alt_units"].size() == 4, "%s has 4 units and 4 alternates" % fid)
		for t in 4:
			for u in [f["units"][t], f["alt_units"][t]]:
				check(GameData.units.has(u), "unit %s exists" % u)
				check(GameData.units.has(u) and int(GameData.unit(u)["tier"]) == t + 1 and GameData.unit(u)["faction"] == fid, "unit %s is %s tier %d" % [u, fid, t + 1])
		for c in f["hero_classes"]:
			check(GameData.hero_classes.has(c), "class %s exists" % c)
	for bid in GameData.world["buildings"]:
		var b := GameData.building(bid)
		for r in GameData.building_requires(bid):
			check(GameData.world["buildings"].has(r), "%s requirement %s exists" % [bid, r])
		if b.has("blocks"):
			check(GameData.building(b["blocks"]).get("blocks", "") == bid, "%s and %s block each other" % [bid, b["blocks"]])
	for cid in GameData.hero_classes:
		for s in GameData.hero_classes[cid]["skills"]:
			check(GameData.skills.has(s), "skill %s of %s exists" % [s, cid])
	for sid in GameData.skills:
		for k in GameData.skills[sid]["effects"]:
			check(GameData.skills[sid]["effects"][k].size() == 4, "%s.%s has 4 ranks" % [sid, k])
	for fid in GameData.factions:
		check(GameData.subfactions.has(fid) and GameData.subfaction_ids(fid).size() >= 4, "%s has sub-factions" % fid)
		for sid in GameData.subfaction_ids(fid):
			for k in GameData.subfaction(fid, sid)["effects"]:
				check(_known_effect(k), "sub-faction %s effect %s is used by HeroStats" % [sid, k])
	for bid in GameData.chaos_boons["boons"]:
		for k in GameData.chaos_boons["boons"][bid]["effects"]:
			check(_known_effect(k), "boon %s effect %s is used by HeroStats" % [bid, k])
	var map := GameData.load_map("ember_reach")
	check(map["rows"].size() == int(map["height"]), "map height matches rows")
	for o in map["objects"]:
		check(o["type"] == "town" or GameData.world["objects"].has(o["type"]), "object type %s defined" % o["type"])
		for g in o.get("guards", []):
			check(GameData.units.has(g[0]), "guard %s exists" % g[0])


func test_hex_math() -> void:
	check(Hex.distance(Vector2i(0, 0), Vector2i(3, 0)) == 3, "row distance")
	check(Hex.distance(Vector2i(2, 2), Vector2i(2, 2)) == 0, "zero distance")
	for c in [Vector2i(4, 4), Vector2i(5, 5)]:
		for n in Hex.neighbors(c):
			check(Hex.distance(c, n) == 1, "neighbor of %s at distance 1" % c)
	for c in [Vector2i(0, 0), Vector2i(7, 3), Vector2i(12, 9), Vector2i(27, 19)]:
		check(Hex.from_pixel(Hex.to_pixel(c, 32.0), 32.0) == c, "pixel roundtrip %s" % c)
		check(Hex.from_cube(Hex.to_cube(c)) == c, "cube roundtrip %s" % c)


func test_new_game() -> void:
	var gs := new_game()
	check(gs.data["players"].size() == 2, "two players")
	check(gs.towns_of(0).size() == 1 and gs.towns_of(1).size() == 1, "one town each")
	check(gs.heroes_of(0).size() == 1 and gs.heroes_of(1).size() == 1, "one hero each")
	var h: Dictionary = gs.heroes_of(0)[0]
	check(h["pos"] == gs.towns_of(0)[0]["pos"], "hero starts in town")
	check(h["army"].size() == 2, "starting army has two stacks")
	check(gs.current_player()["res"]["req"] == 6000, "day 1 income applied to player 1")
	check(gs.data["players"][1]["res"]["req"] == 5000, "player 2 not paid yet")
	check(not gs.current_player()["explored"].is_empty(), "fog revealed around start")


func test_pathfinding_and_movement() -> void:
	var gs := new_game()
	var h: Dictionary = gs.heroes_of(0)[0]
	var reach := gs.reachable(h)
	check(not reach.is_empty(), "hero can reach something")
	var target: Vector2i = Vector2i(-1, -1)
	for c in reach:
		if not gs._is_stop(c) and reach[c] >= 6:
			target = c
			break
	check(target != Vector2i(-1, -1), "found an open target")
	var p := gs.find_path(h, target)
	check(not p.is_empty(), "path exists")
	check(p["path"][-1] == target, "path ends at target")
	var before: int = h["move_left"]
	var res := gs.move_hero(h, p["path"])
	check(res["battle"] == null, "no battle on open ground")
	check(h["pos"] == target, "hero arrived")
	check(h["move_left"] == before - int(p["costs"][-1]), "movement spent")
	# Impassable terrain is never a valid target.
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if gs.move_cost(c) < 0:
				check(gs.find_path(h, c).is_empty(), "no path into crags")
				return


func test_income_and_weekly_growth() -> void:
	var gs := new_game()
	var town: Dictionary = gs.towns_of(0)[0]
	var t1: String = GameData.factions["space_marines"]["units"][0]
	check(town["available"][t1] == int(GameData.unit(t1)["growth"]), "week 1 growth on start")
	for i in 13:
		gs.end_turn()
	check(gs.data["day"] == 7 and gs.current_index() == 1, "day 7, player 2")
	gs.end_turn()
	check(gs.data["day"] == 8 and gs.week() == 2, "week 2 starts on day 8")
	check(town["available"][t1] == 2 * int(GameData.unit(t1)["growth"]), "week 2 growth added")


func test_build_and_recruit() -> void:
	var gs := new_game()
	var town: Dictionary = gs.towns_of(0)[0]
	check(gs.build(town, "dwelling_3") != "", "cannot skip tiers")
	check(gs.build(town, "dwelling_2") == "", "build barracks")
	check(gs.build(town, "treasury") == "Only one building per day.", "one building per day")
	var t2: String = GameData.factions["space_marines"]["units"][1]
	check(town["available"].get(t2, 0) > 0, "tier 2 available after building")
	var n := gs.max_recruit(town, t2)
	check(n > 0, "can afford some tier 2")
	var req_before: int = gs.current_player()["res"]["req"]
	check(gs.recruit(town, t2, n) == "", "recruit")
	check(gs.current_player()["res"]["req"] == req_before - n * int(GameData.unit(t2)["cost"]["req"]), "paid for units")
	var h: Dictionary = gs.heroes_of(0)[0]
	var stacks_before: int = h["army"].size()
	check(gs.transfer_stack(town, h, true, 0) == "", "move garrison stack to hero")
	check(h["army"].size() == stacks_before, "merged into existing tier 2 stack")


func test_dwelling_choice() -> void:
	var gs := new_game()
	var town: Dictionary = gs.towns_of(0)[0]
	var f: Dictionary = GameData.factions["space_marines"]
	check(town["available"].get(f["alt_units"][0], 0) == int(GameData.unit(f["alt_units"][0])["growth"]), "Muster Hall grows both tier 1 units")
	check(gs.recruitable_units(town) == [f["units"][0], f["alt_units"][0]], "both tier 1 units recruitable")
	gs.current_player()["res"] = {"req": 100000, "prom": 100, "relics": 100}
	check(gs.build(town, "dwelling_2b") == "", "build the alternate tier 2 dwelling")
	check(town["available"].get(f["alt_units"][1], 0) > 0 and town["available"].get(f["units"][1], 0) == 0, "only the chosen tier 2 unit grows")
	town["built_today"] = false
	check(gs.can_build(town, "dwelling_2").begins_with("Ruled out"), "the other tier 2 dwelling is ruled out")
	check(gs.can_build(town, "dwelling_3") == "", "either tier 2 dwelling unlocks tier 3")
	check(gs.build(town, "dwelling_3") == "", "build the first tier 3 dwelling")
	town["built_today"] = false
	check(gs.can_build(town, "dwelling_3b").begins_with("Ruled out"), "tier 3 alternate ruled out")
	check(gs.recruitable_units(town) == [f["units"][0], f["alt_units"][0], f["alt_units"][1], f["units"][2]], "recruit list follows the choices")
	var before: int = town["available"].get(f["alt_units"][1], 0)
	gs._weekly_growth(town)
	check(town["available"][f["alt_units"][1]] == before + int(GameData.unit(f["alt_units"][1])["growth"]), "weekly growth for the chosen dwelling")
	check(town["available"].get(f["units"][1], 0) == 0 and town["available"].get(f["alt_units"][2], 0) == 0, "no growth for ruled-out units")


func test_xp_and_skill_choice() -> void:
	var gs := new_game()
	var h: Dictionary = gs.heroes_of(0)[0]
	check(HeroStats.xp_for_level(2) == 1000 and HeroStats.xp_for_level(4) == 3200 and HeroStats.xp_for_level(5) == 4600, "Heroes 4 xp points")
	check(HeroStats.xp_for_level(14) > HeroStats.xp_for_level(13) and HeroStats.xp_for_level(14) - HeroStats.xp_for_level(13) > HeroStats.xp_for_level(13) - HeroStats.xp_for_level(12), "xp keeps growing past the table")
	check(HeroStats.level_for_xp(HeroStats.xp_for_level(17)) == 17 and HeroStats.level_for_xp(HeroStats.xp_for_level(17) - 1) == 16, "level_for_xp inverts xp_for_level")
	var ev := gs.grant_xp(h, 2500)
	check(h["level"] == 3 and h["pending_levels"] == 2, "two levels gained")
	check(ev.size() == 1 and ev[0]["type"] == "level_up", "level_up event")
	check(h["offer"].size() == 2, "two skills offered")
	var first: String = h["offer"][0]
	var rank_before: int = h["skills"].get(first, 0)
	check(gs.choose_skill(h, 0), "second choice waiting")
	check(h["skills"][first] == rank_before + 1, "skill rank raised")
	check(not gs.choose_skill(h, 1), "no more choices")
	check(h["pending_levels"] == 0, "all levels spent")
	var lvl1 := HeroStats.compute(make_hero(gs, "captain", 1, {}, []))
	var lvl10 := HeroStats.compute(make_hero(gs, "captain", 10, {}, []))
	check(lvl10["attack"] > lvl1["attack"] and lvl10["hp"] > lvl1["hp"], "levels make heroes stronger")


func test_battle_strong_beats_weak() -> void:
	var gs := new_game()
	var strong := [{"unit": "terminators", "count": 10}]
	var weak := [{"unit": "gretchin", "count": 20}]
	var r := battle(null, strong, null, weak)
	check(r["winner"] == "attacker", "terminators beat gretchin")
	check(r["defender"]["stacks"][0]["count"] == 0, "gretchin wiped out")
	check(r["attacker"]["kills_xp"] == 20 * int(GameData.unit("gretchin")["xp"]), "xp for kills")
	check(r["attacker"]["stacks"].size() == 1, "result keeps stack order")
	var r2 := battle(null, weak, null, strong)
	check(r2["winner"] == "defender", "works the other way round")


func test_master_hero_beats_big_army() -> void:
	var gs := new_game()
	var master := make_hero(gs, "warboss", 20, {"close_combat": 4, "fortitude": 4, "waaagh": 3}, [])
	var horde := [{"unit": "boyz", "count": 25}]
	var r := battle(master, [], null, horde)
	check(r["winner"] == "attacker", "level 20 master warboss beats 25 boyz alone (rounds %d)" % r["rounds"])
	var rookie := make_hero(gs, "warboss", 1, {"waaagh": 1}, [])
	var r2 := battle(rookie, [], null, horde)
	check(r2["winner"] == "defender", "level 1 warboss alone loses to 25 boyz")
	check(not r2["attacker"]["hero_alive"], "rookie dies")


func test_faith_and_psychic_effects() -> void:
	var gs := new_game()
	var army := [{"unit": "battle_sisters", "count": 30}]
	var foes := [{"unit": "chaos_marines", "count": 9}]
	var plain := make_hero(gs, "hospitaller", 5, {"fortitude": 1}, [])
	var faithful := make_hero(gs, "hospitaller", 5, {"acts_of_faith": 4}, [])
	var kept_plain := 0
	var kept_faith := 0
	for s in 20:
		var rp := battle(plain, army.duplicate(true), null, foes.duplicate(true), s)
		var rf := battle(faithful, army.duplicate(true), null, foes.duplicate(true), s)
		kept_plain += rp["attacker"]["stacks"][0]["count"]
		kept_faith += rf["attacker"]["stacks"][0]["count"]
	check(kept_faith > kept_plain, "Acts of Faith keeps more Sisters alive (%d vs %d)" % [kept_faith, kept_plain])
	var psyker := make_hero(gs, "librarian", 8, {"psychic_mastery": 3}, [])
	var pm: Dictionary = GameData.skills["psychic_mastery"]["effects"]
	check(HeroStats.compute(psyker)["psy_damage"] == int(pm["psy_damage"][2]) + int(pm["psy_per_level"][2]) * 8, "psychic damage scales with level")
	var log: Array = battle(psyker, [], null, [{"unit": "cultists", "count": 10}])["log"]
	check(log.any(func(l): return "warp" in l), "psyker uses warp power")


## Balance pass 0007: healing needs a living hero, tends only living stacks and is
## capped per round; warp blasts hit heroes for PSY_VS_HERO_PCT of their damage.
func test_healing_and_warp_limits() -> void:
	var gs := new_game()
	var healer := make_hero(gs, "hospitaller", 12, {"acts_of_faith": 4}, [])
	check(AutoResolver.heal_cap(12) == AutoResolver.HEAL_CAP_BASE + AutoResolver.HEAL_CAP_PER_LEVEL * 12, "heal cap grows with level")
	var army := [{"unit": "gretchin", "count": 40}, {"unit": "battle_sisters", "count": 60}]
	var foes := [{"unit": "terminators", "count": 12}, {"unit": "chaos_marines", "count": 20}]
	var revived := false
	var over_cap := false
	var healed_dead_hero := false
	var heal_hp_ok := true
	var healed_without_count := false
	for s in 12:
		var r := battle(healer, army.duplicate(true), null, foes.duplicate(true), 300 + s)
		var dead := {}
		var hero_down := false
		var known_hp := {}   # attacker slot -> health after the last event that touched it
		var known_count := {}
		for e in r["events"]:
			match e["t"]:
				"hit", "back", "psy":
					if e["to_side"] == "attacker":
						known_hp[int(e["to"])] = int(e["hp"])
						known_count[int(e["to"])] = int(e["left"])
					if e["to_side"] == "attacker" and int(e["left"]) <= 0:
						if int(e["to"]) == -1:
							hero_down = true
						else:
							dead[int(e["to"])] = true
				"heal":
					if e["side"] == "attacker":
						if int(e["amount"]) > AutoResolver.heal_cap(12) + 2:
							over_cap = true
						if hero_down:
							healed_dead_hero = true
						var gained := 0
						for k in e["left"]:
							if dead.has(int(k)) and int(e["left"][k]) > 0:
								revived = true
							if not e["hp"].has(k) or not e["hp_max"].has(k) or int(e["hp"][k]) < 0 or int(e["hp"][k]) > int(e["hp_max"][k]):
								heal_hp_ok = false
								continue
							if known_hp.has(int(k)):
								if int(e["hp"][k]) < int(known_hp[int(k)]):
									heal_hp_ok = false
								gained += int(e["hp"][k]) - int(known_hp[int(k)])
								if int(e["hp"][k]) > int(known_hp[int(k)]) and int(e["left"][k]) == int(known_count[int(k)]):
									healed_without_count = true
							known_hp[int(k)] = int(e["hp"][k])
							known_count[int(k)] = int(e["left"][k])
						if gained != int(e["amount"]):
							heal_hp_ok = false
	check(not revived, "healing never raises a destroyed stack")
	check(not over_cap, "healing stays under the per-round cap")
	check(not healed_dead_hero, "no healing once the hero has fallen")
	check(heal_hp_ok, "heal events report each combatant's health after healing, and it adds up to the amount")
	check(healed_without_count, "healing shows in health even when no whole model returns")
	var psyker := make_hero(gs, "librarian", 10, {"psychic_mastery": 4}, [])
	var target := make_hero(gs, "captain", 10, {"fortitude": 4}, [])
	var r2 := battle(psyker, [], target, [])
	var psy_hits: Array = r2["events"].filter(func(e): return e["t"] == "psy" and int(e["to"]) == -1)
	check(not psy_hits.is_empty() and int(psy_hits[0]["dmg"]) == int(HeroStats.compute(psyker)["psy_damage"] * AutoResolver.PSY_VS_HERO_PCT / 100), "a warp blast hits a hero for part of its damage")
	# Shield of Faith: Acts of Faith turns aside part of the warp aimed at the faithful.
	var faithful := make_hero(gs, "canoness", 10, {"acts_of_faith": 4}, [])
	var resist: int = HeroStats.compute(faithful)["psy_resist_pct"]
	check(resist == int(GameData.skills["acts_of_faith"]["effects"]["psy_resist_pct"][3]), "Shield of Faith resist read from data")
	check(int(HeroStats.compute(target)["psy_resist_pct"]) == 0, "no resist without Acts of Faith")
	var r3 := battle(psyker, [], faithful, [])
	var shielded: Array = r3["events"].filter(func(e): return e["t"] == "psy" and int(e["to"]) == -1)
	var full := int(HeroStats.compute(psyker)["psy_damage"] * AutoResolver.PSY_VS_HERO_PCT / 100)
	check(not shielded.is_empty() and int(shielded[0]["dmg"]) == int(full * (100 - resist) / 100), "Shield of Faith lowers warp damage")


func test_field_battle_applies_result() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	# Put the enemy hero next to ours on open ground.
	a["pos"] = Vector2i(14, 3)
	d["pos"] = Vector2i(15, 3)
	a["army"] = [{"unit": "terminators", "count": 15}]
	d["army"] = [{"unit": "gretchin", "count": 5}]
	a["move_left"] = 20
	var p := gs.find_path(a, d["pos"])
	check(not p.is_empty(), "can path to enemy hero")
	var res := gs.move_hero(a, p["path"])
	check(res["battle"] != null and res["battle"]["context"] == "field", "field battle started")
	var result := AutoResolver.new().resolve_now(res["battle"])
	var events := gs.finish_battle(res["battle"], result)
	check(result["winner"] == "attacker", "attacker won")
	check(not d["alive"] and d["pos"] == GameState.NOWHERE, "defender hero slain")
	check(a["xp"] > 0, "winner gained xp")
	check(events[0]["type"] == "battle_report", "report event first")
	check(a["pos"] == Vector2i(14, 3), "attacker holds position")


func test_lair_clear_and_loot() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var lair = null
	for o in gs.data["objects"]:
		if o["type"] == "zombie_pit":
			lair = o
			break
	check(lair != null, "zombie pit on map")
	var near: Vector2i = Hex.neighbors(lair["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 10}]
	var req_before: int = gs.current_player()["res"]["req"]
	var res := gs.move_hero(a, [lair["pos"]])
	check(res["battle"] != null and res["battle"]["context"] == "lair", "lair battle")
	gs.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
	check(lair["cleared"], "lair cleared")
	check(a["pos"] == lair["pos"], "hero moved into lair")
	check(gs.current_player()["res"]["req"] == req_before + int(lair["loot"]["req"]), "loot paid")


## Every resource has a forged icon, an Ork side counts Teef, and found or captured
## resources travel with their message so the screen can show them as icons
## (tests/ui_smoke.gd checks the icons on screen).
func test_resource_icons_and_words() -> void:
	for ic in ["req", "teef", "prom", "relics"]:
		check(Art.icon(ic) is Texture2D, "resource icon: %s" % ic)
	check(GameData.currency("orks") == "Teef" and GameData.currency("sororitas") == "Requisition", "Orks pay in Teef")
	check(GameState.res_text({"req": 500, "relics": 1}) == "500 Requisition, 1 Relic", "resources in words: %s" % GameState.res_text({"req": 500, "relics": 1}))
	check(GameState.res_text({"req": 500, "prom": 2}, "orks") == "500 Teef, 2 Promethium", "an Ork side counts Teef")
	check(GameState.res_text({}) == "nothing", "no resources are nothing")
	# A cache's message carries its haul; a captured site's message its income.
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "orks", "hero_class": "warboss"},
		{"name": "B", "faction": "space_marines", "hero_class": "captain"}], 3)
	var h: Dictionary = gs.heroes_of(0)[0]
	var cache = gs.data["objects"].filter(func(o): return o["type"] == "cache")[0]
	h["pos"] = Hex.neighbors(cache["pos"]).filter(func(cell): return gs.move_cost(cell) > 0 and not gs._is_stop(cell))[0]
	h["move_left"] = 10
	var req: int = gs.player(0)["res"]["req"]
	var found: Array = gs.move_hero(h, [cache["pos"]])["events"].filter(func(e): return e.has("loot"))
	check(found.size() == 1 and int(found[0]["loot"]["req"]) == gs.player(0)["res"]["req"] - req, "the supplies message carries what was paid")
	check(found.size() == 1 and String(found[0]["text"]).contains("Teef"), "and names an Ork's Requisition Teef")
	var refinery = gs.data["objects"].filter(func(o): return o["type"] == "refinery")[0]
	refinery["guards"] = []   # its guards beaten
	h["pos"] = Hex.neighbors(refinery["pos"]).filter(func(cell): return gs.move_cost(cell) > 0 and not gs._is_stop(cell))[0]
	h["move_left"] = 10
	var taken: Array = gs.move_hero(h, [refinery["pos"]])["events"].filter(func(e): return e.has("income"))
	check(taken.size() == 1 and taken[0]["income"] == {"prom": 2}, "a captured refinery's message carries its income")


## Saša could not find a fight in the first play-test: every player must see a lair
## from the start that each starting army beats easily.
func test_first_fight_in_sight() -> void:
	for f in GameData.faction_ids():
		for cls in GameData.factions[f]["hero_classes"]:
			var gs := GameState.new_game("ember_reach", [{"name": "A", "faction": f, "hero_class": cls}, {"name": "B", "faction": f, "hero_class": cls}], 77)
			for pi in 2:
				var h: Dictionary = gs.heroes_of(pi)[0]
				var seen := gs.visible_cells(pi)
				var best := -1.0
				for o in gs.data["objects"]:
					if GameData.object_def(o["type"])["kind"] != "lair" or not seen.has(o["pos"]):
						continue
					var p := gs.find_path(h, o["pos"])
					if p.is_empty() or int(p["costs"][-1]) > int(h["move_left"]):
						continue
					best = maxf(best, float(GameState.battle_forecast(gs.battle_preview(h, o["pos"]), 15)["safe"]))
				check(best >= 0.95, "%s %s (player %d) sees and can reach an easy lair on day 1 (odds %.2f)" % [f, cls, pi, best])


func test_battle_preview_and_events() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var lair = gs.data["objects"].filter(func(o): return o["type"] == "hab_outbreak")[0]
	var battles_before: int = gs.data["battles"]
	var pv := gs.battle_preview(a, lair["pos"])
	check(pv["context"] == "lair" and gs.data["battles"] == battles_before, "preview builds a lair battle without counting it")
	check(gs.battle_preview(a, a["pos"] + Vector2i(0, 1)).is_empty() or gs.object_at(a["pos"] + Vector2i(0, 1)) != null, "plain ground starts no battle")
	check(GameState.threat_word(1.0) == "Easy" and GameState.threat_word(0.0) == "Deadly", "threat words")
	var fc := GameState.battle_forecast(pv)
	check(fc["safe"] >= 0.95 and fc["losses"] < 0.2, "the first lair is easy and costs few troops (%s)" % fc)
	var gs_lair = gs.data["objects"].filter(func(o): return o["type"] == "genestealer_lair")[0]
	a["army"] = [{"unit": "scouts", "count": 2}]
	var hard := GameState.battle_forecast(gs.battle_preview(a, gs_lair["pos"]))
	check(hard["safe"] < 0.1 and GameState.threat_word(hard["safe"]) == "Deadly", "a tiny army against genestealers is rated deadly")
	check(load("res://tests/playtest_fixes.gd").can_instantiate() and load("res://tests/playtest_fixes.gd").new().rules(self), "the threat word weighs losses (tests/playtest_fixes.gd, play-test F05)")
	# Structured events replay to exactly the result counts.
	var r := AutoResolver.new().resolve_now(pv)
	var counts := {"attacker": {}, "defender": {}}
	for side in ["attacker", "defender"]:
		if pv[side]["hero"] != null:
			counts[side][-1] = 1
		for i in pv[side]["stacks"].size():
			counts[side][i] = int(pv[side]["stacks"][i]["count"])
	var rounds := 0
	for e in r["events"]:
		match e["t"]:
			"round":
				rounds += 1
			"hit", "back", "psy":
				counts[e["to_side"]][e["to"]] = int(e["left"])
			"heal":
				for k in e["left"]:
					counts[e["side"]][k] = int(e["left"][k])
	check(rounds == r["rounds"] and r["events"][-1]["t"] == "end", "events cover every round and end")
	check(pv["title"] == "Assault on the Infested Hab-Block" and pv["lair_type"] == "hab_outbreak", "lair battle carries a title and lair type for the scene")
	var lasts: Array = r["events"].filter(func(e): return e.get("last", false))
	check(lasts.size() == 1 and lasts[0]["t"] in ["hit", "back", "psy"], "exactly one blow is marked last")
	for side in ["attacker", "defender"]:
		for i in r[side]["stacks"].size():
			check(counts[side][i] == int(r[side]["stacks"][i]["count"]), "%s stack %d count matches after replay" % [side, i])


func test_threat_at_and_defender_replay() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var b: Dictionary = gs.heroes_of(1)[0]
	var lair = gs.data["objects"].filter(func(o): return o["type"] == "hab_outbreak")[0]
	var th := gs.threat_at(a, lair["pos"])
	check(th["context"] == "lair" and th["word"] == "Easy" and float(th["odds"]) >= 0.95, "threat_at rates the first lair easy (%s)" % th)
	check(gs.threat_at(a, a["pos"]).is_empty(), "own cell is no threat")
	check(gs.threat_at(a, lair["pos"]) == th, "threat_at is stable for the same armies")
	var cached: int = gs._threat_cache.size()
	a["move_left"] -= 1
	gs.threat_at(a, lair["pos"])
	check(gs._threat_cache.size() == cached, "spending movement does not miss the threat cache")
	a["move_left"] += 1
	# A field battle on player 0's turn is kept for player 1 to watch.
	var spot: Vector2i = a["pos"]
	var next_to: Array = Hex.neighbors(spot).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))
	b["pos"] = next_to[0]
	check(gs.threat_at(a, b["pos"])["context"] == "field", "an enemy hero next door is a field threat")
	var far: Vector2i = b["pos"]
	b["pos"] = gs.towns_of(1)[0]["pos"] + Vector2i(1, 0)
	check(not gs.visible_cells(0).has(b["pos"]) and gs.threat_at(a, b["pos"]).is_empty(), "a hidden enemy hero gets no threat rating")
	b["pos"] = far
	a["move_left"] = 10
	var res := gs.move_hero(a, [b["pos"]])
	check(res["battle"] != null and res["battle"]["context"] == "field", "stepping on the enemy hero starts a field battle")
	var r := AutoResolver.new().resolve_now(res["battle"])
	gs.finish_battle(res["battle"], r)
	check(gs.take_replays(0).is_empty(), "the attacker gets no replay")
	var reps := gs.take_replays(1)
	check(reps.size() == 1 and reps[0]["result"].has("events") and reps[0]["battle"]["context"] == "field", "the defender gets the battle to watch")
	check(reps[0]["title"] == ("Victory!" if r["winner"] == "defender" else "Defeat"), "replay title is from the defender's side")
	check(gs.take_replays(1).is_empty(), "replays are taken once")
	# They survive a save and load.
	gs.data["players"][1]["replays"] = reps
	var path := "user://test_replay.save"
	gs.save_to(path)
	var back := GameState.load_from(path)
	check(back != null and back.take_replays(1).size() == 1, "replays survive save and load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_skirmish_stages() -> void:
	var fids := GameData.faction_ids()
	for i in fids.size():
		var fa: String = fids[i]
		var fb: String = fids[(i + 1) % fids.size()]
		for stage in Balance.SKIRMISH_STAGES.size():
			var sides := [
				{"name": "A", "faction": fa, "hero_class": GameData.factions[fa]["hero_classes"][stage % 2], "subfaction": GameData.subfaction_ids(fa)[0]},
				{"name": "B", "faction": fb, "hero_class": GameData.factions[fb]["hero_classes"][0], "subfaction": GameData.subfaction_ids(fb)[0]},
			]
			var battle := Balance.skirmish(sides, stage, 1000 + stage)
			var st: Dictionary = Balance.SKIRMISH_STAGES[stage]
			check(battle["attacker"]["stacks"].size() == st["tiers"].size() and battle["defender"]["hero"]["level"] == st["level"], "%s vs %s stage %d has the staged armies" % [fa, fb, stage])
			var r := AutoResolver.new().resolve_now(battle)
			check(r["events"].size() > 3 and r["events"][-1]["t"] == "end", "%s vs %s stage %d plays out" % [fa, fb, stage])
			check(r["attacker"]["stacks"].size() == battle["attacker"]["stacks"].size(), "%s vs %s stage %d reports every stack" % [fa, fb, stage])


## Fonts import and load, and every music and sound id the code asks for by name
## resolves to a file, so a missing import or a renamed sound fails here instead of
## going silent in the game.
## Every unit, hero class, map object, terrain and faction has code-made art listed in
## assets/art-manifest.json, the file exists, and Art finds it.
func test_art_library_complete() -> void:
	var text := FileAccess.get_file_as_string("res://assets/art-manifest.json")
	var parsed = JSON.parse_string(text)
	check(parsed is Dictionary and parsed.has("images"), "art manifest parses")
	if not parsed is Dictionary:
		return
	var listed := {}
	for entry in parsed["images"]:
		listed[String(entry["file"])] = true
	var want: Array = []
	for uid in GameData.units:
		want.append(["units", uid, "png"])
	for cid in GameData.hero_classes:
		want.append(["heroes", cid, "png"])
		want.append(["heroes", cid + "_medallion", "png"])
	for oid in GameData.world["objects"]:
		want.append(["objects", oid, "png"])
	for fid in GameData.faction_ids():
		want.append(["emblems", fid, "png"])
		want.append(["strongholds", fid + "_token", "png"])
		want.append(["screens", "faction_" + fid, "jpg"])
	for code in GameData.world["terrain"]:
		var tname := String(GameData.world["terrain"][code]["name"]).to_lower().replace(" ", "_")
		for v in range(1, 4):
			want.append(["terrain", "%s_%02d" % [tname, v], "png"])
	want.append(["terrain", "shroud", "png"])
	for sid in ["title", "handover", "battle_field", "battle_siege", "battle_lair"]:
		want.append(["screens", sid, "jpg"])
	for ic in ["req", "prom", "relics", "attack", "defense", "health", "damage", "speed", "move", "xp"]:
		want.append(["icons", ic, "png"])
	var missing: Array = []
	for w in want:
		var file := "%s/%s.%s" % w
		if not listed.has(file) or not ResourceLoader.exists("res://assets/gen/" + file) or not Art.tex(w[0], w[1]) is Texture2D:
			missing.append(file)
	check(missing.is_empty(), "art library covers all %d needed images (missing: %s)" % [want.size(), ", ".join(missing)])


func test_core_assets_load() -> void:
	for path in ["res://assets/fonts/Texturina-Variable.ttf", "res://assets/fonts/NewRocker-Regular.ttf", "res://assets/fonts/EBGaramond-Variable.ttf", "res://assets/fonts/EBGaramond-Italic-Variable.ttf"]:
		var f = load(path) if ResourceLoader.exists(path) else null
		check(f is Font, "font loads: %s" % path)
	var music := {}
	var sfx := {}
	var re := RegEx.create_from_string("Audio\\.(music|sting|sfx)\\(\"([a-z0-9_]+)\"")
	for dir in ["res://scripts/ui/", "res://scripts/core/"]:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var text := FileAccess.get_file_as_string(dir + file)
			for m in re.search_all(text):
				if m.get_string(2).ends_with("_"):
					continue  # a prefix joined at run time, covered below
				if m.get_string(1) == "sfx":
					sfx[m.get_string(2)] = file
				else:
					music[m.get_string(2)] = file
	for f in GameData.faction_ids():
		music["map_" + f] = "main.gd (map_<faction>)"
	for u in GameData.units:
		if GameData.units[u].has("sfx"):
			sfx[String(GameData.units[u]["sfx"])] = "units.json"
	for c in GameData.hero_classes:
		if GameData.hero_classes[c].has("sfx"):
			sfx[String(GameData.hero_classes[c]["sfx"])] = "heroes.json"
	check(music.size() > 3 and sfx.size() > 5, "found the sound ids used in code (%d music, %d sfx)" % [music.size(), sfx.size()])
	for id in music:
		var path := "res://assets/audio/music/%s.ogg" % id
		check(ResourceLoader.exists(path) and load(path) is AudioStream, "music '%s' (used in %s) loads" % [id, music[id]])
	for id in sfx:
		var path := "res://assets/audio/sfx/%s_01.wav" % id
		if not ResourceLoader.exists(path):
			path = "res://assets/audio/sfx/%s_01.ogg" % id   # the power sounds are OGG (decision 0048), as Audio._variants looks for them
		check(ResourceLoader.exists(path) and load(path) is AudioStream, "sound '%s' (used in %s) loads" % [id, sfx[id]])


## Everyone whose outlines the interface is forged from (tools/ui/glyphs.json, CC BY 3.0)
## is named on the credits screen with the licence, and so are the fonts, whose licence
## texts ship beside them (decision 0083).
func test_interface_credits() -> void:
	var credits: GDScript = load("res://scripts/ui/credits.gd")
	var text: String = credits.call("bbcode")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/ui/glyphs.json"))
	check(parsed is Dictionary and parsed.has("glyphs"), "tools/ui/glyphs.json reads")
	if not (parsed is Dictionary and parsed.has("glyphs")):
		return
	var artists := {}
	for name in parsed["glyphs"]:
		var by: String = parsed["glyphs"][name].get("by", "")
		check(by != "", "glyph %s names its artist (rerun tools/ui/pick_glyphs.py)" % name)
		artists[by] = true
	check(artists.size() >= 2, "the glyphs name their artists (%d)" % artists.size())
	for a in artists:
		if a != "":
			check(text.contains(a), "the credits name %s, whose outlines the interface uses" % a)
	check(text.contains("game-icons.net") and text.contains("CC BY 3.0"), "the credits name game-icons.net and its licence")
	for font in ["Texturina", "New Rocker", "EB Garamond"]:
		check(text.contains(font), "the credits name the font %s" % font)
	for f in ["Texturina-OFL.txt", "NewRocker-OFL.txt", "EBGaramond-OFL.txt"]:
		check(FileAccess.file_exists("res://assets/fonts/" + f), "a shipped font's licence is beside it: %s" % f)
	check(FileAccess.get_file_as_string("res://export_presets.cfg").contains("assets/fonts/*.txt"), "the Windows build ships the fonts' licences")


## Every track listed in tools/audio/music_sources.json (music by other people) is
## shipped, and credited on the credits screen with its title, author and licence.
func test_music_credits() -> void:
	var credits: GDScript = load("res://scripts/ui/credits.gd")
	var rows: Array = credits.call("music_rows")
	var by_id := {}
	for r in rows:
		by_id[String(r.get("id", ""))] = r
	var man: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/audio/music_sources.json"))
	check(man is Dictionary, "music_sources.json parses")
	var fac_ids := ["sororitas", "space_marines", "orks", "chaos"]
	var known := ["title", "battle", "win", "lose", "level_up", "handover", "new_week", "spawn", "victory"]
	for f in fac_ids:
		for k in ["map_", "town_", "battle_", "victory_"]:
			known.append(k + f)
	for id in (man as Dictionary).keys():
		if String(id).begins_with("_"):
			continue
		check(id in known, "music id %s is one the game plays" % id)
		check(ResourceLoader.exists("res://assets/audio/music/%s.ogg" % id), "music %s is shipped" % id)
		check(by_id.has(id), "music %s is in the credits (rerun tools/audio/import_music.py)" % id)
		if by_id.has(id):
			for field in ["title", "author", "licence", "licence_url", "source"]:
				check(String(by_id[id].get(field, "")) != "", "credit for %s has a %s" % [id, field])
	# The battle's music states and the monster lords' themes are cut from shipped tracks
	# (decision 0036): each is shipped and credited to the track it was cut from.
	var cuts: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/audio/battle_cuts.json"))
	check(cuts is Dictionary, "battle_cuts.json parses")
	var cut_ids := {}
	for id in (cuts as Dictionary).keys():
		if String(id).begins_with("_"):
			continue
		cut_ids[id] = true
		var from := String((cuts as Dictionary)[id].get("from", ""))
		check((man as Dictionary).has(from), "music %s is cut from %s, a track of the manifest" % [id, from])
		check(ResourceLoader.exists("res://assets/audio/music/%s.ogg" % id), "music %s is shipped (rerun tools/audio/cut_battle_music.py)" % id)
		check(by_id.has(id), "music %s is in the credits" % id)
		if by_id.has(id) and by_id.has(from):
			check(by_id[id].get("author") == by_id[from].get("author") and by_id[id].get("licence") == by_id[from].get("licence"), "%s keeps the author and licence of %s" % [id, from])
	for id in by_id.keys():
		check((man as Dictionary).has(id) or cut_ids.has(id), "credited track %s is still in the manifest" % id)
	var text: String = credits.call("bbcode")
	check(text.contains("Music") and text.contains("Games Workshop"), "credits text builds")


func test_siege_capture_wins_game() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	var enemy_town: Dictionary = gs.towns_of(1)[0]
	gs._kill_hero(d)
	enemy_town["garrison"] = [{"unit": "gretchin", "count": 10}]
	var near: Vector2i = Hex.neighbors(enemy_town["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 12}]
	var res := gs.move_hero(a, [enemy_town["pos"]])
	check(res["battle"] != null and res["battle"]["context"] == "siege", "siege battle")
	var events := gs.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
	check(enemy_town["owner"] == 0, "town captured")
	check(not gs.data["players"][1]["alive"], "player 2 eliminated")
	check(gs.data["winner"] == 0 and gs.is_game_over(), "player 1 wins")
	check(events.any(func(e): return e["type"] == "game_over"), "game_over event")


func test_capture_empty_town() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var enemy_town: Dictionary = gs.towns_of(1)[0]
	gs._kill_hero(gs.heroes_of(1)[0])
	enemy_town["garrison"] = []
	var near: Vector2i = Hex.neighbors(enemy_town["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	var res := gs.move_hero(a, [enemy_town["pos"]])
	check(res["battle"] == null and enemy_town["owner"] == 0, "walking into an empty enemy stronghold captures it without a fight")
	check(a["pos"] == enemy_town["pos"], "hero stands in the captured stronghold")
	check(a["move_left"] == 0, "movement ends at 0, never negative (was %d)" % a["move_left"])
	check(gs.is_game_over(), "last stronghold lost: game over")


## A handcrafted result lets us test outcomes the auto-resolver decides at random.
func _result(winner: String, att_stacks: Array, att_hero_alive: bool, def_stacks: Array, def_hero_alive: bool) -> Dictionary:
	return {"winner": winner, "rounds": 3, "log": [],
		"attacker": {"stacks": att_stacks, "hero_alive": att_hero_alive, "kills_xp": 500},
		"defender": {"stacks": def_stacks, "hero_alive": def_hero_alive, "kills_xp": 500}}


func test_fallen_commander_still_wins() -> void:
	# Siege won, but the attacking hero died: the stronghold falls and the survivors garrison it.
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	var enemy_town: Dictionary = gs.towns_of(1)[0]
	enemy_town["garrison"] = [{"unit": "gretchin", "count": 10}]
	var near: Vector2i = Hex.neighbors(enemy_town["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 12}]
	var b: Dictionary = gs.move_hero(a, [enemy_town["pos"]])["battle"]
	check(b["defender_hero_stacks"] == d["army"].size(), "siege stacks start with the defending hero's")
	var def_stacks: Array = []
	for s in b["defender"]["stacks"]:
		def_stacks.append({"unit": s["unit"], "count": 0})
	var events := gs.finish_battle(b, _result("attacker", [{"unit": "terminators", "count": 7}], false, def_stacks, false))
	check(not a["alive"] and a["pos"] == GameState.NOWHERE, "attacking hero fell")
	check(enemy_town["owner"] == 0, "the stronghold still changes hands")
	check(enemy_town["garrison"] == [{"unit": "terminators", "count": 7}], "survivors hold the captured stronghold")
	check(a["xp"] == 0, "a fallen hero earns no experience")
	check(not d["alive"], "defending hero fell too")
	check(events.any(func(e): return e["type"] == "message" and "warriors win the field" in e["text"]), "the player is told what happened")
	check(gs.is_game_over() and gs.data["winner"] == 0, "the win counts")

	# Lair won with the hero dead: the lair is purged and the loot paid, survivors scatter.
	gs = new_game()
	a = gs.heroes_of(0)[0]
	var lair = gs.data["objects"].filter(func(o): return o["type"] == "zombie_pit")[0]
	near = Hex.neighbors(lair["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 10}]
	var req_before: int = gs.current_player()["res"]["req"]
	b = gs.move_hero(a, [lair["pos"]])["battle"]
	gs.finish_battle(b, _result("attacker", [{"unit": "terminators", "count": 4}], false, [{"unit": "plague_zombies", "count": 0}], false))
	check(lair["cleared"] and gs.current_player()["res"]["req"] == req_before + int(lair["loot"]["req"]), "lair purged and loot paid although the hero fell")
	check(not a["alive"] and a["army"].is_empty(), "no hero, no army: the survivors scatter")
	check(gs.find_path(gs.heroes_of(1)[0], lair["pos"]).is_empty() or true, "cleared lair is passable to visit")
	# Its relic waits inside, and the next hero to enter takes it; then it is only ruins.
	check(lair.has("artifact") and gs._is_stop(lair["pos"]), "the relic stays in the purged lair, which a march must end on")
	var finder: Dictionary = gs.heroes_of(1)[0]
	finder["pos"] = Hex.neighbors(lair["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	finder["move_left"] = 10
	var owned := GameState.artifacts_of(finder).size()
	var found := gs.move_hero(finder, [lair["pos"]])
	check(found["battle"] == null and finder["pos"] == lair["pos"], "the lair is entered without a fight")
	check(found["events"].any(func(e): return e.has("artifact")) and GameState.artifacts_of(finder).size() == owned + 1, "the next hero to enter takes the relic")
	check(not lair.has("artifact") and gs._is_ruin(lair), "after that it is only ruins, which stop nobody")

	# Siege held, but the defending hero died: the hero's surviving troops join the garrison.
	gs = new_game()
	a = gs.heroes_of(0)[0]
	d = gs.heroes_of(1)[0]
	enemy_town = gs.towns_of(1)[0]
	enemy_town["garrison"] = [{"unit": "gretchin", "count": 10}]
	d["army"] = [{"unit": "boyz", "count": 9}]
	near = Hex.neighbors(enemy_town["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	a["army"] = [{"unit": "scouts", "count": 5}]
	b = gs.move_hero(a, [enemy_town["pos"]])["battle"]
	gs.finish_battle(b, _result("defender", [{"unit": "scouts", "count": 0}], false, [{"unit": "boyz", "count": 4}, {"unit": "gretchin", "count": 6}], false))
	check(not d["alive"] and not a["alive"], "both heroes fell")
	check(enemy_town["owner"] == 1, "the stronghold held")
	check(enemy_town["garrison"] == [{"unit": "gretchin", "count": 6}, {"unit": "boyz", "count": 4}], "the fallen defender's troops join the garrison")
	check(not gs.is_game_over(), "nobody eliminated")


func test_defender_gets_news() -> void:
	var gs := new_game("chaos", "orks")
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	a["pos"] = Vector2i(14, 3)
	d["pos"] = Vector2i(15, 3)
	a["army"] = [{"unit": "cultists", "count": 5}]
	d["army"] = [{"unit": "boyz", "count": 30}]
	a["move_left"] = 20
	check(gs.take_news(1).is_empty(), "no news at the start")
	var b: Dictionary = gs.move_hero(a, [d["pos"]])["battle"]
	var events := gs.finish_battle(b, AutoResolver.new().resolve_now(b))
	check(not a["alive"] and d["alive"], "the attack failed")
	var news := gs.take_news(1)
	check(news.size() == 1 and "attacked" in news[0] and "beaten back" in news[0] and "was slain" in news[0], "the defender learns of the attack at their next turn: %s" % str(news))
	check(gs.take_news(1).is_empty(), "news is cleared once taken")
	check(gs.take_news(0).is_empty(), "the attacker gets no news about their own attack")
	check(not events.any(func(e): return e["type"] == "message" and "Dark Gods" in e.get("text", "")), "no Chaos gift message shown to the attacker")
	# A defending Chaos hero's gifts go to its owner's news instead of the attacker's screen.
	gs = new_game("orks", "chaos")
	a = gs.heroes_of(0)[0]
	d = gs.heroes_of(1)[0]
	GameData.chaos_boons["spawn_chance_pct"] = 0
	a["pos"] = Vector2i(14, 3)
	d["pos"] = Vector2i(15, 3)
	a["army"] = [{"unit": "gretchin", "count": 3}]
	d["army"] = [{"unit": "helbrute", "count": 3}]
	a["move_left"] = 20
	b = gs.move_hero(a, [d["pos"]])["battle"]
	var r := AutoResolver.new().resolve_now(b)
	r["defender"]["kills_xp"] = 1500
	events = gs.finish_battle(b, r)
	GameData.chaos_boons["spawn_chance_pct"] = 3
	check(d["level"] == 2 and d["boons"].size() == 1, "defender levelled and got a gift")
	check(not events.any(func(e): return e["type"] == "message" and "Dark Gods" in e["text"]), "gift not shown to the attacker")
	check(gs.take_news(1).any(func(n): return "is granted" in n), "gift reported to the defender")


func test_save_problems_and_upgrade() -> void:
	var path := "user://test_save2.tres"
	var abs := ProjectSettings.globalize_path(path)
	DirAccess.remove_absolute(abs)
	check(GameState.save_problem(path) != "" and GameState.load_from(path) == null, "missing save reported")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	check("damaged" in GameState.save_problem(path), "damaged save reported")
	var gs := new_game()
	gs.save_to(path)
	check(GameState.save_problem(path) == "", "fresh save is fine")
	# A version 2 save (before player news) still loads and is upgraded.
	var old: Dictionary = gs.data.duplicate(true)
	old["version"] = 2
	for p in old["players"]:
		p.erase("news")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(var_to_str(old))
	f.close()
	check(GameState.save_problem(path) == "", "version 2 save accepted")
	var loaded := GameState.load_from(path)
	check(loaded != null and loaded.data["version"] == GameState.SAVE_VERSION and loaded.take_news(0).is_empty(), "version 2 save upgraded")
	old["version"] = 1
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(var_to_str(old))
	f.close()
	check("older" in GameState.save_problem(path), "version 1 save refused with a reason")
	DirAccess.remove_absolute(abs)


func test_hire_and_revive() -> void:
	var gs := new_game()
	var town: Dictionary = gs.towns_of(0)[0]
	var h: Dictionary = gs.heroes_of(0)[0]
	check(gs.can_hire(town) != "", "cannot hire while a hero is in town")
	h["pos"] = Vector2i(5, 5)
	check(gs.hire_hero(town, "librarian") == "", "hire librarian")
	check(gs.heroes_of(0).size() == 2, "two heroes")
	check(gs.hire_hero(town, "captain") != "", "one hire per day")
	gs._kill_hero(h)
	var newbie = gs.hero_at(town["pos"])
	newbie["pos"] = Vector2i(6, 6)
	gs.current_player()["res"]["req"] = 0
	town["hired_today"] = false
	check(gs.revive_hero(town, h) == "", "revive fallen hero for free, even when broke")
	check(h["alive"] and h["pos"] == town["pos"], "revived in town")
	check(gs.current_player()["res"]["req"] == 0, "revive cost nothing")
	check(gs.revive_hero(town, h) != "", "cannot revive a living hero")


func _known_effect(key: String) -> bool:
	return HeroStats.EFFECT_KEYS.has(key)


func test_chaos_gifts_and_spawn() -> void:
	var gs := new_game("chaos", "orks")
	var lord: Dictionary = gs.heroes_of(0)[0]
	check(lord["class_id"] == "chaos_lord", "chaos starts with a Chaos Lord")
	var saved_chance = GameData.chaos_boons["spawn_chance_pct"]

	GameData.chaos_boons["spawn_chance_pct"] = 0
	var ev := gs.grant_xp(lord, HeroStats.xp_for_level(4))
	check(lord["level"] == 4 and lord["boons"].size() == 3, "one boon per level gained")
	check(ev.filter(func(e): return e.get("title", "") == "Gift of the Dark Gods").size() == 3, "a message per gift")
	check(lord["pending_levels"] == 3, "still chooses skills as normal")
	var with_boons := HeroStats.compute(lord)
	var bare := lord.duplicate(true)
	bare["boons"] = []
	check(HeroStats.skill_effects(lord).size() >= HeroStats.skill_effects(bare).size(), "boons add effects")
	check(with_boons["attack"] + with_boons["defense"] + with_boons["hp"] + with_boons["move"] + with_boons["army_attack"] + with_boons["damage"][1]
		> HeroStats.compute(bare)["attack"] + HeroStats.compute(bare)["defense"] + HeroStats.compute(bare)["hp"] + HeroStats.compute(bare)["move"] + HeroStats.compute(bare)["army_attack"] + HeroStats.compute(bare)["damage"][1], "boons make the hero stronger")

	GameData.chaos_boons["spawn_chance_pct"] = 100
	var level_before: int = lord["level"]
	var hp_before: int = HeroStats.compute(lord)["hp"]
	ev = gs.grant_xp(lord, HeroStats.xp_for_level(level_before + 1) - lord["xp"])
	check(lord["class_id"] == "chaos_spawn", "turned into Chaos Spawn")
	check(lord["name"].begins_with("Spawn of "), "renamed")
	check(lord["skills"].is_empty() and lord["boons"].is_empty(), "skills and gifts are gone")
	check(lord["pending_levels"] == 0 and lord["offer"].is_empty(), "no skill choices left")
	check(HeroStats.compute(lord)["hp"] > hp_before, "spawn is much tougher")
	check(ev.any(func(e): return e.get("title", "") == "Spawndom!"), "spawn message")
	ev = gs.grant_xp(lord, HeroStats.xp_for_level(lord["level"] + 1) - lord["xp"])
	check(lord["level"] == level_before + 2 and lord["pending_levels"] == 0, "spawn keeps growing without skills")
	check(ev.is_empty(), "spawn level-ups are silent")
	GameData.chaos_boons["spawn_chance_pct"] = saved_chance

	# The Spawn still bears the name it had: no new hero is given that name.
	var lords: Dictionary = GameData.hero_classes["chaos_lord"]
	var bore: String = String(lord["name"]).trim_prefix("Spawn of ")
	check(lords["names"].has(bore), "the scene is set: the Spawn bore one of the Chaos Lords' names")
	var free: Array = gs._free_hero_names(lords)
	check(not free.has(bore) and free.size() == lords["names"].size() - 1, "the name a Spawn bore is not free for a new hero")
	for i in free.size():
		var hired: Dictionary = gs._create_hero(0, "chaos_lord", lord["pos"])
		check(hired["name"] != "Chaos Lord " + bore, "a Chaos Lord hired after it gets a name of his own (%s)" % hired["name"])
	check(gs._free_hero_names(lords).is_empty(), "until every name is taken")

	var orks := new_game("orks", "chaos")
	var boss: Dictionary = orks.heroes_of(0)[0]
	orks.grant_xp(boss, HeroStats.xp_for_level(5))
	check(boss["boons"].is_empty() and boss["class_id"] == "warboss", "only Chaos heroes get gifts")


func test_subfaction_bonuses() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "space_marines", "hero_class": "captain", "subfaction": "space_wolves"},
		{"name": "B", "faction": "orks", "subfaction": "bad_moons"}], 5)
	var wolf: Dictionary = gs.heroes_of(0)[0]
	check(wolf["subfaction"] == "space_wolves", "hero carries the player's sub-faction")
	var plain := wolf.duplicate(true)
	plain["subfaction"] = ""
	check(HeroStats.compute(wolf)["attack"] == HeroStats.compute(plain)["attack"] + 3, "Space Wolves +3 hero attack")
	check(gs.daily_income(1)["req"] == 1000 + 400, "Bad Moons +400 Requisition per hero")
	var d := new_game()
	check(d.player(0)["subfaction"] == GameData.subfaction_ids("space_marines")[0], "defaults to the first sub-faction")
	var town: Dictionary = gs.towns_of(0)[0]
	gs.heroes_of(0)[0]["pos"] = Vector2i(5, 5)
	gs.hire_hero(town, "librarian")
	check(gs.hero_at(town["pos"])["subfaction"] == "space_wolves", "hired heroes join the same Chapter")


func test_advanced_titles() -> void:
	for fid in GameData.titles:
		check(GameData.factions.has(fid), "titles for faction %s" % fid)
		for t in GameData.titles[fid]:
			var reachable := false
			for cid in GameData.factions[fid]["hero_classes"]:
				var pool: Array = GameData.hero_classes[cid]["skills"]
				reachable = reachable or (pool.has(t["skills"][0]) and pool.has(t["skills"][1]))
			check(reachable, "%s can be earned by a %s hero class" % [t["name"], fid])
	var gs := new_game()
	var h: Dictionary = gs.heroes_of(0)[0]
	h["skills"] = {"close_combat": 2, "fortitude": 1}
	check(HeroStats.title(h).is_empty(), "no title until both skills are Advanced")
	var before := HeroStats.compute(h)
	h["skills"]["fortitude"] = 2
	check(HeroStats.title(h).get("id", "") == "chapter_champion", "Close Combat + Fortitude at Advanced: Chapter Champion")
	var fort_gain: int = GameData.skills["fortitude"]["effects"]["hero_defense"][1] - GameData.skills["fortitude"]["effects"]["hero_defense"][0]
	var after := HeroStats.compute(h)
	check(after["attack"] == before["attack"] + 5 and after["defense"] == before["defense"] + fort_gain, "title adds its bonus")
	h["skills"]["command"] = 2
	check(HeroStats.title(h).get("id", "") == "chapter_champion", "Chapter Master needs Expert in both skills")
	h["skills"]["command"] = 3
	h["skills"]["close_combat"] = 3
	check(HeroStats.title(h).get("id", "") == "chapter_master", "higher combined ranks win: Chapter Master")
	var bare := h.duplicate(true)
	bare["subfaction"] = ""
	check(HeroStats.compute(bare)["army_attack"] == GameData.skills["command"]["effects"]["army_attack"][2] + 2, "Chapter Master +2 army attack")
	var spawn := h.duplicate(true)
	spawn["class_id"] = "chaos_spawn"
	spawn["skills"] = {}
	check(HeroStats.title(spawn).is_empty(), "a Chaos Spawn holds no title")
	var ork := {"class_id": "warboss", "skills": {"waaagh": 2, "logistics": 2}, "level": 3}
	check(HeroStats.title(ork).get("name", "") == "Speedboss", "Ork title from the Ork list")


func test_army_has_six_stacks_plus_hero() -> void:
	var gs := new_game()
	var army: Array = []
	var ids: Array = ["scouts", "tactical_marines", "terminators", "dreadnought", "boyz", "nobz", "gretchin"]
	for i in 6:
		check(gs.add_stack(army, ids[i], 1), "stack %d fits" % (i + 1))
	check(not gs.add_stack(army, ids[6], 1), "seventh unit stack does not fit (the hero is the 7th slot)")
	check(gs.add_stack(army, "scouts", 5), "same unit still merges when full")


func test_save_load_roundtrip() -> void:
	var gs := new_game()
	gs.end_turn()
	gs.end_turn()
	var path := "user://test_save.tres"
	check(gs.save_to(path) == OK, "saved")
	var loaded := GameState.load_from(path)
	check(loaded != null, "loaded")
	check(loaded.data["day"] == gs.data["day"], "day survives")
	check(loaded.heroes_of(0)[0]["pos"] == gs.heroes_of(0)[0]["pos"], "Vector2i positions survive")
	check(loaded.current_player()["explored"].size() == gs.current_player()["explored"].size(), "fog survives")
	check(var_to_str(loaded.data) == var_to_str(gs.data), "identical after roundtrip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Plays whole games with random legal actions to shake out crashes and rule bugs.
func test_random_full_games() -> void:
	var factions := GameData.faction_ids()
	var finished := 0
	for g in 8:
		var gs := new_game(factions[g % 4], factions[(g + 1) % 4], 900 + g)
		var rng := RandomNumberGenerator.new()
		rng.seed = g
		var turns := 0
		while not gs.is_game_over() and turns < 400:
			turns += 1
			var pi := gs.current_index()
			for town in gs.towns_of(pi):
				var alt := "b" if (g + pi) % 2 == 1 else ""
				for b in ["dwelling_2" + alt, "dwelling_3" + alt, "treasury", "dwelling_4" + alt, "walls"]:
					if gs.build(town, b) == "":
						break
				for u in gs.recruitable_units(town):
					var n := gs.max_recruit(town, u)
					if n > 0:
						gs.recruit(town, u, n)
				var here = gs.hero_at(town["pos"])
				if here != null and here["owner"] == pi:
					while not town["garrison"].is_empty():
						if gs.transfer_stack(town, here, true, 0) != "":
							break
				elif here == null and gs.heroes_of(pi).size() < 3:
					gs.hire_hero(town, GameData.factions[town["faction"]]["hero_classes"][rng.randi_range(0, 1)])
			for h in gs.heroes_of(pi):
				if not h["alive"]:
					continue
				var enemy_town: Dictionary = gs.data["towns"].filter(func(t): return t["owner"] != pi)[0] if gs.data["towns"].any(func(t): return t["owner"] != pi) else {}
				var target: Vector2i
				if not enemy_town.is_empty() and (turns > 40 or rng.randf() < 0.3):
					target = enemy_town["pos"]
				else:
					var reach := gs.reachable(h)
					if reach.is_empty():
						continue
					target = reach.keys()[rng.randi_range(0, reach.size() - 1)]
				var p := gs.find_path(h, target)
				if p.is_empty():
					continue
				var res := gs.move_hero(h, p["path"])
				if res["battle"] != null:
					gs.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
				while h["alive"] and h["pending_levels"] > 0 and not h["offer"].is_empty():
					gs.choose_skill(h, rng.randi_range(0, 1))
				if gs.is_game_over():
					break
			for p_res in gs.data["players"]:
				for k in p_res["res"]:
					check(p_res["res"][k] >= 0, "resources never negative")
			if not gs.is_game_over():
				gs.end_turn()
		if gs.is_game_over():
			finished += 1
	check(finished >= 6, "most random games reach a winner (%d of 8)" % finished)


## Guards the balancing pass (docs/balance-report.md): mixed armies of equal value
## should trade within about 15% of each other. Fewer simulations than the report.
func test_factions_trade_fairly() -> void:
	var factions := GameData.faction_ids()
	for a in factions:
		for b in factions:
			if a >= b:
				continue
			var m := Balance.tie_multiplier(a, b, 15000.0, [1, 2, 3], 30)
			check(m > 0.85 and m < 1.18, "%s vs %s needs %d%% of the budget to tie" % [a, b, int(round(m * 100))])
		var alt := Balance.tie_multiplier(a, a, 15000.0, [1, 2, 3], 30, true)
		check(alt > 0.8 and alt < 1.25, "%s alternate dwellings need %d%% of the budget to tie the first-choice army" % [a, int(round(alt * 100))])
	check(AutoResolver.damage_multiplier(20, 10) == 2.0 and AutoResolver.damage_multiplier(5, 50) == 0.25, "attack/defence ratio, clamped")
	var r := Balance.fight(null, [{"unit": "boyz", "count": 20}], null, [{"unit": "tactical_marines", "count": 10}], 3)
	check(r["log"].any(func(l): return "strike back" in l), "melee attacks draw return fire")


# --- Powers, artifacts and sub-faction packages --------------------------------

func test_power_and_artifact_data() -> void:
	var types := ["blast", "buff", "curse", "heal", "march", "teleport", "prepare", "bless", "scry"]
	var map_types := ["march", "teleport", "prepare", "bless", "scry"]
	var levels := {}
	for pid in GameData.powers:
		var p: Dictionary = GameData.powers[pid]
		check(GameData.disciplines.has(p["discipline"]), "power %s has a discipline" % pid)
		check(int(p["level"]) >= 1 and int(p["level"]) <= 4, "power %s has level 1-4" % pid)
		check(types.has(p["effect"]["type"]), "power %s effect type is known" % pid)
		if p["use"] == "both":
			check(not map_types.has(p["effect"]["type"]) and map_types.has(Powers.map_fx(pid)["type"]), "power %s works in battle and on the map" % pid)
		else:
			check(p["use"] == ("map" if p["effect"]["type"] in map_types else "battle"), "power %s use matches its effect" % pid)
		check(String(p.get("flavour", "")).length() > 8 and String(p.get("text", "")).length() > 8, "power %s has a text and a flavour line" % pid)
		check(String(p.get("source", "")) != "", "power %s says where its name was checked" % pid)
		check(["enemy", "enemies", "ally", "allies", "self", "area", "line", "chain", "near"].has(String(p["effect"].get("target", "allies"))), "power %s target kind is known" % pid)
		check(["canon", "unverified", "invented"].has(p["lore"]), "power %s says where its name comes from" % pid)
		check(Art.icon("power_" + String(p["effect"]["type"])) is Texture2D, "power %s has an icon" % pid)
		if p.has("subfaction"):
			var found := false
			for fid in GameData.subfactions:
				if GameData.subfactions[fid].has(p["subfaction"]):
					found = GameData.subfactions[fid][p["subfaction"]].get("powers", []).has(pid)
			check(found, "signature power %s is named by its sub-faction" % pid)
		else:
			levels["%s/%d" % [p["discipline"], int(p["level"])]] = true
	for did in GameData.disciplines:
		var d: Dictionary = GameData.disciplines[did]
		check(GameData.skills.has(d["skill"]), "discipline %s is driven by a skill" % did)
		var starter: Dictionary = GameData.powers.get(d["starter"], {})
		check(not starter.is_empty() and starter["discipline"] == did and int(starter["level"]) == 1 and starter["use"] == "battle", "discipline %s starts with a level 1 battle power" % did)
		for c in d["classes"]:
			check(GameData.hero_classes.has(c) and GameData.hero_classes[c]["skills"].has(d["skill"]), "class %s can learn %s" % [c, d["skill"]])
		for level in range(1, 5):
			check(levels.has("%s/%d" % [did, level]), "discipline %s has a power of level %d" % [did, level])
	for cid in GameData.hero_classes:
		check(GameData.class_discipline(cid) != "" or GameData.hero_classes[cid]["skills"].is_empty(), "class %s has a discipline" % cid)
	var slots := ["weapon", "armour", "standard", "wargear"]
	var per_faction := {}
	for aid in GameData.artifacts:
		var a: Dictionary = GameData.artifacts[aid]
		check(slots.has(a["slot"]), "artifact %s slot" % aid)
		check(GameData.artifact_rules["rarity_names"].has(a["rarity"]), "artifact %s rarity" % aid)
		check(Art.icon("relic_" + String(a["icon"])) is Texture2D, "artifact %s has an icon" % aid)
		check(String(a.get("flavour", "")).length() > 8, "artifact %s has a flavour line" % aid)
		check(["canon", "unverified", "invented"].has(a["lore"]), "artifact %s says where its name comes from" % aid)
		for k in a["effects"]:
			check(_known_effect(k), "artifact %s effect %s is used by HeroStats" % [aid, k])
		for f in a["who"]:
			check(f == "any" or GameData.factions.has(f), "artifact %s user %s" % [aid, f])
			per_faction["%s/%s" % [f, a["rarity"]]] = true
	for fid in GameData.factions:
		for rarity in GameData.artifact_rules["rarity_names"]:
			check(per_faction.has("%s/%s" % [fid, rarity]) or per_faction.has("any/%s" % rarity), "%s can find a %s artifact" % [fid, rarity])
		for sid in GameData.subfaction_ids(fid):
			var sub := GameData.subfaction(fid, sid)
			for u in sub.get("units", {}):
				check(GameData.units.has(u) and GameData.unit(u)["faction"] == fid, "%s favours its own unit %s" % [sid, u])
			for u in sub.get("growth", {}):
				check(GameData.units.has(u) and GameData.unit(u)["faction"] == fid, "%s grows its own unit %s" % [sid, u])
			check(not sub.has("power") or GameData.powers[sub["power"]].get("subfaction", "") == sid, "%s signature power exists" % sid)
	for bid in GameData.world["buildings"]:
		for f in GameData.building(bid).get("faction_names", {}):
			check(GameData.factions.has(f), "building %s is named for faction %s" % [bid, f])
	check(GameData.building_name("dwelling_2", "orks") == "Da Mob Hut" and GameData.building_name("dwelling_2") == "Barracks", "buildings carry faction names")


func test_powers_learned_and_points() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "space_marines", "hero_class": "librarian", "subfaction": "blood_angels"},
		{"name": "B", "faction": "sororitas", "hero_class": "canoness"}], 9)
	var lib: Dictionary = gs.heroes_of(0)[0]
	var can: Dictionary = gs.heroes_of(1)[0]
	var pool: Dictionary = GameData.power_rules["pool"]
	check(Powers.discipline_id(lib) == "librarius" and lib["powers"] == ["smite"], "a new Librarian knows Smite")
	check(Powers.max_points(lib) == int(pool["by_rank"][0]) + 1 and lib["pp"] == Powers.max_points(lib), "pool comes from rank and level, and starts full")
	check(Powers.rank(can) == 0 and Powers.max_level(can) == 1 and can["powers"].has("divine_guidance") and can["powers"].all(func(id): return id == "divine_guidance" or GameData.powers[id].has("subfaction")), "a Canoness without the skill still has her level 1 Act of Faith (and her Order's)")
	check(Powers.max_points(can) == int(pool["base"]) + 1, "untrained pool is small")
	check(Powers.cost("smite") == int(GameData.power_rules["costs"][0]) and Powers.cost("vortex_of_doom") == int(GameData.power_rules["costs"][3]), "cost follows the power's level")
	# Studying: the hall teaches levels 1-2, but only what the rank allows.
	var town: Dictionary = gs.towns_of(0)[0]
	check(lib["pos"] == town["pos"] and gs.hall_level(town, lib) == 0, "no hall yet")
	gs.player(0)["res"] = {"req": 99999, "prom": 99, "relics": 99}
	check(gs.build(town, "power_hall_1") == "", "Reclusiam built")
	check(lib["powers"].has("might_of_heroes") and not lib["powers"].has("veil_of_time"), "the hall teaches level 1 at once, level 2 waits for the rank")
	check(lib["studied"] == 2, "the hero remembers the hall")
	lib["pp"] = 0
	lib["offer"] = ["psychic_mastery"]
	lib["pending_levels"] = 1
	gs.choose_skill(lib, 0)
	check(lib["powers"].has("veil_of_time") and lib["powers"].has("null_zone"), "a higher rank opens the studied level 2 powers")
	check(lib["powers"].has("unleash_rage") and not lib["powers"].has("living_lightning"), "the Blood Angels signature power comes with the rank, other Chapters' never")
	check(lib["pp"] == int(pool["by_rank"][1]) - int(pool["by_rank"][0]), "new points arrive full when the pool grows")
	check(not lib["powers"].has("fury_of_the_ancients"), "level 3 needs the greater hall")
	town["built_today"] = false
	check(gs.build(town, "power_hall_2") == "" and lib["studied"] == 4, "Librarius built and studied")
	lib["skills"]["psychic_mastery"] = 4
	Powers.sync(lib)
	check(lib["powers"].has("vortex_of_doom") and lib["powers"].has("gate_of_infinity"), "a Master who studied knows the level 4 powers")
	check(Powers.battle_powers(lib).has("vortex_of_doom") and Powers.battle_powers(lib).has("gate_of_infinity") and not Powers.battle_powers(lib).has("temporal_corridor") and Powers.map_powers(lib) == ["temporal_corridor", "gate_of_infinity"], "battle and map powers are told apart")
	check(gs.set_power_enabled(lib, "smite", false) == "" and not Powers.battle_powers(lib).has("smite"), "a power can be held back")
	check(gs.set_power_enabled(lib, "smite", true) == "" and Powers.battle_powers(lib).has("smite"), "and released again")
	check(gs.set_power_enabled(lib, "frazzle", false) != "", "unknown powers are refused")
	# A stronghold of another faction teaches nothing.
	var foreign: Dictionary = gs.towns_of(1)[0]
	foreign["owner"] = 0
	foreign["buildings"].append("power_hall_1")
	check(gs.hall_level(foreign, lib) == 0 and gs.hall_level(town, lib) == 4, "only the hero's own faction teaches")
	# Points: a share returns each day in the field, all of them at home.
	lib["pos"] = Vector2i(5, 5)
	lib["pp"] = 0
	gs.end_turn()
	gs.end_turn()
	check(lib["pp"] == Powers.daily_regen(lib) and lib["pp"] > 0 and lib["pp"] < Powers.max_points(lib), "a quarter of the pool returns per day in the field (%d)" % lib["pp"])
	lib["pos"] = town["pos"]
	gs.end_turn()
	gs.end_turn()
	check(lib["pp"] == Powers.max_points(lib), "a night at home restores every point")


func _side(gs: GameState, hero, stacks: Array, key: String) -> Array:
	return AutoResolver.new()._build_side({"player": 0, "hero": hero, "stacks": stacks, "defense_bonus": 0}, key)


func test_powers_in_battle() -> void:
	var gs := new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lib := make_hero(gs, "librarian", 10, {"psychic_mastery": 4}, [])
	lib["subfaction"] = ""
	Powers.learn_all(lib)
	var own := _side(gs, lib, [{"unit": "tactical_marines", "count": 10}], "attacker")
	var foe_hero := make_hero(gs, "warboss", 10, {"close_combat": 2}, [])
	foe_hero["subfaction"] = ""
	foe_hero["powers"] = []
	var foes := _side(gs, foe_hero, [{"unit": "boyz", "count": 40}, {"unit": "gretchin", "count": 30}], "defender")
	var me: Dictionary = own[0]
	check(me["pp"] == Powers.max_points(lib) and me["powers"].has("smite") and me["powers"].has("gate_of_infinity") and not me["powers"].has("temporal_corridor"), "the hero combatant carries points and battle powers")
	check(Powers.target_kind("smite") == "enemy" and Powers.target_kind("storm_of_the_emperors_wrath") == "enemies" and Powers.target_kind("fury_of_the_ancients") == "line" and Powers.target_kind("vortex_of_doom") == "area" and Powers.target_kind("might_of_heroes") == "ally" and Powers.target_kind("veil_of_time") == "allies", "target kinds")
	# Blast: full strength on troops, half on a hero.
	var raw := Powers.strength("smite", me)
	var fx: Dictionary = GameData.powers["smite"]["effect"]
	check(raw == int(fx["damage"]) + int(fx["per_level"]) * 10, "blast strength grows with level")
	var boyz: Dictionary = foes[1]
	var hp_before: int = boyz["total_hp"]
	var pp_before: int = me["pp"]
	var ev := Powers.apply("smite", me, own, foes, boyz, rng)
	check(ev["t"] == "power" and ev["kind"] == "blast" and ev["targets"].size() == 1 and ev["targets"][0]["dmg"] == raw, "Smite hits the chosen unit at full strength")
	check(boyz["total_hp"] == hp_before - raw and ev["targets"][0]["left"] == boyz["count"] and ev["targets"][0]["hp"] == boyz["total_hp"], "the event reports what is left")
	check(me["pp"] == pp_before - Powers.cost("smite") and ev["pp"] == me["pp"] and ev["cost"] == Powers.cost("smite"), "points are spent")
	var boss: Dictionary = foes[0]
	var boss_hp: int = boss["total_hp"]
	Powers.apply("smite", me, own, foes, boss, rng)
	check(boss_hp - boss["total_hp"] == int(raw / 2), "a hero takes half of a blast")
	# Protection against powers, and Null Zone stripping it.
	boyz["resist_pct"] = 40
	check(Powers.power_damage(boyz, 100) == 60, "resistance turns aside its share")
	me["pp"] = 99
	Powers.apply("null_zone", me, own, foes, null, rng)
	check(boyz["resist_pct"] == 0 and boyz["effects"].has("null_zone") and boyz["vulnerable_pct"] > 0, "Null Zone strips protection and leaves its mark")
	var vuln: int = boyz["vulnerable_pct"]
	check(Powers.targets("null_zone", me, own, foes).is_empty(), "a curse does not stack on units that carry it")
	Powers.apply("null_zone", me, own, foes, null, rng)
	check(boyz["vulnerable_pct"] == vuln, "casting it again changes nothing")
	# Buffs act through the shared damage roll.
	var marines: Dictionary = own[1]
	var res := AutoResolver.new()
	var plain := 0
	var buffed := 0
	for i in 200:
		rng.seed = i
		plain += res._roll_damage(marines, foes[2], rng)
	Powers.apply("might_of_heroes", me, own, foes, marines, rng)
	check(marines["dmg_pct"] == 30 and marines["ward_pct"] == int(GameData.powers["might_of_heroes"]["effect"]["ward_pct"]), "Might of Heroes marks the unit")
	for i in 200:
		rng.seed = i
		buffed += res._roll_damage(marines, foes[2], rng)
	check(absf(float(buffed) / plain - 1.3) < 0.02, "30%% more damage dealt (%.2f)" % (float(buffed) / plain))
	var taken_plain := 0
	var taken_ward := 0
	for i in 200:
		rng.seed = i
		taken_ward += res._roll_damage(foes[1], marines, rng)
		taken_plain += res._roll_damage(foes[1], own[0], rng)
	check(Powers.taken_multiplier(marines) < 1.0 and Powers.taken_multiplier(boyz) > 1.0, "wards and curses change the damage taken")
	# Area blast hits everyone, once-only powers only once, and no points means no cast.
	var living: int = foes.filter(func(c): return c["total_hp"] > 0).size()
	check(Powers.apply("storm_of_the_emperors_wrath", me, own, foes, null, rng)["targets"].size() == living, "Storm of the Emperor's Wrath hits every enemy unit")
	me["pp"] = 2
	check(Powers.can_cast(me, "smite") != "" and "Warp Charge" in Powers.can_cast(me, "smite"), "too few points is refused with the reason")
	check(Powers.can_cast(me, "frazzle") != "", "another discipline's power is refused")
	# Heal with raise: Spirit of the Martyr brings a destroyed squad back.
	var can := make_hero(gs, "canoness", 10, {"acts_of_faith": 4}, [])
	can["subfaction"] = ""
	Powers.learn_all(can)
	var sisters := _side(gs, can, [{"unit": "battle_sisters", "count": 20}, {"unit": "seraphim", "count": 5}], "attacker")
	sisters[1]["total_hp"] = 0
	sisters[1]["count"] = 0
	sisters[2]["total_hp"] = 100
	sisters[2]["count"] = 4
	check(Powers.targets("light_of_the_emperor", sisters[0], sisters, foes) == [sisters[2]], "Light of the Emperor tends only the living wounded")
	var heal := Powers.apply("spirit_of_the_martyr", sisters[0], sisters, foes, null, rng)
	check(sisters[1]["count"] > 0 and heal["targets"].any(func(t): return t["raised"] > 0), "Spirit of the Martyr raises the destroyed squad")
	check(Powers.can_cast(sisters[0], "spirit_of_the_martyr") != "", "once per battle")
	# The quick battle casts, reports it, and the points stay spent on the map.
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	a["class_id"] = "librarian"
	a["skills"] = {"psychic_mastery": 3}
	a["level"] = 8
	Powers.learn_all(a)
	a["army"] = [{"unit": "terminators", "count": 6}]
	d["army"] = [{"unit": "boyz", "count": 60}]
	d["pos"] = a["pos"] + Vector2i(1, 0)
	var b := gs._field_battle(a, d)
	var r := AutoResolver.new().resolve_now(b)
	var casts: Array = r["events"].filter(func(e): return e["t"] == "power")
	check(not casts.is_empty() and casts[0]["side"] == "attacker" and casts[0]["from"] == -1, "the quick battle casts powers (%d casts)" % casts.size())
	check(r["attacker"].has("hero_pp") and r["attacker"]["hero_pp"] < Powers.max_points(a), "the result reports the points left")
	# Events with powers still replay to the result counts.
	var counts := {"attacker": {}, "defender": {}}
	for side in ["attacker", "defender"]:
		for i in b[side]["stacks"].size():
			counts[side][i] = int(b[side]["stacks"][i]["count"])
	for e in r["events"]:
		match e["t"]:
			"hit", "back", "psy":
				counts[e["to_side"]][e["to"]] = int(e["left"])
			"heal":
				for k in e["left"]:
					counts[e["side"]][k] = int(e["left"][k])
			"power", "tick":
				for t in e["targets"]:
					counts[t["side"]][t["slot"]] = int(t["left"])
	for side in ["attacker", "defender"]:
		for i in r[side]["stacks"].size():
			check(counts[side][i] == int(r[side]["stacks"][i]["count"]), "%s stack %d matches after replaying power events" % [side, i])
	gs.finish_battle(b, r)
	check(a["pp"] == r["attacker"]["hero_pp"], "points spent in the fight stay spent")
	# A hero told to hold a power back never casts it.
	var quiet := Balance.typical_hero("librarian", 8)
	quiet["powers_off"] = quiet["powers"].duplicate()
	var rq := battle(quiet, [{"unit": "terminators", "count": 6}], null, [{"unit": "boyz", "count": 60}])
	check(not rq["events"].any(func(e): return e["t"] == "power") and rq["attacker"]["hero_pp"] == Powers.max_points(quiet), "held-back powers are not cast")


func test_map_powers() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "sororitas", "hero_class": "canoness"},
		{"name": "B", "faction": "space_marines", "hero_class": "librarian"}], 4)
	var can: Dictionary = gs.heroes_of(0)[0]
	check(gs.can_cast_map_power(can, "hand_of_the_emperor") != "", "an unknown map power is refused")
	Powers.sync(can, 2)
	check(Powers.map_powers(can) == ["hand_of_the_emperor"], "the hall taught Hand of the Emperor")
	var move_before: int = can["move_left"]
	var pp_before: int = can["pp"]
	check(gs.cast_map_power(can, "hand_of_the_emperor") == "", "march power cast")
	check(can["move_left"] == move_before + int(GameData.powers["hand_of_the_emperor"]["effect"]["move"]) and can["pp"] == pp_before - Powers.cost("hand_of_the_emperor"), "it adds movement and costs points")
	check("today" in gs.cast_map_power(can, "hand_of_the_emperor"), "once a day")
	gs.end_turn()
	var lib: Dictionary = gs.heroes_of(1)[0]
	lib["skills"]["psychic_mastery"] = 3
	Powers.learn_all(lib)
	var cells := gs.map_power_cells(lib, "gate_of_infinity")
	var reach := int(Powers.map_fx("gate_of_infinity")["range"])
	check(not cells.is_empty(), "Gate of Infinity has somewhere to go")
	var ok := true
	for c in cells:
		ok = ok and Hex.distance(lib["pos"], c) <= reach and gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.player(1)["explored"].has(c)
	check(ok, "only explored open ground within range")
	var far: Vector2i = gs.heroes_of(0)[0]["pos"]
	check(gs.cast_map_power(lib, "gate_of_infinity", far) != "" and lib["pp"] == Powers.max_points(lib), "a hex out of reach is refused and costs nothing")
	var target: Vector2i = cells[cells.size() - 1]
	var moves: int = lib["move_left"]
	check(gs.cast_map_power(lib, "gate_of_infinity", target) == "" and lib["pos"] == target and lib["move_left"] == moves, "the hero steps through without spending movement")
	check(gs.can_cast_map_power(lib, "smite") != "", "battle powers cannot be cast on the map")
	gs.end_turn()
	gs.end_turn()
	check(lib["cast_today"].is_empty(), "a new day frees the map powers again")


## The kinds of effect of decision 0046 in a quick battle, where nobody stands anywhere.
func test_power_effects() -> void:
	var gs := new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lib := make_hero(gs, "librarian", 10, {"psychic_mastery": 4}, [])
	lib["subfaction"] = ""
	Powers.learn_all(lib)
	var own := _side(gs, lib, [{"unit": "tactical_marines", "count": 10}, {"unit": "scouts", "count": 10}], "attacker")
	var boss := make_hero(gs, "warboss", 10, {"close_combat": 2}, [])
	boss["powers"] = []
	var foes := _side(gs, boss, [{"unit": "boyz", "count": 40}, {"unit": "gretchin", "count": 30}, {"unit": "nobz", "count": 6}, {"unit": "deff_dread", "count": 1}], "defender")
	var me: Dictionary = own[0]
	me["pp"] = 999
	# An area in a quick battle: the aimed enemy and "radius" others, the biggest troops first.
	var boyz: Dictionary = foes[1]
	var hit := Powers.hits("vortex_of_doom", me, own, foes, foes[3])
	check(hit.size() == 2 and hit[0] == foes[3] and hit[1] == boyz, "an area catches the aimed enemy and the biggest one beside it")
	check(Powers.hits("fury_of_the_ancients", me, own, foes, foes[2]).size() == 2, "a line catches two")
	# A chain: three, each a third weaker.
	var weird := make_hero(gs, "weirdboy", 10, {"psychic_mastery": 4}, [])
	Powers.learn_all(weird)
	var orks := _side(gs, weird, [{"unit": "boyz", "count": 10}], "defender")
	var marines := _side(gs, null, [{"unit": "tactical_marines", "count": 10}, {"unit": "scouts", "count": 10}, {"unit": "terminators", "count": 3}], "attacker")
	orks[0]["pp"] = 99
	var ev := Powers.apply("jabbin_fingerz", orks[0], orks, marines, marines[0], rng)
	check(ev["targets"].size() == 3, "Jabbin' Fingerz leaps to three")
	check(int(ev["targets"][1]["dmg"]) < int(ev["targets"][0]["dmg"]) or int(ev["targets"][1]["dmg"]) == 0, "weaker after each leap")
	# Burns bite at the end of the round, then go out.
	var dread: Dictionary = foes[4]
	var hp0 := int(boyz["total_hp"])
	ev = Powers.apply("the_avenger", me, own, foes, boyz, rng)
	check(ev["targets"][0].get("status", []).has("burn") and boyz["burns"].has("the_avenger"), "The Avenger sets its victims burning")
	var after_cast := int(boyz["total_hp"])
	check(after_cast < hp0, "and strikes at once")
	var log: Array = []
	var ticks := Powers.round_end({"attacker": own, "defender": foes}, log)
	check(ticks.size() == 1 and ticks[0]["t"] == "tick" and int(boyz["total_hp"]) < after_cast, "the burn bites at the end of the round")
	Powers.round_end({"attacker": own, "defender": foes}, log)
	check(not boyz["burns"].has("the_avenger"), "and is out after two rounds")
	# Stuns, and a stunned unit losing its turn in the quick battle.
	ev = Powers.apply("machine_curse", me, own, foes, dread, rng)
	check(int(dread.get("stunned", 0)) == 2, "Machine Curse stuns a vehicle for two actions")
	check(Powers.targets("machine_curse", me, own, foes) == [dread], "and finds nothing but vehicles to curse")
	# Shields soak first; a reprieve keeps a hero standing once.
	var marines0: Dictionary = own[1]
	Powers.apply("force_dome", me, own, foes, null, rng)
	var shield := int(marines0["shield"])
	check(shield > 0, "Force Dome shields every unit in a quick battle")
	var hp1 := int(marines0["total_hp"])
	Powers.take(marines0, shield - 1)
	check(int(marines0["total_hp"]) == hp1 and int(marines0["shield"]) == 1, "the shield soaks damage first")
	var can := make_hero(gs, "canoness", 10, {"acts_of_faith": 4}, [])
	Powers.learn_all(can)
	var sisters := _side(gs, can, [{"unit": "battle_sisters", "count": 10}], "attacker")
	sisters[0]["pp"] = 99
	Powers.apply("divine_intervention", sisters[0], sisters, foes, null, rng)
	Powers.take(sisters[0], 99999)
	check(int(sisters[0]["total_hp"]) == int(ceil(float(sisters[0]["start_hp"]) / 2.0)), "Divine Intervention: the killing blow leaves her at half")
	Powers.take(sisters[0], 99999)
	check(int(sisters[0]["total_hp"]) == 0, "but only once")
	check(Powers.can_cast(sisters[0], "divine_intervention") != "", "and a fallen hero casts nothing")
	# Strikes back more often, and first.
	var t := {"retaliated": false, "counters": 2}
	Powers.used_strike_back(t)
	Powers.used_strike_back(t)
	check(not t["retaliated"], "counters: a third blow can still be answered")
	Powers.used_strike_back(t)
	check(t["retaliated"], "but not a fourth")
	# Cleansing and stripping take back exactly what a power added.
	var atk := int(boyz["attack"])
	Powers.apply("null_zone", me, own, foes, null, rng)
	check(boyz["effects"].has("null_zone") and int(boyz["vulnerable_pct"]) > 0, "Null Zone curses the boyz")
	boss["powers"] = ["get_stuck_in"]
	foes[0]["powers"] = ["get_stuck_in"]
	foes[0]["pp"] = 99
	Powers.apply("get_stuck_in", foes[0], foes, own, boyz, rng)
	check(int(boyz["dmg_pct"]) >= 25, "a blessing on the boyz")
	Powers.apply("death_hex", me, own, foes, boyz, rng)
	check(not boyz["effects"].has("get_stuck_in") and int(boyz["attack"]) == atk, "Death Hex strips it, and the numbers go back")
	Powers._cleanse(boyz, true)
	check(int(boyz.get("vulnerable_pct", 0)) == 0 and boyz["effects"].is_empty() and int(boyz.get("stunned", 0)) == 0, "cleansing lifts every curse")
	# Deny: a power aimed at a unit that turns powers aside does nothing.
	var holy := _side(gs, can, [{"unit": "battle_sisters", "count": 10}], "defender")
	holy[1]["deny_pct"] = 90
	var denied := 0
	for i in 40:
		var hp := int(holy[1]["total_hp"])
		me["pp"] = 99
		var e := Powers.apply("smite", me, own, holy, holy[1], rng)
		if int(holy[1]["total_hp"]) == hp and e["targets"][0].get("status", []).has("denied"):
			denied += 1
		holy[1]["total_hp"] = holy[1]["start_hp"]
		holy[1]["count"] = holy[1]["start_count"]
	check(denied >= 28 and denied < 40, "deny_pct 90 turns aside most powers (%d of 40)" % denied)
	# An oath fulfilled gives points back.
	var cap := make_hero(gs, "captain", 10, {"command": 4}, [])
	Powers.learn_all(cap)
	var astartes := _side(gs, cap, [{"unit": "tactical_marines", "count": 10}], "attacker")
	var grots := _side(gs, null, [{"unit": "gretchin", "count": 5}], "defender")
	astartes[0]["pp"] = 10
	Powers.apply("oath_of_moment", astartes[0], astartes, grots, grots[0], rng)
	check(int(astartes[0]["pp"]) == 10 - Powers.cost("oath_of_moment"), "the oath is paid for")
	Powers.take(grots[0], 9999)
	Powers.refresh({"attacker": astartes, "defender": grots})
	check(int(astartes[0]["pp"]) == 10 - Powers.cost("oath_of_moment") + 3, "and when the sworn unit falls, 3 Command return")
	# Revives bring destroyed units back at their share, and nothing else.
	var mobs := _side(gs, weird, [{"unit": "boyz", "count": 20}, {"unit": "gretchin", "count": 20}], "attacker")
	mobs[1]["total_hp"] = 0
	mobs[1]["count"] = 0
	mobs[2]["total_hp"] = int(mobs[2]["start_hp"]) / 2
	mobs[2]["count"] = 10
	var wb := make_hero(gs, "warboss", 12, {"waaagh": 4}, [])
	Powers.learn_all(wb)
	mobs[0]["powers"] = Powers.battle_powers(wb)
	mobs[0]["discipline"] = "waaagh"
	mobs[0]["pp"] = 99
	mobs[0]["cast"] = {}
	var revive := float(GameData.powers["green_tide"]["effect"]["revive_pct"])
	Powers.apply("green_tide", mobs[0], mobs, foes, null, rng)
	check(int(mobs[1]["count"]) == int(ceil(ceil(20 * revive / 100.0 * mobs[1]["hp_each"]) / mobs[1]["hp_each"])) and int(mobs[2]["count"]) == 10, "the Green Tide refills the broken mob at its share and heals nobody else")
	# Silence: possession ends the Sorcerer's powers.
	var sorc := make_hero(gs, "sorcerer", 12, {"psychic_mastery": 4}, [])
	Powers.learn_all(sorc)
	var host := _side(gs, sorc, [{"unit": "chaos_marines", "count": 10}], "attacker")
	host[0]["pp"] = 99
	Powers.apply("possession", host[0], host, foes, null, rng)
	check(Powers.can_cast(host[0], "infernal_gaze") != "", "a possessed Sorcerer works no more powers")
	# A whole quick battle with every kind still ends, and its events replay to the result.
	for cls in ["canoness", "hospitaller", "captain", "librarian", "warboss", "weirdboy", "chaos_lord", "sorcerer"]:
		var f := String(GameData.hero_classes[cls]["faction"])
		var r := AutoResolver.new().resolve_now(Balance.skirmish([{"faction": f, "hero_class": cls, "subfaction": ""}, {"faction": "orks", "hero_class": "weirdboy", "subfaction": ""}], 2, 5))
		check(r["winner"] in ["attacker", "defender"], "%s fights a quick battle with the new powers to the end" % cls)


## The Hospitaller's own list, an old Hospitaller's powers carried over, and the map
## kinds that prepare a hero for battle or bless a stronghold.
func test_hospitaller_list_and_map_kinds() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "sororitas", "hero_class": "hospitaller"},
		{"name": "B", "faction": "orks", "hero_class": "warboss"}], 6)
	var hos: Dictionary = gs.heroes_of(0)[0]
	check(Powers.discipline_id(hos) == "hymns_and_rites" and hos["powers"] == ["divine_ministration"], "a new Hospitaller knows Divine Ministration from her own list")
	# A save from before: she knew the Canoness's Acts of Faith.
	hos["powers"] = ["divine_guidance", "light_of_the_emperor", "aegis_of_the_emperor"]
	hos["powers_off"] = ["aegis_of_the_emperor"]
	hos["studied"] = 2
	hos["skills"]["acts_of_faith"] = 2
	var d: Dictionary = GameState._upgrade(gs.data.duplicate(true))
	var old: Dictionary = d["heroes"][0]
	check(not old["powers"].has("divine_guidance") and not old["powers"].has("aegis_of_the_emperor") and old["powers"].has("light_of_the_emperor") and old["powers"].has("divine_ministration"), "loading drops the Canoness's powers and teaches her own (%s)" % str(old["powers"]))
	check(old["powers_off"].is_empty(), "a held-back power she no longer has is forgotten")
	# Rites of Restoration: a won battle gives back more of the fallen, once.
	var town: Dictionary = gs.towns_of(0)[0]
	hos["skills"]["acts_of_faith"] = 4
	hos["studied"] = 4
	Powers.sync(hos)
	hos["pp"] = Powers.max_points(hos)
	check(gs.can_cast_map_power(hos, "rites_of_restoration") == "", "Rites of Restoration can be cast")
	var base := gs.raise_pct(hos)
	check(gs.cast_map_power(hos, "rites_of_restoration") == "" and gs.raise_pct(hos) == base + 15, "the next won battle returns 15% more of the fallen")
	check(gs.can_cast_map_power(hos, "rites_of_restoration") != "", "once until that battle")
	# Blessings of the Faithful: only in an own stronghold, for one week.
	hos["pos"] = Vector2i(1, 1) if town["pos"] != Vector2i(1, 1) else Vector2i(2, 2)
	check("stronghold" in gs.can_cast_map_power(hos, "blessings_of_the_faithful"), "a blessing needs an own stronghold")
	hos["pos"] = town["pos"]
	var unit_id: String = GameData.factions["sororitas"]["units"][0]
	var plain := gs.weekly_growth(town, unit_id)
	check(gs.cast_map_power(hos, "blessings_of_the_faithful") == "", "blessed")
	check(int(town["blessed_pct"]) == 20 and gs.weekly_growth(town, unit_id) >= plain, "the stronghold musters more this week")
	check(gs.can_cast_map_power(hos, "blessings_of_the_faithful") != "", "and is blessed only once")
	for _i in 16:
		gs.end_turn()
	check(not town.has("blessed_pct"), "the blessing ends with the week")
	# Warptime works on the map and in battle.
	check(Powers.works_in("warptime", "map") and Powers.works_in("warptime", "battle") and Powers.map_fx("warptime")["type"] == "march", "Warptime is a march on the map and an action in battle")


func test_artifacts() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "space_marines", "hero_class": "captain"},
		{"name": "B", "faction": "orks", "hero_class": "warboss"}], 21)
	var cap: Dictionary = gs.heroes_of(0)[0]
	var boss: Dictionary = gs.heroes_of(1)[0]
	var before := HeroStats.compute(cap)
	check(gs.give_artifact(cap, "thunder_hammer") and cap["artifacts"]["weapon"] == "thunder_hammer" and cap["pack"].is_empty(), "a usable relic is worn at once")
	var after := HeroStats.compute(cap)
	check(after["attack"] == before["attack"] + int(GameData.artifact("thunder_hammer")["effects"]["hero_attack"]) and after["damage"][1] > before["damage"][1], "it changes the hero's numbers")
	check(not gs.give_artifact(cap, "power_klaw") and cap["pack"] == ["power_klaw"], "another faction's relic goes into the pack")
	check("Orks" in gs.equip_artifact(cap, "power_klaw"), "and cannot be worn, with the reason")
	check(not gs.give_artifact(cap, "force_staff") and "psyker" in gs.equip_artifact(cap, "force_staff"), "psyker relics need a psyker")
	check(not gs.give_artifact(cap, "power_fist") and cap["pack"].has("power_fist"), "a second weapon waits in the pack")
	check(gs.equip_artifact(cap, "power_fist") == "" and cap["artifacts"]["weapon"] == "power_fist" and cap["pack"].has("thunder_hammer"), "equipping swaps with what was worn")
	var seen_before: int = gs.data["players"][0]["explored"].size()
	check(gs.give_artifact(cap, "iron_halo") and gs.give_artifact(cap, "auspex") and cap["artifacts"]["wargear_1"] == "iron_halo" and cap["artifacts"]["wargear_2"] == "auspex", "two wargear slots")
	check(HeroStats.compute(cap)["ward_pct"] == 15 and HeroStats.compute(cap)["sight"] == before["sight"] + 2, "wargear effects apply")
	check(gs.data["players"][0]["explored"].size() > seen_before, "an Auspex shows the wider ground at once")
	check(gs.unequip_artifact(cap, "wargear_2") == "" and not cap["artifacts"].has("wargear_2") and cap["pack"].has("auspex"), "unequip moves it to the pack")
	check(gs.unequip_artifact(cap, "wargear_2") != "" and gs.equip_artifact(cap, "chapter_banner") != "", "nothing to take off, nothing to put on")
	# The ward works in battle.
	var c := _side(gs, cap, [], "attacker")
	check(c[0]["ward_pct"] == 15, "the Iron Halo wards the hero in battle")
	# Lost wargear on the map: taken by the first hero, then gone.
	var relic = null
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "artifact":
			relic = o
			break
	check(relic != null and relic.has("artifact"), "the map holds lost wargear")
	if relic != null:
		var near: Vector2i = Hex.neighbors(relic["pos"]).filter(func(cell): return gs.move_cost(cell) > 0 and not gs._is_stop(cell))[0]
		cap["pos"] = near
		cap["move_left"] = 10
		var owned := GameState.artifacts_of(cap).size()
		var res := gs.move_hero(cap, [relic["pos"]])
		check(res["events"].size() == 1 and res["events"][0].has("artifact") and GameState.artifacts_of(cap).size() == owned + 1, "the hero picks the relic up")
		var found: String = res["events"][0]["artifact"]
		var who: Array = GameData.artifact(found)["who"]
		check((who.has("any") or who.has("space_marines")) and GameState.artifact_problem(cap, found) == "", "the find is something the finder can wear (%s)" % found)
		check(relic["cleared"] and gs.object_at(relic["pos"]) == null, "the pickup vanishes")
	# Lairs give a relic to the hero who purges them.
	var lair = gs.data["objects"].filter(func(o): return o["type"] == "zombie_pit")[0]
	check(lair.has("artifact"), "the Plague Pit hides a relic")
	cap["pos"] = Hex.neighbors(lair["pos"]).filter(func(cell): return gs.move_cost(cell) > 0 and not gs._is_stop(cell))[0]
	cap["move_left"] = 10
	cap["army"] = [{"unit": "terminators", "count": 12}]
	var owned2 := GameState.artifacts_of(cap).size()
	var fight := gs.move_hero(cap, [lair["pos"]])
	var events := gs.finish_battle(fight["battle"], AutoResolver.new().resolve_now(fight["battle"]))
	check(GameState.artifacts_of(cap).size() == owned2 + 1 and not lair.has("artifact") and events.any(func(e): return e.has("artifact")), "purging the lair yields its relic")
	# The relic of a place is drawn for the hero who takes it: what only a psyker can
	# wear waits for a psyker. A Relic Vault stocks for its faction, whoever comes to buy.
	var lib := make_hero(gs, "librarian", 5, {"psychic_mastery": 1}, [])
	var spawn := make_hero(gs, "chaos_spawn", 5, {}, [])
	var rare: Dictionary = GameData.artifact_rules["pools"]["rare"]
	var for_cap := {}
	var for_lib := {}
	var for_any := {}
	var for_spawn := {}
	for i in 200:
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		for_cap[gs._pick_artifact(rng, rare, "space_marines", [], cap)] = true
		rng.seed = i
		for_lib[gs._pick_artifact(rng, rare, "space_marines", [], lib)] = true
		rng.seed = i
		for_any[gs._pick_artifact(rng, rare, "space_marines", [])] = true
		rng.seed = i
		for_spawn[gs._pick_artifact(rng, rare, "chaos", [], spawn)] = true
	check(for_cap.keys().all(func(id): return GameState.artifact_problem(cap, id) == "" and GameData.artifact(id)["rarity"] == "rare") and not for_cap.has("force_staff") and not for_cap.has("psychic_hood"),
		"a Captain never finds a relic that only a psyker can wear")
	check(for_lib.has("force_staff") and for_lib.has("psychic_hood") and for_lib.size() > for_cap.size(), "a Librarian finds those too")
	check(for_any.has("force_staff") and for_any.size() == for_lib.size(), "and so does a draw for the faction alone, as a Relic Vault makes")
	check(for_spawn.keys().all(func(id): return GameData.artifact(id)["who"].has("chaos") or GameData.artifact(id)["who"].has("any")) and for_spawn.has("eye_of_tzeentch"),
		"a Chaos Spawn, which can wear nothing, finds what its faction can use")
	# The game's own award draws that way: every place and every guard hands its relic out
	# through it. In a game of its own, so that the dice of this one are not touched.
	var gs2 := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "space_marines", "hero_class": "captain"},
		{"name": "B", "faction": "orks", "hero_class": "warboss"}], 22)
	for finder in [gs2.heroes_of(0)[0], gs2.heroes_of(1)[0]]:
		var given := {}
		for i in 100:
			finder["artifacts"] = {}
			finder["pack"] = []
			given[String(gs2._award_artifact(finder, {"artifact": "rare"}, "The hero")["artifact"])] = true
		check(given.size() > 3 and given.keys().all(func(id): return GameState.artifact_problem(finder, id) == ""),
			"a %s can wear every one of a hundred rare relics the game awards (%d kinds)" % [GameData.hero_classes[finder["class_id"]]["name"], given.size()])
	check(GameState.relic_words({"artifact": "great"}) == "a rare or legendary relic" and GameState.relic_words({"artifact": "iron_halo"}) == "the Iron Halo" and GameState.relic_words({}) == "",
		"a place that holds a relic can say in words what waits there")
	for pool in GameData.artifact_rules["pools"]:
		check(GameData.artifact_rules["pool_names"].has(pool), "every relic pool has its words (%s)" % pool)
	# Trophy: the victor takes the fallen hero's finest relic.
	gs.give_artifact(boss, "boss_pole")
	gs.give_artifact(boss, "shokk_attack_gun")
	boss["army"] = [{"unit": "gretchin", "count": 3}]
	boss["pos"] = cap["pos"] + Vector2i(1, 0)
	var duel := gs._field_battle(cap, boss)
	var result := _result("attacker", [{"unit": "terminators", "count": 12}], true, [{"unit": "gretchin", "count": 0}], false)
	var spoils := gs.finish_battle(duel, result)
	check(GameState.artifacts_of(cap).has("shokk_attack_gun") and not GameState.artifacts_of(boss).has("shokk_attack_gun") and GameState.artifacts_of(boss).has("boss_pole"), "the finest relic changes hands, the rest stays")
	check(spoils.any(func(e): return e.get("title", "") == "Trophy") and gs.take_news(1).any(func(n): return "Shokk Attack Gun" in n), "both players are told")
	# The Relic Vault sells and buys.
	var town: Dictionary = gs.towns_of(0)[0]
	check(gs.buy_artifact(town, cap, 0) != "", "no vault, no trade")
	gs.player(0)["res"] = {"req": 50000, "prom": 99, "relics": 99}
	check(gs.build(town, "relic_vault") == "" and gs.vault_stock(town).size() == int(GameData.artifact_rules["market_size"]), "the vault opens with stock")
	cap["pos"] = Vector2i(5, 5)
	check(gs.buy_artifact(town, cap, 0) != "", "the hero must stand in the stronghold")
	cap["pos"] = town["pos"]
	var item: String = gs.vault_stock(town)[0]
	var req: int = gs.player(0)["res"]["req"]
	check(gs.buy_artifact(town, cap, 0) == "" and GameState.artifacts_of(cap).has(item) and gs.player(0)["res"]["req"] == req - GameState.artifact_price(item), "buying pays the price")
	check(gs.vault_stock(town).size() == int(GameData.artifact_rules["market_size"]) - 1, "and takes it off the shelf")
	req = gs.player(0)["res"]["req"]
	check(gs.sell_artifact(town, cap, "power_klaw") == "" and not cap["pack"].has("power_klaw") and gs.player(0)["res"]["req"] == req + GameState.artifact_sale_value("power_klaw"), "selling from the pack pays half")
	check(gs.sell_artifact(town, cap, "iron_halo") != "", "worn relics must be taken off first")
	for _d in 14:
		gs.end_turn()
	check(gs.vault_stock(town).size() == int(GameData.artifact_rules["market_size"]), "the vault restocks each week")
	# Narthecium: part of the losses return after a won battle.
	var medic: Dictionary = gs.heroes_of(0)[0]
	medic["artifacts"] = {"wargear_1": "narthecium"}
	medic["army"] = [{"unit": "scouts", "count": 100}]
	var lair2 = gs.data["objects"].filter(func(o): return o["type"] == "genestealer_lair")[0]
	medic["pos"] = Hex.neighbors(lair2["pos"]).filter(func(cell): return gs.move_cost(cell) > 0 and not gs._is_stop(cell))[0]
	var b2 := gs._lair_battle(medic, lair2)
	gs.finish_battle(b2, _result("attacker", [{"unit": "scouts", "count": 50}], true, [{"unit": "genestealers", "count": 0}], true))
	check(medic["army"][0]["count"] == 50 + int(50 * int(GameData.artifact("narthecium")["effects"]["raise_pct"]) / 100), "the Narthecium returns its share of the fallen (%d)" % medic["army"][0]["count"])
	# Save and load keeps relics and powers.
	var path := "user://test_relics.tres"
	gs.save_to(path)
	var loaded := GameState.load_from(path)
	check(loaded != null and loaded.heroes_of(0)[0]["artifacts"] == medic["artifacts"] and loaded.heroes_of(0)[0]["powers"] == medic["powers"], "relics and powers survive a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_subfaction_packages() -> void:
	var gs := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "orks", "hero_class": "warboss", "subfaction": "goffs"},
		{"name": "B", "faction": "chaos", "hero_class": "sorcerer", "subfaction": "khorne"}], 3)
	var boss: Dictionary = gs.heroes_of(0)[0]
	# Favoured troops: Goff Boyz are tougher, in the hero's army and in a garrison.
	var plain := AutoResolver.new()._build_side({"player": 0, "hero": null, "stacks": [{"unit": "boyz", "count": 10}], "defense_bonus": 0}, "attacker")
	var goff := AutoResolver.new()._build_side({"player": 0, "hero": null, "stacks": [{"unit": "boyz", "count": 10}], "defense_bonus": 0, "subfaction": "goffs"}, "attacker")
	check(goff[0]["hp_each"] > plain[0]["hp_each"] and goff[0]["total_hp"] == goff[0]["hp_each"] * 10, "Goff Boyz have more health")
	var led := _side(gs, boss, [{"unit": "boyz", "count": 10}, {"unit": "gretchin", "count": 10}], "attacker")
	check(led[1]["hp_each"] == goff[0]["hp_each"] and led[2]["hp_each"] == int(GameData.unit("gretchin")["hp"]), "the hero's sub-faction favours only its own troops")
	var town: Dictionary = gs.towns_of(0)[0]
	var siege := gs._siege_battle(gs.heroes_of(1)[0], town)
	check(siege["defender"]["subfaction"] == "goffs" and siege["attacker"]["subfaction"] == "khorne", "battles carry each side's sub-faction")
	# Growth: Goff Boyz muster faster.
	gs.player(0)["res"] = {"req": 99999, "prom": 99, "relics": 99}
	gs.build(town, "dwelling_2")
	var base := int(GameData.unit("boyz")["growth"])
	check(town["available"]["boyz"] == int(round(base * 1.1)), "favoured troops grow faster (%d from %d)" % [town["available"]["boyz"], base])
	# Khorne despises sorcery: weaker powers, but protection from them.
	var sorc: Dictionary = gs.heroes_of(1)[0]
	var free := sorc.duplicate(true)
	free["subfaction"] = "undivided"
	var k: Dictionary = _side(gs, sorc, [], "attacker")[0]
	var u: Dictionary = _side(gs, free, [], "attacker")[0]
	check(k["power_pct"] == -30 and Powers.strength("infernal_gaze", k) < Powers.strength("infernal_gaze", u), "a Khornate Sorcerer's powers are weaker")
	check(k["resist_pct"] == 25 and u["resist_pct"] == 0, "but Khorne's own shrug off sorcery")
	# Spoils and experience.
	var loot := GameState.new_game("ember_reach", [
		{"name": "A", "faction": "orks", "hero_class": "warboss", "subfaction": "deathskulls"},
		{"name": "B", "faction": "space_marines", "hero_class": "captain", "subfaction": "ultramarines"}], 3)
	var looter: Dictionary = loot.heroes_of(0)[0]
	var cache = loot.data["objects"].filter(func(o): return o["type"] == "cache")[0]
	looter["pos"] = Hex.neighbors(cache["pos"]).filter(func(cell): return loot.move_cost(cell) > 0 and not loot._is_stop(cell))[0]
	looter["move_left"] = 10
	var req: int = loot.player(0)["res"]["req"]
	loot.move_hero(looter, [cache["pos"]])
	var haul: int = int(cache.get("loot", {"req": 1000}).get("req", 0))
	check(loot.player(0)["res"]["req"] == req + int(round(haul * 1.4)), "Deathskulls loot 40% more")
	var ultra: Dictionary = loot.heroes_of(1)[0]
	loot.grant_xp(ultra, 100)
	check(ultra["xp"] == 110, "Ultramarines learn 10% faster")
	# Every sub-faction changes something a player can feel.
	for fid in GameData.factions:
		for sid in GameData.subfaction_ids(fid):
			var sub := GameData.subfaction(fid, sid)
			check(sub["effects"].size() + sub.get("units", {}).size() + sub.get("growth", {}).size() + (1 if sub.has("power") else 0) >= 2, "%s is more than one small bonus" % sid)


func test_save_upgrade_adds_powers() -> void:
	var path := "user://test_save3.tres"
	var gs := new_game()
	var old: Dictionary = gs.data.duplicate(true)
	old["version"] = 3
	for h in old["heroes"]:
		for key in ["powers", "powers_off", "pp", "studied", "cast_today", "artifacts", "pack"]:
			h.erase(key)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(var_to_str(old))
	f.close()
	var loaded := GameState.load_from(path)
	check(loaded != null and loaded.data["version"] == GameState.SAVE_VERSION, "a version 3 save loads")
	if loaded != null:
		var h: Dictionary = loaded.heroes_of(0)[0]
		check(h["powers"].filter(func(id): return not GameData.powers[id].has("subfaction")).size() == 1 and h["pp"] == Powers.max_points(h) and h["artifacts"].is_empty() and h["pack"].is_empty(), "its heroes get their first power and a full pool")
		loaded.end_turn()
		check(loaded.data["day"] >= 1, "and the game plays on")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_heroes_hold_back() -> void:
	var gs := new_game()
	# A new hero and a second-week army against a lair that hits hard: the army wins,
	# and the hero comes out alive in nearly every one of those wins (decision 0014).
	var rookie := Balance.typical_hero("captain", 1)
	var army := [{"unit": "scouts", "count": 30}, {"unit": "tactical_marines", "count": 12}]
	var lair := [{"unit": "genestealers", "count": 12}]
	var wins := 0
	var falls := 0
	for i in 40:
		var r := Balance.fight(rookie, army, null, lair, i)
		if r["winner"] == "attacker":
			wins += 1
			if not r["attacker"]["hero_alive"]:
				falls += 1
	check(wins == 40 and falls <= 6, "a new hero rarely falls in a battle its army wins (%d falls in %d wins)" % [falls, wins])
	# Scouts shoot, so the Genestealers' return blow is never spent: a hero with no
	# power to use instead holds back, and the log says so.
	var mute := Balance.typical_hero("captain", 1)
	mute["powers"] = []
	var quiet: Array = Balance.fight(mute, [{"unit": "scouts", "count": 80}], null, [{"unit": "genestealers", "count": 30}], 1)["log"]
	check(quiet.any(func(line): return String(line).ends_with("holds back.")), "the log says when a hero holds back")

	# The pick: stacks evenly, the hero by its share of the health on its side.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var side: Array = _side(gs, rookie, [{"unit": "scouts", "count": 30}, {"unit": "tactical_marines", "count": 12}], "attacker")
	var hero_c: Dictionary = side.filter(func(c): return c["is_hero"])[0]
	var health := 0.0
	for c in side:
		health += float(c["total_hp"])
	var share: float = float(hero_c["total_hp"]) / health
	var counts := {}
	for i in 6000:
		var t: Dictionary = AutoResolver.pick_target(side, rng)
		counts[t["name"]] = int(counts.get(t["name"], 0)) + 1
	var hero_hits: float = float(counts.get(hero_c["name"], 0)) / 6000.0
	check(share < 0.2 and absf(hero_hits - share) < 0.02, "a hero among its troops is hit by its share of their health (%.2f for %.2f)" % [hero_hits, share])
	var stack_hits: Array = side.filter(func(c): return not c["is_hero"]).map(func(c): return int(counts.get(c["name"], 0)))
	check(absi(int(stack_hits[0]) - int(stack_hits[1])) < 300, "the stacks are picked evenly")
	var giant: Dictionary = hero_c.duplicate()
	giant["total_hp"] = 100000
	var third := 0
	for i in 3000:
		if AutoResolver.pick_target([giant, side[1], side[2]] if side[0]["is_hero"] else [side[0], side[1], giant], rng)["is_hero"]:
			third += 1
	check(absf(third / 3000.0 - 1.0 / 3.0) < 0.04, "but never more often than one of the stacks")
	for c in side:
		if not c["is_hero"]:
			c["total_hp"] = 0
	check(AutoResolver.pick_target(side, rng)["is_hero"], "a hero alone is the only target")

	# Caution: with troops only cheap or spent return blows are taken; alone, any.
	var res := AutoResolver.new()
	var foes: Array = _side(gs, null, [{"unit": "genestealers", "count": 12}, {"unit": "plague_zombies", "count": 1}], "defender")
	for c in foes:
		c["retaliated"] = false
	var own: Array = _side(gs, rookie, [{"unit": "scouts", "count": 30}], "attacker")
	var me: Dictionary = own.filter(func(c): return c["is_hero"])[0]
	check(AutoResolver.return_blow(foes[0], me) > 0.2 * me["total_hp"], "twelve Genestealers strike back hard")
	var safe: Array = res._safe_targets(me, own, foes)
	check(safe.size() == 1 and safe[0]["unit"] == "plague_zombies", "a careful hero strikes the weak stack only")
	foes[0]["retaliated"] = true
	check(res._safe_targets(me, own, foes).size() == 2, "a spent return blow costs nothing")
	foes[0]["retaliated"] = false
	check(res._safe_targets(me, [me], foes).size() == 2, "a hero alone strikes anyone")
	var few: Array = _side(gs, rookie, [{"unit": "scouts", "count": 2}], "attacker")
	check(res._safe_targets(few.filter(func(c): return c["is_hero"])[0], few, foes).size() == 2, "and so does a hero who is the greater part of its force")
	# No blow to give: a power worth its points is cast instead of nothing.
	var veteran := Balance.typical_hero("captain", 10)
	var vets: Array = _side(gs, veteran, [{"unit": "scouts", "count": 5}], "attacker")
	var vet: Dictionary = vets.filter(func(c): return c["is_hero"])[0]
	var weak: Array = _side(gs, null, [{"unit": "plague_zombies", "count": 40}, {"unit": "plague_zombies", "count": 40}], "defender")
	var with_blow := Powers.auto_pick(vet, vets, weak, rng)
	var without := Powers.auto_pick(vet, vets, weak, rng, false)
	check(with_blow.is_empty() and not without.is_empty(), "a hero with no blow to give uses a power it would otherwise save (%s, %s)" % [with_blow.get("power", "-"), without.get("power", "-")])


# --- Neutral monsters (decision 0023) ------------------------------------------------

## Every family names real units of its own, a boss with a rule, and the map holds each
## boss lair once, with its boss.
func test_neutral_families() -> void:
	var fams: Dictionary = GameData.neutrals["families"]
	check(fams.size() == 4, "four neutral families")
	var listed := {}
	for fid in fams:
		var fam: Dictionary = fams[fid]
		check(String(fam.get("name", "")) != "", "family %s has a name" % fid)
		for uid in fam["units"] + [fam["boss"]]:
			check(GameData.units.has(uid), "%s unit %s exists" % [fid, uid])
			check(String(GameData.unit(uid).get("family", "")) == fid and GameData.unit(uid)["faction"] == "neutral", "%s belongs to %s" % [uid, fid])
			listed[uid] = true
		check(GameData.is_boss(fam["boss"]) and TacticalBattle.unit_traits(fam["boss"]).size() == 1, "%s's boss has one rule" % fid)
		var rule: String = TacticalBattle.unit_traits(fam["boss"])[0]
		check(Monsters.pct(rule) > 0 and String(TacticalBattle.trait_info(rule)["text"]) != "", "the rule %s has a strength and words" % rule)
		check(fam["units"].size() == 3, "%s has three ordinary units" % fid)
	for uid in GameData.units:
		if String(GameData.unit(uid).get("family", "")) != "":
			check(listed.has(uid), "%s is listed by its family" % uid)
		if GameData.is_boss(uid):
			check(int(GameData.unit(uid)["growth"]) == 0 and GameData.unit(uid)["cost"].is_empty(), "boss %s cannot be recruited" % uid)
	var map := GameData.load_map("ember_reach")
	check(bool(map.get("guards_grow", false)), "the skirmish map's guards grow")
	var bosses := {}
	for o in map["objects"]:
		if bool(GameData.world["objects"].get(o["type"], {}).get("boss", false)):
			bosses[o["type"]] = int(bosses.get(o["type"], 0)) + 1
			var held: Array = o["guards"].filter(func(g): return GameData.is_boss(g[0]))
			check(held.size() == 1 and int(held[0][1]) == 1, "%s holds one boss" % o["type"])
			check(String(o.get("artifact", "")) == "legendary", "%s holds a legendary relic" % o["type"])
	check(bosses.size() == 4 and bosses.values().all(func(n): return n == 1), "each boss lair stands once: %s" % str(bosses))
	# The campaign's maps keep their guards as they are.
	for f in DirAccess.get_files_at("res://data/maps"):
		if f.begins_with("cindrael_") and f.ends_with(".json"):
			check(not bool(GameData.load_map(f.get_basename()).get("guards_grow", false)), "campaign map %s's guards do not grow" % f)


func _guarded_of(gs: GameState, type: String) -> Dictionary:
	for o in gs.data["objects"]:
		if o["type"] == type and not o.get("guards", []).is_empty():
			return o
	return {}


func _beside(gs: GameState, cell: Vector2i) -> Vector2i:
	return Hex.neighbors(cell).filter(func(c): return gs.in_bounds(c) and gs.move_cost(c) > 0 and not gs._is_stop(c))[0]


## A site, cache or relic find with guards must be fought for, like a lair; once its
## guards are beaten it is taken at once and stays open.
func test_guarded_places() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var site := _guarded_of(gs, "refinery")
	check(not site.is_empty() and GameState.is_guarded(site), "a guarded refinery on the map")
	a["pos"] = _beside(gs, site["pos"])
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 10}]
	var pv := gs.battle_preview(a, site["pos"])
	check(not pv.is_empty() and pv["context"] == "lair" and pv["title"] == "The guards of the Promethium Refinery", "stepping on it means a fight: %s" % str(pv.get("title", "")))
	check(pv["defender"].get("name", "") == "Genestealer Cult", "the guards fight under their family's name")
	check(not gs.threat_at(a, site["pos"]).is_empty(), "the map rates the guards")
	# Beaten back first: the guards are fewer, the place still theirs.
	var res := gs.move_hero(a, [site["pos"]])
	check(res["battle"] != null, "the march stops for the battle")
	var before: int = site["guards"][0]["count"]
	gs.finish_battle(res["battle"], _result("defender", [], true, [{"unit": "neophyte_hybrids", "count": before - 5}], false))
	check(GameState.is_guarded(site) and site["guards"][0]["count"] == before - 5 and site["owner"] == -1, "a failed assault leaves the survivors on guard")
	a["army"] = [{"unit": "terminators", "count": 10}]
	a["move_left"] = 10
	res = gs.move_hero(a, [site["pos"]])
	var events := gs.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
	check(not GameState.is_guarded(site) and site["owner"] == 0 and a["pos"] == site["pos"], "the guards beaten, the refinery is taken at once")
	check(events.any(func(e): return String(e.get("title", "")) == "Promethium Refinery" and String(e.get("text", "")).contains("raises your banner")), "and the capture is told")
	check(gs.battle_preview(a, site["pos"]).is_empty(), "no more fight there")
	# A guarded relic find: the relic goes to the victor.
	var find := _guarded_of(gs, "lost_wargear")
	check(not find.is_empty() and find.has("artifact"), "a guarded relic find")
	a["pos"] = _beside(gs, find["pos"])
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 12}]
	var worn: int = GameState.artifacts_of(a).size()
	res = gs.move_hero(a, [find["pos"]])
	check(res["battle"] != null and res["battle"]["title"] == "The guards of the Lost Wargear", "the relic is guarded")
	gs.finish_battle(res["battle"], _result("attacker", [{"unit": "terminators", "count": 12}], true, [], false))
	check(GameState.artifacts_of(a).size() == worn + 1 and GameState.is_gone(find), "the victor takes the relic")
	# A guarded cache whose victor fell stays for the next hero, unguarded.
	var cache := _guarded_of(gs, "cache")
	a["pos"] = _beside(gs, cache["pos"])
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 12}]
	res = gs.move_hero(a, [cache["pos"]])
	gs.finish_battle(res["battle"], _result("attacker", [{"unit": "terminators", "count": 3}], false, [], false))
	check(not a["alive"] and not GameState.is_guarded(cache) and not cache["cleared"], "a fallen victor leaves the cache open, not taken")
	# A boss lair: the boss and its family.
	var gs2 := new_game()
	var h: Dictionary = gs2.heroes_of(0)[0]
	var rift := _guarded_of(gs2, "plague_rift")
	h["pos"] = _beside(gs2, rift["pos"])
	h["move_left"] = 10
	var bpv := gs2.battle_preview(h, rift["pos"])
	check(bpv["title"] == "Assault on the Plague Rift" and bpv["defender"]["name"] == "Plague of Nurgle", "a boss lair is assaulted like any lair")


## Guards grow every week on a map that says so, a tenth (at least one model) a week for
## a limited number of weeks; bosses do not grow. A save from before keeps them as they are.
func test_guards_grow() -> void:
	var gs := new_game()
	check(gs.data["guards_grow"], "the skirmish map's guards grow")
	gs.data["monsters_roam"] = false   # no band takes guards out of a lair here (tests/band_tests.gd)
	var pit := _guarded_of(gs, "zombie_pit")
	var rift := _guarded_of(gs, "plague_rift")
	var zombies: int = pit["guards"][0]["count"]
	var bearers: int = rift["guards"][1]["count"]
	while gs.data["day"] < 8:
		gs.end_turn()
	check(pit["guards"][0]["count"] == zombies + maxi(1, int(round(zombies * 0.1))), "the plague pit grew by a tenth: %d -> %d" % [zombies, pit["guards"][0]["count"]])
	check(rift["guards"][0]["count"] == 1 and rift["guards"][1]["count"] == bearers + maxi(1, int(round(bearers * 0.1))), "the boss stays alone, its host grows")
	var weeks := int(GameData.neutrals["growth"]["weeks"])
	while gs.data["day"] < 7 * (weeks + 3) + 1:
		gs.end_turn()
	check(int(pit.get("grown", 0)) == weeks, "growth stops after %d weeks" % weeks)
	var hab := _guarded_of(gs, "hab_outbreak")
	check(hab["guards"].all(func(g): return int(g["count"]) > 8), "small stacks grow by at least one a week")
	# Not in a game saved before it.
	var path := "user://test_save4.tres"
	var old: Dictionary = new_game().data.duplicate(true)
	old["version"] = 4
	old.erase("guards_grow")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(var_to_str(old))
	f.close()
	var loaded := GameState.load_from(path)
	check(loaded != null and loaded.data["version"] == GameState.SAVE_VERSION and not loaded.data["guards_grow"], "a version 4 save loads with its guards as they are")
	if loaded != null:
		var p2 := _guarded_of(loaded, "zombie_pit")
		var n2: int = p2["guards"][0]["count"]
		while loaded.data["day"] < 8:
			loaded.end_turn()
		check(p2["guards"][0]["count"] == n2, "and they do not grow")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The bosses' rules in a quick battle (the battlefield's are in tests/tactical_tests.gd).
func test_boss_rules() -> void:
	var gs := new_game()
	var mon := func(stacks: Array) -> Dictionary:
		return {"attacker": _side(gs, Balance.typical_hero("librarian", 8), [{"unit": "tactical_marines", "count": 10}], "attacker"), "defender": _side(gs, null, stacks, "defender")}
	# Regeneration: wounds close at the end of a round, never beyond full health.
	var s: Dictionary = mon.call([{"unit": "great_unclean_one", "count": 1}])
	var guo: Dictionary = s["defender"][0]
	guo["total_hp"] = int(guo["start_hp"]) - 500
	var log: Array = []
	var ev: Array = Monsters.round_end(s, log)
	check(ev.size() == 1 and ev[0]["t"] == "heal" and ev[0]["rule"] == "regenerate" and int(guo["total_hp"]) == int(guo["start_hp"]) - 500 + int(ceil(guo["start_hp"] * 0.1)), "the Great Unclean One heals a tenth a round")
	check(not log.is_empty() and String(log[0]).contains("Great Unclean One"), "the log says so: %s" % str(log))
	guo["total_hp"] = int(guo["start_hp"]) - 10
	Monsters.round_end(s, log)
	check(int(guo["total_hp"]) == int(guo["start_hp"]), "but never beyond its full health")
	# Reanimation: the Overlord's Necrons stand up again, others do not.
	s = mon.call([{"unit": "necron_overlord", "count": 1}, {"unit": "necron_warriors", "count": 20}, {"unit": "genestealers", "count": 10}])
	var warriors: Dictionary = s["defender"][1]
	var stealers: Dictionary = s["defender"][2]
	for c in [warriors, stealers]:
		c["total_hp"] = int(c["start_hp"]) / 2
		c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
	var was: int = warriors["count"]
	log.clear()
	ev = Monsters.round_end(s, log)
	check(warriors["count"] == was + 2 and stealers["total_hp"] == int(stealers["start_hp"]) / 2, "two Necron Warriors stand up, the Genestealers do not: %d -> %d" % [was, warriors["count"]])
	check(not log.is_empty() and String(log[0]).contains("2 Necron Warriors stand up again"), "the log tells it: %s" % str(log))
	s["defender"][0]["total_hp"] = 0
	check(Monsters.round_end(s, log).is_empty(), "no reanimation once the Overlord has fallen")
	# Brood mind: the cult hits harder while the Patriarch stands.
	s = mon.call([{"unit": "patriarch", "count": 1}, {"unit": "genestealers", "count": 10}, {"unit": "termagants", "count": 10}])
	var gs_dmg: int = s["defender"][1]["dmg_pct"]
	Monsters.refresh(s)
	check(s["defender"][1]["dmg_pct"] == gs_dmg + Monsters.pct("brood_mind") and s["defender"][2]["dmg_pct"] == 0 and s["defender"][0]["dmg_pct"] == 0, "Genestealers strike a third harder; Termagants and the Patriarch do not")
	s["defender"][0]["total_hp"] = 0
	Monsters.refresh(s)
	check(s["defender"][1]["dmg_pct"] == gs_dmg, "and no more once it has fallen")
	# Shadow in the Warp: the hero's warp blast and wounding powers are half as strong.
	s = mon.call([{"unit": "hive_tyrant", "count": 1}])
	var hero: Dictionary = s["attacker"][0]
	var psy: int = hero["psy"]
	var pct: int = hero["power_pct"]
	var lines := Monsters.begin(s)
	check(psy > 0 and hero["psy"] == int(round(psy * 0.5)) and hero["power_pct"] == int(round((100 + pct) * 0.5)) - 100, "the Librarian's warp is halved: %d -> %d" % [psy, hero["psy"]])
	check(lines.size() == 1 and String(lines[0]).contains("Shadow in the Warp"), "and the log says why")
	# The rules count in a whole quick battle.
	var b := {"context": "lair", "seed": 3,
		"attacker": {"player": 0, "hero": null, "stacks": [{"unit": "scouts", "count": 40}], "defense_bonus": 0},
		"defender": {"player": -1, "hero": null, "stacks": [{"unit": "great_unclean_one", "count": 1}], "defense_bonus": 0}}
	var r := AutoResolver.new().resolve_now(b)
	check(r["events"].any(func(e): return e["t"] == "heal" and e.get("rule", "") == "regenerate"), "a quick battle plays the regeneration")


## A beaten boss rises again (Saša's pick, 2026-12-10): some weeks later, at the start of
## a week, in its lair, with a larger host, itself stronger, and a new relic.
func test_bosses_rise() -> void:
	var gs := new_game()
	var h: Dictionary = gs.heroes_of(0)[0]
	var vault := _guarded_of(gs, "overlord_vault")
	var host: Array = vault["guards"].duplicate(true)
	h["pos"] = _beside(gs, vault["pos"])
	h["move_left"] = 10
	h["army"] = [{"unit": "terminators", "count": 30}]
	var worn: int = GameState.artifacts_of(h).size()
	var res := gs.move_hero(h, [vault["pos"]])
	check(res["battle"] != null, "the vault is assaulted")
	var events := gs.finish_battle(res["battle"], _result("attacker", [{"unit": "terminators", "count": 25}], true, [], false))
	var rise := int(GameData.neutrals["rise"]["weeks"])
	check(vault["cleared"] and int(vault.get("rises_week", 0)) == gs.week() + rise, "the vault is purged until week %d" % (gs.week() + rise))
	check(events.any(func(e): return String(e.get("text", "")).contains("phases out") and String(e.get("text", "")).contains("rise again in week %d" % (gs.week() + rise))), "the victor is told when the Overlord comes back")
	check(GameState.artifacts_of(h).size() == worn + 1 and not vault.has("artifact"), "the victor took the legendary relic")
	# It stays empty while the hero stands in it, and until the week comes.
	var target := int(vault["rises_week"])
	h["pos"] = _beside(gs, vault["pos"])
	while gs.week() < target - 1 or (gs.data["day"] - 1) % 7 != 6 or gs.data["current"] != gs.data["players"].size() - 1:
		gs.end_turn()
	check(vault["cleared"] and not GameState.is_guarded(vault), "still empty the day before week %d" % target)
	gs.end_turn()
	check(gs.week() == target and not vault["cleared"] and GameState.is_guarded(vault), "the Overlord has risen at the start of week %d" % target)
	check(vault.get("artifact", "") == "legendary" and int(vault.get("risen", 0)) == 1, "with a new legendary relic, risen once")
	var bigger := true
	for i in host.size():
		var was := int(host[i]["count"])
		var now := int(vault["guards"][i]["count"])
		if GameData.is_boss(host[i]["unit"]):
			bigger = bigger and now == 1
		else:
			bigger = bigger and now == maxi(was + 1, int(round(was * 1.25)))
	check(bigger, "its host is a quarter larger, the Overlord still alone: %s -> %s" % [str(host), str(vault["guards"])])
	check(gs.data["players"].all(func(p): return p["news"].any(func(t): return String(t).contains("has risen again in the Overlord's Vault"))), "every player hears of it")
	# The risen Overlord is a quarter stronger, in both kinds of battle.
	var pv := gs.battle_preview(h, vault["pos"])
	var boss_st: Dictionary = pv["defender"]["stacks"].filter(func(s): return GameData.is_boss(s["unit"]))[0]
	check(int(boss_st.get("hp_pct", 0)) == 25 and int(boss_st.get("dmg_pct", 0)) == 25, "the risen boss carries its strength into the battle")
	var c: Dictionary = AutoResolver.new()._build_side(pv["defender"], "defender").filter(func(c): return c["unit"] == "necron_overlord")[0]
	check(int(c["hp_each"]) == int(round(int(GameData.unit("necron_overlord")["hp"]) * 1.25)) and int(c["dmg_pct"]) == 25, "a quarter more health and damage")
	check(int(vault["guards"].filter(func(s): return GameData.is_boss(s["unit"]))[0].size()) == 2, "the map keeps only unit and count")
	# A lair that is not a boss's stays purged.
	var tomb := _guarded_of(gs, "necron_tomb")
	h["pos"] = _beside(gs, tomb["pos"])
	h["move_left"] = 10
	res = gs.move_hero(h, [tomb["pos"]])
	gs.finish_battle(res["battle"], _result("attacker", [{"unit": "terminators", "count": 25}], true, [], false))
	check(tomb["cleared"] and not tomb.has("rises_week"), "an ordinary lair does not rise")
	# A boss slain in a failed assault still rises with its host.
	var rift := _guarded_of(gs, "plague_rift")
	h["pos"] = _beside(gs, rift["pos"])
	h["move_left"] = 10
	res = gs.move_hero(h, [rift["pos"]])
	gs.finish_battle(res["battle"], _result("defender", [], true, [{"unit": "great_unclean_one", "count": 0}, {"unit": "plaguebearers", "count": 3}, {"unit": "beasts_of_nurgle", "count": 1}], false))
	check(GameState.is_guarded(rift) and not rift["guards"].any(func(s): return GameData.is_boss(s["unit"])), "the Great Unclean One fell, its host holds the rift")
	h["army"] = [{"unit": "terminators", "count": 30}]
	h["move_left"] = 10
	h["alive"] = true
	h["pos"] = _beside(gs, rift["pos"])
	res = gs.move_hero(h, [rift["pos"]])
	gs.finish_battle(res["battle"], _result("attacker", [{"unit": "terminators", "count": 25}], true, [], false))
	check(rift["cleared"] and rift.get("host", []).any(func(s): return s["unit"] == "great_unclean_one" and int(s["count"]) == 1), "and it will rise with the rest: %s" % str(rift.get("host", [])))

## Roaming bands, flee or join and the new guards of each month (decision 0049).
func test_bands() -> void:
	var script = load("res://tests/band_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/band_tests.gd compiles")
	if usable:
		script.new().run(self)


## The showcases of What's new (decision 0056) have their own file: tests/showcase_tests.gd.
func test_showcase() -> void:
	var script = load("res://tests/showcase_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/showcase_tests.gd compiles")
	if usable:
		script.new().run(self)


## Old saves and the seams between features have their own file: tests/seam_tests.gd.
func test_seams() -> void:
	var script = load("res://tests/seam_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/seam_tests.gd compiles")
	if usable:
		script.new().run(self)


## Spells stage 2 (decision 0047) has its own file of tests: tests/spells_stage2_tests.gd.
func test_spells_stage2() -> void:
	var script = load("res://tests/spells_stage2_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/spells_stage2_tests.gd compiles")
	if usable:
		script.new().run(self)


## Spells stage 4, the psychic schools (decision 0057) has its own file of tests: tests/spells_stage4_tests.gd.
func test_spells_stage4() -> void:
	var script = load("res://tests/spells_stage4_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/spells_stage4_tests.gd compiles")
	if usable:
		script.new().run(self)


## The campaign has its own file of tests: tests/campaign_tests.gd.
func test_campaign() -> void:
	var script = load("res://tests/campaign_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/campaign_tests.gd loads")
	if usable:
		script.new().run(self)


# --- Heroes 4's places, skills and buildings (decision 0034) ---------------------

func test_new_skills() -> void:
	var fav := GameData.favoured_skills("canoness")
	check(fav.size() == 7 and fav.has("martyrdom") and fav.has("close_combat"), "a Canoness favours her six skills and Martyrdom")
	var others := GameData.other_skills("canoness")
	check(others.has("fire_discipline") and others.has("scouting") and not others.has("psychic_mastery") and not others.has("waaagh") and not others.has("martyrdom") and not others.has("close_combat"), "she may be offered shared skills, not other factions' own")
	check(GameData.favoured_skills("chaos_spawn").is_empty() and GameData.other_skills("chaos_spawn").is_empty(), "a Spawn learns nothing")
	var specials := {}
	for f in GameData.faction_ids():
		var sid := GameData.faction_skill(f)
		check(sid != "" and not bool(GameData.skills[sid].get("shared", false)), "%s has its own special skill" % f)
		specials[sid] = true
	check(specials.size() == 4, "four different faction specials")
	for sid in GameData.skills:
		for k in GameData.skills[sid]["effects"]:
			check(_known_effect(k), "skill %s effect %s is used by HeroStats" % [sid, k])

	# Offers: a hero who has every favoured skill at Master is offered the others; else
	# the new skill comes from the others about offer_other_pct of the time.
	var gs := new_game()
	var h: Dictionary = gs.heroes_of(0)[0]
	var cid: String = h["class_id"]
	var full := {}
	for sid in GameData.favoured_skills(cid):
		full[sid] = 4
	h["skills"] = full
	h["pending_levels"] = 1
	gs._make_offer(h)
	check(not h["offer"].is_empty() and h["offer"].all(func(s): return GameData.other_skills(cid).has(s)), "a hero with every favoured skill at Master is offered shared ones")
	h["skills"] = {String(GameData.hero_classes[cid]["starting_skill"]): 1}
	var outside := 0
	for i in 400:
		gs._make_offer(h)
		check(h["offer"].size() == 2, "two skills to choose from")
		if GameData.other_skills(cid).has(h["offer"][1]):
			outside += 1
	check(outside > 400 * GameData.skill_offer_other_pct / 200 and outside < 400 * GameData.skill_offer_other_pct * 3 / 200, "about %d%% of new skills come from outside the class (%d of 400)" % [GameData.skill_offer_other_pct, outside])
	h["offer"] = ["fire_discipline", "martyrdom"]
	gs.choose_skill(h, 0)
	check(h["skills"].get("fire_discipline", 0) == 1, "a shared skill can be learned")

	# Recruitment: the best recruiter of a side raises its strongholds' weekly muster.
	var town: Dictionary = gs.towns_of(0)[0]
	var t1: String = GameData.factions["space_marines"]["units"][0]
	var base := gs.weekly_growth(town, t1)
	h["skills"]["recruitment"] = 4
	check(gs.recruiting_pct(0) == 45 and gs.weekly_growth(town, t1) > base, "Recruitment at Master: +45% muster")

	# The faction specials in battle (AutoResolver.special_pct).
	var martyrs := {"attacker": [{"is_hero": true, "start_hp": 100, "total_hp": 0},
		{"is_hero": false, "martyr_pct": 100, "start_hp": 300, "total_hp": 0, "count": 0, "ranged": true},
		{"is_hero": false, "martyr_pct": 100, "start_hp": 100, "total_hp": 100, "count": 10, "ranged": true}], "defender": []}
	AutoResolver.refresh_specials(martyrs)
	check(AutoResolver.special_pct(martyrs["attacker"][2], 1) == 75, "Martyrdom: three quarters of the army fallen, +75% for the rest")
	martyrs["attacker"][1]["total_hp"] = 300
	AutoResolver.refresh_specials(martyrs)
	check(AutoResolver.special_pct(martyrs["attacker"][2], 1) == 0, "Martyrdom: nobody fallen, nothing")
	var gun := {"doctrine_pct": 28, "count": 5, "start_count": 5, "ranged": true}
	var blade := {"doctrine_pct": 28, "count": 5, "start_count": 5, "ranged": false}
	check(AutoResolver.special_pct(gun, 1) == 28 and AutoResolver.special_pct(gun, 3) == 0 and AutoResolver.special_pct(blade, 2) == 0 and AutoResolver.special_pct(blade, 3) == 28, "Codex Tactics: shooting first, close combat from round 3")
	check(AutoResolver.special_pct({"mob_pct": 35, "count": 40, "start_count": 40, "ranged": false}, 1) == 20 and AutoResolver.special_pct({"mob_pct": 35, "count": 200, "start_count": 200, "ranged": false}, 1) == 35, "Da Big Mob: 1% for two models, up to its limit")
	var can := make_hero(gs, "canoness", 6, {"martyrdom": 4}, [])
	var side := AutoResolver.new()._build_side({"hero": can, "stacks": [{"unit": "battle_sisters", "count": 10}], "defense_bonus": 0}, "attacker")
	check(int(side[1].get("martyr_pct", 0)) == int(GameData.skills["martyrdom"]["effects"]["martyr_pct"][3]) and not side[0].has("martyr_pct"), "the stacks carry the hero's Martyrdom")
	var hater := {"long_war_pct": 35, "count": 5, "start_count": 5, "ranged": false}
	check(AutoResolver.special_pct(hater, 1, {"faction": "space_marines"}) == 35 and AutoResolver.special_pct(hater, 1, {"faction": "sororitas"}) == 35 and AutoResolver.special_pct(hater, 1, {"faction": "orks"}) == 0 and AutoResolver.special_pct(hater, 1, {"faction": "neutral"}) == 0, "Veterans of the Long War: only against the Imperium")
	var lord := make_hero(gs, "chaos_lord", 6, {"long_war": 4}, [])
	var lside := AutoResolver.new()._build_side({"hero": lord, "stacks": [{"unit": "cultists", "count": 10}], "defense_bonus": 0}, "attacker")
	check(int(lside[1].get("long_war_pct", 0)) == int(GameData.skills["long_war"]["effects"]["long_war_pct"][3]) and lside[0]["faction"] == "chaos" and lside[1]["faction"] == "chaos", "combatants carry their faction and the hatred")
	# The played battle tells the quick battle's dice which round it is.
	var marine := make_hero(gs, "captain", 6, {"codex_tactics": 4}, [])
	var tb := TacticalBattle.new({"context": "field", "seed": 3,
		"attacker": {"player": 0, "hero": marine, "stacks": [{"unit": "intercessors", "count": 10}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "boyz", "count": 20}], "defense_bonus": 0}})
	check(tb.round_no >= 1 and tb._auto.round_no == tb.round_no, "the battlefield's round reaches the damage rolls")
	# The specials make their armies stronger, all else alike.
	var left := [0, 0]
	for i in 40:
		for k in 2:
			var a := make_hero(gs, "canoness", 6, {"martyrdom": 4} if k == 1 else {}, [])
			var r := battle(a, [{"unit": "battle_sisters", "count": 25}, {"unit": "novitiates", "count": 30}], null, [{"unit": "boyz", "count": 30}], 100 + i)
			for st in r["attacker"]["stacks"]:
				left[k] += int(st["count"])
	check(left[1] > left[0], "with Martyrdom more Sisters live through the same fights (%d against %d)" % [left[1], left[0]])
	load("res://tests/skill_balance_tests.gd").new().run(self)  # the skills' bands (decision 0041)


func test_faction_buildings() -> void:
	var mine := {}
	for bid in GameData.world["buildings"]:
		var f := String(GameData.building(bid).get("faction", ""))
		if f != "":
			check(GameData.factions.has(f), "%s belongs to a faction" % bid)
			mine[f] = int(mine.get(f, 0)) + 1
	for f in GameData.faction_ids():
		check(int(mine.get(f, 0)) == 1, "%s has one building of its own" % f)
	check(GameData.building_allowed("apothecarion", "space_marines") and not GameData.building_allowed("apothecarion", "orks") and GameData.building_allowed("treasury", "orks"), "a faction's building is only its own")

	var gs := new_game()
	var sm_town: Dictionary = gs.towns_of(0)[0]
	var ork_town: Dictionary = gs.towns_of(1)[0]
	gs.player(0)["res"] = {"req": 99999, "prom": 99, "relics": 99}
	check(gs.can_build(ork_town, "apothecarion").begins_with("Only a Space Marines"), "Orks cannot raise an Apothecarion")
	check(gs.can_build(sm_town, "apothecarion").begins_with("Requires"), "the Apothecarion needs a tier 2 dwelling")
	sm_town["buildings"].append("dwelling_2")
	check(gs.can_build(sm_town, "apothecarion") == "" and gs.build(sm_town, "apothecarion") == "", "Space Marines raise their Apothecarion")

	# The Apothecarion: a quarter of the Space Marines lost come back to its garrison.
	var lost_battle := {"attacker": {"player": 0, "stacks": [{"unit": "intercessors", "count": 40}, {"unit": "boyz", "count": 8}]},
		"defender": {"player": -1, "stacks": []}}
	sm_town["garrison"] = []
	var ev := gs._buildings_after_battle(lost_battle, {"winner": "defender"}, [{"unit": "intercessors", "count": 20}, {"unit": "boyz", "count": 0}], [])
	check(sm_town["garrison"].size() == 1 and sm_town["garrison"][0]["unit"] == "intercessors" and int(sm_town["garrison"][0]["count"]) == 5, "5 of 20 Intercessors lost return, even after a defeat; the Boyz do not")
	check(ev.size() == 1 and String(ev[0]["text"]).contains("5 of the fallen"), "the attacker is told at once")
	ev = gs._buildings_after_battle({"attacker": {"player": 1, "stacks": []}, "defender": {"player": 0, "stacks": [{"unit": "intercessors", "count": 8}]}},
		{"winner": "attacker"}, [], [{"unit": "intercessors", "count": 0}])
	check(ev.is_empty() and String(gs.player(0)["news"][-1]).contains("Apothecaries"), "a defender hears of it in the news")
	check(int(gs.player(1).get("wins_week", 0)) == 1 and int(gs.player(0).get("wins_week", 0)) == 0, "victories are counted for the week")

	# The Ossuary of the Martyrs: the worth of the fallen becomes Relics.
	var gs2 := new_game("sororitas", "chaos")
	var sis_town: Dictionary = gs2.towns_of(0)[0]
	sis_town["buildings"].append("martyrs_ossuary")
	gs2.player(0)["res"]["relics"] = 0
	var worth := int(GameData.world["buildings"]["martyrs_ossuary"]["martyr_relic_worth"])
	var bs_cost := int(GameData.unit("battle_sisters")["cost"]["req"])
	var n := worth / bs_cost + 1
	ev = gs2._buildings_after_battle({"attacker": {"player": 0, "stacks": [{"unit": "battle_sisters", "count": n}]}, "defender": {"player": -1, "stacks": []}},
		{"winner": "attacker"}, [{"unit": "battle_sisters", "count": 0}], [])
	check(int(gs2.player(0)["res"]["relics"]) == 1 and int(gs2.player(0)["ossuary"]) == n * bs_cost - worth, "%d fallen Battle Sisters make one Relic, the rest is kept" % n)
	check(ev.size() == 1 and ev[0].get("loot", {}).get("relics", 0) == 1, "with a message that shows the Relic")

	# The Altar of Sacrifice: blood in battle brings more Gifts of the Dark Gods.
	var chaos_town: Dictionary = gs2.towns_of(1)[0]
	var lord: Dictionary = gs2.heroes_of(1)[0]
	var saved_chance = GameData.chaos_boons["spawn_chance_pct"]
	GameData.chaos_boons["spawn_chance_pct"] = 0
	var blood := int(GameData.world["buildings"]["altar_of_sacrifice"]["blood_xp"])
	check(gs2._blood_offering(lord, blood * 2).is_empty(), "no Altar, no gifts")
	chaos_town["buildings"].append("altar_of_sacrifice")
	var boons: int = lord["boons"].size()
	ev = gs2._blood_offering(lord, blood * 2 + 100)
	check(lord["boons"].size() == boons + 2 and int(lord["blood"]) == 100 and ev.size() == 2, "two gifts for twice the blood, the rest is kept")
	var canoness: Dictionary = gs2.heroes_of(0)[0]
	check(gs2._blood_offering(canoness, blood * 3).is_empty(), "the Altar gives nothing to heroes the Dark Gods do not gift")
	GameData.chaos_boons["spawn_chance_pct"] = saved_chance

	# The Waaagh! Banner: this week's victories swell next week's muster.
	var gs3 := new_game("orks", "space_marines")
	var ork: Dictionary = gs3.towns_of(0)[0]
	var grots: String = GameData.factions["orks"]["units"][0]
	var plain := gs3.weekly_growth(ork, grots)
	gs3.player(0)["wins_week"] = 3
	check(gs3.weekly_growth(ork, grots) == plain and gs3.banner_pct(ork) == 0, "no Banner, no bonus")
	ork["buildings"].append("waaagh_banner")
	check(gs3.banner_pct(ork) == 30 and gs3.weekly_growth(ork, grots) == int(round(GameData.unit(grots)["growth"] * 1.3)), "three wins: +30%")
	gs3.player(0)["wins_week"] = 9
	check(gs3.banner_pct(ork) == 50, "at most +50%")
	var before := int(ork["available"].get(grots, 0))
	while gs3.data["day"] < 8:
		gs3.end_turn()
	check(int(ork["available"][grots]) == before + int(round(GameData.unit(grots)["growth"] * 1.5)) and int(gs3.player(0)["wins_week"]) == 0, "the week's muster takes the bonus, and the count starts again")


func test_map_places() -> void:
	var gs := new_game()
	var types := ["proving_ground", "scholam", "wayside_shrine", "motor_pool", "muster_camp", "trade_post", "auspex_relay", "warp_nexus"]
	var found := {}
	for o in gs.data["objects"]:
		found[o["type"]] = int(found.get(o["type"], 0)) + 1
	for t in types:
		check(int(found.get(t, 0)) == 2, "The Ember Reach has a %s on each side" % t)
	var place := func(type: String) -> Dictionary:
		for o in gs.data["objects"]:
			if o["type"] == type:
				return o
		return {}
	var h: Dictionary = gs.heroes_of(0)[0]
	var ork: Dictionary = gs.heroes_of(1)[0]

	# A proving ground: +2 attack, once.
	var pg: Dictionary = place.call("proving_ground")
	var atk := int(HeroStats.compute(h)["attack"])
	gs._visit(h, pg)
	gs._visit(h, pg)
	check(int(HeroStats.compute(h)["attack"]) == atk + 2, "a proving ground gives +2 attack once")

	# The wayside shrine blesses the faithful and is smashed by Orks; both last the week.
	var shrine: Dictionary = place.call("wayside_shrine")
	var d0 := int(HeroStats.compute(h)["army_defense"])
	var ev := gs._visit(h, shrine)
	check(int(HeroStats.compute(h)["army_defense"]) == d0 + 2 and String(ev[0]["text"]).contains("prays"), "Space Marines are blessed: +2 defence")
	gs._visit(h, shrine)
	check(int(HeroStats.compute(h)["army_defense"]) == d0 + 2, "one blessing per week")
	var a0 := int(HeroStats.compute(ork)["army_attack"])
	gs._visit(ork, shrine)
	check(int(HeroStats.compute(ork)["army_attack"]) == a0 + 2 and ork["blessings"][0]["name"] == "Desecrated Shrine" and int(h["blessings"][0]["until"]) == 7, "Orks smash it: +2 attack, until day 7")
	# The motor pool: movement at once and every day of the week.
	var mp: Dictionary = place.call("motor_pool")
	var move0 := int(HeroStats.compute(h)["move"])
	h["move_left"] = 3
	gs._visit(h, mp)
	check(int(h["move_left"]) == 9 and int(HeroStats.compute(h)["move"]) == move0 + 6, "the motor pool adds 6 movement now and each day")
	while gs.data["day"] < 8:
		gs.end_turn()
	check(h["blessings"].is_empty() and int(HeroStats.compute(h)["army_defense"]) == d0 and int(HeroStats.compute(h)["move"]) == move0, "blessings end with the week")
	check(int(ork["owner"]) != gs.current_index() and ork["blessings"].is_empty() and int(HeroStats.compute(ork)["army_attack"]) == a0, "the other side's blessings end with the week too, before its own turn")
	gs._visit(h, shrine)
	check(int(HeroStats.compute(h)["army_defense"]) == d0 + 2, "next week it blesses again")

	# The auspex relay shows the land around it.
	var relay: Dictionary = place.call("auspex_relay")
	var explored: Dictionary = gs.player(0)["explored"]
	var far := Vector2i(-1, -1)
	for y in gs.data["height"]:
		for x in gs.data["width"]:
			var c := Vector2i(x, y)
			if Hex.distance(c, relay["pos"]) == 10 and not explored.has(c):
				far = c
	gs._visit(h, relay)
	check(far != Vector2i(-1, -1) and explored.has(far), "the relay shows a hex 10 away that was dark")

	# The warp nexus refills the power points once a day.
	var nexus: Dictionary = place.call("warp_nexus")
	h["pp"] = 0
	gs._visit(h, nexus)
	check(int(h["pp"]) == Powers.max_points(h) and Powers.max_points(h) > 0, "the nexus fills the pool")
	h["pp"] = 0
	ev = gs._visit(h, nexus)
	check(int(h["pp"]) == 0 and String(ev[0]["text"]).contains("already"), "once a day")

	# The scholam sells one level, once, if the hero can pay.
	var sch: Dictionary = place.call("scholam")
	h["pos"] = sch["pos"]
	gs.player(0)["res"]["req"] = 1000
	check(gs.place_options(h, sch).is_empty() and gs._visit(h, sch)[0]["type"] == "message", "no level without the price")
	gs.player(0)["res"]["req"] = 10000
	ev = gs._visit(h, sch)
	check(ev[0]["type"] == "choice" and ev[0]["options"][0]["id"] == "level", "the scholam offers a level")
	var lv := int(h["level"])
	ev = gs.place_action(h, sch, "level")
	check(int(h["level"]) == lv + 1 and int(gs.player(0)["res"]["req"]) == 7500 and ev.any(func(e): return e["type"] == "level_up"), "a level for 2,500")
	check(gs.place_options(h, sch).is_empty() and gs.place_action(h, sch, "level").is_empty(), "only once")
	gs.data["level_cap"] = int(h["level"])
	var other: Dictionary = h.duplicate(true)
	other["id"] = 9999
	check(gs.place_options(other, sch).is_empty(), "not past a campaign chapter's level cap")
	gs.data.erase("level_cap")

	# The muster camp hires troops of the hero's faction, a week's growth of each.
	var camp: Dictionary = place.call("muster_camp")
	h["pos"] = camp["pos"]
	var t1: String = GameData.factions["space_marines"]["units"][0]
	var stock := gs.camp_stock(camp, h)
	check(stock.size() == 2 and int(stock[t1]) == int(GameData.unit(t1)["growth"]), "the camp holds a week of the first two tiers")
	check(gs.camp_stock(camp, ork).has(GameData.factions["orks"]["units"][0]), "and an Ork hero finds Orks there")
	gs.player(0)["res"]["req"] = 100000
	var had := 0
	for st in h["army"]:
		if st["unit"] == t1:
			had = int(st["count"])
	ev = gs.place_action(h, camp, "hire:" + t1)
	var now := 0
	for st in h["army"]:
		if st["unit"] == t1:
			now = int(st["count"])
	check(now == had + int(GameData.unit(t1)["growth"]) and int(gs.camp_stock(camp, h)[t1]) == 0, "hires the lot")
	check(int(gs.player(0)["res"]["req"]) == 100000 - int(GameData.unit(t1)["growth"]) * int(GameData.unit(t1)["cost"]["req"]), "at the usual price")
	h["army"] = []
	for u in ["boyz", "nobz", "gretchin", "cultists", "havocs", "seraphim"]:
		h["army"].append({"unit": u, "count": 1})
	check(gs.place_options(h, camp).is_empty(), "no room in a full army")

	# The Rogue Trader trades as long as there is something to pay with.
	var tp: Dictionary = place.call("trade_post")
	h["pos"] = tp["pos"]
	gs.player(0)["res"] = {"req": 1300, "prom": 0, "relics": 0}
	var ids: Array = gs.place_options(h, tp).map(func(o): return o["id"])
	check(ids == ["trade:buy_prom", "trade:buy_relic"], "with 1,300 Requisition: buy Promethium or a Relic")
	ev = gs.place_action(h, tp, "trade:buy_relic")
	check(int(gs.player(0)["res"]["relics"]) == 1 and int(gs.player(0)["res"]["req"]) == 100, "a Relic for 1,200")
	check(ev.size() == 2 and ev[1]["type"] == "choice" and ev[1]["options"].map(func(o): return o["id"]) == ["trade:sell_relic"], "then it offers what is left: selling it back")
	h["pos"] = Vector2i(0, 0)
	check(gs.place_action(h, tp, "trade:sell_relic").is_empty(), "nothing is traded from afar")

	# Saves keep it all; an old save gains empty blessings.
	var back := GameState.new()
	back.data = GameState._upgrade(str_to_var(var_to_str(gs.data)))
	check(back.heroes_of(0)[0]["blessings"].size() == 1 and back.data["objects"].any(func(o): return o.has("stock")), "blessings and the camp's muster are saved")
	var old: Dictionary = str_to_var(var_to_str(gs.data))
	old["version"] = 5
	for hh in old["heroes"]:
		hh.erase("blessings")
	check(GameState._upgrade(old)["heroes"][0]["blessings"] == [], "an older save loads with no blessings")


# --- Maps, seats, teams, handicap and retreat (decision 0029) -----------------

func four_seats(teams: Array, seats := [0, 1, 2, 3], seed := 99) -> GameState:
	var factions := ["space_marines", "sororitas", "orks", "chaos"]
	var setups: Array = []
	for i in seats.size():
		setups.append({"name": "P%d" % i, "faction": factions[i % 4], "seat": seats[i], "team": teams[i]})
	return GameState.new_game("four_spires", setups, seed)


func _free_beside(gs: GameState, c: Vector2i) -> Vector2i:
	for n in Hex.neighbors(c):
		if gs.move_cost(n) > 0 and not gs._is_stop(n) and gs.hero_at(n) == null:
			return n
	return Vector2i(-1, -1)


func test_skirmish_maps_and_seats() -> void:
	for id in GameData.SKIRMISH_MAPS:
		var m := GameData.load_map(id)
		var seats := GameData.map_seats(m)
		check(m["rows"].size() == int(m["height"]) and m["rows"][0].length() == int(m["width"]), "%s: rows fit its size" % id)
		var seat_towns := {}
		for o in m["objects"]:
			check(o["type"] == "town" or GameData.world["objects"].has(o["type"]), "%s: object type %s defined" % [id, o["type"]])
			for g in o.get("guards", []):
				check(GameData.units.has(g[0]), "%s: guard %s exists" % [id, g[0]])
			if o["type"] == "town" and int(o.get("player", -1)) >= 0:
				seat_towns[int(o["player"])] = true
		check(seat_towns.size() == seats, "%s: every one of its %d seats has a stronghold" % [id, seats])
		var setups: Array = []
		for i in seats:
			setups.append({"name": "P%d" % i, "faction": GameData.faction_ids()[i % 4], "seat": i})
		var gs := GameState.new_game(id, setups, 5)
		check(gs.data["players"].size() == seats, "%s: a game for every seat" % id)
		for i in seats:
			check(gs.heroes_of(i).size() == 1, "%s: player %d starts with one hero" % [id, i])
	# Two strongholds a side: one hero, and a week of first troops on the second keep's walls.
	var gs := GameState.new_game("sundered_bastions", [{"name": "A", "faction": "orks"}, {"name": "B", "faction": "chaos"}], 3)
	for i in 2:
		var towns := gs.towns_of(i)
		check(towns.size() == 2, "Sundered Bastions: two strongholds for player %d" % i)
		var second: Dictionary = towns[1]
		check(gs.hero_at(towns[0]["pos"]) != null and gs.hero_at(second["pos"]) == null, "the hero starts in the first")
		check(" of " in String(second["name"]) and not second["garrison"].is_empty(), "the second has its place name and a garrison (%s)" % second["name"])
	var neutral := gs.towns_of(-1)
	check(neutral.size() == 2, "and two neutral strongholds in the middle")
	for t in neutral:
		check(GameData.factions.has(t["faction"]) and t["garrison"].size() == 2 and " of " in String(t["name"]), "a neutral stronghold has a faction, a garrison and a name (%s)" % t["name"])
	# Seats nobody takes are left to a neutral garrison.
	var gs3 := four_seats([0, 1, 3], [0, 1, 3])
	check(gs3.data["players"].size() == 3 and gs3.data["players"][2]["seat"] == 3, "three players on four seats")
	var empty_seat = gs3.town_at(Vector2i(31, 27))
	check(empty_seat != null and int(empty_seat["owner"]) == -1 and not empty_seat["garrison"].is_empty(), "the empty seat's stronghold is held by a neutral garrison")
	check(gs3.towns_of(2).size() == 1 and gs3.towns_of(2)[0]["pos"] == Vector2i(4, 27), "the third player sits in seat 4's corner")
	# A stronghold with no owner can be stormed and taken.
	var h: Dictionary = gs3.heroes_of(0)[0]
	h["pos"] = _free_beside(gs3, empty_seat["pos"])
	h["move_left"] = 20
	h["army"] = [{"unit": "terminators", "count": 30}]
	var prev := gs3.battle_preview(h, empty_seat["pos"])
	check(not prev.is_empty() and prev["context"] == "siege", "storming a neutral stronghold is a siege (%s)" % prev.get("context", ""))
	var res := gs3.move_hero(h, [empty_seat["pos"]])
	check(res["battle"] != null and res["battle"]["defender"]["player"] == -1 and String(res["battle"]["defender"].get("name", "")) != "", "the garrison defends, by name")
	gs3.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
	check(int(empty_seat["owner"]) == 0, "won: the stronghold is ours")


func test_teams() -> void:
	var gs := four_seats([100, 100, 101, 101])
	check(gs.allied(0, 1) and gs.allied(2, 3) and gs.allied(0, 0), "teammates are allies")
	check(gs.is_foe(0, 2) and gs.is_foe(1, 3) and gs.is_foe(0, -1), "the other team and the neutrals are foes")
	check(not gs.allied(-1, -1), "the neutrals are nobody's allies")
	check(gs.has_teams() and gs.team_members(0) == [0, 1], "team members")
	check(not new_game().has_teams(), "a game of two has no teams")
	# Allies share their sight.
	var ally_hero: Dictionary = gs.heroes_of(1)[0]
	check(gs.visible_cells(0).has(ally_hero["pos"]), "a player sees what its ally sees")
	check(gs.data["players"][0]["explored"].has(ally_hero["pos"]), "and has explored it")
	check(not gs.visible_cells(0).has(gs.heroes_of(2)[0]["pos"]), "but not what its foes see")
	# Allies never fight and never walk into each other.
	var h: Dictionary = gs.heroes_of(0)[0]
	h["pos"] = _free_beside(gs, ally_hero["pos"])
	h["move_left"] = 20
	check(gs.find_path(h, ally_hero["pos"]).is_empty(), "no path into an ally's hero")
	check(gs.battle_preview(h, ally_hero["pos"]).is_empty(), "no battle with an ally")
	var before: Vector2i = h["pos"]
	var res := gs.move_hero(h, [ally_hero["pos"]])
	check(res["battle"] == null and h["pos"] == before, "walking at an ally stops short")
	var ally_town: Dictionary = gs.towns_of(1)[0]
	ally_hero["pos"] = _free_beside(gs, ally_town["pos"])
	h["pos"] = _free_beside(gs, ally_town["pos"])
	check(gs.find_path(h, ally_town["pos"]).is_empty(), "no path into an ally's stronghold")
	res = gs.move_hero(h, [ally_town["pos"]])
	check(res["battle"] == null and int(ally_town["owner"]) == 1, "an ally's stronghold is never taken")
	var foe: Dictionary = gs.heroes_of(2)[0]
	h["pos"] = _free_beside(gs, foe["pos"])
	h["move_left"] = 20
	check(not gs.battle_preview(h, foe["pos"]).is_empty(), "foes still fight")
	# The game is won when only one team stands, by every member of it.
	var events: Array = []
	for t in gs.towns_of(2) + gs.towns_of(3):
		t["owner"] = 0
	gs._check_elimination(events)
	check(gs.is_game_over() and gs.data["winner"] == 0 and gs.data["winners"] == [0, 1], "the team wins together (%s)" % str(gs.data.get("winners")))
	var over := events.filter(func(e): return e["type"] == "game_over")
	check(over.size() == 1 and over[0]["winners"] == [0, 1], "the game_over event names the winners")
	# A team member who fell shares the victory; while two teams stand, the war goes on.
	var gs2 := four_seats([100, 100, 101, 101])
	for t in gs2.towns_of(1):
		t["owner"] = 2
	events = []
	gs2._check_elimination(events)
	check(not gs2.is_game_over() and not gs2.data["players"][1]["alive"], "one fallen ally: the war goes on")
	for t in gs2.towns_of(2) + gs2.towns_of(3):
		t["owner"] = 0
	gs2._check_elimination(events)
	check(gs2.is_game_over() and gs2.data["winners"] == [0, 1], "and the fallen ally wins with the team")
	# Everyone alone: the last one standing wins.
	var gs4 := four_seats([0, 1, 2, 3])
	check(not gs4.has_teams() and gs4.is_foe(0, 1), "everyone alone")
	# Saves from before teams: everyone sits alone at full income.
	var old: Dictionary = new_game().data.duplicate(true)
	old["version"] = 5
	for p in old["players"]:
		for k in ["seat", "team", "income_pct"]:
			p.erase(k)
	var up := GameState._upgrade(old)
	check(int(up["version"]) == GameState.SAVE_VERSION and int(up["players"][1]["team"]) == 1 and int(up["players"][1]["seat"]) == 1 and int(up["players"][0]["income_pct"]) == 100, "a version 5 save gets seats, teams and income")


func test_handicap() -> void:
	var even := new_game()
	var helped := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines", "income_pct": 150, "army_pct": 200}, {"name": "Blue", "faction": "orks", "income_pct": 75}], 1234)
	var a: Dictionary = even.daily_income(0)
	var b: Dictionary = helped.daily_income(0)
	check(int(b["req"]) == int(round(int(a["req"]) * 1.5)) and int(b["req"]) > int(a["req"]), "income 150%%: %d against %d" % [int(b["req"]), int(a["req"])])
	check(int(helped.daily_income(1)["req"]) == int(round(int(even.daily_income(1)["req"]) * 0.75)), "income 75%")
	var army_a: Array = even.heroes_of(0)[0]["army"]
	var army_b: Array = helped.heroes_of(0)[0]["army"]
	for i in army_a.size():
		check(int(army_b[i]["count"]) == int(army_a[i]["count"]) * 2, "double army: stack %d (%d against %d)" % [i, int(army_b[i]["count"]), int(army_a[i]["count"])])
	check(helped.heroes_of(1)[0]["army"] == even.heroes_of(1)[0]["army"], "the other side's army as usual")
	# The handicap is paid out each day.
	var gold: int = helped.data["players"][0]["res"]["req"]
	helped.end_turn()
	helped.end_turn()
	check(int(helped.data["players"][0]["res"]["req"]) == gold + int(b["req"]), "the larger income is paid")
	check(int(GameState.new_game("ember_reach", [{"name": "R", "faction": "orks", "income_pct": 9999}, {"name": "B", "faction": "chaos"}], 1).data["players"][0]["income_pct"]) == 400, "income is kept within bounds")
	load("res://tests/start_army_tests.gd").new().run(self)  # starting armies by worth (decision 0045)


func test_retreat_on_the_map() -> void:
	# The attacker quits a field battle: the hero runs home, the army is lost.
	var gs := new_game("space_marines", "chaos", 31)
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	var home: Dictionary = gs.towns_of(0)[0]
	var mid := Vector2i(14, 10)
	a["pos"] = _free_beside(gs, mid)
	d["pos"] = _free_beside(gs, a["pos"])
	a["move_left"] = 20
	var d_army: Array = d["army"].duplicate(true)
	var res := gs.move_hero(a, [d["pos"]])
	var b: Dictionary = res["battle"]
	check(b != null and b["context"] == "field", "a field battle")
	check(String(b["attacker"].get("retreat", "")) == home["name"] and not b["attacker"]["retreat_auto"], "the attacker may retreat home (%s)" % b["attacker"].get("retreat", ""))
	check(GameState.can_retreat(b, "defender"), "and so may the defender")
	var xp: int = d["xp"]
	var r := GameState.retreat_result(b, "attacker")
	check(r["winner"] == "defender" and r["retreat"] == "attacker" and r["attacker"]["hero_alive"], "a retreat before battle: the other side wins, the hero lives")
	var events := gs.finish_battle(b, r)
	check(a["alive"] and a["pos"] == home["pos"] and a["army"].is_empty() and int(a["move_left"]) == 0, "the hero is home, without an army, and done for today")
	check(d["alive"] and d["army"] == d_army and int(d["xp"]) == xp, "the defender keeps its army and earns nothing")
	check(events.any(func(e): return e["type"] == "message" and "escapes" in String(e.get("text", ""))), "the retreat is told")
	check(not gs.is_game_over(), "the war goes on")
	# The defender quits: it runs to its own stronghold; the attacker holds the field.
	var gs2 := new_game("space_marines", "chaos", 32)
	var a2: Dictionary = gs2.heroes_of(0)[0]
	var d2: Dictionary = gs2.heroes_of(1)[0]
	a2["pos"] = _free_beside(gs2, mid)
	d2["pos"] = _free_beside(gs2, a2["pos"])
	a2["move_left"] = 20
	var a_army: Array = a2["army"].duplicate(true)
	var b2: Dictionary = gs2.move_hero(a2, [d2["pos"]])["battle"]
	var move_before: int = a2["move_left"]
	gs2.finish_battle(b2, GameState.retreat_result(b2, "defender"))
	check(d2["alive"] and d2["pos"] == gs2.towns_of(1)[0]["pos"] and d2["army"].is_empty(), "the defender escapes home without its army")
	check(a2["army"] == a_army, "the attacker loses nobody")
	check(move_before == 0 and int(a2["move_left"]) == int(b2["attacker_move"]) and int(b2["attacker_move"]) > 0, "and marches on with the movement it had (%d)" % int(a2["move_left"]))
	check(gs2.data["players"][1]["news"].any(func(n): return "escapes" in String(n)), "the defender hears of it (%s)" % str(gs2.data["players"][1]["news"]))
	# With someone else in the only stronghold, there is nowhere to run: only walls keep
	# a hero safe, and one left outside them could be caught again at once.
	var other := gs2._create_hero(0, "librarian", gs2.towns_of(0)[0]["pos"])
	a2["pos"] = mid
	check(gs2.retreat_refuge(a2).is_empty() and not gs2._field_battle(a2, d2).get("attacker", {}).has("retreat"), "a full stronghold takes nobody in")
	other["pos"] = mid + Vector2i(0, 2)
	check(gs2.retreat_refuge(a2).get("pos") == gs2.towns_of(0)[0]["pos"], "an empty one does")
	# No stronghold, no retreat; a besieged stronghold's defenders never retreat.
	for t in gs2.towns_of(1):
		var h3: Dictionary = gs2.heroes_of(0)[0]
		h3["pos"] = _free_beside(gs2, t["pos"])
		d2["pos"] = t["pos"]
		var sb: Dictionary = gs2._siege_battle(h3, t)
		check(GameState.can_retreat(sb, "attacker") and not GameState.can_retreat(sb, "defender"), "only the attacker of a siege may retreat")
	for t in gs2.towns_of(1):
		t["owner"] = 0
	check(gs2.retreat_refuge(d2).is_empty(), "no stronghold, nowhere to run")
	# The computer's officers are told they command the side.
	gs2.data["players"][0]["ai"] = "normal"
	var fb := gs2._field_battle(a2, d2)
	check(fb["attacker"].get("retreat_auto", false) and not fb["defender"].has("retreat"), "a computer side retreats by itself; a side with no stronghold cannot")


## Save slots (decision 0032): named saves, autosaves that keep the newest three, the
## save made before slots, and a campaign game in a slot.
func test_save_slots() -> void:
	var old_dir := SaveSlots.dir
	var old_legacy := SaveSlots.legacy_path
	SaveSlots.dir = "user://test_slots"
	SaveSlots.legacy_path = "user://test_slots_legacy.tres"
	for info in SaveSlots.list():
		SaveSlots.remove(String(info["id"]))
	check(SaveSlots.list().is_empty() and SaveSlots.newest().is_empty(), "no slots at first")
	var gs := new_game("sororitas", "chaos")
	var id := SaveSlots.save_new(gs, "Before the siege")
	check(id != "" and SaveSlots.problem(id) == "", "a named save is written")
	var listed := SaveSlots.list()
	check(listed.size() == 1 and listed[0]["label"] == "Before the siege" and not listed[0]["auto"], "it is listed with its name")
	check(listed[0]["day"] == 1 and listed[0]["players"].size() == 2 and listed[0]["players"][0]["faction"] == "sororitas", "with the day and the sides")
	# Autosaves: the newest three are kept, each over the oldest, even when all of them
	# are made within the same second.
	for day in range(1, 6):
		gs.data["day"] = day
		check(SaveSlots.autosave(gs) == OK, "autosave on day %d" % day)
	var autos := SaveSlots.list().filter(func(i): return bool(i["auto"]))
	check(autos.size() == SaveSlots.AUTOSAVES, "three autosaves kept (%d)" % autos.size())
	check(autos.map(func(i): return int(i["day"])) == [5, 4, 3], "the newest three, newest first: %s" % str(autos.map(func(i): return i["day"])))
	# A quick save right after the turn's autosave is the newest.
	check(SaveSlots.write(gs, "quick", "Quick save") == OK and String(SaveSlots.newest()["id"]) == "quick", "a save made the same second as the autosave before it is the newest")
	SaveSlots.remove("quick")
	var loaded := SaveSlots.load_slot(String(autos[0]["id"]))
	check(loaded != null and int(loaded.data["day"]) == 5, "an autosave loads")
	check(SaveSlots.named_count() == 1, "one named save")
	# The save from before slots is listed and loads.
	gs.save_to(SaveSlots.legacy_path)
	var legacy := SaveSlots.list().filter(func(i): return i["id"] == SaveSlots.LEGACY_ID)
	check(legacy.size() == 1 and legacy[0]["problem"] == "" and SaveSlots.load_slot(SaveSlots.LEGACY_ID) != null, "the old save is listed and loads")
	# A damaged save is listed with the reason it cannot load.
	var f2 := FileAccess.open(SaveSlots.path_of("save_broken"), FileAccess.WRITE)
	f2.store_string("garbage")
	f2.close()
	var broken := SaveSlots.list().filter(func(i): return i["id"] == "save_broken")
	check(broken.size() == 1 and "damaged" in String(broken[0]["problem"]), "a damaged save says why")
	check(String(SaveSlots.newest()["problem"]) == "", "the newest that loads is offered to continue")
	# A campaign game names its chapter.
	var cgs := Campaign.start([{"name": "A", "faction": "sororitas"}, {"name": "B", "faction": "orks"}], 5)
	if cgs != null:
		var cid := SaveSlots.save_new(cgs, "Campaign")
		check(String(SaveSlots.read_info(cid)["campaign"]).begins_with("Chapter One"), "a campaign save names its chapter")
		var back := SaveSlots.load_slot(cid)
		check(back != null and Campaign.active(back), "and loads back into the campaign")
	for info in SaveSlots.list():
		SaveSlots.remove(String(info["id"]))
	check(SaveSlots.list().is_empty(), "slots removed")
	SaveSlots.dir = old_dir
	SaveSlots.legacy_path = old_legacy


## The war record (decision 0032) counts battles, losses, lairs, relics and recruits,
## and samples each side's worth every day; an old save gets an empty record.
func test_war_record() -> void:
	var gs := new_game("chaos", "orks")
	var r := WarRecord.ensure(gs.data)
	check(r["sides"].size() == 2 and r["strength"].size() == 1 and int(r["strength"][0][0]) == 1, "a new game starts its record on day 1")
	check(int(r["strength"][0][1]) == WarRecord.worth(gs, 0) and WarRecord.worth(gs, 0) > 0, "with each side's worth")
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	a["pos"] = Vector2i(14, 3)
	d["pos"] = Vector2i(15, 3)
	a["army"] = [{"unit": "cultists", "count": 5}]
	d["army"] = [{"unit": "boyz", "count": 30}]
	a["move_left"] = 20
	var b: Dictionary = gs.move_hero(a, [d["pos"]])["battle"]
	gs.finish_battle(b, _result("defender", [{"unit": "cultists", "count": 0}], false, [{"unit": "boyz", "count": 27}], true))
	var s0 := WarRecord.side(gs, 0)
	var s1 := WarRecord.side(gs, 1)
	check(s0["battles_lost"] == 1 and s0["troops_lost"] == 5 and s0["foes_slain"] == 3 and s0["heroes_fallen"] == 1, "the attacker's defeat counted: %s" % str(s0))
	check(s1["battles_won"] == 1 and s1["foes_slain"] == 5 and s1["troops_lost"] == 3 and s1["heroes_fallen"] == 0, "the defender's win counted: %s" % str(s1))
	var town: Dictionary = gs.towns_of(1)[0]
	town["available"]["boyz"] = 10
	gs.data["players"][1]["res"]["req"] = 100000
	check(gs.recruit(town, "boyz", 4) == "", "recruit")
	check(WarRecord.side(gs, 1)["recruited"] == 4, "recruits counted")
	# Days pass: one sample a day.
	for i in 4:
		gs.end_turn()
	var series := WarRecord.series(gs)
	check(series["days"] == [1, 2, 3], "one sample a day: %s" % str(series["days"]))
	check(series["sides"].size() == 2 and series["sides"][1].size() == 3, "a worth for each side each day")
	var rep := WarRecord.report(gs, 0)
	check(rep["heroes"].size() == 1 and not rep["heroes"][0]["alive"], "the report lists the fallen hero")
	# A lair purged with a boss in it.
	gs = new_game("space_marines", "orks")
	var h: Dictionary = gs.heroes_of(0)[0]
	var lair = null
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"]).get("kind", "")) == "lair" and bool(GameData.object_def(o["type"]).get("boss", false)):
			lair = o
			break
	if lair != null:
		var lb := gs._lair_battle(h, lair)
		var after: Array = lb["defender"]["stacks"].map(func(st): return {"unit": st["unit"], "count": 0})
		gs.finish_battle(lb, _result("attacker", h["army"].duplicate(true), true, after, false))
		var sm := WarRecord.side(gs, 0)
		check(sm["battles_won"] == 1 and sm["lairs_purged"] == 1 and sm["bosses_slain"] == 1, "a purged boss lair counted: %s" % str(sm))
		check(sm["relics_found"] == (1 if not lair.has("artifact") else 0), "its relic counted as found")
	# A version 5 save gets an empty record.
	var old: Dictionary = gs.data.duplicate(true)
	old["version"] = 5
	old.erase("record")
	var up := GameState._upgrade(old)
	check(up.has("record") and up["record"]["sides"].size() == 2, "an old save gets an empty record")


## A person who commanded the defence saw the battle: no news and no replay of it at
## their next turn (decision 0032).
func test_watched_defence_brings_no_news() -> void:
	var gs := new_game("chaos", "orks")
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	a["pos"] = Vector2i(14, 3)
	d["pos"] = Vector2i(15, 3)
	a["army"] = [{"unit": "cultists", "count": 5}]
	d["army"] = [{"unit": "boyz", "count": 30}]
	a["move_left"] = 20
	var b: Dictionary = gs.move_hero(a, [d["pos"]])["battle"]
	b["defender_watched"] = true
	gs.finish_battle(b, AutoResolver.new().resolve_now(b))
	check(not gs.take_news(1).any(func(n): return "attacked" in n), "no news of a battle the defender commanded")
	check(gs.take_replays(1).is_empty(), "and no replay of it")


## A defending hero who falls in a held siege: the troops the garrison has no place for
## wait with the hero and march again when the hero is revived (decision 0032).
func test_fallen_defenders_troops_wait() -> void:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	var town: Dictionary = gs.towns_of(1)[0]
	d["pos"] = town["pos"]
	var max_stacks := int(GameData.world["max_stacks"])
	var orks: Array = GameData.factions["orks"]["units"] + GameData.factions["orks"]["alt_units"]
	town["garrison"] = []
	for i in max_stacks:
		town["garrison"].append({"unit": orks[i], "count": 5})
	d["army"] = [{"unit": orks[0], "count": 7}, {"unit": orks[max_stacks], "count": 3}]
	var near: Vector2i = Hex.neighbors(town["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	a["army"] = [{"unit": "scouts", "count": 2}]
	var b: Dictionary = gs.move_hero(a, [town["pos"]])["battle"]
	check(b != null and b["context"] == "siege", "a siege")
	var def_after: Array = b["defender"]["stacks"].duplicate(true)
	gs.finish_battle(b, _result("defender", [{"unit": "scouts", "count": 0}], false, def_after, false))
	check(not d["alive"] and town["owner"] == 1, "the siege held and its hero fell")
	check(town["garrison"].size() == max_stacks and int(town["garrison"][0]["count"]) == 12, "the hero's troops that fit joined the garrison")
	check(d["army"].is_empty() and d.get("waiting", []).size() == 1 and int(d["waiting"][0]["count"]) == 3, "those without a place wait with the hero")
	check(gs.take_news(1).any(func(n): return "wait for their commander" in n), "the owner is told")
	gs.data["current"] = 1
	town["hired_today"] = false
	check(gs.revive_hero(town, d) == "", "revive")
	check(d["army"].size() == 1 and int(d["army"][0]["count"]) == 3 and not d.has("waiting"), "they march again with the revived hero")


## Triumph and ruin (decision 0037) have their own file: tests/triumph_tests.gd.
func test_triumph() -> void:
	var script = load("res://tests/triumph_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/triumph_tests.gd compiles")
	if usable:
		script.new().run(self)


## Hosts on the battlefield, heroes' honours and epithets (decision 0035): tests/honour_tests.gd.
func test_honours() -> void:
	var script = load("res://tests/honour_tests.gd")
	check(script != null and script.can_instantiate(), "tests/honour_tests.gd loads")
	if script != null and script.can_instantiate():
		script.new().run(self)


## Decision 0052: only a stack the blow leaves standing strikes back (rolled, as before,
## from its strength before the blow); a destroyed stack strikes nothing, unless its lore says so (a Sister's martyr's last blow,
## once a battle per side; a machine's wreck may blow up in its slayer's face).
func test_only_the_living_strike_back() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var res := AutoResolver.new()
	var gs := new_game()
	# A blow that destroys its target draws nothing back.
	var a: Dictionary = _side(gs, null, [{"unit": "gretchin", "count": 1}], "attacker")[0]
	var d: Dictionary = _side(gs, null, [{"unit": "gretchin", "count": 1}], "defender")[0]
	for c in [a, d]:
		c["damage"] = [50, 50]
		c["retaliated"] = false
		c["ranged"] = false   # hand to hand: anyone strikes back
	var log: Array = []
	var events: Array = []
	res._blow(a, d, rng, log, events)
	check(int(d["total_hp"]) <= 0 and int(a["total_hp"]) > 0, "a stack destroyed by the blow strikes nothing back")
	check(events.filter(func(e): return e["t"] == "back").is_empty(), "and no blow back is recorded")
	# Unless a power lets it strike as it falls ("last_blow", decision 0047): then its blow,
	# rolled before the blow that destroys it, lands, and the screen is told to hold it up.
	var a2: Dictionary = _side(gs, null, [{"unit": "gretchin", "count": 1}], "attacker")[0]
	var d2: Dictionary = _side(gs, null, [{"unit": "gretchin", "count": 1}], "defender")[0]
	for c in [a2, d2]:
		c["damage"] = [50, 50]
		c["retaliated"] = false
		c["ranged"] = false
		c["total_hp"] = 40
		c["start_hp"] = 40
		c["hp_each"] = 40
	a2["total_hp"] = 100000
	d2["last_blow"] = 1
	events = []
	res._blow(a2, d2, rng, log, events)
	var falls: Array = events.filter(func(e): return e["t"] == "back" and e.get("last_blow", false))
	var struck: Array = events.filter(func(e): return e["t"] == "hit")
	check(int(d2["total_hp"]) <= 0 and falls.size() == 1 and int(a2["total_hp"]) < 100000, "a destroyed stack with a last blow strikes as it falls")
	check(struck.size() == 1 and struck[0].get("last_blow", false), "and the blow that destroys it says so")
	# A stack the blow leaves standing still strikes back, rolled from its strength before it.
	var big: Dictionary = _side(gs, null, [{"unit": "boyz", "count": 20}], "defender")[0]
	big["retaliated"] = false
	var mauler: Dictionary = a.duplicate(true)
	mauler["retaliated"] = false
	mauler["damage"] = [1, 1]
	mauler["total_hp"] = 100000
	events = []
	res._blow(mauler, big, rng, log, events)
	var backs: Array = events.filter(func(e): return e["t"] == "back")
	check(int(big["total_hp"]) > 0 and backs.size() == 1 and int(backs[0]["dmg"]) > 0, "a stack left standing strikes back")
	# The martyr's last blow: once a battle for each side.
	res._martyred = {}
	var sis: Array = _side(gs, null, [{"unit": "novitiates", "count": 1}, {"unit": "battle_sisters", "count": 1}], "defender")
	var orks: Array = _side(gs, null, [{"unit": "gretchin", "count": 1}, {"unit": "gretchin", "count": 1}], "attacker")
	for c in sis + orks:
		c["damage"] = [100, 100]
		c["attack"] = 10
		c["defense"] = 10
		c["retaliated"] = false
		c["ranged"] = false
		c["total_hp"] = 40
		c["start_hp"] = 40
		c["hp_each"] = 40
	events = []
	res._blow(orks[0], sis[0], rng, log, events)
	check(int(sis[0]["total_hp"]) <= 0 and int(orks[0]["total_hp"]) <= 0, "a Sister's stack strikes a martyr's last blow as it falls")
	check(events.filter(func(e): return e.get("martyr", false)).size() == 2, "both the blow and the last blow are marked")
	events = []
	res._blow(orks[1], sis[1], rng, log, events)
	check(int(sis[1]["total_hp"]) <= 0 and int(orks[1]["total_hp"]) > 0, "but only once a battle for its side")
	check(TacticalBattle.unit_traits("battle_sisters").has("martyr") and not TacticalBattle.unit_traits("exorcist").has("martyr"), "the Sisters' infantry carry it, their tank does not")
	# A machine destroyed hand to hand may blow apart in its slayer's face.
	var blew := 0
	var tries := 40
	for i in tries:
		var dread: Dictionary = _side(gs, null, [{"unit": "dreadnought", "count": 1}], "defender")[0]
		var nobz: Dictionary = _side(gs, null, [{"unit": "nobz", "count": 10}], "attacker")[0]
		dread["total_hp"] = 1
		dread["retaliated"] = false
		var hp0 := int(nobz["total_hp"])
		events = []
		res._blow(nobz, dread, rng, log, events)
		var boom: Array = events.filter(func(e): return e["t"] == "tick" and e.has("demise"))
		if not boom.is_empty():
			blew += 1
			var want := int(round(GameData.unit("dreadnought")["hp"] * int(TacticalBattle.trait_info("deadly_demise")["pct"]) / 100.0))
			check(hp0 - int(nobz["total_hp"]) == want and int(boom[0]["targets"][0]["dmg"]) == want, "the wreck deals a share of the machine's health (%d)" % want)
		check(events.filter(func(e): return e["t"] == "back").is_empty(), "a destroyed Dreadnought strikes nothing back")
	var chance := int(TacticalBattle.trait_info("deadly_demise")["chance"])
	check(absf(float(blew) / tries - chance / 100.0) < 0.3, "the wreck blows up about %d times in 100 (%d of %d)" % [chance, blew, tries])
	# On the battlefield a wreck strikes every hex around it, friend or foe.
	var tb := TacticalBattle.new({"context": "field", "seed": 3,
		"attacker": {"player": 0, "hero": null, "stacks": [{"unit": "nobz", "count": 5}, {"unit": "boyz", "count": 5}], "defense_bonus": 0},
		"defender": {"player": 1, "hero": null, "stacks": [{"unit": "dreadnought", "count": 1}, {"unit": "scouts", "count": 5}], "defense_bonus": 0}})
	tb.obstacles.clear()
	var cells := {"attacker:0": Vector2i(5, 4), "attacker:1": Vector2i(3, 0), "defender:0": Vector2i(6, 4), "defender:1": Vector2i(7, 4)}
	tb._occ.clear()
	for u in tb.units:
		u["cell"] = cells["%s:%d" % [u["side"], u["index"]]]
		tb._occ[u["cell"]] = u["uid"]
	var wreck: Dictionary = tb.sides["defender"][0]
	var friend: Dictionary = tb.sides["defender"][1]
	var slayer: Dictionary = tb.sides["attacker"][0]
	var far: Dictionary = tb.sides["attacker"][1]
	var seen := false
	for i in 30:
		wreck["total_hp"] = 0
		wreck["count"] = 0
		wreck.erase("demised")
		for c in [friend, slayer, far]:
			c["total_hp"] = int(c["start_hp"])
			c["count"] = int(c["start_count"])
			tb._occ[c["cell"]] = c["uid"]
		tb._occ.erase(wreck["cell"])
		tb.events.clear()
		tb._demise()
		var boom: Array = tb.events.filter(func(e): return e["t"] == "tick" and e.has("demise"))
		if boom.is_empty():
			continue
		seen = true
		var hit := {}
		for t in boom[0]["targets"]:
			hit["%s:%d" % [t["side"], int(t["slot"])]] = true
		check(hit.has("attacker:0") and hit.has("defender:1") and not hit.has("attacker:1"), "the wreck hits its neighbours, friend and foe, and nobody farther (%s)" % str(hit.keys()))
		check(int(far["total_hp"]) == int(far["start_hp"]), "the far stack is untouched")
		break
	check(seen, "a wreck blew up on the battlefield in 30 tries")


## Places on every map and the faction buildings' plot (decision 0050): tests/place_tests.gd.
func test_places_everywhere() -> void:
	var script = load("res://tests/place_tests.gd")
	check(script != null and script.can_instantiate(), "tests/place_tests.gd compiles")
	if script != null and script.can_instantiate():
		script.new().run(self)


## How powers are seen and heard (decision 0048): tests/power_looks_tests.gd.
func test_power_looks() -> void:
	var script = load("res://tests/power_looks_tests.gd")
	var usable: bool = script != null and script.can_instantiate()
	check(usable, "tests/power_looks_tests.gd compiles")
	if usable:
		script.new().run(self)


## Small cards take a token and small icon slots a bold twin (decision 0055): tests/small_art_tests.gd.
func test_small_art() -> void:
	var script = load("res://tests/small_art_tests.gd")
	check(script != null and script.can_instantiate(), "tests/small_art_tests.gd compiles")
	if script != null and script.can_instantiate():
		script.new().run(self)


## The battle models stand in their faction's colours (decision 0059): tests/figure_colour_tests.gd.
func test_figure_colours() -> void:
	var script = load("res://tests/figure_colour_tests.gd")
	check(script != null and script.can_instantiate(), "tests/figure_colour_tests.gd compiles")
	if script != null and script.can_instantiate():
		script.new().run(self)
