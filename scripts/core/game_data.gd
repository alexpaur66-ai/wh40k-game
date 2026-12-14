class_name GameData
## Static, read-only game content loaded from res://data/*.json.
## Call GameData.ensure_loaded() before use (cheap after the first call).

static var factions: Dictionary = {}
static var units: Dictionary = {}
static var hero_classes: Dictionary = {}
static var xp_table: Array = []
static var xp_growth: float = 1.2
static var skills: Dictionary = {}
static var skill_ranks: Array = []
## Chance in percent that a level-up's new skill comes from outside the class's
## favoured ones (data/skills.json "offer_other_pct", decision 0034).
static var skill_offer_other_pct := 0
static var world: Dictionary = {}
static var subfactions: Dictionary = {}
static var chaos_boons: Dictionary = {}
static var titles: Dictionary = {}
static var title_min_rank := 2
static var powers: Dictionary = {}
static var disciplines: Dictionary = {}
## {"costs": [...], "pool": {...}}
static var power_rules: Dictionary = {}
static var artifacts: Dictionary = {}
## {"slots": [...], "sell_pct": int, "market": {...}, "pools": {...}}
static var artifact_rules: Dictionary = {}
## Neutral monster families and how lair guards grow (data/neutrals.json).
static var neutrals: Dictionary = {}
static var _class_discipline: Dictionary = {}
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	factions = _read("res://data/factions.json")
	units = _read("res://data/units.json")
	var heroes := _read("res://data/heroes.json")
	hero_classes = heroes["classes"]
	chaos_boons = heroes["chaos_boons"]
	xp_table = heroes["xp_table"]
	xp_growth = float(heroes["xp_growth_after_table"])
	var sk := _read("res://data/skills.json")
	skills = sk["skills"]
	skill_ranks = sk["ranks"]
	skill_offer_other_pct = int(sk.get("offer_other_pct", 0))
	world = _read("res://data/world.json")
	Campaign.register(units, world["objects"])
	subfactions = _read("res://data/subfactions.json")
	subfactions.erase("_comment")
	var ti := _read("res://data/titles.json")
	titles = ti["titles"]
	title_min_rank = int(ti["min_rank"])
	var pw := _read("res://data/powers.json")
	powers = pw["powers"]
	disciplines = pw["disciplines"]
	power_rules = {"costs": pw["costs"], "pool": pw["pool"], "schools": pw.get("schools", {})}
	_class_discipline = {}
	for d in disciplines:
		for c in disciplines[d]["classes"]:
			_class_discipline[c] = d
	var ar := _read("res://data/artifacts.json")
	artifacts = ar["artifacts"]
	artifact_rules = ar["rules"]
	neutrals = _read("res://data/neutrals.json")
	_loaded = true


static func load_map(map_id: String) -> Dictionary:
	return _read("res://data/maps/%s.json" % map_id)


## The maps offered for a skirmish game, smallest first (decision 0029). Ember Reach is
## made by tools/make_map.py, the others by tools/make_skirmish_maps.py.
const SKIRMISH_MAPS := ["ash_crossing", "ember_reach", "sundered_bastions", "four_spires"]
const DEFAULT_MAP := "ember_reach"


## How many players a map seats (data/maps "seats"; 2 when it does not say).
static func map_seats(map: Dictionary) -> int:
	return int(map.get("seats", 2))


static func faction_ids() -> Array:
	ensure_loaded()
	return factions.keys()


## Sub-faction ids of a faction, in data order.
static func subfaction_ids(faction_id: String) -> Array:
	ensure_loaded()
	return subfactions[faction_id].keys()


static func subfaction(faction_id: String, subfaction_id: String) -> Dictionary:
	return subfactions.get(faction_id, {}).get(subfaction_id, {})


## The discipline (data/powers.json) a hero class draws its powers from, or "" for none.
static func class_discipline(class_id: String) -> String:
	return _class_discipline.get(class_id, "")


static func power(power_id: String) -> Dictionary:
	return powers[power_id]


static func artifact(artifact_id: String) -> Dictionary:
	return artifacts[artifact_id]


## The skills a class is offered as often as any (decision 0034): its own six from
## data/heroes.json and its faction's special skill. Empty for a class that learns
## nothing (the Chaos Spawn).
static func favoured_skills(class_id: String) -> Array:
	ensure_loaded()
	var cls: Dictionary = hero_classes[class_id]
	var out: Array = cls["skills"].duplicate()
	if out.is_empty():
		return out
	for sid in skills:
		if String(skills[sid].get("faction", "")) == String(cls.get("faction", "")) and not out.has(sid):
			out.append(sid)
	return out


## The shared skills a class may be offered now and then, outside its favoured ones.
static func other_skills(class_id: String) -> Array:
	var fav := favoured_skills(class_id)
	var out: Array = []
	if fav.is_empty():
		return out
	for sid in skills:
		if bool(skills[sid].get("shared", false)) and not fav.has(sid):
			out.append(sid)
	return out


## The faction's own special skill (a skill with "faction"), or "".
static func faction_skill(faction_id: String) -> String:
	ensure_loaded()
	for sid in skills:
		if String(skills[sid].get("faction", "")) == faction_id:
			return sid
	return ""


## A building's name as this faction calls it ("faction_names" in data/world.json).
static func building_name(building_id: String, faction_id := "") -> String:
	var b := building(building_id)
	return b.get("faction_names", {}).get(faction_id, b["name"])


## What a faction calls Requisition (Orks pay in Teef).
static func currency(faction_id: String) -> String:
	return factions.get(faction_id, {}).get("currency", "Requisition")


static func unit(unit_id: String) -> Dictionary:
	return units[unit_id]


## A neutral family ("plague", "cult", ...) from data/neutrals.json, or {} for none.
static func family(family_id: String) -> Dictionary:
	return neutrals.get("families", {}).get(family_id, {})


## True for a neutral boss: a single great monster that leads its family's strongest lair.
static func is_boss(unit_id: String) -> bool:
	return bool(units.get(unit_id, {}).get("boss", false))


static func terrain(symbol: String) -> Dictionary:
	return world["terrain"][symbol]


static func object_def(type: String) -> Dictionary:
	return world["objects"][type]


static func building(building_id: String) -> Dictionary:
	return world["buildings"][building_id]


## True if a stronghold of this faction may raise the building: a building with
## "faction" (one with a rule of its own, decision 0034) stands only in that faction's.
static func building_allowed(building_id: String, faction_id: String) -> bool:
	var only := String(building(building_id).get("faction", ""))
	return only == "" or only == faction_id


## Units a building lets this faction recruit. The Muster Hall grows both tier 1
## units; at tiers 2-4 the player picks one of two dwellings ("alt" = the second).
static func dwelling_units(faction_id: String, building_id: String) -> Array:
	var b := building(building_id)
	var tier: int = b.get("tier", 0)
	if tier == 0:
		return []
	var f: Dictionary = factions[faction_id]
	if tier == 1:
		return [f["units"][0], f["alt_units"][0]]
	if b.get("alt", false):
		return [f["alt_units"][tier - 1]]
	return [f["units"][tier - 1]]


## Requirement list of a building ("requires" may be one id or a list of which any one will do).
static func building_requires(building_id: String) -> Array:
	var r = building(building_id).get("requires", [])
	return r if r is Array else [r]


static func faction_color(faction_id: String) -> Color:
	return Color(factions[faction_id]["color"])


static func _read(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("GameData: could not read %s" % path)
		return {}
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is not a JSON object" % path)
		return {}
	return parsed
