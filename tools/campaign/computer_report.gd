extends SceneTree
## Plays the whole campaign between two computer players, chapter after chapter with the
## heroes carried over, and prints how each chapter went, as Markdown: the campaign's
## version of tools/ai_report.gd. Run from the repo root (about five minutes):
##   godot --headless --path . -s res://tools/campaign/computer_report.gd | grep -v "^Godot Engine" > docs/campaign/computer-report.md
## Options after "--": days=N (a chapter is stopped after this day; default 120),
## levels=normal,normal (the two players' difficulty), seed=N, log (print every turn),
## pairs=sororitas:orks,space_marines:chaos (default: every two different factions, in
## both orders; the faction named first is the campaign's first player), relics=0 (the
## guards hold no relic: the same campaigns without them, to see what the relics change).
##
## The game lets only one of the two players be the computer; the rules allow both, and
## here both are, because no person can be scripted. A chapter that nobody has won by the
## last day is given to the first player, so that the campaign can go on to the next.
##
## A campaign's rows depend only on its two factions, the levels, the seed and the day a
## chapter is stopped: the same campaign gives the same rows alone as in the whole report.

func _initialize() -> void:
	GameData.ensure_loaded()
	Campaign.ensure_loaded()
	var max_days := 120
	var levels := ["normal", "normal"]
	var seed0 := 1
	var chatty := false
	var bare := false
	var every := true
	var pairs: Array = []
	var factions := GameData.faction_ids()
	for a in factions.size():
		for b in factions.size():
			if a != b:
				pairs.append([factions[a], factions[b]])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("days="):
			max_days = int(a.substr(5))
		elif a.begins_with("levels="):
			levels = Array(a.substr(7).split(","))
		elif a.begins_with("seed="):
			seed0 = int(a.substr(5))
		elif a.begins_with("pairs="):
			every = false
			pairs = []
			for s in a.substr(6).split(",", false):
				pairs.append(Array(s.split(":")))
		elif a == "log":
			chatty = true
		elif a == "relics=0":
			bare = true
	var t0 := Time.get_ticks_msec()
	var chapters: Array = Campaign.data["chapters"]
	var which := "once for every two different factions in each order" if every else "in the campaigns asked for"
	print("# The campaign played by the computer")
	print("")
	print("Made by `tools/campaign/computer_report.gd`. Two computer players (%s against %s, seed %d) play the whole campaign, chapter after chapter with their heroes carried over, %s. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day %d. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says \"no\" under Ended." % [levels[0], levels[1], seed0, which, max_days])
	print("")
	print("The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.")
	print("")
	print("Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls, sites and relics are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops. Relics are those the player's campaign hero wears when the chapter stops, which go with it into the next; in brackets, how many of the relics that the map's guards held were taken in the chapter, by either player.")
	print("")
	if bare:
		print("**Run with relics=0: the guards of these maps hold no relic here.** This is the campaign without them, for comparing, not the game as it is.")
		print("")
	print("| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites | Relics |")
	print("|---|---|---|---|---|---|---|---|---|---|")
	var ended: Array = []
	var objectives: Array = []
	var shut: Array = []          # per chapter: campaigns in which the way was never open
	var relics_held: Array = []   # per chapter: relics that the maps' guards held, all campaigns together
	var relics_taken: Array = []  # per chapter: how many of them were taken
	for i in chapters.size():
		ended.append(0)
		objectives.append(0)
		shut.append(0)
		relics_held.append(0)
		relics_taken.append(0)
	var with_objective := 0
	var slowest := 0
	var unended := 0
	var unended_shut := 0
	var ended_shut := 0
	var chapters_won := {}        # faction id -> chapters won
	var chapters_played := {}     # faction id -> chapters played
	var campaigns_won := {}       # faction id -> campaigns won: the last chapter decides
	var undecided := 0
	for f in factions:
		chapters_won[f] = 0
		chapters_played[f] = 0
		campaigns_won[f] = 0
	for pair in pairs:
		var names: Array = [GameData.factions[pair[0]]["name"], GameData.factions[pair[1]]["name"]]
		# The computer keeps the forecasts it has made, for every game in the process, and
		# a forecast depends on the battle that first asked for it. Emptied here, so that
		# a campaign's rows are the same alone as in the whole report.
		AIPlayer.forget_forecasts()
		var gs := Campaign.start([{"name": names[0], "faction": pair[0], "ai": levels[0]}, {"name": names[1], "faction": pair[1], "ai": levels[1]}], seed0)
		for chapter in chapters.size():
			if bare:
				for o in gs.data["objects"]:
					o.erase("artifact")
			var c: Dictionary = gs.data["campaign"]
			var done_day := -1
			var open_day := 0 if _way_open(gs) else -1
			var held: int = gs.data["objects"].filter(func(o): return o.has("artifact")).size()
			while not gs.is_game_over() and int(gs.data["day"]) <= max_days:
				var t1 := Time.get_ticks_msec()
				var who := gs.current_index()
				var ai := AIPlayer.play_turn(gs)
				slowest = maxi(slowest, Time.get_ticks_msec() - t1)
				if chatty:
					print("D%d %s: %s" % [gs.data["day"], gs.player(who)["name"], " ".join(ai.log)])
				if open_day < 0 and _way_open(gs):
					open_day = int(gs.data["day"])
				if done_day < 0 and bool(c["objective"]["done"]):
					done_day = int(gs.data["day"])
				if not gs.is_game_over():
					gs.end_turn()
					if done_day < 0 and bool(c["objective"]["done"]):
						done_day = int(gs.data["day"])
			var w: int = int(gs.data["winner"])
			var lv: Array = []
			var sites: Array = []
			var worn: Array = []
			for cp in 2:
				var seat := Campaign.seat_of(c, cp)
				var hero = gs.hero_by_id(int(c["hero_ids"][seat]))
				lv.append("%d%s" % [int(hero["level"]), " (Spawn)" if String(hero["class_id"]) == "chaos_spawn" else ""])
				sites.append(str(gs.data["objects"].filter(func(o): return int(o.get("owner", -1)) == seat).size()))
				worn.append(str(hero.get("artifacts", {}).size()))
			var taken: int = held - gs.data["objects"].filter(func(o): return o.has("artifact")).size()
			relics_held[chapter] += held
			relics_taken[chapter] += taken
			var ch := Campaign.chapter_def(c)
			var told := "none in this chapter"
			if not ch.get("objective", {}).is_empty():
				with_objective += 1
				told = "nobody"
				if bool(c["objective"]["done"]):
					objectives[chapter] += 1
					told = "%s, day %d" % [names[Campaign.cp_of(c, int(c["objective"]["by"]))], done_day]
			var way := "from the start" if open_day == 0 else ("day %d" % open_day if open_day > 0 else "never")
			if open_day < 0:
				shut[chapter] += 1
			for f in pair:
				chapters_played[f] = int(chapters_played.get(f, 0)) + 1
			if w >= 0:
				ended[chapter] += 1
				if open_day < 0:
					ended_shut += 1
				var victor: String = pair[Campaign.cp_of(c, w)]
				chapters_won[victor] = int(chapters_won.get(victor, 0)) + 1
				if chapter + 1 == chapters.size():
					campaigns_won[victor] = int(campaigns_won.get(victor, 0)) + 1
			else:
				unended += 1
				if open_day < 0:
					unended_shut += 1
				if chapter + 1 == chapters.size():
					undecided += 1
			var falls := "%d, %d" % [int(c["players"][0]["deaths"]), int(c["players"][1]["deaths"])]
			print("| %s, %s | %d %s | %s | %s | %s | %s | %s | %s | %s | %s (%d of %d) |" % [names[0], names[1], chapter + 1, ch["title"],
				("day %d" % int(gs.data["day"])) if w >= 0 else "no",
				names[Campaign.cp_of(c, w)] if w >= 0 else "nobody",
				way, told, ", ".join(lv), falls, ", ".join(sites), ", ".join(worn), taken, held])
			Campaign.chapter_finished(gs, w if w >= 0 else Campaign.seat_of(c, 0))
			if chapter + 1 < chapters.size():
				gs = Campaign.next_chapter(c, seed0 + chapter + 1)
	print("")
	var total := 0
	var reached := 0
	var by_chapter: Array = []
	var shut_by_chapter: Array = []
	for i in chapters.size():
		total += int(ended[i])
		reached += int(objectives[i])
		by_chapter.append("%d %s %d" % [i + 1, chapters[i]["title"], ended[i]])
		shut_by_chapter.append("%d %s %d" % [i + 1, chapters[i]["title"], shut[i]])
	var many := "" if pairs.size() == 1 else "s"
	print("%d campaign%s, %d chapters: %d ended by day %d. How many of the %d campaign%s ended each chapter: %s." % [pairs.size(), many, pairs.size() * chapters.size(), total, max_days, pairs.size(), many, ", ".join(by_chapter)])
	print("")
	print("A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in %d of the %d chapters that did not end and in %d of the %d that ended. By chapter, the campaigns in which it was so: %s." % [unended_shut, unended, ended_shut, total, ", ".join(shut_by_chapter)])
	print("")
	var won_text: Array = []
	var crowned: Array = []
	for f in factions:
		if int(chapters_played[f]) > 0:
			won_text.append("%s %d of %d" % [GameData.factions[f]["name"], chapters_won[f], chapters_played[f]])
			crowned.append("%s %d" % [GameData.factions[f]["name"], campaigns_won[f]])
	print("Chapters won: %s. Campaigns won, which is the last chapter won: %s; %d undecided." % [", ".join(won_text), ", ".join(crowned), undecided])
	print("")
	print("The story objective was completed in %d of the %d chapters played that have one." % [reached, with_objective])
	print("")
	var all_held := 0
	var all_taken := 0
	var taken_by_chapter: Array = []
	for i in chapters.size():
		all_held += int(relics_held[i])
		all_taken += int(relics_taken[i])
		taken_by_chapter.append("%d %s %d of %d" % [i + 1, chapters[i]["title"], relics_taken[i], relics_held[i]])
	print("Relics: the guards of these maps held %d, and the computers took %d of them. By chapter: %s. The computer gives a relic no worth of its own: it fights such a guard when the guard's other loot is worth the fight." % [all_held, all_taken, ", ".join(taken_by_chapter)])
	print("")
	print("Slowest single turn: %d ms. Whole report: %d s." % [slowest, (Time.get_ticks_msec() - t0) / 1000])
	quit(0)


## True when a hero could walk from one stronghold to the other and fight no guard on the
## way: some way between them crosses no place whose guards still stand. Places without
## guards end a march but do not close a way.
func _way_open(gs: GameState) -> bool:
	var towns: Array = gs.data["towns"]
	if towns.size() < 2:
		return true
	var from: Vector2i = towns[0]["pos"]
	var to: Vector2i = towns[1]["pos"]
	var guarded := {}
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"]:
			guarded[o["pos"]] = true
	var seen := {from: true}
	var frontier: Array = [from]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_back()
		if cur == to:
			return true
		for n in Hex.neighbors(cur):
			if seen.has(n) or gs.move_cost(n) < 0 or guarded.has(n):
				continue
			seen[n] = true
			frontier.append(n)
	return false
