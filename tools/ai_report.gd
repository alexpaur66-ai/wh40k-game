extends SceneTree
## Plays whole games between computer players and prints how they went, as Markdown.
##   godot --headless --path . -s res://tools/ai_report.gd | grep -v "^Godot Engine" > docs/ai-report.md
## Options after "--": games=N per pairing (default 2), days=N cap (default 150),
## levels=normal,normal (the two players' difficulty), seed=N, log (print every turn).

func _initialize() -> void:
	GameData.ensure_loaded()
	var games := 2
	var max_days := 150
	var levels := ["normal", "normal"]
	var seed0 := 1
	var chatty := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("games="):
			games = int(a.substr(6))
		elif a.begins_with("days="):
			max_days = int(a.substr(5))
		elif a.begins_with("levels="):
			levels = Array(a.substr(7).split(","))
		elif a.begins_with("seed="):
			seed0 = int(a.substr(5))
		elif a == "log":
			chatty = true
	var factions := GameData.faction_ids()
	var t0 := Time.get_ticks_msec()
	print("# Computer player report")
	print("")
	print("Whole games between two computer players on %s, %s against %s, %d per pairing, stopped at day %d. Made by `tools/ai_report.gd`." % [GameData.load_map("ember_reach")["name"], levels[0], levels[1], games, max_days])
	print("")
	print("| Player 1 | Player 2 | Winner | Day | Hero levels | Dwelling tiers | Sites | Battles | Slowest turn |")
	print("|---|---|---|---|---|---|---|---|---|")
	var wins := [0, 0]
	var unfinished := 0
	var days: Array = []
	var by_faction := {}
	var slowest := 0
	var n := 0
	for a in factions.size():
		for b in factions.size():
			for g in games:
				n += 1
				var seed := seed0 + n * 7919
				var gs := GameState.new_game("ember_reach", [
					{"name": "One", "faction": factions[a], "ai": levels[0]},
					{"name": "Two", "faction": factions[b], "ai": levels[1]}], seed)
				var worst := 0
				while not gs.is_game_over() and gs.data["day"] <= max_days:
					var t1 := Time.get_ticks_msec()
					var who := gs.current_index()
					var ai := AIPlayer.play_turn(gs)
					worst = maxi(worst, Time.get_ticks_msec() - t1)
					if chatty:
						print("D%d %s: %s" % [gs.data["day"], gs.player(who)["name"], " ".join(ai.log)])
					if not gs.is_game_over():
						gs.end_turn()
				slowest = maxi(slowest, worst)
				var w: int = gs.data["winner"]
				var who_won := "none"
				if w >= 0:
					wins[w] += 1
					who_won = "Player %d" % (w + 1)
					days.append(gs.data["day"])
					var f: String = gs.player(w)["faction"]
					by_faction[f] = int(by_faction.get(f, 0)) + 1
				else:
					unfinished += 1
				var lv: Array = []
				var tiers: Array = []
				var sites: Array = []
				for i in 2:
					var mine: Array = gs.data["heroes"].filter(func(h): return h["owner"] == i)
					lv.append("/".join(mine.map(func(h): return str(h["level"]))))
					var top := 0
					for t in gs.data["towns"]:
						for bid in t["buildings"]:
							top = maxi(top, int(GameData.building(bid).get("tier", 0)))
					var best := 0
					for t in gs.data["towns"]:
						if t["faction"] == gs.player(i)["faction"]:
							for bid in t["buildings"]:
								best = maxi(best, int(GameData.building(bid).get("tier", 0)))
					tiers.append(str(best))
					sites.append(str(gs.data["objects"].filter(func(o): return o["owner"] == i).size()))
				print("| %s | %s | %s | %d | %s | %s | %s | %d | %d ms |" % [
					GameData.factions[factions[a]]["name"], GameData.factions[factions[b]]["name"], who_won, gs.data["day"],
					" vs ".join(lv), " vs ".join(tiers), " vs ".join(sites), gs.data["battles"], worst])
	print("")
	var avg := 0.0
	for d in days:
		avg += d
	print("%d games: Player 1 won %d, Player 2 won %d, %d unfinished at day %d. A decided game ended on day %d on average. Slowest single turn: %d ms. Whole report: %d s." % [
		n, wins[0], wins[1], unfinished, max_days, int(round(avg / maxf(1.0, days.size()))), slowest, (Time.get_ticks_msec() - t0) / 1000])
	print("")
	print("Wins by faction: " + ", ".join(factions.map(func(f): return "%s %d" % [GameData.factions[f]["name"], int(by_faction.get(f, 0))])) + ".")
	quit(0)
