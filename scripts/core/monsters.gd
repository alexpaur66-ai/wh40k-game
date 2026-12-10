class_name Monsters
## The rules of the neutral bosses (data/neutrals.json, decision 0023), the same in
## quick battles (AutoResolver) and played battles (TacticalBattle). Each boss has one
## trait in data/tactics.json, whose "pct" is its strength:
##
##   regenerate   it heals a share of its own health at the end of every round
##   reanimate    every living unit of its family on its side, itself included, regains a
##                share of its health at the end of every round: fallen models stand up
##   brood_mind   while it stands, the units of its family on its side deal more damage
##   shadow_warp  the enemy hero's warp blasts and the powers that wound or heal are weaker
##
## Both kinds of battle call begin() once the sides are built, refresh() when a round
## begins and after every turn (so Brood mind ends the moment its boss falls) and
## round_end() after Acts of Faith. round_end() returns "heal" events in the
## shape the battle screens already play. A side may hold several bosses: each rule
## counts once, at its strongest.


## The traits of a combatant's unit type (none for a hero).
static func traits_of(c: Dictionary) -> Array:
	if c.get("is_hero", false):
		return []
	return TacticalBattle.unit_traits(String(c.get("unit", "")))


static func pct(trait_id: String) -> int:
	return int(TacticalBattle.trait_info(trait_id).get("pct", 0))


static func _family(c: Dictionary) -> String:
	if c.get("is_hero", false):
		return ""
	return String(GameData.unit(String(c["unit"])).get("family", ""))


static func _living_with(side: Array, trait_id: String) -> Array:
	return side.filter(func(c): return c["total_hp"] > 0 and traits_of(c).has(trait_id))


## Rules that hold for the whole battle. `sides` is {"attacker": Array, "defender": Array}
## of combatants. Returns lines for the battle log.
static func begin(sides: Dictionary) -> Array:
	var lines: Array = []
	for side_key in ["attacker", "defender"]:
		var shadow := 0
		var who := ""
		for c in _living_with(sides[side_key], "shadow_warp"):
			if pct("shadow_warp") > shadow:
				shadow = pct("shadow_warp")
				who = String(c["name"])
		if shadow <= 0:
			continue
		var keep := clampf((100.0 - shadow) / 100.0, 0.0, 1.0)
		for h in sides[_other(side_key)]:
			if not h["is_hero"]:
				continue
			h["psy"] = int(round(float(h["psy"]) * keep))
			if h.has("power_pct"):
				h["power_pct"] = int(round((100.0 + float(h["power_pct"])) * keep)) - 100
			lines.append("The %s casts a Shadow in the Warp over %s: their powers are weaker." % [who, h["name"]])
	return lines


## Brood mind: the units of a brood-minded boss's family deal more damage while it
## stands. Kept in each combatant's "dmg_pct", so every damage roll and forecast counts it;
## called again after every turn, it takes the bonus away once the boss has fallen.
static func refresh(sides: Dictionary) -> void:
	for side_key in ["attacker", "defender"]:
		var side: Array = sides[side_key]
		var bonus := {}  # family -> pct
		for c in _living_with(side, "brood_mind"):
			var fam := _family(c)
			if fam != "":
				bonus[fam] = maxi(int(bonus.get(fam, 0)), pct("brood_mind"))
		for c in side:
			if c["is_hero"]:
				continue
			var want: int = 0 if traits_of(c).has("brood_mind") else int(bonus.get(_family(c), 0))
			var had := int(c.get("brood_pct", 0))
			if want != had:
				c["dmg_pct"] = int(c.get("dmg_pct", 0)) + want - had
				c["brood_pct"] = want


## Regeneration and reanimation at the end of a round. Adds lines to `log` and returns
## one "heal" event per side that regained anything:
## {"t": "heal", "side", "amount", "left", "hp", "hp_max", "rule"}.
static func round_end(sides: Dictionary, log: Array) -> Array:
	var events: Array = []
	for side_key in ["attacker", "defender"]:
		var side: Array = sides[side_key]
		var share := {}  # combatant index -> percent of its starting health it regains
		var rule := ""
		for c in _living_with(side, "regenerate"):
			share[c["index"]] = maxi(int(share.get(c["index"], 0)), pct("regenerate"))
			rule = "regenerate"
		for boss in _living_with(side, "reanimate"):
			var fam := _family(boss)
			for c in side:
				if c["total_hp"] > 0 and (is_same(c, boss) or (fam != "" and _family(c) == fam)):
					share[c["index"]] = maxi(int(share.get(c["index"], 0)), pct("reanimate"))
			rule = "reanimate"
		if share.is_empty():
			continue
		var healed := 0
		var words: Array = []
		for c in side:
			if not share.has(c["index"]) or c["total_hp"] <= 0:
				continue
			var missing: int = int(c["start_hp"]) - int(c["total_hp"])
			if missing <= 0:
				continue
			var amount := mini(missing, int(ceil(float(c["start_hp"]) * int(share[c["index"]]) / 100.0)))
			var before: int = c["count"]
			c["total_hp"] = int(c["total_hp"]) + amount
			c["count"] = int(ceil(float(c["total_hp"]) / float(c["hp_each"])))
			healed += amount
			if int(c["count"]) > before and int(c["start_count"]) > 1:
				words.append("%d %s" % [int(c["count"]) - before, c["name"]])
		if healed <= 0:
			continue
		if rule == "reanimate":
			log.append("Reanimation protocols: %s." % ("%s stand up again" % ", ".join(words) if not words.is_empty() else "%d health knits back together" % healed))
		else:
			log.append("The %s's wounds close: %d health regained." % [_names(side, "regenerate"), healed])
		var left := {}
		var hp := {}
		var hp_max := {}
		for c in side:
			left[c["index"]] = c["count"] if c["total_hp"] > 0 else 0
			hp[c["index"]] = maxi(0, int(c["total_hp"]))
			hp_max[c["index"]] = c["start_hp"]
		events.append({"t": "heal", "side": side_key, "amount": healed, "left": left, "hp": hp, "hp_max": hp_max, "rule": rule})
	return events


static func _names(side: Array, trait_id: String) -> String:
	var list := _living_with(side, trait_id)
	return String(list[0]["name"]) if not list.is_empty() else "monster"


static func _other(side_key: String) -> String:
	return "defender" if side_key == "attacker" else "attacker"
