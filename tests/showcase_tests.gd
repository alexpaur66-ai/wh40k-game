extends RefCounted
## Rules tests for the showcases (decision 0056, scripts/core/showcase.gd, data/showcase.json).
## Run by tests/run_tests.gd (test_showcase): run(runner) calls runner.check(cond, what).
## Every entry and variant builds, passes the sanity checks, is the same game each time it is
## built, survives a save, and stages what it promises (the test per id below; an id with no
## test of its own gets the common checks only).

const SAN := preload("res://tests/sanity.gd")

var t
var san
var checked := {}   # the ids whose own checks ran


func run(runner) -> void:
	t = runner
	san = SAN.new()
	GameData.ensure_loaded()
	var probs := Showcase.problems()
	t.check(probs.is_empty(), "data/showcase.json has no problems: %s" % str(probs))
	t.check(Showcase.all().size() >= 8, "the showcases are listed (%d)" % Showcase.all().size())
	t.check(Showcase.newest_build() != "", "the newest build of the showcases is known")
	_substitution()
	for e in Showcase.all():
		var id := String(e["id"])
		for vi in Showcase.variants(e).size():
			_entry(e, id, vi)
	_known_as_showcase()
	for id in ["hosts", "bands", "powers", "stronghold", "places", "triumph", "lords", "liveries", "battle_looks", "weapons_reach", "ground", "overwatch", "tending", "rites", "teleport", "specialists", "pacts", "waaagh", "oath", "miracles", "glory", "rod", "ladz", "squads", "runts", "sisters", "walkers", "groundwork", "black_iron", "holy_ground"]:
		t.check(checked.has(id), "%s's own checks ran" % id)
	for k in san.fails:
		t.check(false, "sanity: %s x%d, first: %s" % [k, san.fails[k]["n"], san.fails[k]["first"]])


func _substitution() -> void:
	var e := {"id": "x", "variants": [{"label": "A", "f": "orks", "army": [["boyz", 3]]}],
		"steps": [{"do": "game", "seats": [{"faction": "$f"}]}, {"do": "hero", "army": "$army"}], "try": ["As $f."]}
	var r := Showcase.resolve(e, 0)
	t.check(r["steps"][0]["seats"][0]["faction"] == "orks" and r["steps"][1]["army"] == [["boyz", 3]] and r["try"][0] == "As orks.",
		"a variant's values stand in for $keys, whole values and inside words")
	t.check(Showcase.variants({}) == [{}], "an entry without variants has one")
	t.check(Showcase.then_of({"then": "town"}) == {"do": "town"} and Showcase.then_of({}) == {"do": "map"}, "then reads as a word or a dictionary")
	# What's new names the running build by the morning build that carries it, as the entries are.
	t.check(BuildInfo.morning_build_of("2026-12-13", "13:16") == "2026-12-14" and BuildInfo.morning_build_of("2026-12-13", "04:50") == "2026-12-13"
		and BuildInfo.morning_build_of("2026-12-13", BuildInfo.MORNING_BUILD) == "2026-12-14" and BuildInfo.morning_build_of("2026-12-31", "23:40") == "2027-01-01",
		"a commit built after the morning build is first carried by the next day's (%s)" % BuildInfo.morning_build_of("2026-12-13", "13:16"))
	t.check(BuildInfo.morning_build_of("2026-12-13", "") == "2026-12-13" and BuildInfo.morning_build_of("", "") == "", "with no time, the day itself; a development build has none")


func _entry(e: Dictionary, id: String, vi: int) -> void:
	var then := Showcase.then_of(e, vi)
	var tag := "%s[%d]" % [id, vi]
	if not Showcase.has_game(e):
		t.check(String(then["do"]) == "film" and ChapterCinematic.has_opening(int(then.get("chapter", -1))), "%s plays a chapter that has an opening film" % tag)
		return
	var gs := Showcase.build(id, vi)
	t.check(gs != null, "%s builds (%s)" % [tag, Showcase.last_error])
	if gs == null:
		return
	san.check(gs, tag)
	var s := Showcase.of(gs)
	t.check(s.get("id", "") == id and int(s.get("variant", -1)) == vi and not s.get("try", []).is_empty(), "%s keeps what it is and what to try" % tag)
	t.check(not AIPlayer.is_ai(gs, gs.current_index()) and not gs.heroes_of(gs.current_index()).is_empty(), "%s begins on a person's turn with a hero" % tag)
	var again := Showcase.build(id, vi)
	t.check(again != null and var_to_str(again.data) == var_to_str(gs.data), "%s is the same game each time it is built" % tag)
	var back = str_to_var(var_to_str(gs.data))
	t.check(back is Dictionary and Showcase.of_data(back).get("id", "") == id, "%s survives a save" % tag)
	var me: Dictionary = gs.heroes_of(0)[0]
	match String(then["do"]):
		"march":
			var to := Showcase.target(gs)
			t.check(to != GameState.NOWHERE and Hex.distance(me["pos"], to) == 1, "%s: the hero stands beside its target" % tag)
			t.check(to == GameState.NOWHERE or not gs.battle_preview(me, to).is_empty(), "%s: marching on the target is a battle" % tag)
			t.check(to == GameState.NOWHERE or not gs.find_path(me, to).is_empty(), "%s: there is a path to the target" % tag)
		"town":
			t.check(not gs.towns_of(0).is_empty() and gs.hero_at(gs.towns_of(0)[0]["pos"]) != null, "%s: the hero visits the stronghold that opens" % tag)
	if has_method("_" + id):
		call("_" + id, gs, me, tag)
		checked[id] = true


# --- What each showcase promises --------------------------------------------------------------

func _hosts(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1 and AIPlayer.is_ai(gs, 1), "%s: the computer's hero stands beside ours" % tag)
	var big := 0
	for st in me["army"] + (foe["army"] if foe != null else []):
		if int(st["count"]) >= 100:
			big += 1
	t.check(me["army"].size() == 6 and foe != null and foe["army"].size() == 6 and big >= 3, "%s: two full armies with hosts of a hundred and more (%d)" % [tag, big])
	var units: Array = (me["army"] + foe["army"]).map(func(s): return String(s["unit"]))
	var tac := _tactics()
	t.check(units.any(func(u): return tac.has(u) and tac[u].has("martyr")) or units.any(func(u): return tac.has(u) and tac[u].has("deadly_demise")),
		"%s: martyrs or machines that blow apart are on the field" % tag)
	var fc := GameState.battle_forecast(gs.battle_preview(me, Showcase.target(gs)))
	t.check(float(fc["win"]) >= 0.5, "%s: the person's side can win it (%d%%)" % [tag, int(float(fc["win"]) * 100)])


func _tactics() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactics.json"))
	return parsed.get("units", {}) if parsed is Dictionary else {}


func _bands(gs: GameState, me: Dictionary, tag: String) -> void:
	t.check(int(gs.data["day"]) >= 8 and gs.week() >= 2 and Bands.on(gs), "%s: the second week, monsters roam" % tag)
	var near: Array = Bands.all(gs).filter(func(b): return Hex.distance(b["pos"], me["pos"]) == 1)
	t.check(near.size() >= 2, "%s: bands stand beside the hero (%d)" % [tag, near.size()])
	t.check(Bands.all(gs).size() > near.size(), "%s: other bands roam the map" % tag)
	var amb := gs.next_ambush(0)
	t.check(not amb.is_empty() and bool(amb.get("ambush", false)), "%s: a band falls upon the hero as the turn begins" % tag)
	if not amb.is_empty():
		t.check(float(GameState.battle_forecast(amb)["win"]) >= 0.8, "%s: the hero should survive the ambush" % tag)
	var plague: Array = near.filter(func(b): return String(b["family"]) == "plague")
	var faction := String(gs.player(0)["faction"])
	t.check(not plague.is_empty() and Bands.offer_kind(gs, me, plague[0]) == ("join" if faction == "chaos" else "flee"),
		"%s: the plague band offers to %s" % [tag, "join" if faction == "chaos" else "flee"])


func _powers(gs: GameState, me: Dictionary, tag: String) -> void:
	t.check(int(me["level"]) == 20 and int(me["xp"]) == HeroStats.xp_for_level(20) and int(me["pending_levels"]) == 0, "%s: a level 20 hero with no level-up waiting" % tag)
	t.check(Powers.rank(me) == GameData.skill_ranks.size(), "%s: its school at the top rank" % tag)
	t.check(me["powers"].size() >= 10 and int(me["pp"]) == Powers.max_points(me), "%s: knows %d powers, its points full" % [tag, me["powers"].size()])
	t.check(me["powers"].any(func(p): return int(GameData.powers[p]["level"]) == 4), "%s: a level 4 power for a great scene" % tag)
	t.check(not GameState.artifacts_of(me).is_empty(), "%s: wears relics" % tag)
	var fc := GameState.battle_forecast(gs.battle_preview(me, Showcase.target(gs)))
	t.check(float(fc["win"]) >= 0.8 and float(fc["losses"]) >= 0.15, "%s: a long fight the hero wins (win %d%%, losses %d%%)" % [tag, int(fc["win"] * 100), int(fc["losses"] * 100)])


## The psychic schools (decision 0057): the psyker has studied at a Great Shrine, its school
## is still the person's to choose, and the lair beside it can be fought with it.
func _schools(gs: GameState, me: Dictionary, tag: String) -> void:
	t.check(Powers.takes_school(me) and Powers.school_of(me) == "" and gs.school_waiting(me), "%s: a psyker whose school waits to be chosen" % tag)
	t.check(int(me["level"]) == 12 and Powers.rank(me) == GameData.skill_ranks.size() and int(me["pp"]) == Powers.max_points(me), "%s: a level 12 Master, its points full" % tag)
	t.check(Showcase.then_of(Showcase.by_id("schools"), 0)["do"] == "school", "%s: the choice opens at once" % tag)
	var copy: Dictionary = me.duplicate(true)
	var r: Dictionary = gs.choose_school(copy, "telekinesis")
	t.check(String(r["error"]) == "" and copy["powers"].has("psychic_maelstrom"), "%s: a school taken here comes whole, level 4 too" % tag)
	var fc := GameState.battle_forecast(gs.battle_preview(me, Showcase.target(gs)))
	t.check(float(fc["win"]) >= 0.6, "%s: the lair can be won (win %d%%)" % [tag, int(fc["win"] * 100)])


func _stronghold(gs: GameState, me: Dictionary, tag: String) -> void:
	var town: Dictionary = gs.towns_of(0)[0]
	var own := ""
	for b in GameData.world["buildings"]:
		if String(GameData.building(b).get("faction", "")) == String(town["faction"]):
			own = b
	t.check(town["buildings"].size() >= 10 and town["buildings"].has(own), "%s: every building raised, its own %s among them (%d)" % [tag, own, town["buildings"].size()])
	t.check(town["available"].size() >= 5 and town["available"].values().all(func(n): return int(n) > 0), "%s: troops ready in every dwelling" % tag)
	t.check(town["garrison"].size() == 3, "%s: a large garrison" % tag)
	t.check(not gs.data["players"][0]["res"].is_empty() and int(gs.data["players"][0]["res"]["req"]) < 100000, "%s: the player's purse is as it was" % tag)


func _places(gs: GameState, me: Dictionary, tag: String) -> void:
	var explored: Dictionary = gs.data["players"][0]["explored"]
	t.check(explored.size() == gs.width() * gs.height(), "%s: the whole map is explored" % tag)
	var kinds := {}
	for o in gs.data["objects"]:
		var k := String(GameData.object_def(o["type"]).get("kind", ""))
		if ["shrine", "school", "blessing", "camp", "trade", "watchtower", "font"].has(k) and Hex.distance(o["pos"], me["pos"]) <= 8:
			kinds[k] = true
	t.check(kinds.size() >= 5, "%s: five kinds of place or more within a day's march (%s)" % [tag, kinds.keys()])
	t.check(int(me["move_left"]) >= 60, "%s: a long day's march" % tag)


func _triumph(gs: GameState, me: Dictionary, tag: String) -> void:
	t.check(gs.towns_of(1).size() == 1 and gs.heroes_of(1).is_empty(), "%s: the foe keeps one stronghold and no hero" % tag)
	var b := gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "")) == "siege", "%s: marching on it is a siege" % tag)
	var res := gs.move_hero(me, [Showcase.target(gs)])
	if res["battle"] != null:
		var r := AutoResolver.new().resolve_now(res["battle"])
		gs.finish_battle(res["battle"], r)
	t.check(gs.is_game_over() and int(gs.data["winner"]) == 0, "%s: taking it ends the war" % tag)
	san.check(gs, tag + " won")


func _lords(gs: GameState, me: Dictionary, tag: String) -> void:
	var o = gs.object_at(Showcase.target(gs))
	t.check(o != null and bool(GameData.object_def(o["type"]).get("boss", false)) and o["guards"].any(func(s): return GameData.is_boss(String(s["unit"]))),
		"%s: the target is a lord's lair with its lord" % tag)


## Decision 0083: the interface forged again, dark. Every faction has its variant; the side and
## its hero are the variant's, the hero's window opens at once on a hero with powers and relics
## enough to show the signs, every power it knows has its picture, and the forge has made the
## look's pieces for that side.
func _black_iron(gs: GameState, me: Dictionary, tag: String) -> void:
	var e := Showcase.by_id("black_iron")
	var vi := int(Showcase.of(gs).get("variant", 0))
	var v: Dictionary = Showcase.variants(e)[vi]
	var faction := String(gs.player(0)["faction"])
	t.check(faction == String(v["faction"]) and String(gs.player(0)["subfaction"]) == String(v["subfaction"]) and String(me["class_id"]) == String(v["class"]),
		"%s: the side and its hero are the variant's" % tag)
	var sides := {}
	for x in Showcase.variants(e):
		sides[String(x["faction"])] = true
	t.check(sides.size() == GameData.factions.size(), "%s: every faction has its variant (%d of %d)" % [tag, sides.size(), GameData.factions.size()])
	t.check(Showcase.then_of(e, vi)["do"] == "hero", "%s: the hero's window opens at once" % tag)
	t.check(int(me["level"]) == 12 and me["powers"].size() >= 10 and me.get("artifacts", {}).size() >= 2,
		"%s: a level 12 hero with powers and relics to show (%d powers, %d relics)" % [tag, me["powers"].size(), me.get("artifacts", {}).size()])
	var bare: Array = []
	for pid in me["powers"]:
		var found := ResourceLoader.exists("res://assets/gen/icons/badges/power_%s.png" % pid)
		for ext in [".png", ".webp", ".jpg"]:
			found = found or ResourceLoader.exists("res://assets/art/icons/power_%s%s" % [pid, ext])
		if not found:
			bare.append(pid)
	t.check(bare.is_empty(), "%s: every power the hero knows has its sign or its painting (without: %s)" % [tag, str(bare)])
	var lacking: Array = []
	for piece in ["frame_window", "frame_panel", "title_plaque", "title_crown", "crest", "button_normal", "primary_normal", "gauge_fill"]:
		if not ResourceLoader.exists("res://assets/ui/%s.png" % piece) or not ResourceLoader.exists("res://assets/ui/liveries/%s/%s.png" % [faction, piece]):
			lacking.append(piece)
	t.check(lacking.is_empty(), "%s: the forge made the look's pieces, shared and in the side's livery (lacking: %s)" % [tag, str(lacking)])


func _liveries(gs: GameState, _me: Dictionary, tag: String) -> void:
	var seen := {}
	for p in gs.data["players"]:
		seen[String(p["faction"]) + "/" + String(p["subfaction"])] = true
	t.check(gs.data["players"].size() == 4 and seen.size() == 4 and AIPlayer.humans(gs).size() == 4, "%s: four people, four factions and sub-factions" % tag)


## A showcase is known as one (main.gd does not autosave it); any other game is not.
## Decision 0058: a psyker whose free warp blast goes its family's own way, who knows powers aimed
## at one enemy that cross the field in different ways, against hosts large enough for H to matter.
## Decision 0059: the two armies are of two factions and stand in their colours.
func _battle_looks(gs: GameState, me: Dictionary, tag: String) -> void:
	var faction := String(gs.player(0)["faction"])
	t.check(int(HeroStats.compute(me).get("psy_damage", 0)) > 0, "%s: the hero has a free warp blast" % tag)
	var blast := FxRecipes.warp_blast(faction)
	t.check(String(blast["way"]) in FxRecipes.WAYS and String(blast["way"]) != "orb", "%s: its warp blast is no ball (%s)" % [tag, blast["way"]])
	var ways := {}
	for pid in me["powers"]:
		var p: Dictionary = GameData.powers[pid]
		if String(p.get("use", "")) == "map":
			continue
		var look := FxRecipes.power(String(pid), String(p["effect"]["type"]))
		if String(look["way"]) != "":
			ways[look["way"]] = true
	t.check(ways.size() >= 2, "%s: its powers aimed at one enemy cross the field at least two ways (%s)" % [tag, str(ways.keys())])
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var hosts := 0
	var roles := {}
	for st in me["army"] + foe["army"]:
		if FigureRig.host_pictures(int(st["count"]), 3) > FigureRig.FEW_MAX:   # three models to a picture, as a battle model's host
			hosts += 1
		roles[UnitRole.of(String(st["unit"]))] = true
	t.check(hosts >= 2, "%s: hosts large enough to stand differently in each style (%d)" % [tag, hosts])
	t.check(roles.size() >= 4, "%s: the two armies show at least four roles on their plates (%s)" % [tag, str(roles.keys())])
	# Decision 0059: two factions meet, and every troop of both stands in its faction's colours.
	var rec = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/figure_grade.json"))
	var graded: Array = rec.get("graded", []) if rec is Dictionary else []
	var plain := []
	for st in me["army"] + foe["army"]:
		if not graded.has(String(st["unit"])):
			plain.append(String(st["unit"]))
	t.check(plain.is_empty() and String(gs.player(1)["faction"]) != faction, "%s: both armies stand in their own faction's colours (as painted: %s)" % [tag, str(plain)])
	var fc := GameState.battle_forecast(gs.battle_preview(me, Showcase.target(gs)))
	t.check(float(fc["win"]) >= 0.8 and float(fc["losses"]) >= 0.15, "%s: a fight long enough to see it all, which the hero wins (win %d%%, losses %d%%)" % [tag, int(fc["win"] * 100), int(fc["losses"] * 100)])


## Decision 0060: weapons of every reach on the field, troops that fire on the move in the
## player's own army, blades to close with, and the numbers the note names are the data's.
func _weapons_reach(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var rules: Dictionary = TacticalBattle.cfg()["rules"]
	var line := int(rules["range_full"])
	var reaches := {}
	var blades := 0
	for st in me["army"] + foe["army"]:
		var id := String(st["unit"])
		if bool(GameData.units[id].get("ranged", false)):
			reaches[TacticalBattle.unit_range(id)] = true
		else:
			blades += 1
	t.check(reaches.has(line) and reaches.keys().min() < line and reaches.keys().max() > line, "%s: short, line and heavy weapons all take the field (%s)" % [tag, str(reaches.keys())])
	t.check(blades >= 2, "%s: and troops who must close to fight (%d stacks)" % [tag, blades])
	var movers: Array = me["army"].filter(func(st): return "assault" in TacticalBattle.unit_traits(String(st["unit"])))
	t.check(not movers.is_empty(), "%s: the player's own army has troops that fire on the move" % tag)
	var said := " ".join(Showcase.of(gs).get("try", []))
	for st in movers:
		t.check(said.contains(String(GameData.units[String(st["unit"])]["name"])), "%s: the note names %s among them" % [tag, st["unit"]])
	t.check(said.contains("pistols and flamers %d hexes" % int(reaches.keys().min())) and said.contains("the line %d, heavy weapons %d" % [line, int(reaches.keys().max())]),
		"%s: the note's reaches are the data's (%d, %d, %d)" % [tag, reaches.keys().min(), line, reaches.keys().max()])
	t.check(said.contains("deals %d%%" % int(rules["long_range_pct"])), "%s: and so is the share of a shot beyond reach" % tag)
	t.check(int(TacticalBattle.cfg()["field"]["deploy_in"]["field"]) == 1, "%s: the lines begin one column in, as the note says" % tag)
	var fc := GameState.battle_forecast(gs.battle_preview(me, Showcase.target(gs)))
	t.check(float(fc["win"]) >= 0.6 and float(fc["losses"]) >= 0.1, "%s: a fight worth commanding, which the hero should win (win %d%%, losses %d%%)" % [tag, int(fc["win"] * 100), int(fc["losses"] * 100)])
	# It is a battle to command on the battlefield: left to both sides' officers there, the hero wins it.
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		if TacticalResolver.new().resolve_now(played)["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


## Cover and ground worth holding (the battlefield rebuild): a battle in the open between
## guns and blades, whose note's numbers are the data's.
func _ground(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var cfg: Dictionary = TacticalBattle.cfg()
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("loses %d%% of its damage" % int(cfg["rules"]["cover_pct"])), "%s: the note's cover is the data's" % tag)
	t.check(said.contains("strikes %d%% harder" % int(cfg["rules"]["hold_pct"])), "%s: and so is what the standard gives" % tag)
	t.check(int(cfg["objectives"]["field"]) == 1 and said.contains("The hex in the middle of the field carries a standard"), "%s: one standard on a field, as the note says" % tag)
	t.check(cfg.get("tall", []) == ["wreck", "ruin"] and said.contains("A wreck or a ruin is too tall to see past"), "%s: the note names the obstacles the data calls tall" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open, where the standards are" % tag)
	var guns := 0
	var blades := 0
	for st in me["army"] + foe["army"]:
		if bool(GameData.units[String(st["unit"])].get("ranged", false)):
			guns += 1
		else:
			blades += 1
	t.check(guns >= 3 and blades >= 2, "%s: guns that want a clear line and blades that want cover (%d, %d)" % [tag, guns, blades])
	var won := 0
	var taken := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
		if tb.held("attacker") + tb.held("defender") > 0:
			taken += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(taken == 4, "%s: and somebody takes the standard in every one of them (%d of 4)" % [tag, taken])


## Guns answer a charge (decision 0064): the note's numbers are the data's, both armies
## have guns to answer with and blades to charge them, and the fire is seen in every battle.
func _overwatch(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var rules: Dictionary = TacticalBattle.cfg()["rules"]
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("at %d%% of a shot's strength" % int(rules["overwatch_pct"])), "%s: the note's share of a shot is the data's" % tag)
	var flamers: Array = CodexWindow._units_with_trait("ignores_cover")
	t.check(said.contains("answer at %d%%: %s." % [int(rules["overwatch_flame_pct"]), CodexWindow._and_list(flamers)]), "%s: and so are the flame weapons and who carries them" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var guns := 0
	var blades := 0
	for st in me["army"] + foe["army"]:
		if bool(GameData.units[String(st["unit"])].get("ranged", false)):
			guns += 1
		else:
			blades += 1
	t.check(guns >= 3 and blades >= 2, "%s: guns to answer with and blades to charge them (%d, %d)" % [tag, guns, blades])
	var won := 0
	var answered := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		var r := tb.result()
		if r["winner"] == "attacker":
			won += 1
		if r["events"].any(func(e): return e.get("overwatch", false)):
			answered += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(answered == 4, "%s: and guns answer a charge in every one of them (%d of 4)" % [tag, answered])


## Decision 0065: a Hospitaller who tends the wounded, with a line worth tending.
func _tending(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	t.check(String(me["class_id"]) == "hospitaller" and TacticalBattle.cfg()["tenders"].has("hospitaller"), "%s: the hero is a Hospitaller, who tends" % tag)
	var rules: Dictionary = TacticalBattle.cfg()["rules"]
	var said := " ".join(Showcase.of(gs).get("try", []))
	var gives := int(rules["tend_base"]) + int(rules["tend_per_level"]) * int(me["level"])
	t.check(said.contains("within %d hexes" % int(rules["tend_reach"])) and said.contains("up to %d health back (%d and %d more for each of her levels)" % [gives, int(rules["tend_base"]), int(rules["tend_per_level"])]),
		"%s: the note's reach and health are the data's (%d at level %d)" % [tag, gives, me["level"]])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	t.check(int(opening._hero("attacker")["tend"]) == gives and int(opening._hero("defender").get("tend", 0)) == 0, "%s: on the battlefield she tends that much, and the foe's hero nobody" % tag)
	var won := 0
	var tended := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		var r := tb.result()
		if r["winner"] == "attacker":
			won += 1
		if r["events"].any(func(e): return e.get("tend", false) and e["side"] == "attacker" and int(e["amount"]) > 0):
			tended += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(tended == 4, "%s: and she tends the wounded in every one of them (%d of 4)" % [tag, tended])


## Decision 0066: a Captain whose presence is an aura, with a line to stand among.
func _rites(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var aura: Dictionary = TacticalBattle.cfg()["auras"].get("captain", {})
	t.check(String(me["class_id"]) == "captain" and not aura.is_empty(), "%s: the hero is a Captain, whose presence is an aura" % tag)
	var said := " ".join(Showcase.of(gs).get("try", []))
	var pct := int(aura["pct"]) + int(aura["per_level"]) * int(me["level"])
	t.check(said.contains("within %d of the Captain" % int(aura["reach"])) and said.contains("deal %d%% more damage (%d%% and %d%% more for each of his levels)" % [pct, int(aura["pct"]), int(aura["per_level"])]) and said.contains(String(aura["name"])),
		"%s: the note's reach and strength are the data's (%d%% at level %d)" % [tag, pct, me["level"]])
	t.check(me["army"].any(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("normal_melee")), "%s: the army has troops who fight at close quarters" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	t.check(int(opening._hero("attacker")["aura"]["pct"]) == pct and (opening._hero("defender").get("aura", {}) as Dictionary).is_empty(), "%s: on the battlefield his aura is that strong, and the foe's hero has none" % tag)
	t.check(opening.living("attacker").any(func(c): return int(c.get("aura_pct", 0)) == pct), "%s: and troops stand inside it as the battle opens" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _teleport(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var keep := int(TacticalBattle.trait_info("teleport").get("keep", 0))
	var pct := int(TacticalBattle.trait_info("indirect").get("pct", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("at least %d hexes from the enemy" % keep) and said.contains("%d%%: indirect fire" % pct), "%s: the note's distance and strength are the data's (%d hexes, %d%%)" % [tag, keep, pct])
	var mine: String = "teleport" if String(me["class_id"]) == "captain" else "indirect"
	t.check(me["army"].any(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has(mine)), "%s: the army has troops with %s" % [tag, mine])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var who := "attacker" if mine == "teleport" else "defender"
	var jumpers: Array = opening.living(who).filter(func(c): return opening.has_trait(c, "teleport"))
	t.check(not jumpers.is_empty() and opening.teleport_cells(jumpers[0]).size() > 10, "%s: as the battle opens the %s's Terminators have somewhere to teleport to" % [tag, who])
	if mine == "indirect":
		t.check(opening.living("attacker").any(func(c): return opening.has_trait(c, "indirect")), "%s: and our Exorcists are on the field" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


## Specialists of the line (decision 0068): the army holds the troops the note speaks of,
## the note's numbers are the data's, and the battle opens with them where the rules say.
func _specialists(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var ahead := int(TacticalBattle.trait_info("infiltrate").get("ahead", 0))
	var shock := int(TacticalBattle.trait_info("shock_assault").get("pct", 0))
	var last := int(TacticalBattle.trait_info("last_shot").get("pct", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("begin %d columns before their line" % ahead) and said.contains("deal %d%% more" % shock) and said.contains("%d%% of the fallen fire once more" % last), "%s: the note's numbers are the data's (%d columns, %d%%, %d%%)" % [tag, ahead, shock, last])
	var marines: bool = String(me["class_id"]) == "captain"
	var want: Array = ["infiltrate", "shock_assault", "last_shot"] if marines else ["marauders", "long_range"]
	for tr in want:
		t.check(me["army"].any(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has(tr)), "%s: the army has troops with %s" % [tag, tr])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	if marines:
		var scouts: Array = opening.living("attacker").filter(func(c): return opening.has_trait(c, "infiltrate"))
		t.check(not scouts.is_empty() and scouts[0]["cell"].x == opening.deploy_in() + 1 + ahead, "%s: the Scouts begin %d columns before the line" % [tag, ahead])
		t.check(not opening.objectives.is_empty() and opening.living("defender").any(func(c): return c["ranged"] and not c["is_hero"]), "%s: there is ground to fight over, and the foe has guns to shoot the Hellblasters with" % tag)
	else:
		var guns: Array = opening.living("attacker").filter(func(c): return opening.has_trait(c, "long_range"))
		var far: Array = opening.living("defender").filter(func(c): return not c["is_hero"])
		t.check(not guns.is_empty() and not far.is_empty() and far.all(func(f): return not opening.sees(guns[0]["cell"], f["cell"]) or is_equal_approx(opening.shot_at(guns[0], guns[0]["cell"], f["cell"]) / opening.cover_mult(guns[0], guns[0]["cell"], f["cell"]), 1.0)),
			"%s: the Havocs' guns reach every enemy they see at full strength as the battle opens" % tag)
		t.check(opening.living("defender").any(func(c): return not c["ranged"] and not c["is_hero"]), "%s: and the foe has blades to pin the Chosen with" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


## Dark pacts (decision 0069): the army's troops make pacts, the note's numbers are the
## data's, and the officers of both sides fight it out with the hero winning.
func _pacts(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var info := TacticalBattle.trait_info("dark_pact")
	var blood := int(TacticalBattle.trait_info("unholy_bloodshed").get("pct", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("adds %d%% to a stack's own shot or blow" % int(info.get("pct", 0))) and said.contains("%d times in 100" % int(info.get("fail_pct", 0))) and said.contains("adds %d%% instead" % blood) and int(info.get("toll_pct", 0)) == 10,
		"%s: the note's numbers are the data's (+%d%%, %d in 100, a tenth, +%d%%)" % [tag, int(info.get("pct", 0)), int(info.get("fail_pct", 0)), blood])
	var glory := int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))
	t.check(said.contains("until the round ends his blows hand to hand deal %d%% more, the ones he answers with too" % glory) and TacticalBattle.hero_traits({"class_id": "chaos_lord"}).has("chance_for_glory") and TacticalBattle.hero_traits(me).has("dark_pact"), "%s: the note's Chance for Glory is the data's (+%d%%), and our hero makes pacts" % [tag, glory])
	t.check(me["army"].all(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("dark_pact")), "%s: every stack of the army makes pacts" % tag)
	t.check(me["army"].any(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("unholy_bloodshed")), "%s: and the Possessed are among them" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var won := 0
	var sworn := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
		sworn += tb.take_events().filter(func(e): return e["t"] == "hit" and e.get("pact", false)).size()
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(sworn > 0, "%s: and the officers swear pacts on the way (%d blows)" % [tag, sworn])


## The Waaagh! and Righteous Paragons (decision 0070): the Orks' army carries the
## Waaagh!, the Sisters' has Paragon Warsuits before engines, the note's numbers are
## the data's, and the hero wins the battle staged for it.
func _waaagh(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var info := TacticalBattle.trait_info("waaagh")
	var krump := int(TacticalBattle.trait_info("krumpin_time").get("ward_pct", 0))
	var biggest := int(TacticalBattle.trait_info("da_biggest").get("pct", 0))
	var paragon := int(TacticalBattle.trait_info("righteous_paragons").get("pct", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("walk %d hexes farther and strike %d%% harder hand to hand" % [int(info.get("move", 0)), int(info.get("pct", 0))]) and int(info.get("ward_pct", 0)) == 0
		and said.contains("take %d%% less damage while it is on" % krump) and said.contains("strikes %d%% harder instead" % biggest) and said.contains("deal %d%% more damage to vehicles and monsters" % paragon),
		"%s: the note's numbers are the data's (+%d hexes, +%d%%; %d%%, +%d%%, +%d%%)" % [tag, int(info.get("move", 0)), int(info.get("pct", 0)), krump, biggest, paragon])
	var orks: bool = String(me["class_id"]) == "warboss"
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	if orks:
		t.check(TacticalBattle.hero_traits(me).has("waaagh") and me["army"].all(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("waaagh")), "%s: the Warboss and every stack of his army carry the Waaagh!" % tag)
		t.check(me["army"].any(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("krumpin_time")), "%s: and the Meganobz are among them" % tag)
	else:
		t.check(me["army"].any(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("righteous_paragons")), "%s: the army has Paragon Warsuits" % tag)
		t.check(foe["army"].any(func(s): return Powers.is_big({"unit": String(s["unit"]), "is_hero": false})), "%s: and the foe has engines for them" % tag)
	var won := 0
	var called := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
		called += tb.take_events().filter(func(e): return e["t"] == "waaagh").size()
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	if orks:
		t.check(called == 4, "%s: and the officers call the Waaagh! once in each battle (%d in 4)" % [tag, called])


func _oath(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var pct := int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0))
	var fortress: Dictionary = TacticalBattle.cfg()["auras"]["librarian"]
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("deal %d%% more damage to the sworn enemy with shots and blows" % pct)
		and said.contains("within %d hexes of him take %d%% less damage" % [int(fortress["reach"]), int(fortress["ward"])]) and said.contains("his %s" % String(fortress["name"])),
		"%s: the note's numbers are the data's (+%d%%; %d%% within %d hexes)" % [tag, pct, int(fortress["ward"]), int(fortress["reach"])])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	t.check(TacticalBattle.hero_traits(me).has("oath_of_moment") and me["army"].all(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("oath_of_moment")), "%s: the hero and every stack of the army carry the Oath of Moment" % tag)
	var librarian: bool = String(me["class_id"]) == "librarian"
	if librarian:
		t.check(String(foe["class_id"]) == "sorcerer", "%s: a Sorcerer leads the foe, as the note says" % tag)
	var won := 0
	var sworn := 0
	var rounds := 0
	var warded := false
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		warded = warded or tb.sides["attacker"].any(func(c): return int(c.get("aura_ward_pct", 0)) > 0)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
		sworn += tb.take_events().filter(func(e): return e["t"] == "oath" and e["side"] == "attacker").size()
		rounds += tb.round_no
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(sworn >= 8 and sworn <= rounds, "%s: and the officers swear the oath in most rounds, never twice in one (%d in %d rounds)" % [tag, sworn, rounds])
	if librarian:
		t.check(warded, "%s: the Librarian's line begins the battle inside his Mental Fortress" % tag)


func _miracles(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var info := TacticalBattle.trait_info("miracle_dice")
	var rules: Dictionary = TacticalBattle.cfg()["rules"]
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(int(info.get("per_fallen", 0)) == 1 and int(info.get("per_round", 0)) == 0 and said.contains("is granted a Miracle die, %d at most" % int(info.get("keep", 0)))
		and said.contains("within %d hexes each round, for free: %d health and %d more for each of her levels" % [int(rules["tend_reach"]), int(rules["tend_base"]), int(rules["tend_per_level"])]),
		"%s: the note's numbers are the data's (a die for a fallen stack, %d at most; tending %d and %d a level)" % [tag, int(info.get("keep", 0)), int(rules["tend_base"]), int(rules["tend_per_level"])])
	var sisters: Array = GameData.units["battle_sisters"]["damage"]
	t.check(said.contains("deal %d to %d each" % [int(sisters[0]), int(sisters[1])]) and absf(float(sisters[1]) / ((float(sisters[0]) + float(sisters[1])) / 2.0) - 4.0 / 3.0) < 0.01, "%s: and the Battle Sisters' bolters deal what it says" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	t.check(TacticalBattle.hero_traits(me).has("miracle_dice") and me["army"].all(func(s): return TacticalBattle.unit_traits(String(s["unit"])).has("miracle_dice")), "%s: the hero and every stack of the army carry Miracle dice" % tag)
	var won := 0
	var granted := 0
	var spent := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
		var events: Array = tb.take_events()
		granted += events.filter(func(e): return e["t"] == "miracle" and e["side"] == "attacker" and String(e["why"]) == "fallen").size()
		spent += events.filter(func(e): return e["t"] == "hit" and e["side"] == "attacker" and e.get("miracle", false)).size()
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(granted >= 4 and spent >= 4 and spent <= granted, "%s: stacks fall, dice are granted for them and the officers spend them (%d granted, %d spent in 4 battles)" % [tag, granted, spent])


## Decision 0073: the Chaos Lord's Chance for Glory, taken when its player chooses.
func _glory(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var glory := int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))
	var grows := int(GameData.hero_classes["chaos_lord"]["per_level"]["defense"])
	var said := " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("and the ones he answers with, deal %d%% more" % glory) and said.contains("defence now grows by %d with each of his levels" % grows) and grows == int(GameData.hero_classes["captain"]["per_level"]["defense"]),
		"%s: the note's numbers are the data's (+%d%%, defence %d a level, as a Captain's)" % [tag, glory, grows])
	t.check(String(me["class_id"]) == "chaos_lord" and TacticalBattle.hero_traits(me).has("chance_for_glory") and String(GameData.hero_classes[String(foe["class_id"])].get("role", "")) == "warrior",
		"%s: a Chaos Lord with his chance to take, against a champion who fights with a blade" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var won := 0
	var taken := 0
	var struck := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
		var events: Array = tb.take_events()
		taken += events.filter(func(e): return e["t"] == "glory" and e["side"] == "attacker").size()
		struck += events.filter(func(e): return e["t"] == "hit" and e["side"] == "attacker" and e.get("glory", false)).size()
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])
	t.check(taken >= 3 and taken <= 4 and struck >= taken, "%s: the officers' Chaos Lord takes his chance, once a battle, and strikes with it (%d taken, %d blows in 4 battles)" % [tag, taken, struck])


## Decision 0074: a Canoness whose presence adds damage and turns the warp aside,
## against a psyker.
func _ladz(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var per := int(TacticalBattle.cfg()["rules"]["hold_pct"])
	var bitz := int(TacticalBattle.trait_info("good_bitz").get("pct", 0))
	var ward := int(TacticalBattle.trait_info("da_boss_ladz").get("ward_pct", 0))
	var fail := int(TacticalBattle.trait_info("dark_pact").get("fail_pct", 0))
	var again := int(round(fail * fail / 100.0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "ladz":
			said += " " + String(e.get("summary", ""))
	t.check(said.contains("worth %d%% to the Orks, not %d%%" % [bitz, per]) and said.contains("gives the Orks %d%% more damage a round instead of %d%%" % [bitz, per]) and said.contains("every Ork strikes %d%% harder" % bitz) == (String(me["class_id"]) == "warboss")
		and said.contains("take %d%% less damage while their Warboss lives" % ward) and said.contains("they take %d%% less damage from anything" % ward)
		and said.contains("%d times in 100, not %d" % [again, fail]) and said.contains("%d times in 100 instead of %d" % [again, fail]),
		"%s: the note's numbers are the data's (%d%% not %d%%, %d%%, %d in 100 not %d)" % [tag, bitz, per, ward, again, fail])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open, with ground worth holding" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	t.check(not opening.objectives.is_empty(), "%s: a standard stands on the field" % tag)
	var orks := "attacker" if String(me["class_id"]) == "warboss" else "defender"
	t.check(String(b[orks]["hero"]["class_id"]) == "warboss", "%s: a Warboss leads the Orks" % tag)
	var nobz: Array = opening.sides[orks].filter(func(u): return not u["is_hero"] and u["unit"] == "nobz")
	var boyz: Array = opening.sides[orks].filter(func(u): return not u["is_hero"] and u["unit"] == "boyz")
	t.check(not nobz.is_empty() and int(nobz[0].get("lead_ward_pct", 0)) == ward and ward > 0, "%s: his Nobz are warded %d%% from the first round" % [tag, ward])
	t.check(not boyz.is_empty() and opening.ground_worth(boyz[0]) == bitz and opening.ground_worth(nobz[0]) == per, "%s: ground is worth %d%% in the Boyz' hands" % [tag, bitz])
	if orks == "defender":
		var csm: Array = opening.sides["attacker"].filter(func(u): return not u["is_hero"] and u["unit"] == "chaos_marines")
		var hav: Array = opening.sides["attacker"].filter(func(u): return not u["is_hero"] and u["unit"] == "havocs")
		t.check(not csm.is_empty() and not hav.is_empty() and opening.pact_fail(csm[0]) == again and opening.pact_fail(hav[0]) == fail and said.contains("where your Havocs' says %d" % fail),
			"%s: the Chaos Space Marines' pact fails %d times in 100, the Havocs' %d" % [tag, again, fail])
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


## Four more Ork troops with a rule of their own (decision 0079): the note's numbers are
## the data's, the army carries all four, and the hero wins the staged battle.
func _runts(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var loot := TacticalBattle.trait_info("thievin_scavengers")
	var die := TacticalBattle.trait_info("shooty_power_trip")
	var ram: Array = TacticalBattle.trait_info("piston_brutality").get("damage", [0, 0])
	var run := int(TacticalBattle.trait_info("full_throttle").get("run", 0))
	var need := int(TacticalBattle.cfg()["rules"]["charge_min"])
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "runts":
			said += " " + String(e.get("summary", ""))
	t.check(said.contains("bring their hero %d points for its powers" % int(loot.get("points", 0))) and said.contains("their hero gets %d points for its powers back" % int(loot.get("points", 0))) and int(loot.get("chance", 0)) == 50 and said.contains("1 time in 2") and said.contains("1 round in 2"),
		"%s: the note's numbers for the Gretchin are the data's (%d points, %d in 100)" % [tag, int(loot.get("points", 0)), int(loot.get("chance", 0))])
	t.check(said.contains("a move of %d hex or more is a charge, where others need %d" % [run, need]) and said.contains("from %d hexes or more" % need),
		"%s: and for the Stormboyz (%d hex, others %d)" % [tag, run, need])
	t.check(said.contains("rams home %d to %d more a machine" % [int(ram[0]), int(ram[1])]) and said.contains("rams its klaws home for %d to %d more" % [int(ram[0]), int(ram[1])]),
		"%s: and for the Deff Dread (%d to %d)" % [tag, int(ram[0]), int(ram[1])])
	t.check(said.contains("+%d%%, +%d%%, or their own guns take %d%% of their health" % [int(die.get("pct", 0)), int(die.get("more_pct", 0)), int(die.get("toll_pct", 0))]) and said.contains("(%d%% of their health)" % int(die.get("toll_pct", 0))) and said.contains("it deals %d%% more" % int(die.get("pct", 0))) and said.contains("it deals %d%% more" % int(die.get("more_pct", 0))) and int(die.get("harm", 0)) == 2 and int(die.get("more", 0)) == 2,
		"%s: and for the Killa Kans (+%d%%, +%d%%, %d%%)" % [tag, int(die.get("pct", 0)), int(die.get("more_pct", 0)), int(die.get("toll_pct", 0))])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var mine: Array = opening.sides["attacker"]
	for pair in [["gretchin", "thievin_scavengers"], ["stormboyz", "full_throttle"], ["deff_dread", "piston_brutality"], ["killa_kans", "shooty_power_trip"]]:
		var got: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == pair[0])
		t.check(not got.is_empty() and opening.has_trait(got[0], String(pair[1])), "%s: the army has %s with %s" % [tag, pair[0], pair[1]])
	var boss: Array = mine.filter(func(u): return u["is_hero"])
	t.check(not boss.is_empty() and int(boss[0].get("pp_max", 0)) > 0 and not opening.objectives.is_empty(), "%s: a hero with a pool of points, and ground worth holding on the field" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _sisters(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var zeal := TacticalBattle.trait_info("impetuous_fervour")
	var storm := int(TacticalBattle.trait_info("storm_of_retribution").get("pct", 0))
	var ward := int(TacticalBattle.trait_info("sworn_protectors").get("ward_pct", 0))
	var ahead := int(TacticalBattle.trait_info("infiltrate").get("ahead", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "sisters":
			said += " " + String(e.get("summary", ""))
	t.check(said.contains("stays theirs while Battle Sisters stand next to it") and said.contains("stays theirs while they stand next to it") and int(TacticalBattle.trait_info("defenders_of_the_faith").get("reach", 0)) == 1,
		"%s: the note's words for the Battle Sisters are the data's (next to the ground)" % tag)
	t.check(said.contains("deal %d%% more with every attack and %d%% more to an enemy on or next to an objective" % [int(zeal.get("pct", 0)), int(zeal.get("near_pct", 0))]) and said.contains("every attack deals %d%% more damage, and %d%% more to an enemy" % [int(zeal.get("pct", 0)), int(zeal.get("near_pct", 0))]) and said.contains("they begin %d columns ahead" % ahead),
		"%s: and for the Novitiates (+%d%%, +%d%%, %d columns)" % [tag, int(zeal.get("pct", 0)), int(zeal.get("near_pct", 0)), ahead])
	t.check(said.contains("Retributors deal %d%% more to an enemy that has destroyed" % storm) and said.contains("they deal %d%% more damage to an enemy that has destroyed" % storm),
		"%s: and for the Retributors (+%d%%)" % [tag, storm])
	t.check(said.contains("Celestian Sacresants take %d%% less damage while" % ward) and said.contains("they take %d%% less damage from anything" % ward),
		"%s: and for the Celestian Sacresants (%d%%)" % [tag, ward])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var mine: Array = opening.sides["attacker"]
	for pair in [["battle_sisters", "defenders_of_the_faith"], ["novitiates", "impetuous_fervour"], ["novitiates", "infiltrate"], ["retributors", "storm_of_retribution"], ["celestian_sacresants", "sworn_protectors"]]:
		var got: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == pair[0])
		t.check(not got.is_empty() and opening.has_trait(got[0], String(pair[1])), "%s: the army has %s with %s" % [tag, pair[0], pair[1]])
	var sac: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == "celestian_sacresants")
	t.check(not sac.is_empty() and int(sac[0].get("lead_ward_pct", 0)) == ward and not opening.objectives.is_empty(), "%s: the Sacresants are warded as the battle opens, and the field has ground worth holding" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _walkers(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var wis := TacticalBattle.trait_info("wisdom_of_the_ancients")
	var asc := TacticalBattle.trait_info("dark_ascension")
	var terror := int(TacticalBattle.trait_info("terrifying_assault").get("pct", 0))
	var forge := int(TacticalBattle.trait_info("daemonforge").get("pct", 0))
	var pact := int(TacticalBattle.trait_info("dark_pact").get("pct", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "walkers":
			said += " " + String(e.get("summary", ""))
	t.check(said.contains("within %d hexes of a Dreadnought deal %d%% more" % [int(wis.get("reach", 0)), int(wis.get("pct", 0))]) and said.contains("their hero within %d hexes of it deal %d%% more damage" % [int(wis.get("reach", 0)), int(wis.get("pct", 0))]),
		"%s: the note's numbers for the Dreadnought are the data's (+%d%% within %d)" % [tag, int(wis.get("pct", 0)), int(wis.get("reach", 0))])
	t.check(said.contains("sworn to the Dark Gods") and said.contains("takes it only when a round begins with it still standing there") and int(TacticalBattle.trait_info("for_the_dark_gods").get("reach", 0)) == 1,
		"%s: and its words for the Cultists (on or next to the ground)" % tag)
	t.check(said.contains("strikes back %d%% weaker" % terror), "%s: and for the Raptors (%d%%)" % [tag, terror])
	t.check(said.contains("within %d hexes of a Helbrute adds %d%% more on top" % [int(asc.get("reach", 0)), int(asc.get("pct", 0))]) and said.contains("within %d hexes of it, its own too, adds %d%% more damage on top" % [int(asc.get("reach", 0)), int(asc.get("pct", 0))]),
		"%s: and for the Helbrute (+%d%% within %d)" % [tag, int(asc.get("pct", 0)), int(asc.get("reach", 0))])
	t.check(said.contains("its dark pacts add %d%%" % forge) and said.contains("its dark pacts add %d%% damage where others' add %d%%" % [forge, pact]), "%s: and for the Defiler (%d%% against %d%%)" % [tag, forge, pact])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var all: Array = (opening.sides["attacker"] as Array) + (opening.sides["defender"] as Array)
	var pairs: Array = [["dreadnought", "wisdom_of_the_ancients"], ["cultists", "for_the_dark_gods"], ["raptors", "terrifying_assault"], ["helbrute", "dark_ascension"]]
	if String(me.get("class_id", "")) == "chaos_lord":
		pairs.append_array([["defiler", "scuttling_walker"], ["defiler", "daemonforge"]])
	for pair in pairs:
		var got: Array = all.filter(func(u): return not u["is_hero"] and u["unit"] == pair[0])
		t.check(not got.is_empty() and opening.has_trait(got[0], String(pair[1])), "%s: the field has %s with %s" % [tag, pair[0], pair[1]])
	t.check(not opening.objectives.is_empty(), "%s: the field has ground worth holding" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


## Powers that work the ground (decision 0082): each variant's hero knows its power, the
## note's numbers are the data's, and the battle is one the hero wins.
func _groundwork(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var gate := TacticalBattle.gate_of("gate_of_infinity")
	var jump := TacticalBattle.gate_of("da_jump")
	var smoke := TacticalBattle.ground_of("smokescreen")
	var cursed := TacticalBattle.ground_of("cursed_earth")
	var vortex := TacticalBattle.ground_of("vortex_of_doom")
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "groundwork":
			said += " " + String(e.get("summary", ""))
	t.check(said.contains("at least %d or %d hexes from every enemy" % [int(gate.get("keep", 0)), int(jump.get("keep", 0))]), "%s: the note's numbers for the gates are the data's (%d and %d)" % [tag, int(gate.get("keep", 0)), int(jump.get("keep", 0))])
	t.check(said.contains("lays smoke for %d rounds" % int(smoke.get("rounds", 0))) and said.contains("for %d rounds nobody on a hex under smoke shoots" % int(smoke.get("rounds", 0))), "%s: and for the smoke (%d rounds)" % [tag, int(smoke.get("rounds", 0))])
	t.check(said.contains("leaves the ground cursed for %d rounds" % int(cursed.get("rounds", 0))) and said.contains("the ground stays cursed for %d rounds" % int(cursed.get("rounds", 0))), "%s: and for the cursed earth (%d rounds)" % [tag, int(cursed.get("rounds", 0))])
	t.check(said.contains("stays for %d rounds, strikes everyone beside it for %d%%" % [int(vortex.get("rounds", 0)), int(vortex.get("pct", 0))]) and said.contains("it stays for %d rounds, strikes everyone on its hex and beside it for %d%%" % [int(vortex.get("rounds", 0)), int(vortex.get("pct", 0))]),
		"%s: and for the vortex (%d rounds, %d%%)" % [tag, int(vortex.get("rounds", 0)), int(vortex.get("pct", 0))])
	var theirs: Array = {"librarian": ["gate_of_infinity", "vortex_of_doom"], "captain": ["smokescreen"], "weirdboy": ["da_jump"], "sorcerer": ["cursed_earth"]}.get(String(me.get("class_id", "")), [])
	t.check(not theirs.is_empty() and theirs.all(func(id): return (me["powers"] as Array).has(id)), "%s: the hero knows %s" % [tag, ", ".join(theirs)])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var lord: Dictionary = {}
	for u in opening.sides["attacker"]:
		if u["is_hero"]:
			lord = u
	t.check(not lord.is_empty() and theirs.all(func(id): return (lord["powers"] as Array).has(id) and int(lord["pp"]) >= Powers.cost(id)), "%s: on the battlefield the hero has the power and the points for it" % tag)
	if not lord.is_empty() and theirs.has("gate_of_infinity"):
		t.check(not opening.power_targets(lord, "gate_of_infinity").is_empty(), "%s: and troops on foot to send through the gate" % tag)
	if not lord.is_empty() and theirs.has("da_jump"):
		t.check(not opening.power_targets(lord, "da_jump").is_empty(), "%s: and a mob on foot for Da Jump" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _holy_ground(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var fire := TacticalBattle.ground_of("purge_the_unclean")
	var hallow := TacticalBattle.ground_of("divine_ministration")
	var telly := TacticalBattle.gate_of("tellyporta")
	var dark := TacticalBattle.ground_of("dark_obscuration")
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "holy_ground":
			said += " " + String(e.get("summary", ""))
	t.check(String(fire.get("kind", "")) == "fire" and said.contains("leaves the ground burning for %d rounds" % int(fire.get("rounds", 0))) and said.contains("the ground burns on for %d rounds" % int(fire.get("rounds", 0))), "%s: the note's number for the holy fire is the data's (%d rounds)" % [tag, int(fire.get("rounds", 0))])
	t.check(String(hallow.get("kind", "")) == "hallowed" and said.contains("leaves hallowed ground for %d rounds" % int(hallow.get("rounds", 0))) and said.contains("the ground stays hallowed for %d rounds" % int(hallow.get("rounds", 0))) and said.contains("is healed for %d%% as much" % int(hallow.get("pct", 0))),
		"%s: and for the hallowed ground (%d rounds, %d%%)" % [tag, int(hallow.get("rounds", 0)), int(hallow.get("pct", 0))])
	t.check(bool(telly.get("big", false)) and said.contains("any free hex at least %d hexes from every enemy" % int(telly.get("keep", 0))) and said.contains("a hex with a blue mark, at least %d hexes from every enemy" % int(telly.get("keep", 0))), "%s: and for the Tellyporta (%d hexes)" % [tag, int(telly.get("keep", 0))])
	t.check(String(dark.get("kind", "")) == "dark" and said.contains("lays darkness for %d rounds: troops in it are shot at only from %d hexes or nearer" % [int(dark.get("rounds", 0)), int(dark.get("within", 0))]) and said.contains("for %d rounds troops in the darkness are shot at only from %d hexes or nearer" % [int(dark.get("rounds", 0)), int(dark.get("within", 0))]),
		"%s: and for the darkness (%d rounds, %d hexes)" % [tag, int(dark.get("rounds", 0)), int(dark.get("within", 0))])
	var theirs: Array = {"canoness": ["purge_the_unclean"], "hospitaller": ["divine_ministration"], "warboss": ["tellyporta"], "chaos_lord": ["dark_obscuration"]}.get(String(me.get("class_id", "")), [])
	t.check(not theirs.is_empty() and theirs.all(func(id): return (me["powers"] as Array).has(id)), "%s: the hero knows %s" % [tag, ", ".join(theirs)])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var lord: Dictionary = {}
	for u in opening.sides["attacker"]:
		if u["is_hero"]:
			lord = u
	t.check(not lord.is_empty() and theirs.all(func(id): return (lord["powers"] as Array).has(id) and int(lord["pp"]) >= Powers.cost(id)), "%s: on the battlefield the hero has the power and the points for it" % tag)
	if not lord.is_empty() and theirs.has("tellyporta"):
		var machines: Array = opening.power_targets(lord, "tellyporta").filter(func(u): return Powers.is_big(u))
		t.check(not machines.is_empty() and not opening.gate_cells(lord, "tellyporta", machines[0]).is_empty(), "%s: and machines to send through the Tellyporta, with hexes to set them down on" % tag)
	if not lord.is_empty() and theirs.has("dark_obscuration"):
		t.check(opening.power_targets(lord, "dark_obscuration").any(func(u): return bool(u.get("ranged", false))), "%s: and guns to lay the darkness over" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _squads(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var rapid := TacticalBattle.trait_info("rapid_fire")
	var pct := int(rapid.get("pct", 0))
	var within := int(rapid.get("within", 0))
	var focus := int(TacticalBattle.trait_info("target_elimination").get("pct", 0))
	var more := int(TacticalBattle.trait_info("assault_ramp").get("move", 0))
	var said := " ".join(Showcase.of(gs).get("try", []))
	for e in Showcase.all():
		if String(e["id"]) == "squads":
			said += " " + String(e.get("summary", ""))
	t.check(said.contains("their boltguns deal %d%% more within %d hexes" % [pct, within]) and said.contains("Rapid fire: +%d%% within %d hexes" % [pct, within]) and said.contains("within %d hexes deals %d%% more" % [within, pct])
		and said.contains("Intercessors deal %d%% more to the enemy they fired at last" % focus) and said.contains("Target Elimination: +%d%%" % focus) and said.contains("their last shot deals %d%% more" % focus)
		and said.contains("next to a Land Raider walk %d hexes farther" % more) and said.contains("next to it walk %d hexes farther" % more) and said.contains("answer two attacks"),
		"%s: the note's numbers are the data's (%d%% within %d, %d%%, %d hexes)" % [tag, pct, within, focus, more])
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var mine: Array = opening.sides["attacker"]
	var tac: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == "tactical_marines")
	var ints: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == "intercessors")
	var term: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == "terminators")
	var raider: Array = mine.filter(func(u): return not u["is_hero"] and u["unit"] == "land_raider")
	t.check(not tac.is_empty() and int(tac[0].get("counters", 0)) == 1 and opening.rapid_pct(tac[0], within) == pct and opening.rapid_pct(tac[0], within + 1) == 0, "%s: the Tactical Marines answer twice and fire rapidly within %d hexes" % [tag, within])
	t.check(not ints.is_empty() and opening.has_trait(ints[0], "target_elimination"), "%s: the Intercessors carry Target Elimination" % tag)
	t.check(not term.is_empty() and not raider.is_empty() and opening.has_trait(raider[0], "assault_ramp"), "%s: Terminators and a Land Raider with its ramp are in the army" % tag)
	if not term.is_empty():
		t.check(said.contains("their card says %d+%d" % [int(term[0]["speed"]), more]), "%s: the note names what the Terminators' card will say (%d+%d)" % [tag, int(term[0]["speed"]), more])
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _rod(gs: GameState, me: Dictionary, tag: String) -> void:
	var foe = gs.hero_at(Showcase.target(gs))
	t.check(foe != null and int(foe["owner"]) == 1, "%s: the foe's hero stands beside ours" % tag)
	if foe == null:
		return
	var aura: Dictionary = TacticalBattle.cfg().get("auras", {}).get("canoness", {})
	var per_level := int(aura.get("per_level", 0))
	var nulled := int(aura.get("null", 0))
	var hexes := int(aura.get("reach", 0))
	var said := String(Showcase.of(gs).get("summary", "")) + " " + " ".join(Showcase.of(gs).get("try", []))
	t.check(said.contains("within %d hexes of her deal %d%% more damage for each of her levels" % [hexes, per_level]) and said.contains("powers and warp blasts take %d%% less" % nulled)
		and said.contains("(%d%% under this Canoness of level %d)" % [per_level * int(me["level"]), int(me["level"])]) and said.contains(String(aura.get("name", "?"))) and said.contains(String(aura.get("null_name", "?"))),
		"%s: the note's numbers are the data's (%d%% a level, %d%%, %d hexes)" % [tag, per_level, nulled, hexes])
	t.check(String(me["class_id"]) == "canoness" and String(GameData.hero_classes[String(foe["class_id"])].get("role", "")) == "psyker", "%s: a Canoness against a psyker" % tag)
	var b: Dictionary = gs.battle_preview(me, Showcase.target(gs))
	t.check(String(b.get("context", "field")) == "field", "%s: a battle in the open" % tag)
	var opening := TacticalBattle.new(b.duplicate(true))
	var can: Dictionary = opening._hero("attacker")
	t.check(int((can.get("aura", {}) as Dictionary).get("pct", 0)) == per_level * int(me["level"]) and int(can["aura"].get("null", 0)) == nulled, "%s: on the battlefield she has both" % tag)
	t.check(opening.sides["attacker"].any(func(u): return not u["is_hero"] and int(u.get("aura_pct", 0)) > 0 and int(u.get("aura_null_pct", 0)) > 0), "%s: and a stack of hers begins inside her reach" % tag)
	var won := 0
	for seed in 4:
		var played: Dictionary = b.duplicate(true)
		played["seed"] = seed + 1
		var tb := TacticalBattle.new(played)
		tb.auto_finish()
		if tb.result()["winner"] == "attacker":
			won += 1
	t.check(won >= 3, "%s: played on the battlefield by the officers of both sides, the hero wins (%d of 4)" % [tag, won])


func _known_as_showcase() -> void:
	var gs := Showcase.build("liveries", 0)
	t.check(Showcase.is_showcase(gs) and not Showcase.is_showcase(GameState.new_game("ember_reach", [{"faction": "orks"}, {"faction": "chaos"}], 3)),
		"a showcase is known as one, any other game is not")
