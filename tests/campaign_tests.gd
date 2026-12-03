extends RefCounted
## Rules tests of the campaign (scripts/core/campaign.gd, data/campaign*.json).
## Run by tests/run_tests.gd as test_campaign.

var t  # the test runner; t.check(cond, what)


const TESTS := [
	"data_is_consistent",
	"texts_resolve_for_every_pairing",
	"conditions",
	"maps_are_fair",
	"start_gives_named_heroes_and_openings",
	"level_cap",
	"hold_objective",
	"hold_objective_needs_a_full_round",
	"sites_camps_and_deaths",
	"the_companion_is_hired_by_name",
	"carry_over_between_chapters",
	"save_and_load",
	"whole_campaign_by_random_play",
]


## Counts script errors so the run fails on them (Godot only prints them).
class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


## Every test returns true from its last line. A script error ends a function early
## without failing anything, so a test that did not return true is a failed test.
func run(runner) -> void:
	t = runner
	Campaign.ensure_loaded()
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	for name in TESTS:
		t.check(call(name) == true, "campaign test %s ran to its end" % name)
	OS.remove_logger(errors)
	t.check(errors.count == 0, "no script errors in the campaign tests (%d)" % errors.count)


func players(f0 := "sororitas", f1 := "orks") -> Array:
	return [{"name": "Red", "faction": f0}, {"name": "Blue", "faction": f1}]


func campaign_hero(gs: GameState, seat: int) -> Dictionary:
	return gs.hero_by_id(int(gs.data["campaign"]["hero_ids"][seat]))


func objects_of(gs: GameState, type: String) -> Array:
	return gs.data["objects"].filter(func(o): return o["type"] == type)


func data_is_consistent() -> bool:
	var d := Campaign.data
	var factions := GameData.faction_ids()
	for fid in factions:
		t.check(d["factions"].has(fid), "campaign has an arc for %s" % fid)
		var f: Dictionary = d["factions"][fid]
		t.check(GameData.factions[fid]["hero_classes"].has(f["hero_class"]), "%s campaign hero class exists" % fid)
		t.check(GameData.hero_classes[f["hero_class"]]["names"].has(f["hero_name"]), "%s campaign hero uses a name the game already has" % fid)
		for other in factions:
			if other != fid:
				t.check(f["foes"].has(other) and f["foes"][other].has("foe") and f["foes"][other].has("foe_leader"), "%s has names for %s" % [fid, other])
	for sid in GameData.subfaction_ids("chaos"):
		t.check(d["factions"]["chaos"]["sub_words"].has(sid), "chaos sub-faction %s has its words" % sid)
	var last_cap := 0
	var seen_ids := {}
	for i in d["chapters"].size():
		var ch: Dictionary = d["chapters"][i]
		t.check(not seen_ids.has(ch["id"]), "chapter id %s is unique" % ch["id"])
		seen_ids[ch["id"]] = true
		var map := GameData.load_map(ch["map"])
		t.check(not map.is_empty(), "map of chapter %s loads" % ch["id"])
		var cap := int(ch.get("level_cap", 0))
		t.check(cap == 0 or cap > last_cap, "level caps rise from chapter to chapter")
		if cap > 0:
			last_cap = cap
		var types := {}
		for o in map.get("objects", []):
			types[o["type"]] = true
			t.check(o["type"] == "town" or GameData.world["objects"].has(o["type"]), "map object %s is defined" % o["type"])
			for g in o.get("guards", []):
				t.check(GameData.units.has(g[0]), "guard unit %s exists" % g[0])
		var ob: Dictionary = ch.get("objective", {})
		if not ob.is_empty():
			t.check(["hold", "defeat"].has(ob["type"]), "objective type of %s is known" % ch["id"])
			for s in ob.get("sites", []):
				t.check(types.has(s) and GameData.object_def(s)["kind"] == "site", "objective site %s is on the map" % s)
			if ob["type"] == "defeat":
				t.check(types.has(ob["lair"]) and GameData.object_def(ob["lair"])["kind"] == "lair", "objective lair %s is on the map" % ob["lair"])
			if ob.has("legend"):
				t.check(d["legends"].has(ob["legend"]), "Legend %s is defined" % ob["legend"])
		var sc: Dictionary = Campaign.texts["chapters"].get(ch["id"], {})
		t.check(not sc.is_empty(), "chapter %s has a script" % ch["id"])
		var blocks: Array = ["opening"] if i == 0 else ["opening_won", "opening_lost"]
		if not ob.is_empty():
			blocks.append_array(["objective_won", "objective_lost"])
		for b in blocks:
			for fid in factions:
				t.check(sc.get(b, {}).has(fid), "%s/%s has a text for %s" % [ch["id"], b, fid])
		for s in sc.get("sites", {}):
			t.check(types.has(s), "site text %s belongs to an object on the map" % s)
		for s in sc.get("first_clear", {}):
			t.check(types.has(s), "first_clear text %s belongs to an object on the map" % s)
	for lid in d["legends"]:
		for k in Campaign.legend_effects(lid, "orks"):
			t.check(["hero_attack", "hero_defense", "hero_hp_pct", "hero_damage_pct", "army_attack", "army_defense", "army_speed", "heal_pct", "psy_resist_pct", "psy_damage", "psy_per_level", "move", "sight", "income_req"].has(k), "Legend %s uses a known effect (%s)" % [lid, k])
	for oid in d["objects"]:
		var def: Dictionary = d["objects"][oid]
		if def.has("join"):
			t.check(factions.has(def["join"]["faction"]), "%s joins a real faction" % oid)
	return true


## Every text, for every pairing of factions and sub-factions, fills all its placeholders.
func texts_resolve_for_every_pairing() -> bool:
	var factions := GameData.faction_ids()
	var checked := 0
	for a in factions:
		for b in factions:
			if a == b:
				continue
			for sa in GameData.subfaction_ids(a):
				var c := {"chapter": 0, "results": [], "players": [
					{"name": "A", "faction": a, "subfaction": sa, "hero_name": "X", "hero_short": "X", "hero": {}, "legends": [], "deaths": 0, "wins": 0, "journal": []},
					{"name": "B", "faction": b, "subfaction": GameData.subfaction_ids(b)[0], "hero_name": "Y", "hero_short": "Y", "hero": {}, "legends": [], "deaths": 0, "wins": 0, "journal": []}]}
				for value in _all_texts(Campaign.texts, a):
					var text := Campaign.resolve(c, 0, value)
					checked += 1
					if text.contains("{") or text.contains("}"):
						t.check(false, "placeholder left in a %s text against %s: %s" % [a, b, text.left(80)])
	t.check(checked > 500, "texts were resolved for every pairing (%d)" % checked)
	return true


## Every text value a faction can be shown: its own entries, and texts shared by all.
func _all_texts(node, faction: String) -> Array:
	var out: Array = []
	if node is String:
		out.append(node)
	elif node is Array:
		if node.all(func(x): return x is String or (x is Dictionary and x.has("text"))):
			out.append(node)
		else:
			for x in node:
				out.append_array(_all_texts(x, faction))
	elif node is Dictionary:
		if node.has("text") and (node.has("by") or node.has("if")):
			out.append(node["text"])
			return out
		var per_faction := false
		for fid in GameData.faction_ids():
			per_faction = per_faction or node.has(fid)
		for k in node:
			if String(k).begins_with("_") or (per_faction and k != faction):
				continue
			out.append_array(_all_texts(node[k], faction))
	return out


func conditions() -> bool:
	var c := {"chapter": 1, "results": [{"winner": 0}], "players": [
		{"name": "A", "faction": "chaos", "subfaction": "khorne", "hero_name": "Vorkan the Unbound", "hero_short": "Vorkan", "hero": {"level": 9, "class_id": "chaos_spawn"}, "legends": ["boots"], "deaths": 3, "wins": 1, "journal": []},
		{"name": "B", "faction": "space_marines", "subfaction": "white_scars", "hero_name": "Cassius Varn", "hero_short": "Varn", "hero": {"level": 4, "class_id": "captain"}, "legends": [], "deaths": 0, "wins": 0, "journal": []}]}
	var yes := [{"enemy": "space_marines"}, {"enemy": ["orks", "space_marines"]}, {"sub": "khorne"}, {"enemy_sub": "white_scars"}, {"absent": "orks"}, {"present": "chaos"},
		{"holds": "boots"}, {"won_last": true}, {"min_level": 9}, {"min_deaths": 3}, {"spawn": true}, {"enemy": "space_marines", "sub": "khorne"}]
	var no := [{"enemy": "orks"}, {"sub": ["nurgle", "tzeentch"]}, {"absent": "chaos"}, {"present": "sororitas"}, {"enemy_holds": "boots"}, {"won_last": false},
		{"min_level": 10}, {"min_deaths": 4}, {"spawn": false}, {"enemy": "space_marines", "sub": "nurgle"}]
	for cond in yes:
		t.check(Campaign.conditions_hold(c, 0, cond), "condition holds: %s" % [cond])
	for cond in no:
		t.check(not Campaign.conditions_hold(c, 0, cond), "condition fails: %s" % [cond])
	t.check(Campaign.conditions_hold(c, 1, {"enemy_holds": "boots", "won_last": false, "spawn": false}), "conditions are read from the other player's side too")
	var text := Campaign.resolve(c, 0, ["{hero} and {companion} of {god} face {foe}; {Foe_leader} is {enemy_hero} of the {enemy_sub}.", {"if": {"enemy": "orks"}, "text": "never"}, {"if": {"sub": "khorne"}, "text": "Blood."}])
	t.check(text == "Vorkan and Ahzrael of Khorne face the loyalists; Their Captain is Varn of the White Scars.\n\nBlood.", "placeholders and conditional paragraphs: %s" % text)
	return true


## The maps shipped for the campaign are mirror images for the two players.
func maps_are_fair() -> bool:
	for ch in Campaign.data["chapters"]:
		var map := GameData.load_map(ch["map"])
		var w := int(map["width"])
		var h := int(map["height"])
		t.check(h % 2 == 0, "%s has an even height" % ch["map"])
		var ok := true
		for r in h:
			for col in w:
				if map["rows"][r][col] != map["rows"][h - 1 - r][w - 1 - col]:
					ok = false
		t.check(ok, "%s terrain is point-symmetric" % ch["map"])
		var at := {}
		for o in map["objects"]:
			at[Vector2i(int(o["pos"][0]), int(o["pos"][1]))] = o
		var named: Array = ch.get("objective", {}).get("sites", [])
		if ch.get("objective", {}).has("lair"):
			named = named + [ch["objective"]["lair"]]
		var towns := 0
		for pos in at:
			var o: Dictionary = at[pos]
			var twin = at.get(Vector2i(w - 1 - pos.x, h - 1 - pos.y))
			if o["type"] == "town":
				towns += 1
				t.check(twin != null and twin["type"] == "town" and twin["player"] != o["player"], "%s strongholds mirror each other" % ch["map"])
			elif not named.has(o["type"]):
				t.check(twin != null and twin["type"] == o["type"] and str(twin.get("guards", [])) == str(o.get("guards", [])) and str(twin.get("loot", {})) == str(o.get("loot", {})),
					"%s: %s at %s has an identical twin" % [ch["map"], o["type"], pos])
		t.check(towns == 2, "%s has two strongholds" % ch["map"])
	return true


func start_gives_named_heroes_and_openings() -> bool:
	t.check(Campaign.setup_problem("orks", "orks") != "" and Campaign.setup_problem("orks", "chaos") == "", "the campaign needs two different factions")
	var gs := Campaign.start(players(), 5)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.active(gs) and not Campaign.active(GameState.new_game("ember_reach", players(), 5)), "only campaign games are campaign games")
	t.check(gs.data["map_id"] == Campaign.data["chapters"][0]["map"], "chapter 1 is played on its own map")
	t.check(campaign_hero(gs, 0)["name"] == "Canoness Aurelia" and campaign_hero(gs, 1)["name"] == "Warboss Grukk Skullsmasha", "campaign heroes carry their story names")
	t.check(campaign_hero(gs, 0)["move_left"] == HeroStats.compute(campaign_hero(gs, 0))["move"], "the first hero can move on day 1")
	for seat in 2:
		var cards := Campaign.take_cards(gs, seat)
		t.check(cards.size() == 1 and cards[0]["title"] == "Chapter One: Landfall", "seat %d gets one opening card" % seat)
		t.check(cards[0]["text"].contains("Aurelia" if seat == 0 else "Nizzit") and cards[0]["by"] != "", "the opening is in the faction's own voice")
		t.check(Campaign.take_cards(gs, seat).is_empty(), "cards are handed out once")
	t.check(c["players"][0]["journal"].size() == 1, "the opening is kept in the journal")
	var card := Campaign.chapter_card(gs)
	t.check(card["heading"] == "Chapter One: Landfall" and card["epigraph"] != "" and card["objective_title"] != "" and card["level_cap"] == 6 and card["first"] == "Red", "the chapter card is complete")
	var renamed := Campaign.start([{"name": "Red", "faction": "space_marines", "hero_name": "Titus Vale"}, {"name": "Blue", "faction": "chaos", "hero_name": "Vorkan the Unbound"}], 5)
	t.check(campaign_hero(renamed, 0)["name"] == "Captain Titus Vale" and Campaign.take_cards(renamed, 0)[0]["text"].contains("Captain Titus Vale"), "a renamed hero is named in the story")
	t.check(renamed.data["campaign"]["players"][1]["hero_short"] == "Vorkan", "the default hero keeps the short story name")
	return true


func level_cap() -> bool:
	var gs := Campaign.start(players(), 6)
	var hero := campaign_hero(gs, 0)
	gs.grant_xp(hero, 999999)
	t.check(hero["level"] == 6 and hero["xp"] == HeroStats.xp_for_level(7) - 1, "the chapter's level cap stops a hero at level 6 (level %d)" % hero["level"])
	t.check(gs.grant_xp(hero, 500).is_empty() and hero["level"] == 6, "no experience is gained at the cap")
	var free := GameState.new_game("ember_reach", players(), 6)
	var h2: Dictionary = free.heroes_of(0)[0]
	free.grant_xp(h2, 999999)
	t.check(h2["level"] > 6, "an ordinary game has no level cap")
	return true


func _own_all_shrines(gs: GameState, seat: int) -> void:
	for type in Campaign.chapter_def(gs.data["campaign"])["objective"]["sites"]:
		for o in objects_of(gs, type):
			o["owner"] = seat


func hold_objective() -> bool:
	var gs := Campaign.start(players(), 7)
	var c: Dictionary = gs.data["campaign"]
	for seat in 2:
		Campaign.take_cards(gs, seat)
	var hero := campaign_hero(gs, 0)
	var base_move: int = HeroStats.compute(hero)["move"]
	t.check(Campaign.objective_status(gs, 0)["progress"] == "You hold 0 of 3.", "progress starts at none")
	var places: Array = Campaign.objective_status(gs, 0)["places"]
	t.check(places.size() == 3 and places[0]["name"] == "Pilgrim's Gate" and places[0]["owner"] == -1, "the objective lists its places and who holds them")
	for seat in 2:
		t.check(places.all(func(p): return gs.player(seat)["explored"].has(p["pos"])), "both players know where the objective's places are")
	t.check(not gs.player(0)["explored"].has(gs.towns_of(1)[0]["pos"]), "the rest of the map is still to be explored")
	_own_all_shrines(gs, 0)
	t.check(Campaign.objective_status(gs, 0)["progress"] == "You hold 3 of 3.", "progress counts the shrines held")
	gs.end_turn()
	t.check(not c["objective"]["done"], "holding all shrines at the end of your own turn is not enough")
	gs.end_turn()
	t.check(c["objective"]["done"] and c["objective"]["by"] == 0, "holding them until your next turn begins completes the objective")
	t.check(c["players"][0]["legends"] == ["boots"], "the Legend goes to the player who completed it")
	t.check(HeroStats.compute(hero)["move"] == base_move + 2 and hero["move_left"] == base_move + 2, "the Ash-walker's Boots add 2 movement at once")
	t.check(HeroStats.compute(campaign_hero(gs, 1))["move"] == base_move, "the other hero gains nothing")
	var won := Campaign.take_cards(gs, 0)
	t.check(won.size() == 1 and won[0]["footer"].begins_with("Legend gained: The Ash-walker's Boots") and won[0]["text"].contains("Kneeling Stone"), "the winner reads their version")
	var lost := Campaign.take_cards(gs, 1)
	t.check(lost.size() == 1 and lost[0]["text"].contains("da road") and lost[0]["text"].contains("Da singin' ladies"), "the other player reads theirs, naming the enemy their own way")
	t.check(Campaign.legends_of(gs, 0).size() == 1 and Campaign.legends_of(gs, 1).is_empty(), "Legends are listed for the HUD")
	t.check(Campaign.legends_of(gs, 0)[0]["name"] == "The Ash-walker's Boots", "the Sororitas name of the Legend")
	gs.end_turn()
	gs.end_turn()
	t.check(c["players"][0]["legends"].size() == 1 and Campaign.take_cards(gs, 0).is_empty(), "the objective is completed only once")
	var result := Campaign.chapter_finished(gs, 1)
	t.check(result["winner"] == 1 and result["legend_by"] == 0 and not result["by_default"], "winning the chapter does not move an earned Legend")
	t.check(c["players"][1]["wins"] == 1 and c["players"][1]["legends"].is_empty(), "the chapter win is counted")
	return true


func hold_objective_needs_a_full_round() -> bool:
	var gs := Campaign.start(players("orks", "chaos"), 8)
	var c: Dictionary = gs.data["campaign"]
	_own_all_shrines(gs, 0)
	gs.end_turn()
	objects_of(gs, "candle_mile")[0]["owner"] = 1   # the other player takes one back
	gs.end_turn()
	t.check(not c["objective"]["done"] and c["objective"]["hold"][0] == 0, "a shrine retaken in between resets the count")
	var result := Campaign.chapter_finished(gs, 0)
	t.check(result["by_default"] and result["legend_by"] == 0 and c["players"][0]["legends"] == ["boots"], "an unclaimed Legend goes to the chapter's winner")
	t.check(Campaign.legend_name("boots", "orks") == "Da Red Boots" and Campaign.legend_name("boots", "chaos") == "The Restitched Boots", "each faction names the Legend its own way")
	return true


## A battle result decided by the test, so these tests do not depend on battle dice:
## the attacker either wins without a scratch, or falls with the whole army.
func _decided(battle: Dictionary, attacker_wins: bool) -> Dictionary:
	var none := func(stacks: Array) -> Array: return stacks.map(func(s): return {"unit": s["unit"], "count": 0})
	var att: Array = battle["attacker"]["stacks"].duplicate(true)
	var def: Array = battle["defender"]["stacks"].duplicate(true)
	return {
		"winner": "attacker" if attacker_wins else "defender", "rounds": 1, "log": [], "events": [],
		"attacker": {"stacks": att if attacker_wins else none.call(att), "hero_alive": attacker_wins, "kills_xp": 0},
		"defender": {"stacks": none.call(def) if attacker_wins else def, "hero_alive": false, "kills_xp": 0},
	}


func _win_lair(gs: GameState, hero: Dictionary, obj: Dictionary) -> Array:
	hero["army"] = [{"unit": "terminators", "count": 60}]
	var battle := gs._lair_battle(hero, obj)
	return gs.finish_battle(battle, _decided(battle, true))


func _story(events: Array) -> Array:
	return events.filter(func(e): return e["type"] == "message" and e.get("story", false))


func sites_camps_and_deaths() -> bool:
	var gs := Campaign.start(players("orks", "sororitas"), 9)
	var c: Dictionary = gs.data["campaign"]
	var grukk := campaign_hero(gs, 0)
	# A named site tells its line to whoever captures it first, once.
	var gate: Dictionary = objects_of(gs, "pilgrims_gate")[0]
	var ev := gs._visit(grukk, gate)
	t.check(_story(ev).size() == 1 and _story(ev)[0]["title"] == "The Pilgrim's Gate" and _story(ev)[0]["text"].contains("HERE THE ROAD BEGINS"), "the first capture of a named site shows its line")
	gate["owner"] = -1
	t.check(_story(gs._visit(grukk, gate)).is_empty(), "the line is shown once")
	# Feral Orks join a Warboss who beats them.
	var camp: Dictionary = objects_of(gs, "feral_camp")[0]
	var before: Array = camp["guards"].duplicate(true)
	ev = _win_lair(gs, grukk, camp)
	var story := _story(ev)
	t.check(story.size() == 1 and story[0]["text"].contains("Joined Warboss Grukk Skullsmasha"), "the join is told in Nizzit's voice with the numbers")
	for st in before:
		var joined: Array = grukk["army"].filter(func(s): return s["unit"] == st["unit"])
		t.check(joined.size() == 1 and joined[0]["count"] == int(st["count"]) / 2, "half of the %s join" % st["unit"])
	# The Turned do not join an Ork.
	ev = _win_lair(gs, grukk, objects_of(gs, "turned_den")[0])
	t.check(_story(ev).is_empty() and not grukk["army"].any(func(s): return s["unit"] == "cultists"), "the Turned join only a Chaos hero")
	# The first Choir band beaten has a line per faction, once per player.
	var bands := objects_of(gs, "choir_band")
	ev = _win_lair(gs, grukk, bands[0])
	t.check(_story(ev).size() == 1 and _story(ev)[0]["text"].contains("ash 'umies"), "the first Choir band has a line")
	t.check(_story(_win_lair(gs, grukk, bands[1])).is_empty(), "the second does not")
	gs.end_turn()
	var aurelia := campaign_hero(gs, 1)
	ev = _win_lair(gs, aurelia, bands[2])
	t.check(_story(ev).size() == 1 and _story(ev)[0]["text"].contains("Hospitaller Amalthea"), "the other player gets their own line")
	t.check(c["players"][0]["journal"].size() == 4 and c["players"][1]["journal"].size() == 2, "the journal keeps what each player has read")
	# Deaths of the campaign hero are counted; other heroes do not count.
	var battle := gs._lair_battle(aurelia, bands[3])
	gs.finish_battle(battle, _decided(battle, false))
	t.check(not aurelia["alive"] and c["players"][1]["deaths"] == 1 and c["players"][0]["deaths"] == 0, "a fallen campaign hero is counted")
	t.check(not bands[3]["cleared"], "the camp she died at still stands")
	return true


func the_companion_is_hired_by_name() -> bool:
	var gs := Campaign.start(players("sororitas", "orks"), 14)
	var town: Dictionary = gs.towns_of(0)[0]
	campaign_hero(gs, 0)["pos"] = Vector2i(0, 0)
	gs.player(0)["res"]["req"] = 20000
	t.check(gs.hire_hero(town, "hospitaller") == "", "a Hospitaller is hired")
	var hired: Dictionary = gs.heroes_of(0)[-1]
	t.check(hired["name"] == "Hospitaller Amalthea", "the first hero of the companion's class is the companion of the story (%s)" % hired["name"])
	hired["pos"] = Vector2i(1, 0)
	town["hired_today"] = false
	gs.hire_hero(town, "hospitaller")
	var second: Dictionary = gs.heroes_of(0)[-1]
	t.check(second["id"] != hired["id"] and second["name"] != "Hospitaller Amalthea", "there is only one of her (%s)" % second["name"])
	var plain := GameState.new_game("ember_reach", players("sororitas", "orks"), 14)
	plain.heroes_of(0)[0]["pos"] = Vector2i(0, 0)
	plain.hire_hero(plain.towns_of(0)[0], "hospitaller")
	t.check(plain.heroes_of(0).size() == 2, "hiring in an ordinary game works as before")
	return true


## Chapter-to-chapter rules. While the data has fewer than three chapters, copies of
## chapter 1 stand in for the missing ones; they are removed again whatever happens.
func carry_over_between_chapters() -> bool:
	var chapters: Array = Campaign.data["chapters"]
	var real := chapters.size()
	while chapters.size() < 3:
		chapters.append(chapters[0].duplicate(true))
	var done = _carry_over()
	chapters.resize(real)
	return done == true


func _carry_over() -> bool:
	var gs := Campaign.start(players("chaos", "space_marines"), 10)
	var c: Dictionary = gs.data["campaign"]
	var vorkan := campaign_hero(gs, 0)
	gs.grant_xp(vorkan, 5000)
	while vorkan["pending_levels"] > 1:
		gs.choose_skill(vorkan, 0)
	vorkan["bonus"]["attack"] = 5
	vorkan["army"] = [{"unit": "defiler", "count": 9}]
	var level: int = vorkan["level"]
	var skills: Dictionary = vorkan["skills"].duplicate(true)
	var boons: Array = vorkan["boons"].duplicate()
	t.check(level >= 5 and vorkan["pending_levels"] == 1 and boons.size() == level - 1, "the hero grew during the chapter")
	var varn := campaign_hero(gs, 1)
	gs._kill_hero(varn)
	t.check(not Campaign.chapter_recorded(c), "a chapter in play is not recorded yet")
	var result := Campaign.chapter_finished(gs, 0)
	t.check(not result["last"] and Campaign.has_next_chapter(c) and Campaign.chapter_recorded(c), "the chapter is recorded and there is a next one")
	var gs2 := Campaign.next_chapter(c, 11)
	var c2: Dictionary = gs2.data["campaign"]
	t.check(c2["chapter"] == 1 and c["chapter"] == 0, "the next chapter works on its own copy of the campaign")
	t.check(c2["seats"] == [1, 0] and gs2.player(0)["faction"] == "space_marines", "the other player moves first in the next chapter")
	var v2 := campaign_hero(gs2, Campaign.seat_of(c2, 0))
	t.check(v2["name"] == "Chaos Lord Vorkan the Unbound" and v2["owner"] == 1, "the campaign hero returns under his own name")
	t.check(v2["level"] == level and v2["xp"] == vorkan["xp"] and v2["skills"] == skills and v2["boons"] == boons, "level, experience, skills and boons carry over")
	t.check(v2["pending_levels"] == 1 and not v2["offer"].is_empty(), "a level-up still to choose carries over")
	t.check(v2["bonus"]["attack"] == 0 and not v2["army"].any(func(s): return s["unit"] == "defiler"), "map bonuses and armies do not carry over")
	t.check(HeroStats.compute(v2)["move"] == HeroStats.compute(vorkan)["move"] + 2, "the Legend won by default works in the next chapter")
	var varn2 := campaign_hero(gs2, Campaign.seat_of(c2, 1))
	t.check(varn2["alive"] and varn2["level"] == 1 and varn2["army"].size() == 2, "a hero who ended the chapter dead starts the next one alive with an escort")
	t.check(gs2.data["level_cap"] == int(Campaign.chapter_def(c2).get("level_cap", 0)), "the next chapter sets its own level cap")
	t.check(c2["objective"]["done"] == false and c2["seen"].is_empty() and c2["results"].size() == 1, "chapter state starts fresh, the record is kept")
	# A Chaos Lord who became a Spawn stays one.
	gs2.data["level_cap"] = 0
	var saved_chance = GameData.chaos_boons["spawn_chance_pct"]
	GameData.chaos_boons["spawn_chance_pct"] = 100
	gs2.grant_xp(v2, HeroStats.xp_for_level(int(v2["level"]) + 1) - int(v2["xp"]))
	GameData.chaos_boons["spawn_chance_pct"] = saved_chance
	t.check(v2["class_id"] == "chaos_spawn", "the Dark Gods take their due")
	Campaign.chapter_finished(gs2, Campaign.seat_of(c2, 0))
	t.check(c2["players"][0]["legends"] == ["boots"], "a Legend is never held twice")
	t.check(Campaign.conditions_hold(c2, 0, {"spawn": true}) and c2["players"][0]["hero"]["name"].begins_with("Spawn of"), "spawndom is remembered")
	var gs3 := Campaign.next_chapter(c2, 12)
	var v3 := campaign_hero(gs3, Campaign.seat_of(gs3.data["campaign"], 0))
	t.check(v3["class_id"] == "chaos_spawn" and v3["name"].begins_with("Spawn of") and v3["skills"].is_empty(), "a Spawn starts the next chapter as a Spawn")
	return true


func save_and_load() -> bool:
	var gs := Campaign.start(players("space_marines", "chaos"), 13)
	_own_all_shrines(gs, 0)
	gs.end_turn()
	gs.end_turn()
	var path := "user://test_campaign_save.tres"
	t.check(gs.save_to(path) == OK, "a campaign game saves")
	var loaded := GameState.load_from(path)
	t.check(loaded != null and Campaign.active(loaded), "and loads as a campaign game")
	t.check(var_to_str(loaded.data) == var_to_str(gs.data), "nothing is lost in the save")
	var cards := Campaign.take_cards(loaded, 0)
	t.check(cards.size() == 2 and cards[1]["footer"].contains("Itinerary"), "cards still waiting are in the save")
	loaded.end_turn()
	t.check(loaded.current_index() == 1 and HeroStats.compute(campaign_hero(loaded, 0))["move"] == int(GameData.world["hero_move"]) + 2, "the loaded game plays on with its Legend")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return true


## Plays one chapter with simple bots until somebody wins. Returns false if nobody does.
func _play_chapter(gs: GameState, rng: RandomNumberGenerator, max_turns := 500) -> bool:
	var turns := 0
	var cap: int = gs.data.get("level_cap", 0)
	while not gs.is_game_over() and turns < max_turns:
		turns += 1
		var pi := gs.current_index()
		Campaign.take_cards(gs, pi)
		for town in gs.towns_of(pi):
			for b in ["dwelling_2", "dwelling_3", "treasury", "dwelling_4", "walls"]:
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
			elif here == null:
				var dead := gs.dead_heroes_of(pi)
				if not dead.is_empty():
					gs.revive_hero(town, dead[0])
		for h in gs.heroes_of(pi):
			if not h["alive"]:
				continue
			var enemy_towns: Array = gs.data["towns"].filter(func(tw): return tw["owner"] != pi)
			var target: Vector2i
			if not enemy_towns.is_empty() and (turns > 30 or rng.randf() < 0.25):
				target = enemy_towns[0]["pos"]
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
			if cap > 0 and h["level"] > cap:
				t.check(false, "a hero passed the level cap (%d > %d)" % [h["level"], cap])
			if gs.is_game_over():
				break
		if not gs.is_game_over():
			gs.end_turn()
	return gs.is_game_over()


## Two bots play every chapter that exists, one after the other, with the same heroes.
func whole_campaign_by_random_play() -> bool:
	var rng := RandomNumberGenerator.new()
	var pairs := [["sororitas", "chaos"], ["space_marines", "orks"]]
	for g in pairs.size():
		rng.seed = 40 + g
		var gs := Campaign.start(players(pairs[g][0], pairs[g][1]), 500 + g)
		var played := 0
		var last_levels := [1, 1]
		while true:
			var c: Dictionary = gs.data["campaign"]
			if not _play_chapter(gs, rng):
				t.check(false, "chapter %s was not won in time (%s against %s)" % [Campaign.chapter_def(c)["id"], pairs[g][0], pairs[g][1]])
				break
			played += 1
			var result := Campaign.chapter_finished(gs, int(gs.data["winner"]))
			var legend: String = Campaign.chapter_def(c).get("objective", {}).get("legend", "")
			if legend != "":
				t.check(c["players"][0]["legends"].has(legend) != c["players"][1]["legends"].has(legend), "exactly one player holds the Legend of %s" % Campaign.chapter_def(c)["id"])
			for cp in 2:
				var lv: int = c["players"][cp]["hero"]["level"]
				t.check(lv >= last_levels[cp], "campaign heroes never lose levels between chapters")
				last_levels[cp] = lv
			if result["last"] or not Campaign.has_next_chapter(c):
				t.check(c["results"].size() == played and c["players"][0]["wins"] + c["players"][1]["wins"] == played, "every chapter played has a recorded winner")
				break
			gs = Campaign.next_chapter(c, 600 + g * 10 + played)
		t.check(played == Campaign.chapter_count(), "bots played all %d chapters (%s against %s)" % [Campaign.chapter_count(), pairs[g][0], pairs[g][1]])
	return true
