class_name HeroStats
## Derives a hero's numbers from class, level, permanent bonuses and skills.
## Heroes are plain Dictionaries (see GameState.new_hero) so they save trivially.


## Sums every effect on the hero: skill ranks, Chaos boons and the owner's sub-faction.
static func skill_effects(hero: Dictionary) -> Dictionary:
	GameData.ensure_loaded()
	var total := {}
	for skill_id in hero["skills"]:
		var rank: int = hero["skills"][skill_id]
		if rank <= 0:
			continue
		var effects: Dictionary = GameData.skills[skill_id]["effects"]
		for key in effects:
			total[key] = total.get(key, 0) + effects[key][rank - 1]
	for boon_id in hero.get("boons", []):
		_add(total, GameData.chaos_boons["boons"][boon_id]["effects"])
	var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
	_add(total, GameData.subfaction(cls["faction"], hero.get("subfaction", "")).get("effects", {}))
	_add(total, title(hero).get("effects", {}))
	_add(total, hero.get("campaign_fx", {}))  # Legends and chapter rules, written by Campaign
	return total


## The hero's advanced title (data/titles.json), or {} if no skill pair qualifies yet.
## Highest combined rank wins; ties go to the title listed first.
static func title(hero: Dictionary) -> Dictionary:
	GameData.ensure_loaded()
	var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
	var best := {}
	var best_sum := 0
	for t in GameData.titles.get(cls.get("faction", ""), []):
		var need: int = t.get("min_rank", GameData.title_min_rank)
		var a: int = hero["skills"].get(t["skills"][0], 0)
		var b: int = hero["skills"].get(t["skills"][1], 0)
		if a >= need and b >= need and a + b > best_sum:
			best = t
			best_sum = a + b
	return best


static func _add(total: Dictionary, effects: Dictionary) -> void:
	for key in effects:
		total[key] = total.get(key, 0) + effects[key]


static func compute(hero: Dictionary) -> Dictionary:
	GameData.ensure_loaded()
	var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
	var base: Dictionary = cls["base"]
	var grow: Dictionary = cls["per_level"]
	var lv: int = hero["level"] - 1
	var fx := skill_effects(hero)
	var bonus: Dictionary = hero.get("bonus", {})

	var hp: float = (float(base["hp"]) + grow["hp"] * lv) * (1.0 + fx.get("hero_hp_pct", 0) / 100.0)
	var dmg_mult: float = 1.0 + fx.get("hero_damage_pct", 0) / 100.0
	var dmg_min: float = (float(base["damage"][0]) + grow["damage"] * lv) * dmg_mult
	var dmg_max: float = (float(base["damage"][1]) + grow["damage"] * lv) * dmg_mult
	var psy := 0
	if fx.get("psy_damage", 0) > 0:
		psy = int(fx["psy_damage"] + fx.get("psy_per_level", 0) * hero["level"])

	return {
		"attack": int(base["attack"] + grow["attack"] * lv + fx.get("hero_attack", 0) + bonus.get("attack", 0)),
		"defense": int(base["defense"] + grow["defense"] * lv + fx.get("hero_defense", 0) + bonus.get("defense", 0)),
		"hp": int(round(hp)),
		"damage": [int(round(dmg_min)), int(round(dmg_max))],
		"speed": int(base["speed"]),
		"army_attack": int(fx.get("army_attack", 0)),
		"army_defense": int(fx.get("army_defense", 0)),
		"army_speed": int(fx.get("army_speed", 0)),
		"heal_pct": int(fx.get("heal_pct", 0)),
		"psy_resist_pct": clampi(int(fx.get("psy_resist_pct", 0)), 0, 90),
		"psy_damage": psy,
		"move": int(GameData.world["hero_move"] + fx.get("move", 0)),
		"sight": int(GameData.world["hero_sight"] + fx.get("sight", 0)),
		"income_req": int(fx.get("income_req", 0)),
	}


## Total experience needed to reach `level`.
static func xp_for_level(level: int) -> int:
	GameData.ensure_loaded()
	var table: Array = GameData.xp_table
	if level <= table.size():
		return int(table[maxi(level, 1) - 1])
	var total: float = table[-1]
	var step: float = float(table[-1]) - float(table[-2])
	for _i in level - table.size():
		step *= GameData.xp_growth
		total += step
	return int(total)


static func level_for_xp(xp: int) -> int:
	var level := 1
	while xp_for_level(level + 1) <= xp:
		level += 1
	return level


## A rough single number for "how scary is this army", used for map tooltips.
static func army_strength(stacks: Array) -> int:
	var total := 0.0
	for s in stacks:
		var u: Dictionary = GameData.unit(s["unit"])
		total += s["count"] * u["hp"] * (u["damage"][0] + u["damage"][1]) * 0.5
	return int(total)
