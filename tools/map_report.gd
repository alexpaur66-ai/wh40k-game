extends SceneTree
## Plays whole games between computer players on every skirmish map and prints how long
## they last, as Markdown (decision 0029):
##   godot --headless --path . -s res://tools/map_report.gd | grep -v "^Godot Engine" > docs/map-report.md
## Options after "--": games=N per map and line-up (default 4), days=N cap (default 150),
## maps=ash_crossing,four_spires (default: GameData.SKIRMISH_MAPS), level=normal, seed=N,
## part=K/N to play only every N-th game from the K-th (for parallel processes; the rows
## are the same as in a whole run), and any setting of data/ai.json's "defaults" or
## "values" to try a value, e.g. ai.retreat_min_level=5 or val.scout_town=9000, or of
## data/neutrals.json "bands", e.g. bands.raid_days=14 (decision 0049). "log"
## prints every turn (each hero's goals and fights) for looking at one game closely, e.g.
## -- maps=sundered_bastions games=1 log.
## Four-seat maps are played two against two and everyone alone.
## Under each map, what the roaming bands did in its games (decision 0049).

func _initialize() -> void:
	GameData.ensure_loaded()
	var games := 4
	var max_days := 150
	var maps: Array = GameData.SKIRMISH_MAPS.duplicate()
	var lvl := "normal"
	var seed0 := 1
	var part := 0
	var parts := 1
	var chatty := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("games="):
			games = int(a.substr(6))
		elif a.begins_with("days="):
			max_days = int(a.substr(5))
		elif a.begins_with("maps="):
			maps = Array(a.substr(5).split(","))
		elif a.begins_with("level="):
			lvl = a.substr(6)
		elif a.begins_with("seed="):
			seed0 = int(a.substr(5))
		elif a == "log":
			chatty = true
		elif a.begins_with("part="):
			var kn := a.substr(5).split("/")
			part = int(kn[0])
			parts = maxi(1, int(kn[1]))
		elif a.begins_with("val.") and "=" in a:
			var kv2 := a.substr(4).split("=")
			AIPlayer.config()["values"][kv2[0]] = str_to_var(kv2[1])
			print("<!-- tried value %s = %s -->" % [kv2[0], kv2[1]])
		elif a.begins_with("ai.") and "=" in a:
			var kv := a.substr(3).split("=")
			AIPlayer.config()["defaults"][kv[0]] = str_to_var(kv[1])
			print("<!-- tried %s = %s -->" % [kv[0], kv[1]])
		elif a.begins_with("bands.") and "=" in a:
			var kv3 := a.substr(6).split("=")
			GameData.neutrals["bands"][kv3[0]] = str_to_var(kv3[1])
			print("<!-- tried bands %s = %s -->" % [kv3[0], kv3[1]])
	var factions := GameData.faction_ids()
	var t0 := Time.get_ticks_msec()
	print("# Skirmish maps report")
	print("")
	print("Whole games between computer players (%s) on each skirmish map, %d per line-up, stopped at day %d. Factions take turns in the seats. Made by `tools/map_report.gd`." % [lvl, games, max_days])
	print("")
	var summary: Array = []
	for map_id in maps:
		var m := GameData.load_map(map_id)
		var seats := GameData.map_seats(m)
		var lineups: Array = [[0, 1]] if seats == 2 else [[100, 100, 101, 101], [0, 1, 2, 3]]
		for teams in lineups:
			var label := "one against one" if seats == 2 else ("two against two" if teams[0] == teams[1] else "everyone alone")
			print("## %s (%s, %dx%d), %s" % [m["name"], String(m.get("size", "medium")), int(m["width"]), int(m["height"]), label])
			print("")
			print("| Factions | Winner | Day | Top hero level | Top dwelling tier | Strongholds at the end | Neutral strongholds taken | Battles | Slowest turn |")
			print("|---|---|---|---|---|---|---|---|---|")
			var days: Array = []
			var unfinished := 0
			var played := 0
			var bands := {"out": 0, "strikes": 0, "raids": 0, "gone": 0, "retaken": 0}
			for g in games:
				if g % parts != part:
					continue
				played += 1
				var seed := seed0 + g * 7919 + hash(map_id) % 1000
				var setups: Array = []
				for i in seats:
					setups.append({"name": "P%d" % (i + 1), "faction": factions[(g + i) % factions.size()], "ai": lvl, "seat": i, "team": teams[i]})
				AIPlayer.forget_forecasts()   # so a game's row does not depend on the games before it
				var gs := GameState.new_game(map_id, setups, seed)
				var neutral_ids: Array = gs.towns_of(-1).map(func(t): return int(t["id"]))
				var worst := 0
				var band_ids := {}
				while not gs.is_game_over() and int(gs.data["day"]) <= max_days:
					var t1 := Time.get_ticks_msec()
					var who := gs.current_index()
					var before_ids: Array = gs.data.get("bands", []).map(func(b): return int(b["id"]))
					var ai := AIPlayer.play_turn(gs)
					worst = maxi(worst, Time.get_ticks_msec() - t1)
					var after_ids: Array = gs.data.get("bands", []).map(func(b): return int(b["id"]))
					bands["gone"] += before_ids.filter(func(id): return not after_ids.has(id)).size()
					if chatty:
						print("D%d P%d: %s" % [int(gs.data["day"]), who + 1, " ".join(ai.log)])
					if not gs.is_game_over():
						var day_before := int(gs.data["day"])
						gs.end_turn()
						if int(gs.data["day"]) != day_before:
							# Roaming bands (decision 0049): what the morning's marches did.
							for b in gs.data.get("bands", []):
								if not band_ids.has(int(b["id"])):
									band_ids[int(b["id"])] = true
									bands["out"] += 1
								if int(b.get("strike", -1)) >= 0:
									bands["strikes"] += 1
								if int(b.get("raided", -1)) == int(gs.data["day"]):
									bands["raids"] += 1
				for o in gs.data["objects"]:
					bands["retaken"] += int(o.get("retaken", 0))
				var winner := "none"
				if gs.is_game_over():
					days.append(int(gs.data["day"]))
					winner = " and ".join(gs.data.get("winners", [gs.data["winner"]]).map(func(w): return "P%d" % (int(w) + 1)))
				else:
					unfinished += 1
				var top_level := 0
				for h in gs.data["heroes"]:
					top_level = maxi(top_level, int(h["level"]))
				var top_tier := 0
				for t in gs.data["towns"]:
					for bid in t["buildings"]:
						top_tier = maxi(top_tier, int(GameData.building(bid).get("tier", 0)))
				var held: Array = []
				for i in seats:
					held.append(str(gs.towns_of(i).size()))
				var taken := 0
				for t in gs.data["towns"]:
					if neutral_ids.has(int(t["id"])) and int(t["owner"]) >= 0:
						taken += 1
				print("| %s | %s | %d | %d | %d | %s | %d of %d | %d | %d ms |" % [
					" / ".join(setups.map(func(s): return String(GameData.factions[s["faction"]]["name"]))), winner, int(gs.data["day"]),
					top_level, top_tier, " / ".join(held), taken, neutral_ids.size(), int(gs.data["battles"]), worst])
			var avg := 0.0
			for d in days:
				avg += d
			var line := "%s, %s: %d of %d decided" % [m["name"], label, days.size(), played]
			if not days.is_empty():
				line += ", on day %d on average (%d to %d)" % [int(round(avg / days.size())), days.min(), days.max()]
			if unfinished > 0:
				line += ", %d still going at day %d" % [unfinished, max_days]
			print("")
			print(line + ".")
			if int(bands["out"]) > 0:
				print("")
				print("Roaming bands (decision 0049), all %d games together: %d went out, %d fell upon a hero, %d tore down a site's banner, %d were beaten, joined an army or scattered; purged lairs were held again by a new month's guards %d times." % [
					played, bands["out"], bands["strikes"], bands["raids"], bands["gone"], bands["retaken"]])
			print("")
			summary.append(line + ".")
	print("## Summary")
	print("")
	for s in summary:
		print("- " + s)
	print("")
	print("Whole report: %d s." % ((Time.get_ticks_msec() - t0) / 1000))
	quit(0)
