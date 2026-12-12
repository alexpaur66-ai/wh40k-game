class_name Bands
## Roaming bands of the neutral families (data/neutrals.json "bands", decision 0049).
##
## On maps whose monsters roam (GameState.data["monsters_roam"]: every skirmish map), the
## lairs of the four families send out bands. A band is kept in GameState.data["bands"], not
## among the map objects, because it moves:
##   {"id", "type": "band", "family", "home": lair object id, "home_pos", "pos", "guards",
##    "born": day, "strike": hero id or -1}
## Its "type" names the "band" place of data/world.json, so a battle against it is a lair
## battle ("context": "lair", "band": true, "object_id": the band's id, "lair_type": "band").
##
## What happens when:
##   start of a week  week_begins(): each unpurged ordinary lair with no band out sends one;
##                    at the start of each month the purged ones are held again (new guards)
##   each morning     day_begins(): every band marches: it hunts a hero it would beat, or
##                    tears down the banner of an unguarded site, or wanders, within its leash
##   a player's turn  next_ambush(): a band that ended its march beside one of the player's
##                    heroes strikes: the caller fights the battle it returns
##   a hero meets one GameState._march(): a band far weaker than the hero's army does not
##                    fight but makes an offer (offer_event); answer() carries out the choice


static func cfg() -> Dictionary:
	return GameData.neutrals.get("bands", {})


## True when the monsters of this game roam.
static func on(gs: GameState) -> bool:
	return bool(gs.data.get("monsters_roam", false))


static func all(gs: GameState) -> Array:
	return gs.data.get("bands", [])


static func at(gs: GameState, p: Vector2i) -> Variant:
	for b in all(gs):
		if b["pos"] == p:
			return b
	return null


static func by_id(gs: GameState, id: int) -> Variant:
	for b in all(gs):
		if int(b["id"]) == id:
			return b
	return null


## What a band is called in a sentence: "Tyranid brood", "plague band".
static func name_of(band: Dictionary) -> String:
	var fam := GameData.family(String(band.get("family", "")))
	return String(fam.get("band", "roaming band"))


## The same as a title: "Tyranid brood", "Plague band".
static func title_of(band: Dictionary) -> String:
	var n := name_of(band)
	return n.left(1).to_upper() + n.substr(1)


## The family's name, as the side is named in battle ("Tyranids", "Plague of Nurgle").
static func family_name(band: Dictionary) -> String:
	return String(GameData.family(String(band.get("family", ""))).get("name", "Monsters"))


## How many move points a band of this family marches in a morning.
static func roam_points(band: Dictionary) -> int:
	return int(GameData.family(String(band.get("family", ""))).get("roam", 10))


static func worth(stacks: Array) -> float:
	return AIPlayer.army_value(stacks)


## An army's worth with its hero, as the computer player counts it (AIPlayer._force).
static func force(hero: Dictionary) -> float:
	var per_level := float(AIPlayer.config().get("values", {}).get("hero_level_value", 0.0))
	return worth(hero["army"]) + float(hero.get("level", 1)) * per_level


## A cell a band may stand on or march through: open ground, no place, stronghold, hero or
## other band, and no more than the leash from its lair.
static func _free(gs: GameState, band: Dictionary, c: Vector2i) -> bool:
	if not gs.in_bounds(c) or gs.move_cost(c) < 0:
		return false
	if Hex.distance(c, band["home_pos"]) > int(cfg().get("leash", 4)):
		return false
	if gs.object_at(c) != null or gs.town_at(c) != null or gs.hero_at(c) != null:
		return false
	var other = at(gs, c)
	return other == null or int(other["id"]) == int(band["id"])


## The cells the band can reach this morning, as {cell: march cost}, its own cell included.
static func reach(gs: GameState, band: Dictionary, budget: int) -> Dictionary:
	var start: Vector2i = band["pos"]
	var dist := {start: 0}
	var frontier := [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		for n: Vector2i in Hex.neighbors(cur):
			if not _free(gs, band, n):
				continue
			var nd: int = int(dist[cur]) + gs.move_cost(n)
			if nd > budget:
				continue
			if not dist.has(n) or nd < int(dist[n]):
				dist[n] = nd
				frontier.append(n)
	return dist


# --- The weeks: bands go out, and each month new guards -------------------------

## Called by GameState.end_turn at the start of every week, after the guards grew and the
## bosses rose.
static func week_begins(gs: GameState) -> void:
	if not on(gs):
		return
	var week := gs.week()
	var every := int(cfg().get("month", {}).get("weeks", 4))
	if every > 0 and week > every and (week - 1) % every == 0:
		_new_guards(gs)
	if week >= int(cfg().get("from_week", 2)):
		for o in gs.data["objects"]:
			_send_out(gs, o)


## The ordinary lairs of a family (not a boss's), which send out bands and are held again
## each month.
static func breeds(o: Dictionary) -> bool:
	var def := GameData.object_def(String(o["type"]))
	return String(def.get("kind", "")) == "lair" and not bool(def.get("boss", false))


static func _send_out(gs: GameState, lair: Dictionary) -> void:
	if not breeds(lair) or lair["cleared"] or not GameState.is_guarded(lair):
		return
	var fam := GameState.guard_family(lair.get("guards", []))
	if fam == "":
		return
	for b in all(gs):
		if int(b.get("home", -1)) == int(lair["id"]):
			return   # one band out at a time
	var share := int(cfg().get("share_pct", 34))
	var leaving: Array = []
	var left: Array = []
	var n_out := 0
	for st in lair["guards"]:
		var n := int(st["count"])
		var out := 0 if GameData.is_boss(String(st["unit"])) else int(floor(n * share / 100.0))
		if out > 0:
			_add(leaving, String(st["unit"]), out)
			n_out += out
		left.append({"unit": st["unit"], "count": n - out})
	if n_out < int(cfg().get("min_models", 3)):
		return
	var band := {"id": -1, "type": "band", "family": fam, "home": lair["id"], "home_pos": lair["pos"], "pos": lair["pos"],
		"guards": leaving, "born": int(gs.data["day"]), "strike": -1}
	var spots: Array = []
	for c: Vector2i in Hex.neighbors(lair["pos"]):
		if _free(gs, band, c):
			spots.append(c)
	if spots.is_empty():
		return
	band["pos"] = spots[gs._rng().randi_range(0, spots.size() - 1)]
	band["id"] = gs._new_id()
	lair["guards"] = left.filter(func(s): return int(s["count"]) > 0)
	gs.data["bands"].append(band)


static func _add(stacks: Array, unit: String, n: int) -> void:
	for s in stacks:
		if s["unit"] == unit:
			s["count"] = int(s["count"]) + n
			return
	stacks.append({"unit": unit, "count": n})


## New guards each month: every purged ordinary lair whose first guards are known is held
## again by them, grown as if never purged, with a share of its spoils and no relic. A hero
## standing in the ruins keeps it empty. Each player who has found such a lair is told.
static func _new_guards(gs: GameState) -> void:
	var growth: Dictionary = GameData.neutrals.get("growth", {})
	var grow := bool(gs.data.get("guards_grow", false)) and bool(cfg().get("month", {}).get("grow", true))
	var weeks := mini(gs.week() - 1, int(growth.get("weeks", 0))) if grow else 0
	var pct := int(growth.get("pct", 0))
	var retaken: Array = []
	for o in gs.data["objects"]:
		if not breeds(o) or not o["cleared"] or not o.has("origin") or gs.hero_at(o["pos"]) != null:
			continue
		var guards: Array = []
		for st in o["origin"]:
			var n := int(st["count"])
			for _w in weeks:
				n += maxi(1, int(round(n * pct / 100.0)))
			guards.append({"unit": st["unit"], "count": n})
		o["guards"] = guards
		o["cleared"] = false
		o["grown"] = weeks
		o["retaken"] = int(o.get("retaken", 0)) + 1
		o.erase("artifact")
		if not o.has("origin_loot"):
			o["origin_loot"] = o.get("loot", {}).duplicate()
		var loot := {}
		for k in o["origin_loot"]:
			loot[k] = int(round(int(o["origin_loot"][k]) * int(cfg().get("month", {}).get("loot_pct", 50)) / 100.0))
		o["loot"] = loot
		retaken.append(o)
	if retaken.is_empty():
		return
	for pi in gs.data["players"].size():
		if not gs.data["players"][pi]["alive"]:
			continue
		var known: Array = []
		for o in retaken:
			if gs.data["players"][pi]["explored"].has(o["pos"]):
				known.append("the " + String(GameData.object_def(o["type"])["name"]))
		if not known.is_empty():
			gs._news(pi, "A new month: monsters hold %s again. Purge %s once more for a share of the spoils." % [
				GameState._and_list(known), "it" if known.size() == 1 else "them"])


# --- The mornings: bands march ----------------------------------------------

## Called by GameState.end_turn every new day (after the start of a week), before the first
## player's turn begins.
static func day_begins(gs: GameState) -> void:
	if not on(gs):
		return
	for b in all(gs):
		b["strike"] = -1
	for b in all(gs).duplicate():
		_march(gs, b)


static func _march(gs: GameState, band: Dictionary) -> void:
	var dist := reach(gs, band, roam_points(band))
	if _hunt(gs, band, dist):
		return
	if _raid(gs, band, dist):
		return
	if gs._rng().randi_range(1, 100) > int(cfg().get("wander_pct", 60)):
		return
	var spots: Array = []
	for c: Vector2i in dist:
		if c != band["pos"] and not _by_gate(gs, c):
			spots.append(c)
	if not spots.is_empty():
		spots.sort()
		band["pos"] = spots[gs._rng().randi_range(0, spots.size() - 1)]


## True next to a stronghold: a band does not wander up to the gates (it may when it hunts).
static func _by_gate(gs: GameState, c: Vector2i) -> bool:
	for n: Vector2i in Hex.neighbors(c):
		if gs.town_at(n) != null:
			return true
	return false


## The nearest cell of `dist` beside `target` ({} when there is none), as [cell, cost].
static func _beside(dist: Dictionary, target: Vector2i) -> Array:
	var best: Array = []
	for n: Vector2i in Hex.neighbors(target):
		if dist.has(n) and (best.is_empty() or int(dist[n]) < int(best[1])):
			best = [n, int(dist[n])]
	return best


## A hero the band would beat, within reach of a cell beside it: the band marches there and
## strikes when that hero's turn begins. The weakest prey first. A hero in a stronghold is safe.
static func _hunt(gs: GameState, band: Dictionary, dist: Dictionary) -> bool:
	var leash := int(cfg().get("leash", 4))
	var best := {}
	var best_win := 2.0
	for h in gs.data["heroes"]:
		if not h["alive"] or gs.town_at(h["pos"]) != null or Hex.distance(h["pos"], band["home_pos"]) > leash + 1:
			continue
		if all(gs).any(func(o): return o != band and int(o.get("strike", -1)) == int(h["id"])):
			continue   # another band strikes this hero already
		var spot := _beside(dist, h["pos"])
		if spot.is_empty():
			continue
		var win := float(GameState.battle_forecast(battle(gs, h, band, true), int(cfg().get("strike_sims", 5)))["win"])
		if win <= float(cfg().get("strike_win", 0.5)) and win < best_win:
			best_win = win
			best = {"hero": h, "cell": spot[0]}
	if best.is_empty():
		return false
	band["pos"] = best["cell"]
	band["strike"] = int(best["hero"]["id"])
	return true


## A site held by a player, with no hero near enough to stop it: the band marches beside it
## and tears down the banner, at most once in `raid_days`. The owner is told.
static func _raid(gs: GameState, band: Dictionary, dist: Dictionary) -> bool:
	if band.has("raided") and int(gs.data["day"]) - int(band["raided"]) < int(cfg().get("raid_days", 7)):
		return false   # one raid a week
	var guard_r := int(cfg().get("raid_guard", 2))
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"]).get("kind", "")) != "site" or int(o.get("owner", -1)) < 0:
			continue
		var spot := _beside(dist, o["pos"])
		if spot.is_empty():
			continue
		if gs.data["heroes"].any(func(h): return h["alive"] and Hex.distance(h["pos"], o["pos"]) <= guard_r):
			continue
		band["pos"] = spot[0]
		var owner := int(o["owner"])
		o["owner"] = -1
		var name := String(GameData.object_def(o["type"])["name"])
		gs._news(owner, "A %s overran your %s and tore down its banner. Send a hero to raise it again." % [name_of(band), name])
		band["raided"] = int(gs.data["day"])
		return true
	return false


# --- Battles, ambushes and offers --------------------------------------------

## The battle `hero` fights against `band`: a lair battle with no relic and no spoils.
static func battle(gs: GameState, hero: Dictionary, band: Dictionary, preview := false) -> Dictionary:
	var b := gs._battle_base("lair", hero, preview)
	b["band"] = true
	b["object_id"] = band["id"]
	b["target_pos"] = band["pos"]
	b["lair_type"] = "band"
	b["title"] = "%s against the %s" % [hero["name"], name_of(band)]
	b["defender"] = {"player": -1, "hero": null, "stacks": band["guards"].duplicate(true), "defense_bonus": 0, "name": family_name(band)}
	if not preview:
		gs._offer_retreat(b["attacker"], hero)
	return b


## The next band to strike one of `player_index`'s heroes, as a battle the caller fights
## and hands to GameState.finish_battle, or {} when none waits. Each strike is given once.
## The struck hero is the battle's attacker (it fights where it stands and keeps its march).
static func next_ambush(gs: GameState, player_index: int) -> Dictionary:
	for band in all(gs):
		var hid := int(band.get("strike", -1))
		if hid < 0:
			continue
		var h = gs.hero_by_id(hid)
		if h == null or not h["alive"]:
			band["strike"] = -1
			continue
		if int(h["owner"]) != player_index:
			continue
		band["strike"] = -1
		if Hex.distance(h["pos"], band["pos"]) != 1 or gs.town_at(h["pos"]) != null:
			continue
		var b := battle(gs, h, band, false)
		b["ambush"] = true
		b["title"] = "The %s falls upon %s" % [name_of(band), h["name"]]
		return b
	return {}


## Whether a band that `hero` walks into fights ("") or does not: "flee" when the hero's army
## is far stronger, "join" when it would also take service with the hero's faction and fits.
static func offer_kind(gs: GameState, hero: Dictionary, band: Dictionary) -> String:
	var ratio := float(cfg().get("flee_ratio", 0.0))
	if ratio <= 0.0 or force(hero) < ratio * worth(band["guards"]):
		return ""
	var faction := String(gs.player(int(hero["owner"]))["faction"])
	if cfg().get("join", {}).get(String(band.get("family", "")), []).has(faction) and _fits(hero["army"], band["guards"]):
		return "join"
	return "flee"


static func _fits(army: Array, extra: Array) -> bool:
	var units := {}
	for s in army:
		units[s["unit"]] = true
	for s in extra:
		units[s["unit"]] = true
	return units.size() <= int(GameData.world["max_stacks"])


## The question a band's offer puts to the player: an event of type "choice" with
## "band_id" (main.gd asks it, the computer answers it in AIPlayer).
static func offer_event(gs: GameState, hero: Dictionary, band: Dictionary) -> Dictionary:
	var kind := offer_kind(gs, hero, band)
	if kind == "":
		return {}
	var who := name_of(band)
	var e := {"type": "choice", "band_id": band["id"], "hero_id": hero["id"], "offer": kind, "title": title_of(band)}
	if kind == "join":
		e["text"] = "The %s will not stand against %s's army. Its warriors bow to the Dark Gods' servant and offer to march under %s's banner." % [who, hero["name"], hero["name"]]
		e["options"] = [{"id": "join", "label": "Take them into the army"}, {"id": "go", "label": "Send them away"}, {"id": "fight", "label": "Attack them"}]
	else:
		e["text"] = "The %s will not stand against %s's army and turns to flee. Let it go, or hunt it down: a battle, and the rest of the day's march." % [who, hero["name"]]
		e["options"] = [{"id": "go", "label": "Let them flee"}, {"id": "fight", "label": "Hunt them down"}]
	return e


## Carries out the answer to a band's offer: "join", "go" (it flees, or is sent away) or
## "fight". Returns {"events": Array, "battle": Dictionary or null} like GameState.move_hero.
static func answer(gs: GameState, hero: Dictionary, band_id: int, choice: String) -> Dictionary:
	var band = by_id(gs, band_id)
	var out := {"events": [], "battle": null}
	if band == null or not hero["alive"] or Hex.distance(hero["pos"], band["pos"]) != 1:
		return out
	var who := name_of(band)
	match choice:
		"join":
			if offer_kind(gs, hero, band) != "join":
				return out
			var names: Array = []
			for s in band["guards"]:
				gs.add_stack(hero["army"], String(s["unit"]), int(s["count"]))
				names.append("%d %s" % [int(s["count"]), GameData.unit(String(s["unit"]))["name"]])
			_remove(gs, band)
			out["events"].append(GameState._msg(title_of(band), "The %s joins %s's army: %s." % [who, hero["name"], GameState._and_list(names)]))
		"go":
			if _flee(gs, band, hero["pos"]):
				out["events"].append(GameState._msg(title_of(band), "The %s flees from %s's army." % [who, hero["name"]]))
			else:
				_remove(gs, band)
				out["events"].append(GameState._msg(title_of(band), "The %s has nowhere to run. It scatters into the wilds." % who))
		"fight":
			hero["move_left"] = 0
			out["battle"] = battle(gs, hero, band, false)
	return out


## Runs as far from `from` as its leash allows. False when it has nowhere to go.
static func _flee(gs: GameState, band: Dictionary, from: Vector2i) -> bool:
	var best := Vector2i(-1, -1)
	var best_d := 1
	var dist := reach(gs, band, roam_points(band) * 2)
	var cells := dist.keys()
	cells.sort()
	for c: Vector2i in cells:
		var d := Hex.distance(c, from)
		if d > best_d:
			best_d = d
			best = c
	if best_d < 2:
		return false
	band["pos"] = best
	band["strike"] = -1
	return true


static func _remove(gs: GameState, band: Dictionary) -> void:
	gs.data["bands"].erase(band)


## What a won battle against a band does: the band is gone, and a victor who marched into it
## (not one it fell upon) stands where it stood. Called by GameState.finish_battle.
static func beaten(gs: GameState, attacker: Dictionary, band: Dictionary, battle_d: Dictionary) -> Array:
	_remove(gs, band)
	if attacker["alive"] and not bool(battle_d.get("ambush", false)):
		attacker["pos"] = band["pos"]
	return [GameState._msg(title_of(band), "The %s is destroyed." % name_of(band))]
