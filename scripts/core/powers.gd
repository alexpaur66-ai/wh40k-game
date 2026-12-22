class_name Powers
## Hero powers, the game's spells (data/powers.json).
##
## Two halves. The first works on hero Dictionaries: which discipline a hero has, how
## many points, which powers it knows. The second works on battle combatants (the
## Dictionaries AutoResolver._build_side makes) and is shared by the quick battle and a
## played battle: can_cast, targets, hits, apply, round_end and auto_pick. Everything is
## static and headless.
##
## A battle power's "effect" says whom it reaches ("target") and what it does. Most
## effects last until the battle ends; one with "rounds" ends after that many rounds.
## Attack, defence and speed are changed on the combatant itself; the other keys are
## numbers on the combatant (see MOD_KEYS) read where they matter: the damage roll
## (AutoResolver._roll_damage), the blow struck back, the turn order and the end of each
## round (round_end). Every change a power makes is remembered per power ("mods"), so a
## cleansing or stripping power can take it away again. A power never stacks on a unit
## that already has it.
##
## Where a unit stands only matters on the battlefield: there a combatant has a "cell",
## and powers that strike an area, a line or the ground near the hero find their victims
## by hex. In a quick battle nobody stands anywhere, so hits() picks a fair number of
## victims instead (see _quick_hits).

## Rounds a lasting effect is assumed to matter for when an automatic caster weighs it.
const HORIZON := 2.5
## An automatic caster skips a power that is worth less health than this per point spent.
const MIN_VALUE_PER_POINT := 4.0
## How much an automatic caster trusts the lasting part of a power, and its own blow:
## a blow lands now and its kills weaken every later round, which the damage model
## undercounts (measured with tools/dev/power_probe.gd, "knob=blow_weight=1.0").
static var lasting_weight := 1.0
static var blow_weight := 1.25
const MAX_WARD := 75
const MAX_RESIST := 75
const MAX_DENY := 90
## Rounds a burn lasts when the power does not say.
const BURN_ROUNDS := 2

## Effect keys that become plain numbers on a combatant, with the combatant's key.
## A blessing or curse adds them; taking the power away subtracts what it added.
const MOD_KEYS := {
	"attack": "attack", "defense": "defense", "speed": "speed",
	"damage_pct": "dmg_pct", "ward_pct": "ward_pct", "vulnerable_pct": "vulnerable_pct", "resist_pct": "resist_pct",
	"regen_pct": "regen_pct", "counters": "counters", "first_strike": "first_strike",
	"shot_ward_pct": "shot_ward_pct", "melee_ward_pct": "melee_ward_pct", "deny_pct": "deny_pct",
	"charge_pct": "charge_pct", "long_range": "sure_shot", "doctrine_pct": "doctrine_pct", "mob_pct": "mob_pct",
	"immune_stun": "immune_stun", "burn_shots": "burn_shots", "guard": "guarded", "armour_pierce": "armour_pierce",
	"power_vuln_pct": "power_vuln_pct", "hero_bane_pct": "hero_bane_pct", "silenced": "silenced",
	"bleed_pct": "bleed_pct", "no_heal": "no_heal",
	# Stage 2 (decision 0047).
	"fallen_pct": "fallen_pct", "low_ward_pct": "low_ward_pct", "cowed_pct": "cowed_pct",
	"no_counter": "no_counter", "last_blow": "last_blow", "carnage": "carnage",
	"power_pct": "power_pct", "fall_heal_pct": "fall_heal_pct",
	# Psychic schools (decision 0057).
	"flight": "flight", "steadfast": "steadfast",
}
## Kinds of target that are aimed at one enemy (who may stand in an area, a line or the
## start of a chain).
const AIM_ENEMY := ["enemy", "area", "line", "chain"]


# --- Heroes ------------------------------------------------------------------

static func discipline_id(hero: Dictionary) -> String:
	GameData.ensure_loaded()
	return GameData.class_discipline(hero["class_id"])


static func discipline(hero: Dictionary) -> Dictionary:
	return GameData.disciplines.get(discipline_id(hero), {})


## Rank (0-4) in the skill that drives the hero's discipline.
static func rank(hero: Dictionary) -> int:
	var d := discipline(hero)
	if d.is_empty():
		return 0
	return int(hero["skills"].get(d["skill"], 0))


## Highest power level the hero can use: the rank, but level 1 needs no rank.
static func max_level(hero: Dictionary) -> int:
	return 0 if discipline_id(hero) == "" else maxi(1, rank(hero))


static func max_points(hero: Dictionary) -> int:
	if discipline_id(hero) == "":
		return 0
	var pool: Dictionary = GameData.power_rules["pool"]
	var r := rank(hero)
	var base: int = int(pool["base"]) if r <= 0 else int(pool["by_rank"][mini(r, pool["by_rank"].size()) - 1])
	return maxi(0, base + int(pool["per_level"]) * int(hero["level"]) + int(HeroStats.compute(hero)["power_points"]))


## Points the hero has now. A hero without the "pp" key (tests, staged battles) is full.
static func points(hero: Dictionary) -> int:
	var top := max_points(hero)
	return clampi(int(hero.get("pp", top)), 0, top)


## Points returned at the start of a day in the field.
static func daily_regen(hero: Dictionary) -> int:
	var pool: Dictionary = GameData.power_rules["pool"]
	return maxi(int(pool["regen_min"]), int(ceil(max_points(hero) * float(pool["regen_pct"]) / 100.0)))


static func points_name(hero: Dictionary) -> String:
	return discipline(hero).get("points", "Points")


static func cost(power_id: String) -> int:
	var costs: Array = GameData.power_rules["costs"]
	return int(costs[clampi(int(GameData.powers[power_id]["level"]), 1, costs.size()) - 1])


## True when the power can be used there: "battle" or "map". A power whose "use" is
## "both" works in either, with "effect" in battle and "map_effect" on the map.
static func works_in(power_id: String, use: String) -> bool:
	var u := String(GameData.powers[power_id]["use"])
	return u == use or u == "both"


## What the power does on the map.
static func map_fx(power_id: String) -> Dictionary:
	var p: Dictionary = GameData.powers[power_id]
	return p.get("map_effect", p["effect"])


# --- Psychic schools (decision 0057) -----------------------------------------

## The five schools a Librarian or Sorcerer may learn one of: disciplines marked "school".
static func school_ids() -> Array:
	GameData.ensure_loaded()
	return GameData.disciplines.keys().filter(func(d): return GameData.disciplines[d].get("school", false))


## True for a hero whose class learns a psychic school.
static func takes_school(hero: Dictionary) -> bool:
	GameData.ensure_loaded()
	return GameData.power_rules.get("schools", {}).get("classes", []).has(String(hero.get("class_id", "")))


## The school the hero has picked ("" if none yet).
static func school_of(hero: Dictionary) -> String:
	return String(hero.get("school", ""))


## True when the hero should pick its school now: a class that takes one, none picked
## yet, and it studies where level 3 and 4 powers are taught (a Great Shrine).
static func school_due(hero: Dictionary, hall_level: int) -> bool:
	var rules: Dictionary = GameData.power_rules.get("schools", {})
	return takes_school(hero) and school_of(hero) == "" and hall_level >= int(rules.get("at_hall", 4))


## The school the computer (and staged battles, balance runs and tests) picks for the hero.
static func default_school(hero: Dictionary) -> String:
	var pick: Dictionary = GameData.power_rules.get("schools", {}).get("pick", {})
	var sid := String(pick.get(String(hero.get("class_id", "")), ""))
	if sid == "" or not GameData.disciplines.has(sid):
		var ids := school_ids()
		sid = String(ids[0]) if not ids.is_empty() else ""
	return sid


## The discipline whose points and backfire a power uses when `caster` works it: a
## school's powers are paid from the caster's own pool.
static func home_discipline(p: Dictionary, caster: Dictionary) -> String:
	var d := String(p["discipline"])
	if GameData.disciplines.get(d, {}).get("school", false):
		var own := String(caster.get("discipline", ""))
		if own == "" and caster.has("class_id"):
			own = GameData.class_discipline(String(caster["class_id"]))
		if GameData.disciplines.has(own):
			return own
	return d


## Sets the hero's school for good. Returns "" or why not; the caller then syncs.
static func set_school(hero: Dictionary, school_id: String) -> String:
	if not takes_school(hero):
		return "Only a Librarian or a Sorcerer learns a psychic school."
	if school_of(hero) != "":
		return "The hero has already chosen the school of %s." % GameData.disciplines[school_of(hero)]["name"]
	if not school_ids().has(school_id):
		return "There is no such school."
	hero["school"] = school_id
	return ""


## Every power this hero could ever hold: its discipline's and its school's, without
## other sub-factions' signature powers. Sorted by level, then data order.
static func discipline_powers(hero: Dictionary) -> Array:
	var d := discipline_id(hero)
	var out: Array = []
	if d == "":
		return out
	var school := school_of(hero)
	for level in range(1, 5):
		for id in GameData.powers:
			var p: Dictionary = GameData.powers[id]
			if (p["discipline"] != d and (school == "" or p["discipline"] != school)) or int(p["level"]) != level:
				continue
			if p.has("subfaction") and p["subfaction"] != hero.get("subfaction", ""):
				continue
			out.append(id)
	return out


## Teaches the hero whatever it is due and returns the ids newly learned. `hall_level`
## is the highest power level taught where the hero stands (0 in the field); the hero
## remembers the best hall it has studied in, so powers above its rank come later, when
## the rank does, without another visit. Powers the hero can no longer hold (a power
## that moved to another discipline, one that left the game) are dropped first.
static func sync(hero: Dictionary, hall_level := 0) -> Array:
	if not hero.has("powers"):
		hero["powers"] = []
	if not hero.has("powers_off"):
		hero["powers_off"] = []
	var d := discipline(hero)
	if d.is_empty():
		return []
	var mine := discipline_powers(hero)
	hero["powers"] = hero["powers"].filter(func(id): return mine.has(id))
	hero["powers_off"] = hero["powers_off"].filter(func(id): return mine.has(id))
	hero["studied"] = maxi(int(hero.get("studied", 0)), hall_level)
	var top := max_level(hero)
	var learned: Array = []
	for id in mine:
		if hero["powers"].has(id):
			continue
		var p: Dictionary = GameData.powers[id]
		var level := int(p["level"])
		if id == d["starter"] or (level <= top and (p.has("subfaction") or level <= int(hero["studied"]))):
			hero["powers"].append(id)
			learned.append(id)
	return learned


## Gives the hero every power its rank allows, as if it had studied everywhere, and a
## full pool. For staged battles, balance runs and tests.
static func learn_all(hero: Dictionary) -> void:
	if school_due(hero, 4):
		set_school(hero, default_school(hero))
	sync(hero, 4)
	hero["pp"] = max_points(hero)


static func knows(hero: Dictionary, power_id: String) -> bool:
	return hero.get("powers", []).has(power_id)


static func is_on(hero: Dictionary, power_id: String) -> bool:
	return not hero.get("powers_off", []).has(power_id)


## Known powers of one use ("battle" or "map") the hero's rank allows, in level order.
static func usable(hero: Dictionary, use: String) -> Array:
	var top := max_level(hero)
	var out: Array = []
	for id in hero.get("powers", []):
		if not GameData.powers.has(id):
			continue
		if works_in(id, use) and int(GameData.powers[id]["level"]) <= top:
			out.append(id)
	out.sort_custom(func(a, b): return int(GameData.powers[a]["level"]) < int(GameData.powers[b]["level"]))
	return out


## Every known power the rank allows, battle and map, each once, in level order.
static func usable_all(hero: Dictionary) -> Array:
	var out := usable(hero, "battle")
	for id in usable(hero, "map"):
		if not out.has(id):
			out.append(id)
	out.sort_custom(func(a, b): return int(GameData.powers[a]["level"]) < int(GameData.powers[b]["level"]))
	return out


## Battle powers the hero brings to a fight: known, allowed by rank and not held back.
static func battle_powers(hero: Dictionary) -> Array:
	return usable(hero, "battle").filter(func(id): return is_on(hero, id))


static func map_powers(hero: Dictionary) -> Array:
	return usable(hero, "map")


## One line for tooltips and cards: "Level 2 · 5 Faith".
static func cost_text(hero: Dictionary, power_id: String) -> String:
	return "Level %d · %d %s" % [int(GameData.powers[power_id]["level"]), cost(power_id), points_name(hero)]


# --- Battle: combatants ------------------------------------------------------

## Fills in the power fields of a hero combatant. Called by AutoResolver._build_side.
static func arm(combatant: Dictionary, hero: Dictionary) -> void:
	combatant["discipline"] = discipline_id(hero)
	combatant["pp_max"] = max_points(hero)
	combatant["pp"] = points(hero)
	combatant["powers"] = battle_powers(hero)
	combatant["power_pct"] = int(HeroStats.compute(hero)["power_pct"])
	combatant["cast"] = {}


## "enemy" (one), "enemies" (all), "ally" (one), "allies" (all), "self", "area" (an
## enemy and those around it), "line" (from the hero through an enemy) or "near" (around
## the hero).
static func target_kind(power_id: String) -> String:
	return GameData.powers[power_id]["effect"].get("target", "allies")


## True for powers aimed at one enemy: the player clicks it, the computer picks it.
static func aims_at_enemy(power_id: String) -> bool:
	return AIM_ENEMY.has(target_kind(power_id))


## True for a power that only works the battlefield itself (decision 0082): it moves a
## stack through the warp ("gate") or lays something on the ground ("ground") and gives
## the unit it is aimed at nothing else. A quick battle has no ground, so there it finds
## nothing to work on and is never cast.
static func field_only(power_id: String) -> bool:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	return String(fx["type"]) == "buff" and (fx.has("gate") or fx.has("ground"))


## True for powers that harm whoever they reach (blasts and curses).
static func hostile(power_id: String) -> bool:
	return String(GameData.powers[power_id]["effect"]["type"]) in ["blast", "curse"]


## "" if the caster can use the power now, otherwise the reason.
static func can_cast(caster: Dictionary, power_id: String) -> String:
	if caster["total_hp"] <= 0:
		return "The hero has fallen."
	if not caster.get("powers", []).has(power_id):
		return "The hero cannot use this power here."
	if int(caster.get("silenced", 0)) > 0:
		if caster.get("effects", []).has("possession"):
			return "The daemon within will not let the hero work powers."
		return "The hero is silenced and cannot work powers now."
	var p: Dictionary = GameData.powers[power_id]
	if p.get("once", false) and caster["cast"].has(power_id):
		return "Already used in this battle."
	if int(caster["pp"]) < cost(power_id):
		return "Not enough %s." % GameData.disciplines[home_discipline(p, caster)]["points"]
	return ""


## Does the power's "only" let it touch this unit? "melee" and "ranged" by weapon,
## "vehicle" for vehicles and walkers, "troops" for anyone but a hero.
static func _fits(fx: Dictionary, c: Dictionary) -> bool:
	var only := String(fx.get("only", "ranged" if fx.get("ranged_only", false) else ""))
	match only:
		"ranged":
			return bool(c["ranged"])
		"melee":
			return not bool(c["ranged"]) and not c["is_hero"]
		"vehicle":
			return is_vehicle(c)
		"troops":
			return not c["is_hero"]
		"hero":
			return c["is_hero"]
		"cheap":
			return not c["is_hero"] and int(GameData.units.get(String(c.get("unit", "")), {}).get("tier", 9)) <= 2
	return true


static func is_vehicle(c: Dictionary) -> bool:
	return not c["is_hero"] and bool(GameData.units.get(String(c.get("unit", "")), {}).get("vehicle", false))


## A vehicle or a monster (the tabletop's keywords; "vehicle" and "monster" in
## data/units.json): what the Paragon Warsuits were built to bring down (decision 0070).
static func is_big(c: Dictionary) -> bool:
	if c.is_empty() or c.get("is_hero", false):
		return false
	var d: Dictionary = GameData.units.get(String(c.get("unit", "")), {})
	return bool(d.get("vehicle", false)) or bool(d.get("monster", false))


## Combatants the power can be aimed at (kinds "enemy", "ally", "area" and "line"), or
## everyone it would affect (the other kinds). Empty means casting it now would do
## nothing.
static func targets(power_id: String, caster: Dictionary, own: Array, foes: Array) -> Array:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var type: String = fx["type"]
	var kind := target_kind(power_id)
	var out: Array = []
	if field_only(power_id):
		if not caster.has("cell"):
			return out   # a quick battle: no ground to work
		for c in own:
			if c["total_hp"] > 0 and _fits(fx, c):
				out.append(c)
		return out
	match kind:
		"enemy", "enemies", "area", "line", "chain":
			for c in foes:
				if c["total_hp"] <= 0 or not _fits(fx, c):
					continue
				if type == "curse" and kind in ["enemy", "enemies"] and c["effects"].has(power_id):
					continue
				if kind == "line" and caster.has("cell") and c.has("cell") and Hex.distance(caster["cell"], c["cell"]) > int(fx.get("length", 6)):
					continue  # a line reaches no further than its length
				out.append(c)
		"self":
			if not caster["effects"].has(power_id) and _would_help(fx, caster):
				out.append(caster)
		"near":
			var pool: Array = foes if hostile(power_id) else own
			for c in pool:
				if not _near(caster, c, int(fx.get("radius", 2))):
					continue
				if _wants(power_id, fx, c):
					out.append(c)
		_:
			for c in own:
				if _wants(power_id, fx, c):
					out.append(c)
	return out


## Would a friendly power do anything for `c`? A heal needs a wound (or, with "raise"
## or "revive_pct", a destroyed stack); a blessing needs a living unit without it.
static func _wants(power_id: String, fx: Dictionary, c: Dictionary) -> bool:
	var type: String = fx["type"]
	if type == "heal":
		if int(c.get("no_heal", 0)) > 0:
			return false
		if c["total_hp"] > 0:
			if fx.has("revive_pct"):
				return fx.get("cleanse", false) and _carries_curse(c)  # it raises the fallen and heals no one
			return c["total_hp"] < c["start_hp"] or (fx.get("cleanse", false) and _carries_curse(c))
		return (fx.get("raise", false) or fx.has("revive_pct")) and not c["is_hero"] and _fits(fx, c)
	if type == "blast" or type == "curse":
		return c["total_hp"] > 0 and _fits(fx, c)
	if c["total_hp"] <= 0 or c["effects"].has(power_id) or not _fits(fx, c):
		return false
	return _would_help(fx, c)


## A blessing that only lifts curses does nothing for a unit that carries none.
static func _would_help(fx: Dictionary, c: Dictionary) -> bool:
	for k in fx:
		if k in ["type", "target", "auto", "only", "cleanse", "rounds", "radius", "length"]:
			continue
		return true
	return not fx.get("cleanse", false) or _carries_curse(c)


static func _carries_curse(c: Dictionary) -> bool:
	for id in c.get("effects", []):
		if GameData.powers.has(id) and hostile(id):
			return true
	return c.get("burns", {}).size() > 0 or int(c.get("stunned", 0)) > 0


static func _near(caster: Dictionary, c: Dictionary, radius: int) -> bool:
	if c["total_hp"] <= 0 and not c["is_hero"]:
		return false
	if not caster.has("cell") or not c.has("cell"):
		return true  # a quick battle: everyone is near
	return Hex.distance(caster["cell"], c["cell"]) <= radius


## Who the power reaches when aimed at `aim` (or, for kinds that are not aimed, cast as
## it is). On the battlefield an area takes everyone within "radius" of the aimed
## enemy, friend and foe alike with "friendly_fire"; a line runs from the caster through
## the enemy for "length" hexes. In a quick battle see _quick_hits.
static func hits(power_id: String, caster: Dictionary, own: Array, foes: Array, aim, rng: RandomNumberGenerator = null) -> Array:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var kind := target_kind(power_id)
	var pool := targets(power_id, caster, own, foes)
	match kind:
		"enemy", "ally":
			if aim == null or not pool.has(aim):
				return []
			return [aim]
		"chain":
			if aim == null or not pool.has(aim):
				return []
			return _chain(aim, pool, int(fx.get("jumps", 2)), rng)
		"near":
			if hostile(power_id) and not caster.has("cell") and not pool.is_empty():
				# A quick battle: the hero is near "radius" + 1 enemies, not all of them.
				return _quick_hits(power_id, pool[0], pool, rng).slice(0, int(fx.get("radius", 2)) + 1)
			return pool
		"area", "line":
			if aim == null or not pool.has(aim):
				return []
			if not caster.has("cell") or not aim.has("cell"):
				return _quick_hits(power_id, aim, pool, rng)
			var cells := area_cells(power_id, caster, aim["cell"])
			var out: Array = []
			var everyone: Array = foes + own if fx.get("friendly_fire", false) else foes
			for c in everyone:
				if c["total_hp"] > 0 and cells.has(c["cell"]) and (pool.has(c) or own.has(c)):
					out.append(c)
			return out
	return pool


## A chain: the aimed enemy, then each time the nearest other enemy within 3 hexes of
## the last one hit (in a quick battle, any other), "jumps" times at most.
static func _chain(aim: Dictionary, pool: Array, jumps: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = [aim]
	var left: Array = pool.filter(func(c): return c != aim)
	if not aim.has("cell"):
		if rng != null:
			for i in range(left.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp = left[i]
				left[i] = left[j]
				left[j] = tmp
		else:
			left.sort_custom(func(a, b): return int(a["total_hp"]) > int(b["total_hp"]))
		return out + left.slice(0, jumps)
	var last := aim
	for _i in jumps:
		var best = null
		var best_d := 4
		for c in left:
			var d := Hex.distance(last["cell"], c["cell"])
			if d < best_d:
				best_d = d
				best = c
		if best == null:
			break
		out.append(best)
		left.erase(best)
		last = best
	return out


## The hexes an area or line power covers when aimed at `cell`, the aimed hex first.
static func area_cells(power_id: String, caster: Dictionary, cell: Vector2i) -> Array:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	if target_kind(power_id) == "line":
		return Hex.line(caster["cell"], cell, int(fx.get("length", 6)))
	return Hex.within(cell, int(fx.get("radius", 1)))


## In a quick battle an area power reaches the aimed enemy and "radius" others, a line
## the aimed enemy and one other: about what it catches on a field of thirteen hexes by
## nine. The others are the biggest troops (massed ranks are what an area catches), the
## hero last. Friendly fire is left out there: an officer who fights it for you aims away
## from its own troops.
static func _quick_hits(power_id: String, aim: Dictionary, pool: Array, _rng: RandomNumberGenerator) -> Array:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var extra := 1 if target_kind(power_id) == "line" else int(fx.get("radius", 1))
	var rest: Array = pool.filter(func(c): return c != aim)
	rest.sort_custom(func(a, b): return (not a["is_hero"] and b["is_hero"]) or (a["is_hero"] == b["is_hero"] and int(a["total_hp"]) > int(b["total_hp"])))
	return [aim] + rest.slice(0, extra)


## Damage a power or warp blast of strength `raw` does to `target`: a hero takes only
## hero_pct of it, then the target's protection against powers and its wards apply.
static func power_damage(target: Dictionary, raw: int, hero_pct := 50) -> int:
	var d := raw
	if target["is_hero"]:
		d = int(d * hero_pct / 100)
	# Curses can strip protection away, but never below none. "aura_null_pct" is what its
	# hero's presence turns aside on the battlefield (decision 0074: the Null Rod).
	d = int(d * (100 - clampi(int(target.get("resist_pct", 0)) + int(target.get("aura_null_pct", 0)), 0, MAX_RESIST)) / 100)
	var marked := int(target.get("power_vuln_pct", 0))
	if marked > 0:
		d = int(d * (100 + marked) / 100)
	var taken := taken_multiplier(target)
	if taken != 1.0:
		d = int(round(d * taken))
	return maxi(0, d)


## Share of any damage the target takes after wards and curses (1.0 = all of it).
## `shot` 1 for a shot, 0 for a blow in close combat, -1 for neither (powers).
static func taken_multiplier(target: Dictionary, shot := -1) -> float:
	# "field_ward_pct" is what the battlefield's own rules give (the Waaagh!, decision 0070).
	# "aura_ward_pct" is what its hero's presence wards off there (decision 0071).
	# "lead_ward_pct" is what its leader's life gives it (Da Boss' Ladz, decision 0077).
	var ward := int(target.get("ward_pct", 0)) + int(target.get("field_ward_pct", 0)) + int(target.get("aura_ward_pct", 0)) + int(target.get("lead_ward_pct", 0))
	if shot == 1:
		ward += int(target.get("shot_ward_pct", 0))
	elif shot == 0:
		ward += int(target.get("melee_ward_pct", 0))
	if int(target.get("low_ward_pct", 0)) > 0 and int(target["total_hp"]) * 2 < int(target["start_hp"]):
		ward += int(target["low_ward_pct"])  # below half strength (Stoic Endurance)
	ward = clampi(ward, 0, MAX_WARD)
	var vuln := maxi(0, int(target.get("vulnerable_pct", 0)))
	if ward == 0 and vuln == 0:
		return 1.0
	return (100 - ward) / 100.0 * (100 + vuln) / 100.0


## Strength of the caster's power: (damage or amount + per_level x level) x power strength.
static func strength(power_id: String, caster: Dictionary) -> int:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	return _scaled(float(fx.get("damage", fx.get("amount", 0))), float(fx.get("per_level", 0)), caster)


## A burn's damage per round, grown like the power's strength.
static func burn_strength(power_id: String, caster: Dictionary) -> int:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	return _scaled(float(fx.get("burn", 0)), float(fx.get("burn_per_level", 0)), caster)


static func _scaled(base: float, per_level: float, caster: Dictionary) -> int:
	var v := base + per_level * int(caster.get("level", 1))
	return int(round(v * (100 + int(caster.get("power_pct", 0))) / 100.0))


## A blast's damage to one victim: more against vehicles with "vehicle_pct".
static func blast_damage(power_id: String, caster: Dictionary, c: Dictionary) -> int:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var raw := strength(power_id, caster)
	if fx.has("vehicle_pct") and is_vehicle(c):
		raw = int(raw * (100 + int(fx["vehicle_pct"])) / 100)
	if fx.has("slay_pct") and not c["is_hero"] and int(c["count"]) > 0:
		# A share of the models, whatever their size (Jaws of the World Wolf).
		raw += int(ceil(float(c["count"]) * float(fx["slay_pct"]) / 100.0)) * int(c["hp_each"])
	if fx.has("witch_pct") and c["is_hero"] and not c.get("cast", []).is_empty():
		raw = int(raw * (100 + int(fx["witch_pct"])) / 100)  # a witch who has worked the warp this battle
	return power_damage(c, raw, int(fx.get("hero_pct", 50)))


## The share of a unit's damage (in percent) that stage 2's lasting keys add or take:
## "fallen_pct" for each own stack destroyed, less "cowed_pct" once the unit has lost
## models. AutoResolver.special_pct adds it in both kinds of battle.
static func damage_bonus(c: Dictionary) -> int:
	var pct := int(c.get("fallen_now", 0))
	if int(c.get("cowed_pct", 0)) > 0 and int(c["total_hp"]) < int(c["start_hp"]):
		pct -= int(c["cowed_pct"])
	return pct


## After a blow in close combat at a unit wreathed in flame ("burn_back": Fire Shield,
## Fiery Form): the attacker, if it still stands, burns. True when it caught fire.
static func burn_back(attacker: Dictionary, struck: Dictionary, melee: bool) -> bool:
	var dmg := int(struck.get("burn_back", 0))
	if not melee or dmg <= 0 or attacker["total_hp"] <= 0:
		return false
	_set_burn(attacker, "burn_back_" + String(struck["side"]), dmg, BURN_ROUNDS, String(struck["side"]))
	return true


## The unit a controlled stack strikes on its turn, from `own` (its own side) and `foes`:
## for "dominate" a stack of its own side, for "confuse" anyone near it (in a quick battle,
## where nobody stands anywhere, anyone at all). Spends the control. {} if none is left.
static func controlled_target(c: Dictionary, own: Array, foes: Array, rng: RandomNumberGenerator, near := Callable()) -> Dictionary:
	if int(c.get("controlled", 0)) <= 0:
		return {}
	c["controlled"] = int(c["controlled"]) - 1
	var mode := String(c.get("control_mode", "dominate"))
	var pool: Array = own.filter(func(o): return o != c and o["total_hp"] > 0)
	if mode == "confuse":
		pool.append_array(foes.filter(func(o): return o["total_hp"] > 0))
		if near.is_valid() and not pool.is_empty():
			var best := 1 << 30
			for o in pool:
				best = mini(best, int(near.call(o)))
			pool = pool.filter(func(o): return int(near.call(o)) == best)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]


## After a blow: a close-combat unit with "carnage" that destroyed its target gets
## another action (once a round; Unbridled Carnage).
static func after_kill(c: Dictionary, target: Dictionary, melee: bool) -> void:
	if not melee or int(c.get("carnage", 0)) <= 0 or int(target["total_hp"]) > 0 or c["total_hp"] <= 0:
		return
	if c.get("carnage_spent", false):
		return
	c["carnage_spent"] = true
	c["again"] = int(c.get("again", 0)) + 1


## False while a curse forbids the unit to strike back ("no_counter", fear).
static func may_strike_back(c: Dictionary) -> bool:
	return int(c.get("no_counter", 0)) <= 0


## Casts the power: spends the points, changes the combatants and returns the event
## {"t": "power", "side", "from", "power", "name", "kind", "cost", "pp", "targets": [...],
## "text"} (plus "backfire" when a Weirdboy's head takes the strain, "cells" with the
## hexes an area or line power covers, "anchor" with the aimed unit's side and slot).
## Each target entry is {"side", "slot", "dmg", "healed", "slain", "raised", "left",
## "hp", "hp_max"} and, when something more happened to it, "status" (a list of
## "stun", "burn", "shield", "cleansed", "stripped", "denied", "again").
## `target` is the chosen combatant for kinds aimed at one unit; null lets the power's
## own habit choose. Check can_cast first.
static func apply(power_id: String, caster: Dictionary, own: Array, foes: Array, target, rng: RandomNumberGenerator) -> Dictionary:
	var p: Dictionary = GameData.powers[power_id]
	var fx: Dictionary = p["effect"]
	var type: String = fx["type"]
	var kind := target_kind(power_id)
	var price := cost(power_id)
	caster["pp"] = maxi(0, int(caster["pp"]) - price)
	caster["cast"][power_id] = int(caster["cast"].get(power_id, 0)) + 1
	if kind in ["enemy", "ally", "area", "line"]:
		var pool := targets(power_id, caster, own, foes)
		if target == null or not pool.has(target):
			target = auto_target(power_id, pool, rng)
	var hit := hits(power_id, caster, own, foes, target, rng)
	var event := {
		"t": "power", "side": caster["side"], "from": caster["index"], "power": power_id, "name": p["name"],
		"kind": type, "cost": price, "pp": caster["pp"], "targets": [],
	}
	if target != null and kind in ["area", "line"]:
		event["anchor"] = {"side": target["side"], "slot": target["index"]}
		if caster.has("cell") and target.has("cell"):
			event["cells"] = area_cells(power_id, caster, target["cell"])
	var total := 0
	var slain_total := 0
	var denied := 0
	match type:
		"blast":
			for c in hit:
				var entry := {}
				if _denies(c, caster, rng):
					denied += 1
					entry = _target_entry(c, 0, 0, 0, 0)
					entry["status"] = ["denied"]
				else:
					var dmg := blast_damage(power_id, caster, c)
					if fx.has("falloff_pct"):
						dmg = int(dmg * pow(1.0 - float(fx["falloff_pct"]) / 100.0, hit.find(c)))
					if fx.has("drain_pp_pct") and c.has("pp"):
						c["pp"] = maxi(0, int(c["pp"]) - int(ceil(int(c["pp"]) * float(fx["drain_pp_pct"]) / 100.0)))
					var slain := take(c, dmg)
					total += dmg
					slain_total += slain
					entry = _target_entry(c, dmg, 0, slain, 0)
					var status := _add_effect(c, power_id, fx, caster, rng, c == target)
					if not status.is_empty():
						entry["status"] = status
				event["targets"].append(entry)
		"heal":
			total = _heal(power_id, caster, hit, event)
		_:
			for c in hit:
				if field_only(power_id):
					event["targets"].append(_target_entry(c, 0, 0, 0, 0))   # the battlefield does the rest
					continue
				if type == "curse" and (_denies(c, caster, rng) or _steadfast_against(fx, c)):
					denied += 1
					var no := _target_entry(c, 0, 0, 0, 0)
					no["status"] = ["denied"]
					event["targets"].append(no)
					continue
				var status := _add_effect(c, power_id, fx, caster, rng, c == target)
				var dmg := 0
				var slain := 0
				if fx.has("self_damage_pct") and not c["is_hero"] and c["total_hp"] > 0:
					dmg = int(ceil(c["total_hp"] * float(fx["self_damage_pct"]) / 100.0))
					# The price never takes a unit's last model.
					dmg = mini(dmg, c["total_hp"] - 1)
					slain = _damage(c, dmg) if dmg > 0 else 0
				var entry := _target_entry(c, maxi(dmg, 0), 0, slain, 0)
				if not status.is_empty():
					entry["status"] = status
				event["targets"].append(entry)
	if fx.has("drain_pct") and total > 0 and caster["total_hp"] > 0 and int(caster.get("no_heal", 0)) <= 0:
		var back := mini(int(caster["start_hp"]) - int(caster["total_hp"]), int(total * float(fx["drain_pct"]) / 100.0))
		if back > 0:
			caster["total_hp"] = int(caster["total_hp"]) + back
			event["drained"] = back
			event["caster_hp"] = caster["total_hp"]
			event["caster_hp_max"] = caster["start_hp"]
	if fx.has("refund_pp_now"):
		caster["pp"] = mini(int(caster.get("pp_max", 99)), int(caster["pp"]) + int(fx["refund_pp_now"]))
		event["pp"] = caster["pp"]
	event["text"] = _log_line(caster, p, type, hit, total, slain_total, denied)
	var backfire: Dictionary = GameData.disciplines[home_discipline(p, caster)].get("backfire", {})
	if not backfire.is_empty() and rng.randf() * 100.0 < float(backfire["chance_pct"]):
		# The strain never kills: the caster is left with at least 1 health.
		var hurt := mini(int(ceil(caster["start_hp"] * float(backfire["hp_pct"]) / 100.0)), caster["total_hp"] - 1)
		if hurt > 0:
			caster["total_hp"] -= hurt
			event["backfire"] = hurt
			event["caster_hp"] = caster["total_hp"]
			event["caster_hp_max"] = caster["start_hp"]
			event["text"] += " The power kicks back for %d." % hurt
	return event


static func _heal(power_id: String, caster: Dictionary, hit: Array, event: Dictionary) -> int:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var total := 0
	if fx.has("revive_pct"):
		# Destroyed stacks come back at a share of what they began with; no pool.
		for c in hit:
			var status: Array = []
			if fx.get("cleanse", false) and _cleanse(c, true):
				status.append("cleansed")
			if c["total_hp"] > 0:
				if not status.is_empty():
					var e := _target_entry(c, 0, 0, 0, 0)
					e["status"] = status
					event["targets"].append(e)
				continue
			var hp := maxi(int(c["hp_each"]), int(ceil(float(c["start_hp"]) * float(fx["revive_pct"]) / 100.0)))
			c["total_hp"] = mini(int(c["start_hp"]), hp)
			c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
			total += int(c["total_hp"])
			event["targets"].append(_target_entry(c, 0, int(c["total_hp"]), 0, int(c["count"])))
		return total
	var pool := float(strength(power_id, caster))
	var want := 0.0
	for c in hit:
		want += c["start_hp"] - maxi(0, c["total_hp"])
	var share := minf(1.0, pool / want) if want > 0.0 else 0.0
	for c in hit:
		var status: Array = []
		if fx.get("cleanse", false) and _cleanse(c, true):
			status.append("cleansed")
		var before_count: int = c["count"] if c["total_hp"] > 0 else 0
		var was_dead: bool = c["total_hp"] <= 0
		var amount := int(ceil((c["start_hp"] - maxi(0, c["total_hp"])) * share))
		if amount <= 0 and status.is_empty():
			continue
		if amount > 0:
			c["total_hp"] = mini(c["start_hp"], maxi(0, c["total_hp"]) + amount)
			c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
			total += amount
		var entry := _target_entry(c, 0, maxi(0, amount), 0, c["count"] - before_count if was_dead else 0)
		if not status.is_empty():
			entry["status"] = status
		event["targets"].append(entry)
	return total


## Does `c` turn the hostile power aside? Its "deny_pct" is the chance.
static func _denies(c: Dictionary, caster: Dictionary, rng: RandomNumberGenerator) -> bool:
	var deny := clampi(int(c.get("deny_pct", 0)), 0, MAX_DENY)
	if deny <= 0 or c["side"] == caster["side"]:
		return false
	return rng.randf() * 100.0 < float(deny)


## True when a steadfast unit (Mental Fortitude) shrugs off a curse that would frighten
## it or turn it against its own side.
static func _steadfast_against(fx: Dictionary, c: Dictionary) -> bool:
	return int(c.get("steadfast", 0)) > 0 and (fx.has("no_counter") or fx.has("control"))


## Damage taken by `c` from any source: a shield soaks it first, and a hero kept by a
## reprieve stands up again at half health once instead of falling. Returns the models
## slain. Both kinds of battle send every blow, shot and power through here.
static func take(c: Dictionary, dmg: int) -> int:
	var d := dmg
	var shield := int(c.get("shield", 0))
	if shield > 0 and d > 0:
		var soak := mini(shield, d)
		c["shield"] = shield - soak
		d -= soak
	if d >= int(c["total_hp"]) and int(c.get("reprieve", 0)) > 0 and int(c["total_hp"]) > 0:
		c["reprieve"] = int(c["reprieve"]) - 1
		c["reprieved"] = true
		var before: int = c["count"]
		c["total_hp"] = maxi(1, int(ceil(float(c["start_hp"]) / 2.0)))
		c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
		return maxi(0, before - int(c["count"]))
	return _damage(c, d)


## The unit a blow aimed at `c` really lands on: its side's hero when the hero guards it
## ("guard"), else `c`.
static func guard_for(c: Dictionary, side: Array) -> Dictionary:
	if int(c.get("guarded", 0)) <= 0 or c["is_hero"]:
		return c
	for h in side:
		if h["is_hero"] and h["total_hp"] > 0:
			return h
	return c


## Counts a blow struck back: a unit with "counters" strikes back that many more times a
## round. Keeps "retaliated" true once it has none left, as both battles read it.
static func used_strike_back(c: Dictionary) -> void:
	c["back_used"] = int(c.get("back_used", 0)) + 1
	c["retaliated"] = int(c["back_used"]) >= 1 + maxi(0, int(c.get("counters", 0)))


## A new round: every unit may strike back again.
static func new_round(sides: Dictionary) -> void:
	for side_key in sides:
		for c in sides[side_key]:
			c["back_used"] = 0
			c["retaliated"] = false
			c["carnage_spent"] = false


## Sets a unit hit by a shot from `shooter` burning, when the shooter's ammunition is
## blessed for it ("burn_shots"). Returns true if it caught.
static func ignite_from_shot(shooter: Dictionary, target: Dictionary) -> bool:
	var dmg := int(shooter.get("burn_shots", 0))
	if dmg <= 0 or target["total_hp"] <= 0:
		return false
	_set_burn(target, "burn_shots_" + String(shooter["side"]), dmg, BURN_ROUNDS, String(shooter["side"]))
	return true


static func _set_burn(c: Dictionary, key: String, dmg: int, rounds: int, side: String) -> void:
	if not c.has("burns"):
		c["burns"] = {}
	var was: Dictionary = c["burns"].get(key, {})
	c["burns"][key] = {"dmg": maxi(dmg, int(was.get("dmg", 0))), "rounds": maxi(rounds, int(was.get("rounds", 0))), "side": side}


## The end of a round, for both kinds of battle: burns bite, wounds close for units that
## regenerate ("regen_pct"), and effects with "rounds" run out. Returns events in the
## shape {"t": "tick", "targets": [target entries with "why": "burn" | "regen"], "text"}.
static func round_end(sides: Dictionary, log: Array) -> Array:
	var events: Array = []
	var entries: Array = []
	var words: Array = []
	for side_key in ["attacker", "defender"]:
		for c in sides[side_key]:
			if c["total_hp"] <= 0:
				c.erase("burns")
				continue
			var burns: Dictionary = c.get("burns", {})
			if not burns.is_empty():
				var dmg := 0
				for key in burns.keys():
					var b: Dictionary = burns[key]
					dmg += power_damage(c, int(b["dmg"]), 50)
					b["rounds"] = int(b["rounds"]) - 1
					if int(b["rounds"]) <= 0:
						burns.erase(key)
				if dmg > 0:
					var slain := take(c, dmg)
					var e := _target_entry(c, dmg, 0, slain, 0)
					e["why"] = "burn"
					entries.append(e)
					words.append("%s burn for %d%s" % [_label(c), dmg, " (%d slain)" % slain if slain > 0 and not c["is_hero"] else ""])
			var bleed := int(c.get("bleed_pct", 0))
			if bleed > 0 and c["total_hp"] > 1 and not c["is_hero"]:
				# The price never takes a unit's last model.
				var lose := mini(int(c["total_hp"]) - 1, int(ceil(float(c["start_hp"]) * bleed / 100.0)))
				if lose > 0:
					var slain2 := _damage(c, lose)
					var e3 := _target_entry(c, lose, 0, slain2, 0)
					e3["why"] = "bleed"
					entries.append(e3)
					words.append("%s pay %d" % [_label(c), lose])
			var regen := int(c.get("regen_pct", 0)) if int(c.get("no_heal", 0)) <= 0 else 0
			if regen > 0 and c["total_hp"] > 0 and c["total_hp"] < c["start_hp"]:
				var amount := mini(int(c["start_hp"]) - int(c["total_hp"]), int(ceil(float(c["start_hp"]) * regen / 100.0)))
				c["total_hp"] = int(c["total_hp"]) + amount
				c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
				var e2 := _target_entry(c, 0, amount, 0, 0)
				e2["why"] = "regen"
				entries.append(e2)
				words.append("%s regain %d" % [_label(c), amount])
			var timed: Dictionary = c.get("timed", {})
			for id in timed.keys():
				timed[id] = int(timed[id]) - 1
				if int(timed[id]) <= 0:
					timed.erase(id)
					_remove_effect(c, id)
					log.append("%s on %s fades." % [GameData.powers[id]["name"], c["name"]])
	if not entries.is_empty():
		var text := "; ".join(words) + "."
		log.append(text)
		events.append({"t": "tick", "targets": entries, "text": text})
	return events


## After every turn: a unit sworn to death by an oath ("refund") that has fallen gives
## its points back to the hero who swore it. Returns log lines.
static func refresh(sides: Dictionary, events = null) -> Array:
	var out: Array = []
	for side_key in sides:
		var fallen := 0
		for c in sides[side_key]:
			if not c["is_hero"] and int(c["total_hp"]) <= 0:
				fallen += 1
		for c in sides[side_key]:
			if c.has("fallen_pct") or c.has("fallen_now"):
				c["fallen_now"] = int(c.get("fallen_pct", 0)) * fallen
			if c["is_hero"] and int(c["total_hp"]) <= 0 and int(c.get("fall_heal_pct", 0)) > 0:
				out.append_array(_last_rites(c, sides[side_key], side_key, events))
		for c in sides[side_key]:
			if c["total_hp"] > 0 or int(c.get("refund_pp", 0)) <= 0:
				continue
			var to_side := String(c.get("refund_side", ""))
			for h in sides.get(to_side, []):
				if h["is_hero"] and h["total_hp"] > 0 and h.has("pp"):
					h["pp"] = mini(int(h.get("pp_max", 99)), int(h["pp"]) + int(c["refund_pp"]))
					out.append("%s's oath is fulfilled: %d %s return." % [h["name"], int(c["refund_pp"]), String(GameData.disciplines.get(String(h.get("discipline", "")), {}).get("points", "points"))])
			c["refund_pp"] = 0
	return out


## A fallen hero with "fall_heal_pct" (Martyred): every own living stack heals that share
## of the health it began with. Once. With `events`, adds a "heal" event as Acts of Faith
## do ({"t": "heal", "side", "amount", "left", "hp", "hp_max"}), so the screens show it.
static func _last_rites(hero: Dictionary, own: Array, side_key: String = "", events = null) -> Array:
	var pct := int(hero["fall_heal_pct"])
	hero["fall_heal_pct"] = 0
	var healed := 0
	for c in own:
		if c["is_hero"] or int(c["total_hp"]) <= 0 or int(c.get("no_heal", 0)) > 0:
			continue
		var amount := mini(int(c["start_hp"]) - int(c["total_hp"]), int(ceil(float(c["start_hp"]) * pct / 100.0)))
		if amount <= 0:
			continue
		c["total_hp"] = int(c["total_hp"]) + amount
		c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
		healed += amount
	if healed > 0 and events != null:
		var left := {}
		var hp := {}
		var hp_max := {}
		for c in own:
			left[c["index"]] = c["count"] if c["total_hp"] > 0 else 0
			hp[c["index"]] = maxi(0, c["total_hp"])
			hp_max[c["index"]] = c["start_hp"]
		events.append({"t": "heal", "side": side_key, "amount": healed, "left": left, "hp": hp, "hp_max": hp_max})
	return ["%s falls, and her last breath is a blessing: %d health returns to her army." % [hero["name"], healed]] if healed > 0 else []


## The target a power picks by itself among `candidates` (see "auto" in powers.json).
## "biggest" and "strongest" go for troops before the hero, who shrugs off half a blast.
static func auto_target(power_id: String, candidates: Array, rng: RandomNumberGenerator) -> Variant:
	if candidates.is_empty():
		return null
	var habit: String = GameData.powers[power_id]["effect"].get("auto", "random")
	var troops: Array = candidates.filter(func(c): return not c["is_hero"])
	var heroes: Array = candidates.filter(func(c): return c["is_hero"])
	match habit:
		"biggest":
			# A destroyed stack (one to raise) counts by what it began with.
			return _most(troops if not troops.is_empty() else candidates, func(c): return float(c["total_hp"]) if c["total_hp"] > 0 else float(c["start_hp"]))
		"strongest":
			return _most(troops if not troops.is_empty() else candidates, func(c): return float(c["hp_each"]))
		"best":
			return _most(candidates, func(c): return (float(c["damage"][0]) + float(c["damage"][1])) * c["count"])
		"hero":
			if not heroes.is_empty():
				return heroes[0]
			return _most(candidates, func(c): return float(c["hp_each"]))
		"wounded":
			return _most(candidates, func(c): return float(c["start_hp"]) - maxf(0.0, float(c["total_hp"])))
	return AutoResolver.pick_target(candidates, rng)  # like a blow: troops screen their hero


static func _most(list: Array, score: Callable) -> Dictionary:
	var best: Dictionary = list[0]
	var best_score: float = score.call(best)
	for c in list:
		var s: float = score.call(c)
		if s > best_score:
			best = c
			best_score = s
	return best


## What an automatic caster would do now: {} (nothing worth the points; fight with
## weapons instead) or {"power": id, "target": combatant or null}. It weighs each power
## it can cast in health: damage done, health restored, or the damage a lasting effect
## adds and saves over the next few rounds, and casts the best one if that beats the
## hero's own blow. In a fight that is as good as won it saves its points.
## `own_blow` false means the hero has no blow to give this turn, so any power that is
## worth its points is better than nothing. Powers aimed at an area, a line or a chain
## are tried on every enemy they could be aimed at.
static func auto_pick(caster: Dictionary, own: Array, foes: Array, rng: RandomNumberGenerator, own_blow := true) -> Dictionary:
	var known: Array = caster.get("powers", [])
	if known.is_empty() or caster["total_hp"] <= 0:
		return {}
	var foe_hp := 0.0
	for c in foes:
		foe_hp += maxi(0, c["total_hp"])
	if foe_hp <= 0.0:
		return {}
	var out_now := _output(own, foes)
	if out_now >= foe_hp:
		return {}  # the enemy falls this round anyway
	var in_now := _output(foes, own)
	var blow := _output([caster], foes) * blow_weight if own_blow else 0.0
	var best := {}
	var best_value := blow
	for id in known:
		if can_cast(caster, id) != "" or field_only(id):
			continue   # what works the ground is the battle AI's to weigh (BattleAI._field_power)
		var pool: Array = targets(id, caster, own, foes)
		if pool.is_empty():
			continue
		var kind := target_kind(id)
		var aims: Array = [null]
		if kind == "enemy" or kind == "ally":
			aims = [auto_target(id, pool, rng)]
		elif kind == "area" or kind == "line" or kind == "chain":
			aims = pool
		for aim in aims:
			var hit := hits(id, caster, own, foes, aim)
			if hit.is_empty():
				continue
			var value := _value(id, caster, own, foes, hit, out_now, in_now)
			if value < MIN_VALUE_PER_POINT * cost(id):
				continue
			if value > best_value:
				best_value = value
				best = {"power": id, "target": aim}
	return best


# --- internals ---------------------------------------------------------------

static func _value(power_id: String, caster: Dictionary, own: Array, foes: Array, hit: Array, out_now: float, in_now: float) -> float:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var value := 0.0
	match String(fx["type"]):
		"blast":
			for c in hit:
				var dmg := minf(float(c["total_hp"]), float(blast_damage(power_id, caster, c)))
				value += dmg * (-1.3 if own.has(c) else 1.0)
		"heal":
			if fx.has("revive_pct"):
				for c in hit:
					if c["total_hp"] <= 0:
						value += float(c["start_hp"]) * float(fx["revive_pct"]) / 100.0
			else:
				var missing := 0.0
				for c in hit:
					missing += c["start_hp"] - maxi(0, c["total_hp"])
				value += minf(missing, float(strength(power_id, caster)))
			if fx.get("cleanse", false):
				value += _lift_value(hit, own, foes, out_now, in_now, true)
			return value
	value += _lasting_value(power_id, caster, own, foes, hit, out_now, in_now) * lasting_weight
	return value


## What the lasting part of a power is worth over the next rounds: its numbers tried on
## copies of the units (damage dealt and taken per round), and rough worths for what the
## damage model cannot see (burns, stuns, shields, regeneration, blows struck back first
## or more often, turned-aside powers, another action).
static func _lasting_value(power_id: String, caster: Dictionary, own: Array, foes: Array, hit: Array, out_now: float, in_now: float) -> float:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var horizon := minf(HORIZON, float(fx.get("rounds", 99)))
	var own2: Array = own.map(func(c): return c.duplicate())
	var foes2: Array = foes.map(func(c): return c.duplicate())
	var price := 0.0
	var extra := 0.0
	var friendly := not hostile(power_id)
	var n_own := maxf(1.0, float(own.filter(func(c): return c["total_hp"] > 0).size()))
	var n_foe := maxf(1.0, float(foes.filter(func(c): return c["total_hp"] > 0).size()))
	for c in hit:
		if c["total_hp"] <= 0:
			continue
		var i := own.find(c)
		var mine := i >= 0
		var copy: Dictionary = own2[i] if mine else foes2[foes.find(c)]
		if not c["effects"].has(power_id):
			_add_mods(copy, power_id, fx)
		if fx.has("self_damage_pct") and not c["is_hero"]:
			price += c["total_hp"] * float(fx["self_damage_pct"]) / 100.0
		var its_out := _output([c], foes if mine else own)
		var at_it := (in_now / n_own) if mine else (out_now / n_foe)
		if fx.has("burn") and not mine:
			extra += minf(float(c["total_hp"]), float(power_damage(c, burn_strength(power_id, caster), 50)) * int(fx.get("burn_rounds", BURN_ROUNDS)))
		if fx.has("stun_pct") and not mine and int(c.get("immune_stun", 0)) <= 0:
			if not fx.get("stun_aimed_only", false) or c == hit[0]:
				extra += its_out * float(fx["stun_pct"]) / 100.0
		if fx.has("shield_pct") and mine:
			extra += minf(float(c["start_hp"]) * float(fx["shield_pct"]) / 100.0, at_it * horizon)
		if fx.has("regen_pct") and mine:
			extra += minf(at_it * horizon, float(c["start_hp"]) * float(fx["regen_pct"]) / 100.0 * horizon)
		if fx.has("counters") and mine:
			# Only blows beyond the first in a round draw the extra answers, and only
			# blows in close combat (or shots at a shooter) are answered at all.
			var more := clampf(n_foe / n_own - 0.6, 0.0, float(fx["counters"]))
			var answered := (1.0 - _shooter_share(foes)) if not c["ranged"] else 1.0
			extra += its_out * 0.3 * more * answered * horizon
		if fx.has("first_strike") and mine:
			extra += minf(its_out, at_it) * 0.1 * (1.0 - _shooter_share(foes)) * horizon
		if fx.has("again") and mine:
			# Another action, less what a shot draws back from enemy shooters.
			extra += its_out * (0.35 if c["ranged"] else 0.6) * int(fx["again"])
		if fx.has("charge_pct") and mine and not c["ranged"]:
			extra += its_out * float(fx["charge_pct"]) / 100.0 * 1.2
		if fx.has("long_range") and mine and c["ranged"]:
			extra += its_out * 0.12 * horizon
		if fx.has("doctrine_pct") and mine:
			extra += its_out * float(fx["doctrine_pct"]) / 100.0 * horizon * 0.6
		if fx.has("mob_pct") and mine:
			extra += its_out * minf(float(fx["mob_pct"]), float(c["count"]) / 2.0) / 100.0 * horizon
		if fx.has("burn_shots") and mine and c["ranged"]:
			extra += float(fx["burn_shots"]) * BURN_ROUNDS * horizon * 0.5
		if fx.has("guard") and mine:
			# The hero takes what was aimed at the unit: worth it only while the hero can
			# carry it with room to spare, ruinous when it would fall under it.
			var carried := at_it * horizon
			if float(caster["total_hp"]) > 3.0 * carried:
				extra += carried * 0.5
			else:
				extra -= carried
		if fx.has("reprieve") and mine and c["is_hero"]:
			var hurt := 1.0 - float(c["total_hp"]) / maxf(1.0, float(c["start_hp"]))
			extra += float(c["start_hp"]) * 0.5 * (0.3 + hurt)
		if fx.has("refund") and not mine:
			extra += float(fx["refund"]) * MIN_VALUE_PER_POINT * 0.6
		if fx.has("fallen_pct") and mine:
			var dead := own.filter(func(o): return not o["is_hero"] and o["total_hp"] <= 0).size()
			extra += its_out * float(fx["fallen_pct"]) / 100.0 * (float(dead) + 0.5 * horizon / 2.0) * horizon
		if fx.has("low_ward_pct") and mine:
			var low := int(c["total_hp"]) * 2 < int(c["start_hp"])
			# Below half already counts in the damage model; above it, the rounds to come.
			if not low:
				extra += at_it * float(fx["low_ward_pct"]) / 100.0 * horizon * 0.3
		if fx.has("cowed_pct") and not mine:
			var hurt := int(c["total_hp"]) < int(c["start_hp"])
			extra += its_out * float(fx["cowed_pct"]) / 100.0 * horizon * (1.0 if hurt else 0.6)
		if fx.has("no_counter") and not mine:
			# Blows at it are not answered: what it would strike back with, as far as
			# this side has units in close combat to strike the cursed (each attack
			# draws one return blow at most).
			var fighters := float(own.filter(func(o): return o["total_hp"] > 0 and not o["ranged"]).size())
			extra += its_out * 0.5 * (1.0 - _shooter_share(own)) * minf(1.0, fighters / maxf(1.0, float(hit.size()))) * horizon
		if fx.has("control") and not mine and not c["is_hero"] and int(c.get("steadfast", 0)) <= 0:
			# Its next blow is lost to this side and, dominated, lands on its own.
			extra += its_out * (2.0 if String(fx["control"]) == "dominate" else 1.4) * float(fx.get("control_pct", 100)) / 100.0
		if fx.has("burn_back") and mine:
			var flames := float(_scaled(float(fx["burn_back"]), float(fx.get("burn_back_per_level", 0)), caster))
			extra += flames * BURN_ROUNDS * (1.0 - _shooter_share(foes)) * horizon * 0.5
		if fx.has("flight") and mine:
			extra += its_out * 0.1 * horizon
		if fx.has("steadfast") and mine:
			extra += its_out * 0.05 * horizon
		if fx.has("last_blow") and mine and not c["ranged"]:
			extra += its_out * 0.3
		if fx.has("carnage") and mine and not c["ranged"]:
			extra += its_out * 0.2 * horizon
		if fx.has("power_pct") and mine and c.has("pp"):
			extra += maxf(0.0, float(int(c["pp"]) - cost(power_id))) * MIN_VALUE_PER_POINT * float(fx["power_pct"]) / 100.0
		if fx.has("fall_heal_pct") and mine and c["is_hero"]:
			# Worth what the last rites would heal (no more than the wounds there will
			# be), by how likely the hero is to fall: little while it stands unhurt.
			var heal := 0.0
			for o in own:
				if not o["is_hero"] and o["total_hp"] > 0:
					var wounds := float(o["start_hp"] - o["total_hp"]) + in_now / n_own * horizon
					heal += minf(wounds, float(o["start_hp"]) * float(fx["fall_heal_pct"]) / 100.0)
			var hurt2 := 1.0 - float(c["total_hp"]) / maxf(1.0, float(c["start_hp"]))
			extra += heal * (0.05 + 0.6 * hurt2 * hurt2)
		if (fx.has("shot_ward_pct") or fx.has("melee_ward_pct")) and mine and not fx.has("rounds"):
			# The damage model below sees a ward for the horizon's rounds; one that lasts
			# the battle keeps paying after it. A ward with an end is counted there only
			# (it was counted twice before decision 0047, which made short wards look
			# better than a blow).
			var shooters := _shooter_share(foes)
			var ward := float(fx.get("shot_ward_pct", 0)) * shooters + float(fx.get("melee_ward_pct", 0)) * (1.0 - shooters)
			extra += at_it * ward / 100.0 * horizon
	if fx.get("cleanse", false):
		extra += _lift_value(hit, own, foes, out_now, in_now, true)
	if fx.get("strip", false):
		extra += _lift_value(hit, own, foes, out_now, in_now, false)
	if fx.get("silenced", false) and caster.has("pp") and hit.has(caster):
		# No more powers in this battle: what the points left would have bought.
		extra -= maxf(0.0, float(int(caster["pp"]) - cost(power_id))) * MIN_VALUE_PER_POINT * 1.5
	if fx.get("silenced", false) and not hit.has(caster):
		# An enemy hero silenced: the powers it would have cast against this side.
		for c in hit:
			if c["is_hero"] and c["total_hp"] > 0 and int(c.get("silenced", 0)) <= 0:
				var known: Array = c.get("powers", [])
				var pp := float(c.get("pp", 0))
				if known.is_empty() or pp <= 0.0:
					continue
				extra += (20.0 + 6.0 * int(c.get("level", 1))) * clampf(pp / 10.0, 0.0, 1.0) * horizon * 0.6
	var value := (_output(own2, foes2) - out_now) * horizon + (in_now - _output(foes2, own2)) * horizon - price + extra
	# Acting sooner and shrugging off powers are worth something the damage model misses.
	var speed := 0.0
	for c in hit:
		speed += absf(float(fx.get("speed", 0)))
	var resist := absf(float(fx.get("resist_pct", 0))) / 100.0
	var deny := clampf(float(fx.get("deny_pct", 0)) / 100.0, 0.0, 1.0)
	if not hit.is_empty():
		value += out_now * 0.03 * speed / hit.size()
	if not hit.is_empty() and (resist > 0.0 or deny > 0.0):
		var enemy_side: Array = foes if friendly else own
		var blasts := 0.0
		var spells := 0.0
		for c in enemy_side:
			if c["is_hero"] and c["total_hp"] > 0:
				# The warp blast every round (protection lessens it), and while the points
				# last the share of the hero's powers that strike the other side (which
				# protection lessens and a denial turns aside).
				blasts += float(c.get("psy", 0))
				var known: Array = c.get("powers", [])
				if known.is_empty():
					continue
				var harm := known.filter(func(id): return GameData.powers.has(id) and hostile(id)).size()
				var pp := float(c.get("pp", 0))
				spells += (20.0 + 6.0 * int(c.get("level", 1))) * float(harm) / known.size() * clampf(pp / 10.0, 0.0, 1.0)
		var guarded := resist * (blasts + spells) + deny * (1.0 - resist) * spells
		value += guarded * horizon * (float(hit.size()) / maxf(1.0, n_own if friendly else n_foe))
	return value


## What lifting curses (`curses` true, from own units) or blessings (from enemies) is
## worth: the difference it makes to damage dealt and taken over the next rounds.
static func _lift_value(hit: Array, own: Array, foes: Array, out_now: float, in_now: float, curses: bool) -> float:
	var own2: Array = own.map(func(c): return c.duplicate(true))
	var foes2: Array = foes.map(func(c): return c.duplicate(true))
	var any := false
	var burns := 0.0
	for c in hit:
		var i := own.find(c)
		var copy: Dictionary = own2[i] if i >= 0 else foes2[foes.find(c)]
		if curses:
			for b in c.get("burns", {}).values():
				burns += float(b["dmg"]) * int(b["rounds"])
			burns += float(int(c.get("stunned", 0))) * _output([c], foes if i >= 0 else own)
		any = _cleanse(copy, curses) or any
	if not any:
		return burns
	return (_output(own2, foes2) - out_now) * HORIZON + (in_now - _output(foes2, own2)) * HORIZON + burns


static func _shooter_share(side: Array) -> float:
	var all := 0.0
	var shot := 0.0
	for c in side:
		if c["total_hp"] <= 0:
			continue
		var w: float = (float(c["damage"][0]) + float(c["damage"][1])) * c["count"]
		all += w
		if c["ranged"]:
			shot += w
	return shot / all if all > 0.0 else 0.0


## Damage per round the living `attackers` deal on average when each hits a random
## living defender. The same math as AutoResolver._roll_damage, without the dice.
static func _output(attackers: Array, defenders: Array) -> float:
	var living: Array = defenders.filter(func(c): return c["total_hp"] > 0)
	if living.is_empty():
		return 0.0
	var total := 0.0
	for a in attackers:
		if a["total_hp"] <= 0:
			continue
		var base: float = (float(a["damage"][0]) + float(a["damage"][1])) * 0.5 * a["count"] * (100 + int(a.get("dmg_pct", 0))) / 100.0
		var mult := 0.0
		for t in living:
			mult += AutoResolver.damage_multiplier(a["attack"], AutoResolver.defense_against(a, int(t["defense"]))) * taken_multiplier(t, 1 if a["ranged"] else 0)
		total += base * mult / living.size()
	return total


## Puts the power on the unit. Returns what more happened to it, for the event:
## "stun", "burn", "shield", "cleansed", "stripped", "again".
static func _add_effect(c: Dictionary, power_id: String, fx: Dictionary, caster: Dictionary, rng: RandomNumberGenerator, aimed: bool) -> Array:
	var status: Array = []
	if c["total_hp"] <= 0:
		return status
	if fx.get("cleanse", false) and _cleanse(c, true):
		status.append("cleansed")
	if fx.get("strip", false) and _cleanse(c, false):
		status.append("stripped")
	if fx.has("burn"):
		_set_burn(c, power_id, burn_strength(power_id, caster), int(fx.get("burn_rounds", BURN_ROUNDS)), String(caster["side"]))
		status.append("burn")
	if fx.has("stun_pct") and int(c.get("immune_stun", 0)) <= 0 and (aimed or not fx.get("stun_aimed_only", false)):
		if rng.randf() * 100.0 < float(fx["stun_pct"]):
			c["stunned"] = maxi(int(c.get("stunned", 0)), int(fx.get("stun_turns", 1)))
			status.append("stun")
	if fx.has("again"):
		c["again"] = int(c.get("again", 0)) + int(fx["again"])
		status.append("again")
	if fx.has("control") and not c["is_hero"] and not _steadfast_against(fx, c) and rng.randf() * 100.0 < float(fx.get("control_pct", 100)):
		# Its next turn is not its own: it strikes at its own side (dominate) or at
		# whoever stands nearest, friend or foe (confuse). "control_pct": the chance.
		c["controlled"] = maxi(int(c.get("controlled", 0)), int(fx.get("control_turns", 1)))
		c["control_mode"] = String(fx["control"])
		status.append("controlled")
	if c["effects"].has(power_id):
		return status
	c["effects"].append(power_id)
	_add_mods(c, power_id, fx)
	if fx.has("shield_pct"):
		c["shield"] = int(c.get("shield", 0)) + int(ceil(float(c["start_hp"]) * float(fx["shield_pct"]) / 100.0))
		status.append("shield")
	if fx.has("burn_back"):
		c["burn_back"] = maxi(int(c.get("burn_back", 0)), _scaled(float(fx["burn_back"]), float(fx.get("burn_back_per_level", 0)), caster))
		status.append("burn_back")
	if fx.has("reprieve"):
		c["reprieve"] = int(c.get("reprieve", 0)) + int(fx["reprieve"])
	if fx.has("refund"):
		c["refund_pp"] = int(fx["refund"])
		c["refund_side"] = String(caster["side"])
	if fx.has("rounds"):
		if not c.has("timed"):
			c["timed"] = {}
		c["timed"][power_id] = int(fx["rounds"])
	return status


## Adds a power's numbers to the unit and remembers what it really added (the caps cut
## some), so _remove_effect can take back exactly that.
static func _add_mods(c: Dictionary, power_id: String, fx: Dictionary) -> void:
	var added := {}
	for k in fx:
		var key := String(k)
		if not MOD_KEYS.has(key):
			continue
		var to: String = MOD_KEYS[key]
		var v: Variant = fx[k]
		var n := 0
		if typeof(v) == TYPE_BOOL:
			n = 1 if v else 0
		else:
			n = int(v)
		var was := int(c.get(to, 0))
		var now := was + n
		match to:
			"attack", "defense":
				now = maxi(0, now)
			"speed":
				now = maxi(1, now)
			"ward_pct":
				now = mini(MAX_WARD, now)
			"resist_pct":
				now = clampi(now, -100, MAX_RESIST)
		c[to] = now
		added[to] = now - was
	if not c.has("mods"):
		c["mods"] = {}
	c["mods"][power_id] = added


static func _remove_effect(c: Dictionary, power_id: String) -> void:
	c["effects"].erase(power_id)
	var added: Dictionary = c.get("mods", {}).get(power_id, {})
	for to in added:
		c[to] = int(c.get(to, 0)) - int(added[to])
		if to == "speed":
			c[to] = maxi(1, int(c[to]))
	if c.has("mods"):
		c["mods"].erase(power_id)
	if c.has("timed"):
		c["timed"].erase(power_id)
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	if fx.has("shield_pct"):
		c["shield"] = 0
	if fx.has("refund"):
		c["refund_pp"] = 0
	if fx.has("burn_back"):
		c["burn_back"] = 0


## Lifts every curse (`curses` true: hostile powers, burns and stuns) or every blessing
## (false) from the unit. True if there was anything to lift.
static func _cleanse(c: Dictionary, curses: bool) -> bool:
	var any := false
	for id in c.get("effects", []).duplicate():
		if not GameData.powers.has(id) or hostile(id) != curses:
			continue
		_remove_effect(c, id)
		any = true
	if curses:
		if not c.get("burns", {}).is_empty():
			c["burns"] = {}
			any = true
		if int(c.get("stunned", 0)) > 0:
			c["stunned"] = 0
			any = true
		# A turn still owed to Dominate or Hallucination is lifted with the curse.
		if int(c.get("controlled", 0)) > 0:
			c["controlled"] = 0
			any = true
	elif int(c.get("shield", 0)) > 0:
		c["shield"] = 0
		any = true
	return any


static func _damage(c: Dictionary, dmg: int) -> int:
	var before: int = c["count"]
	c["total_hp"] = maxi(0, c["total_hp"] - dmg)
	c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
	return before - c["count"]


static func _target_entry(c: Dictionary, dmg: int, healed: int, slain: int, raised: int) -> Dictionary:
	return {
		"side": c["side"], "slot": c["index"], "dmg": dmg, "healed": healed, "slain": slain, "raised": raised,
		"left": c["count"] if c["total_hp"] > 0 else 0, "hp": maxi(0, c["total_hp"]), "hp_max": c["start_hp"],
	}


static func _label(c: Dictionary) -> String:
	return c["name"] if c["is_hero"] else "%d %s" % [c["count"], c["name"]]


static func _log_line(caster: Dictionary, p: Dictionary, type: String, hit: Array, total: int, slain: int, denied: int) -> String:
	var who := "nothing"
	if hit.size() == 1:
		who = hit[0]["name"]
	elif hit.size() > 1:
		who = "%d units" % hit.size()
	var tail := ""
	if denied == hit.size() and denied > 0:
		tail = " It is turned aside."
	elif denied > 0:
		tail = " %d of them turn it aside." % denied
	match type:
		"blast":
			return "%s casts %s on %s: %d damage%s.%s" % [caster["name"], p["name"], who, total, " (%d slain)" % slain if slain > 0 else "", tail]
		"heal":
			return "%s casts %s: %d health restored." % [caster["name"], p["name"], total]
	return "%s casts %s on %s.%s" % [caster["name"], p["name"], who, tail]
