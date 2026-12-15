class_name Showcase
extends RefCounted
## Showcases (decision 0056): ready-made games that put what a build added in front of the
## player at once, so a new build can be tried in a few minutes instead of clicking to the
## second week with a large army first. The title's "What's new" window lists them
## (scripts/ui/showcase_window.gd); each is built here, in code, when it is picked, so it
## always matches the build it ships with: no save file goes stale when the save version moves.
##
## data/showcase.json holds the entries, newest first by "build". An entry:
##   "id", "build" (the morning build that first carries the feature, "YYYY-MM-DD": the day
##   after a merge made after the morning build, 05:17 UTC), "prs" (pull request numbers), "title", "summary" (one line), "try" (what to do, one line each, shown in the
##   window and on the note pinned over the map), "art" ([kind, id] for Art.tex, optional),
##   "variants" (optional: [{"label", "<key>": value, ...}]: every string "$<key>" in the
##   entry's steps, then and try is replaced by the variant's value), "steps" (how the game
##   is built, below) and "then" (what the window does once the turn has begun, below).
##
## Steps, in order (the first is "game", unless the entry plays a film only):
##   game       {"map", "seats": [{"faction", "subfaction", "class", "ai", "name", "team"}], "seed"}
##              Seat 0 is the person who tries the showcase; "ai" names a computer level.
##   day        {"day": 8, "bands_out": true}: the day (and week); "bands_out" lets every lair
##              send its band as a week begins (Bands.week_begins).
##   hero       {"who": 0, "level", "skills": "full", "powers": "all" (or "school": all its rank allows,
##              studied at a Great Shrine, its psychic school left to choose), "army": [[unit, n], ...],
##              "worth": N (scales the army to that worth), "relics": n, "out": n (stands n hexes
##              out of its stronghold), "near": [object types] (stands among them), "move": n}
##   foe_hero   {"who": 1, the hero's keys above}: the foe's first hero stands beside ours; the
##              showcase's target.
##   band       {"lair": type, "units": [[unit, n]], "strike": bool}: a roaming band from the
##              nearest lair of that type, beside our hero and within its leash; "strike" makes
##              it fall upon the hero as the turn begins.
##   lair       {"type": object type, or "kind": "lair", "boss": bool, "guards_pct": 300}: our
##              hero stands beside the nearest such place; the showcase's target.
##   town       {"who": 0, "buildings": "all" or [ids], "prefer": [ids], "garrison": [[unit, n]],
##              "stock": [t1, t2, t3, t4] (troops ready in each tier's dwelling)}
##   last_town  {"who": 1, "garrison": [[unit, n]]}: the foe keeps one stronghold and no hero,
##              its others go to neutral garrisons; our hero stands beside it; the target.
##   reveal     {"who": 0}: the whole map explored.
##   res        {"who": 0, "res": {"req": n, ...}}
## Then: {"do": "map"} (nothing more), "march" (our hero marches on the target: the battle's
## question), "town" (our first stronghold opens), "spellbook", "hero", "school" (the choice of a
## psychic school, decision 0057), "film" ({"chapter": n},
## a chapter's opening film over the title; no game).
##
## A staged game keeps {"id", "variant", "title", "try", "target"} in data["showcase"]; it is
## not autosaved (SaveSlots would push the player's own autosaves out), F5 still saves it.
## tests/showcase_tests.gd builds every entry and variant and checks it; tests/ui_showcase.gd
## opens each through the window. A pull request that adds something a player can see adds an
## entry here (CLAUDE.md).

const PATH := "res://data/showcase.json"
const STEP_KINDS := ["game", "day", "hero", "foe_hero", "band", "lair", "town", "last_town", "reveal", "res"]
const THEN_KINDS := ["map", "march", "town", "spellbook", "hero", "school", "film"]
## Names for the seats a showcase leaves unnamed: people first, then the computer.
const NAMES := ["Red", "Blue", "Green", "Gold"]

static var _data: Dictionary = {}
## Why the last build() failed ("" when it did not).
static var last_error := ""


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_data = parsed if parsed is Dictionary else {"showcases": []}
	return _data


## Every entry, newest first ("build"), in the file's order within a day.
static func all() -> Array:
	var list: Array = data().get("showcases", []).duplicate()
	var order := {}
	for i in list.size():
		order[list[i]] = i
	list.sort_custom(func(a, b):
		var da := String(a.get("build", ""))
		var db := String(b.get("build", ""))
		return da > db if da != db else int(order[a]) < int(order[b]))
	return list


static func by_id(id: String) -> Dictionary:
	for e in data().get("showcases", []):
		if String(e.get("id", "")) == id:
			return e
	return {}


## The newest build any entry names ("" when there is none).
static func newest_build() -> String:
	var l := all()
	return String(l[0].get("build", "")) if not l.is_empty() else ""


## An entry's variants: [{}] when it has none, so every entry has at least one.
static func variants(entry: Dictionary) -> Array:
	var v: Array = entry.get("variants", [])
	return v if not v.is_empty() else [{}]


## The entry as one variant plays it: "$key" strings in its steps, then and try replaced.
static func resolve(entry: Dictionary, variant := 0) -> Dictionary:
	var vs := variants(entry)
	var vals: Dictionary = vs[clampi(variant, 0, vs.size() - 1)]
	var out := entry.duplicate(true)
	for k in ["steps", "then", "try", "summary"]:
		if out.has(k):
			out[k] = _sub(out[k], vals)
	return out


static func _sub(v: Variant, vals: Dictionary) -> Variant:
	if v is String and String(v).begins_with("$"):
		var key := String(v).substr(1)
		return vals[key] if vals.has(key) else v
	if v is String:
		var s := String(v)
		for key in vals:
			if vals[key] is String:
				s = s.replace("$" + String(key), String(vals[key]))
		return s
	if v is Array:
		return (v as Array).map(func(x): return _sub(x, vals))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _sub(v[k], vals)
		return d
	return v


## What the window does once the game is up (or instead of one): {"do": ...}.
static func then_of(entry: Dictionary, variant := 0) -> Dictionary:
	var t: Variant = resolve(entry, variant).get("then", {})
	if t is String:
		return {"do": t}
	return t if t is Dictionary and not t.is_empty() else {"do": "map"}


## True when the entry builds a game; a film-only entry does not.
static func has_game(entry: Dictionary) -> bool:
	return not entry.get("steps", []).is_empty()


## The staged game of entry `id` (as `variant`), or null with last_error saying why.
static func build(id: String, variant := 0, seed := 0) -> GameState:
	last_error = ""
	GameData.ensure_loaded()
	var entry := by_id(id)
	if entry.is_empty():
		last_error = "no showcase %s" % id
		return null
	var e := resolve(entry, variant)
	var steps: Array = e.get("steps", [])
	if steps.is_empty() or String(steps[0].get("do", "")) != "game":
		last_error = "%s: the first step must be \"game\"" % id
		return null
	var gs := _game(steps[0], seed)
	if gs == null:
		return null
	gs.data["showcase"] = {"id": id, "variant": variant, "title": String(e.get("title", id)), "try": e.get("try", []).duplicate(),
		"target": GameState.NOWHERE}
	for i in range(1, steps.size()):
		var s: Dictionary = steps[i]
		var err := _step(gs, s)
		if err != "":
			last_error = "%s step %d (%s): %s" % [id, i, s.get("do", "?"), err]
			return null
	for pi in gs.data["players"].size():
		if gs.data["players"][pi]["alive"]:
			gs.update_explored(pi)
	return gs


## The showcase a game was staged from ({} for any other game).
static func of(gs: GameState) -> Dictionary:
	return {} if gs == null else of_data(gs.data)


## The same, from a game's data (a save read back, say).
static func of_data(d: Dictionary) -> Dictionary:
	var s = d.get("showcase", {})
	return s if s is Dictionary else {}


static func is_showcase(gs: GameState) -> bool:
	return not of(gs).is_empty()


## Where "march" leads our hero (GameState.NOWHERE when the entry set no target).
static func target(gs: GameState) -> Vector2i:
	var t = of(gs).get("target", GameState.NOWHERE)
	return t if t is Vector2i else GameState.NOWHERE


## What is wrong with data/showcase.json as data ([] when nothing): missing keys, unknown
## steps or thens, ids used twice, days that are not dates.
static func problems() -> Array:
	var out: Array = []
	var seen := {}
	for e in data().get("showcases", []):
		var id := String(e.get("id", ""))
		if id == "" or seen.has(id):
			out.append("showcase id missing or used twice: '%s'" % id)
		seen[id] = true
		for k in ["build", "title", "summary", "try"]:
			if not e.has(k):
				out.append("%s has no %s" % [id, k])
		var day := String(e.get("build", ""))
		if day.length() != 10 or day[4] != "-" or day[7] != "-":
			out.append("%s: 'build' is not YYYY-MM-DD: %s" % [id, day])
		for s in e.get("steps", []):
			if not STEP_KINDS.has(String(s.get("do", ""))):
				out.append("%s: unknown step %s" % [id, s.get("do", "")])
		for vi in variants(e).size():
			var t := then_of(e, vi)
			if not THEN_KINDS.has(String(t.get("do", ""))):
				out.append("%s: unknown then %s" % [id, t.get("do", "")])
			if String(t.get("do", "")) == "film" and has_game(e):
				out.append("%s: a film plays without a game: no steps" % id)
			if String(t.get("do", "")) != "film" and not has_game(e):
				out.append("%s: no steps to build its game" % id)
		for v in e.get("variants", []):
			if String(v.get("label", "")) == "":
				out.append("%s: a variant without a label" % id)
	return out


# --- Steps ---------------------------------------------------------------------------------

static func _game(s: Dictionary, seed: int) -> GameState:
	var map_id := String(s.get("map", "ember_reach"))
	if not GameData.SKIRMISH_MAPS.has(map_id):
		last_error = "game: %s is not a skirmish map" % map_id
		return null
	var setups: Array = []
	var seats: Array = s.get("seats", [])
	var named := 0
	for i in seats.size():
		var seat: Dictionary = seats[i]
		var f := String(seat.get("faction", ""))
		if not GameData.factions.has(f):
			last_error = "game: no faction %s" % f
			return null
		var setup := {"faction": f, "seat": i, "team": int(seat.get("team", i)), "ai": String(seat.get("ai", ""))}
		setup["name"] = String(seat.get("name", NAMES[named % NAMES.size()] if setup["ai"] == "" else ""))
		if setup["ai"] == "":
			named += 1
		elif String(setup["name"]) == "":
			setup["name"] = String(GameData.factions[f]["name"])
		var sub := String(seat.get("subfaction", ""))
		setup["subfaction"] = sub if GameData.subfaction_ids(f).has(sub) else String(GameData.subfaction_ids(f)[0])
		var cls := String(seat.get("class", ""))
		if cls != "":
			if not GameData.factions[f]["hero_classes"].has(cls):
				last_error = "game: %s is not a %s hero class" % [cls, f]
				return null
			setup["hero_class"] = cls
		setups.append(setup)
	return GameState.new_game(map_id, setups, int(s.get("seed", seed if seed != 0 else 1306)))


static func _step(gs: GameState, s: Dictionary) -> String:
	match String(s.get("do", "")):
		"day":
			gs.data["day"] = maxi(1, int(s.get("day", 1)))
			if bool(s.get("bands_out", false)):
				Bands.week_begins(gs)
			return ""
		"hero":
			var h = _hero_of(gs, int(s.get("who", 0)))
			if h == null:
				return "player %d has no hero" % int(s.get("who", 0))
			var err := _shape_hero(gs, h, s)
			if err != "":
				return err
			if s.has("out"):
				err = _stand_out(gs, h, int(s["out"]))
			elif s.has("near"):
				err = _stand_near(gs, h, s["near"])
			_refresh_hero(h, s)
			return err
		"foe_hero":
			return _foe_hero(gs, s)
		"band":
			return _band(gs, s)
		"lair":
			return _lair(gs, s)
		"town":
			return _town(gs, s)
		"last_town":
			return _last_town(gs, s)
		"reveal":
			var explored: Dictionary = gs.data["players"][int(s.get("who", 0))]["explored"]
			for y in gs.height():
				for x in gs.width():
					explored[Vector2i(x, y)] = true
			return ""
		"res":
			var p: Dictionary = gs.data["players"][int(s.get("who", 0))]
			for k in s.get("res", {}):
				p["res"][String(k)] = int(s["res"][k])
			return ""
	return "unknown step"


static func _hero_of(gs: GameState, who: int) -> Variant:
	if who < 0 or who >= gs.data["players"].size():
		return null
	var hs := gs.heroes_of(who)
	return hs[0] if not hs.is_empty() else null


## Level, skills, powers, army and relics, as the step asks.
static func _shape_hero(gs: GameState, h: Dictionary, s: Dictionary) -> String:
	if s.has("level"):
		var lv := clampi(int(s["level"]), 1, 40)
		h["level"] = lv
		h["xp"] = HeroStats.xp_for_level(lv)
		h["pending_levels"] = 0
		h["offer"] = []
		if String(s.get("skills", "full")) == "full":
			_train(h)
	if s.has("army"):
		var army: Array = []
		for st in s["army"]:
			var u := String(st[0])
			if not GameData.units.has(u):
				return "no unit %s" % u
			if not gs.add_stack(army, u, maxi(1, int(st[1]))):
				return "more than %d stacks" % int(GameData.world["max_stacks"])
		if s.has("worth"):
			army = scaled(army, float(s["worth"]))
		h["army"] = army
	if String(s.get("powers", "")) == "all":
		Powers.learn_all(h)
	elif String(s.get("powers", "")) == "school":
		# Studied everywhere, but its psychic school is the person's to choose (decision 0057).
		Powers.sync(h, 4)
		h["pp"] = Powers.max_points(h)
	var relics := int(s.get("relics", 0))
	if relics > 0:
		var ids: Array = GameData.artifacts.keys()
		ids.sort()
		var worn := 0
		for a in ids:
			if worn >= relics:
				break
			if GameState.artifact_problem(h, a) == "" and gs.give_artifact(h, a) and gs.equip_artifact(h, a) == "":
				worn += 1
	return ""


## Skills for a hero of its level: one rank a level, its discipline (or first skill) to the
## top, then its favoured skills a few ranks each, as a player might have chosen them.
static func _train(h: Dictionary) -> void:
	var cls: Dictionary = GameData.hero_classes[h["class_id"]]
	if cls.get("skills", []).is_empty():
		return
	var top := GameData.skill_ranks.size()
	var start := String(cls["starting_skill"])
	var skills := {start: 1}
	var picks := int(h["level"]) - 1
	var order: Array = []
	var d := Powers.discipline(h)
	if not d.is_empty():
		order.append(String(d["skill"]))
	order.append(start)
	for sk in GameData.favoured_skills(String(h["class_id"])):
		if not order.has(sk):
			order.append(sk)
	var caps := [top, top]
	for pass_i in 2:
		for i in order.size():
			var sk: String = order[i]
			var cap: int = caps[i] if i < caps.size() else (2 if pass_i == 0 else 3)
			while picks > 0 and int(skills.get(sk, 0)) < cap:
				skills[sk] = int(skills.get(sk, 0)) + 1
				picks -= 1
	h["skills"] = skills


static func _refresh_hero(h: Dictionary, s: Dictionary = {}) -> void:
	h["move_left"] = int(s.get("move", HeroStats.compute(h)["move"]))
	h["pp"] = Powers.max_points(h)


## An army scaled so that it is worth about `worth` (Balance.unit_value), stack by stack alike.
static func scaled(army: Array, worth: float) -> Array:
	var now := 0.0
	for st in army:
		now += Balance.unit_value(String(st["unit"])) * int(st["count"])
	if now <= 0.0 or worth <= 0.0:
		return army
	var k := worth / now
	return army.map(func(st): return {"unit": st["unit"], "count": maxi(1, int(round(int(st["count"]) * k)))})


static func _foe_hero(gs: GameState, s: Dictionary) -> String:
	var mine = _hero_of(gs, 0)
	var h = _hero_of(gs, int(s.get("who", 1)))
	if mine == null or h == null:
		return "no hero for us or the foe"
	var err := _shape_hero(gs, h, s)
	if err != "":
		return err
	var c := _beside(gs, mine["pos"], _town_pos(gs, int(h["owner"])))
	if c == GameState.NOWHERE:
		return "no free hex beside our hero"
	h["pos"] = c
	_refresh_hero(h, s)
	gs.data["showcase"]["target"] = c
	return ""


static func _band(gs: GameState, s: Dictionary) -> String:
	var h = _hero_of(gs, 0)
	if h == null:
		return "no hero"
	var lair := _nearest(gs, h["pos"], func(o): return String(o["type"]) == String(s.get("lair", "")) and Bands.breeds(o))
	if lair.is_empty():
		return "no ordinary lair %s" % s.get("lair", "")
	var guards: Array = []
	for st in s.get("units", []):
		Bands._add(guards, String(st[0]), int(st[1]))
	var fam := GameState.guard_family(guards)
	if fam == "":
		return "the band's units are of no one family"
	for b in Bands.all(gs).duplicate():
		if int(b.get("home", -1)) == int(lair["id"]):
			Bands._remove(gs, b)
	var leash := int(Bands.cfg().get("leash", 4))
	var spot := GameState.NOWHERE
	var cells: Array = Hex.neighbors(h["pos"])
	cells.sort_custom(func(a, b): return Hex.distance(a, lair["pos"]) < Hex.distance(b, lair["pos"]))
	for c: Vector2i in cells:
		if _free(gs, c) and Hex.distance(c, lair["pos"]) <= leash:
			spot = c
			break
	if spot == GameState.NOWHERE:
		return "no free hex beside the hero within the leash of the %s" % lair["type"]
	var band := {"id": gs._new_id(), "type": "band", "family": fam, "home": lair["id"], "home_pos": lair["pos"], "pos": spot,
		"guards": guards, "born": int(gs.data["day"]), "strike": int(h["id"]) if bool(s.get("strike", false)) else -1}
	gs.data["bands"].append(band)
	return ""


static func _lair(gs: GameState, s: Dictionary) -> String:
	var h = _hero_of(gs, 0)
	if h == null:
		return "no hero"
	var want_type := String(s.get("type", ""))
	var want_kind := String(s.get("kind", "lair"))
	var boss := bool(s.get("boss", false))
	var o := _nearest(gs, h["pos"], func(o):
		var def := GameData.object_def(String(o["type"]))
		if o["cleared"] or not GameState.is_guarded(o):
			return false
		if want_type != "":
			return String(o["type"]) == want_type
		return String(def.get("kind", "")) == want_kind and bool(def.get("boss", false)) == boss)
	if o.is_empty():
		return "no guarded %s" % (want_type if want_type != "" else want_kind)
	var pct := int(s.get("guards_pct", 100))
	if pct != 100:
		for st in o["guards"]:
			if not GameData.is_boss(String(st["unit"])):
				st["count"] = maxi(1, int(round(int(st["count"]) * pct / 100.0)))
	var c := _beside(gs, o["pos"], h["pos"])
	if c == GameState.NOWHERE:
		return "no free hex beside the %s" % o["type"]
	h["pos"] = c
	_refresh_hero(h, s)
	gs.data["showcase"]["target"] = o["pos"]
	return ""


static func _town(gs: GameState, s: Dictionary) -> String:
	var who := int(s.get("who", 0))
	var towns := gs.towns_of(who)
	if towns.is_empty():
		return "player %d has no stronghold" % who
	var town: Dictionary = towns[0]
	var b: Variant = s.get("buildings", [])
	if b is String and b == "all" or b is Array and not (b as Array).is_empty():
		var p: Dictionary = gs.data["players"][who]
		var kept: Dictionary = p["res"].duplicate()
		var order: Array = s.get("prefer", []).duplicate()
		var listed: Array = GameData.world["buildings"].keys() if b is String else b
		for id in listed:
			if not order.has(id):
				order.append(id)
		for _round in 4:   # a building whose requirement comes later in the list waits a round
			for id in order:
				p["res"] = {"req": 999999, "prom": 9999, "relics": 9999}
				town["built_today"] = false
				gs.build(town, String(id))
		p["res"] = kept
		town["built_today"] = false
		if b is Array:
			for id in b:
				if not town["buildings"].has(id):
					return "could not raise %s" % id
	if s.has("stock"):
		var stock: Array = s["stock"]
		for u in town["available"].keys():
			var tier := int(GameData.unit(String(u)).get("tier", 1))
			if tier >= 1 and tier <= stock.size():
				town["available"][u] = int(stock[tier - 1])
	if s.has("garrison"):
		var g: Array = []
		for st in s["garrison"]:
			gs.add_stack(g, String(st[0]), maxi(1, int(st[1])))
		town["garrison"] = g
	return ""


static func _last_town(gs: GameState, s: Dictionary) -> String:
	var who := int(s.get("who", 1))
	var mine = _hero_of(gs, 0)
	var towns := gs.towns_of(who)
	if mine == null or towns.is_empty():
		return "no hero of ours or no stronghold of the foe"
	for h in gs.heroes_of(who):
		gs._kill_hero(h)
	var last: Dictionary = towns[0]
	for i in range(1, towns.size()):
		towns[i]["owner"] = -1
	var g: Array = []
	for st in s.get("garrison", []):
		gs.add_stack(g, String(st[0]), maxi(1, int(st[1])))
	last["garrison"] = g
	var c := _beside(gs, last["pos"], mine["pos"])
	if c == GameState.NOWHERE:
		return "no free hex beside the foe's stronghold"
	mine["pos"] = c
	_refresh_hero(mine)
	gs.data["showcase"]["target"] = last["pos"]
	return ""


# --- Where things stand ---------------------------------------------------------------------

## True when a hero or band may stand on `c`: open ground with nothing on it.
static func _free(gs: GameState, c: Vector2i) -> bool:
	return gs.in_bounds(c) and gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.object_at(c) == null


## A free hex beside `c`, the one nearest `toward`.
static func _beside(gs: GameState, c: Vector2i, toward: Vector2i) -> Vector2i:
	var cells: Array = Hex.neighbors(c).filter(func(n): return _free(gs, n))
	if cells.is_empty():
		return GameState.NOWHERE
	cells.sort_custom(func(a, b): return Hex.distance(a, toward) < Hex.distance(b, toward))
	return cells[0]


static func _town_pos(gs: GameState, who: int) -> Vector2i:
	var towns := gs.towns_of(who)
	return towns[0]["pos"] if not towns.is_empty() else Vector2i(gs.width() / 2, gs.height() / 2)


## The hero stands `d` hexes out of its stronghold, toward the middle of the map.
static func _stand_out(gs: GameState, h: Dictionary, d: int) -> String:
	var from: Vector2i = h["pos"]
	var mid := Vector2i(gs.width() / 2, gs.height() / 2)
	var best := GameState.NOWHERE
	for c: Vector2i in Hex.within(from, d):
		if Hex.distance(c, from) != d or not _free(gs, c) or gs.find_path(h, c).is_empty():
			continue
		if best == GameState.NOWHERE or Hex.distance(c, mid) < Hex.distance(best, mid):
			best = c
	if best == GameState.NOWHERE:
		return "no free hex %d out of the stronghold" % d
	h["pos"] = best
	return ""


## The hero stands where the nearest places of each listed type are, all together, closest.
static func _stand_near(gs: GameState, h: Dictionary, types: Array) -> String:
	var best := GameState.NOWHERE
	var best_score := 1 << 30
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not _free(gs, c):
				continue
			var score := 0
			for t in types:
				var o := _nearest(gs, c, func(o): return String(o["type"]) == String(t))
				if o.is_empty():
					return "no %s on the map" % t
				var d := Hex.distance(c, o["pos"])
				score += d if d >= 2 else 50   # not on a place's doorstep
			if score < best_score:
				best_score = score
				best = c
	if best == GameState.NOWHERE:
		return "no free hex near %s" % str(types)
	h["pos"] = best
	return ""


static func _nearest(gs: GameState, from: Vector2i, ok: Callable) -> Dictionary:
	var best := {}
	var best_d := 1 << 30
	for o in gs.data["objects"]:
		if ok.call(o):
			var d := Hex.distance(from, o["pos"])
			if d < best_d:
				best_d = d
				best = o
	return best
