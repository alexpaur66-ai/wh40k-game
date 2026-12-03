extends SceneTree
## How hard the guarded places of each campaign map are for each faction's campaign hero.
## Run from the repo root:
##   godot --headless --path . -s res://tools/campaign/guard_report.gd | grep -v "^Godot Engine" > docs/campaign/guard-report.md
## Add "-- chapter=N" for one chapter. Use it when setting guards in tools/campaign/make_maps.py.
##
## Four armies are tried against every kind of guarded place on the map:
##   "escort": the hero as the chapter begins (level = the previous chapter's cap) with the starting escort;
##   "+ week 1": the same hero with the first week's recruits of both tier 1 units and the first tier 2 unit;
##   "+ week 2": two levels up, with a second week of those and one week of the first tier 3 unit;
##   "+ week 3": three levels up, with a third week of those, a second of tier 3 and one of the first tier 4 unit.
## Each cell reads "wins% / army lost% / hero falls%". The army lost is counted by what the
## troops cost, not by heads: a faction of cheap troops loses many heads for little worth.
## When the hero falls the whole army counts as lost, because its survivors scatter.

const SIMS := 60


func _initialize() -> void:
	GameData.ensure_loaded()
	Campaign.ensure_loaded()
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("chapter="):
			only = int(a.trim_prefix("chapter=")) - 1
	var factions := GameData.faction_ids()
	print("# Campaign guard report\n")
	print("Made by `tools/campaign/guard_report.gd`. For every guarded place on each campaign map, how the campaign hero of each faction fares against it with four armies:\n")
	print("- **escort**: the hero as the chapter begins, with the starting escort (worth the same Requisition for every faction);")
	print("- **+ week 1**: the same, plus the first week's recruits of both tier 1 units and the first tier 2 unit;")
	print("- **+ week 2**: two levels higher, with a second week of those and one week of the first tier 3 unit;")
	print("- **+ week 3**: three levels higher, with a third week of those, a second week of tier 3 and one week of the first tier 4 unit.\n")
	print("Each cell reads: battles won %% / army lost %% / hero falls %%, over %d quick battles. The army lost is counted by what the troops cost in Requisition, not by heads, so that factions with cheap and with costly troops can be compared. A battle in which the hero falls counts as the whole army lost, even if it is won: the survivors scatter without a commander.\n" % SIMS)
	for ci in Campaign.chapter_count():
		if only >= 0 and ci != only:
			continue
		var ch: Dictionary = Campaign.data["chapters"][ci]
		var start_level := 1 if ci == 0 else int(Campaign.data["chapters"][ci - 1].get("level_cap", 1))
		print("## Chapter %d: %s (heroes start at level %d)\n" % [ci + 1, ch["title"], start_level])
		var header := "| Guarded place | Army |"
		var rule := "|---|---|"
		for f in factions:
			header += " %s |" % GameData.factions[f]["name"]
			rule += "---|"
		print(header)
		print(rule)
		var rows := {}
		var order: Array = []
		for fi in factions.size():
			var f: String = factions[fi]
			var foe: String = factions[(fi + 1) % factions.size()]
			var c := {"version": 1, "chapter": ci, "players": [], "results": [], "counters": {}}
			for fac in [f, foe]:
				var fd: Dictionary = Campaign.data["factions"][fac]
				c["players"].append({"name": fac, "faction": fac, "subfaction": GameData.subfaction_ids(fac)[0], "hero_name": fd["hero_name"], "hero_short": fd["hero_short"],
					"hero": {}, "legends": [], "deaths": 0, "wins": 0, "journal": []})
			var gs := Campaign._start_chapter(c, 77 + fi)
			var seat := Campaign.seat_of(c, 0)
			var hero: Dictionary = gs.hero_by_id(int(c["hero_ids"][seat]))
			gs.data["level_cap"] = 0
			GameData.chaos_boons["spawn_chance_pct"] = 0
			_raise(gs, hero, start_level)
			var units: Array = GameData.factions[f]["units"]
			var other_t1: String = GameData.factions[f]["alt_units"][0]   # the Muster Hall recruits both
			# [army, hero] for each of the four stages.
			var stages: Array = []
			var army: Array = hero["army"].duplicate(true)
			stages.append([army.duplicate(true), hero.duplicate(true)])
			for unit_id in [units[0], other_t1, units[1]]:
				gs.add_stack(army, unit_id, int(GameData.unit(unit_id)["growth"]))
			stages.append([army.duplicate(true), hero.duplicate(true)])
			for unit_id in [units[0], other_t1, units[1], units[2]]:
				gs.add_stack(army, unit_id, int(GameData.unit(unit_id)["growth"]))
			var grown: Dictionary = hero.duplicate(true)
			_raise(gs, grown, start_level + 2)
			stages.append([army.duplicate(true), grown])
			for unit_id in [units[0], other_t1, units[1], units[2], units[3]]:
				gs.add_stack(army, unit_id, int(GameData.unit(unit_id)["growth"]))
			var veteran: Dictionary = grown.duplicate(true)
			_raise(gs, veteran, start_level + 3)
			stages.append([army.duplicate(true), veteran])
			for o in gs.data["objects"]:
				if not o.has("guards") or o["guards"].is_empty():
					continue
				var key := "%s %s" % [o["type"], str(o["guards"])]
				if not rows.has(key):
					var parts: Array = []
					for g in o["guards"]:
						parts.append("%d %s" % [g["count"], GameData.unit(g["unit"])["name"]])
					rows[key] = {"name": "%s (%s)" % [GameData.object_def(o["type"])["name"], ", ".join(parts)], "cells": {}}
					order.append(key)
				if rows[key]["cells"].has(f):
					continue
				var cells: Array = []
				for st in stages:
					var h: Dictionary = st[1].duplicate(true)
					h["army"] = st[0].duplicate(true)
					cells.append(_cell(gs, h, o))
				rows[key]["cells"][f] = cells
		var labels := ["escort", "+ week 1", "+ week 2", "+ week 3"]
		for key in order:
			for si in labels.size():
				var line := "| %s | %s |" % [rows[key]["name"] if si == 0 else "", labels[si]]
				for f in factions:
					line += " %s |" % rows[key]["cells"].get(f, ["", "", "", ""])[si]
				print(line)
		print("")
	quit(0)


func _raise(gs: GameState, hero: Dictionary, level: int) -> void:
	if int(hero["level"]) < level:
		gs.grant_xp(hero, HeroStats.xp_for_level(level) - int(hero["xp"]))
	while hero["pending_levels"] > 0 and not hero["offer"].is_empty():
		gs.choose_skill(hero, 0)


func _cell(gs: GameState, hero: Dictionary, obj: Dictionary) -> String:
	var battle := gs._lair_battle(hero, obj, true)
	var resolver := AutoResolver.new()
	var start := _worth(battle["attacker"]["stacks"])
	var win := 0
	var falls := 0
	var lost := 0.0
	for i in SIMS:
		var b := battle.duplicate(true)
		b["seed"] = hash([11, i])
		var r := resolver.resolve_now(b)
		if r["winner"] == "attacker":
			win += 1
		if not r["attacker"]["hero_alive"]:
			falls += 1
			lost += 1.0  # the survivors scatter
		else:
			lost += 1.0 - float(_worth(r["attacker"]["stacks"])) / float(maxi(start, 1))
	var n := float(SIMS)
	return "%d / %d / %d" % [roundi(win / n * 100.0), roundi(lost / n * 100.0), roundi(falls / n * 100.0)]


## What an army cost to recruit, in Requisition.
func _worth(stacks: Array) -> int:
	var total := 0
	for st in stacks:
		total += int(st["count"]) * int(GameData.unit(st["unit"])["cost"].get("req", 0))
	return total
