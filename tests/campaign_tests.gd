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
	"escorts_are_worth_the_same",
	"the_vigil",
	"the_great_congregation",
	"passes_open_when_their_guards_fall",
	"the_sanctorum",
	"a_place_falls_with_its_defender",
	"the_penitent_gates",
	"the_chained_one",
	"the_forge_doors",
	"the_sleeping_ancient",
	"the_ancient_joins",
	"the_under_hive",
	"the_black_hour",
	"the_ring_of_stones",
	"the_crusade_of_embers",
	"the_endings",
	"the_story_follows_a_spawn",
	"carry_over_between_chapters",
	"powers_and_relics_between_chapters",
	"relics_with_the_guards",
	"the_monsters_in_the_story",
	"starting_at_a_later_chapter",
	"the_first_day_of_a_chapter",
	"the_computer_takes_a_seat",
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


## A campaign game that begins in the chapter with this index, as if the first campaign
## player had won every chapter before it (and so holds their Legends).
func start_at(chapter: int, f0 := "sororitas", f1 := "orks", seed := 5) -> GameState:
	var gs := Campaign.start(players(f0, f1), seed)
	for i in chapter:
		var c: Dictionary = gs.data["campaign"]
		Campaign.chapter_finished(gs, Campaign.seat_of(c, 0))
		gs = Campaign.next_chapter(c, seed + 1 + i)
	return gs


## Ends turns until it is `seat`'s turn on `day`.
func play_to(gs: GameState, day: int, seat: int) -> void:
	while int(gs.data["day"]) < day or gs.current_index() != seat:
		gs.end_turn()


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
		# From chapter 2 on an opening tells how the last chapter ended: either as two texts,
		# or as one text with paragraphs for the winner and for the loser.
		var blocks: Array = ["opening"] if i == 0 or sc.has("opening") else ["opening_won", "opening_lost"]
		if i > 0 and sc.has("opening"):
			for fid in factions:
				var conds: Array = []
				for part in sc["opening"].get(fid, []):
					if part is Dictionary and part.get("if", {}).has("won_last"):
						conds.append(part["if"]["won_last"])
				t.check(conds.has(true) and conds.has(false), "%s/opening tells %s how the last chapter ended, won or lost" % [ch["id"], fid])
		if not ob.is_empty():
			blocks.append_array(["objective_won", "objective_lost"])
		for b in blocks:
			for fid in factions:
				t.check(sc.get(b, {}).has(fid), "%s/%s has a text for %s" % [ch["id"], b, fid])
		for s in sc.get("sites", {}):
			t.check(types.has(s), "site text %s belongs to an object on the map" % s)
		for s in sc.get("first_clear", {}):
			t.check(types.has(s), "first_clear text %s belongs to an object on the map" % s)
		for s in sc.get("first_capture", {}):
			t.check(types.has(s) and GameData.object_def(s)["kind"] == "site", "first_capture text %s belongs to a site on the map" % s)
		for ev in ch.get("events", []):
			var pullable := false
			match String(ev["on"]):
				"gloom":
					pullable = not Campaign.gloom({"chapter": i}).is_empty()
				"day":
					pullable = true
				"enemy_holds":
					pullable = ob.get("type", "") == "hold"
			t.check(pullable, "event %s has a trigger the chapter can pull" % ev["id"])
			for fid in factions:
				t.check(sc.get("events", {}).get(ev["id"], {}).get("texts", {}).has(fid), "%s event %s has a text for %s" % [ch["id"], ev["id"], fid])
		var gloom: Dictionary = ch.get("rules", {}).get("gloom", {})
		if not gloom.is_empty():
			t.check(String(gloom.get("name", "")) != "" and String(gloom.get("text", "")) != "" and ["", "winner", "holder"].has(String(gloom.get("spares", ""))), "the special rule of %s is complete" % ch["id"])
		var warden: Dictionary = ch.get("rules", {}).get("warden", {})
		t.check(gloom.is_empty() or warden.is_empty(), "%s has one special rule, as its chapter card has room for one" % ch["id"])
		if not warden.is_empty():
			t.check(String(warden.get("name", "")) != "" and String(warden.get("text", "")) != "" and not warden.get("guards", []).is_empty(), "the warden of %s is complete" % ch["id"])
			t.check(ob.get("type", "") == "hold" and ob.get("sites", []).has(warden.get("site", "")), "the warden of %s is bound to a site of the story objective" % ch["id"])
			for g in warden.get("guards", []):
				t.check(GameData.units.has(g[0]) and int(g[1]) > 0, "warden unit %s exists" % g[0])
			for fid in factions:
				t.check(sc.get("warden_won", {}).has(fid), "%s tells %s what it is to be beaten by its warden" % [ch["id"], fid])
	t.check(d["chapters"].size() == int(d["chapters_total"]) and d["chapter_titles"] == d["chapters"].map(func(ch): return ch["title"]), "every chapter of the campaign is in the game, under the title the outline gave it")
	var last: Dictionary = d["chapters"][-1]
	t.check(not last.has("objective") and int(last.get("level_cap", 0)) == 0 and last.get("rules", {}).is_empty(), "the last chapter has no story objective, no level cap and no special rule")
	t.check(int(d["title_level"]) > int(d["chapters"][0]["level_cap"]) and int(d["title_level"]) <= last_cap, "the level that earns a title in the endings can be reached before the last chapter, and not in the first")
	for key in ["victory", "defeat"]:
		for fid in factions:
			t.check(Campaign.texts.get("endings", {}).get(key, {}).has(fid), "the campaign has an ending for the %s of the %s" % [key, fid])
	for lid in d["legends"]:
		for fid in factions:
			for k in Campaign.legend_effects(lid, fid):
				t.check(["hero_attack", "hero_defense", "hero_hp_pct", "hero_damage_pct", "army_attack", "army_defense", "army_speed", "heal_pct", "psy_resist_pct", "psy_damage", "psy_per_level", "move", "sight", "income_req"].has(k), "Legend %s uses a known effect for %s (%s)" % [lid, fid, k])
			t.check(Campaign.legend_name(lid, fid) != "" and Campaign.legend_text(lid, fid) != "", "Legend %s has a name and a text for %s" % [lid, fid])
	for oid in d["objects"]:
		var def: Dictionary = d["objects"][oid]
		if def.has("join"):
			var joiners: Array = def["join"].get("factions", [def["join"].get("faction", "")])
			t.check(not joiners.is_empty() and joiners.all(func(f): return factions.has(f)) and int(def["join"]["pct"]) > 0, "%s joins real factions" % oid)
			for fid in factions:
				t.check(Campaign.joins(def, fid) == joiners.has(fid), "%s joins %s or not, as its data says" % [oid, fid])
				if joiners.has(fid):
					t.check(not Campaign.texts["joins"].get(def.get("story_as", oid), {}).get(fid, []).is_empty(), "%s has a line for joining %s" % [oid, fid])
		if def.has("story_as"):
			# The same people join: the lines are theirs. How many of them join may differ.
			var told: Dictionary = d["objects"].get(def["story_as"], {"story_as": ""})
			t.check(not told.has("story_as") and factions.all(func(f): return Campaign.joins(told, f) == Campaign.joins(def, f)), "%s tells the story of a place of the same kind" % oid)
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
	t.check(checked > 1500, "every paragraph was filled in for every pairing (%d)" % checked)
	return true


## Every text value a faction can be shown: its own entries, and texts shared by all.
func _all_texts(node, faction: String) -> Array:
	var out: Array = []
	if node is String:
		out.append(node)
	elif node is Array:
		# Every paragraph on its own, whatever its condition, so that none is skipped.
		for x in node:
			out.append_array(_all_texts(x, faction))
	elif node is Dictionary:
		if node.has("text") and node.has("if"):
			out.append(node["text"])
			return out
		if node.has("text") and node.has("by"):
			# A card with a narrator's line of its own: that line and every paragraph.
			out.append_array(_all_texts(node["by"], faction))
			out.append_array(_all_texts(node["text"], faction))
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
		{"holds": "boots"}, {"won_last": true}, {"min_level": 9}, {"min_deaths": 3}, {"max_deaths": 3}, {"min_wins": 1}, {"max_wins": 1}, {"titled": false}, {"spawn": true}, {"enemy": "space_marines", "sub": "khorne"}]
	var no := [{"enemy": "orks"}, {"sub": ["nurgle", "tzeentch"]}, {"absent": "chaos"}, {"present": "sororitas"}, {"enemy_holds": "boots"}, {"won_last": false},
		{"min_level": 10}, {"min_deaths": 4}, {"max_deaths": 2}, {"min_wins": 2}, {"max_wins": 0}, {"titled": true}, {"spawn": false}, {"enemy": "space_marines", "sub": "nurgle"}]
	for cond in yes:
		t.check(Campaign.conditions_hold(c, 0, cond), "condition holds: %s" % [cond])
	for cond in no:
		t.check(not Campaign.conditions_hold(c, 0, cond), "condition fails: %s" % [cond])
	t.check(Campaign.conditions_hold(c, 1, {"enemy_holds": "boots", "won_last": false, "spawn": false, "enemy_spawn": true}), "conditions are read from the other player's side too")
	t.check(not Campaign.conditions_hold(c, 0, {"enemy_spawn": true}) and not Campaign.conditions_hold(c, 1, {"enemy_spawn": false}), "enemy_spawn looks at the other player's Lord only")
	# A chapter's warden: whether it still stands, and whose campaign hero fell in its last fight.
	t.check(Campaign.conditions_hold(c, 0, {"warden": false, "fell": false}), "a chapter without a warden has none standing, and nobody fell to it")
	var c4: Dictionary = c.duplicate(true)
	c4["chapter"] = 3
	c4["warden"] = {"alive": true, "fights": 1, "fell": 1}
	t.check(Campaign.conditions_hold(c4, 0, {"warden": true, "fell": false}) and Campaign.conditions_hold(c4, 1, {"warden": true, "fell": true}), "the warden stands for both players, and only the player whose hero fell is told of a fall")
	c4["warden"] = {"alive": false, "fights": 2, "fell": -1}
	t.check(Campaign.conditions_hold(c4, 0, {"warden": false, "fell": false}) and not Campaign.conditions_hold(c4, 1, {"fell": true}) and not Campaign.conditions_hold(c4, 1, {"warden": true}), "once it is destroyed by a hero who stood, nobody fell")
	# Who completed the story objective of an earlier chapter: this player, the other, or nobody.
	var c5: Dictionary = c.duplicate(true)
	c5["results"] = [{"chapter": "landfall", "winner": 0, "legend_by": 0, "by_default": true}, {"chapter": "cinder_forges", "winner": 0, "legend_by": 1, "by_default": false}]
	t.check(Campaign.conditions_hold(c5, 1, {"did": "cinder_forges"}) and Campaign.conditions_hold(c5, 0, {"enemy_did": "cinder_forges"}), "whoever completed a chapter's objective did it, for both players' texts")
	t.check(not Campaign.conditions_hold(c5, 0, {"did": "cinder_forges"}) and not Campaign.conditions_hold(c5, 1, {"enemy_did": "cinder_forges"}) and not Campaign.conditions_hold(c5, 0, {"nobody_did": "cinder_forges"}), "and nobody else")
	t.check(Campaign.conditions_hold(c5, 0, {"nobody_did": "landfall"}) and not Campaign.conditions_hold(c5, 0, {"did": "landfall"}) and c5["players"][0]["legends"] == ["boots"], "a Legend that went to the winner by default was won by nobody")
	t.check(Campaign.conditions_hold(c5, 1, {"nobody_did": "sanctorum"}) and Campaign.objective_by(c5, "sanctorum") == -1, "and so was the objective of a chapter that was not played")
	# A "defeat" objective: whose campaign hero fell in the fight that completed it.
	c5["objective"] = {"done": true, "by": 0, "hold": [0, 0], "fell": 1}
	t.check(Campaign.conditions_hold(c5, 1, {"fell": true}) and Campaign.conditions_hold(c5, 0, {"fell": false}) and not Campaign.conditions_hold(c5, 0, {"fell": true}), "a hero who fell in the fight that took the objective is told so, and only that hero")
	# What the endings count: how often the hero fell, the chapters won, and the level that earns a title.
	t.check(Campaign.conditions_hold(c, 1, {"max_deaths": 0, "max_wins": 0, "titled": false}) and not Campaign.conditions_hold(c, 1, {"min_wins": 1}), "deaths and chapters won are counted for each player")
	var c7: Dictionary = c.duplicate(true)
	c7["players"][0]["hero"]["level"] = int(Campaign.data["title_level"])
	t.check(Campaign.is_titled(c7["players"][0]) and Campaign.conditions_hold(c7, 0, {"titled": true}) and Campaign.conditions_hold(c7, 1, {"titled": false}), "a campaign hero who has reached the title level is titled, and only that hero")
	# A card may name its own narrator, by the same conditions as its paragraphs.
	var own := Campaign._story_card(c7, 0, "T", {"by": [{"if": {"spawn": true}, "text": "From the book of {companion}"}, {"if": {"spawn": false}, "text": "In another hand"}], "text": ["One.", {"if": {"titled": false}, "text": "never"}]})
	t.check(own["by"] == "From the book of Ahzrael" and own["text"] == "One." and Campaign._story_card(c7, 1, "T", "Two.")["by"] == Campaign.data["factions"]["space_marines"]["narrator"], "a card can be headed by a narrator's line of its own (%s)" % own["by"])
	var text := Campaign.resolve(c, 0, ["{hero} and {companion} of {god} face {foe}; {Foe_leader} is {enemy_hero} of the {enemy_sub}.", {"if": {"enemy": "orks"}, "text": "never"}, {"if": {"sub": "khorne"}, "text": "Blood."}])
	t.check(text == "Vorkan and Ahzrael of Khorne face the loyalists; Their Captain is Varn of the White Scars.\n\nBlood.", "placeholders and conditional paragraphs: %s" % text)
	return true


## The maps shipped for the campaign are mirror images for the two players: a cell and its
## mirror image cost the same to cross (they need not look the same: a map may have a north
## and a south), and whatever stands on one half has its twin on the other. The places of
## the story objective have no twin, and neither has a place on the middle cell on the side
## of the player who moves second (a map has no cell at its very centre).
func maps_are_fair() -> bool:
	for ch in Campaign.data["chapters"]:
		var map := GameData.load_map(ch["map"])
		var w := int(map["width"])
		var h := int(map["height"])
		t.check(h % 2 == 0, "%s has an even height" % ch["map"])
		var ok := true
		for r in h:
			for col in w:
				if int(GameData.terrain(map["rows"][r][col])["cost"]) != int(GameData.terrain(map["rows"][h - 1 - r][w - 1 - col])["cost"]):
					ok = false
		t.check(ok, "%s: every cell costs the same to cross as its mirror image" % ch["map"])
		var at := {}
		for o in map["objects"]:
			at[Vector2i(int(o["pos"][0]), int(o["pos"][1]))] = o
		var named: Array = ch.get("objective", {}).get("sites", [])
		if ch.get("objective", {}).has("lair"):
			named = named + [ch["objective"]["lair"]]
		var towns := 0
		var lone := 0
		for pos in at:
			var o: Dictionary = at[pos]
			var twin = at.get(Vector2i(w - 1 - pos.x, h - 1 - pos.y))
			if o["type"] == "town":
				towns += 1
				t.check(twin != null and twin["type"] == "town" and twin["player"] != o["player"], "%s strongholds mirror each other" % ch["map"])
			elif not named.has(o["type"]) and twin == null and pos == Vector2i(w >> 1, h >> 1) and not o.has("guards") and not o.has("loot"):
				lone += 1
			elif not named.has(o["type"]):
				t.check(twin != null and _same_thing(twin["type"], o["type"]) and str(twin.get("guards", [])) == str(o.get("guards", [])) and str(twin.get("loot", {})) == str(o.get("loot", {}))
					and String(twin.get("artifact", "")) == String(o.get("artifact", "")),
					"%s: %s at %s has an identical twin" % [ch["map"], o["type"], pos])
		t.check(lone <= 1, "%s has at most one place without a twin besides those of its story objective" % ch["map"])
		t.check(towns == 2, "%s has two strongholds" % ch["map"])
	return true


## Two object types are the same thing for fairness if they are one type, or two named
## places that do exactly the same and differ only in what they are called and how they are
## described (the Hymnal Wall and the Lantern Stair; the Sanctorum and the Stair Head).
func _same_thing(a: String, b: String) -> bool:
	if a == b:
		return true
	var da := GameData.object_def(a).duplicate()
	var db := GameData.object_def(b).duplicate()
	for k in ["name", "title", "text"]:
		da.erase(k)
		db.erase(k)
	return str(da) == str(db)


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
	# The cap is on what the hero ends with, whatever its sub-faction or its wargear adds to
	# an award: in one great award, and in small ones that creep up on the cap.
	var top := HeroStats.xp_for_level(7) - 1
	for fid in GameData.faction_ids():
		var other: String = GameData.faction_ids().filter(func(f): return f != fid)[0]
		for sub in GameData.subfaction_ids(fid):
			var who := [{"name": "Red", "faction": fid, "subfaction": sub}, {"name": "Blue", "faction": other}]
			var once := Campaign.start(who, 6)
			var h := campaign_hero(once, 0)
			once.grant_xp(h, 999999)
			var slow := Campaign.start(who, 6)
			var h3 := campaign_hero(slow, 0)
			var worst := 0
			for i in 400:
				slow.grant_xp(h3, 97)
				worst = maxi(worst, int(h3["xp"]))
			t.check(int(h["level"]) == 6 and int(h["xp"]) == top and int(h3["level"]) == 6 and worst == top,
				"a hero of the %s (%s) stops at the cap, one point short of level 7 (%d and %d experience, level %d and %d)" % [fid, sub, h["xp"], worst, h["level"], h3["level"]])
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
		"defender": {"stacks": none.call(def) if attacker_wins else def, "hero_alive": not attacker_wins and int(battle.get("defender_hero_id", -1)) >= 0, "kills_xp": 0},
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


func _worth(army: Array) -> int:
	var total := 0
	for st in army:
		total += int(st["count"]) * int(GameData.unit(st["unit"])["cost"].get("req", 0))
	return total


## In a campaign every faction's hero starts a chapter with an escort of the same worth.
func escorts_are_worth_the_same() -> bool:
	for ci in Campaign.chapter_count():
		var ch: Dictionary = Campaign.data["chapters"][ci]
		var value := int(ch.get("escort", Campaign.data["escort"])["value"])
		for fid in GameData.faction_ids():
			var escort := Campaign.escort_of(fid, ch)
			var cheapest := int(GameData.unit(GameData.factions[fid]["units"][0])["cost"]["req"])
			var tiers: Array = GameData.factions[fid]["units"].slice(0, ch.get("escort", Campaign.data["escort"])["shares"].size())
			t.check(escort.map(func(st): return st["unit"]) == tiers, "the %s escort of chapter %d has its first %d tiers" % [fid, ci + 1, tiers.size()])
			t.check(absi(_worth(escort) - value) <= cheapest, "the %s escort of chapter %d is worth %d Requisition (%d)" % [fid, ci + 1, value, _worth(escort)])
	var last_value := 0
	for ch in Campaign.data["chapters"]:
		var value := int(ch.get("escort", Campaign.data["escort"])["value"])
		t.check(value > last_value, "the escort of %s is worth more than the one before it" % ch["id"])
		last_value = value
	var gs := Campaign.start(players("orks", "space_marines"), 15)
	for seat in 2:
		var faction: String = gs.player(seat)["faction"]
		t.check(str(campaign_hero(gs, seat)["army"]) == str(Campaign.escort_of(faction, Campaign.data["chapters"][0])), "the %s campaign hero starts with that escort" % faction)
	var plain := GameState.new_game("ember_reach", players("orks", "space_marines"), 15)
	t.check(str(plain.heroes_of(0)[0]["army"]) == str(GameState.starting_army("orks")) and str(plain.heroes_of(0)[0]["army"]) != str(campaign_hero(gs, 0)["army"]), "an ordinary game keeps its own escorts (GameState.starting_army)")
	t.check(Campaign.escort_of("orks", {"escort": {}}).is_empty(), "a chapter can leave the game's own escort alone")
	return true


## Chapter 2's special rule: every third day is dark, heroes move and see less, the first
## dark day is told to each player once, and whoever wins the story objective is spared.
func the_vigil() -> bool:
	var gs := start_at(1, "sororitas", "orks", 16)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "ash_choirs" and c["seats"] == [1, 0], "the second chapter is The Ash Choirs, and the other player moves first")
	var card := Campaign.chapter_card(gs)
	t.check(card["rule_name"] == "The Vigil" and card["rule_text"].contains("third day"), "the chapter card states the special rule")
	t.check(Campaign.chapter_card(Campaign.start(players(), 16))["rule_text"] == "", "a chapter without a special rule states none")
	var grukk := campaign_hero(gs, 0)
	var aurelia := campaign_hero(gs, 1)
	var move: int = HeroStats.compute(grukk)["move"]
	var sight: int = HeroStats.compute(grukk)["sight"]
	t.check(HeroStats.compute(aurelia)["move"] == move + 2, "the Canoness wears the boots she won in chapter 1")
	t.check(Campaign.take_cards(gs, 0).size() == 1 and Campaign.take_cards(gs, 1).size() == 1, "each player has an opening waiting")
	t.check(not Campaign.gloom_today(gs) and Campaign.gloom_notice(gs, 0) == {"text": "The Vigil comes in 2 days.", "dark": false, "shade": 0.0}, "day 1 is an ordinary day, and the Vigil is announced")
	play_to(gs, 2, 0)
	t.check(Campaign.gloom_notice(gs, 0)["text"] == "The Vigil comes tomorrow." and HeroStats.compute(grukk)["move"] == move, "day 2 is ordinary too")
	play_to(gs, 3, 0)
	t.check(Campaign.gloom_today(gs) and Campaign.gloom_notice(gs, 0) == {"text": "The Vigil is today: heroes move 6 less and see 2 less.", "dark": true, "shade": 1.0}, "day 3 is the Vigil")
	t.check(HeroStats.compute(grukk)["move"] == move - 6 and grukk["move_left"] == move - 6 and HeroStats.compute(grukk)["sight"] == sight - 2, "in the Vigil a hero moves 6 less and sees 2 less")
	var told := Campaign.take_cards(gs, 0)
	t.check(told.size() == 1 and told[0]["title"] == "The Vigil" and told[0]["text"].contains("Skabgob"), "the first Vigil is told in the player's own voice")
	gs.player(0)["res"]["req"] = 20000
	grukk["pos"] = Vector2i(0, 19)
	t.check(gs.hire_hero(gs.towns_of(0)[0], "weirdboy") == "" and HeroStats.compute(gs.heroes_of(0)[-1])["move"] == move - 6, "a hero hired in the Vigil is slowed like the rest")
	play_to(gs, 3, 1)
	t.check(aurelia["move_left"] == move + 2 - 6, "the Vigil lies on both players' turns of that day")
	told = Campaign.take_cards(gs, 1)
	t.check(told.size() == 1 and told[0]["text"].contains("singing the Fede"), "the other player reads their own Vigil")
	play_to(gs, 4, 0)
	t.check(not Campaign.gloom_today(gs) and grukk["move_left"] == move and HeroStats.compute(aurelia)["move"] == move + 2, "the day after is ordinary again")
	play_to(gs, 6, 0)
	t.check(Campaign.gloom_today(gs) and Campaign.take_cards(gs, 0).is_empty() and grukk["move_left"] == move - 6, "every third day is dark, and the story of it is told once")
	# Whoever beats the great congregation is spared from then on.
	_win_lair(gs, grukk, objects_of(gs, "great_congregation")[0])
	t.check(c["objective"]["done"] and Campaign.gloom_spares(gs, 0) and not Campaign.gloom_spares(gs, 1), "the winner of the story objective is spared")
	t.check(HeroStats.compute(grukk)["move"] == move and HeroStats.compute(grukk)["sight"] == sight and HeroStats.compute(aurelia)["move"] == move + 2 - 6, "at once, and only the winner")
	t.check(HeroStats.compute(gs.heroes_of(0)[-1])["move"] == move, "with every hero of that player")
	t.check(Campaign.gloom_notice(gs, 0) == {"text": "The Vigil does not hinder you.", "dark": false, "shade": 0.0} and Campaign.gloom_notice(gs, 1)["dark"], "the side panel says so")
	play_to(gs, 9, 0)
	t.check(Campaign.gloom_today(gs) and grukk["move_left"] == move and HeroStats.compute(aurelia)["move"] == move + 2 - 6, "and stays spared on the next Vigil")
	var plain := GameState.new_game("ember_reach", players(), 16)
	plain.data["day"] = 3
	plain.begin_turn()
	t.check(HeroStats.compute(plain.heroes_of(0)[0])["move"] == move, "an ordinary game has no Vigil")
	return true


## Chapter 2's story objective: beat the Great Congregation. It gives the Legend, a
## quarter of the congregation follows a Sororitas or Chaos victor, and the other player
## is told.
func the_great_congregation() -> bool:
	var gs := start_at(1, "sororitas", "space_marines", 17)
	var c: Dictionary = gs.data["campaign"]
	var status := Campaign.objective_status(gs, 0)
	t.check(status["title"] == "Face the great congregation" and status["progress"] == "Not yet beaten." and not status["done"], "the objective is to beat a camp")
	t.check(status["places"].size() == 1 and status["places"][0]["name"] == "Great Congregation", "the side panel can point at it")
	for seat in 2:
		t.check(gs.player(seat)["explored"].has(status["places"][0]["pos"]), "both players know where the congregation is")
		Campaign.take_cards(gs, seat)
	play_to(gs, 1, 1)
	var aurelia := campaign_hero(gs, 1)
	t.check(aurelia["name"] == "Canoness Aurelia", "the Sororitas player sits second in chapter 2")
	var congregation: Dictionary = objects_of(gs, "great_congregation")[0]
	var guards: Array = congregation["guards"].duplicate(true)
	var attack: int = HeroStats.compute(aurelia)["army_attack"]
	var defense: int = HeroStats.compute(aurelia)["army_defense"]
	var ev := _story(_win_lair(gs, aurelia, congregation))
	t.check(c["objective"]["done"] and c["objective"]["by"] == 1 and c["players"][0]["legends"] == ["boots", "hymn"], "beating it completes the objective and gives the Legend")
	t.check(HeroStats.compute(aurelia)["army_attack"] == attack + 1 and HeroStats.compute(aurelia)["army_defense"] == defense + 1, "the Right Hymn gives her army +1 attack and +1 defence")
	t.check(HeroStats.compute(campaign_hero(gs, 0))["army_attack"] == HeroStats.compute(campaign_hero(Campaign.start(players("space_marines", "orks"), 17), 0))["army_attack"], "and the other player's army nothing")
	t.check(ev.size() == 2 and ev[0]["title"] == "Face the great congregation" and ev[0]["text"].contains("hymnal") and ev[0]["text"].contains("Legend gained: The Right Hymn"), "the victory is told first")
	t.check(ev.size() == 2 and ev[1]["title"] == "Great Congregation" and ev[1]["text"].contains("shriven on the march") and ev[1]["text"].contains("Joined Canoness Aurelia: 25 Ash Choir Pilgrims, 15 Ash Choir Wardens, 5 Ash Choir Cantors"), "then a quarter of the congregation joins her")
	for st in guards:
		var mine: Array = aurelia["army"].filter(func(s): return s["unit"] == st["unit"])
		t.check(mine.size() == 1 and mine[0]["count"] == int(st["count"]) / 4, "a quarter of the %s march with her" % st["unit"])
	t.check(Campaign.objective_status(gs, 0)["progress"] == "Completed by Red.", "the side panel says who did it")
	play_to(gs, 2, 0)
	var lost := Campaign.take_cards(gs, 0)
	t.check(lost.size() == 1 and lost[0]["text"].contains("destroyed by the Sororitas") and lost[0]["footer"] == "Red has completed the story objective.", "the other player is told, in their own voice")
	# The congregation follows nobody else.
	for pair in [["orks", "space_marines"], ["space_marines", "orks"]]:
		var gs2 := start_at(1, pair[0], pair[1], 18)
		var hero := campaign_hero(gs2, 0)
		var told := _story(_win_lair(gs2, hero, objects_of(gs2, "great_congregation")[0]))
		t.check(told.size() == 1 and hero["army"].size() == 1, "nobody of the congregation follows the %s" % gs2.player(0)["faction"])
	var gs3 := start_at(1, "chaos", "sororitas", 19)
	play_to(gs3, 1, 1)
	var vorkan := campaign_hero(gs3, 1)
	var told3 := _story(_win_lair(gs3, vorkan, objects_of(gs3, "great_congregation")[0]))
	t.check(told3.size() == 2 and told3[0]["text"].contains("Hael") and told3[1]["text"].contains("still singing") and vorkan["army"].size() == 4, "a quarter follows a Chaos Lord too")
	t.check(Campaign.legend_name("hymn", "chaos") == "The Turned Hymn" and Campaign.legend_name("hymn", "space_marines") == "The Verse of the Hundred" and Campaign.legend_name("hymn", "orks") == "Da Shoutin' Song", "each faction names the Legend its own way")
	return true


func _watch(gs: GameState, near: Vector2i, strong: bool) -> Dictionary:
	var best = null
	for o in objects_of(gs, "choir_watch"):
		var is_strong: bool = int(o.get("loot", {}).get("relics", 0)) > 0  # only the strong watches guard a Relic
		if is_strong == strong and (best == null or Hex.distance(o["pos"], near) < Hex.distance(best["pos"], near)):
			best = o
	return best


func _purge(o: Dictionary) -> void:
	o["cleared"] = true
	o["guards"] = []


## Chapter 2 is a country of passes. Nobody reaches the other stronghold before a strong
## watch or the congregation is beaten, and a beaten watch lets armies straight through.
func passes_open_when_their_guards_fall() -> bool:
	for way in ["by the strong watch", "by the Hollow", "by the enemy's strong watch"]:
		var gs := start_at(1, "space_marines", "orks", 20)
		var hero := campaign_hero(gs, 0)
		var home: Vector2i = gs.towns_of(0)[0]["pos"]
		var goal: Vector2i = gs.towns_of(1)[0]["pos"]
		t.check(gs.find_path(hero, goal).is_empty(), "no way to the enemy stronghold is open on day 1")
		t.check(objects_of(gs, "choir_watch").size() == 4, "each side has a weak and a strong watch")
		_purge(_watch(gs, home, false))
		_purge(_watch(gs, goal, false))
		t.check(gs.find_path(hero, goal).is_empty(), "the two weak watches alone open no way to a stronghold")
		var gate: Dictionary
		match way:
			"by the strong watch":
				gate = _watch(gs, home, true)
			"by the Hollow":
				gate = objects_of(gs, "great_congregation")[0]
			_:
				gate = _watch(gs, goal, true)
		_purge(gate)
		var path := gs.find_path(hero, goal)
		t.check(not path.is_empty() and path["path"].has(gate["pos"]), "a way opens %s, straight through the beaten pass" % way)
		if path.is_empty():
			continue
		for o in gs.data["objects"]:
			if GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"]:
				t.check(not path["path"].has(o["pos"]), "and it passes no camp that still stands")
		hero["move_left"] = 999
		var res := gs.move_hero(hero, path["path"])
		t.check(res["battle"] != null and res["battle"]["context"] == "siege" and Hex.distance(hero["pos"], goal) == 1, "one march goes through every beaten pass to the enemy's walls")
	# A camp that still stands is still the end of a march.
	var gs2 := start_at(1, "space_marines", "orks", 20)
	var watch := _watch(gs2, gs2.towns_of(0)[0]["pos"], false)
	t.check(gs2._is_stop(watch["pos"]), "a guarded pass stops a march")
	_purge(watch)
	t.check(not gs2._is_stop(watch["pos"]) and gs2.object_at(watch["pos"]) != null, "a purged one does not, though its ruins are still there")
	return true


## Chapter 3's story objective: take the Sanctorum and still own it when three of your
## own turns begin. Whoever takes it reads what they find there; the other player is told
## at once how long they have; taking it back starts the count again.
func the_sanctorum() -> bool:
	var gs := start_at(2, "space_marines", "orks", 23)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "sanctorum" and c["seats"] == [0, 1], "the third chapter is the Sanctorum, and the first player moves first again")
	var card := Campaign.chapter_card(gs)
	t.check(card["objective_title"] == "Hold the Sanctorum" and card["level_cap"] == 12 and card["rule_text"] == "", "the chapter card states the objective and the level cap")
	for seat in 2:
		t.check(Campaign.take_cards(gs, seat).size() == 1, "seat %d has an opening waiting" % seat)
	var varn := campaign_hero(gs, 0)
	var grukk := campaign_hero(gs, 1)
	var shrine: Dictionary = objects_of(gs, "sanctorum")[0]
	var status := Campaign.objective_status(gs, 0)
	t.check(status["title"] == "Hold the Sanctorum" and status["progress"] == "You do not hold it. Turns held: 0 of 3." and status["places"].size() == 1, "the objective is one place, to be held three turns (%s)" % status["progress"])
	t.check(gs.player(0)["explored"].has(shrine["pos"]) and gs.player(1)["explored"].has(shrine["pos"]), "both players know where it is")
	t.check(Campaign.hold_turns_left(gs, 0) == 0 and Campaign.hold_turns_left(gs, 1) == 0, "nobody is on the clock while nobody holds it")
	# The Captain takes it and reads what its ledger holds.
	var defense: int = HeroStats.compute(varn)["defense"]
	var hp: int = HeroStats.compute(varn)["hp"]
	var ev := _story(gs._visit(varn, shrine))
	t.check(ev.size() == 1 and ev[0]["title"] == "The Sanctorum of Saint Ilsabet" and ev[0]["text"].contains("to be given to the Captain who comes") and ev[0]["text"].contains("who waits"), "the first capture is told in the player's own voice, with the paragraph for the Legend he holds")
	t.check(int(shrine["owner"]) == 0 and Campaign.objective_status(gs, 0)["progress"] == "You hold it. Turns held: 0 of 3.", "the side panel counts the turns held")
	t.check(Campaign.hold_turns_left(gs, 0) == 3 and not c["objective"]["done"], "three of his own turns have to begin with it in his hands")
	gs.end_turn()
	# The other player is told when their turn begins, with the turns they have.
	var told := Campaign.take_cards(gs, 1)
	t.check(told.size() == 1 and told[0]["title"] == "They are inside" and told[0]["text"].contains("got inside da prayin' fort"), "the other player is told in their own voice")
	t.check(told.size() == 1 and told[0]["footer"] == "Red completes the story objective in 3 turns, unless you take it back.", "with the turns they have to take it back")
	t.check(Campaign.objective_status(gs, 1)["progress"] == "You do not hold it. Turns held: 0 of 3. Red holds it and completes the objective in 3 turns.", "and their side panel keeps the clock (%s)" % Campaign.objective_status(gs, 1)["progress"])
	gs.end_turn()
	t.check(c["objective"]["hold"][0] == 1 and Campaign.objective_status(gs, 0)["progress"] == "You hold it. Turns held: 1 of 3.", "a turn that begins with the Sanctorum held is counted")
	gs.end_turn()
	t.check(Campaign.take_cards(gs, 1).is_empty() and Campaign.objective_status(gs, 1)["progress"].ends_with("completes the objective in 2 turns."), "the warning comes once, and the clock runs on")
	gs.end_turn()
	gs.end_turn()
	t.check(c["objective"]["hold"][0] == 2 and Campaign.objective_status(gs, 1)["progress"].ends_with("completes the objective when their next turn begins."), "the last turn is named as the last")
	# The Warboss takes it back on that last turn: the count starts again, and now the Captain is warned.
	ev = _story(gs._visit(grukk, shrine))
	t.check(ev.size() == 1 and ev[0]["text"].contains("da big stone chair"), "whoever takes it back reads their own first sight of it")
	t.check(Campaign.hold_turns_left(gs, 0) == 0 and Campaign.hold_turns_left(gs, 1) == 3, "the clock changes hands")
	gs.end_turn()
	t.check(c["objective"]["hold"][0] == 0 and not c["objective"]["done"], "a Sanctorum retaken in between starts the count again")
	told = Campaign.take_cards(gs, 0)
	t.check(told.size() == 1 and told[0]["text"].contains("have entered the Sanctorum") and told[0]["footer"].begins_with("Blue completes the story objective in 3 turns"), "the first holder is warned in turn")
	# The Captain takes it again and this time keeps it.
	t.check(_story(gs._visit(varn, shrine)).is_empty(), "a place is told once to each player")
	for i in 3:
		t.check(not c["objective"]["done"], "not done after %d turns" % i)
		gs.end_turn()
		t.check(Campaign.take_cards(gs, 1).is_empty(), "the other player is not told twice")
		gs.end_turn()
	t.check(c["objective"]["done"] and c["objective"]["by"] == 0 and c["players"][0]["legends"] == ["boots", "hymn", "hand"], "three turns begun as its owner complete the objective and give the Legend")
	var won := Campaign.take_cards(gs, 0)
	t.check(won.size() == 1 and won[0]["title"] == "Hold the Sanctorum" and won[0]["text"].contains("For the Captain who comes. We hold.") and won[0]["footer"] == "Legend gained: The Fallen Captain's Halo. Your campaign hero has +3 defence and 15% more health.", "the winner reads what was behind the third door")
	t.check(HeroStats.compute(varn)["defense"] == defense + 3 and HeroStats.compute(varn)["hp"] == roundi(hp * 1.15), "the Halo gives the Captain +3 defence and 15% more health")
	t.check(Campaign.objective_status(gs, 0)["progress"] == "Completed by Red." and Campaign.hold_turns_left(gs, 0) == 0, "and the clock stops")
	gs.end_turn()
	var lost := Campaign.take_cards(gs, 1)
	t.check(lost.size() == 1 and lost[0]["text"].contains("da prayin' fort for three days") and lost[0]["footer"] == "Red has completed the story objective.", "the other player reads their loss")
	t.check(Campaign.legend_name("hand", "sororitas") == "The Unburnt Hand" and Campaign.legend_name("hand", "orks") == "Da 'Ard 'And" and Campaign.legend_name("hand", "chaos") == "The Caged Hand", "each faction names the Legend its own way")
	# For the Sororitas the Hand is a relic of their own faith: it works on the whole army.
	var gs2 := start_at(2, "sororitas", "chaos", 24)
	var aurelia := campaign_hero(gs2, 0)
	var before := HeroStats.compute(aurelia)
	gs2._visit(aurelia, objects_of(gs2, "sanctorum")[0])
	for i in 3:
		gs2.end_turn()
		gs2.end_turn()
	var after := HeroStats.compute(aurelia)
	t.check(gs2.data["campaign"]["objective"]["done"] and after["heal_pct"] == before["heal_pct"] + 4 and after["psy_resist_pct"] == before["psy_resist_pct"] + 15 and after["defense"] == before["defense"], "the Unburnt Hand heals her army and wards it against the Warp")
	var won2 := Campaign.take_cards(gs2, 0)
	t.check(won2.size() == 2 and won2[1]["text"].contains("that it is warm") and won2[1]["footer"].contains("+4% healing"), "and its card says so")
	return true


## A place of the story objective is lost with the hero who is beaten on it. The victor
## cannot walk in on the day of the battle, and without this rule a dead defender would go
## on holding the place.
func a_place_falls_with_its_defender() -> bool:
	var gs := start_at(2, "space_marines", "orks", 27)
	var c: Dictionary = gs.data["campaign"]
	var varn := campaign_hero(gs, 0)
	var grukk := campaign_hero(gs, 1)
	var shrine: Dictionary = objects_of(gs, "sanctorum")[0]
	var beside: Vector2i = Hex.neighbors(shrine["pos"]).filter(func(n): return gs.move_cost(n) > 0 and not gs._is_stop(n))[0]
	varn["pos"] = shrine["pos"]
	gs._visit(varn, shrine)
	for i in 3:
		gs.end_turn()
	t.check(gs.current_index() == 1 and c["objective"]["hold"][0] == 1 and int(shrine["owner"]) == 0, "the Captain holds the Sanctorum and stands on it")
	# The attacker is beaten off: nothing changes.
	grukk["pos"] = beside
	var battle := gs._field_battle(grukk, varn)
	gs.finish_battle(battle, _decided(battle, false))
	t.check(int(shrine["owner"]) == 0 and not grukk["alive"] and varn["alive"] and varn["pos"] == shrine["pos"], "a defender who wins keeps the place")
	gs.end_turn()
	gs.end_turn()
	t.check(c["objective"]["hold"][0] == 2, "and his count runs on")
	# The defender is beaten on it: the place is nobody's, though the victor has not walked in.
	t.check(gs.revive_hero(gs.towns_of(1)[0], grukk) == "", "the Warboss is revived at home and comes again")
	grukk["pos"] = beside
	grukk["army"] = [{"unit": "nobz", "count": 80}]
	battle = gs._field_battle(grukk, varn)
	var ev := gs.finish_battle(battle, _decided(battle, true))
	t.check(not varn["alive"] and grukk["pos"] == beside and int(shrine["owner"]) == -1, "the banner over the Sanctorum falls with its defender")
	t.check(ev.any(func(e): return e["type"] == "message" and String(e["text"]).contains("Captain Cassius Varn was beaten at the Sanctorum, and the banner of Red has come down")), "the victor is told")
	t.check(Campaign.hold_turns_left(gs, 0) == 0 and Campaign.objective_status(gs, 1)["progress"] == "You do not hold it. Turns held: 0 of 3.", "nobody is on the clock")
	gs.end_turn()
	t.check(c["objective"]["hold"][0] == 0 and not c["objective"]["done"], "the count stops, on the very turn that would have completed it")
	t.check(gs.take_news(0).any(func(n): return String(n).contains("Your banner there has come down")), "the loser is told when their turn begins")
	gs.end_turn()
	t.check(_story(gs._visit(grukk, shrine)).size() == 1 and int(shrine["owner"]) == 1 and Campaign.hold_turns_left(gs, 1) == 3, "the victor walks in on his next turn, and his own count begins")
	# Other places keep the game's own rule: a site stays with its owner until a hero walks in.
	var gs2 := start_at(2, "space_marines", "orks", 28)
	var varn2 := campaign_hero(gs2, 0)
	var field: Dictionary = objects_of(gs2, "field_of_staves")[0]
	varn2["pos"] = field["pos"]
	gs2._visit(varn2, field)
	gs2.end_turn()
	var grukk2 := campaign_hero(gs2, 1)
	battle = gs2._field_battle(grukk2, varn2)
	gs2.finish_battle(battle, _decided(battle, true))
	t.check(int(field["owner"]) == 0, "a site that is not part of the objective stays with its owner")
	return true


## The great gate (or the postern) of the Sanctorum's wall that lies nearest to `near`.
func _gate(gs: GameState, near: Vector2i, great: bool) -> Dictionary:
	var best = null
	for o in objects_of(gs, "penitent_gate" if great else "penitent_postern"):
		if best == null or Hex.distance(o["pos"], near) < Hex.distance(best["pos"], near):
			best = o
	return best


## Chapter 3's wall. Four gates held by the Penitent close the valley: a great gate on each
## side opens the courtyard of the Sanctorum, a postern on each side opens the other
## player's country. The Penitent of a beaten gate follow a Sororitas hero and nobody else.
func the_penitent_gates() -> bool:
	for way in ["own postern", "own great gate", "both great gates"]:
		var gs := start_at(2, "sororitas", "chaos", 25)
		var hero := campaign_hero(gs, 0)
		var home: Vector2i = gs.towns_of(0)[0]["pos"]
		var goal: Vector2i = gs.towns_of(1)[0]["pos"]
		var shrine: Vector2i = objects_of(gs, "sanctorum")[0]["pos"]
		t.check(objects_of(gs, "penitent_gate").size() == 2 and objects_of(gs, "penitent_postern").size() == 2, "the wall has two great gates and two posterns")
		t.check(gs.find_path(hero, goal).is_empty() and gs.find_path(hero, shrine).is_empty(), "on day 1 no way leads to the Sanctorum or to the enemy")
		match way:
			"own postern":
				_purge(_gate(gs, home, false))
				t.check(not gs.find_path(hero, goal).is_empty() and gs.find_path(hero, shrine).is_empty(), "a postern opens the enemy's country, not the Sanctorum")
			"own great gate":
				_purge(_gate(gs, home, true))
				t.check(not gs.find_path(hero, shrine).is_empty() and gs.find_path(hero, goal).is_empty(), "a great gate opens the Sanctorum, not the enemy's country")
			_:
				_purge(_gate(gs, home, true))
				_purge(_gate(gs, goal, true))
				var path := gs.find_path(hero, goal)
				t.check(not path.is_empty() and not path["path"].has(shrine), "with both great gates down the road to the enemy crosses the courtyard, past the shrine")
	var gs2 := start_at(2, "sororitas", "chaos", 26)
	var c: Dictionary = gs2.data["campaign"]
	var aurelia := campaign_hero(gs2, 0)
	var home2: Vector2i = gs2.towns_of(0)[0]["pos"]
	var great := _gate(gs2, home2, true)
	var guards: Array = great["guards"].duplicate(true)
	t.check(guards.size() == 3 and guards[0]["unit"] == "repentia" and _gate(gs2, home2, false)["guards"][0]["count"] < guards[0]["count"], "the Penitent hold the gates, and the great gates more strongly")
	var ev := _story(_win_lair(gs2, aurelia, great))
	t.check(ev.size() == 2 and ev[0]["title"] == "Penitent Gate" and ev[0]["text"].contains("Why should they open for you?"), "the first gate beaten is told")
	t.check(ev.size() == 2 and ev[1]["text"].contains("laid their eviscerators at the Canoness's feet") and ev[1]["text"].contains("Joined Canoness Aurelia: 7 Sisters Repentia, 1 Penitent Engine."), "a quarter of its Penitent follow the Canoness (%s)" % (ev[1]["text"].right(70) if ev.size() == 2 else ""))
	for st in guards:
		var mine: Array = aurelia["army"].filter(func(s): return s["unit"] == st["unit"])
		t.check(mine.size() == (1 if int(st["count"]) >= 4 else 0) and (mine.is_empty() or mine[0]["count"] == int(st["count"]) / 4), "a quarter of the %s march with her" % st["unit"])
	ev = _story(_win_lair(gs2, aurelia, _gate(gs2, home2, false)))
	t.check(ev.size() == 1 and ev[0]["title"] == "Penitent Postern" and ev[0]["text"].contains("More of the mission have come out") and ev[0]["text"].contains("5 Sisters Repentia"), "a postern tells the same story as a gate: no second first telling, and the next line for those who join")
	t.check(not c["objective"]["done"], "beating gates is not the objective")
	gs2.end_turn()
	var vorkan := campaign_hero(gs2, 1)
	ev = _story(_win_lair(gs2, vorkan, _gate(gs2, gs2.towns_of(1)[0]["pos"], false)))
	t.check(ev.size() == 1 and ev[0]["title"] == "Penitent Postern" and ev[0]["text"].contains("I have broken cardinals with less") and ev[0]["text"].contains("She kept the door") and vorkan["army"].size() == 1, "the Penitent follow nobody else, and the other player has his own telling, at whichever gate he beats first")
	t.check(_story(_win_lair(gs2, vorkan, _gate(gs2, gs2.towns_of(1)[0]["pos"], true))).is_empty(), "told once")
	return true


## The place of this kind that lies nearest to `near`.
func _nearest(gs: GameState, type: String, near: Vector2i) -> Dictionary:
	var best = null
	for o in objects_of(gs, type):
		if best == null or Hex.distance(o["pos"], near) < Hex.distance(best["pos"], near):
			best = o
	return best


## The warden's fight as the test decides it, so that these tests depend on no battle dice
## and no balance: the hero's side wins with half its troops or is wiped out, and the hero
## stands or falls. Set Campaign.warden_resolver to it, and clear that afterwards.
func _warden_fight(hero_wins: bool, hero_falls: bool) -> Callable:
	return func(battle: Dictionary) -> Dictionary:
		var mine: Array = battle["defender"]["stacks"].duplicate(true)
		for st in mine:
			st["count"] = int(st["count"]) / 2 if hero_wins else 0
		var its: Array = battle["attacker"]["stacks"].duplicate(true)
		for st in its:
			st["count"] = 0 if hero_wins else int(st["count"])
		return {"winner": "defender" if hero_wins else "attacker", "rounds": 4, "log": [], "events": [],
			"attacker": {"stacks": its, "hero_alive": false, "kills_xp": 0},
			"defender": {"stacks": mine, "hero_alive": not hero_falls, "kills_xp": 900 if hero_wins else 0}}


func _wake(events: Array) -> Array:
	return events.filter(func(e): return e["type"] == "message" and e.get("title", "") == "The Chained One")


## Chapter 4's special rule and story objective. Nobody guards the Great Forge: whoever
## takes it wakes the Chained One, which attacks the hero on it when the owner's next turn
## begins. Beat it and the Forge is lit. Lose, or leave the Forge empty, and it is nobody's
## again, with the Chained One as strong as before.
func the_chained_one() -> bool:
	var gs := start_at(3, "space_marines", "orks", 31)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "cinder_forges" and c["seats"] == [1, 0], "the fourth chapter is The Cinder Forges, and the second player moves first")
	var card := Campaign.chapter_card(gs)
	t.check(card["objective_title"] == "Light the Great Forge" and card["level_cap"] == 15, "the chapter card states the objective and the level cap")
	t.check(card["rule_name"] == "The Chained One" and card["rule_text"].contains("it attacks the hero who stands there"), "and the Chained One's rule as the chapter's special rule")
	t.check(Campaign.warden_alive(c) and c["warden"]["fights"] == 0 and c["warden"]["fell"] == -1, "the Chained One waits")
	for seat in 2:
		t.check(Campaign.take_cards(gs, seat).size() == 1, "seat %d has an opening waiting" % seat)
	var grukk := campaign_hero(gs, 0)
	var varn := campaign_hero(gs, 1)
	var forge: Dictionary = objects_of(gs, "great_forge")[0]
	t.check(forge.get("guards", []).is_empty() and int(forge["owner"]) == -1, "nobody guards the Great Forge itself")
	t.check(str(Campaign.warden_notice(gs, 0)) == str({"text": "The Chained One waits in the Great Forge.", "bad": false}), "the side panel says where it is")
	var rated: Dictionary = Campaign.warden_notice(gs, 0, int(grukk["id"]))
	t.check(rated["text"].begins_with("The Chained One waits in the Great Forge. For Warboss Grukk Skullsmasha, your officers call the fight: "), "and rates the fight for the hero the player has selected (%s)" % rated["text"])
	# The Captain takes the Forge: he reads what he finds, and is told what follows.
	gs.end_turn()
	varn["pos"] = forge["pos"]
	varn["army"] = [{"unit": "tactical_marines", "count": 40}]
	var ev := gs._visit(varn, forge)
	var told := _story(ev)
	t.check(told.size() == 1 and told[0]["title"] == "The Great Forge" and told[0]["text"].contains("HOLD UNTIL RELIEVED") and told[0]["text"].contains("kneels a walker of Dreadnought pattern"), "the first capture is told in the player's own voice, with the Chained One still in its chains")
	var wake := _wake(ev)
	t.check(wake.size() == 1 and wake[0]["text"].begins_with("The Chained One wakes. When your next turn begins it attacks Captain Cassius Varn at the Great Forge.") and wake[0]["text"].ends_with("If no hero of yours stands at the Great Forge then, it is nobody's again."), "taking the Forge wakes it, and the player is told what that means")
	t.check(int(forge["owner"]) == 1 and Campaign.objective_status(gs, 1)["progress"] == "You hold it.", "the Forge is his for now")
	t.check(Campaign.objective_status(gs, 0)["progress"] == "You do not hold it. Red holds it.", "the other player's side panel says who holds it (%s)" % Campaign.objective_status(gs, 0)["progress"])
	t.check(Campaign.warden_notice(gs, 1)["text"].begins_with("The Chained One attacks Captain Cassius Varn when your next turn begins. Your officers call the fight: "), "his own side panel rates the fight for the hero on the Forge")
	t.check(str(Campaign.warden_notice(gs, 0)) == str({"text": "The Chained One attacks Red at the Great Forge when their next turn begins. If they beat it, they complete the story objective.", "bad": true}), "and what is coming and what is at stake, as a warning")
	gs.end_turn()
	var heard := Campaign.take_cards(gs, 0)
	t.check(heard.size() == 1 and heard[0]["title"] == "It wakes" and heard[0]["text"].contains("da tin 'umie's woke up"), "the other player is told in their own voice when their turn begins")
	t.check(heard.size() == 1 and heard[0]["footer"] == "The Chained One attacks Red when their next turn begins. If they beat it, they complete the story objective, unless you take the place from them first.", "with what is at stake")
	# It comes when his turn begins and beats him: he falls, and the Forge is nobody's again.
	Campaign.warden_resolver = _warden_fight(false, true)
	gs.end_turn()
	Campaign.warden_resolver = Callable()
	t.check(not varn["alive"] and int(forge["owner"]) == -1 and Campaign.warden_alive(c) and not c["objective"]["done"], "a beaten hero loses the Forge, and the Chained One waits as before")
	t.check(c["warden"]["fights"] == 1 and c["warden"]["fell"] == 0 and c["players"][0]["deaths"] == 1, "the campaign hero's fall is counted")
	var cards := Campaign.take_cards(gs, 1)
	t.check(cards.size() == 2 and cards[0].has("battle") and cards[0].has("result") and cards[0]["title"] == "The Chained One" and cards[0]["text"] == "The Chained One has come for the Great Forge. It attacks Captain Cassius Varn.", "the fight itself is the first card, for the UI to play")
	t.check(cards.size() == 2 and not cards[1].has("battle") and cards[1]["text"].contains("The company could not hold the hall"), "then his own side tells the defeat")
	t.check(cards.size() == 2 and cards[1]["footer"] == "Captain Cassius Varn has fallen and can be revived for free in a stronghold. The Great Forge is nobody's again, and the Chained One waits there as before.", "and says where that leaves him")
	t.check(not gs.take_news(1).any(func(n): return String(n).contains("Chained One")), "the loser's news does not repeat what the fight and the card have shown")
	t.check(gs.take_news(0).has("The Chained One has beaten Captain Cassius Varn of Red at the Great Forge. The place is nobody's again."), "and so has the other player")
	t.check(Campaign.objective_status(gs, 1)["progress"] == "You do not hold it." and Campaign.warden_notice(gs, 1)["text"] == "The Chained One waits in the Great Forge.", "the side panel is back where it was")
	# The Warboss takes it next. His army wins, and he falls in the last of it.
	gs.end_turn()
	grukk["pos"] = forge["pos"]
	grukk["army"] = [{"unit": "boyz", "count": 100}, {"unit": "nobz", "count": 30}]
	ev = gs._visit(grukk, forge)
	t.check(_story(ev).size() == 1 and _story(ev)[0]["text"].contains("Da tin 'umie's real") and _wake(ev).size() == 1, "whoever comes next finds it waiting, and wakes it again")
	gs.end_turn()
	var heard2 := Campaign.take_cards(gs, 1)
	t.check(heard2.size() == 1 and heard2[0]["title"] == "It wakes" and heard2[0]["text"].contains("The Orks hold the Great Forge"), "the first holder is told in turn")
	var prom: int = gs.player(0)["res"]["prom"]
	Campaign.warden_resolver = _warden_fight(true, true)
	gs.end_turn()
	Campaign.warden_resolver = Callable()
	t.check(not Campaign.warden_alive(c) and c["warden"]["fights"] == 2 and c["warden"]["fell"] == 1, "the Chained One is destroyed")
	t.check(not grukk["alive"] and grukk["army"].is_empty() and c["players"][1]["deaths"] == 1, "the Warboss fell in the fight his army won, and its survivors scatter")
	t.check(int(forge["owner"]) == 0 and c["objective"]["done"] and c["objective"]["by"] == 0 and c["players"][1]["legends"] == ["writ"], "the Forge is still his: the objective is complete and the Legend his")
	t.check(int(gs.daily_income(0)["prom"]) == 2 + 3 and gs.player(0)["res"]["prom"] == prom + 5, "the Legend pays 2 Promethium a day on top of the Forge's 3, from that morning on")
	var won := Campaign.take_cards(gs, 0)
	t.check(won.size() == 2 and won[0].has("battle") and won[1]["title"] == "Light the Great Forge" and won[1]["text"].contains("It got da Boss right at da end") and not won[1]["text"].contains("pulled da lid off"), "the winner reads the victory as it went: the Boss fell")
	t.check(won.size() == 2 and won[1]["footer"] == "Legend gained: Da Big Tap. You receive 2 Promethium every day, in this chapter and every later one.", "with the Legend under it")
	t.check(gs.take_news(0).has("Warboss Grukk Skullsmasha fell in the fight with the Chained One, and without a commander the survivors scatter. Warboss Grukk Skullsmasha can be revived for free in a stronghold."), "the news says what the fight did not show: where that leaves the Warboss")
	t.check(Campaign.warden_notice(gs, 0).is_empty() and Campaign.objective_status(gs, 1)["progress"] == "Completed by Blue.", "nothing waits in the Forge any more")
	gs.end_turn()
	var lost := Campaign.take_cards(gs, 1)
	t.check(lost.size() == 1 and lost[0]["text"].contains("The Orks have taken the Great Forge and destroyed what was chained in it") and lost[0]["footer"] == "Blue has completed the story objective.", "the other player reads their loss")
	# After that the Forge is a site like any other.
	t.check(gs.revive_hero(gs.towns_of(1)[0], varn) == "", "the Captain is revived at home")
	varn["pos"] = forge["pos"]
	ev = gs._visit(varn, forge)
	t.check(int(forge["owner"]) == 1 and _story(ev).is_empty() and _wake(ev).is_empty(), "once it is destroyed, taking the Forge wakes nothing")
	gs.end_turn()
	gs.end_turn()
	t.check(varn["alive"] and int(forge["owner"]) == 1 and c["warden"]["fights"] == 2, "and nothing attacks its holder")

	# A hero who walks off leaves the Forge to it. One who stays and wins reads how it ended.
	var gs2 := start_at(3, "sororitas", "chaos", 32)
	var c2: Dictionary = gs2.data["campaign"]
	var vorkan := campaign_hero(gs2, 0)
	var aurelia := campaign_hero(gs2, 1)
	var forge2: Dictionary = objects_of(gs2, "great_forge")[0]
	for seat in 2:
		Campaign.take_cards(gs2, seat)
	gs2.end_turn()
	var camp: Vector2i = aurelia["pos"]
	aurelia["pos"] = forge2["pos"]
	t.check(_story(gs2._visit(aurelia, forge2))[0]["text"].contains("it is awake"), "the Canoness finds it in its chains")
	aurelia["pos"] = camp
	t.check(str(Campaign.warden_notice(gs2, 1)) == str({"text": "No hero stands at the Great Forge: the Chained One takes it back when your next turn begins.", "bad": true}), "a Forge without a hero on it is flagged in the side panel")
	gs2.end_turn()
	var woke := Campaign.take_cards(gs2, 0)
	t.check(woke.size() == 1 and woke[0]["text"].contains("the thing in it has woken") and woke[0]["text"].contains("My lord stood listening"), "the Chaos player hears it wake, with the paragraph for a Lord who is still a man")
	gs2.end_turn()
	t.check(int(forge2["owner"]) == -1 and Campaign.warden_alive(c2) and c2["warden"]["fights"] == 0 and aurelia["alive"], "with no hero on the Forge the Chained One takes it back without a fight")
	t.check(gs2.take_news(1).any(func(n): return String(n).begins_with("No hero stood at the Great Forge when the Chained One came.")) and Campaign.take_cards(gs2, 1).is_empty(), "and its owner is told")
	aurelia["pos"] = forge2["pos"]
	aurelia["army"] = [{"unit": "battle_sisters", "count": 200}]
	ev = gs2._visit(aurelia, forge2)
	t.check(_story(ev).is_empty() and _wake(ev).size() == 1, "coming back, she is told the place once and warned every time")
	var xp: int = aurelia["xp"]
	gs2.end_turn()
	t.check(Campaign.take_cards(gs2, 0).is_empty(), "the other player is not told twice")
	Campaign.warden_resolver = _warden_fight(true, false)
	gs2.end_turn()
	Campaign.warden_resolver = Callable()
	t.check(aurelia["alive"] and str(aurelia["army"]) == str([{"unit": "battle_sisters", "count": 100}]) and aurelia["xp"] == xp + 900 and c2["warden"]["fell"] == -1, "a hero who wins keeps the survivors and gains the experience")
	t.check(c2["objective"]["done"] and c2["players"][0]["legends"] == ["boots", "hymn", "hand", "writ"] and not Campaign.warden_alive(c2), "and has lit the Great Forge")
	t.check(gs2.take_news(1).is_empty(), "her news is empty: the fight was shown to her")
	var won2 := Campaign.take_cards(gs2, 1)
	t.check(won2.size() == 2 and won2[1]["text"].contains("laid her hand on the plate") and not won2[1]["text"].contains("carried from the hall on a shield"), "she reads the ending for a Canoness who stood")
	t.check(won2.size() == 2 and won2[1]["text"].contains("She had the Penitent brought into the hall") and won2[1]["text"].contains("a combat blade of the Astartes"), "with the paragraphs for the Legend she holds and for this enemy")
	t.check(won2.size() == 2 and won2[1]["footer"].begins_with("Legend gained: The Forge Writ."), "and the Legend by her own faction's name")
	gs2.end_turn()
	var lost2 := Campaign.take_cards(gs2, 0)
	t.check(lost2.size() == 1 and lost2[0]["text"].contains("I have burned it") and lost2[0]["text"].contains("He said that he had not meant them"), "the Chaos player reads the loss")
	aurelia["pos"] = camp
	vorkan["pos"] = forge2["pos"]
	ev = gs2._visit(vorkan, forge2)
	t.check(_story(ev).size() == 1 and _story(ev)[0]["text"].contains("The thing itself lies before the hearth, dead") and _story(ev)[0]["text"].contains("It was relieved, then.") and _wake(ev).is_empty(), "whoever takes the Forge first after that finds the wreck")

	# Only the campaign hero's fall is told and counted, and the real battle rules decide.
	var gs3 := start_at(3, "orks", "space_marines", 33)
	var c3: Dictionary = gs3.data["campaign"]
	var varn3 := campaign_hero(gs3, 0)
	var forge3: Dictionary = objects_of(gs3, "great_forge")[0]
	var town3: Dictionary = gs3.towns_of(0)[0]
	Campaign.take_cards(gs3, 0)
	varn3["pos"] = forge3["pos"] + Vector2i(-1, 0)
	gs3.player(0)["res"]["req"] = 20000
	t.check(gs3.hire_hero(town3, "librarian") == "", "a Librarian is hired")
	var ezekar: Dictionary = gs3.heroes_of(0)[-1]
	ezekar["pos"] = forge3["pos"]
	gs3._visit(ezekar, forge3)
	gs3.end_turn()
	Campaign.warden_resolver = _warden_fight(false, true)
	gs3.end_turn()
	Campaign.warden_resolver = Callable()
	var cards3 := Campaign.take_cards(gs3, 0)
	t.check(not ezekar["alive"] and int(forge3["owner"]) == -1 and cards3.size() == 1 and cards3[0].has("battle"), "another hero's defeat is shown as a fight, and the story does not tell it of the campaign hero")
	t.check(c3["players"][1]["deaths"] == 0 and c3["warden"]["fell"] == -1 and c3["warden"]["fights"] == 1, "nor is it counted as his fall")
	t.check(gs3.take_news(0).has("Librarian Ezekar has fallen and can be revived for free in a stronghold. The Great Forge is nobody's again, and the Chained One waits there as before."), "the news says where that leaves him, since no card does")
	var fought: int = gs3.data["battles"]
	varn3["pos"] = forge3["pos"]
	varn3["army"] = []
	gs3._visit(varn3, forge3)
	var alone := Campaign.warden_forecast(gs3, varn3)
	t.check(alone["odds"] == 0.0 and alone["word"] == "Deadly" and Campaign.warden_notice(gs3, 0)["bad"], "a hero alone is told that the fight is deadly")
	t.check(gs3.data["battles"] == fought, "a forecast is not a battle")
	gs3.end_turn()
	gs3.end_turn()
	t.check(not varn3["alive"] and int(forge3["owner"]) == -1 and Campaign.warden_alive(c3) and c3["players"][1]["deaths"] == 1 and c3["warden"]["fell"] == 1, "and by the battle rules a hero alone falls")
	t.check(Campaign.take_cards(gs3, 0).size() == 2, "this time his side tells it")
	t.check(gs3.revive_hero(town3, varn3) == "", "he is revived")
	varn3["pos"] = forge3["pos"]
	varn3["army"] = [{"unit": "terminators", "count": 3000}]
	gs3._visit(varn3, forge3)
	# Whether a hero of level 1 lives through it is a matter of balance, and not tested here.
	var strong := Campaign.warden_forecast(gs3, varn3)
	t.check(strong["losses"] < 0.5 and strong["odds"] >= alone["odds"], "a great army is forecast to lose little of itself (%.2f)" % strong["losses"])
	gs3.end_turn()
	gs3.end_turn()
	t.check(not Campaign.warden_alive(c3) and c3["objective"]["done"] and c3["objective"]["by"] == 0, "and by the battle rules a great army destroys the Chained One")
	t.check((c3["warden"]["fell"] == 1) == (not varn3["alive"]) and c3["players"][1]["deaths"] == (1 if varn3["alive"] else 2), "whether the Captain fell in it is noted for the story")
	t.check(Campaign.take_cards(gs3, 0)[-1]["text"].contains("Brother, you are relieved. The post is ours."), "either way his brother is relieved")
	return true


## Chapter 4's walls. Each stronghold stands in a compound with two gates, and the Great
## Forge in a hall with a door on each side. A quarter of the Turned at a gate or a door
## follow a Chaos Lord who beats them, and a quarter of the Feral Orks of a scrap gate
## follow a Warboss.
func the_forge_doors() -> bool:
	var gs := start_at(3, "chaos", "orks", 34)
	var vorkan := campaign_hero(gs, 1)
	var home: Vector2i = gs.towns_of(1)[0]["pos"]
	var enemy: Vector2i = gs.towns_of(0)[0]["pos"]
	var forge: Vector2i = objects_of(gs, "great_forge")[0]["pos"]
	t.check(objects_of(gs, "works_gate").size() == 2 and objects_of(gs, "scrap_gate").size() == 2 and objects_of(gs, "forge_door").size() == 2, "each compound has two gates, and the hall of the Forge two doors")
	t.check(gs.find_path(vorkan, forge).is_empty() and gs.find_path(vorkan, enemy).is_empty(), "on day 1 no way leads to the Great Forge or to the enemy")
	var door := _nearest(gs, "forge_door", home)
	t.check(gs.find_path(vorkan, door["pos"]).is_empty(), "nor to a door of the hall")
	_purge(_nearest(gs, "works_gate", home))
	t.check(not gs.find_path(vorkan, door["pos"]).is_empty() and gs.find_path(vorkan, forge).is_empty() and gs.find_path(vorkan, enemy).is_empty(), "the works gate opens the floor of the manufactorum: the doors can be reached, the hall and the enemy's compound cannot")
	_purge(door)
	t.check(not gs.find_path(vorkan, forge).is_empty() and gs.find_path(vorkan, enemy).is_empty(), "a door opens the hall")
	_purge(_nearest(gs, "works_gate", enemy))
	var path := gs.find_path(vorkan, enemy)
	t.check(not path.is_empty() and not path["path"].has(forge), "the enemy's own gate opens their compound")
	var gs1 := start_at(3, "chaos", "orks", 34)
	var v1 := campaign_hero(gs1, 1)
	_purge(_nearest(gs1, "scrap_gate", home))
	t.check(gs1.find_path(v1, enemy).is_empty() and gs1.find_path(v1, forge).is_empty() and not gs1.find_path(v1, _nearest(gs1, "works_gate", enemy)["pos"]).is_empty(), "the side gate leads round by the yard to the enemy's works gate, and no further")
	var ork1 := campaign_hero(gs1, 0)
	var told := _story(_win_lair(gs1, ork1, objects_of(gs1, "forge_door")[0]))
	t.check(told.size() == 1 and told[0]["title"] == "Forge Door" and told[0]["text"].contains("Da 'umie said: orders") and not ork1["army"].any(func(s): return s["unit"] == "cultists"), "the keepers of a door follow no Warboss, and he has his own telling of them")

	var gs2 := start_at(3, "chaos", "orks", 35)
	var c: Dictionary = gs2.data["campaign"]
	var grukk := campaign_hero(gs2, 0)
	var lord := campaign_hero(gs2, 1)
	var doors := objects_of(gs2, "forge_door")
	t.check(doors[0]["guards"].size() == 4 and str(doors[0]["guards"]) == str(doors[1]["guards"]), "both doors are kept alike")
	var ev := _story(_win_lair(gs2, lord, doors[0]))
	t.check(ev.size() == 2 and ev[0]["title"] == "Forge Door" and ev[0]["text"].contains("the best-made cult") and ev[0]["text"].contains("The same iron."), "the first door beaten is told")
	t.check(ev.size() == 2 and ev[1]["text"].contains("whether the order still stands") and ev[1]["text"].contains("Joined Chaos Lord Vorkan the Unbound: 17 Cultists, 4 Chaos Space Marines, 1 Havoc, 1 Possessed."), "a quarter of its keepers follow the Chaos Lord (%s)" % (ev[1]["text"].right(90) if ev.size() == 2 else ""))
	ev = _story(_win_lair(gs2, lord, doors[1]))
	t.check(ev.size() == 1 and ev[0]["text"].contains("More of the door-keepers") and ev[0]["text"].contains("he always remembers to tell them"), "the second door is not told again, and those who join have their next line")
	ev = _story(_win_lair(gs2, lord, objects_of(gs2, "works_gate")[0]))
	t.check(ev.size() == 1 and ev[0]["title"] == "Works Gate" and ev[0]["text"].contains("The garrison's deserters have been praying") and ev[0]["text"].contains("17 Cultists, 4 Chaos Space Marines, 1 Havoc."), "a works gate tells the story of the Turned, and a quarter of it joins")
	t.check(_story(_win_lair(gs2, lord, objects_of(gs2, "scrap_gate")[0])).is_empty() and not lord["army"].any(func(s): return s["unit"] == "gretchin"), "Feral Orks follow no Chaos Lord")
	ev = _story(_win_lair(gs2, grukk, objects_of(gs2, "scrap_gate")[1]))
	t.check(ev.size() == 1 and ev[0]["title"] == "Scrap Gate" and ev[0]["text"].contains("Joined Warboss Grukk Skullsmasha: 17 Gretchin, 7 Boyz, 1 Nobz."), "a quarter of a scrap gate joins a Warboss (%s)" % (ev[0]["text"].right(70) if ev.size() == 1 else ""))
	t.check(_story(_win_lair(gs2, grukk, objects_of(gs2, "works_gate")[1])).is_empty() and not grukk["army"].any(func(s): return s["unit"] == "cultists"), "the Turned follow no Warboss")
	t.check(not c["objective"]["done"] and Campaign.warden_alive(c), "beating doors is not the objective")
	return true


## An assault that fails with loss on both sides: the attacker is wiped out and the hero
## falls, and the guard is left with half of each kind of its troops, so that a test can
## see whether it mends.
func _thrown_back(battle: Dictionary) -> Dictionary:
	var result := _decided(battle, false)
	for st in result["defender"]["stacks"]:
		st["count"] = int(st["count"]) / 2
	return result


func _assault(gs: GameState, hero: Dictionary, obj: Dictionary, result_of: Callable) -> Array:
	hero["alive"] = true
	hero["army"] = [{"unit": GameData.factions[gs.player(int(hero["owner"]))["faction"]]["units"][0], "count": 30}]
	var battle := gs._lair_battle(hero, obj)
	return gs.finish_battle(battle, result_of.call(battle))


func _plain(events: Array, title: String) -> Array:
	return events.filter(func(e): return e["type"] == "message" and not e.get("story", false) and e.get("title", "") == title)


## Chapter 5's story objective: take the stair of the Sanctum from its guns and the
## Ancient. A failed assault leaves the stair's guard whole again, and the first one in
## which a player's campaign hero falls is told by that player's narrator.
func the_sleeping_ancient() -> bool:
	var gs := start_at(4, "space_marines", "orks", 41)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "sleeping_ancient" and c["seats"] == [0, 1], "the fifth chapter is The Sleeping Ancient, and the first player moves first again")
	var card := Campaign.chapter_card(gs)
	t.check(card["objective_title"] == "Take the stair" and card["legend"] == "The Ancient" and card["level_cap"] == 18 and card["rule_name"] == "", "the chapter card states the objective, the Legend and the level cap")
	t.check(card["objective_text"].contains("after a failed assault the stair's guard is whole again"), "and that the stair must be taken in one fight")
	var status := Campaign.objective_status(gs, 0)
	t.check(status["progress"] == "Not yet beaten." and status["places"].size() == 1 and status["places"][0]["name"] == "Sanctum Stair", "the side panel can point at the stair")
	for seat in 2:
		t.check(gs.player(seat)["explored"].has(status["places"][0]["pos"]), "both players know where the stair is")
		t.check(Campaign.take_cards(gs, seat).size() == 1, "seat %d has an opening waiting" % seat)
	var stair: Dictionary = objects_of(gs, "sanctum_stair")[0]
	var full: Array = stair["guards"].duplicate(true)
	t.check(full.size() == 3 and full[2]["unit"] == "ancient_at_stair" and int(full[2]["count"]) == 1 and str(stair["guards_full"]) == str(full), "the stair is held by two kinds of guns and by the Ancient himself")
	var varn := campaign_hero(gs, 0)
	var grukk := campaign_hero(gs, 1)

	# The Captain's first assault fails: his narrator tells it, and the guard is whole again.
	var ev := _assault(gs, varn, stair, _thrown_back)
	var told := _story(ev)
	t.check(not varn["alive"] and c["players"][0]["deaths"] == 1 and not stair["cleared"], "the Captain falls on the stair, and it stands")
	t.check(str(stair["guards"]) == str(full), "after a failed assault the stair's guard is whole again (%s)" % str(stair["guards"]))
	t.check(told.size() == 1 and told[0]["title"] == "The Stair of the Sanctum" and told[0]["text"].contains("No brother fired on the sarcophagus"), "the first failed assault is told in the player's own voice")
	t.check(told.size() == 1 and told[0]["text"].ends_with("[color=#d4a64a]The guard of the Sanctum Stair is whole again.[/color]") and _plain(ev, "Sanctum Stair").is_empty(), "with what it means under it, said once")
	t.check(Campaign.journal_of(gs, 0)[-1]["title"] == "The Stair of the Sanctum" and not c["objective"]["done"], "it is kept in the chronicle, and the objective is still open")
	# His second: the story is not told twice, but the player is still told that the guard mended.
	ev = _assault(gs, varn, stair, _thrown_back)
	t.check(_story(ev).is_empty() and _plain(ev, "Sanctum Stair").size() == 1 and _plain(ev, "Sanctum Stair")[0]["text"] == "The guard of the Sanctum Stair is whole again.", "a later failure is said in a line")
	t.check(str(stair["guards"]) == str(full) and c["players"][0]["deaths"] == 2, "and the guard mends every time")
	# Another hero's failure is nobody's story.
	varn["pos"] = Vector2i(0, 0)
	gs.player(0)["res"]["req"] = 20000
	t.check(gs.hire_hero(gs.towns_of(0)[0], "librarian") == "", "a Librarian is hired")
	var ezekar: Dictionary = gs.heroes_of(0)[-1]
	c["seen"].erase("repulsed:0:sanctum_stair")
	ev = _assault(gs, ezekar, stair, _thrown_back)
	t.check(_story(ev).is_empty() and _plain(ev, "Sanctum Stair").size() == 1 and not c["seen"].has("repulsed:0:sanctum_stair") and c["players"][0]["deaths"] == 2, "the story of the stair is told of the campaign hero only")
	# An ordinary guard keeps its losses, as in any other game.
	var gallery := _nearest(gs, "gun_gallery", gs.towns_of(0)[0]["pos"])
	var guns: int = gallery["guards"][0]["count"]
	ev = _assault(gs, varn, gallery, _thrown_back)
	t.check(not gallery.has("guards_full") and int(gallery["guards"][0]["count"]) == guns / 2 and _story(ev).is_empty() and _plain(ev, "Gun Gallery").is_empty(), "a gun gallery does not mend, and has no story of a failure")
	# The Warboss tries next, and reads his own telling.
	gs.end_turn()
	ev = _assault(gs, grukk, stair, _thrown_back)
	told = _story(ev)
	t.check(told.size() == 1 and told[0]["text"].contains("da Tin Boss frew us back up 'em") and told[0]["text"].contains("The guard of the Sanctum Stair is whole again."), "each player's first failure is told in their own voice")
	t.check(str(stair["guards"]) == str(full) and c["players"][1]["deaths"] == 1, "and the stair is whole for whoever comes next")

	# The Captain takes the stair: the objective is his, and the Ancient joins his army.
	gs.end_turn()
	varn["alive"] = true
	told = _story(_win_lair(gs, varn, stair))
	t.check(stair["cleared"] and c["objective"]["done"] and c["objective"]["by"] == 0 and c["objective"]["fell"] == -1 and c["players"][0]["legends"][-1] == "ancient", "beating the stair's guard completes the objective and gives the Legend")
	t.check(told.size() == 1 and told[0]["title"] == "Take the stair" and told[0]["text"].contains("The stair is yours, Captain") and not told[0]["text"].contains("struck down on the stair"), "the victory is told as it went: the Captain stood")
	t.check(told.size() == 1 and told[0]["text"].contains("Take me up to him, Captain") and told[0]["text"].contains("with the seal-key that Sergeant Hael carried to the Sanctorum") and told[0]["text"].contains("Then I am not late."),
		"and by what went before: nobody lit the Great Forge, he holds the key, and the enemy are Orks")
	t.check(told.size() == 1 and told[0]["text"].contains("Legend gained: Brother Ancient Thaddeon.") and told[0]["text"].ends_with("Brother Ancient Thaddeon has joined the army of Captain Cassius Varn.[/color]"), "with the Legend under it, and where the Ancient now stands")
	var mine: Array = varn["army"].filter(func(st): return st["unit"] == "ancient")
	t.check(mine.size() == 1 and int(mine[0]["count"]) == 1 and varn["army"].size() == 2, "the Ancient is one unit in his army")
	t.check(Campaign.legends_of(gs, 0).any(func(l): return l["name"] == "Brother Ancient Thaddeon") and Campaign.objective_status(gs, 1)["progress"] == "Completed by Red.", "the side panel shows the Legend, and who took the stair")
	gs.end_turn()
	var lost := Campaign.take_cards(gs, 1)
	t.check(lost.size() == 1 and lost[0]["title"] == "Take the stair" and lost[0]["text"].contains("now da Tin Boss is deirs") and lost[0]["footer"] == "Red has completed the story objective.", "the other player reads their loss in their own voice")
	return true


## Chapter 5's Legend is a unit. It goes to the hero who took the stair, or to a garrison
## when that army is full or its hero fell, or it is owed until there is room; and it joins
## again when a later chapter begins.
func the_ancient_joins() -> bool:
	t.check(Campaign.legend_unit("ancient", "space_marines") == "ancient" and Campaign.legend_unit("ancient", "sororitas") == "ancient" and Campaign.legend_unit("ancient", "orks") == "ancient_ork" and Campaign.legend_unit("ancient", "chaos") == "ancient_chaos",
		"the Ancient is a unit, and the Orks and Chaos have their own")
	t.check(Campaign.legend_unit("boots", "orks") == "" and Campaign.legend_effects("ancient", "orks").is_empty(), "other Legends are no units, and this one has no other effect")
	t.check(GameData.unit("ancient_ork")["name"] == "Da Tin Boss" and GameData.unit("ancient_chaos")["name"] == "The Unsleeping" and Campaign.legend_name("ancient", "sororitas") == "The Warden of the Seed", "each faction names him its own way")
	for id in ["ancient_ork", "ancient_chaos"]:
		for key in ["attack", "defense", "hp", "damage", "speed", "ranged"]:
			t.check(str(GameData.unit(id)[key]) == str(GameData.unit("ancient")[key]), "%s has the same %s whoever leads him" % [id, key])

	# An army with no room: he waits in the garrison of a stronghold.
	var gs := start_at(4, "orks", "sororitas", 42)
	var c: Dictionary = gs.data["campaign"]
	gs.end_turn()
	var aurelia := campaign_hero(gs, 1)
	aurelia["army"] = ["battle_sisters", "seraphim", "retributors", "exorcist", "repentia", "penitent_engine"].map(func(u): return {"unit": u, "count": 20})
	var battle := gs._lair_battle(aurelia, objects_of(gs, "sanctum_stair")[0])
	var told := _story(gs.finish_battle(battle, _decided(battle, true)))
	var town: Dictionary = gs.towns_of(1)[0]
	t.check(told.size() == 1 and told[0]["text"].contains("Where the seed goes, I go.") and told[0]["text"].contains("Legend gained: The Warden of the Seed."), "the Canoness takes the stair, and reads her own telling")
	t.check(told.size() == 1 and told[0]["text"].ends_with("Brother Ancient Thaddeon waits in the garrison of the Convent Fortress: the army has no room for another kind of troops.[/color]"), "her army is full, so she is told where he waits (%s)" % (told[0]["text"].right(120) if told.size() == 1 else ""))
	t.check(aurelia["army"].size() == 6 and str(town["garrison"]) == str([{"unit": "ancient", "count": 1}]) and c["owed"].is_empty(), "he is in the garrison")

	# The hero fell in the fight that her army won: he waits in a garrison too, and the story says how it went.
	var gs2 := start_at(4, "chaos", "sororitas", 43)
	var c2: Dictionary = gs2.data["campaign"]
	var vorkan := campaign_hero(gs2, 0)
	vorkan["army"] = [{"unit": "chaos_marines", "count": 200}]
	battle = gs2._lair_battle(vorkan, objects_of(gs2, "sanctum_stair")[0])
	var result := _decided(battle, true)
	result["attacker"]["hero_alive"] = false
	told = _story(gs2.finish_battle(battle, result))
	t.check(not vorkan["alive"] and c2["objective"]["done"] and c2["objective"]["fell"] == 0 and c2["players"][0]["deaths"] == 1, "a hero who falls in the fight that takes the stair has still taken it")
	t.check(Campaign.conditions_hold(c2, 0, {"fell": true}) and Campaign.conditions_hold(c2, 1, {"fell": false}), "and the texts know who fell")
	t.check(told.size() == 1 and told[0]["text"].contains("The engine's last shot was for my lord, and my lord lives") and not told[0]["text"].contains("closed the rivets with his own hands"), "the victory is told as it went: the Lord fell")
	t.check(told.size() == 1 and told[0]["text"].ends_with("The Unsleeping waits in the garrison of the Dark Citadel: there is no hero to lead it.[/color]") and str(gs2.towns_of(0)[0]["garrison"]) == str([{"unit": "ancient_chaos", "count": 1}]), "with no hero to lead him, the Ancient waits in a garrison")

	# No room anywhere: he is owed, and joins when a turn of that player begins with room.
	var gs3 := start_at(4, "orks", "space_marines", 44)
	var c3: Dictionary = gs3.data["campaign"]
	var grukk := campaign_hero(gs3, 0)
	var six := func() -> Array: return ["gretchin", "boyz", "nobz", "deff_dread", "stormboyz", "burna_boyz"].map(func(u): return {"unit": u, "count": 20})
	grukk["army"] = six.call()
	gs3.towns_of(0)[0]["garrison"] = six.call()
	battle = gs3._lair_battle(grukk, objects_of(gs3, "sanctum_stair")[0])
	told = _story(gs3.finish_battle(battle, _decided(battle, true)))
	t.check(told.size() == 1 and told[0]["text"].ends_with("Neither an army nor a garrison of yours has room for another kind of troops. Da Tin Boss joins as soon as there is a place.[/color]"), "with no room in the army or the garrison, the player is told that he is owed")
	t.check(str(c3["owed"]) == str([[0, "ancient"]]) and c3["players"][0]["legends"].has("ancient") and not grukk["army"].any(func(st): return st["unit"] == "ancient_ork"), "the Legend is theirs all the same")
	gs3.end_turn()
	gs3.end_turn()
	t.check(str(c3["owed"]) == str([[0, "ancient"]]) and not gs3.take_news(0).any(func(n): return String(n).contains("Tin Boss")), "while there is no room he stays owed, and nothing is said")
	grukk["army"].pop_back()
	gs3.end_turn()
	t.check(c3["owed"].size() == 1, "the other player's turn changes nothing")
	gs3.end_turn()
	t.check(c3["owed"].is_empty() and grukk["army"].any(func(st): return st["unit"] == "ancient_ork" and int(st["count"]) == 1), "once there is a place he joins, when that player's turn begins")
	t.check(gs3.take_news(0).has("Da Tin Boss has joined the army of Warboss Grukk Skullsmasha."), "and the news says so")

	# He joins again when a later chapter begins, even if he was destroyed in the last one.
	var gs4 := start_at(3, "space_marines", "chaos", 45)
	var c4: Dictionary = gs4.data["campaign"]
	c4["players"][1]["legends"].append("ancient")
	Campaign.chapter_finished(gs4, Campaign.seat_of(c4, 0))
	var gs5 := Campaign.next_chapter(c4, 46)
	var c5: Dictionary = gs5.data["campaign"]
	var lord := campaign_hero(gs5, Campaign.seat_of(c5, 1))
	var escort := Campaign.escort_of("chaos", Campaign.chapter_def(c5))
	t.check(lord["army"].size() == escort.size() + 1 and lord["army"][-1]["unit"] == "ancient_chaos" and int(lord["army"][-1]["count"]) == 1, "a Legend that is a unit starts the next chapter in its holder's army, beside the escort")
	t.check(not campaign_hero(gs5, Campaign.seat_of(c5, 0))["army"].any(func(st): return String(st["unit"]).begins_with("ancient")) and c5["owed"].is_empty(), "and in nobody else's")
	return true


## Chapter 5's ways. Each stronghold stands in a hall with three ways out: a gun gallery
## (to the vestibule of the Sanctum), a sluice gate (to its own cistern) and a tribe of Feral
## Orks (to the low road). A quarter of the keepers of a sluice follow a Chaos Lord who beats
## them, and a quarter of a sump tribe follow a Warboss.
func the_under_hive() -> bool:
	var gs := start_at(4, "chaos", "orks", 47)
	var c: Dictionary = gs.data["campaign"]
	var vorkan := campaign_hero(gs, 0)
	var home: Vector2i = gs.towns_of(0)[0]["pos"]
	var enemy: Vector2i = gs.towns_of(1)[0]["pos"]
	var stair: Vector2i = objects_of(gs, "sanctum_stair")[0]["pos"]
	var post: Dictionary = objects_of(gs, "sergeants_post")[0]
	var slabs: Dictionary = objects_of(gs, "hall_of_slabs")[0]
	t.check(objects_of(gs, "gun_gallery").size() == 2 and objects_of(gs, "sluice_gate").size() == 2 and objects_of(gs, "sump_tribe").size() == 2, "each hall has a gallery, a sluice gate and a tribe")
	t.check(gs.find_path(vorkan, stair).is_empty() and gs.find_path(vorkan, enemy).is_empty() and gs.find_path(vorkan, post["pos"]).is_empty(), "on day 1 no way leads to the stair, to its two halls or to the enemy")
	var gallery := _nearest(gs, "gun_gallery", home)
	t.check(not gs.find_path(vorkan, gallery["pos"]).is_empty() and not gs.find_path(vorkan, _nearest(gs, "sluice_gate", home)["pos"]).is_empty() and not gs.find_path(vorkan, _nearest(gs, "sump_tribe", home)["pos"]).is_empty(), "a hall's three ways out can all be reached from its stronghold")
	_purge(gallery)
	t.check(not gs.find_path(vorkan, stair).is_empty() and not gs.find_path(vorkan, post["pos"]).is_empty() and not gs.find_path(vorkan, slabs["pos"]).is_empty(), "the gallery opens the vestibule: the stair, the Sergeant's Post and the Hall of Slabs")
	t.check(gs.find_path(vorkan, enemy).is_empty(), "but not the enemy's hall, whose own gallery still stands")
	_purge(_nearest(gs, "gun_gallery", enemy))
	var path := gs.find_path(vorkan, enemy)
	t.check(not path.is_empty() and not path["path"].has(stair), "with both galleries down, the way to the enemy leads through the vestibule and past the stair")
	# The other two ways: up by the cistern and round by the low road.
	var gs1 := start_at(4, "chaos", "orks", 47)
	var v1 := campaign_hero(gs1, 0)
	var far_tribe := _nearest(gs1, "sump_tribe", enemy)
	_purge(_nearest(gs1, "sluice_gate", home))
	t.check(not gs1.find_path(v1, far_tribe["pos"]).is_empty() and gs1.find_path(v1, enemy).is_empty() and gs1.find_path(v1, stair).is_empty(), "its sluice gate opens a hall's cistern and the low road, as far as the tribe before the enemy's hall")
	_purge(far_tribe)
	t.check(not gs1.find_path(v1, enemy).is_empty(), "and that tribe is the enemy's back door")
	var gs2 := start_at(4, "chaos", "orks", 47)
	var v2 := campaign_hero(gs2, 0)
	var far_sluice := _nearest(gs2, "sluice_gate", enemy)
	_purge(_nearest(gs2, "sump_tribe", home))
	t.check(not gs2.find_path(v2, far_sluice["pos"]).is_empty() and gs2.find_path(v2, enemy).is_empty(), "a hall's own tribe opens the low road to the enemy's cistern, as far as their sluice gate")
	_purge(far_sluice)
	t.check(not gs2.find_path(v2, enemy).is_empty(), "which is their other back door")

	# What the Chaos Lord finds on the way.
	var told := _story(_win_lair(gs, vorkan, objects_of(gs, "gun_gallery")[0]))
	t.check(told.size() == 1 and told[0]["title"] == "Gun Gallery" and told[0]["text"].contains("would not ask a machine's leave to enter his own guardroom"), "the first gallery broken is told")
	t.check(_story(_win_lair(gs, vorkan, objects_of(gs, "gun_gallery")[1])).is_empty() and not vorkan["army"].any(func(st): return st["unit"] == "sentry_guns"), "the second is not, and guns follow nobody")
	var sluices := objects_of(gs, "sluice_gate")
	told = _story(_win_lair(gs, vorkan, sluices[0]))
	t.check(told.size() == 2 and told[0]["title"] == "Sluice Gate" and told[0]["text"].contains("They kept his place at the fire"), "the first sluice gate beaten is told")
	t.check(told.size() == 2 and told[1]["text"].contains("the range of the guns") and told[1]["text"].contains("Joined Chaos Lord Vorkan the Unbound: 20 Cultists, 4 Chaos Space Marines, 1 Havoc."), "and a quarter of its keepers follow the Chaos Lord (%s)" % (told[1]["text"].right(80) if told.size() == 2 else ""))
	told = _story(_win_lair(gs, vorkan, sluices[1]))
	t.check(told.size() == 1 and told[0]["text"].contains("by what right he claims the vault"), "the second is not told again, and those who join have their next line")
	told = _story(_win_lair(gs, vorkan, objects_of(gs, "sump_tribe")[0]))
	t.check(told.size() == 1 and told[0]["title"] == "Sump Tribe" and told[0]["text"].contains("an effigy of the engine below") and not vorkan["army"].any(func(st): return st["unit"] == "gretchin"), "Feral Orks follow no Chaos Lord, and he has his own telling of their idol")
	vorkan["pos"] = post["pos"]
	told = _story(gs._visit(vorkan, post))
	t.check(told.size() == 1 and told[0]["title"] == "The Sergeant's Post" and told[0]["text"].contains("It was entered.") and told[0]["text"].contains("the first thing that had asked him anything at all"), "at the Sergeant's Post the Lord says why he went, and what found him")
	t.check(int(post["owner"]) == 0 and int(gs.daily_income(0)["relics"]) >= 1, "and the post is his, with its Relic a day")
	vorkan["pos"] = slabs["pos"]
	told = _story(gs._visit(vorkan, slabs))
	t.check(told.size() == 1 and told[0]["title"] == "The Hall of Slabs" and told[0]["text"].contains("ninety-eight") and told[0]["text"].contains("One a year, until there were none left to cut."), "in the Hall of Slabs he names the dead")
	t.check(not c["objective"]["done"], "none of that is the objective")

	# The other player has their own telling of each, and their own followers.
	gs.end_turn()
	var grukk := campaign_hero(gs, 1)
	grukk["pos"] = post["pos"]
	told = _story(gs._visit(grukk, post))
	t.check(told.size() == 1 and told[0]["text"].contains("Da Meks sez it's countin'") and int(post["owner"]) == 1, "a place taken from the other player is still told to the one who takes it")
	post["owner"] = -1
	t.check(_story(gs._visit(grukk, post)).is_empty(), "once")
	var gs3 := start_at(4, "chaos", "orks", 48)
	var g3 := campaign_hero(gs3, 1)
	told = _story(_win_lair(gs3, g3, objects_of(gs3, "sump_tribe")[0]))
	t.check(told.size() == 2 and told[0]["text"].contains("a Tin Boss of dere own") and told[1]["text"].contains("Joined Warboss Grukk Skullsmasha: 22 Gretchin, 10 Boyz, 2 Nobz."), "a quarter of a sump tribe joins a Warboss (%s)" % (told[1]["text"].right(70) if told.size() == 2 else ""))
	told = _story(_win_lair(gs3, g3, objects_of(gs3, "sluice_gate")[0]))
	t.check(told.size() == 1 and told[0]["text"].contains("spiky beakies") and not g3["army"].any(func(st): return st["unit"] == "cultists"), "the keepers of a sluice follow no Warboss")

	# Day 3: the Ancient's challenge, as each side hears it.
	var gs4 := start_at(4, "chaos", "orks", 49)
	for seat in 2:
		Campaign.take_cards(gs4, seat)
	play_to(gs4, 2, 1)
	t.check(Campaign.take_cards(gs4, 0).is_empty() and Campaign.take_cards(gs4, 1).is_empty(), "nothing is heard before the third day")
	play_to(gs4, 3, 0)
	var heard := Campaign.take_cards(gs4, 0)
	t.check(heard.size() == 1 and heard[0]["title"] == "The challenge" and heard[0]["text"].contains("The stair is held. Who comes?") and heard[0]["text"].contains("Word accepted. Present the key."), "on the third day the Chaos player hears the challenge, and their Lord answer it")
	t.check(heard.size() == 1 and heard[0]["text"].contains("It was not left for me."), "and, holding the Hand, what he said of the key")
	play_to(gs4, 3, 1)
	heard = Campaign.take_cards(gs4, 1)
	t.check(heard.size() == 1 and heard[0]["title"] == "The challenge" and heard[0]["text"].contains("Da Boss shouted \"ME\"") and heard[0]["text"].contains("it asked 'im for a key"), "the Ork player hears it their own way, and what the other side answered")
	play_to(gs4, 4, 1)
	t.check(Campaign.take_cards(gs4, 0).is_empty() and Campaign.take_cards(gs4, 1).is_empty(), "it is told once")
	return true


## Chapter 6's rule and its objective. The Pall lies on every day and deepens on days 8
## and 15; whoever owns the Null Spire is spared, at once and only while they own it. The
## turns the Spire is held are counted from day 15, when both players are told that the
## ringing has stopped. Three of them complete the objective, give the Null Shard and lift
## the Pall for everybody.
func the_black_hour() -> bool:
	var gs := start_at(5, "space_marines", "orks", 51)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "black_hour" and c["seats"] == [1, 0], "the sixth chapter is The Black Hour, and the other player moves first")
	var card := Campaign.chapter_card(gs)
	t.check(card["objective_title"] == "Hold the Null Spire" and card["legend"] == "The Null Shard" and card["level_cap"] == 21, "the chapter card states the objective, the Legend and the level cap")
	t.check(card["rule_name"] == "The Pall" and card["rule_text"].contains("From day 8") and card["objective_text"].contains("day 15"), "and the storm, and the day from which the Spire counts")
	for seat in 2:
		t.check(Campaign.take_cards(gs, seat).size() == 1, "seat %d has an opening waiting" % seat)
	var grukk := campaign_hero(gs, 0)
	var varn := campaign_hero(gs, 1)
	var spire: Dictionary = objects_of(gs, "null_spire")[0]
	t.check(gs.player(0)["explored"].has(spire["pos"]) and gs.player(1)["explored"].has(spire["pos"]), "both players know where the Spire is")

	# Day 1: the Pall lies on everybody, and nothing is counted yet.
	var slow: int = HeroStats.compute(grukk)["move"]
	var dim: int = HeroStats.compute(grukk)["sight"]
	var varn_slow: int = HeroStats.compute(varn)["move"]
	t.check(Campaign.gloom_today(gs) and Campaign.gloom_depth(gs) == 1 and str(Campaign.gloom_effects(gs)) == str({"move": -3, "sight": -1}), "the Pall lies on the first day, as on every day")
	var notice := Campaign.gloom_notice(gs, 0)
	t.check(notice["text"] == "The Pall: heroes move 3 less and see 1 less. It deepens in 7 days." and notice["dark"] and is_equal_approx(notice["shade"], 1.0 / 3.0), "the side panel says what it does and when it deepens (%s)" % notice["text"])
	t.check(grukk["move_left"] == slow and Campaign.objective_status(gs, 0)["progress"] == "You do not hold it. The count begins on day 15." and Campaign.hold_turns_left(gs, 0) == 0, "and that the Spire is not counted yet (%s)" % Campaign.objective_status(gs, 0)["progress"])

	# The Warboss takes the Spire: the Pall spares him at once, with every hero he has.
	grukk["pos"] = Vector2i(0, 0)
	var ev := _story(gs._visit(grukk, spire))
	t.check(ev.size() == 1 and ev[0]["title"] == "The Null Spire" and ev[0]["text"].contains("some of 'is teef fell out"), "the first sight of the Spire is told in the player's own voice")
	t.check(int(spire["owner"]) == 0 and Campaign.gloom_spares(gs, 0) and not Campaign.gloom_spares(gs, 1), "whoever owns the Spire is spared the Pall")
	t.check(HeroStats.compute(grukk)["move"] == slow + 3 and HeroStats.compute(grukk)["sight"] == dim + 1 and HeroStats.compute(varn)["move"] == varn_slow, "at once, and nobody else")
	gs.player(0)["res"]["req"] = 20000
	t.check(gs.hire_hero(gs.towns_of(0)[0], "weirdboy") == "" and HeroStats.compute(gs.heroes_of(0)[-1])["move"] == slow + 3, "with every hero of that player")
	t.check(Campaign.gloom_notice(gs, 0) == {"text": "The Pall does not hinder you while you hold the Null Spire. It deepens in 7 days.", "dark": false, "shade": 0.0}, "the side panel says why, and still says when the storm deepens (%s)" % Campaign.gloom_notice(gs, 0)["text"])
	t.check(Campaign.objective_status(gs, 0)["progress"] == "You hold it. The count begins on day 15." and Campaign.hold_turns_left(gs, 0) == 0, "owning it before the Hour starts no clock")
	gs.end_turn()
	t.check(Campaign.take_cards(gs, 1).is_empty() and Campaign.objective_status(gs, 1)["progress"] == "You do not hold it. The count begins on day 15.", "and the other player gets no warning yet")
	t.check(Campaign.objective_status(gs, 1)["places"][0]["owner"] == 0, "though their side panel shows whose it is")

	# Day 8: the Pall is twice as deep. The owner of the Spire is told what he is spared.
	play_to(gs, 7, 1)
	t.check(Campaign.gloom_depth(gs) == 1 and Campaign.gloom_notice(gs, 1)["text"] == "The Pall: heroes move 3 less and see 1 less. It deepens tomorrow.", "the day before it deepens, the side panel says so")
	play_to(gs, 8, 0)
	t.check(Campaign.gloom_depth(gs) == 2 and c["objective"]["hold"][0] == 0 and grukk["move_left"] == slow + 3, "from day 8 the Pall is twice as deep, and the Spire's owner is still spared and still not counted")
	t.check(gs.take_news(0).has("The Pall has deepened. It does not hinder you. Everybody else: heroes move 6 less and see 2 less."), "the owner of the Spire is told what he is spared")
	play_to(gs, 8, 1)
	t.check(gs.take_news(1).has("The Pall has deepened: heroes move 6 less and see 2 less.") and varn["move_left"] == varn_slow - 3, "everybody else moves 6 less and is told so")
	notice = Campaign.gloom_notice(gs, 1)
	t.check(notice["text"] == "The Pall: heroes move 6 less and see 2 less. It deepens in 7 days." and is_equal_approx(notice["shade"], 2.0 / 3.0), "and the map is drawn darker (%s)" % notice["text"])
	# The Captain takes the Spire from him: the storm changes sides, at its present depth.
	ev = _story(gs._visit(varn, spire))
	t.check(ev.size() == 1 and ev[0]["text"].contains("stacked, and not laid") and int(spire["owner"]) == 1, "whoever takes the Spire reads their own first sight of it")
	t.check(HeroStats.compute(varn)["move"] == varn_slow + 3 and HeroStats.compute(grukk)["move"] == slow - 3 and HeroStats.compute(grukk)["sight"] == dim - 1, "the Pall spares the new owner and falls on the old one")
	play_to(gs, 9, 0)
	t.check(not gs.take_news(0).any(func(n): return String(n).contains("deepened")), "a step of the storm is told once to each player")

	# Day 15: the Black Hour. Both players are told, the Pall is at its deepest, and the count begins.
	play_to(gs, 14, 1)
	t.check(c["objective"]["hold"][1] == 0 and Campaign.hold_turns_left(gs, 1) == 0 and Campaign.take_cards(gs, 0).is_empty(), "nothing is counted before the Hour, however long the Spire is held")
	play_to(gs, 15, 0)
	var told := Campaign.take_cards(gs, 0)
	t.check(told.size() == 2 and told[0]["title"] == "The ringing stops" and told[0]["text"].contains("Gork 'oldin' 'is breff") and told[0]["footer"] == "The Black Hour has fallen. The Pall is at its deepest, and from today the turns that the Null Spire is held are counted.", "on day 15 the Hour falls, and the player is told in their own voice, with what it means")
	t.check(told.size() == 2 and told[1]["title"] == "They hold the Spire" and told[1]["text"].contains("is stood in Gork's footprint") and told[1]["footer"] == "Red completes the story objective in 3 turns, unless you take it back.", "and now the player who does not hold the Spire is warned, with the turns they have")
	t.check(Campaign.gloom_depth(gs) == 3 and HeroStats.compute(grukk)["move"] == slow - 6 and HeroStats.compute(grukk)["sight"] == dim - 2 and gs.take_news(0).has("The Pall has deepened: heroes move 9 less and see 3 less."), "the Pall is three times as deep")
	t.check(Campaign.gloom_notice(gs, 0) == {"text": "The Pall: heroes move 9 less and see 3 less.", "dark": true, "shade": 1.0}, "which is its deepest (%s)" % Campaign.gloom_notice(gs, 0)["text"])
	t.check(Campaign.objective_status(gs, 0)["progress"] == "You do not hold it. Turns held: 0 of 3. Red holds it and completes the objective in 3 turns.", "the side panel keeps the clock (%s)" % Campaign.objective_status(gs, 0)["progress"])
	play_to(gs, 15, 1)
	told = Campaign.take_cards(gs, 1)
	t.check(told.size() == 1 and told[0]["title"] == "The ringing stops" and told[0]["text"].contains("The post to the south has stopped challenging"), "the holder hears the Hour too, with the paragraph for the Ancient who marches with him")
	t.check(c["objective"]["hold"][1] == 1 and Campaign.objective_status(gs, 1)["progress"] == "You hold it. Turns held: 1 of 3.", "and his first turn of the Hour is counted")
	gs.end_turn()
	t.check(Campaign.take_cards(gs, 0).is_empty() and Campaign.objective_status(gs, 0)["progress"].ends_with("completes the objective in 2 turns."), "the warning comes once, and the clock runs on")
	gs.end_turn()
	gs.end_turn()
	t.check(c["objective"]["hold"][1] == 2 and Campaign.objective_status(gs, 0)["progress"].ends_with("completes the objective when their next turn begins."), "the last turn is named as the last")
	var resist: int = HeroStats.compute(varn)["psy_resist_pct"]
	gs.end_turn()
	t.check(int(gs.data["day"]) == 17 and c["objective"]["done"] and c["objective"]["by"] == 1 and c["players"][0]["legends"][-1] == "shard", "three turns of the Hour begun as the Spire's owner complete the objective and give the Legend")
	var won := Campaign.take_cards(gs, 1)
	t.check(won.size() == 1 and won[0]["title"] == "Hold the Null Spire" and won[0]["text"].contains("The Spire is not to be destroyed.") and won[0]["text"].contains("That he was heard, Captain.") and won[0]["text"].contains("the word was \"ME\""), "the winner reads the answer that his faction gave, by what he holds and whom he faced")
	t.check(won.size() == 1 and won[0]["footer"] == "Legend gained: The Beacon Shard. Every army your campaign hero leads takes 40% less psychic damage. The Pall has lifted.", "with the Legend under it, and the end of the storm (%s)" % (won[0]["footer"] if won.size() == 1 else ""))
	t.check(HeroStats.compute(varn)["psy_resist_pct"] == resist + 40, "the Shard wards his army against psychic damage")
	t.check(not Campaign.gloom_today(gs) and Campaign.gloom_notice(gs, 0) == {"text": "The Pall has lifted.", "dark": false, "shade": 0.0} and Campaign.gloom_notice(gs, 1)["text"] == "The Pall has lifted.", "and the Pall lifts for everybody")
	t.check(HeroStats.compute(grukk)["move"] == slow + 3 and HeroStats.compute(grukk)["sight"] == dim + 1 and HeroStats.compute(varn)["move"] == varn_slow + 3, "at once")
	t.check(Campaign.objective_status(gs, 1)["progress"] == "Completed by Red." and Campaign.hold_turns_left(gs, 1) == 0, "and the clock stops")
	gs.end_turn()
	var lost := Campaign.take_cards(gs, 0)
	t.check(lost.size() == 1 and lost[0]["text"].contains("It's da beakies wot got it.") and lost[0]["footer"] == "Red has completed the story objective. The Pall has lifted.", "the other player reads their loss in their own voice, and that the storm is over")
	t.check(grukk["move_left"] == slow + 3 and not gs.take_news(0).any(func(n): return String(n).contains("deepened")), "and moves freely again")

	# Whoever moves first and holds the Spire when the Hour falls leaves the other player one turn less.
	var gs2 := start_at(5, "sororitas", "chaos", 52)
	var c2: Dictionary = gs2.data["campaign"]
	var vorkan := campaign_hero(gs2, 0)
	for seat in 2:
		Campaign.take_cards(gs2, seat)
	ev = _story(gs2._visit(vorkan, objects_of(gs2, "null_spire")[0]))
	t.check(ev.size() == 1 and ev[0]["text"].contains("for it is itself the door") and ev[0]["text"].contains("It is tired."), "the Chaos player reads what the Lord said of the Spire")
	play_to(gs2, 14, 0)
	t.check(c2["objective"]["hold"][0] == 0, "fourteen days of holding the Spire count for nothing")
	play_to(gs2, 15, 0)
	t.check(c2["objective"]["hold"][0] == 1 and Campaign.take_cards(gs2, 0).size() == 1, "the fifteenth is the first that counts")
	play_to(gs2, 15, 1)
	told = Campaign.take_cards(gs2, 1)
	t.check(told.size() == 2 and told[1]["title"] == "They hold the Spire" and told[1]["text"].contains("The Dogmata was armed before her.") and told[1]["footer"] == "Blue completes the story objective in 2 turns, unless you take it back.", "the second player to move has two turns to take it back")
	var before := HeroStats.compute(vorkan)
	play_to(gs2, 17, 0)
	var after := HeroStats.compute(vorkan)
	t.check(c2["objective"]["done"] and c2["objective"]["by"] == 0 and c2["players"][1]["legends"] == ["shard"], "the first player to move completes it when day 17 begins")
	t.check(after["psy_resist_pct"] == before["psy_resist_pct"] + 20 and after["psy_damage"] == before["psy_damage"] + 40 + 6 * int(vorkan["level"]), "for Chaos and the Orks the Shard wards less, and the hero unleashes a warp blast that grows with level")
	won = Campaign.take_cards(gs2, 0)
	t.check(won.size() == 1 and won[0]["text"].contains("the rite was made") and won[0]["text"].contains("I have named it the Black Tooth") and won[0]["footer"].begins_with("Legend gained: The Black Tooth. Every army your campaign hero leads takes 20% less psychic damage, and the hero unleashes a warp blast"), "the Chaos player reads the rite, and the Legend by its own name")
	t.check(Campaign.legend_name("shard", "sororitas") == "The Null Shard" and Campaign.legend_name("shard", "orks") == "Gork's Toenail" and str(Campaign.legend_effects("shard", "orks")) == str(Campaign.legend_effects("shard", "chaos")), "each faction names the Shard its own way, and it does the same for the Orks as for Chaos")
	play_to(gs2, 17, 1)
	lost = Campaign.take_cards(gs2, 1)
	t.check(lost.size() == 1 and lost[0]["text"].contains("nobody at the pole is singing the Fede") and lost[0]["text"].contains("whatever the Spire has ceased to hold, the Hand is holding"), "the Sororitas player reads their loss, and what the Hand does now")

	# The Spire is lost with the hero who is beaten on it, and the storm comes back with the loss.
	var gs3 := start_at(5, "sororitas", "chaos", 53)
	var lord := campaign_hero(gs3, 0)
	var aurelia := campaign_hero(gs3, 1)
	var spire3: Dictionary = objects_of(gs3, "null_spire")[0]
	var beside: Vector2i = Hex.neighbors(spire3["pos"]).filter(func(n): return gs3.move_cost(n) > 0 and not gs3._is_stop(n))[0]
	lord["pos"] = spire3["pos"]
	gs3._visit(lord, spire3)
	gs3.player(0)["res"]["req"] = 20000
	t.check(gs3.hire_hero(gs3.towns_of(0)[0], "sorcerer") == "", "a Sorcerer is hired")
	var ahzrael: Dictionary = gs3.heroes_of(0)[-1]
	var spared: int = HeroStats.compute(ahzrael)["move"]
	gs3.end_turn()
	aurelia["pos"] = beside
	var battle := gs3._field_battle(aurelia, lord)
	gs3.finish_battle(battle, _decided(battle, true))
	t.check(not lord["alive"] and int(spire3["owner"]) == -1 and not Campaign.gloom_spares(gs3, 0) and HeroStats.compute(ahzrael)["move"] == spared - 3, "a Spire whose defender is beaten is nobody's, and the Pall falls on its old owner at once")
	return true


## Chapter 6's ground: an open plain with the Null Spire at its middle, inside a ring of
## standing stones with two gaps, each held by Ring Wardens. Nothing else bars the way
## between the strongholds: the storm is the wall. A quarter of the wardens of a gap follow
## a Sororitas or Chaos hero who beats them.
func the_ring_of_stones() -> bool:
	var gs := start_at(5, "orks", "sororitas", 54)
	var aurelia := campaign_hero(gs, 0)
	var home: Vector2i = gs.towns_of(0)[0]["pos"]
	var enemy: Vector2i = gs.towns_of(1)[0]["pos"]
	var spire: Dictionary = objects_of(gs, "null_spire")[0]
	var choir: Dictionary = objects_of(gs, "standing_choir")[0]
	var trace: Dictionary = objects_of(gs, "long_trace")[0]
	t.check(objects_of(gs, "ring_wardens").size() == 2 and gs.find_path(aurelia, spire["pos"]).is_empty(), "on day 1 no way leads to the Spire: both gaps in the stones are held")
	t.check(not gs.find_path(aurelia, enemy).is_empty(), "the plain itself is open, from stronghold to stronghold")
	t.check(not gs.find_path(aurelia, choir["pos"]).is_empty() and not gs.find_path(aurelia, trace["pos"]).is_empty(), "the Standing Choir and the Long Trace lie outside the stones")
	var gap := _nearest(gs, "ring_wardens", home)
	var far_gap := _nearest(gs, "ring_wardens", enemy)
	t.check(gap != far_gap and not gs.find_path(aurelia, gap["pos"]).is_empty() and not gs.find_path(aurelia, far_gap["pos"]).is_empty(), "each stronghold has its own gap, and both can be reached")
	var quarter: Array = gap["guards"].map(func(st): return int(st["count"]) * 25 / 100)
	var told := _story(_win_lair(gs, aurelia, gap))
	t.check(told.size() == 2 and told[0]["title"] == "Ring Wardens" and told[0]["text"].contains("the Choir did right to hold it against her"), "the first gap taken is told in the player's own voice")
	t.check(told.size() == 2 and told[1]["text"].contains("whether the ring will be kept") and told[1]["text"].contains("Joined Canoness Aurelia: %d Ash Choir Pilgrims, %d Ash Choir Wardens, %d Ash Choir Cantors." % quarter), "and a quarter of its wardens follow a Canoness (%s)" % (told[1]["text"].right(90) if told.size() == 2 else ""))
	t.check(not gs.find_path(aurelia, spire["pos"]).is_empty(), "one gap opens the way to the Spire")
	# The two named places: each tells its inscription once, to whoever comes first.
	var income: int = gs.daily_income(0)["req"]
	told = _story(gs._visit(aurelia, choir))
	t.check(told.size() == 1 and told[0]["title"] == "The Standing Choir" and told[0]["text"].contains("The eighth ring is breathing."), "the Standing Choir tells what stands there")
	t.check(int(gs.daily_income(0)["req"]) == income + 300, "and pays its owner")
	gs.end_turn()
	var grukk := campaign_hero(gs, 1)
	income = gs.daily_income(1)["req"]
	told = _story(gs._visit(grukk, trace))
	t.check(told.size() == 1 and told[0]["title"] == "The Long Trace" and told[0]["text"].contains("If the series holds, the eighth does not close."), "the Long Trace tells what its instrument drew")
	t.check(int(gs.daily_income(1)["req"]) == income + 300, "and pays the same")
	t.check(_story(gs._visit(grukk, choir)).is_empty(), "a place taken from the other player is not told again")
	# Wardens follow no Warboss, and he has his own telling of them.
	told = _story(_win_lair(gs, grukk, far_gap))
	t.check(told.size() == 1 and told[0]["text"].contains("da best 'umies on dis rock at standin' still") and not grukk["army"].any(func(st): return String(st["unit"]).begins_with("choir_")), "wardens of the ring follow no Warboss")
	# A Chaos Lord takes a quarter with him, and the second gap he breaks is not told again.
	var gs2 := start_at(5, "space_marines", "chaos", 55)
	var vorkan := campaign_hero(gs2, 0)
	var gaps := objects_of(gs2, "ring_wardens")
	told = _story(_win_lair(gs2, vorkan, gaps[0]))
	t.check(told.size() == 2 and told[0]["text"].contains("as one teaches birds") and told[0]["text"].contains("it is longer than I think") and told[1]["text"].contains("They did not ask what the note will be when the Hour ends."), "a Chaos Lord takes his quarter, and the sorcerer says what for")
	told = _story(_win_lair(gs2, vorkan, gaps[1]))
	t.check(told.size() == 1 and told[0]["text"].contains("I have promised.") and vorkan["army"].any(func(st): return st["unit"] == "choir_cantors"), "the second gap is not told again, and those who join have their next line")
	return true


## Chapter 7, the last: no story objective, no special rule and no level cap. Each
## stronghold stands on its first landing ground, shut in behind a ridge whose two passes
## are held, a redoubt of the Turned in one and a stockade of feral Orks in the other. The
## pilgrim road between the ridges has eleven named places. On the eighth day each side
## takes stock, and whoever wins the chapter has won the campaign, whatever went before.
func the_crusade_of_embers() -> bool:
	var gs := start_at(6, "space_marines", "chaos", 61)
	var c: Dictionary = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "crusade_of_embers" and c["seats"] == [0, 1] and Campaign.is_last_chapter(c) and not Campaign.has_next_chapter(c), "the seventh chapter is the last, and the first player moves first in it")
	var card := Campaign.chapter_card(gs)
	t.check(card["heading"] == "Chapter Seven: Crusade of Embers" and card["last"] and card["objective_title"] == "" and card["legend"] == "" and card["rule_text"] == "" and int(card["level_cap"]) == 0, "its chapter card has no story objective, no special rule and no level cap")
	t.check(String(card["epigraph"]) != "" and String(card["situation"]).ends_with("Nothing is left to win on this world but the world."), "and says what is at stake")
	t.check(int(gs.data["level_cap"]) == 0 and Campaign.objective_status(gs, 0).is_empty() and Campaign.gloom(c).is_empty() and Campaign.warden(c).is_empty(), "no objective, no storm and no warden are in play")
	var varn := campaign_hero(gs, 0)
	var vorkan := campaign_hero(gs, 1)
	t.check(varn["army"].size() == 4 and varn["army"][-1]["unit"] == "ancient" and vorkan["army"].size() == 3, "both heroes start with an escort of three kinds, and the Ancient marches with his holder")
	var opening: Array = Campaign.take_cards(gs, 0)
	t.check(opening.size() == 1 and opening[0]["title"] == "Chapter Seven: Crusade of Embers" and opening[0]["text"].contains("The fortress of the traitors at the pole is destroyed.") and opening[0]["text"].contains("The first two are carried out.") and opening[0]["text"].contains("nobody has answered it"), "the winner of the sixth chapter reads where every thread of the story stands")
	opening = Campaign.take_cards(gs, 1)
	t.check(opening.size() == 1 and opening[0]["text"].contains("Our fortress under the Pall is lost to the loyalists") and opening[0]["text"].contains("The Eighth Hour is open."), "and so does its loser")
	# The landing grounds: nobody leaves one, or enters one, except through a beaten pass.
	var home: Vector2i = gs.towns_of(0)[0]["pos"]
	var goal: Vector2i = gs.towns_of(1)[0]["pos"]
	var stone: Dictionary = objects_of(gs, "kneeling_stone")[0]
	var mile: Dictionary = objects_of(gs, "candle_mile")[0]
	t.check(objects_of(gs, "garrison_redoubt").size() == 2 and objects_of(gs, "feral_stockade").size() == 2 and objects_of(gs, "choir_band").size() == 2, "each ridge has a redoubt and a stockade, and the Candle Mile a band at each end")
	t.check(gs.find_path(varn, stone["pos"]).is_empty() and gs.find_path(varn, goal).is_empty(), "on day 1 no way leads out of the landing ground")
	var redoubt := _nearest(gs, "garrison_redoubt", home)
	var stockade := _nearest(gs, "feral_stockade", home)
	t.check(not gs.find_path(varn, redoubt["pos"]).is_empty() and not gs.find_path(varn, stockade["pos"]).is_empty(), "both of its passes can be reached")
	var told := _story(_win_lair(gs, varn, redoubt))
	t.check(told.size() == 1 and told[0]["title"] == "Garrison Redoubt" and told[0]["text"].contains("Redoubt in the pass destroyed.") and not varn["army"].any(func(st): return st["unit"] == "cultists"), "the first redoubt taken is told in the player's own voice, and the Turned follow no Captain")
	t.check(not gs.find_path(varn, stone["pos"]).is_empty() and gs.find_path(varn, goal).is_empty(), "one pass opens the country of the road, and the enemy's ridge still stands")
	t.check(gs.find_path(varn, mile["pos"]).is_empty(), "the Candle Mile is entered only past one of its bands")
	_purge(_nearest(gs, "choir_band", stone["pos"]))
	t.check(not gs.find_path(varn, mile["pos"]).is_empty(), "and a beaten band opens it")
	told = _story(_win_lair(gs, varn, stockade))
	t.check(told.size() == 1 and told[0]["title"] == "Feral Stockade" and told[0]["text"].contains("Stockade in the pass destroyed."), "the first stockade has its own telling")
	_purge(_nearest(gs, "feral_stockade", goal))
	var way := gs.find_path(varn, goal)
	t.check(not way.is_empty() and way["path"].has(_nearest(gs, "feral_stockade", goal)["pos"]), "a beaten pass of the enemy's ridge opens the way to the enemy's stronghold")
	# A quarter of a redoubt's Turned follow a Chaos Lord.
	gs.end_turn()
	var redoubt2 := _nearest(gs, "garrison_redoubt", goal)
	var before: Array = redoubt2["guards"].duplicate(true)
	told = _story(_win_lair(gs, vorkan, redoubt2))
	t.check(told.size() == 2 and told[0]["text"].contains("The redoubt in the pass is ours.") and told[1]["text"].contains("They want nothing but an order") and told[1]["text"].contains("Joined Chaos Lord Vorkan the Unbound"), "a Chaos Lord who takes a redoubt is joined by its regiment")
	for st in before:
		var joined: Array = vorkan["army"].filter(func(s): return s["unit"] == st["unit"])
		t.check(joined.size() == 1 and int(joined[0]["count"]) == int(st["count"]) * 25 / 100, "a quarter of the %s follow him" % st["unit"])
	t.check(_story(_win_lair(gs, vorkan, redoubt)).is_empty(), "a redoubt that was already beaten tells nothing more")
	# The eleven named places of the road. Nine carry an inscription, read once by whoever
	# comes first; the two ends of the road are told to each player in their own voice.
	var inscribed: Dictionary = Campaign.chapter_texts(c)["sites"]
	t.check(inscribed.size() == 9, "nine places of the road carry an inscription")
	for type in inscribed:
		var places := objects_of(gs, type)
		var first: Array = _story(gs._visit(vorkan, places[0])) if places.size() == 1 else []
		t.check(first.size() == 1 and first[0]["title"] == String(GameData.object_def(type)["title"]) and int(places[0]["owner"]) == 1, "the %s stands on the last map and tells its line to whoever comes first" % type)
	var read: Array = Campaign.journal_of(gs, 1)
	t.check(read.any(func(e): return e["title"] == "The Muster Square" and String(e["text"]).contains("We are still here. Ask again.")) and read.any(func(e): return e["title"] == "The Last Well" and String(e["text"]).contains("It stands at twenty")), "the inscriptions have moved on since the armies first read them")
	var shrine: Dictionary = objects_of(gs, "sanctorum")[0]
	var stair: Dictionary = objects_of(gs, "stair_head")[0]
	told = _story(gs._visit(vorkan, stair))
	t.check(told.size() == 1 and told[0]["title"] == "The Stair Head" and told[0]["text"].contains("they fitted, as they must, since he made them") and not told[0]["text"].contains("The vault at the foot of the stair is sealed still"), "the Stair Head is told to the Chaos Lord who was its sentry")
	told = _story(gs._visit(vorkan, shrine))
	t.check(told.size() == 1 and told[0]["title"] == "The Sanctorum of Saint Ilsabet" and told[0]["text"].contains("which are no answer") and told[0]["text"].contains("They are on post."), "and the Sanctorum, where the other player's Captain set a guard on the Hand")
	gs.end_turn()
	var relics: int = gs.daily_income(0)["relics"]
	told = _story(gs._visit(varn, shrine))
	t.check(told.size() == 1 and told[0]["text"].contains("He relieved it himself, by the full form") and told[0]["text"].contains("no answer"), "the Captain who holds the Hand relieves his own guard there")
	told = _story(gs._visit(varn, stair))
	t.check(told.size() == 1 and told[0]["text"].contains("I held the foot of this stair. I never saw the head of it."), "and the Ancient he holds sees the head of his stair")
	t.check(int(gs.daily_income(0)["relics"]) == relics + 2 and _same_thing("sanctorum", "stair_head"), "the two ends of the road pay their owner alike")
	t.check(_story(gs._visit(varn, mile)).is_empty(), "an inscription that has been read is not told again")
	# The eighth day.
	play_to(gs, 7, 1)
	t.check(Campaign.take_cards(gs, 0).is_empty() and Campaign.take_cards(gs, 1).is_empty(), "nothing waits for either player before the eighth day")
	play_to(gs, 8, 0)
	var day8: Array = Campaign.take_cards(gs, 0)
	t.check(day8.size() == 1 and day8[0]["title"] == "The eighth day" and day8[0]["text"].contains("fallen on Cindrael") and day8[0]["text"].contains("\"On post.\"") and day8[0]["text"].contains("the carrier of the old frequency came up from the traitors' lines"), "on the eighth day the roll of the lost company is read, and the Ancient answers for his sergeant")
	gs.end_turn()
	day8 = Campaign.take_cards(gs, 1)
	t.check(day8.size() == 1 and day8[0]["title"] == "The eighth day" and day8[0]["text"].contains("You keep a fair log, sorcerer."), "and the other player has an eighth day of their own")
	gs.end_turn()
	gs.end_turn()
	t.check(Campaign.take_cards(gs, 0).is_empty() and Campaign.take_cards(gs, 1).is_empty(), "it is told once")
	# Nothing caps the heroes, and the chapter's winner has won the campaign.
	gs.grant_xp(varn, HeroStats.xp_for_level(23) - int(varn["xp"]))
	t.check(int(varn["level"]) == 23, "a hero rises past the cap of every earlier chapter")
	var legends: Array = c["players"][0]["legends"].duplicate()
	var result := Campaign.chapter_finished(gs, 0)
	t.check(result["last"] and int(result["winner"]) == 0 and String(result["legend"]) == "" and int(result["legend_by"]) == -1 and not result["by_default"], "the last chapter gives no Legend")
	t.check(c["results"].size() == 7 and int(c["players"][0]["wins"]) == 7 and c["players"][0]["legends"] == legends and legends.size() == 6, "it is recorded as the seventh, and the six Legends stay where they were")
	t.check(Campaign.is_titled(c["players"][0]) and not Campaign.is_titled(c["players"][1]), "a hero who has passed the title level has earned a title")
	var endings := Campaign.ending_cards(c)
	t.check(endings.size() == 2 and int(endings[0]["cp"]) == 1 and endings[0]["title"] == "The Eighth Hour: Defeat" and int(endings[1]["cp"]) == 0 and endings[1]["title"] == "The Debt of the Ancient: Victory", "the campaign ends with two cards, the loser's first")
	if endings.size() == 2:
		var lost: String = endings[0]["text"]
		var won: String = endings[1]["text"]
		t.check(endings[0]["by"] == "Written in the grimoire of Ahzrael, in another hand" and lost.begins_with("This is the book of the sorcerer Ahzrael, and he has no further use for it.") and lost.contains("three hundred years late") and lost.ends_with("One world is nothing."), "a Chaos Lord who lost as a man writes the last entry of the sorcerer's book himself")
		t.check(won.contains("carried out") and won.contains("ninety-eight vessels") and won.contains("\"Sergeant Hael, tenth squad. You are relieved. The post is ours.\"") and won.contains("It said one word: \"Received.\"") and won.ends_with("We came."), "the Captain sends the relief that was never sent, and it is received")
		t.check(won.contains("The eighth interval had not ended.") and won.contains("Master of the Relief") and won.contains("this record shows no field lost on Cindrael") and not won.contains("commands it"), "his ending tells how this campaign went: nobody had answered the Spire, he earned his title, and no chapter was lost")
		t.check(c["players"][0]["journal"][-1]["title"] == "The Debt of the Ancient: Victory" and c["players"][1]["journal"][-1]["title"] == "The Eighth Hour: Defeat", "both endings are kept in the chronicle")
	# A Warboss who breaks a stockade is joined by a quarter of its wild Orks.
	var gs2 := start_at(6, "orks", "sororitas", 62)
	var grukk := campaign_hero(gs2, 0)
	var stockade2 := _nearest(gs2, "feral_stockade", gs2.towns_of(0)[0]["pos"])
	before = stockade2["guards"].duplicate(true)
	told = _story(_win_lair(gs2, grukk, stockade2))
	t.check(told.size() == 2 and told[0]["title"] == "Feral Stockade" and told[0]["text"].contains("We done da wild ladz' fort in da gap.") and told[1]["text"].contains("Da Boss pointed up.") and told[1]["text"].contains("Joined Warboss Grukk Skullsmasha"), "a Warboss who breaks a stockade is joined by its wild Orks")
	for st in before:
		var joined: Array = grukk["army"].filter(func(s): return s["unit"] == st["unit"])
		t.check(joined.size() == 1 and int(joined[0]["count"]) == int(st["count"]) * 25 / 100, "a quarter of the wild %s join him" % st["unit"])
	told = _story(_win_lair(gs2, grukk, _nearest(gs2, "garrison_redoubt", gs2.towns_of(0)[0]["pos"])))
	t.check(told.size() == 1 and told[0]["text"].contains("a flag wiv an 'ole in is still a flag") and not grukk["army"].any(func(st): return st["unit"] == "cultists"), "and the Turned do not join an Ork")
	return true


## The record of a finished campaign, made by hand. `spec` says who won the last chapter
## ("winner"), for each chapter with a Legend the campaign player who completed its story
## objective ("by", -1 for nobody) and, where nobody did, the one who holds its Legend
## ("holder"), and for both players the sub-faction, how often the hero fell, the chapters
## won, the hero's level and whether a Chaos Lord has become a Spawn.
func _finished_campaign(factions: Array, spec: Dictionary) -> Dictionary:
	var c := {"chapter": Campaign.chapter_count() - 1, "results": [], "players": []}
	for cp in 2:
		var f: Dictionary = Campaign.data["factions"][factions[cp]]
		var spawn: bool = bool(spec["spawn"][cp]) and factions[cp] == "chaos"
		c["players"].append({"name": "Player %d" % (cp + 1), "faction": factions[cp], "subfaction": spec["subs"][cp], "hero_name": f["hero_name"], "hero_short": f["hero_short"],
			"hero": {"level": int(spec["level"][cp]), "class_id": "chaos_spawn" if spawn else String(f["hero_class"])},
			"legends": [], "deaths": int(spec["deaths"][cp]), "wins": int(spec["wins"][cp]), "spawn": spawn, "journal": []})
	for ch in Campaign.data["chapters"]:
		var legend: String = ch.get("objective", {}).get("legend", "")
		if legend == "":
			c["results"].append({"chapter": ch["id"], "winner": int(spec["winner"]), "legend_by": -1, "by_default": false, "days": 9})
			continue
		var by: int = spec["by"][ch["id"]]
		var holder: int = by if by >= 0 else int(spec["holder"][ch["id"]])
		c["players"][holder]["legends"].append(legend)
		c["results"].append({"chapter": ch["id"], "winner": holder, "legend_by": holder, "by_default": by < 0, "days": 9})
	return c


## The campaign's two last cards: the loser's ending and then the winner's, each in its own
## narrator's voice, and each telling how this campaign went. Checked for every pairing of
## factions over campaigns that went every which way: who completed which story objective,
## who holds which Legend, how often each hero fell, how many chapters each side won,
## whether a hero earned a title and whether a Chaos Lord became a Spawn.
func the_endings() -> bool:
	var closes := {
		"victory": {"sororitas": ["They had not changed a word of it."], "space_marines": ["We came."], "orks": ["I can see right over 'is boot now."],
			"chaos": ["I am to give it to him when I have written this line.", "It will not be I.", "The gods had chosen after all, just not him."]},
		"defeat": {"sororitas": ["The candle is still burning."], "space_marines": ["This time it was received on the day that it was sent."], "orks": ["I ain't told nobody, an' I'm lookin' after it."],
			"chaos": ["The Long War is ten thousand years old. One world is nothing."]}}
	var with_legend: Array = Campaign.data["chapters"].filter(func(ch): return ch.get("objective", {}).has("legend")).map(func(ch): return ch["id"])
	var title_level: int = Campaign.data["title_level"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var told := 0
	for a in GameData.faction_ids():
		for b in GameData.faction_ids():
			if a == b:
				continue
			var factions := [a, b]
			for i in 40:
				var winner := rng.randi_range(0, 1)
				var wins := rng.randi_range(1, 7)
				var spec := {"winner": winner, "by": {}, "holder": {}, "subs": [], "level": [], "deaths": [], "spawn": [], "wins": [wins if winner == 0 else 7 - wins, wins if winner == 1 else 7 - wins]}
				for id in with_legend:
					spec["by"][id] = rng.randi_range(-1, 1)
					spec["holder"][id] = rng.randi_range(0, 1)
				for cp in 2:
					var subs := GameData.subfaction_ids(factions[cp])
					spec["subs"].append(subs[rng.randi_range(0, subs.size() - 1)])
					spec["level"].append([6, title_level - 1, title_level, title_level + 7][rng.randi_range(0, 3)])
					spec["deaths"].append([0, 2, 3, 6][rng.randi_range(0, 3)])
					spec["spawn"].append(rng.randf() < 0.5)
				var c := _finished_campaign(factions, spec)
				var cards := Campaign.ending_cards(c)
				if cards.size() != 2 or int(cards[0]["cp"]) != 1 - winner or int(cards[1]["cp"]) != winner:
					t.check(false, "a campaign of %s against %s ends with two cards, the loser's first" % [a, b])
					continue
				for card in cards:
					var problems := _ending_problems(c, card, winner, closes)
					told += 1
					if not problems.is_empty():
						t.check(false, "the ending of the %s (%s, against the %s): %s. The campaign: %s" % [factions[card["cp"]], card["title"], factions[1 - int(card["cp"])], "; ".join(problems), spec])
	t.check(told == 12 * 40 * 2, "every ending was told for every pairing, forty campaigns each (%d cards)" % told)
	return true


## What is wrong with one ending card, as a list of complaints (none if it is sound).
func _ending_problems(c: Dictionary, card: Dictionary, winner: int, closes: Dictionary) -> Array:
	var problems: Array = []
	var cp: int = card["cp"]
	var me: Dictionary = c["players"][cp]
	var foe: Dictionary = c["players"][1 - cp]
	var faction: String = me["faction"]
	var won := cp == winner
	var key := "victory" if won else "defeat"
	var text: String = card["text"]
	var by: String = card["by"]
	var spawn: bool = me["spawn"]
	var foe_spawn: bool = foe["spawn"]
	var titled := Campaign.is_titled(me)
	if card["title"] != "%s: %s" % [Campaign.data["factions"][faction]["arc"], "Victory" if won else "Defeat"]:
		problems.append("its title is %s" % card["title"])
	if by == "" or by.contains("{") or text.contains("{") or text.contains("}"):
		problems.append("its narrator's line is missing, or a placeholder is left in it")
	var parts := text.split("\n\n")
	if parts.size() < 5:
		problems.append("it has only %d paragraphs" % parts.size())
	var seen := {}
	for part in parts:
		if seen.has(part):
			problems.append("a paragraph is told twice: %s" % part.left(60))
		seen[part] = true
	if not closes[key][faction].any(func(line): return text.ends_with(line)):
		problems.append("it does not close on its last line but on: %s" % text.right(70))
	# Every victory tells exactly once what became of the Null Spire, whoever answered it.
	if won:
		var value = Campaign.texts["endings"][key][faction]
		var paragraphs: Array = value["text"] if value is Dictionary else value
		var spire := 0
		for part in paragraphs:
			if not part is Dictionary:
				continue
			var cond: Dictionary = part["if"]
			var about_spire: bool = ["did", "enemy_did", "nobody_did"].any(func(k): return String(cond.get(k, "")) == "black_hour")
			var plain: bool = cond.keys().all(func(k): return ["did", "enemy_did", "nobody_did", "enemy", "spawn"].has(k))
			if about_spire and plain and Campaign.conditions_hold(c, cp, cond):
				spire += 1
		if spire != 1:
			problems.append("the end of the Spire is told %d times" % spire)
	# What each faction's ending owes to how the campaign went.
	var facts := {}
	match key + " " + faction:
		"victory sororitas":
			facts = {"Cindrael kept faith. Let faith be kept with it.": true, "thrice-martyred": int(me["deaths"]) >= 3, "lit the beacon of the mission with her own hand": int(me["deaths"]) <= 2,
				"The Order was not once turned back on this world.": int(me["wins"]) >= 7, "The Order lost more fields on this world than it won.": int(me["wins"]) <= 3}
		"defeat sororitas":
			facts = {"she has not risen": int(me["deaths"]) >= 3, "The Order won more fields on this world than it lost.": int(me["wins"]) >= 4}
		"victory space_marines":
			facts = {"\"Sergeant Hael, tenth squad. You are relieved. The post is ours.\"": true, "ninety-eight vessels": true, "Master of the Relief": titled, "commands it": not titled,
				"There was no answer.": foe["faction"] != "chaos", "It said one word: \"Received.\"": foe["faction"] == "chaos" and not foe_spawn, "was held open for about the length of a word": foe["faction"] == "chaos" and foe_spawn,
				"this record shows no field lost on Cindrael": int(me["wins"]) >= 7, "beaten on Cindrael more often than not": int(me["wins"]) <= 3}
		"defeat space_marines":
			facts = {"The Ancient holds the stair. The seed is safe. He waits.": true, "victorious on more fields of Cindrael than it lost": int(me["wins"]) >= 4}
		"victory orks":
			facts = {"'e's a Warlord": true, "da Prophet of da Fizz": titled, "Nobody beat da Boss on dat rock, not one time.": int(me["wins"]) >= 7, "We lost loads of fights on dat rock": int(me["wins"]) <= 3}
		"defeat orks":
			facts = {"'E didn't.": true, "We won most of da fights on dis rock.": int(me["wins"]) >= 4}
		"victory chaos":
			facts = {"Then the Spire turned.": true, "\"Sergeant Hael, you are relieved.\"": not spawn and titled, "It will not be I.": not spawn and not titled, "The gods had chosen after all, just not him.": spawn,
				"We did not lose one field on this world.": int(me["wins"]) >= 7, "We lost more fields on this world than we won": int(me["wins"]) <= 3}
		"defeat chaos":
			facts = {"I am hunted.": not spawn, "We are hunted.": spawn, "We won more fields on this world than we lost.": int(me["wins"]) >= 4}
			if by != ("From the grimoire of Ahzrael" if spawn else "Written in the grimoire of Ahzrael, in another hand"):
				problems.append("it is headed: %s" % by)
	for line in facts:
		if text.contains(line) != bool(facts[line]):
			problems.append("it %s: %s" % ["does not say" if facts[line] else "should not say", line])
	return problems


## The story follows a Chaos Lord who becomes a Chaos Spawn, from the moment it happens.
func the_story_follows_a_spawn() -> bool:
	var gs := start_at(1, "chaos", "space_marines", 21)
	var c: Dictionary = gs.data["campaign"]
	play_to(gs, 1, 1)
	var vorkan := campaign_hero(gs, 1)
	var opening: Array = Campaign.take_cards(gs, 1)
	t.check(opening.size() == 1 and opening[0]["text"].contains("He counts the victory his own") and not opening[0]["text"].contains("chain"), "while the Lord is a man, the story speaks of the man")
	t.check(Campaign.conditions_hold(c, 0, {"spawn": false}) and Campaign.conditions_hold(c, 1, {"enemy_spawn": false}), "nobody is a Spawn yet")
	gs.data["level_cap"] = 0
	var chance = GameData.chaos_boons["spawn_chance_pct"]
	GameData.chaos_boons["spawn_chance_pct"] = 100
	vorkan["army"] = [{"unit": "terminators", "count": 60}]
	var battle := gs._lair_battle(vorkan, objects_of(gs, "choir_watch")[0])
	var result := _decided(battle, true)
	result["attacker"]["kills_xp"] = HeroStats.xp_for_level(int(vorkan["level"]) + 1) - int(vorkan["xp"])
	var ev := _story(gs.finish_battle(battle, result))
	GameData.chaos_boons["spawn_chance_pct"] = chance
	t.check(vorkan["class_id"] == "chaos_spawn" and c["players"][0]["spawn"], "the gods take the Lord in the battle, and the campaign notes it at once")
	t.check(ev.size() == 2 and ev[0]["title"] == "Paid in full" and ev[0]["text"].contains("my lord Vorkan"), "the sorcerer tells the moment itself")
	t.check(ev.size() == 2 and ev[1]["text"].contains("the thing on the chain") and not ev[1]["text"].contains("my lord walked"), "and the same battle's story is already told of the Spawn")
	t.check(Campaign.conditions_hold(c, 0, {"spawn": true}) and Campaign.conditions_hold(c, 1, {"enemy_spawn": true}), "both sides' texts can now tell")
	t.check(_story(_win_lair(gs, vorkan, objects_of(gs, "choir_watch")[1])).is_empty(), "the moment is told once")
	t.check(Campaign.journal_of(gs, 1).any(func(e): return e["title"] == "Paid in full"), "and kept in the chronicle")
	# Turned while the other player was moving: the card waits for the Chaos player's turn.
	var gs2 := start_at(1, "chaos", "space_marines", 22)
	var v2 := campaign_hero(gs2, 1)
	v2["class_id"] = "chaos_spawn"
	gs2.end_turn()
	var waiting: Array = Campaign.take_cards(gs2, 1)
	t.check(waiting.size() == 2 and waiting[0]["title"] == Campaign.heading_of(1) and waiting[1]["title"] == "Paid in full", "a Lord who turned out of turn is told of when his player's turn begins")
	t.check(Campaign.take_cards(gs2, 0).all(func(card): return card["title"] != "Paid in full"), "the other player is not shown the sorcerer's book")
	return true


## Chapter-to-chapter rules, over all seven chapters.
func carry_over_between_chapters() -> bool:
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
	t.check(int(v2["pp"]) == Powers.max_points(v2) and Powers.max_points(v2) > 0, "the hero starts the chapter with a full pool for its level")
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
	var second_legend: String = Campaign.chapter_def(c2)["objective"]["legend"]
	Campaign.chapter_finished(gs2, Campaign.seat_of(c2, 0))
	t.check(c2["players"][0]["legends"] == ["boots", second_legend], "the second chapter's Legend joins the first")
	t.check(Campaign.conditions_hold(c2, 0, {"spawn": true}) and c2["players"][0]["hero"]["name"].begins_with("Spawn of"), "spawndom is remembered")
	var gs3 := Campaign.next_chapter(c2, 12)
	var c3: Dictionary = gs3.data["campaign"]
	var v3 := campaign_hero(gs3, Campaign.seat_of(c3, 0))
	t.check(v3["class_id"] == "chaos_spawn" and v3["name"].begins_with("Spawn of") and v3["skills"].is_empty(), "a Spawn starts the next chapter as a Spawn")
	t.check(int(v3["pp"]) == 0 and Powers.max_points(v3) == 0, "a Spawn starts the chapter with no power points")
	t.check(c3["players"][0]["spawn"] and Campaign.take_cards(gs3, Campaign.seat_of(c3, 0)).any(func(card): return card["title"] == "Paid in full"), "a Lord who turned as the chapter ended is told of at the start of the next")
	t.check(c3["seats"] == [0, 1] and v3["army"].size() == 3, "the first player moves first again in the third chapter, with a larger escort")
	var third_legend: String = Campaign.chapter_def(c3)["objective"]["legend"]
	Campaign.chapter_finished(gs3, Campaign.seat_of(c3, 0))
	t.check(c3["players"][0]["legends"] == ["boots", second_legend, third_legend] and c3["players"][1]["legends"].is_empty(), "the third chapter's Legend joins the others")
	Campaign._give_legend(c3, 0, "boots")
	t.check(c3["players"][0]["legends"].size() == 3, "a Legend is never held twice")
	# The fourth chapter: the other player moves first again, and its warden starts fresh.
	var gs4 := Campaign.next_chapter(c3, 13)
	var c4: Dictionary = gs4.data["campaign"]
	var v4 := campaign_hero(gs4, Campaign.seat_of(c4, 0))
	t.check(c4["chapter"] == 3 and c4["seats"] == [1, 0] and gs4.data["level_cap"] == 15 and v4["army"].size() == 3, "the fourth chapter seats the other player first, with its own level cap and escort")
	t.check(not c3.has("warden") and Campaign.warden_alive(c4) and c4["warden"]["fights"] == 0, "a chapter's warden belongs to that chapter alone")
	Campaign.chapter_finished(gs4, Campaign.seat_of(c4, 0))
	t.check(c4["players"][0]["legends"] == ["boots", second_legend, third_legend, "writ"], "the fourth chapter's Legend joins the others")
	t.check(str(Campaign.daily_gifts(gs4, Campaign.seat_of(c4, 0))) == str({"req": 0, "prom": 2, "relics": 0}) and int(Campaign.daily_gifts(gs4, Campaign.seat_of(c4, 1))["prom"]) == 0, "whoever holds the Writ is paid 2 Promethium a day, and nobody else")
	t.check(int(gs4.daily_income(Campaign.seat_of(c4, 0))["prom"]) == int(gs4.daily_income(Campaign.seat_of(c4, 1))["prom"]) + 2 and Campaign.legend_name("writ", "chaos") == "The Tithe of Cinders", "it is part of the day's income, which the top bar shows")
	# The fifth chapter: the first player moves first again, and no warden is left over.
	var gs5 := Campaign.next_chapter(c4, 14)
	var c5: Dictionary = gs5.data["campaign"]
	var v5 := campaign_hero(gs5, Campaign.seat_of(c5, 0))
	t.check(c5["chapter"] == 4 and c5["seats"] == [0, 1] and gs5.data["level_cap"] == 18 and v5["army"].size() == 3, "the fifth chapter seats the first player first, with its own level cap and escort")
	t.check(not c5.has("warden") and c5["owed"].is_empty() and not c5["objective"].has("fell"), "nothing of the fourth chapter's rules is left over")
	t.check(Campaign.conditions_hold(c5, 0, {"nobody_did": "cinder_forges", "holds": "writ"}) and Campaign.conditions_hold(c5, 1, {"nobody_did": "cinder_forges"}), "the record still says that nobody lit the Great Forge, though its Legend has a holder")
	Campaign.chapter_finished(gs5, Campaign.seat_of(c5, 0))
	t.check(c5["players"][0]["legends"] == ["boots", second_legend, third_legend, "writ", "ancient"] and c5["results"][-1]["by_default"], "the fifth chapter's Legend joins the others")
	# The sixth chapter: the other player moves first again, the Ancient marches with his
	# holder, and the storm begins at its first depth.
	var gs6 := Campaign.next_chapter(c5, 15)
	var c6: Dictionary = gs6.data["campaign"]
	var v6 := campaign_hero(gs6, Campaign.seat_of(c6, 0))
	t.check(c6["chapter"] == 5 and c6["seats"] == [1, 0] and gs6.data["level_cap"] == 21, "the sixth chapter seats the other player first, with its own level cap")
	t.check(v6["army"].size() == 4 and v6["army"][-1]["unit"] == "ancient_chaos" and c6["owed"].is_empty(), "its escort has the Legend of the fifth chapter beside it")
	t.check(Campaign.gloom_depth(gs6) == 1 and not Campaign.gloom_lifted(c6) and not Campaign.gloom_spares(gs6, 0) and not Campaign.gloom_spares(gs6, 1), "its storm begins at its first depth and spares nobody")
	Campaign.chapter_finished(gs6, Campaign.seat_of(c6, 0))
	t.check(c6["players"][0]["legends"] == ["boots", second_legend, third_legend, "writ", "ancient", "shard"] and c6["results"][-1]["by_default"], "the sixth chapter's Legend joins the others")
	t.check(not Campaign.gloom_lifted(c6), "a storm that nobody ended has not lifted")
	# The seventh chapter is the last: the first player moves first again, nothing caps the
	# heroes, and whoever wins it has won the campaign, whatever went before.
	var gs7 := Campaign.next_chapter(c6, 16)
	var c7: Dictionary = gs7.data["campaign"]
	var v7 := campaign_hero(gs7, Campaign.seat_of(c7, 0))
	t.check(c7["chapter"] == 6 and c7["seats"] == [0, 1] and gs7.data["level_cap"] == 0 and Campaign.is_last_chapter(c7) and not Campaign.has_next_chapter(c7), "the seventh chapter is the last: the first player moves first, and nothing caps the heroes")
	t.check(v7["army"].size() == 4 and v7["army"][-1]["unit"] == "ancient_chaos" and v7["class_id"] == "chaos_spawn" and Campaign.gloom(c7).is_empty(), "the Ancient and the Spawn come north with their holder, and the storm stays at the pole")
	var last := Campaign.chapter_finished(gs7, Campaign.seat_of(c7, 1))
	t.check(last["last"] and last["winner"] == 1 and String(last["legend"]) == "" and c7["players"][0]["legends"].size() == 6 and c7["players"][1]["legends"].is_empty(), "the last chapter gives no Legend")
	t.check(c7["players"][0]["wins"] == 6 and c7["players"][1]["wins"] == 1 and c7["results"].size() == 7, "and its winner need not have won any chapter before it")
	var endings := Campaign.ending_cards(c7)
	t.check(endings.size() == 2 and endings[0]["cp"] == 0 and endings[0]["title"] == "The Eighth Hour: Defeat" and endings[0]["by"] == "From the grimoire of Ahzrael" and endings[1]["cp"] == 1 and endings[1]["title"] == "The Debt of the Ancient: Victory", "the loser's ending is told first, and a Spawn's is told by the sorcerer")
	t.check(endings.size() == 2 and endings[1]["text"].contains("beaten on Cindrael more often than not") and endings[1]["text"].contains("was held open for about the length of a word") and endings[0]["text"].contains("We won more fields on this world than we lost."), "and both endings count the chapters as they were won")
	return true


## A first chapter in which the first campaign player's hero has risen to level 9, has
## studied in a Great Shrine, holds one power back, wears five relics and has two more in
## the pack. Returns [the game, the hero].
func _learned_and_laden(f0: String, f1: String, seed: int) -> Array:
	var gs := Campaign.start(players(f0, f1), seed)
	var hero := campaign_hero(gs, 0)
	gs.data["level_cap"] = 0
	var saved_chance = GameData.chaos_boons["spawn_chance_pct"]
	GameData.chaos_boons["spawn_chance_pct"] = 0
	gs.grant_xp(hero, HeroStats.xp_for_level(9) - int(hero["xp"]))
	GameData.chaos_boons["spawn_chance_pct"] = saved_chance
	while hero["pending_levels"] > 0 and not hero["offer"].is_empty():
		gs.choose_skill(hero, 0)
	hero["skills"][String(Powers.discipline(hero)["skill"])] = 3
	Powers.sync(hero, 4)
	gs.set_power_enabled(hero, String(hero["powers"][-1]), false)
	for id in GameData.artifacts:
		if GameState.artifact_problem(hero, id) != "":
			continue
		var free: bool = GameState.artifact_slots(id).any(func(slot): return not hero["artifacts"].has(slot))
		if free or (hero["artifacts"].size() == 5 and hero["pack"].size() < 2):
			gs.give_artifact(hero, id)
	return [gs, hero]


## What a hero takes from chapter to chapter of powers and relics is one line of the
## campaign's data ("carry"). Every setting of it is tried here, so that the line can be
## changed without a change to the rules.
func powers_and_relics_between_chapters() -> bool:
	var saved: Dictionary = Campaign.data.get("carry", {}).duplicate(true)
	t.check(saved.get("powers", false) is bool and ["worn", "all", "none"].has(String(saved.get("relics", "none"))), "the campaign's data says what a hero keeps of powers and relics (%s)" % str(saved))
	for setting in [{"powers": true, "relics": "worn"}, {"powers": true, "relics": "all"}, {"powers": true, "relics": "none"}, {"powers": false, "relics": "worn"}, {"powers": false, "relics": "none"}, {}]:
		Campaign.data["carry"] = setting
		var keeps_powers := bool(setting.get("powers", false))
		var relics := String(setting.get("relics", "none"))
		var what := "powers %s, relics %s" % ["kept" if keeps_powers else "not kept", relics]
		var made := _learned_and_laden("sororitas", "space_marines", 21)
		var gs: GameState = made[0]
		var hero: Dictionary = made[1]
		var powers: Array = hero["powers"].duplicate()
		var off: Array = hero["powers_off"].duplicate()
		var worn: Dictionary = hero["artifacts"].duplicate()
		var pack: Array = hero["pack"].duplicate()
		var stats := HeroStats.compute(hero)
		t.check(powers.size() >= 4 and off.size() == 1 and int(hero["studied"]) == 4 and worn.size() == 5 and pack.size() == 2, "a hero of the first chapter has learned powers, holds one back, wears five relics and packs two (%d powers, %d worn, %d packed)" % [powers.size(), worn.size(), pack.size()])
		var c: Dictionary = gs.data["campaign"]
		# The other player wins the chapter and its Legend: nothing here depends on winning.
		Campaign.chapter_finished(gs, Campaign.seat_of(c, 1))
		t.check(c["players"][0]["hero"].has("powers") == keeps_powers and c["players"][0]["hero"].has("artifacts") == (relics != "none") and c["players"][0]["hero"].has("pack") == (relics == "all"), "the record of the chapter holds what is carried and nothing else (%s)" % what)
		var gs2 := Campaign.next_chapter(c, 22)
		var c2: Dictionary = gs2.data["campaign"]
		var seat := Campaign.seat_of(c2, 0)
		var h2 := campaign_hero(gs2, seat)
		play_to(gs2, 1, seat)
		if keeps_powers:
			t.check(h2["powers"] == powers and h2["powers_off"] == off and int(h2["studied"]) == 4, "the powers learned, the one held back and the hall studied in come along (%s)" % what)
		else:
			t.check(h2["powers"].size() < powers.size() and h2["powers"].has(String(Powers.discipline(h2)["starter"])) and h2["powers_off"].is_empty() and int(h2["studied"]) == 0, "the hero begins with what a new hero of her rank knows, and no more (%s)" % what)
		t.check(h2["artifacts"] == (worn if relics != "none" else {}) and h2["pack"] == (pack if relics == "all" else []), "the relics worn and the pack are as the rule has them (%s: %d worn, %d packed)" % [what, h2["artifacts"].size(), h2["pack"].size()])
		t.check((HeroStats.compute(h2) == stats) == (relics != "none"), "and the hero is as strong as she was only with her relics on (%s)" % what)
		t.check(Powers.points(h2) == Powers.max_points(h2) and Powers.max_points(h2) > 0, "her pool is full on her first day, whatever she wears (%s: %d of %d)" % [what, Powers.points(h2), Powers.max_points(h2)])
		t.check(int(h2["level"]) == 9 and h2["army"].size() == 2 and h2["bonus"]["attack"] == 0, "and nothing else of the carry-over changes (%s)" % what)
	# A Lord who has become a Spawn has no mind for powers and wears nothing, whatever the
	# rule says: what he wore went into his pack, and comes along only if packs do.
	for setting in [{"powers": true, "relics": "all"}, {"powers": true, "relics": "worn"}, {"powers": false, "relics": "none"}]:
		Campaign.data["carry"] = setting
		var what := str(setting)
		var made := _learned_and_laden("chaos", "space_marines", 23)
		var gs: GameState = made[0]
		var lord: Dictionary = made[1]
		var owned := GameState.artifacts_of(lord).size()
		var saved_chance = GameData.chaos_boons["spawn_chance_pct"]
		GameData.chaos_boons["spawn_chance_pct"] = 100
		gs.grant_xp(lord, HeroStats.xp_for_level(int(lord["level"]) + 1) - int(lord["xp"]))
		GameData.chaos_boons["spawn_chance_pct"] = saved_chance
		t.check(lord["class_id"] == "chaos_spawn" and owned == 7 and lord["artifacts"].is_empty() and lord["pack"].size() == 7, "a Lord with seven relics becomes a Spawn, and all seven are in its pack")
		var c: Dictionary = gs.data["campaign"]
		Campaign.chapter_finished(gs, Campaign.seat_of(c, 1))
		var gs2 := Campaign.next_chapter(c, 24)
		var c2: Dictionary = gs2.data["campaign"]
		var seat := Campaign.seat_of(c2, 0)
		var spawn := campaign_hero(gs2, seat)
		play_to(gs2, 1, seat)
		t.check(spawn["class_id"] == "chaos_spawn" and spawn["powers"].is_empty() and spawn["powers_off"].is_empty() and Powers.max_points(spawn) == 0 and Powers.points(spawn) == 0, "a Spawn begins the next chapter with no power on its list (%s)" % what)
		t.check(spawn["artifacts"].is_empty() and spawn["pack"].size() == (7 if String(setting["relics"]) == "all" else 0), "it wears nothing, and drags its pack along only where packs are carried (%s: %d)" % [what, spawn["pack"].size()])
	# A campaign saved before the rule was there has heroes on record without those keys.
	Campaign.data["carry"] = {"powers": true, "relics": "all"}
	var old := _learned_and_laden("orks", "sororitas", 25)
	var old_gs: GameState = old[0]
	var old_c: Dictionary = old_gs.data["campaign"]
	Campaign.chapter_finished(old_gs, Campaign.seat_of(old_c, 0))
	for k in ["powers", "powers_off", "studied", "artifacts", "pack"]:
		old_c["players"][0]["hero"].erase(k)
	var old_gs2 := Campaign.next_chapter(old_c, 26)
	var boss := campaign_hero(old_gs2, Campaign.seat_of(old_gs2.data["campaign"], 0))
	t.check(int(boss["level"]) == 9 and boss["powers"].has(String(Powers.discipline(boss)["starter"])) and boss["artifacts"].is_empty() and boss["pack"].is_empty(), "a hero recorded before the rule existed begins the next chapter as a hero did then")
	# A chapter's usual end: the loser's last stronghold is stormed with the loser's hero in
	# it. The game then counts every hero of the loser as fallen, so the loser's record is a
	# dead hero's, and the victor has taken the finest relic from the body. He wears it at
	# once only if his faction can use it and the slot is free; a trophy in the pack stays
	# behind like the rest of the pack.
	Campaign.data["carry"] = {"powers": true, "relics": "worn"}
	for case in [{"victor": "space_marines", "usable": true, "laden": false}, {"victor": "space_marines", "usable": true, "laden": true}, {"victor": "orks", "usable": false, "laden": false}]:
		var what := "the victor is of the %s, %s use the trophy and has his slots %s" % [case["victor"], "can" if case["usable"] else "cannot", "taken" if case["laden"] else "free"]
		var made := _learned_and_laden("sororitas", String(case["victor"]), 27)
		var gs: GameState = made[0]
		var loser: Dictionary = made[1]
		var c: Dictionary = gs.data["campaign"]
		var victor := campaign_hero(gs, Campaign.seat_of(c, 1))
		loser["artifacts"] = {}
		loser["pack"] = []
		for id in GameData.artifacts:
			if GameState.artifact_problem(loser, id) == "" and (GameState.artifact_problem(victor, id) == "") == bool(case["usable"]):
				gs.give_artifact(loser, id)
		if case["laden"]:
			for id in GameData.artifacts:
				if GameState.artifact_problem(victor, id) == "" and not GameState.artifacts_of(loser).has(id) and GameState.artifact_slots(id).any(func(slot): return not victor["artifacts"].has(slot)):
					gs.give_artifact(victor, id)
		var powers: Array = loser["powers"].duplicate()
		var towns: Array = gs.towns_of(Campaign.seat_of(c, 0))
		t.check(towns.size() == 1 and gs.hero_at(towns[0]["pos"]) == loser and loser["artifacts"].size() == 5 and victor["artifacts"].size() == (5 if case["laden"] else 0), "the loser's hero stands in her last stronghold with five relics on (%s)" % what)
		var battle := gs._siege_battle(victor, towns[0])
		var trophies: Array = gs.finish_battle(battle, _decided(battle, true)).filter(func(e): return e["type"] == "message" and e["title"] == "Trophy")
		t.check(trophies.size() == 1 and int(gs.data["winner"]) == Campaign.seat_of(c, 1) and not loser["alive"], "the stronghold falls, the chapter is won and the victor takes a trophy (%s)" % what)
		var trophy: String = trophies[0]["artifact"]
		var left: Dictionary = loser["artifacts"].duplicate()
		var kept: Dictionary = victor["artifacts"].duplicate()
		t.check(not GameState.artifacts_of(loser).has(trophy) and kept.values().has(trophy) == (bool(case["usable"]) and not case["laden"]) and victor["pack"].has(trophy) != kept.values().has(trophy), "the trophy is worn at once only by a victor who can use it and has the slot free (%s)" % what)
		Campaign.chapter_finished(gs, int(gs.data["winner"]))
		var gs2 := Campaign.next_chapter(c, 28)
		var c2: Dictionary = gs2.data["campaign"]
		var loser2 := campaign_hero(gs2, Campaign.seat_of(c2, 0))
		var victor2 := campaign_hero(gs2, Campaign.seat_of(c2, 1))
		t.check(loser2["alive"] and int(loser2["level"]) == 9 and loser2["powers"] == powers and loser2["artifacts"] == left and loser2["pack"].is_empty(), "a hero who lay dead when the chapter ended brings her powers and the relics that the victor left on her (%s: %d worn)" % [what, loser2["artifacts"].size()])
		t.check(victor2["artifacts"] == kept and victor2["pack"].is_empty() and not GameState.artifacts_of(loser2).has(trophy), "the victor has the trophy in the next chapter only if he wore it when the chapter ended, and the loser never has it back (%s)" % what)
	Campaign.data["carry"] = saved
	return true


## Some guards hold a relic for the hero who beats them (decision 0013, "Relics with the
## guards"): on every map and on both sides of it, only where guards stand, never at a
## place of the story objective, and of a kind that does not get poorer as the campaign
## goes on. The relic is one that the hero who wins it can wear, and what a campaign hero
## wears goes with it into the next chapter.
func relics_with_the_guards() -> bool:
	var kinds: Array = ["common", "uncommon", "rare", "great", "legendary"]
	var names: Dictionary = GameData.artifact_rules["pool_names"]
	var best_so_far := 0
	for ch in Campaign.data["chapters"]:
		var places: Array = GameData.load_map(ch["map"])["objects"].filter(func(o): return o.has("artifact"))
		t.check(places.size() >= 2 and places.size() % 2 == 0, "%s: guards on both sides hold a relic (%d places)" % [ch["map"], places.size()])
		var best := 0
		for o in places:
			var def := GameData.object_def(o["type"])
			t.check(def["kind"] == "lair" and not o.get("guards", []).is_empty(), "%s: the relic at %s has guards" % [ch["map"], str(o["pos"])])
			t.check(not Campaign.objective_places(ch).has(o["type"]), "%s: no relic waits at a place of the story objective (%s)" % [ch["map"], o["type"]])
			t.check(GameData.artifact_rules["pools"].has(o["artifact"]) and names.has(o["artifact"]), "%s: %s is a kind of relic that the map can name" % [ch["map"], o["artifact"]])
			# The map tells of the relic (the hover line and the glint), so the definition's text must not.
			t.check(not def.has("artifact") and not def.has("pool") and not "relic" in String(def["text"]), "%s: %s is not said to hold a relic wherever it stands" % [ch["map"], o["type"]])
			best = maxi(best, kinds.find(o["artifact"]))
		t.check(best >= best_so_far, "%s: its best relic is no poorer than the chapter's before (%s)" % [ch["map"], kinds[best]])
		best_so_far = best
	t.check(best_so_far == kinds.find("legendary"), "the last chapter holds the best there is")

	# In a game, chapter 2: the larger Den of the Turned on each side (and a boss lair on each
	# side, decision 0023).
	var gs := start_at(1, "space_marines", "orks")
	var c: Dictionary = gs.data["campaign"]
	var dens: Array = gs.data["objects"].filter(func(o): return o.has("artifact") and o["type"] == "turned_den")
	t.check(dens.size() == 2 and dens.all(func(o): return o["type"] == "turned_den" and GameState.relic_words(o) == "a common relic"), "chapter 2 begins with a common relic in the larger Den of the Turned on each side")
	t.check(int(Campaign.chapter_card(gs)["relic_guards"]) == 2 and int(Campaign.chapter_card(start_at(6))["relic_guards"]) == 3, "the chapter's card can say how many guards on each side hold a relic: two in chapter 2, three in chapter 7")
	for seat in 2:
		var hero := campaign_hero(gs, seat)
		var town: Dictionary = gs.towns_of(seat)[0]
		var mine: Array = dens.duplicate()
		mine.sort_custom(func(a, b): return Hex.distance(a["pos"], town["pos"]) < Hex.distance(b["pos"], town["pos"]))
		var den: Dictionary = mine[0]
		var found: Array = _win_lair(gs, hero, den).filter(func(e): return e["type"] == "message" and e.get("title", "") == "Relic found")
		t.check(found.size() == 1 and den["cleared"] and GameState.relic_words(den) == "", "the hero who beats the den finds its relic, and the den holds none after")
		if found.is_empty():
			continue
		var id: String = found[0]["artifact"]
		t.check(GameData.artifact(id)["rarity"] == "common" and GameState.artifact_problem(hero, id) == "" and hero["artifacts"].values().has(id) and hero["pack"].is_empty(),
			"it is a common relic that this hero can wear, and it is put on at once (%s)" % id)
	t.check(dens[0]["pos"] != dens[1]["pos"] and not gs.data["objects"].any(func(o): return o.has("artifact") and o["type"] == "turned_den"), "each side had its own")
	t.check(int(Campaign.chapter_card(gs)["relic_guards"]) == 2, "the card counts the guards as the map was made: its number is the same when both relics are won")
	var first := campaign_hero(gs, Campaign.seat_of(c, 0))
	var worn: Dictionary = first["artifacts"].duplicate()
	Campaign.chapter_finished(gs, Campaign.seat_of(c, 0))
	var gs3 := Campaign.next_chapter(c, 9)
	var c3: Dictionary = gs3.data["campaign"]
	t.check(worn.size() == 1 and campaign_hero(gs3, Campaign.seat_of(c3, 0))["artifacts"] == worn, "and the hero wears it in the next chapter")
	t.check(gs3.data["objects"].filter(func(o): return o.has("artifact") and o["type"] == "feral_camp").size() == 2, "where the larger Feral Ork Camp on each side holds the next")
	return true


## A chapter is handed over with its first turn begun for the chapter as it stands: the
## campaign is attached and both heroes are as they were carried over. The game is set up
## before either is true, so what its first turn did too early has to be done again.
## Every chapter's boss lair has a story in each faction's voice: once when a player first
## sees one (texts "sighted"), and once when the player first beats one ("first_clear").
## Seen on a march, the text comes as an event that does not stop the march; seen when a
## turn begins, it waits as a card. The computer is told nothing.
func the_monsters_in_the_story() -> bool:
	for ch in Campaign.data["chapters"]:
		var sc: Dictionary = Campaign.texts["chapters"][ch["id"]]
		var bosses: Array = []
		for o in GameData.load_map(String(ch["map"]))["objects"]:
			if o["type"] != "town" and bool(GameData.object_def(o["type"]).get("boss", false)) and not bosses.has(o["type"]):
				bosses.append(o["type"])
		t.check(bosses.size() == 1, "%s has one kind of boss lair (%s)" % [ch["id"], str(bosses)])
		for f in GameData.faction_ids():
			for key in ["sighted", "first_clear"]:
				t.check(not bosses.is_empty() and sc.get(key, {}).get(bosses[0], {}).has(f), "%s tells the %s of its %s (%s)" % [ch["id"], f, bosses[0] if not bosses.is_empty() else "boss lair", key])
	# Chapter 1: Red's Canoness comes in sight of an Overlord's Vault on a march.
	var gs := Campaign.start(players("sororitas", "orks"), 21)
	var c: Dictionary = gs.data["campaign"]
	var vaults := objects_of(gs, "overlord_vault")
	var aurelia := campaign_hero(gs, 0)
	var steps := _into_sight(gs, aurelia, vaults[0]["pos"])
	t.check(steps.size() == 2, "a march of one step brings the vault into sight")
	aurelia["pos"] = steps[0]
	aurelia["move_left"] = 99
	var res := gs.move_hero(aurelia, [steps[1]])
	var told := _story(res["events"])
	t.check(res["battle"] == null and aurelia["pos"] == steps[1], "the march goes on")
	t.check(told.size() == 1 and told[0].get("sighted", false) and told[0]["title"] == "Overlord's Vault" and told[0]["text"].contains("The Dogmata named them: the Necron"), "the Hagiolater tells what was seen, on the march")
	t.check(c["players"][0]["journal"][-1]["text"].contains("the Necron"), "and the chronicle keeps it")
	aurelia["pos"] = steps[0]
	t.check(_story(gs.move_hero(aurelia, [steps[1]])["events"]).is_empty(), "it is told once")
	var twin := _into_sight(gs, aurelia, vaults[1]["pos"])
	aurelia["pos"] = twin[0]
	t.check(twin.size() == 2 and _story(gs.move_hero(aurelia, [twin[1]])["events"]).is_empty(), "the twin vault is not told again")
	# Blue's Warboss stands in sight of a vault when Blue's turn begins: a card waits.
	var grukk := campaign_hero(gs, 1)
	grukk["pos"] = _into_sight(gs, grukk, vaults[1]["pos"])[1]
	gs.end_turn()
	var cards: Array = c["cards"][1].filter(func(k): return k["title"] == "Overlord's Vault")
	t.check(cards.size() == 1 and cards[0]["text"].contains("metal skellies"), "seen when a turn begins, the Orks' card waits for the handover")
	# Blue beats a vault: the first one is told, in Nizzit's voice, after the spoils.
	var ev := _win_lair(gs, grukk, vaults[1])
	told = _story(ev)
	t.check(told.size() == 1 and told[0]["title"] == "Overlord's Vault" and told[0]["text"].contains("big skelly") and ev[-1] == told[0], "beating it is told, last")
	t.check(ev.any(func(e): return String(e.get("text", "")).contains("rise again in week")), "beside the word that its lord will rise again")
	vaults[0]["cleared"] = false
	t.check(_story(_win_lair(gs, grukk, vaults[0])).is_empty(), "the second vault the same player beats is not told")
	# Against the computer, nothing is told to the computer.
	var gs2 := Campaign.start([{"name": "Red", "faction": "chaos"}, {"name": "Blue", "faction": "space_marines", "ai": "normal"}], 22)
	var c2: Dictionary = gs2.data["campaign"]
	var varn := campaign_hero(gs2, 1)
	var near := _into_sight(gs2, varn, objects_of(gs2, "overlord_vault")[0]["pos"])
	varn["pos"] = near[0]
	varn["move_left"] = 99
	gs2.data["current"] = 1
	t.check(_story(gs2.move_hero(varn, [near[1]])["events"]).is_empty() and not c2["seen"].keys().any(func(k): return String(k).begins_with("sighted:")), "the computer is told nothing")
	return true


## Two cells next to each other, free to stand on: from the first `hero` does not see
## `target`, from the second it does. [] if there are none.
func _into_sight(gs: GameState, hero: Dictionary, target: Vector2i) -> Array:
	var sight := int(HeroStats.compute(hero)["sight"])
	for y in gs.data["height"]:
		for x in gs.data["width"]:
			var a := Vector2i(x, y)
			if Hex.distance(a, target) != sight + 1 or not _free(gs, a):
				continue
			for b in Hex.neighbors(a):
				if Hex.distance(b, target) == sight and _free(gs, b):
					return [a, b]
	return []


func _free(gs: GameState, cell: Vector2i) -> bool:
	return gs.in_bounds(cell) and gs.move_cost(cell) > 0 and gs.object_at(cell) == null and gs.town_at(cell) == null and gs.hero_at(cell) == null


## A campaign can begin at any chapter, with a ready-made hero for each side: the level the
## chapter before it caps at, the class's typical skills and every power they allow, a Chaos
## Lord's boons (never a Spawn), and the relics of the places on its side that hold one in
## the chapters before. The players say how each earlier chapter went (by default the two
## sides take turns), and the story reads as it would after those chapters.
func starting_at_a_later_chapter() -> bool:
	t.check(Campaign.ready_level(0) == 1 and Campaign.ready_level(3) == 12 and Campaign.ready_level(6) == 21, "a ready-made hero has the level cap of the chapter before")
	var first := Campaign.start_at(players("sororitas", "orks"), 0, [], 30)
	t.check(int(first.data["campaign"]["chapter"]) == 0 and not first.data["campaign"].has("started_at"), "the first chapter is the ordinary start")
	# Chapter 5, as the two sides took turns: Red won chapters 1 and 3, Blue 2 and 4.
	var gs := Campaign.start_at(players("chaos", "space_marines"), 4, [], 31)
	var c: Dictionary = gs.data["campaign"]
	t.check(int(c["chapter"]) == 4 and Campaign.chapter_def(c)["id"] == "sleeping_ancient" and int(gs.data["level_cap"]) == 18, "the campaign begins at chapter 5")
	t.check(c["results"].map(func(r): return int(r["winner"])) == [0, 1, 0, 1] and c["players"][0]["wins"] == 2 and c["players"][1]["wins"] == 2, "the earlier chapters were won in turn")
	t.check(c["players"][0]["legends"] == ["boots", "hand"] and c["players"][1]["legends"] == ["hymn", "writ"], "each winner holds that chapter's Legend")
	t.check(Campaign.objective_by(c, "cinder_forges") == 1 and Campaign.objective_by(c, "landfall") == 0, "and completed its story objective")
	for cp in 2:
		var hero := campaign_hero(gs, Campaign.seat_of(c, cp))
		var who := String(c["players"][cp]["faction"])
		t.check(int(hero["level"]) == 15 and int(hero["xp"]) == HeroStats.xp_for_level(15) and int(hero["pending_levels"]) == 0, "the %s hero starts at level 15 with nothing left to choose" % who)
		t.check(str(hero["skills"]) == str(Balance.typical_hero(String(hero["class_id"]), 15)["skills"]) and not hero["powers"].is_empty(), "with the typical skills of its class and their powers (%s)" % who)
		t.check(hero["artifacts"].size() >= 3 and hero.get("pack", []).is_empty(), "wearing the relics of its side of the maps, and no pack (%s: %s)" % [who, str(hero["artifacts"])])
		t.check(hero["name"] == "%s %s" % [GameData.hero_classes[hero["class_id"]]["name"], c["players"][cp]["hero_name"]], "named as the player chose (%s)" % hero["name"])
	var lord := campaign_hero(gs, Campaign.seat_of(c, 0))
	t.check(lord["class_id"] == "chaos_lord" and lord["boons"].size() == 14 and not c["players"][0]["spawn"], "the Chaos Lord has a boon for every level he rose, and is no Spawn")
	var opening: Array = c["cards"][Campaign.seat_of(c, 1)]
	t.check(opening.size() == 1 and Campaign.conditions_hold(c, 1, {"won_last": true}) and Campaign.conditions_hold(c, 0, {"won_last": false}), "Blue won the chapter before and reads that opening")
	t.check(Campaign.history_lines(c).size() == 4 and Campaign.history_lines(c)[3] == "The Cinder Forges: Blue won, and holds The Forge-Master's Seal.", "the chapter card tells how the earlier chapters went (%s)" % str(Campaign.history_lines(c)))
	# The same ready-made hero for both sides: drawn alike, whatever the seed.
	var a := Campaign.ready_hero("orks", 12, 3, 7)
	t.check(str(a) == str(Campaign.ready_hero("orks", 12, 3, 7)), "a ready-made hero is the same for the same seed")
	# Which places its relics come from is the campaign's "ready_made" "relics".
	var guards := 0
	var all := 0
	for ci in 3:
		guards += Campaign.relic_pools(false)[ci].size()
		all += Campaign.relic_pools()[ci].size()
	t.check(guards > 0 and all == guards + 3, "a side has one boss lair's relic in each chapter besides its guards' (%d of %d)" % [guards, all])
	Campaign.data["ready_made"]["relics"] = "none"
	t.check(Campaign.ready_hero("orks", 12, 3, 7)["artifacts"].is_empty(), "with 'none' a ready-made hero wears no relic")
	Campaign.data["ready_made"]["relics"] = "all"
	# The players' own account: in chapter 3 the loser completed the objective; in chapter 4 nobody did.
	var history := Campaign.default_history(4)
	history[2] = {"winner": 0, "legend_by": 1, "by_default": false}
	history[3] = {"winner": 0, "legend_by": 1, "by_default": true}
	var gs2 := Campaign.start_at(players("sororitas", "orks"), 4, history, 32)
	var c2: Dictionary = gs2.data["campaign"]
	t.check(c2["players"][1]["legends"].has("hand") and c2["players"][0]["legends"].has("writ") and c2["players"][0]["wins"] == 3, "a Legend goes to the side that completed the objective, or to the winner when nobody did")
	t.check(Campaign.objective_by(c2, "sanctorum") == 1 and Campaign.objective_by(c2, "cinder_forges") == -1 and Campaign.conditions_hold(c2, 0, {"nobody_did": "cinder_forges"}), "and the story knows who did what")
	t.check(Campaign.history_lines(c2)[2] == "The Sanctorum of Saint Ilsabet: Red won; Blue completed the story objective and holds Da 'Ard 'And." and Campaign.history_lines(c2)[3] == "The Cinder Forges: Red won, and holds The Forge Writ; nobody completed the story objective.", "the card says so (%s)" % str(Campaign.history_lines(c2)))
	# Chapter 6: the Ancient joins its holder. Chapter 7: both heroes have their titles.
	var gs3 := Campaign.start_at(players("orks", "sororitas"), 5, [], 33)
	var c3: Dictionary = gs3.data["campaign"]
	t.check(campaign_hero(gs3, Campaign.seat_of(c3, 0))["army"].any(func(st): return st["unit"] == "ancient_ork"), "the holder of the Ancient leads him from the first day")
	var gs4 := Campaign.start_at(players("space_marines", "chaos"), 6, [], 34)
	var c4: Dictionary = gs4.data["campaign"]
	t.check(Campaign.is_last_chapter(c4) and Campaign.is_titled(c4["players"][0]) and Campaign.is_titled(c4["players"][1]) and c4["results"].size() == 6, "the last chapter begins with both heroes titled and six chapters told")
	for value in _all_texts(Campaign.chapter_texts(c4).get("opening_won", {}), "space_marines"):
		t.check(not Campaign.resolve(c4, 0, value).contains("{"), "the openings resolve")
	# It is a campaign like any other from there: it saves, and the chapter after it has no history.
	var path := "user://test_campaign_later.tres"
	t.check(gs.save_to(path) == OK and var_to_str(GameState.load_from(path).data) == var_to_str(gs.data), "it saves and loads")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Campaign.chapter_finished(gs, Campaign.seat_of(c, 0))
	var next := Campaign.next_chapter(c, 35)
	t.check(int(next.data["campaign"]["chapter"]) == 5 and Campaign.history_lines(next.data["campaign"]).is_empty() and next.data["campaign"]["results"].size() == 5, "the next chapter follows on, and its card tells no history")
	return true


func the_first_day_of_a_chapter() -> bool:
	var purse: Dictionary = GameData.world["start_resources"]
	# Red wins every chapter and so holds every Legend, the Forge Writ among them from the
	# fifth chapter on. Both heroes learn to raise tithes, and Red's to see a long way. The
	# Warboss of the Blood Axes sees further than his stronghold does, until chapter 6's
	# Pall takes that from him: there a new hero would have seen more than he may.
	var gs := Campaign.start([{"name": "Red", "faction": "sororitas"}, {"name": "Blue", "faction": "orks", "subfaction": "blood_axes"}], 5)
	var writ: Array = []
	var tithes := 0
	var levels: Array = []
	for chapter in Campaign.chapter_count():
		var c: Dictionary = gs.data["campaign"]
		var places: Array = Campaign.objective_places(Campaign.chapter_def(c))
		var marked: Array = gs.data["objects"].filter(func(o): return places.has(o["type"]))
		for turn in 2:
			var seat := gs.current_index()
			var who := "chapter %d, the player who moves %s" % [chapter + 1, "first" if turn == 0 else "second"]
			var p: Dictionary = gs.player(seat)
			var hero := campaign_hero(gs, seat)
			var income := gs.daily_income(seat)
			var want := {}
			for k in purse:
				want[k] = int(purse[k]) + int(income.get(k, 0))
			t.check(p["res"] == want, "%s begins with the starting resources and one day's income as the chapter stands (has %s, the day pays %s)" % [who, str(p["res"]), str(income)])
			if p["res"] == want and int(Campaign.daily_gifts(gs, seat)["prom"]) == 2:
				writ.append([chapter + 1, turn])
			if p["res"] == want and int(HeroStats.compute(hero)["income_req"]) >= 300:
				tithes += 1
			var seen := gs.visible_cells(seat)
			var known: Dictionary = p["explored"]
			var stray := 0
			for cell in known:
				if not seen.has(cell) and not marked.any(func(o): return Hex.distance(o["pos"], cell) <= 1):
					stray += 1
			var missing := 0
			for cell in seen:
				if not known.has(cell):
					missing += 1
			t.check(stray == 0 and missing == 0 and not known.is_empty(), "%s knows what is in sight and the places of the objective, no more and no less (%d too many, %d missing)" % [who, stray, missing])
			# Whatever a day's start does for a hero has been done: doing it again changes none.
			var again := GameState.new()
			again.data = str_to_var(var_to_str(gs.data))
			var was := var_to_str(again.heroes_of(seat))
			again.begin_turn()
			t.check(var_to_str(again.heroes_of(seat)) == was and hero["move_left"] == HeroStats.compute(hero)["move"], "%s has a hero whose day has begun (level %d)" % [who, hero["level"]])
			if turn == 0:
				gs.end_turn()
		if not Campaign.has_next_chapter(c):
			break
		# Both heroes end the chapter at its level cap, with the skills named above and
		# their other choices still to make.
		for seat in 2:
			gs.grant_xp(campaign_hero(gs, seat), 999999)
		campaign_hero(gs, Campaign.seat_of(c, 0))["skills"].merge({"requisition": 2, "scouting": 4}, true)
		campaign_hero(gs, Campaign.seat_of(c, 1))["skills"].merge({"requisition": 3}, true)
		levels.append(mini(int(campaign_hero(gs, 0)["level"]), int(campaign_hero(gs, 1)["level"])))
		Campaign.chapter_finished(gs, Campaign.seat_of(c, 0))
		gs = Campaign.next_chapter(c, 6 + chapter)
	t.check(writ == [[5, 0], [6, 1], [7, 0]], "the Forge Writ pays its 2 Promethium on the first day of chapters 5 to 7, whether its holder moves first or second (%s)" % str(writ))
	t.check(tithes == 12, "from the second chapter on the first day pays what the campaign hero's own skill brings in, to both players (%d of 12 first turns)" % tithes)
	t.check(levels == [6, 9, 12, 15, 18, 21], "and the heroes whose first days these were had risen to each chapter's cap (%s)" % str(levels))
	return true


## One of the two campaign players can be the computer ("ai": a level of data/ai.json). It
## stays the computer through every chapter, whichever seat it moves from, and plays each
## by the game's rules. Nothing is told to it and nothing waits for it: the cards, the
## chronicle and the ending are the person's alone, a place's inscription waits for the
## person, and the warden's fight with its hero is not kept to be shown.
func the_computer_takes_a_seat() -> bool:
	t.check(Campaign.setup_problem("orks", "chaos", "", "normal") == "" and Campaign.setup_problem("orks", "chaos", "hard", "") == "", "either of the two players can be the computer")
	t.check(Campaign.setup_problem("orks", "chaos", "easy", "normal") != "", "but not both: somebody has to read the story")
	t.check(Campaign.setup_problem("orks", "orks", "", "normal") != "", "and the two factions must still differ")
	var gs := Campaign.start([{"name": "Red", "faction": "space_marines"}, {"name": "Evil Sunz", "faction": "orks", "ai": "normal"}], 11)
	var c: Dictionary = gs.data["campaign"]
	t.check(not Campaign.is_computer(c, 0) and Campaign.is_computer(c, 1), "the campaign knows which of its two players the computer is")
	var openings := 0
	for chapter in Campaign.chapter_count():
		c = gs.data["campaign"]
		var mine := Campaign.seat_of(c, 0)
		var its := Campaign.seat_of(c, 1)
		var where := "chapter %d" % (chapter + 1)
		t.check(its == 1 - chapter % 2 and AIPlayer.is_ai(gs, its) and not AIPlayer.is_ai(gs, mine) and AIPlayer.humans(gs) == [mine], "%s: the computer moves from seat %d, and is the computer there" % [where, its])
		t.check(String(gs.player(its)["ai"]) == "normal" and gs.player(its)["name"] == "Evil Sunz", "%s: at the level and under the name it was given" % where)
		t.check(c["cards"][its].is_empty() and c["cards"][mine].size() == 1 and c["cards"][mine][0]["title"] == Campaign.chapter_heading(c), "%s: an opening waits for the person and none for the computer" % where)
		t.check(Campaign.reader_seat(gs) == mine, "%s: the first thing read is the person's, whoever moves first" % where)
		openings += c["cards"][mine].size()
		# Three days: the computer plays its turns, the person lets theirs pass.
		var home: Dictionary = gs.towns_of(its)[0]
		var built: int = home["buildings"].size()
		for _turn in 6:
			if gs.current_index() == its:
				t.check(Campaign.reader_seat(gs) == mine, "%s: the story on the screen stays the person's while the computer moves" % where)
				AIPlayer.play_turn(gs)
			else:
				t.check(Campaign.reader_seat(gs) == mine, "%s: and is the person's on their own turn" % where)
				Campaign.take_cards(gs, mine)
			if gs.is_game_over():
				break
			gs.end_turn()
		var hero := campaign_hero(gs, its)
		t.check(home["buildings"].size() > built or hero["pos"] != home["pos"], "%s: the computer built or marched in its first three days" % where)
		t.check(c["cards"][its].is_empty() and c["players"][1]["journal"].is_empty(), "%s: nothing was told to the computer and nothing waits for it" % where)
		t.check(not c["seen"].keys().any(func(k): return String(k).begins_with("site:")), "%s: no place's inscription was used up by it" % where)
		if not Campaign.has_next_chapter(c):
			break
		Campaign.chapter_finished(gs, mine if chapter % 2 == 0 else its)
		gs = Campaign.next_chapter(c, 12 + chapter)
	c = gs.data["campaign"]
	t.check(openings == Campaign.chapter_count() and c["players"][0]["journal"].size() >= openings, "the person read an opening in every chapter, and their chronicle kept them (%d entries)" % c["players"][0]["journal"].size())
	var path := "user://test_campaign_computer.tres"
	t.check(gs.save_to(path) == OK, "a campaign against the computer saves")
	var loaded := GameState.load_from(path)
	t.check(loaded != null and Campaign.is_computer(loaded.data["campaign"], 1) and AIPlayer.is_ai(loaded, Campaign.seat_of(loaded.data["campaign"], 1)), "and the save keeps who the computer is")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# A place's inscription: the computer comes first and reads nothing, the person reads it.
	gs = Campaign.start([{"name": "Bad Moons", "faction": "orks", "ai": "easy"}, {"name": "Blue", "faction": "sororitas"}], 9)
	c = gs.data["campaign"]
	var gate: Dictionary = objects_of(gs, "pilgrims_gate")[0]
	gs._visit(campaign_hero(gs, 0), gate)
	t.check(int(gate["owner"]) == 0 and not c["seen"].has("site:pilgrims_gate") and c["players"][0]["journal"].is_empty(), "a place the computer takes keeps its inscription, and nothing is written into a chronicle nobody reads")
	gs.end_turn()
	Campaign.take_cards(gs, 1)
	var read := _story(gs._visit(campaign_hero(gs, 1), gate))
	t.check(int(gate["owner"]) == 1 and read.any(func(e): return String(e["text"]).contains("HERE THE ROAD BEGINS")), "the person who takes the place after it is the first to read what is written there")
	# The computer completes a story objective: the Legend is its own, the telling is the person's.
	_own_all_shrines(gs, 0)
	gs.end_turn()
	t.check(c["objective"]["done"] and int(c["objective"]["by"]) == 0 and c["players"][0]["legends"] == ["boots"], "the computer can complete a story objective and win its Legend")
	t.check(c["cards"][0].is_empty() and c["players"][0]["journal"].is_empty(), "the card of its own side is written for nobody")
	t.check(gs.current_index() == 0 and Campaign.reader_seat(gs) == 1, "the computer's turn has begun, and what waits is the person's to read")
	var lost := Campaign.take_cards(gs, Campaign.reader_seat(gs))
	t.check(lost.size() == 1 and String(lost[0]["footer"]) == "Bad Moons has completed the story objective." and lost[0]["by"] != "", "the person is told of it in their own narrator's voice")

	# The warden and the computer's hero (chapter 4): the fight is fought, and is not kept to be shown.
	gs = Campaign.start([{"name": "Red", "faction": "space_marines"}, {"name": "Goffs", "faction": "orks", "ai": "hard"}], 31)
	for i in 3:
		Campaign.chapter_finished(gs, Campaign.seat_of(gs.data["campaign"], 0))
		gs = Campaign.next_chapter(gs.data["campaign"], 32 + i)
	c = gs.data["campaign"]
	t.check(Campaign.chapter_def(c)["id"] == "cinder_forges" and Campaign.seat_of(c, 1) == 0 and Campaign.warden_alive(c), "the fourth chapter: the computer moves first, and the Chained One waits")
	Campaign.take_cards(gs, 1)
	var grukk := campaign_hero(gs, 0)
	var forge: Dictionary = objects_of(gs, "great_forge")[0]
	grukk["pos"] = forge["pos"]
	grukk["army"] = [{"unit": "boyz", "count": 100}, {"unit": "nobz", "count": 30}]
	gs._visit(grukk, forge)
	gs.end_turn()
	var heard := Campaign.take_cards(gs, 1)
	t.check(heard.size() == 1 and heard[0]["title"] == "It wakes", "the person is warned when the computer takes the warden's place")
	Campaign.warden_resolver = _warden_fight(true, false)
	gs.end_turn()
	Campaign.warden_resolver = Callable()
	t.check(not Campaign.warden_alive(c) and int(c["warden"]["fights"]) == 1 and c["objective"]["done"] and int(c["objective"]["by"]) == 0, "the warden fights the computer's hero as it would fight a person's")
	t.check(c["cards"][0].is_empty(), "no fight and no card waits to be shown to the computer")
	t.check(gs.player(1)["news"].has("The Chained One attacked Warboss Grukk Skullsmasha of Goffs at the Great Forge and was destroyed."), "the person hears of the fight as news")
	var after := Campaign.take_cards(gs, 1)
	t.check(after.size() == 1 and String(after[0]["footer"]).begins_with("Goffs has completed the story objective."), "and reads what their side makes of the lost objective")

	# The endings: one card, the person's, whether they won the campaign or lost it.
	var with_legend: Array = Campaign.data["chapters"].filter(func(ch): return ch.get("objective", {}).has("legend")).map(func(ch): return ch["id"])
	for winner in 2:
		var spec := {"winner": winner, "by": {}, "holder": {}, "subs": [GameData.subfaction_ids("sororitas")[0], GameData.subfaction_ids("chaos")[0]],
			"level": [20, 20], "deaths": [0, 0], "spawn": [false, false], "wins": [4, 3] if winner == 0 else [3, 4]}
		for id in with_legend:
			spec["by"][id] = winner
			spec["holder"][id] = winner
		var done := _finished_campaign(["sororitas", "chaos"], spec)
		t.check(Campaign.ending_cards(done).size() == 2, "a campaign of two people ends with two cards")
		done["players"][1]["ai"] = "normal"
		var cards := Campaign.ending_cards(done)
		t.check(cards.size() == 1 and int(cards[0]["cp"]) == 0 and String(cards[0]["title"]).ends_with("Victory" if winner == 0 else "Defeat"), "against the computer the campaign ends with the person's card alone, %s" % ("won" if winner == 0 else "lost"))
		t.check(cards.size() == 1 and String(cards[0]["text"]).length() > 1500 and not String(cards[0]["text"]).contains("{"), "and that ending is told in full")

	# A campaign begun before the computer could take a seat has no "ai" on record.
	gs = Campaign.start(players(), 5)
	c = gs.data["campaign"]
	for p in c["players"]:
		p.erase("ai")
	t.check(not Campaign.is_computer(c, 0) and not Campaign.is_computer(c, 1), "a campaign record that does not say who plays is one of two people")
	Campaign.chapter_finished(gs, 0)
	gs = Campaign.next_chapter(c, 6)
	c = gs.data["campaign"]
	t.check(AIPlayer.humans(gs) == [0, 1] and c["cards"][0].size() == 1 and c["cards"][1].size() == 1, "it carries on into its next chapter with two people, each with an opening")
	t.check(Campaign.reader_seat(gs) == gs.current_index(), "and each turn is its own player's to read")
	gs.end_turn()
	t.check(Campaign.reader_seat(gs) == gs.current_index(), "the second player's as much as the first's")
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
				if gs.find_path(h, target).is_empty():
					target = _first_bar(gs, h["pos"], target)  # a guarded pass is in the way: storm it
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


## The first cell that stops a march on the cheapest way from `from` to `target` over open
## ground: the guarded pass a bot has to storm when find_path() finds no way through.
func _first_bar(gs: GameState, from: Vector2i, target: Vector2i) -> Vector2i:
	var dist := {from: 0}
	var prev := {}
	var open: Array = [from]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best]]:
				best = i
		var cur: Vector2i = open[best]
		open.remove_at(best)
		if cur == target:
			break
		for n in Hex.neighbors(cur):
			var cost := gs.move_cost(n)
			if cost < 0:
				continue
			var nd: int = dist[cur] + cost
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				prev[n] = cur
				if not open.has(n):
					open.append(n)
	if not dist.has(target):
		return target
	var route: Array = []
	var at := target
	while at != from:
		route.push_front(at)
		at = prev[at]
	for cell in route:
		if gs._is_stop(cell):
			return cell
	return target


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
				var endings := Campaign.ending_cards(c)
				# The shortest ending, the Orks' defeat, is about 1,250 characters long.
				t.check(result["last"] and endings.size() == 2 and endings.all(func(e): return String(e["text"]).length() > 1000 and not String(e["text"]).contains("{")), "the campaign the bots played ends with its two endings")
				break
			gs = Campaign.next_chapter(c, 600 + g * 10 + played)
		t.check(played == Campaign.chapter_count(), "bots played all %d chapters (%s against %s)" % [Campaign.chapter_count(), pairs[g][0], pairs[g][1]])
	return true
