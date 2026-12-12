extends SceneTree
## Plays whole games through the rules alone (GameState, both battle resolvers, the
## computer player, the campaign) with random orders, legal and not, saves and loads on
## the way, and checks after every order that the game still makes sense (tests/sanity.gd:
## nobody owes resources, no two heroes share a hex, no army is over its places, a fallen
## hero holds nothing, one team left means that team won, allies share their sight).
## Each game picks a skirmish map, who sits in each seat (a person, the computer, or on
## The Four Spires nobody), teams, handicaps; heroes retreat from battles, enter the map's
## places and take their choices, and the game goes through the save slots (decision 0038).
## Also checked: allies never fight, a stronghold's defenders cannot retreat, a retreating
## hero reaches its stronghold without the army, income follows the handicap, a place never
## pays twice. Fails on any broken rule and on any script error. Headless, seconds a game:
##   godot --headless --path . -s res://tests/rules_fuzz.gd -- games=20
##   ... -- games=10 ai=1            the computer plays the second seat (and some others)
##   ... -- map=four_spires          one map only (default: a skirmish map at random)
##   ... -- map=campaign games=2     whole campaigns, chapter after chapter (days=25 a chapter)
##   ... -- first=40                 other dice
## Every game prints its seed; "first=N games=1" plays game N again.

const TestEnv := preload("res://tests/test_env.gd")
const Sanity := preload("res://tests/sanity.gd")
## The eight places of decision 0034, which a long enough run must have entered.
const PLACES := ["proving_ground", "scholam", "wayside_shrine", "motor_pool", "muster_camp", "trade_post", "auspex_relay", "warp_nexus"]

var rng := RandomNumberGenerator.new()
var san := Sanity.new()
var env
var _errors := ErrorCounter.new()
## What the run did, printed at the end: places entered, retreats, slots, line-ups.
var tally := {}


class ErrorCounter:
	extends Logger
	var count := 0
	var seen := {}

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
		var key := "%s:%d %s %s" % [file, line, code, rationale]
		seen[key] = int(seen.get(key, 0)) + 1


func _initialize() -> void:
	env = TestEnv.new("rules_fuzz")
	OS.add_logger(_errors)
	_run.call_deferred()


func fail(what: String, detail: String = "") -> void:
	san.fail(what, detail)


func check(gs: GameState, after: String) -> void:
	san.check(gs, after)


func _count(key: String, n := 1) -> void:
	tally[key] = int(tally.get(key, 0)) + n


func _run() -> void:
	var games := 10
	var first := 0
	var ai_mode := 0
	var map := "any"
	var days := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("games="):
			games = int(a.substr(6))
		if a.begins_with("first="):
			first = int(a.substr(6))
		if a.begins_with("ai="):
			ai_mode = int(a.substr(3))
		if a.begins_with("map="):
			map = a.substr(4)
		if a.begins_with("days="):
			days = int(a.substr(5))
	GameData.ensure_loaded()
	if map == "campaign":
		for g in range(first, first + games):
			rng.seed = 77000 + g
			AIPlayer.forget_forecasts()
			_campaign(g, ai_mode, days)
		_report(false)
		return
	for g in range(first, first + games):
		rng.seed = 91000 + g
		san.trail = []
		AIPlayer.forget_forecasts()   # so that "first=N games=1" plays game N again exactly
		var map_id: String = map if map != "any" else String(_pick(GameData.SKIRMISH_MAPS))
		var setups := _setups(map_id, ai_mode)
		var gs := GameState.new_game(map_id, setups, 5000 + g)
		_check_setup(gs, map_id, setups)
		var t0 := Time.get_ticks_msec()
		gs = _play(gs, days)
		var line := []
		for s in setups:
			line.append("%s%s%s t%d %d%%" % [s["faction"], "/" + s["ai"] if s["ai"] != "" else "", " seat%d" % s["seat"], s["team"], s["income_pct"]])
		print("game %d (seed %d): %s day %d winner %d battles %d fails %d errors %d (%d ms) %s" % [g, 91000 + g, map_id, gs.data["day"], gs.data["winner"], gs.data["battles"], san.count, _errors.count, Time.get_ticks_msec() - t0, line])
		_count("map " + map_id)
		_count("players %d" % setups.size())
	_report(map == "any" or map == "ember_reach")


## Who plays each seat of the map, as the new-game window would hand it over: the first
## two seats always, a later seat sometimes nobody; teams as the map suggests, at random
## or everyone alone, with at least two sides; now and then a handicap.
func _setups(map_id: String, ai_mode: int) -> Array:
	var m := GameData.load_map(map_id)
	var seats := GameData.map_seats(m)
	var factions: Array = GameData.faction_ids()
	var taken: Array = []
	for s in seats:
		if s < 2 or rng.randf() < 0.7:
			taken.append(s)
	var team_of := {}
	var how := rng.randf()
	for s in taken:
		team_of[s] = s   # alone: its own seat, as NewGameSetup gives it
		if seats > 2 and how < 0.4:
			for t in m.get("teams", []).size():
				if m["teams"][t].has(float(s)) or m["teams"][t].has(s):
					team_of[s] = 100 + t
		elif seats > 2 and how < 0.75 and rng.randf() < 0.8:
			team_of[s] = 100 + rng.randi_range(0, 2)
	var sides := {}
	for s in taken:
		sides[team_of[s]] = true
	if sides.size() < 2:
		team_of[taken[-1]] = int(taken[-1])
	var out: Array = []
	for s in taken:
		var f: String = _pick(factions)
		var classes: Array = GameData.factions[f]["hero_classes"]
		var subs: Array = GameData.subfaction_ids(f)
		var ai := ""
		if ai_mode == 1 and (s == 1 or (s >= 2 and rng.randf() < 0.5)):
			ai = String(_pick(AIPlayer.level_ids()))
		var income: int = _pick([75, 100, 100, 100, 125, 150])
		if rng.randf() < 0.04:
			income = _pick([0, 10, 1000])   # out of range: the game clamps it
		out.append({"name": "P%d" % s, "faction": f, "hero_class": _pick(classes), "subfaction": _pick(subs), "ai": ai,
			"seat": s, "team": team_of[s], "income_pct": income, "army_pct": _pick([100, 100, 150, 200])})
	return out


## The game begins as it was set up: each player in its seat with its team and handicap,
## one hero in its home with the army the handicap gives, an empty seat's strongholds held
## by a neutral garrison.
func _check_setup(gs: GameState, map_id: String, setups: Array) -> void:
	check(gs, "new game")
	var m := GameData.load_map(map_id)
	var seats_taken := {}
	for i in setups.size():
		var s: Dictionary = setups[i]
		var p: Dictionary = gs.player(i)
		seats_taken[int(s["seat"])] = true
		if int(p["seat"]) != int(s["seat"]) or int(p["team"]) != int(s["team"]):
			fail("a player's seat or team is not what was chosen", "%s vs %s" % [p, s])
		if int(p["income_pct"]) != clampi(int(s["income_pct"]), 25, 400):
			fail("the income handicap is not what was chosen", "%d vs %d" % [p["income_pct"], s["income_pct"]])
		var heroes := gs.heroes_of(i)
		if heroes.size() != 1:
			fail("a player does not start with one hero", "%d" % heroes.size())
			continue
		var h: Dictionary = heroes[0]
		var home = gs.town_at(h["pos"])
		if home == null or int(home["owner"]) != i:
			fail("a hero does not start in its own stronghold")
		var base: int = GameState.starting_army(s["faction"])[0]["count"]   # its worth: tests/start_army_tests.gd
		var want := maxi(1, int(round(base * float(clampi(int(s["army_pct"]), 25, 400)) / 100.0)))
		if h["army"].is_empty() or int(h["army"][0]["count"]) != want:
			fail("the starting army does not follow the handicap", "%s, want %d at %d%%" % [h["army"], want, s["army_pct"]])
	for o in m["objects"]:
		if o["type"] != "town":
			continue
		var t = gs.town_at(Vector2i(int(o["pos"][0]), int(o["pos"][1])))
		var seat := int(o.get("player", -1))
		if t == null:
			fail("a stronghold of the map is missing")
		elif not seats_taken.has(seat):
			_count("neutral strongholds")
			if int(t["owner"]) != -1 or t["garrison"].is_empty():
				fail("an empty seat's stronghold is not held by a neutral garrison", "%s owner %d" % [t["name"], t["owner"]])


func _campaign(g: int, ai_mode: int, days: int) -> void:
	var factions: Array = GameData.faction_ids()
	var fa: String = factions[rng.randi_range(0, factions.size() - 1)]
	var fb: String = fa
	while fb == fa:
		fb = factions[rng.randi_range(0, factions.size() - 1)]
	var players := [{"name": "A", "faction": fa}, {"name": "B", "faction": fb, "ai": "normal" if ai_mode == 1 else ""}]
	var gs := Campaign.start(players, 300 + g)
	while true:
		san.trail = ["chapter %d" % gs.data["campaign"]["chapter"]]
		check(gs, "chapter start")
		_check_campaign_start(gs)
		gs = _play(gs, days)
		if not gs.is_game_over():
			gs.data["winner"] = rng.randi_range(0, 1)
		var c: Dictionary = gs.data["campaign"]
		var ends := []
		for cp in 2:
			var hero = gs.hero_by_id(int(c["hero_ids"][Campaign.seat_of(c, cp)]))
			ends.append(hero.duplicate(true))
		Campaign.chapter_finished(gs, int(gs.data["winner"]))
		print("  campaign %d chapter %d: day %d winner %d fails %d errors %d levels %s" % [g, c["chapter"], gs.data["day"], gs.data["winner"], san.count, _errors.count, [ends[0]["level"], ends[1]["level"]]])
		if not Campaign.has_next_chapter(c) or Campaign.is_last_chapter(c):
			Campaign.ending_cards(c)
			break
		gs = Campaign.next_chapter(c, 900 + g)
		var nc: Dictionary = gs.data["campaign"]
		for cp in 2:
			var hero = gs.hero_by_id(int(nc["hero_ids"][Campaign.seat_of(nc, cp)]))
			for k in ["level", "xp", "skills", "boons", "class_id", "powers", "artifacts", "pending_levels", "offer"]:
				if var_to_str(hero[k]) != var_to_str(ends[cp][k]):
					fail("campaign hero changed between chapters: %s" % k, "%s -> %s" % [ends[cp][k], hero[k]])


func _check_campaign_start(gs: GameState) -> void:
	var c: Dictionary = gs.data["campaign"]
	for seat in 2:
		var hero = gs.hero_by_id(int(c["hero_ids"][seat]))
		if hero == null or not hero["alive"]:
			fail("campaign hero missing at chapter start")
			continue
		if hero["army"].is_empty():
			fail("campaign hero starts with no army")
		for a in hero.get("artifacts", {}).values():
			if GameState.artifact_problem(hero, a) != "":
				fail("campaign hero starts wearing a relic it may not", a)
		for id in hero.get("powers", []):
			if not Powers.discipline_powers(hero).has(id):
				fail("campaign hero knows a power outside its discipline", id)


func _report(places_expected: bool) -> void:
	print("==== WHAT THE GAMES DID ====")
	var keys := tally.keys()
	keys.sort()
	for k in keys:
		print("  %s: %d" % [k, tally[k]])
	# A run long enough to enter every place of the map that has them (decision 0034).
	if places_expected and int(tally.get("map ember_reach", 0)) >= 8:
		for p in PLACES:
			if int(tally.get("entered " + p, 0)) == 0:
				fail("a run of %d games on The Ember Reach never entered the %s" % [tally["map ember_reach"], p])
	print("==== FAILS ====")
	san.report()
	print("==== ERRORS ====")
	for k in _errors.seen:
		print("%s x%d" % [k, _errors.seen[k]])
	env.finish()
	var clean := san.count == 0 and _errors.count == 0
	print("RULES FUZZ %s" % ("PASSED" if clean else "FAILED: %d broken rules, %d script errors" % [san.count, _errors.count]))
	quit(0 if clean else 1)


func _play(gs: GameState, days: int) -> GameState:
	var actions := 0
	while not gs.is_game_over() and int(gs.data["day"]) <= days and actions < 40000:
		var pi := gs.current_index()
		if AIPlayer.is_ai(gs, pi):
			san.trail.append("ai turn d%d p%d" % [gs.data["day"], pi])
			var r: BattleResolver = TacticalResolver.new() if rng.randf() < 0.3 else AutoResolver.new()
			AIPlayer.play_turn(gs, r)
			check(gs, "ai turn")
			if not gs.is_game_over():
				_end_turn(gs)
			continue
		# A roaming band that fell upon one of this player's heroes is fought first (decision 0049).
		for _a in 8:
			var amb := gs.next_ambush(pi)
			if amb.is_empty():
				break
			san.trail.append("ambush h%d" % int(amb["attacker_hero_id"]))
			_count("ambushes")
			_battle(gs, gs.hero_by_id(int(amb["attacker_hero_id"])), amb)
			if gs.is_game_over():
				break
		_count("bands out (sum over turns)", gs.data.get("bands", []).size())
		var n := rng.randi_range(3, 25)
		for _i in n:
			actions += 1
			if gs.is_game_over():
				break
			_act(gs, pi)
			check(gs, san.trail[-1] if not san.trail.is_empty() else "")
		if gs.is_game_over():
			break
		if rng.randf() < 0.15:
			gs = _roundtrip(gs)
		san.trail.append("end_turn d%d p%d" % [gs.data["day"], pi])
		_end_turn(gs)
	return gs


## Ends the turn, and checks that the next player was paid its income at its handicap.
func _end_turn(gs: GameState) -> void:
	var next := _next_player(gs)
	var campaign: bool = gs.data.has("campaign")
	var before: Dictionary = gs.player(next)["res"].duplicate()
	var due := gs.daily_income(next)
	var pct := int(gs.player(next).get("income_pct", 100))
	if pct != 100 and not campaign:
		gs.player(next)["income_pct"] = 100
		var full := gs.daily_income(next)
		gs.player(next)["income_pct"] = pct
		for k in full:
			if int(due[k]) != int(round(float(full[k]) * pct / 100.0)):
				fail("income does not follow the handicap", "%s at %d%%: %s, full %s" % [k, pct, due, full])
				break
		_count("turns with a handicap")
	var held: int = gs.data["objects"].filter(func(o): return int(o.get("owner", -1)) == next).size()
	gs.end_turn()
	check(gs, "end_turn")
	# A roaming band may have torn down one of its banners in the night (decision 0049): the
	# site pays nothing that morning.
	var raided: bool = gs.data["objects"].filter(func(o): return int(o.get("owner", -1)) == next).size() < held
	if raided:
		_count("mornings after a raid")
	if not campaign and gs.current_index() == next and not raided:
		for k in due:
			if int(gs.player(next)["res"][k]) - int(before.get(k, 0)) != int(due[k]):
				fail("the income paid is not the daily income", "%s: %s -> %s, due %s" % [k, before, gs.player(next)["res"], due])
				break


func _next_player(gs: GameState) -> int:
	var n: int = gs.data["players"].size()
	var next: int = gs.data["current"]
	for _i in n:
		next = (next + 1) % n
		if gs.data["players"][next]["alive"]:
			break
	return next


## Saves and loads the game: as a file, into a named slot, or as an autosave found again
## as the newest slot. The game read back must be the game that was saved.
func _roundtrip(gs: GameState) -> GameState:
	var before := var_to_str(gs.data)
	var loaded: GameState = null
	var how := rng.randf()
	if how < 0.4:
		var path: String = env.path("rules_fuzz.tres")
		gs.save_to(path)
		loaded = GameState.load_from(path)
		_count("saves to a file")
	elif how < 0.7:
		var id := SaveSlots.save_new(gs, "Fuzz day %d" % gs.data["day"])
		if id == "":
			fail("a named save could not be written")
			return gs
		var info := SaveSlots.read_info(id)
		if int(info.get("day", -1)) != int(gs.data["day"]) or int(info.get("current", -1)) != gs.current_index():
			fail("a slot's summary is not the game saved", str(info))
		loaded = SaveSlots.load_slot(id)
		_count("named saves")
		if SaveSlots.named_count() > 6:
			for info2 in SaveSlots.list():
				if not bool(info2.get("auto", false)):
					SaveSlots.remove(String(info2["id"]))
	else:
		if SaveSlots.autosave(gs) != OK:
			fail("an autosave could not be written")
			return gs
		var autos: Array = SaveSlots.list().filter(func(i): return bool(i.get("auto", false)))
		if autos.size() > SaveSlots.AUTOSAVES:
			fail("more autosaves kept than allowed", "%d" % autos.size())
		var newest := SaveSlots.newest()
		if newest.is_empty() or not bool(newest.get("auto", false)):
			fail("the autosave just made is not the newest slot", str(newest))
			return gs
		loaded = SaveSlots.load_slot(String(newest["id"]))
		_count("autosaves")
	if loaded == null:
		fail("load returned null")
		return gs
	var after := var_to_str(loaded.data)
	if before != after:
		var i := 0
		while i < mini(before.length(), after.length()) and before[i] == after[i]:
			i += 1
		fail("save/load changes the data", "at %d: [%s] vs [%s]" % [i, before.substr(maxi(0, i - 80), 160), after.substr(maxi(0, i - 80), 160)])
	return loaded


func _pick(a: Array) -> Variant:
	return a[rng.randi_range(0, a.size() - 1)] if not a.is_empty() else null


func _act(gs: GameState, pi: int) -> void:
	var trail: Array = san.trail
	var roll := rng.randf()
	var heroes := gs.heroes_of(pi)
	var towns := gs.towns_of(pi)
	if roll < 0.45 and not heroes.is_empty():
		_move(gs, _pick(heroes))
	elif roll < 0.58 and not towns.is_empty():
		var t: Dictionary = _pick(towns)
		var ids: Array = GameData.world["buildings"].keys()
		var b: String = _pick(ids)
		var err := gs.build(t, b)
		trail.append("build %s: %s" % [b, err])
	elif roll < 0.72 and not towns.is_empty():
		var t: Dictionary = _pick(towns)
		var units := gs.recruitable_units(t)
		if not units.is_empty():
			var u: String = _pick(units)
			var mx := gs.max_recruit(t, u)
			var cnt := rng.randi_range(-1, mx + 1)
			var err := gs.recruit(t, u, cnt)
			trail.append("recruit %s x%d (max %d): %s" % [u, cnt, mx, err])
	elif roll < 0.82 and not towns.is_empty():
		var t: Dictionary = _pick(towns)
		var h = gs.hero_at(t["pos"])
		if h != null and h["owner"] == pi:
			var from_g := rng.randf() < 0.7
			var src: Array = t["garrison"] if from_g else h["army"]
			var idx := rng.randi_range(-1, src.size())
			var err := gs.transfer_stack(t, h, from_g, idx)
			trail.append("transfer g=%s %d: %s" % [from_g, idx, err])
		else:
			var dead := gs.dead_heroes_of(pi)
			if not dead.is_empty() and rng.randf() < 0.7:
				var err := gs.revive_hero(t, _pick(dead))
				trail.append("revive: %s" % err)
			else:
				var cls: String = _pick(GameData.factions[t["faction"]]["hero_classes"])
				var err := gs.hire_hero(t, cls)
				trail.append("hire %s: %s" % [cls, err])
	elif roll < 0.90 and not heroes.is_empty():
		var h: Dictionary = _pick(heroes)
		var sub := rng.randf()
		if h["pending_levels"] > 0 and not h["offer"].is_empty():
			gs.choose_skill(h, rng.randi_range(0, 1))
			trail.append("choose skill")
		elif sub < 0.3 and not h.get("pack", []).is_empty():
			var a: String = _pick(h["pack"])
			var err := gs.equip_artifact(h, a, _pick(["", "wargear_1", "wargear_2", "relic"]))
			trail.append("equip %s: %s" % [a, err])
		elif sub < 0.45 and not h.get("artifacts", {}).is_empty():
			var err := gs.unequip_artifact(h, _pick(h["artifacts"].keys()))
			trail.append("unequip: %s" % err)
		elif sub < 0.75:
			var mp := Powers.map_powers(h)
			if not mp.is_empty():
				var p: String = _pick(mp)
				var cells := gs.map_power_cells(h, p)
				var target = _pick(cells) if not cells.is_empty() else GameState.NOWHERE
				var err := gs.cast_map_power(h, p, target)
				trail.append("cast %s -> %s: %s" % [p, target, err])
		else:
			var known: Array = h.get("powers", [])
			if not known.is_empty():
				gs.set_power_enabled(h, _pick(known), rng.randf() < 0.5)
				trail.append("toggle power")
	elif not towns.is_empty():
		var t: Dictionary = _pick(towns)
		var h = gs.hero_at(t["pos"])
		if h != null and h["owner"] == pi and gs.has_vault(t):
			if rng.randf() < 0.5:
				var err := gs.buy_artifact(t, h, rng.randi_range(-1, 3))
				trail.append("buy: %s" % err)
			elif not h.get("pack", []).is_empty():
				var err := gs.sell_artifact(t, h, _pick(h["pack"]))
				trail.append("sell: %s" % err)


func _move(gs: GameState, h: Dictionary) -> void:
	var pi: int = h["owner"]
	var target := GameState.NOWHERE
	var roll := rng.randf()
	if roll < 0.15:
		# One of the map's places (decision 0034), so that long runs enter all of them.
		var places: Array = gs.data["objects"].filter(func(o): return PLACES.has(String(o["type"])))
		if not places.is_empty():
			target = _pick(places)["pos"]
	if target == GameState.NOWHERE and (roll < 0.55 or int(gs.data["day"]) > 20):
		var targets: Array = []
		for t in gs.data["towns"]:
			if t["owner"] != pi:
				targets.append(t["pos"])
		for o in gs.data["objects"]:
			if not GameState.is_gone(o):
				targets.append(o["pos"])
		for e in gs.data["heroes"]:
			if e["alive"] and e["id"] != h["id"]:
				targets.append(e["pos"])
		for b in gs.data.get("bands", []):
			targets.append(b["pos"])
			targets.append(b["pos"])
		for t in gs.towns_of(pi):
			targets.append(t["pos"])
		target = _pick(targets)
	elif target == GameState.NOWHERE:
		var reach := gs.reachable(h)
		if reach.is_empty():
			return
		target = _pick(reach.keys())
	var p := gs.find_path(h, target)
	if p.is_empty():
		return
	var cut: Array = p["path"]
	var place = gs.object_at(target)
	var spent := _spent_at(gs, h, place) if place != null else false
	var before := _gains(gs, h)
	var res := gs.move_hero(h, cut)
	san.trail.append("move h%d -> %s battle=%s ev=%d" % [h["id"], target, res["battle"] != null, res["events"].size()])
	if res["battle"] != null:
		_battle(gs, h, res["battle"])
		return
	if place != null and h["pos"] == place["pos"]:
		_count("entered " + String(place["type"]))
		if spent and _gains(gs, h) != before:
			fail("a place pays twice", "%s: %s -> %s" % [place["type"], before, _gains(gs, h)])
	_check_events(gs, res["events"])
	_try_choices(gs, res["events"])


## True when `hero` has had all a place gives it: a shrine or a scholam it has been to, a
## cache or a battlefield already searched, a nexus drawn on today, a blessing it carries.
func _spent_at(gs: GameState, hero: Dictionary, obj: Dictionary) -> bool:
	var kind := String(GameData.object_def(obj["type"])["kind"])
	match kind:
		"shrine", "school":
			return obj["visited"].has(hero["id"])
		"cache", "artifact":
			return bool(obj["cleared"])
		"font":
			return int(obj.get("used", {}).get(hero["id"], 0)) == int(gs.data["day"])
		"blessing":
			return hero.get("blessings", []).any(func(b): return b["from"] == obj["type"] and int(b["until"]) >= int(gs.data["day"]))
	return false


## What a place can give a hero and its player, to see whether a visit gave anything.
func _gains(gs: GameState, hero: Dictionary) -> String:
	return var_to_str([gs.player(int(hero["owner"]))["res"], hero["xp"], hero["pp"], hero["bonus"], hero.get("blessings", []).size(),
		hero.get("pack", []), hero.get("artifacts", {}), hero["army"]])


## Resolves a battle the random player started: now and then a side that may retreat does
## (the attacker by its own choice, a person defending by the Stand or Retreat question,
## a computer defending as the game asks it), else either resolver fights it.
func _battle(gs: GameState, h: Dictionary, battle: Dictionary) -> void:
	var a_player := int(battle["attacker"]["player"])
	var d_player := int(battle["defender"]["player"])
	if gs.allied(a_player, d_player):
		fail("allies fight each other", "%d and %d, %s" % [a_player, d_player, battle["context"]])
	if battle["context"] == "siege" and GameState.can_retreat(battle, "defender"):
		fail("the defenders of a stronghold may retreat")
	if battle["context"] == "field" and not gs.retreat_refuge(gs.hero_by_id(int(battle["defender_hero_id"]))).is_empty() and not GameState.can_retreat(battle, "defender"):
		fail("a defending hero with a stronghold to run to may not retreat")
	var result := {}
	var how := ""
	if GameState.can_retreat(battle, "attacker") and rng.randf() < 0.12:
		result = GameState.retreat_result(battle, "attacker")
		how = "retreat attacker"
	elif AIPlayer.is_ai(gs, d_player):
		result = AIPlayer.pre_battle_retreat(gs, battle)
		how = "retreat computer" if not result.is_empty() else ""
	elif GameState.can_retreat(battle, "defender") and rng.randf() < 0.3:
		result = GameState.retreat_result(battle, "defender")
		how = "retreat defender"
	var auto := rng.randf() < 0.5
	if result.is_empty():
		result = AutoResolver.new().resolve_now(battle) if auto else TacticalResolver.new().resolve_now(battle)
		how = "auto" if auto else "tac"
		_check_result(battle, result, auto)
	else:
		_count(how)
		_check_retreat_result(battle, result)
	var fled := String(result.get("retreat", ""))
	var runner = null
	if fled != "":
		runner = gs.hero_by_id(int(battle["attacker_hero_id"] if fled == "attacker" else battle["defender_hero_id"]))
	var events := gs.finish_battle(battle, result)
	san.trail.append("battle %s %s winner=%s" % [battle["context"], how, result["winner"]])
	_count("battles " + String(battle["context"]))
	if runner != null:
		var home = gs.town_at(runner["pos"])
		if not runner["alive"] or home == null or int(home["owner"]) != int(runner["owner"]) or not runner["army"].is_empty():
			fail("a hero who retreated is not in its stronghold without its army", "%s at %s, army %s" % [runner["alive"], runner["pos"], runner["army"]])
		elif fled == "attacker" and int(runner["move_left"]) != 0:
			fail("a hero who retreated may march on")
	_check_events(gs, events)
	_try_choices(gs, events)


## A retreat before battle: the side that ran loses its troops and nobody else loses any.
func _check_retreat_result(battle: Dictionary, r: Dictionary) -> void:
	var fled := String(r.get("retreat", ""))
	if not fled in ["attacker", "defender"] or r["winner"] == fled:
		fail("a retreat with the wrong winner", "%s %s" % [fled, r["winner"]])
		return
	var stays: String = r["winner"]
	for i in battle[stays]["stacks"].size():
		if int(r[stays]["stacks"][i]["count"]) != int(battle[stays]["stacks"][i]["count"]):
			fail("the side that stood lost troops to a retreat")
	for s in r[fled]["stacks"]:
		if int(s["count"]) != 0:
			fail("troops of a side that retreated live on")
	if not r[fled]["hero_alive"]:
		fail("a hero died retreating")


## A map place's choice (decision 0034): takes some of its options, now and then one
## that does not exist, as a click on a stale window would. An option that is not offered
## changes nothing; a level bought raises the hero one level; a trade pays what it says.
func _try_choices(gs: GameState, events: Array) -> void:
	for e in events:
		if String(e.get("type", "")) != "choice":
			continue
		if e.has("band_id"):
			_try_band(gs, e)
			continue
		var h = gs.hero_by_id(int(e["hero_id"]))
		var o = gs.object_by_id(int(e["object_id"]))
		if h == null or o == null or e["options"].is_empty():
			fail("a choice without its hero, place or options", str(e))
			continue
		for _i in rng.randi_range(0, 3):
			var opts := gs.place_options(h, o)
			var id := "nonsense" if opts.is_empty() or rng.randf() < 0.2 else String(_pick(opts)["id"])
			if rng.randf() < 0.1 and not opts.is_empty():
				id = "level" if not opts.any(func(x): return x["id"] == "level") else "nonsense"
			var offered := opts.any(func(x): return x["id"] == id)
			var before := _gains(gs, h)
			var level := int(h["level"])
			var res: Dictionary = gs.player(int(h["owner"]))["res"].duplicate()
			var ev := gs.place_action(h, o, id)
			san.trail.append("place %s %s ev=%d" % [o["type"], id, ev.size()])
			_count("place options taken")
			if not offered and _gains(gs, h) != before:
				fail("a place option not offered still did something", "%s %s" % [o["type"], id])
			elif offered and id == "level" and int(h["level"]) != level + 1:
				fail("a level bought at a scholam is not one level", "%d -> %d" % [level, h["level"]])
			elif offered and id == "level" and not gs.place_options(h, o).filter(func(x): return x["id"] == "level").is_empty():
				fail("a scholam offers a second level")
			elif offered and id.begins_with("trade:"):
				for t in GameData.object_def(o["type"]).get("trades", []):
					if "trade:" + String(t["id"]) == id:
						for k in res:
							var want := int(res[k]) - int(t["give"].get(k, 0)) + int(t["get"].get(k, 0))
							if int(gs.player(int(h["owner"]))["res"][k]) != want:
								fail("a trade does not pay what it says", "%s %s" % [id, k])
			_check_events(gs, ev)


## A roaming band's offer (decision 0049): one of its options, now and then one it did not
## offer. Letting it go or taking it in leaves the hero where it stood with its march; taking
## it in adds its troops and removes it; hunting it down is a battle.
func _try_band(gs: GameState, e: Dictionary) -> void:
	var h = gs.hero_by_id(int(e["hero_id"]))
	var band = null
	for b in gs.data["bands"]:
		if int(b["id"]) == int(e["band_id"]):
			band = b
	if h == null or band == null:
		fail("a band's offer without its hero or band", str(e))
		return
	var ids: Array = e["options"].map(func(o): return String(o["id"]))
	var id: String = _pick(ids) if rng.randf() > 0.1 else _pick(["join", "go", "fight", "nonsense"])
	var pos: Vector2i = h["pos"]
	var moves := int(h["move_left"])
	var troops := 0
	for st in h["army"]:
		troops += int(st["count"])
	var out := gs.answer_band(h, int(e["band_id"]), id)
	_count("band offer %s, %s" % [String(e["offer"]), id])
	san.trail.append("band offer %s -> %s" % [e["offer"], id])
	if id == "fight" and out["battle"] == null:
		fail("hunting a band down starts no battle")
	if id != "fight" and (h["pos"] != pos or int(h["move_left"]) != moves):
		fail("answering a band's offer moved the hero", id)
	if id == "join" and String(e["offer"]) != "join" and gs.data["bands"].has(band) == false and out["events"].any(func(x): return String(x.get("text", "")).contains("joins")):
		fail("a band joined that never offered to")
	if id == "join" and String(e["offer"]) == "join":
		var now := 0
		for st in h["army"]:
			now += int(st["count"])
		var extra := 0
		for st in band["guards"]:
			extra += int(st["count"])
		if now != troops + extra or gs.data["bands"].has(band):
			fail("a band that joined is not in the army", "%d + %d -> %d" % [troops, extra, now])
	if out["battle"] != null:
		_battle(gs, h, out["battle"])
	else:
		_check_events(gs, out["events"])


func _check_events(_gs: GameState, events: Array) -> void:
	for e in events:
		if not e.has("type"):
			fail("event without type", str(e))
		elif e["type"] == "message" and (not e.has("title") or not e.has("text")):
			fail("message without title or text", str(e))
		elif e["type"] == "message" and (String(e["text"]).contains("%") and String(e["text"]).contains("%s")):
			fail("message with an unfilled placeholder", String(e["text"]))


func _check_result(battle: Dictionary, r: Dictionary, auto: bool) -> void:
	var tag := "auto" if auto else "tactical"
	if not r["winner"] in ["attacker", "defender"]:
		fail("%s: bad winner" % tag, str(r["winner"]))
		return
	var loser: String = "defender" if r["winner"] == "attacker" else "attacker"
	for side in ["attacker", "defender"]:
		if r[side]["stacks"].size() != battle[side]["stacks"].size():
			fail("%s: result stacks differ in length" % tag)
		for i in r[side]["stacks"].size():
			var s: Dictionary = r[side]["stacks"][i]
			if s["unit"] != battle[side]["stacks"][i]["unit"]:
				fail("%s: result stack order differs" % tag)
			if int(s["count"]) < 0:
				fail("%s: negative count" % tag)
			if int(s["count"]) > int(battle[side]["stacks"][i]["count"]):
				fail("%s: a stack ends bigger than it began" % tag, "%s %d > %d" % [s["unit"], s["count"], battle[side]["stacks"][i]["count"]])
	for s in r[loser]["stacks"]:
		if int(s["count"]) > 0:
			fail("%s: loser has living stacks" % tag)
	if r[loser]["hero_alive"]:
		fail("%s: loser's hero alive" % tag)
	var w: Dictionary = r[r["winner"]]
	var any: bool = w["hero_alive"]
	for s in w["stacks"]:
		if int(s["count"]) > 0:
			any = true
	# Both sides can fall to the last blow and the blow struck back: the attacker has the field then.
	if not any and r["winner"] != "attacker":
		fail("%s: the defender wins with nothing left alive" % tag, "ctx=%s" % battle["context"])
	if r["rounds"] > 60:
		fail("%s: too many rounds" % tag)
