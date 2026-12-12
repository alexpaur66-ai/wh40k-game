class_name WarRecord
extends RefCounted
## The war record (decision 0032): what each side did over a game, shown when the game
## ends. GameState calls the note_ functions as things happen; the record lives in
## gs.data["record"], so it is saved with the game:
##   {"sides": [one Dictionary of COUNTS per player], "strength": [[day, worth of side 0,
##    worth of side 1, ...], ...]}
## A side's worth is what its troops (with its heroes and in its strongholds) would cost to
## raise, in Requisition (Balance.value), sampled at the start of every day.

## What is counted for each side, and how the war record names it.
const COUNTS := {
	"battles_won": "Battles won",
	"battles_lost": "Battles lost",
	"foes_slain": "Foes slain",
	"troops_lost": "Troops lost",
	"lairs_purged": "Lairs purged",
	"bosses_slain": "Monster lords slain",
	"relics_found": "Relics found",
	"strongholds_taken": "Strongholds taken",
	"heroes_fallen": "Heroes fallen",
	"recruited": "Troops raised",
}


static func ensure(data: Dictionary) -> Dictionary:
	if not data.has("record") or typeof(data["record"]) != TYPE_DICTIONARY:
		data["record"] = {"sides": [], "strength": []}
	var r: Dictionary = data["record"]
	while r["sides"].size() < data.get("players", []).size():
		var side := {}
		for k in COUNTS:
			side[k] = 0
		r["sides"].append(side)
	return r


static func side(gs: GameState, player_index: int) -> Dictionary:
	var r := ensure(gs.data)
	if player_index < 0 or player_index >= r["sides"].size():
		return {}
	return r["sides"][player_index]


static func add(gs: GameState, player_index: int, key: String, n := 1) -> void:
	if player_index < 0 or n == 0:
		return
	var s := side(gs, player_index)
	if s.is_empty():
		return
	s[key] = int(s.get(key, 0)) + n


## A battle as GameState.finish_battle applies it: who won, what each side lost, a lair
## purged or a boss slain, a stronghold taken, heroes fallen.
static func note_battle(gs: GameState, battle: Dictionary, result: Dictionary) -> void:
	var losses := {}
	for s in ["attacker", "defender"]:
		var n := 0
		var before: Array = battle[s]["stacks"]
		var after: Array = result[s]["stacks"]
		for i in mini(before.size(), after.size()):
			n += maxi(0, int(before[i]["count"]) - int(after[i]["count"]))
		losses[s] = n
	var att_won: bool = result["winner"] == "attacker"
	for s in ["attacker", "defender"]:
		var pi := int(battle[s]["player"])
		if pi < 0:
			continue
		var won: bool = (s == "attacker") == att_won
		var foe := "defender" if s == "attacker" else "attacker"
		add(gs, pi, "battles_won" if won else "battles_lost")
		add(gs, pi, "foes_slain", int(losses[foe]))
		add(gs, pi, "troops_lost", int(losses[s]))
		if battle[s]["hero"] != null and not bool(result[s]["hero_alive"]):
			add(gs, pi, "heroes_fallen")
	var ap := int(battle["attacker"]["player"])
	if att_won and battle["context"] == "siege":
		add(gs, ap, "strongholds_taken")
	if att_won and battle["context"] == "lair":
		if String(GameData.object_def(String(battle.get("lair_type", ""))).get("kind", "")) == "lair":
			add(gs, ap, "lairs_purged")
		if battle["defender"]["stacks"].any(func(st): return GameData.is_boss(String(st["unit"]))):
			add(gs, ap, "bosses_slain")


## Every side's worth today, once a day (a second call on the same day replaces it).
static func sample(gs: GameState) -> void:
	var r := ensure(gs.data)
	var day := int(gs.data["day"])
	var row: Array = [day]
	for i in gs.data["players"].size():
		row.append(worth(gs, i))
	if not r["strength"].is_empty() and int(r["strength"][-1][0]) == day:
		r["strength"][-1] = row
	else:
		r["strength"].append(row)


## What a side's troops would cost to raise, in Requisition: its heroes' armies and its
## strongholds' garrisons.
static func worth(gs: GameState, player_index: int) -> int:
	var v := 0.0
	for h in gs.heroes_of(player_index):
		for st in h["army"]:
			v += Balance.unit_value(String(st["unit"])) * int(st["count"])
	for t in gs.towns_of(player_index):
		for st in t["garrison"]:
			v += Balance.unit_value(String(st["unit"])) * int(st["count"])
	return int(round(v))


## Everything the war record screen shows of a side: its counts, and its heroes (living
## and fallen) with level, title and epithets (decision 0035), the strongest first.
static func report(gs: GameState, player_index: int) -> Dictionary:
	var counts := side(gs, player_index).duplicate()
	var heroes: Array = []
	for h in gs.data["heroes"]:
		if int(h["owner"]) != player_index:
			continue
		heroes.append({"name": String(h["name"]), "class_id": String(h["class_id"]), "level": int(h["level"]),
			"title": String(HeroStats.title(h).get("name", "")), "alive": bool(h["alive"]), "id": int(h["id"]),
			"epithets": Epithets.herald(h)})
	heroes.sort_custom(func(a, b): return int(a["level"]) > int(b["level"]))
	return {"counts": counts, "heroes": heroes, "worth": worth(gs, player_index),
		"strongholds": gs.towns_of(player_index).size()}


## The strength history as one Array of worths per side, and the days they belong to.
static func series(gs: GameState) -> Dictionary:
	var r := ensure(gs.data)
	var days: Array = []
	var sides: Array = []
	for i in gs.data["players"].size():
		sides.append([])
	for row in r["strength"]:
		days.append(int(row[0]))
		for i in sides.size():
			sides[i].append(int(row[i + 1]) if i + 1 < row.size() else 0)
	return {"days": days, "sides": sides}
