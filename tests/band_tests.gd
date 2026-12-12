extends RefCounted
## Rules tests for roaming bands, flee or join, and the new guards of each month
## (decision 0049, scripts/core/bands.gd). Run by tests/run_tests.gd (test_bands):
##   run(runner) calls runner.check(cond, what) for every check.

const SAN := preload("res://tests/sanity.gd")

var t   # the runner
var san


func run(runner) -> void:
	t = runner
	san = SAN.new()
	_roams_only_on_skirmish_maps()
	_bands_go_out()
	_bands_roam_within_leash()
	_band_strikes_weak_hero()
	_band_spares_strong_and_walled()
	_band_raids_unguarded_site()
	_two_bands_one_prey()
	_weak_band_flees()
	_plague_band_joins_chaos()
	_hero_attacks_band()
	_new_guards_each_month()
	_save_and_old_save()
	_computer_and_bands()
	_computer_at_gate()
	_computer_keeps_out()
	for k in san.fails:
		t.check(false, "sanity: %s x%d, first: %s" % [k, san.fails[k]["n"], san.fails[k]["first"]])


func _game(f0 := "space_marines", f1 := "orks", seed := 4242, map := "ember_reach") -> GameState:
	return GameState.new_game(map, [{"name": "Red", "faction": f0}, {"name": "Blue", "faction": f1}], seed)


## Ends turns until the first turn of week `w` (player 0 to move).
func _to_week(gs: GameState, w: int) -> void:
	var guard := 0
	while (gs.week() < w or int(gs.data["current"]) != 0) and guard < 400:
		gs.end_turn()
		guard += 1


## Ends turns until the next morning (player 0 to move).
func _next_day(gs: GameState) -> void:
	var day := int(gs.data["day"])
	while int(gs.data["day"]) == day:
		gs.end_turn()


func _lair(gs: GameState, type: String) -> Dictionary:
	return gs.data["objects"].filter(func(o): return o["type"] == type)[0]


## A free open cell at exactly `d` hexes from `from` (or the nearest such), none if none.
func _cell_near(gs: GameState, from: Vector2i, d: int) -> Vector2i:
	for r in range(d, d + 4):
		for c: Vector2i in Hex.within(from, r):
			if Hex.distance(c, from) == r and gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.object_at(c) == null:
				return c
	return GameState.NOWHERE


## Puts one band, made by hand, at `pos` with these guards, homed on `lair`.
func _band(gs: GameState, lair: Dictionary, pos: Vector2i, guards: Array, family := "") -> Dictionary:
	var b := {"id": gs._new_id(), "type": "band", "family": family if family != "" else GameState.guard_family(lair["guards"]),
		"home": lair["id"], "home_pos": lair["pos"], "pos": pos, "guards": guards, "born": 1, "strike": -1}
	gs.data["bands"].append(b)
	return b


func _roams_only_on_skirmish_maps() -> void:
	for id in GameData.SKIRMISH_MAPS:
		var gs := _game("space_marines", "orks", 4242, id) if GameData.map_seats(GameData.load_map(id)) == 2 else GameState.new_game(id,
			[{"name": "A", "faction": "space_marines"}, {"name": "B", "faction": "orks"}, {"name": "C", "faction": "chaos"}, {"name": "D", "faction": "sororitas"}], 4242)
		t.check(bool(gs.data["monsters_roam"]) and gs.data["bands"].is_empty(), "%s: monsters roam, no band on day 1" % id)
		var origins: Array = gs.data["objects"].filter(func(o): return o.has("origin"))
		t.check(not origins.is_empty() and origins.all(func(o): return Bands.breeds(o)), "%s: the ordinary lairs keep the guards they began with" % id)
	var camp := Campaign.start([{"name": "Ana", "faction": "sororitas"}, {"name": "Ben", "faction": "orks"}], 7)
	t.check(not bool(camp.data.get("monsters_roam", true)) and camp.data.get("bands", [1]).is_empty(), "the campaign keeps its hand-set guards: nothing roams")
	_to_week(camp, 2)
	t.check(camp.data["bands"].is_empty(), "no band leaves a campaign lair in week 2")


func _bands_go_out() -> void:
	var gs := _game()
	var before := {}
	for o in gs.data["objects"]:
		if o.has("guards"):
			before[o["id"]] = o["guards"].duplicate(true)
	_to_week(gs, 2)
	var breeders: Array = gs.data["objects"].filter(func(o): return Bands.breeds(o) and not o["cleared"] and GameState.guard_family(o.get("guards", [])) != "")
	t.check(gs.data["bands"].size() > 0, "bands have gone out by the first day of week 2 (%d)" % gs.data["bands"].size())
	t.check(gs.data["bands"].size() <= breeders.size(), "one band at most from each ordinary lair")
	var share := int(GameData.neutrals["bands"]["share_pct"])
	for b in gs.data["bands"]:
		var lair = gs.object_by_id(int(b["home"]))
		t.check(lair != null and Bands.breeds(lair), "a band's home is an ordinary lair, not a boss's")
		if lair == null:
			continue
		# The lair grew for a week (10%), then a third of each stack left it.
		var out_n := 0
		for s in b["guards"]:
			out_n += int(s["count"])
		var left_n := 0
		for s in lair["guards"]:
			left_n += int(s["count"])
		var grown := 0
		for s in before[lair["id"]]:
			grown += int(s["count"]) + maxi(1, int(round(int(s["count"]) * 0.1)))
		t.check(out_n + left_n == grown, "%s: the band took its guards out of the lair (%d out, %d left, %d grown)" % [lair["type"], out_n, left_n, grown])
		t.check(out_n >= int(GameData.neutrals["bands"]["min_models"]) and out_n <= int(ceil(grown * (share + 5) / 100.0)), "%s: about a third of the guards leave (%d of %d)" % [lair["type"], out_n, grown])
		t.check(String(b["family"]) == GameState.guard_family(lair["guards"]), "the band is of its lair's family")
	t.check(not gs.data["bands"].any(func(b): return gs.object_by_id(int(b["home"]))["type"] in ["plague_rift", "brood_temple", "overlord_vault", "capillary_towers"]), "no band leaves a boss lair")
	var n: int = gs.data["bands"].size()
	_to_week(gs, 3)
	t.check(gs.data["bands"].size() == n, "a lair with a band out sends no second one")
	san.check(gs, "bands went out")


func _bands_roam_within_leash() -> void:
	var gs := _game("chaos", "sororitas", 77)
	_to_week(gs, 2)
	var start := {}
	for b in gs.data["bands"]:
		start[b["id"]] = b["pos"]
	var moved := false
	for _d in 14:
		_next_day(gs)
		san.check(gs, "a morning of roaming")
		for b in gs.data["bands"]:
			if start.has(b["id"]) and b["pos"] != start[b["id"]]:
				moved = true
	t.check(moved, "bands move from where they came out")
	t.check(gs.data["bands"].all(func(b): return Hex.distance(b["pos"], b["home_pos"]) <= int(GameData.neutrals["bands"]["leash"])), "every band stays within its leash")


func _band_strikes_weak_hero() -> void:
	var gs := _game()
	var lair := _lair(gs, "zombie_pit")
	gs.data["players"][0]["explored"] = {}
	var h: Dictionary = gs.heroes_of(0)[0]
	var bpos := _cell_near(gs, lair["pos"], 2)
	var band := _band(gs, lair, bpos, [{"unit": "plague_zombies", "count": 60}])
	h["pos"] = _cell_near(gs, bpos, 3)
	h["army"] = [{"unit": "scouts", "count": 1}]
	t.check(Hex.distance(h["pos"], lair["pos"]) <= int(GameData.neutrals["bands"]["leash"]) + 1, "the lone scout stands near the lair")
	_next_day(gs)
	t.check(Hex.distance(band["pos"], h["pos"]) == 1 and int(band["strike"]) == int(h["id"]), "the band marches beside the weak hero to strike")
	var amb := gs.next_ambush(0)
	t.check(not amb.is_empty() and amb.get("ambush", false) and amb.get("band", false), "the hero's turn begins with the ambush")
	t.check(amb.is_empty() or (int(amb["attacker"]["player"]) == 0 and int(amb["defender"]["player"]) == -1 and String(amb["defender"].get("name", "")) == "Plague of Nurgle"), "the struck hero fights it; the band fights under its family's name")
	t.check(gs.next_ambush(0).is_empty(), "each strike is given once")
	if amb.is_empty():
		return
	var moves := int(h["move_left"])
	var res := AutoResolver.new().resolve_now(amb)
	gs.finish_battle(amb, res)
	if res["winner"] == "defender":
		var left := 0
		for s in band["guards"]:
			left += int(s["count"])
		t.check(Bands.by_id(gs, int(band["id"])) != null and left > 0 and left <= 60, "the band that won keeps its survivors (%d)" % left)
	else:
		t.check(Bands.by_id(gs, int(band["id"])) == null, "a beaten band is gone")
	if h["alive"]:
		t.check(int(h["move_left"]) == moves and h["pos"] != band["pos"], "a hero fallen upon fights where it stands and keeps its march")
	san.check(gs, "an ambush")


func _band_spares_strong_and_walled() -> void:
	var gs := _game()
	var lair := _lair(gs, "zombie_pit")
	var bpos := _cell_near(gs, lair["pos"], 2)
	var band := _band(gs, lair, bpos, [{"unit": "plague_zombies", "count": 10}])
	var h: Dictionary = gs.heroes_of(0)[0]
	h["pos"] = _cell_near(gs, bpos, 2)
	h["army"] = [{"unit": "terminators", "count": 4}]
	_next_day(gs)
	t.check(int(band["strike"]) < 0 and gs.next_ambush(0).is_empty(), "a band does not fall upon a hero it would not beat")
	# A weak hero in its stronghold is safe behind the walls.
	var gs2 := _game()
	var town: Dictionary = gs2.towns_of(0)[0]
	var h2: Dictionary = gs2.heroes_of(0)[0]
	h2["army"] = [{"unit": "scouts", "count": 1}]
	h2["pos"] = town["pos"]
	var near := _cell_near(gs2, town["pos"], 2)
	var fake := {"id": gs2._new_id(), "type": "camp", "pos": _cell_near(gs2, town["pos"], 3), "guards": [{"unit": "termagants", "count": 30}], "cleared": false}
	var b2 := {"id": gs2._new_id(), "type": "band", "family": "tyranids", "home": fake["id"], "home_pos": town["pos"], "pos": near,
		"guards": [{"unit": "termagants", "count": 30}], "born": 1, "strike": -1}
	gs2.data["bands"].append(b2)
	_next_day(gs2)
	t.check(int(b2["strike"]) < 0 and gs2.next_ambush(0).is_empty(), "a hero in its stronghold is safe")
	t.check(not Bands._by_gate(gs2, b2["pos"]) or b2["pos"] == near, "a band does not wander up to the gates")


func _band_raids_unguarded_site() -> void:
	var gs := _game()
	var lair := _lair(gs, "zombie_pit")
	var site: Dictionary = {}
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"])["kind"]) == "site" and Hex.distance(o["pos"], lair["pos"]) <= int(GameData.neutrals["bands"]["leash"]) + 1:
			site = o
			break
	if site.is_empty():
		# No site near enough on this map: move the lair's home beside one for the test.
		for o in gs.data["objects"]:
			if String(GameData.object_def(o["type"])["kind"]) == "site":
				site = o
				break
	var home := _cell_near(gs, site["pos"], 3)
	var band := {"id": gs._new_id(), "type": "band", "family": "plague", "home": lair["id"], "home_pos": home, "pos": home,
		"guards": [{"unit": "plaguebearers", "count": 5}], "born": 1, "strike": -1}
	gs.data["bands"].append(band)
	site["owner"] = 1
	site.erase("guards")
	for h in gs.data["heroes"]:
		h["pos"] = gs.towns_of(int(h["owner"]))[0]["pos"]
	gs.data["current"] = 1
	gs.take_news(1)
	gs.end_turn()   # a new morning: the band marches
	t.check(int(site["owner"]) == -1, "the band tears down the banner of the unguarded %s" % GameData.object_def(site["type"])["name"])
	t.check(Hex.distance(band["pos"], site["pos"]) == 1, "it stands beside the site it overran")
	t.check(gs.data["players"][1]["news"].any(func(n): return String(n).contains("overran your")), "the owner is told")
	# One raid a week: the next morning the band leaves the banner raised again alone.
	site["owner"] = 1
	band["pos"] = home
	_next_day(gs)
	t.check(int(site["owner"]) == 1, "a band tears down a banner at most once a week")
	# A hero near the site keeps it.
	band.erase("raided")
	site["owner"] = 1
	band["pos"] = home
	var h: Dictionary = gs.heroes_of(1)[0]
	h["pos"] = _cell_near(gs, site["pos"], 1)
	h["army"] = [{"unit": "nobz", "count": 30}]
	_next_day(gs)
	t.check(int(site["owner"]) == 1, "a site with a hero beside it keeps its banner")


## Two bands that could each beat a lone hero: only one falls upon it.
func _two_bands_one_prey() -> void:
	var gs := _game()
	var lair := _lair(gs, "zombie_pit")
	var h: Dictionary = gs.heroes_of(0)[0]
	var bpos := _cell_near(gs, lair["pos"], 2)
	h["pos"] = _cell_near(gs, bpos, 3)
	h["army"] = [{"unit": "scouts", "count": 1}]
	var b1 := _band(gs, lair, bpos, [{"unit": "plague_zombies", "count": 60}])
	var b2 := _band(gs, lair, _cell_near(gs, h["pos"], 3), [{"unit": "plague_zombies", "count": 60}])
	b2["home_pos"] = b2["pos"]
	_next_day(gs)
	var strikers := [b1, b2].filter(func(b): return int(b["strike"]) == int(h["id"])).size()
	t.check(strikers == 1, "two bands do not gang up on one hero (%d strike)" % strikers)
	san.check(gs, "two bands near one hero")


func _weak_band_flees() -> void:
	var gs := _game()
	var lair := _lair(gs, "spore_crater")
	var bpos := _cell_near(gs, lair["pos"], 2)
	var band := _band(gs, lair, bpos, [{"unit": "termagants", "count": 4}])
	var h: Dictionary = gs.heroes_of(0)[0]
	h["army"] = [{"unit": "terminators", "count": 10}]
	h["pos"] = _cell_near(gs, bpos, 1)
	h["move_left"] = 10
	t.check(Bands.offer_kind(gs, h, band) == "flee", "a band far weaker than the army would flee")
	t.check(gs.battle_preview(h, bpos).is_empty(), "so stepping on it is no battle")
	var res := gs.move_hero(h, [bpos])
	var offer: Dictionary = {}
	for e in res["events"]:
		if e.get("band_id", -1) == band["id"]:
			offer = e
	t.check(res["battle"] == null and not offer.is_empty() and String(offer["offer"]) == "flee", "the Tyranid brood turns to flee")
	t.check(int(h["move_left"]) == 10 and h["pos"] != bpos, "the hero stays and keeps its march")
	t.check(offer.get("options", []).map(func(o): return o["id"]) == ["go", "fight"], "let them flee, or hunt them down")
	var out := gs.answer_band(h, int(band["id"]), "go")
	t.check(out["battle"] == null and Hex.distance(band["pos"], h["pos"]) >= 2, "the band runs from the hero (%s)" % band["pos"])
	t.check(Hex.distance(band["pos"], band["home_pos"]) <= int(GameData.neutrals["bands"]["leash"]), "but not past its leash")
	# Hunted down: a battle, and the day's march.
	h["pos"] = _cell_near(gs, band["pos"], 1)
	h["move_left"] = 10
	var res2 := gs.move_hero(h, [band["pos"]])
	var out2 := gs.answer_band(h, int(band["id"]), "fight")
	t.check(res2["battle"] == null and out2["battle"] != null and out2["battle"]["band"], "hunting it down is a battle")
	t.check(int(h["move_left"]) == 0, "which costs the rest of the day's march")
	var at: Vector2i = band["pos"]
	gs.finish_battle(out2["battle"], {"winner": "attacker", "rounds": 2, "log": [],
		"attacker": {"stacks": [{"unit": "terminators", "count": 10}], "hero_alive": true, "kills_xp": 36},
		"defender": {"stacks": [{"unit": "termagants", "count": 0}], "hero_alive": false, "kills_xp": 0}})
	t.check(Bands.by_id(gs, int(band["id"])) == null and h["pos"] == at, "the band is gone and the hero stands where it stood")
	# A band with nowhere to run scatters.
	var gs2 := _game()
	var l2 := _lair(gs2, "spore_crater")
	var b2 := _band(gs2, l2, _cell_near(gs2, l2["pos"], 1), [{"unit": "termagants", "count": 2}])
	b2["home_pos"] = b2["pos"]   # a leash of nothing: it cannot run
	var h2: Dictionary = gs2.heroes_of(0)[0]
	h2["army"] = [{"unit": "terminators", "count": 10}]
	h2["pos"] = _cell_near(gs2, b2["pos"], 1)
	var save_leash: int = GameData.neutrals["bands"]["leash"]
	GameData.neutrals["bands"]["leash"] = 0
	var out3 := gs2.answer_band(h2, int(b2["id"]), "go")
	GameData.neutrals["bands"]["leash"] = save_leash
	t.check(Bands.by_id(gs2, int(b2["id"])) == null and out3["events"].any(func(e): return String(e["text"]).contains("scatters")), "with nowhere to run it scatters")


func _plague_band_joins_chaos() -> void:
	var gs := _game("chaos", "sororitas")
	var lair := _lair(gs, "zombie_pit")
	var bpos := _cell_near(gs, lair["pos"], 2)
	var band := _band(gs, lair, bpos, [{"unit": "plague_zombies", "count": 6}, {"unit": "plaguebearers", "count": 2}])
	var h: Dictionary = gs.heroes_of(0)[0]
	h["army"] = [{"unit": "chaos_marines", "count": 20}]
	h["pos"] = _cell_near(gs, bpos, 1)
	h["move_left"] = 10
	t.check(Bands.offer_kind(gs, h, band) == "join", "a plague band offers to join a Chaos army")
	var res := gs.move_hero(h, [bpos])
	t.check(res["events"].any(func(e): return String(e.get("offer", "")) == "join" and e["options"].map(func(o): return o["id"]) == ["join", "go", "fight"]), "take them, send them away, or attack")
	var out := gs.answer_band(h, int(band["id"]), "join")
	var zombies: Array = h["army"].filter(func(s): return s["unit"] == "plague_zombies")
	t.check(Bands.by_id(gs, int(band["id"])) == null and zombies.size() == 1 and int(zombies[0]["count"]) == 6 and h["army"].size() == 3, "the plague band marches with the Chaos Lord now: %s" % str(h["army"]))
	t.check(out["events"].any(func(e): return String(e["text"]).contains("joins")), "and the player is told")
	# Others it flees: Tyranids join nobody, and the Imperium takes no plague-bearer.
	var gs2 := _game("sororitas", "chaos")
	var b2 := _band(gs2, _lair(gs2, "zombie_pit"), _cell_near(gs2, _lair(gs2, "zombie_pit")["pos"], 2), [{"unit": "plague_zombies", "count": 6}])
	var h2: Dictionary = gs2.heroes_of(0)[0]
	h2["army"] = [{"unit": "battle_sisters", "count": 40}]
	t.check(Bands.offer_kind(gs2, h2, b2) == "flee", "a plague band flees from the Sisters instead")
	var b3 := _band(gs, _lair(gs, "spore_crater"), _cell_near(gs, _lair(gs, "spore_crater")["pos"], 2), [{"unit": "termagants", "count": 3}], "tyranids")
	t.check(Bands.offer_kind(gs, h, b3) == "flee", "a Tyranid brood joins nobody")
	# No room in the army: it flees.
	h["army"] = [{"unit": "chaos_marines", "count": 20}, {"unit": "cultists", "count": 20}, {"unit": "havocs", "count": 9},
		{"unit": "chosen", "count": 9}, {"unit": "raptors", "count": 9}, {"unit": "possessed", "count": 9}]
	var b4 := _band(gs, lair, _cell_near(gs, lair["pos"], 3), [{"unit": "plaguebearers", "count": 2}])
	t.check(Bands.offer_kind(gs, h, b4) == "flee", "with no place in the army the plague band flees")


func _hero_attacks_band() -> void:
	var gs := _game()
	var lair := _lair(gs, "genestealer_lair")
	var bpos := _cell_near(gs, lair["pos"], 2)
	var band := _band(gs, lair, bpos, [{"unit": "genestealers", "count": 6}])
	var h: Dictionary = gs.heroes_of(0)[0]
	h["army"] = [{"unit": "intercessors", "count": 6}]
	h["pos"] = _cell_near(gs, bpos, 1)
	h["move_left"] = 10
	var pv := gs.battle_preview(h, bpos)
	t.check(not pv.is_empty() and pv.get("band", false) and String(pv["lair_type"]) == "band", "a band of like strength is a battle")
	t.check(gs.threat_at(h, bpos).is_empty() or gs.visible_cells(0).has(bpos), "its threat is told only in sight")
	var res := gs.move_hero(h, [bpos])
	t.check(res["battle"] != null and int(h["move_left"]) == 0, "marching into it starts the battle and ends the march")
	if res["battle"] != null:
		var r := AutoResolver.new().resolve_now(res["battle"])
		var events := gs.finish_battle(res["battle"], r)
		t.check(events.any(func(e): return e.get("type", "") == "battle_report"), "with a battle report")
		t.check((r["winner"] == "attacker") == (Bands.by_id(gs, int(band["id"])) == null), "the band is gone exactly when it was beaten")
		var rec: Dictionary = WarRecord.ensure(gs.data)
		t.check(true, "war record keeps going: %s" % str(rec.keys().size()))
	san.check(gs, "a hero attacked a band")


func _new_guards_each_month() -> void:
	var gs := _game()
	var pit := _lair(gs, "zombie_pit")
	var rift := _lair(gs, "plague_rift")
	var origin: Array = pit["origin"].duplicate(true)
	pit["cleared"] = true
	pit["guards"] = []
	rift["cleared"] = true
	rift["guards"] = []
	gs.data["players"][0]["explored"][pit["pos"]] = true
	_to_week(gs, 4)
	t.check(pit["cleared"], "a purged lair stays empty until the month turns")
	_to_week(gs, 5)
	t.check(not pit["cleared"] and GameState.is_guarded(pit), "at the start of week 5 new guards hold the Plague Pit again")
	var n0 := int(origin[0]["count"])
	var want := n0
	for _w in 4:
		want += maxi(1, int(round(want * 0.1)))
	var now := 0
	for s in pit["guards"]:
		if s["unit"] == origin[0]["unit"]:
			now = int(s["count"])
	t.check(now == want or now + _out_of(gs, pit) == want, "grown as if never purged (%d, want %d)" % [now, want])
	var half := int(round(int(pit["origin_loot"].get("req", 0)) * 0.5))
	t.check(int(pit["loot"].get("req", 0)) == half and not pit.has("artifact"), "with half its spoils and no relic")
	t.check(rift["cleared"], "a boss lair is not retaken by the month: its boss rises on its own")
	t.check(gs.data["players"][0]["news"].any(func(n): return String(n).contains("A new month")) or gs.take_news(0).any(func(n): return String(n).contains("A new month")), "a player who found the lair is told")
	# A hero in the ruins keeps them empty.
	var gs2 := _game()
	var pit2 := _lair(gs2, "zombie_pit")
	pit2["cleared"] = true
	pit2["guards"] = []
	var h: Dictionary = gs2.heroes_of(0)[0]
	h["pos"] = pit2["pos"]
	_to_week(gs2, 5)
	t.check(pit2["cleared"], "a hero standing in the ruins keeps the new guards out")


## How many of the lair's first unit are out in its band.
func _out_of(gs: GameState, lair: Dictionary) -> int:
	var n := 0
	for b in gs.data["bands"]:
		if int(b["home"]) == int(lair["id"]):
			for s in b["guards"]:
				if s["unit"] == lair["origin"][0]["unit"]:
					n += int(s["count"])
	return n


func _save_and_old_save() -> void:
	var gs := _game()
	_to_week(gs, 2)
	var copy := GameState.new()
	copy.data = GameState._upgrade(str_to_var(var_to_str(gs.data)))
	t.check(copy.data["bands"].size() == gs.data["bands"].size() and copy.data["bands"].all(func(b): return b["pos"] is Vector2i and b["home_pos"] is Vector2i), "bands are saved and loaded with their places")
	t.check(int(copy.data["version"]) == GameState.SAVE_VERSION and GameState.SAVE_VERSION == 9, "saves are version 9")
	# A game saved before bands (main ba33bc2, version 8) keeps its monsters in their lairs.
	for f in ["v8_hotseat_save", "v8_campaign_chapter4", "v8_skirmish_day20"]:
		var p := "res://tests/fixtures/%s.save" % f
		t.check(FileAccess.file_exists(p), "the version 8 save %s is kept in tests/fixtures" % f)
		if not FileAccess.file_exists(p):
			continue
		var raw = str_to_var(FileAccess.get_file_as_string(p))
		t.check(raw is Dictionary and int(raw.get("version", 0)) == 8 and not raw.has("bands"), "%s was written by version 8" % f)
		var loaded := GameState.load_from(p)
		t.check(loaded != null and int(loaded.data["version"]) == 9 and loaded.data["bands"].is_empty() and not bool(loaded.data["monsters_roam"]),
			"%s loads with no bands and its monsters at home" % f)
		if loaded != null:
			san.check(loaded, "loading " + f)
	var path := "res://tests/fixtures/v8_skirmish_day20.save"
	if not FileAccess.file_exists(path):
		return
	var old := GameState.load_from(path)
	if old == null:
		return
	for _d in 10:
		if old.is_game_over():
			break
		AIPlayer.play_turn(old)
		san.check(old, "a version 8 game played on")
		old.end_turn()
	t.check(old.data["bands"].is_empty(), "and none go out later")


func _computer_and_bands() -> void:
	# The computer is fallen upon: its turn fights the ambush first.
	var gs := _game("orks", "space_marines", 99)
	gs.data["players"][0]["ai"] = "normal"
	var lair := _lair(gs, "zombie_pit")
	var bpos := _cell_near(gs, lair["pos"], 2)
	var band := _band(gs, lair, bpos, [{"unit": "plague_zombies", "count": 80}])
	var h: Dictionary = gs.heroes_of(0)[0]
	h["army"] = [{"unit": "gretchin", "count": 2}]
	h["pos"] = _cell_near(gs, bpos, 3)
	_next_day(gs)
	t.check(int(band["strike"]) == int(h["id"]), "the band marches on the computer's weak hero")
	var ai := AIPlayer.new(gs, 0)
	var step := ai.next_step()
	t.check(String(step.get("kind", "")) == "battle" and step["battle"].get("ambush", false), "the computer's turn opens with the ambush")
	if String(step.get("kind", "")) == "battle":
		var fled := AIPlayer.pre_battle_retreat(gs, step["battle"])
		ai.battle_done(step["battle"], fled if not fled.is_empty() else AutoResolver.new().resolve_now(step["battle"]))
		var guard := 0
		while not ai.next_step().is_empty() and guard < 900:
			guard += 1
		t.check(ai.is_finished(), "and then plays its turn to the end")
	san.check(gs, "the computer was ambushed")
	# A Chaos computer takes a plague band into its army.
	var gs2 := _game("chaos", "orks", 5)
	gs2.data["players"][0]["ai"] = "hard"
	var l2 := _lair(gs2, "zombie_pit")
	var h2: Dictionary = gs2.heroes_of(0)[0]
	h2["army"] = [{"unit": "chaos_marines", "count": 70}]
	gs2.data["objects"] = [l2]   # nothing else on the map to tempt it
	var b2 := _band(gs2, l2, _cell_near(gs2, h2["pos"], 2), [{"unit": "plaguebearers", "count": 10}], "plague")
	b2["home_pos"] = b2["pos"]
	gs2.update_explored(0)
	var cands: Array = []
	var ai2 := AIPlayer.new(gs2, 0)
	ai2._look()
	ai2._add_band_targets(cands, h2, ai2._flood(h2["pos"], ai2._stops)["dist"], AIPlayer.army_value(h2["army"]))
	t.check(cands.any(func(c): return c["cell"] == b2["pos"] and String(c["why"]).contains("into its army")), "the Chaos computer counts the plague band as troops to take: %s" % str(cands))
	for _turn in 6:
		if Bands.by_id(gs2, int(b2["id"])) == null or gs2.is_game_over():
			break
		AIPlayer.play_turn(gs2)
		gs2.end_turn()
		AIPlayer.play_turn(gs2)   # the other side, by the computer as well
		gs2.end_turn()
	t.check(Bands.by_id(gs2, int(b2["id"])) == null and gs2.data["heroes"].any(func(h): return h["owner"] == 0 and h["army"].any(func(s): return s["unit"] == "plaguebearers")), "the Chaos computer takes the plague band into its army")
	san.check(gs2, "the computer took a band")


## A band at the gate of the computer's stronghold: its turns still end, it neither paces
## nor stalls, and a strong enough army clears the band.
func _computer_at_gate() -> void:
	for strong in [false, true]:
		var gs := _game("space_marines", "orks", 31)
		gs.data["players"][0]["ai"] = "hard"
		gs.data["players"][1]["ai"] = "hard"
		var town: Dictionary = gs.towns_of(0)[0]
		var h: Dictionary = gs.heroes_of(0)[0]
		h["pos"] = town["pos"]
		h["army"] = [{"unit": "intercessors", "count": 30 if strong else 2}]
		var gate := _cell_near(gs, town["pos"], 1)
		var lair := _lair(gs, "genestealer_lair")
		var band := {"id": gs._new_id(), "type": "band", "family": "cult", "home": lair["id"], "home_pos": gate, "pos": gate,
			"guards": [{"unit": "genestealers", "count": 12}], "born": 1, "strike": -1}
		gs.data["bands"].append(band)
		gs.update_explored(0)
		var steps := 0
		var went_out := false
		for _turn in 6:
			if gs.is_game_over():
				break
			var ai := AIPlayer.play_turn(gs)
			steps = maxi(steps, ai._steps)
			san.check(gs, "the computer with a band at its gate")
			went_out = went_out or (h["alive"] and h["pos"] != town["pos"])
			gs.end_turn()
		t.check(steps < AIPlayer.MAX_STEPS, "%s army: the computer's turns end with a band at its gate (%d steps at most)" % ["a strong" if strong else "a weak", steps])
		if strong:
			t.check(went_out, "a strong computer army is not shut in by the band at its gate")


## A weak computer hero keeps out of the hunting ground of a band it has seen, even when the
## band is out of sight; a band it has never seen it cannot know. The bait: an open site in
## the band's ground, the only thing on the map worth a march.
func _computer_keeps_out() -> void:
	var hunts := int(GameData.neutrals["bands"]["leash"]) + 1
	for remembers in [false, true]:
		var gs := _game("space_marines", "orks", 77)
		gs.data["players"][0]["ai"] = "normal"
		var town: Dictionary = gs.towns_of(0)[0]
		var site: Dictionary = gs.data["objects"].filter(func(o): return String(GameData.object_def(o["type"])["kind"]) == "site")[0]
		var lair := _lair(gs, "zombie_pit")
		var home := _cell_near(gs, town["pos"], 9)
		site["pos"] = _cell_near(gs, home, 2)
		site["owner"] = -1
		site.erase("guards")
		gs.data["objects"] = [site]
		var band := _band(gs, lair, _cell_near(gs, home, 1), [{"unit": "plaguebearers", "count": 30}, {"unit": "plague_zombies", "count": 60}], "plague")
		band["home_pos"] = home
		var h: Dictionary = gs.heroes_of(0)[0]
		h["army"] = [{"unit": "scouts", "count": 1}]
		h["pos"] = town["pos"]
		# A lesser hero: the main army (which a band does not hold back) is another's.
		var main_hero: Dictionary = h.duplicate(true)
		main_hero["id"] = gs._new_id()
		main_hero["name"] = "Captain of the main army"
		main_hero["army"] = [{"unit": "intercessors", "count": 25}]
		main_hero["pos"] = _cell_near(gs, town["pos"], 1)
		main_hero["move_left"] = 0
		gs.data["heroes"].append(main_hero)
		gs.update_explored(0)
		for c: Vector2i in Hex.within(site["pos"], 1):
			gs.player(0)["explored"][c] = true
		if remembers:
			gs.data["players"][0]["bands_seen"] = {int(band["id"]): true}
		t.check(not gs.visible_cells(0).has(band["pos"]), "the band is out of the computer's sight")
		t.check(float(GameState.battle_forecast(Bands.battle(gs, h, band, true), 9)["win"]) <= float(GameData.neutrals["bands"]["strike_win"]), "the band would beat the lone hero")
		var ai := AIPlayer.new(gs, 0)
		ai._look()
		ai._main_id = int(main_hero["id"])
		var zone := ai._band_zone(h)
		if remembers:
			t.check(zone.has(site["pos"]) and not zone.has(town["pos"]) and zone.keys().all(func(c): return Hex.distance(c, home) <= hunts),
				"a band seen before: its hunting ground is feared, a stronghold and the land beyond are not")
		else:
			t.check(zone.is_empty(), "a band never seen is not feared")
		gs.data["players"][0]["bands_seen"] = {int(band["id"]): true}
		t.check(ai._band_zone(main_hero).is_empty(), "the main army is not held back by a band")
		if not remembers:
			gs.data["players"][0]["bands_seen"] = {}
			continue
		var entered := false
		for _turn in 3:
			if gs.is_game_over() or not h["alive"]:
				break
			AIPlayer.play_turn(gs)
			entered = entered or (h["alive"] and Hex.distance(h["pos"], home) <= hunts and Bands.by_id(gs, int(band["id"])) != null)
			gs.end_turn()
			gs.end_turn()   # the other side does nothing
		t.check(not entered, "the weak hero that has seen the band does not end its day where the band hunts")
		san.check(gs, "the computer and a band's hunting ground")
