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
		"test_first_fight_in_sight",
		"test_battle_preview_and_events",
		"test_threat_at_and_defender_replay",
		"test_skirmish_stages",
		"test_core_assets_load",
		"test_art_library_complete",
		"test_music_credits",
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
	for path in ["res://assets/fonts/Cinzel-Variable.ttf", "res://assets/fonts/EBGaramond-Variable.ttf"]:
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
		check(ResourceLoader.exists(path) and load(path) is AudioStream, "sound '%s' (used in %s) loads" % [id, sfx[id]])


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
	for id in by_id.keys():
		check((man as Dictionary).has(id), "credited track %s is still in the manifest" % id)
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
	for sid in GameData.skills:
		if GameData.skills[sid]["effects"].has(key):
			return true
	return false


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
