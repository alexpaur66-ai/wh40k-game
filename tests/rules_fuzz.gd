extends SceneTree
## Plays whole games through the rules alone (GameState, both battle resolvers, the
## computer player, the campaign) with random orders, legal and not, saves and loads on
## the way, and checks after every order that the game still makes sense: nobody owes
## resources, no two heroes share a hex, no army is over its places, a fallen hero holds
## nothing, a battle's result fits docs/battle-interface.md, a save reads back the same.
## Fails on any broken rule and on any script error. Headless, about four seconds a game:
##   godot --headless --path . -s res://tests/rules_fuzz.gd -- games=20
##   ... -- games=10 ai=1            the second player is the computer
##   ... -- map=campaign games=2     whole campaigns, chapter after chapter (days=25 a chapter)
##   ... -- first=40                 other dice

var rng := RandomNumberGenerator.new()
var fails := {}
var fail_count := 0
var _errors := ErrorCounter.new()
var trail: Array = []


class ErrorCounter:
	extends Logger
	var count := 0
	var seen := {}

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
		var key := "%s:%d %s %s" % [file, line, code, rationale]
		seen[key] = int(seen.get(key, 0)) + 1


func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()


func fail(what: String, detail: String = "") -> void:
	fail_count += 1
	if not fails.has(what):
		fails[what] = {"n": 0, "first": detail, "trail": trail.slice(maxi(0, trail.size() - 12))}
	fails[what]["n"] += 1


func _run() -> void:
	var games := 10
	var first := 0
	var ai_mode := 0
	var map := "ember_reach"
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
	var factions: Array = GameData.faction_ids()
	if map == "campaign":
		for g in range(first, first + games):
			rng.seed = 77000 + g
			_campaign(g, ai_mode, days)
		_report()
		return
	for g in range(first, first + games):
		rng.seed = 91000 + g
		trail = []
		var setups: Array = []
		for i in 2:
			var f: String = factions[rng.randi_range(0, factions.size() - 1)]
			var classes: Array = GameData.factions[f]["hero_classes"]
			var subs: Array = GameData.subfaction_ids(f)
			var ai := ""
			if ai_mode == 1 and i == 1:
				ai = String(AIPlayer.level_ids()[rng.randi_range(0, AIPlayer.level_ids().size() - 1)])
			setups.append({"name": "P%d" % i, "faction": f, "hero_class": classes[rng.randi_range(0, classes.size() - 1)],
				"subfaction": subs[rng.randi_range(0, subs.size() - 1)], "ai": ai})
		var gs := GameState.new_game(map, setups, 5000 + g)
		var t0 := Time.get_ticks_msec()
		gs = _play(gs, days)
		print("game %d: day %d winner %d battles %d fails %d errors %d (%d ms) %s" % [g, gs.data["day"], gs.data["winner"], gs.data["battles"], fail_count, _errors.count, Time.get_ticks_msec() - t0, [setups[0]["faction"], setups[1]["faction"]]])
	_report()


func _campaign(g: int, ai_mode: int, days: int) -> void:
	var factions: Array = GameData.faction_ids()
	var fa: String = factions[rng.randi_range(0, factions.size() - 1)]
	var fb: String = fa
	while fb == fa:
		fb = factions[rng.randi_range(0, factions.size() - 1)]
	var players := [{"name": "A", "faction": fa}, {"name": "B", "faction": fb, "ai": "normal" if ai_mode == 1 else ""}]
	var gs := Campaign.start(players, 300 + g)
	while true:
		trail = ["chapter %d" % gs.data["campaign"]["chapter"]]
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
		print("  campaign %d chapter %d: day %d winner %d fails %d errors %d levels %s" % [g, c["chapter"], gs.data["day"], gs.data["winner"], fail_count, _errors.count, [ends[0]["level"], ends[1]["level"]]])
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


func _report() -> void:
	print("==== FAILS ====")
	for k in fails:
		print("%s x%d\n   first: %s\n   trail: %s" % [k, fails[k]["n"], fails[k]["first"], fails[k]["trail"]])
	print("==== ERRORS ====")
	for k in _errors.seen:
		print("%s x%d" % [k, _errors.seen[k]])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path()))
	var clean := fail_count == 0 and _errors.count == 0
	print("RULES FUZZ %s" % ("PASSED" if clean else "FAILED: %d broken rules, %d script errors" % [fail_count, _errors.count]))
	quit(0 if clean else 1)


func _play(gs: GameState, days: int) -> GameState:
	var actions := 0
	while not gs.is_game_over() and int(gs.data["day"]) <= days and actions < 40000:
		var pi := gs.current_index()
		if AIPlayer.is_ai(gs, pi):
			trail.append("ai turn d%d" % gs.data["day"])
			var r: BattleResolver = TacticalResolver.new() if rng.randf() < 0.3 else AutoResolver.new()
			AIPlayer.play_turn(gs, r)
			check(gs, "ai turn")
			if not gs.is_game_over():
				gs.end_turn()
				check(gs, "end_turn after ai")
			continue
		var n := rng.randi_range(3, 25)
		for _i in n:
			actions += 1
			if gs.is_game_over():
				break
			_act(gs, pi)
			check(gs, trail[-1] if not trail.is_empty() else "")
		if gs.is_game_over():
			break
		if rng.randf() < 0.15:
			gs = _roundtrip(gs)
		trail.append("end_turn d%d p%d" % [gs.data["day"], pi])
		gs.end_turn()
		check(gs, "end_turn")
	return gs


func _roundtrip(gs: GameState) -> GameState:
	var path := _save_path()
	gs.save_to(path)
	var before := var_to_str(gs.data)
	var loaded := GameState.load_from(path)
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


## One save file per run, so that two runs at once do not read each other's game.
func _save_path() -> String:
	return "user://rules_fuzz_%d.tres" % OS.get_process_id()


func _pick(a: Array) -> Variant:
	return a[rng.randi_range(0, a.size() - 1)] if not a.is_empty() else null


func _act(gs: GameState, pi: int) -> void:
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
	if rng.randf() < 0.45 or int(gs.data["day"]) > 20:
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
		for t in gs.towns_of(pi):
			targets.append(t["pos"])
		target = _pick(targets)
	else:
		var reach := gs.reachable(h)
		if reach.is_empty():
			return
		target = _pick(reach.keys())
	var p := gs.find_path(h, target)
	if p.is_empty():
		return
	var cut: Array = p["path"]
	var res := gs.move_hero(h, cut)
	trail.append("move h%d -> %s battle=%s ev=%d" % [h["id"], target, res["battle"] != null, res["events"].size()])
	if res["battle"] != null:
		var battle: Dictionary = res["battle"]
		var which := rng.randf()
		var result: Dictionary
		if which < 0.5:
			result = AutoResolver.new().resolve_now(battle)
		else:
			result = TacticalResolver.new().resolve_now(battle)
		_check_result(battle, result, which < 0.5)
		var events := gs.finish_battle(battle, result)
		trail.append("battle %s %s winner=%s" % [battle["context"], "auto" if which < 0.5 else "tac", result["winner"]])
		_check_events(gs, events)
		_try_choices(gs, events)
	else:
		_check_events(gs, res["events"])
		_try_choices(gs, res["events"])


## A map place's choice (decision 0034): takes some of its options, now and then one
## that does not exist, as a click on a stale window would.
func _try_choices(gs: GameState, events: Array) -> void:
	for e in events:
		if String(e.get("type", "")) != "choice":
			continue
		var h = gs.hero_by_id(int(e["hero_id"]))
		var o = gs.object_by_id(int(e["object_id"]))
		if h == null or o == null or e["options"].is_empty():
			fail("a choice without its hero, place or options", str(e))
			continue
		for _i in rng.randi_range(0, 3):
			var opts := gs.place_options(h, o)
			var id := "nonsense" if opts.is_empty() or rng.randf() < 0.2 else String(_pick(opts)["id"])
			var ev := gs.place_action(h, o, id)
			trail.append("place %s %s ev=%d" % [o["type"], id, ev.size()])
			_check_events(gs, ev)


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


func check(gs: GameState, after: String) -> void:
	var d: Dictionary = gs.data
	var max_stacks := int(GameData.world["max_stacks"])
	for i in d["players"].size():
		var p: Dictionary = d["players"][i]
		for k in p["res"]:
			if int(p["res"][k]) < 0:
				fail("negative resource %s" % k, "%s after %s" % [p["res"], after])
		if not p["alive"]:
			if not gs.heroes_of(i).is_empty():
				fail("dead player has living heroes", after)
			if not gs.towns_of(i).is_empty():
				fail("dead player has towns", after)
		elif gs.towns_of(i).is_empty():
			fail("living player without towns", after)
	var seen := {}
	for h in d["heroes"]:
		if h["alive"]:
			var pos: Vector2i = h["pos"]
			if not gs.in_bounds(pos):
				fail("living hero out of bounds", "%s after %s" % [pos, after])
				continue
			if gs.move_cost(pos) < 0:
				fail("living hero on impassable ground", after)
			if seen.has(pos):
				fail("two living heroes on one hex", "%s: %s and %s after %s" % [pos, h["name"], seen[pos], after])
			seen[pos] = h["name"]
			var t = gs.town_at(pos)
			if t != null and t["owner"] != h["owner"]:
				fail("hero stands in a stronghold of another owner", "%s owner %d town owner %d after %s" % [h["name"], h["owner"], t["owner"], after])
			var o = gs.object_at(pos)
			if o != null and gs.has_method("is_guarded") and bool(gs.call("is_guarded", o)):
				fail("hero stands on a guarded place", after)
			elif o != null and GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"]:
				fail("hero stands on an unpurged lair", after)
			if h["army"].size() > max_stacks:
				fail("hero army over max stacks", "%d after %s" % [h["army"].size(), after])
			var units := {}
			for s in h["army"]:
				if int(s["count"]) <= 0:
					fail("hero stack with count <= 0", after)
				if units.has(s["unit"]):
					fail("hero has two stacks of one unit", after)
				units[s["unit"]] = true
				if typeof(s["count"]) != TYPE_INT:
					fail("hero stack count not an int", after)
			if int(h["move_left"]) < 0:
				fail("negative move_left", after)
			if int(h["pp"]) < 0 or int(h["pp"]) > Powers.max_points(h):
				fail("power points out of range", "%d of %d (%s) after %s" % [h["pp"], Powers.max_points(h), h["class_id"], after])
			if int(h["pending_levels"]) > 0 and h["offer"].is_empty():
				fail("pending level with no offer", "%s after %s" % [h["class_id"], after])
			if int(h["pending_levels"]) < 0:
				fail("negative pending levels", after)
			if int(h["level"]) != HeroStats.level_for_xp(int(h["xp"])):
				fail("hero level does not match its xp", "L%d xp %d after %s" % [h["level"], h["xp"], after])
			if not d["players"][h["owner"]]["alive"]:
				fail("living hero of a dead player", after)
			for id in h.get("powers", []):
				if not GameData.powers.has(id):
					fail("hero knows an unknown power", id)
			var worn: Array = h.get("artifacts", {}).values()
			for a in worn:
				if GameState.artifact_problem(h, a) != "":
					fail("hero wears a relic it may not", "%s: %s after %s" % [h["class_id"], a, after])
				if worn.count(a) > 1:
					fail("hero wears the same relic twice", after)
			for slot in h.get("artifacts", {}):
				if not GameState.artifact_slots(h["artifacts"][slot]).has(slot):
					fail("relic in the wrong slot", "%s in %s" % [h["artifacts"][slot], slot])
			for sk in h["skills"]:
				if int(h["skills"][sk]) < 1 or int(h["skills"][sk]) > 4:
					fail("skill rank out of range", "%s %d" % [sk, h["skills"][sk]])
		else:
			if h["pos"] != GameState.NOWHERE:
				fail("dead hero has a position", after)
			if not h["army"].is_empty():
				fail("dead hero has an army", after)
	for t in d["towns"]:
		if t["garrison"].size() > max_stacks:
			fail("garrison over max stacks", "%d after %s" % [t["garrison"].size(), after])
		var units := {}
		for s in t["garrison"]:
			if int(s["count"]) <= 0:
				fail("garrison stack with count <= 0", after)
			if units.has(s["unit"]):
				fail("garrison has two stacks of one unit", after)
			units[s["unit"]] = true
		for u in t["available"]:
			if int(t["available"][u]) < 0:
				fail("negative recruits available", after)
		if int(t["owner"]) >= 0 and not d["players"][t["owner"]]["alive"]:
			fail("town owned by a dead player", after)
		if t["buildings"].size() != _unique(t["buildings"]).size():
			fail("building built twice", after)
		for b in t["buildings"]:
			var bd: Dictionary = GameData.building(b)
			if bd.has("blocks") and t["buildings"].has(bd["blocks"]):
				fail("both exclusive buildings built", after)
	for o in d["objects"]:
		for s in o.get("guards", []):
			if int(s["count"]) <= 0:
				fail("guard stack with count <= 0", after)
	if int(d["winner"]) >= 0 and not d["players"][d["winner"]]["alive"]:
		fail("winner is dead", after)
	var alive := 0
	for p in d["players"]:
		if p["alive"]:
			alive += 1
	if alive <= 1 and int(d["winner"]) < 0:
		fail("one player left but no winner", after)
	if not d["players"][d["current"]]["alive"] and int(d["winner"]) < 0:
		fail("current player is dead", after)


func _unique(a: Array) -> Array:
	var out: Array = []
	for x in a:
		if not out.has(x):
			out.append(x)
	return out
