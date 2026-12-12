class_name Epithets
extends RefCounted
## Epithets a hero earns by deeds (idea M2, decision 0035). Words only: nothing here changes a rule.
## The deeds are counted on the hero itself, in two optional keys read with .get(), so a save made
## before them simply has none:
##   hero["deeds"]      {deed id: times done}
##   hero["epithets"]   the deed ids whose epithet the hero holds, in the order earned
## data/epithets.json says how many times each deed must be done and what each faction calls it.
## GameState calls note_battle() after every battle and note_capture() when a hero walks into an
## undefended stronghold; the battlefield's herald, the battle report and the hero window read
## titled() and herald().

const PATH := "res://data/epithets.json"

static var _deeds: Array = []


static func deeds() -> Array:
	if _deeds.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_deeds = (parsed as Dictionary).get("deeds", [])
	return _deeds


static func _deed(id: String) -> Dictionary:
	for d: Dictionary in deeds():
		if String(d["id"]) == id:
			return d
	return {}


static func _faction(hero: Dictionary) -> String:
	GameData.ensure_loaded()
	return String(GameData.hero_classes.get(String(hero.get("class_id", "")), {}).get("faction", ""))


## The name a faction gives deed `id` ("" if none).
static func name_of(id: String, faction: String) -> String:
	var d := _deed(id)
	if d.is_empty():
		return ""
	var names: Dictionary = d.get("names", {})
	return String(names.get(faction, names.values()[0] if not names.is_empty() else ""))


## The hero's epithets in the order earned, as words.
static func of(hero: Dictionary) -> Array:
	var out: Array = []
	var fac := _faction(hero)
	for id in hero.get("epithets", []):
		var n := name_of(String(id), fac)
		if n != "":
			out.append(n)
	return out


## The hero's name with the newest epithet: "Canoness Aurelia, Bane of the Beast".
static func titled(hero: Dictionary) -> String:
	var list := of(hero)
	if list.is_empty():
		return String(hero.get("name", ""))
	return "%s, %s" % [String(hero.get("name", "")), String(list[-1])]


## Every epithet the hero holds, the newest first, as the herald reads them: "Bane of the Beast,
## Breaker of Gates" ("" for none).
static func herald(hero: Dictionary) -> String:
	var list := of(hero)
	list.reverse()
	return ", ".join(list)


## Counts one deed done `n` times. Returns the epithet's words when this made the hero earn it,
## else "".
static func note(hero: Dictionary, id: String, n := 1) -> String:
	var d := _deed(id)
	if d.is_empty() or n <= 0:
		return ""
	if not hero.has("deeds"):
		hero["deeds"] = {}
	var done: Dictionary = hero["deeds"]
	done[id] = int(done.get(id, 0)) + n
	if not hero.has("epithets"):
		hero["epithets"] = []
	var held: Array = hero["epithets"]
	if held.has(id) or int(done[id]) < int(d.get("need", 1)):
		return ""
	held.append(id)
	return name_of(id, _faction(hero))


## The deeds of a battle as GameState.finish_battle applies it, for the heroes on both sides who
## won it: a monster lord slain, a stronghold taken, a win against twice the army's worth, the foe's
## hero fallen, a lair purged, one more victory. Returns [{"hero_id", "name", "epithet"}] for every
## epithet earned, for the battle report.
static func note_battle(gs: GameState, battle: Dictionary, result: Dictionary) -> Array:
	var earned: Array = []
	var winner := String(result.get("winner", ""))
	if winner != "attacker" and winner != "defender":
		return earned
	var foe := "defender" if winner == "attacker" else "attacker"
	var hero_id := int(battle.get(winner + "_hero_id", -1))
	if hero_id < 0 or battle[winner]["hero"] == null:
		return earned
	var hero = gs.hero_by_id(hero_id)
	if hero == null:
		return earned
	var context := String(battle.get("context", "field"))
	var got: Array = []
	got.append(note(hero, "victories"))
	if winner == "attacker" and context == "siege":
		got.append(note(hero, "strongholds"))
	if winner == "attacker" and context == "lair":
		if String(GameData.object_def(String(battle.get("lair_type", ""))).get("kind", "")) == "lair":
			got.append(note(hero, "lairs"))
		if battle["defender"]["stacks"].any(func(st): return GameData.is_boss(String(st["unit"]))):
			got.append(note(hero, "boss"))
	if battle[foe]["hero"] != null and not bool(result[foe].get("hero_alive", true)):
		got.append(note(hero, "heroes"))
	if army_worth(battle[foe]) >= 2.0 * maxf(1.0, army_worth(battle[winner])):
		got.append(note(hero, "outnumbered"))
	for e in got:
		if String(e) != "":
			earned.append({"hero_id": hero_id, "name": String(hero["name"]), "epithet": String(e)})
	return earned


## A hero walked into an undefended stronghold: one more taken. Returns a message event when that
## earned an epithet, else nothing.
static func note_capture(hero: Dictionary) -> Array:
	var e := note(hero, "strongholds")
	if e == "":
		return []
	return [{"type": "message", "title": "A name is earned", "text": line(String(hero["name"]), e)}]


## "The heralds now name Canoness Aurelia Bane of the Beast."
static func line(hero_name: String, epithet: String) -> String:
	return "The heralds now name %s %s." % [hero_name, epithet]


## What one side of a battle is worth in Requisition: its stacks and its hero's level, so a lone
## hero of renown counts for something against a horde.
static func army_worth(side: Dictionary) -> float:
	var v := 0.0
	for st in side.get("stacks", []):
		v += Balance.unit_value(String(st["unit"])) * int(st["count"])
	if side.get("hero") is Dictionary:
		v += 150.0 * int(side["hero"].get("level", 1))
	return v
