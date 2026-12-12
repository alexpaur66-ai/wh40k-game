extends SceneTree
## How hard each guard on The Ember Reach is (decision 0023): the share of quick battles a
## faction's first hero class wins with the hero alive, attacking it at four moments of a
## game. godot --headless --path . -s res://tools/neutral_report.gd | grep -v "^Godot Engine" > docs/neutral-report.md
## Options: "-- n=40" fights per cell, "only=plague_rift" one guard, "played" adds the
## same fights played on the battlefield by the battle AI (slower), "weeks=4" the guards
## as they stand after that many weeks of growth, "risen=1" the boss lairs as their
## bosses come back after that many falls (data/neutrals.json "rise"), "late" adds a
## Week 10 column (level 12, 45,000 of tiers 1-4), when a boss beaten in week 5 or 6
## has risen. The last table is the roaming bands the lairs send out (decision 0049).

const STAGES := [
	{"name": "Day 1", "level": 1, "budget": 0.0, "tiers": []},
	{"name": "Week 2", "level": 3, "budget": 6000.0, "tiers": [1, 2]},
	{"name": "Week 4", "level": 6, "budget": 14000.0, "tiers": [1, 2, 3]},
	{"name": "Week 5", "level": 8, "budget": 20000.0, "tiers": [1, 2, 3, 4]},
	{"name": "Week 7", "level": 10, "budget": 30000.0, "tiers": [1, 2, 3, 4]},
]
const LATE := {"name": "Week 10", "level": 12, "budget": 45000.0, "tiers": [1, 2, 3, 4]}

var n := 40
var only := ""
var played := false
var weeks := 0
var risen := 0
var stages: Array = STAGES.duplicate()


func _initialize() -> void:
	GameData.ensure_loaded()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		elif a.begins_with("only="):
			only = a.substr(5)
		elif a == "played":
			played = true
		elif a.begins_with("weeks="):
			weeks = int(a.substr(6))
		elif a.begins_with("risen="):
			risen = int(a.substr(6))
		elif a == "late":
			stages.append(LATE)
	var map := GameData.load_map("ember_reach")
	var out: Array = []
	out.append("# Neutral guards report")
	out.append("")
	out.append("How hard each guard on %s is. Each cell is the share of %d quick battles%s that a faction's first hero class wins with the hero alive, attacking those guards with a typical build (Balance.typical_hero) and an army of the faction's first-choice units: Day 1 = the starting army at level 1; Week 2 = level 3, the starting army plus 6,000 of tiers 1-2; Week 4 = level 6, 14,000 of tiers 1-3; Week 5 = level 8, 20,000 of tiers 1-4; Week 7 = level 10, 30,000 of tiers 1-4%s. Made by `tools/neutral_report.gd`." % [map["name"], n,
		" (and, after the slash, the same battles played on the battlefield by the battle AI)" if played else "",
		"; Week 10 = level 12, 45,000 of tiers 1-4" if stages.size() > STAGES.size() else ""])
	out.append("")
	if risen > 0:
		out.append_array(_table(map, weeks, risen))
	else:
		out.append("## As the map places them")
		out.append("")
		out.append("The guards grow every week (data/neutrals.json \"growth\")%s." % (": these are as they stand after %d weeks of it" % weeks if weeks > 0 else ""))
		out.append("")
		out.append_array(_table(map, weeks, 0))
		if only == "" or bool(GameData.object_def(only).get("boss", false)):
			var grown := maxi(weeks, 4)
			out.append("")
			out.append("## Boss lairs whose boss has risen once")
			out.append("")
			out.append("A beaten boss rises again %d weeks later (data/neutrals.json \"rise\"): its host as it fell, here after %d weeks of growth, each escort stack %d%% larger, the boss %d%% stronger in health and damage. A boss beaten in week 5 rises in week 9." % [int(GameData.neutrals["rise"]["weeks"]), grown, int(GameData.neutrals["rise"]["host_pct"]), int(GameData.neutrals["rise"]["boss_pct"])])
			out.append("")
			out.append_array(_table(map, grown, 1))
		if only == "":
			out.append("")
			out.append_array(_bands(map))
	print("\n".join(out))
	quit(0)


## One table: every guarded place (only the boss lairs when `times_risen` > 0), its guards
## after `grown_weeks` weeks of growth and `times_risen` rises, and the share won.
func _table(map: Dictionary, grown_weeks: int, times_risen: int) -> Array:
	var out: Array = []
	var head := "| Guarded place | Guards | XP |"
	var line := "|---|---|---|"
	for f in GameData.faction_ids():
		for st in stages:
			head += " %s %s |" % [_short(f), st["name"]]
			line += "---|"
	out.append(head)
	out.append(line)
	var rise: Dictionary = GameData.neutrals["rise"]
	var seen := {}
	for o in map["objects"]:
		if not o.has("guards") or seen.has(o["type"]) or (only != "" and o["type"] != only):
			continue
		if times_risen > 0 and not bool(GameData.object_def(o["type"]).get("boss", false)):
			continue
		seen[o["type"]] = true
		var guards: Array = []
		var xp := 0
		for g in o["guards"]:
			var count := int(g[1])
			var st := {"unit": g[0]}
			if GameData.is_boss(String(g[0])):
				if times_risen > 0:
					st["hp_pct"] = times_risen * int(rise["boss_pct"])
					st["dmg_pct"] = st["hp_pct"]
			else:
				for _w in mini(grown_weeks, int(GameData.neutrals["growth"]["weeks"])):
					count += maxi(1, int(round(count * int(GameData.neutrals["growth"]["pct"]) / 100.0)))
				for _r in times_risen:
					count = maxi(count + 1, int(round(count * (100 + int(rise["host_pct"])) / 100.0)))
			st["count"] = count
			guards.append(st)
			xp += count * int(GameData.unit(g[0])["xp"])
		var words: Array = []
		for g in guards:
			words.append("%d %s" % [g["count"], GameData.unit(g["unit"])["name"]])
		var row := "| %s | %s | %d |" % [GameData.object_def(o["type"])["name"], ", ".join(words), xp]
		for f in GameData.faction_ids():
			for st in stages:
				row += " %s |" % _cell(f, st, guards)
		out.append(row)
	return out


## Roaming bands (decision 0049): the band each lair that breeds them sends out, as it
## leaves in week 2 (its lair grown one week) and in week 5 (grown four weeks, had the lair
## kept all its guards till then), against the same heroes. A band does not fight an army
## worth `flee_ratio` times its own: the cell says "flees" (or "joins": a plague band and a
## Chaos army). A band hunts a hero whose share here is `strike_win` or less.
func _bands(map: Dictionary) -> Array:
	var cfg := Bands.cfg()
	var out: Array = []
	out.append("## Roaming bands")
	out.append("")
	out.append("On the skirmish maps every lair that is not a monster lord's sends out a band from week %d (data/neutrals.json \"bands\", decision 0049): %d%% of each guard stack. These are the bands of this map's lairs as they leave in week 2 (the lair grown one week) and in week 5 (grown four weeks, had the lair kept its guards till then), against the same heroes. \"flees\" means the army, its hero counted, is worth %s times the band or more, so the band will not fight (\"joins\": a plague band offers itself to Chaos). A band hunts a hero whose share here is %d%% or less, and falls upon them as their turn begins." % [
		int(cfg["from_week"]), int(cfg["share_pct"]), str(cfg["flee_ratio"]), int(round(float(cfg["strike_win"]) * 100.0))])
	out.append("")
	var head := "| Band | Leaves | Guards | Worth |"
	var line := "|---|---|---|---|"
	for f in GameData.faction_ids():
		for st in stages:
			head += " %s %s |" % [_short(f), st["name"]]
			line += "---|"
	out.append(head)
	out.append(line)
	var seen := {}
	for o in map["objects"]:
		if not o.has("guards") or seen.has(o["type"]) or not Bands.breeds(o):
			continue
		seen[o["type"]] = true
		var fam := ""
		for g in o["guards"]:
			fam = String(GameData.unit(g[0]).get("family", fam))
		for leaves in [2, 5]:
			var band: Array = []
			for g in o["guards"]:
				var count := int(g[1])
				for _w in mini(leaves - 1, int(GameData.neutrals["growth"]["weeks"])):
					count += maxi(1, int(round(count * int(GameData.neutrals["growth"]["pct"]) / 100.0)))
				var go := int(floor(count * int(cfg["share_pct"]) / 100.0))
				if go > 0:
					band.append({"unit": g[0], "count": go})
			var words: Array = []
			for g in band:
				words.append("%d %s" % [g["count"], GameData.unit(g["unit"])["name"]])
			var worth := Bands.worth(band)
			var bname := String(GameData.family(fam).get("band", "band"))
			var row := "| %s of the %s | week %d | %s | %d |" % [bname.left(1).to_upper() + bname.substr(1),
				GameData.object_def(o["type"])["name"], leaves, ", ".join(words), int(worth)]
			for f in GameData.faction_ids():
				for st in stages:
					var b := _battle(f, st, band, 0)
					var hero: Dictionary = b["attacker"]["hero"]
					if Bands.force(hero) >= float(cfg["flee_ratio"]) * worth:
						row += " %s |" % ("joins" if cfg.get("join", {}).get(fam, []).has(f) else "flees")
					else:
						row += " %s |" % _cell(f, st, band)
			out.append(row)
	return out


func _cell(faction: String, stage: Dictionary, guards: Array) -> String:
	var won := 0
	var won_played := 0
	for i in n:
		var b := _battle(faction, stage, guards, i)
		var r := AutoResolver.new().resolve_now(b)
		if r["winner"] == "attacker" and r["attacker"]["hero_alive"]:
			won += 1
		if played:
			var p := TacticalResolver.new().resolve_now(_battle(faction, stage, guards, i))
			if p["winner"] == "attacker" and p["attacker"]["hero_alive"]:
				won_played += 1
	var text := "%d%%" % int(100.0 * won / n)
	if played:
		text += " / %d%%" % int(100.0 * won_played / n)
	return text


func _battle(faction: String, stage: Dictionary, guards: Array, seed: int) -> Dictionary:
	var cls: String = GameData.factions[faction]["hero_classes"][0]
	var hero := Balance.typical_hero(cls, int(stage["level"]))
	var army := GameState.starting_army(faction)
	if float(stage["budget"]) > 0.0:
		for s in Balance.army(faction, float(stage["budget"]), stage["tiers"]):
			var added := false
			for w in army:
				if w["unit"] == s["unit"]:
					w["count"] += s["count"]
					added = true
			if not added:
				army.append(s)
	hero["army"] = army.duplicate(true)
	return {
		"context": "lair", "seed": 1000 + seed, "attacker_hero_id": 0,
		"attacker": {"player": 0, "hero": hero, "stacks": army, "defense_bonus": 0, "subfaction": ""},
		"defender": {"player": -1, "hero": null, "stacks": guards.duplicate(true), "defense_bonus": 0},
	}


func _short(f: String) -> String:
	return {"sororitas": "Sor", "space_marines": "SM", "orks": "Ork", "chaos": "CSM"}.get(f, f)
