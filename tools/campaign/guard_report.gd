extends SceneTree
## How hard the guarded places of each campaign map are for each faction's campaign hero.
## Run from the repo root:
##   godot --headless --path . -s res://tools/campaign/guard_report.gd | grep -v "^Godot Engine" > docs/campaign/guard-report.md
## Add "-- chapter=N" for one chapter. Use it when setting guards in tools/campaign/make_maps.py.
##
## Three armies are tried against every kind of guarded place on the map:
##   "escort": the hero as the chapter begins (level = the previous chapter's cap) with the starting escort;
##   "+ week 1": the same hero with the first week's tier 1 and tier 2 recruits, which can be bought on day 1;
##   "+ week 2": two levels up, with two weeks of tier 1 and 2 recruits and one week of tier 3.
## Each cell reads "wins% / troops lost% / hero falls%".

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
	print("Made by `tools/campaign/guard_report.gd`. For every guarded place on each campaign map, how the campaign hero of each faction fares against it with three armies:\n")
	print("- **escort**: the hero as the chapter begins, with the starting escort;")
	print("- **+ week 1**: the same, plus the first week's tier 1 and tier 2 recruits, which can be bought on day 1;")
	print("- **+ week 2**: two levels higher, with two weeks of tier 1 and 2 recruits and one week of tier 3.\n")
	print("Each cell reads: battles won %% / troops lost %% / hero falls %%, over %d quick battles.\n" % SIMS)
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
			# [army, hero] for each of the three stages.
			var stages: Array = []
			var army: Array = hero["army"].duplicate(true)
			stages.append([army.duplicate(true), hero.duplicate(true)])
			for tier in 2:
				gs.add_stack(army, units[tier], int(GameData.unit(units[tier])["growth"]))
			stages.append([army.duplicate(true), hero.duplicate(true)])
			for tier in 3:
				gs.add_stack(army, units[tier], int(GameData.unit(units[tier])["growth"]))
			var grown: Dictionary = hero.duplicate(true)
			_raise(gs, grown, start_level + 2)
			stages.append([army.duplicate(true), grown])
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
		var labels := ["escort", "+ week 1", "+ week 2"]
		for key in order:
			for si in labels.size():
				var line := "| %s | %s |" % [rows[key]["name"] if si == 0 else "", labels[si]]
				for f in factions:
					line += " %s |" % rows[key]["cells"].get(f, ["", "", ""])[si]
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
	battle["seed"] = 11
	var f := GameState.battle_forecast(battle, SIMS)
	return "%d / %d / %d" % [roundi(f["win"] * 100.0), roundi(f["losses"] * 100.0), roundi(f["hero_falls"] * 100.0)]
