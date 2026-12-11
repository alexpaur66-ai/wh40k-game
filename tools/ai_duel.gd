extends SceneTree
## Measures one difficulty level of the computer player against another: every faction
## pairing, each played twice with the same dice, once with each level in each seat, so
## that neither the seat nor the faction decides the count.
##   godot --headless --path . -s res://tools/ai_duel.gd -- a=hard b=normal
## Options after "--": a=LEVEL b=LEVEL (default hard, normal), games=N per pairing and
## seat (default 1), days=N cap (default 120), seed=N, part=I/N (plays every Nth pairing
## starting at I, to split the work over several processes; add the "RESULT" lines up),
## set=LEVEL.KEY=VALUE or set=values.KEY=VALUE (tries a setting of data/ai.json without
## editing the file; may be given several times), only=FACTION:FACTION and seat=0|1 (one
## pairing, one seat), stats (prints both sides' troops, income and sites at the end of
## days 7, 14, 21 and 28 as "STAT" lines), log (prints every turn).

func _initialize() -> void:
	GameData.ensure_loaded()
	var level_a := "hard"
	var level_b := "normal"
	var games := 1
	var max_days := 120
	var seed0 := 1
	var part := 0
	var parts := 1
	var chatty := false
	var stats := false
	var only := ""
	var only_seat := -1
	var conf := AIPlayer.config()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("a="):
			level_a = arg.substr(2)
		elif arg.begins_with("b="):
			level_b = arg.substr(2)
		elif arg.begins_with("games="):
			games = int(arg.substr(6))
		elif arg.begins_with("days="):
			max_days = int(arg.substr(5))
		elif arg.begins_with("seed="):
			seed0 = int(arg.substr(5))
		elif arg.begins_with("part="):
			var bits := arg.substr(5).split("/")
			part = int(bits[0])
			parts = maxi(1, int(bits[1]))
		elif arg.begins_with("set="):
			var bits := arg.substr(4).split("=")
			var path := bits[0].split(".")
			var where: Dictionary = conf["values"] if path[0] == "values" else conf["levels"][path[0]]
			where[path[1]] = str_to_var(bits[1])
		elif arg.begins_with("only="):
			only = arg.substr(5)
		elif arg.begins_with("seat="):
			only_seat = int(arg.substr(5))
		elif arg == "stats":
			stats = true
		elif arg == "log":
			chatty = true
	var factions := GameData.faction_ids()
	var t0 := Time.get_ticks_msec()
	var wins := {"a": 0, "b": 0, "none": 0}
	var by_faction := {}
	var days: Array = []
	var n := 0
	var pairing := -1
	for fa in factions.size():
		for fb in factions.size():
			pairing += 1
			if pairing % parts != part or (only != "" and only != "%s:%s" % [factions[fa], factions[fb]]):
				continue
			for g in games:
				var seed := seed0 + (pairing * 31 + g) * 7919
				for seat in 2:
					if only_seat >= 0 and seat != only_seat:
						continue
					# seat 0: level a plays first; seat 1: level b plays first, same factions, same dice.
					var lv: Array = [level_a, level_b] if seat == 0 else [level_b, level_a]
					AIPlayer.forget_forecasts()
					var gs := GameState.new_game("ember_reach", [
						{"name": "One", "faction": factions[fa], "ai": lv[0]},
						{"name": "Two", "faction": factions[fb], "ai": lv[1]}], seed)
					while not gs.is_game_over() and gs.data["day"] <= max_days:
						var who := gs.current_index()
						var snap: Array = []
						for i in 2:
							var force := 0.0
							var lead := 0.0
							var home := false
							for h in gs.heroes_of(i):
								var v := AIPlayer.army_value(h["army"])
								force += v
								if v >= lead:
									lead = v
									var t = gs.town_at(h["pos"])
									home = t != null and t["owner"] == i
							for t in gs.towns_of(i):
								force += AIPlayer.army_value(t["garrison"])
							snap.append("%s all %d army %d %s" % [lv[i], int(force), int(lead), "home" if home else "away"])
						var ai := AIPlayer.play_turn(gs)
						if stats and gs.is_game_over():
							print("END day %d: %s took the stronghold of %s" % [gs.data["day"], snap[who], snap[1 - who]])
						if chatty:
							print("D%d %s (%s): %s" % [gs.data["day"], gs.player(who)["name"], lv[who], " ".join(ai.log)])
						if not gs.is_game_over():
							var before: int = gs.data["day"]
							gs.end_turn()
							if stats and int(gs.data["day"]) != before and [7, 14, 21, 28].has(before):
								for i in 2:
									var force := 0.0
									var top := 0
									for h in gs.heroes_of(i):
										force += AIPlayer.army_value(h["army"])
										top = maxi(top, int(h["level"]))
									for t in gs.towns_of(i):
										force += AIPlayer.army_value(t["garrison"])
									print("STAT %d %s force %d income %d sites %d level %d req %d" % [before, lv[i], int(force), int(gs.daily_income(i)["req"]),
										gs.data["objects"].filter(func(o): return o["owner"] == i).size(), top, int(gs.player(i)["res"]["req"])])
					n += 1
					var w: int = gs.data["winner"]
					var key := "none"
					if w >= 0:
						key = "a" if (w == 0) == (seat == 0) else "b"
						days.append(gs.data["day"])
						var a_faction: String = factions[fa] if seat == 0 else factions[fb]
						if key == "a":
							by_faction[a_faction] = int(by_faction.get(a_faction, 0)) + 1
					wins[key] += 1
					print("%s (%s) vs %s (%s): %s, day %d" % [factions[fa], lv[0], factions[fb], lv[1],
						"nobody" if w < 0 else "%s wins" % lv[w], gs.data["day"]])
	var avg := 0.0
	for d in days:
		avg += d
	print("RESULT %s %d, %s %d, undecided %d of %d games; decided games end on day %d on average; %s won as %s; %d s" % [
		level_a, wins["a"], level_b, wins["b"], wins["none"], n, int(round(avg / maxf(1.0, days.size()))),
		level_a, by_faction, (Time.get_ticks_msec() - t0) / 1000])
	quit(0)
