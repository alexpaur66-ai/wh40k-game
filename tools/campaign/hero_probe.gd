extends SceneTree
## What happens when the two campaign heroes meet, and what a Legend changes in it.
## For every pairing of factions the row's hero attacks the column's in quick battles. Both
## stand three levels above the chapter's start, with the chapter's escort, the guard
## report's army of three weeks and every power their skills allow. The Ancient is left
## out of both armies, so that only heroes, troops and effects are compared.
##
##   godot --headless --path . -s res://tools/campaign/hero_probe.gd -- chapter=7 typical=1
##
##   chapter=N     the chapter whose start is used (default 7)
##   typical=1     the class report's typical skills (Balance.typical_hero) in place of the
##                 first skill offered at every level
##   legends=a,b   the row's hero holds these Legends in the second number of each cell
##   relics=1      the row's hero wears, in the second number of each cell, what it found at
##                 every guard that holds a relic, up to this chapter's (RelicKit.dress: the
##                 average of ten possible hauls, the most valuable relic worn in each slot)
##   relics=both   both heroes wear theirs in the second number
##   trim=N        with relics=1: the row's hero leads only N% of its troops in the second
##                 number, to find how many troops the relics make up for
##   mirror=1      also the fights of a faction's hero against its own like (the campaign
##                 itself never has two players of one faction): two equal sides, so that
##                 the second number shows what Legends or relics alone are worth
##   defend=1      the row's hero defends instead of attacking
##   noboons=1     a Chaos Lord's boons are taken away
##   spawn=1       the Chaos Lord has become a Spawn
##   budget=N      armies worth N Requisition in four tiers (Balance.army) in place of the
##                 escort and the recruits
##   sims=N        fights per cell (default 100)
##   show=1        also prints each row's army, its worth, and the hero's skills and boons
##
## Each cell reads, for the row's hero: fights won % without / with the Legends or relics,
## then in brackets the army lost % without / with. A fight in which the hero falls counts
## as the whole army lost. Decision 0013, "Measured again on main" and "Relics with the
## guards", was written from these numbers.

const RelicKit := preload("res://tools/campaign/relic_kit.gd")

var sims := 100
var chapter := 6
var legends: Array = []
var relics := ""            # "": nobody wears any; "1": the row's hero; "both"
var defend := false
var mirror := false
var trim := 100
var typical := false
var noboons := false
var spawn := false
var show := false
var budget := 0.0


func _initialize() -> void:
	GameData.ensure_loaded()
	Campaign.ensure_loaded()
	# No hero turns into a Spawn on the way up: spawn=1 asks for one.
	GameData.chaos_boons["spawn_chance_pct"] = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("chapter="):
			chapter = int(a.trim_prefix("chapter=")) - 1
		elif a.begins_with("legends="):
			legends = Array(a.trim_prefix("legends=").split(",", false))
		elif a.begins_with("relics="):
			relics = a.trim_prefix("relics=")
		elif a.begins_with("sims="):
			sims = int(a.trim_prefix("sims="))
		elif a.begins_with("budget="):
			budget = float(a.trim_prefix("budget="))
		elif a == "defend=1":
			defend = true
		elif a == "mirror=1":
			mirror = true
		elif a.begins_with("trim="):
			trim = int(a.trim_prefix("trim="))
		elif a == "typical=1":
			typical = true
		elif a == "noboons=1":
			noboons = true
		elif a == "spawn=1":
			spawn = true
		elif a == "show=1":
			show = true
	var factions := GameData.faction_ids()
	var start_level := 1 if chapter == 0 else int(Campaign.data["chapters"][chapter - 1].get("level_cap", 1))
	var level := start_level + 3
	print("chapter %d, heroes of level %d; armies: %s; skills: %s%s%s" % [
		chapter + 1, level,
		("worth %d Requisition in four tiers" % int(budget)) if budget > 0.0 else "the escort and three weeks of recruits",
		"the typical build" if typical else "the first offered at every level",
		"; the Chaos Lord has no boons" if noboons else "", "; the Chaos Lord is a Spawn" if spawn else ""])
	var with_what: Array = []
	if not legends.is_empty():
		with_what.append("the Legends %s" % str(legends))
	if relics != "":
		with_what.append("the relics of every guard that holds one up to this chapter (%s; one side of the maps holds %s)" % [
			"both heroes" if relics == "both" else "the row's hero", str(RelicKit.pools_by_chapter().slice(0, chapter + 1))])
	if relics != "" and trim != 100:
		with_what.append("only %d%% of its troops" % trim)
	print("the row's hero %s; each cell: wins %% without / with %s (army lost %% without / with)" % ["defends" if defend else "attacks", " and ".join(with_what) if not with_what.is_empty() else "nothing"])
	print("%-16s" % "hero \\ enemy" + "".join(factions.map(func(f): return " | %-26s" % f)))
	for f in factions:
		var line := "%-16s" % f
		var shown := false
		var kit_shown := false
		for foe in factions:
			if foe == f and not mirror:
				line += " | %-26s" % "-"
				continue
			var cells: Array = []
			for with in [false, true]:
				if with and relics != "":
					# Which relic a guard gives is drawn when it is beaten: the average of several hauls.
					var won := 0.0
					var lost := 0.0
					var worn := 0.0
					var worth := 0.0
					for kit in RelicKit.KITS:
						var dressed := _two_heroes(f, foe, legends, level, kit)
						var r := _fight(dressed, maxi(1, sims / RelicKit.KITS), kit * 1000)
						won += float(r[0])
						lost += float(r[1])
						worn += float(dressed[0]["artifacts"].size())
						worth += float(RelicKit.worth(dressed[0]))
					cells.append([roundi(won / RelicKit.KITS), roundi(lost / RelicKit.KITS)])
					if show and not kit_shown:
						kit_shown = true
						print("  %s wears %.1f relics worth %d on average" % [f, worn / RelicKit.KITS, int(worth / RelicKit.KITS)])
					continue
				var heroes := _two_heroes(f, foe, legends if with else [], level)
				if show and not shown:
					shown = true
					var h: Dictionary = heroes[0]
					print("  %s: army worth %d %s, skills %s, boons %d" % [f, _worth(h["army"]), str(h["army"].map(func(s): return "%d %s" % [int(s["count"]), s["unit"]])), str(h["skills"]), h["boons"].size()])
				cells.append(_fight(heroes, sims, 0))
			line += " | %-26s" % ("%d / %d  (%d / %d)" % [cells[0][0], cells[1][0], cells[0][1], cells[1][1]])
		print(line)
	quit(0)


## The campaign heroes of two factions as a chapter begins, raised to `level` and given
## their armies; the first holds `held`. With `kit` >= 0 the first (with relics=both, each
## of them) wears the relics of haul `kit`. Returns [the first's hero, the second's hero, the game].
func _two_heroes(f: String, foe: String, held: Array, level: int, kit := -1) -> Array:
	var c := {"version": 1, "chapter": chapter, "players": [], "results": [], "counters": {}}
	# The first holds the Legends by its place, not by its faction: with mirror=1 the two are of one faction.
	var sides: Array = [f, foe]
	for i in sides.size():
		var fac: String = sides[i]
		var fd: Dictionary = Campaign.data["factions"][fac]
		c["players"].append({"name": fac, "faction": fac, "subfaction": GameData.subfaction_ids(fac)[0], "hero_name": fd["hero_name"], "hero_short": fd["hero_short"],
			"hero": {}, "legends": held.duplicate() if i == 0 else [], "deaths": 0, "wins": 0, "spawn": false, "journal": []})
	var gs := Campaign._start_chapter(c, 91)
	gs.data["level_cap"] = 0
	var heroes: Array = []
	for cp in 2:
		var hero: Dictionary = gs.hero_by_id(int(c["hero_ids"][Campaign.seat_of(c, cp)]))
		var fac: String = c["players"][cp]["faction"]
		if int(hero["level"]) < level:
			gs.grant_xp(hero, HeroStats.xp_for_level(level) - int(hero["xp"]))
		while hero["pending_levels"] > 0 and not hero["offer"].is_empty():
			gs.choose_skill(hero, 0)
		if noboons:
			hero["boons"] = []
		if spawn and String(hero["class_id"]) == "chaos_lord":
			hero["class_id"] = "chaos_spawn"
			hero["skills"] = {}
			hero["boons"] = []
			hero["powers"] = []
			hero["powers_off"] = []
			hero["pp"] = 0
		var mindless := String(hero["class_id"]) == "chaos_spawn"
		if typical and not mindless:
			hero["skills"] = Balance.typical_hero(String(hero["class_id"]), int(hero["level"]))["skills"]
		hero["pending_levels"] = 0
		hero["offer"] = []
		var units: Array = GameData.factions[fac]["units"]
		var other_t1: String = GameData.factions[fac]["alt_units"][0]
		for week in 3:
			for unit_id in [units[0], other_t1, units[1]] + ([units[2]] if week >= 1 else []) + ([units[3]] if week >= 2 else []):
				gs.add_stack(hero["army"], unit_id, int(GameData.unit(unit_id)["growth"]))
		hero["army"] = hero["army"].filter(func(s): return not String(s["unit"]).begins_with("ancient"))
		if budget > 0.0:
			hero["army"] = Balance.army(fac, budget, [1, 2, 3, 4])
		if not mindless:
			Powers.learn_all(hero)
		if kit >= 0 and (cp == 0 or relics == "both"):
			RelicKit.dress(gs, hero, chapter + 1, kit + cp * 100)
			hero["pp"] = Powers.points(hero)
			if cp == 0 and trim != 100:
				for st in hero["army"]:
					st["count"] = maxi(1, roundi(int(st["count"]) * trim / 100.0))
		heroes.append(hero)
	Campaign._refresh_effects(gs)
	heroes.append(gs)
	return heroes


## [fights won %, army lost %] of the first hero over `count` quick battles, whose seeds
## start at `first`.
func _fight(heroes: Array, count: int, first: int) -> Array:
	var gs: GameState = heroes[2]
	var att: Dictionary = heroes[1] if defend else heroes[0]
	var dfn: Dictionary = heroes[0] if defend else heroes[1]
	var battle := gs._field_battle(att, dfn, true)
	var resolver := AutoResolver.new()
	var mine := "defender" if defend else "attacker"
	var start := _worth(battle[mine]["stacks"])
	var win := 0
	var lost := 0.0
	for i in count:
		var b := battle.duplicate(true)
		b["seed"] = hash([31, first + i])
		var r := resolver.resolve_now(b)
		if r["winner"] == mine:
			win += 1
		if not r[mine]["hero_alive"]:
			lost += 1.0
		else:
			lost += 1.0 - float(_worth(r[mine]["stacks"])) / float(maxi(start, 1))
	return [roundi(win * 100.0 / count), roundi(lost * 100.0 / count)]


func _worth(stacks: Array) -> int:
	var total := 0
	for st in stacks:
		total += int(st["count"]) * int(GameData.unit(st["unit"])["cost"].get("req", 0))
	return total
