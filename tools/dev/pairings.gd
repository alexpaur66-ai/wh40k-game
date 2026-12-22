extends SceneTree
## Who beats whom in played battles (decision 0071): for each Skirmish stage, every hero
## class (row) against every other (column), with the battle AI on both sides: the row's
## wins in n fights and, in brackets, the margin (the share of its troops' health the
## winner had left, for the row when it won and against it when it lost). The last
## columns say how often the row's hero fell and how the row's fights ended on average.
## The tactical report gives each class one number; this shows which pairings make it.
##   godot --headless --path . -s res://tools/dev/pairings.gd | grep -v "^Godot Engine"
## Options after "--": n=20 fights a pairing, stage=1 one stage (0, 1, 2), only=captain
## one row, and the tactical report's options to try a value (a rule of data/tactics.json
## as key=value, range.<unit>=N, trait.<unit>=<trait>, drop.<unit>=<trait>, deploy=N,
## tr.<trait>.<key>=<json> a number of a trait, aura.<class>.<key>=<json> a number of a
## hero's aura, cls.<class>.<key>=<json> a number of a hero class in data/heroes.json,
## lvl.<class>.<stat>=N what a class gains a level and base.<class>.<stat>=N what it
## begins with (attack, defense, hp, damage; a class's damage is a range, and base.<class>.damage
## is its low end), nopow=<class> that class without its powers: decision 0075;
## hold=<power>,<power> no hero casts those powers, and count=<power>,<power> prints
## after each row how often they were cast in its fights: decision 0082).

func _initialize() -> void:
	GameData.ensure_loaded()
	var n := 20
	var stages: Array = range(Balance.SKIRMISH_STAGES.size())
	var only := ""
	var nopow := ""
	var hold: Array = []
	var count: Array = []
	for a in OS.get_cmdline_user_args():
		var key := a.get_slice("=", 0)
		var value := a.get_slice("=", 1)
		if key == "n":
			n = int(value)
		elif key == "stage":
			stages = [int(value)]
		elif key == "only":
			only = value
		elif key == "nopow":
			nopow = value
		elif key == "hold":
			hold = Array(value.split(",", false))
		elif key == "count":
			count = Array(value.split(",", false))
		elif key.begins_with("lvl."):
			GameData.hero_classes[key.get_slice(".", 1)]["per_level"][key.get_slice(".", 2)] = float(value)
		elif key.begins_with("base."):
			var base: Dictionary = GameData.hero_classes[key.get_slice(".", 1)]["base"]
			if key.get_slice(".", 2) == "damage":
				# Damage is a range: N is its low end, and the range keeps its width.
				base["damage"] = [float(value), float(value) + float(base["damage"][1]) - float(base["damage"][0])]
			else:
				base[key.get_slice(".", 2)] = float(value)
		elif key.begins_with("range."):
			TacticalBattle.cfg()["ranges"][key.substr(6)] = int(value)
		elif key == "deploy":
			for ctx in ["field", "lair"]:
				TacticalBattle.cfg()["field"]["deploy_in"][ctx] = int(value)
		elif key.begins_with("trait."):
			var per: Dictionary = TacticalBattle.cfg()["units"]
			per[key.substr(6)] = (per.get(key.substr(6), []) as Array) + [value]
		elif key.begins_with("drop."):
			var per2: Dictionary = TacticalBattle.cfg()["units"]
			per2[key.substr(5)] = (per2.get(key.substr(5), []) as Array).filter(func(t): return t != value)
		elif key.begins_with("tr."):
			TacticalBattle.cfg()["traits"][key.get_slice(".", 1)][key.get_slice(".", 2)] = JSON.parse_string(value)
		elif key.begins_with("aura."):
			var auras: Dictionary = TacticalBattle.cfg()["auras"]
			if not auras.has(key.get_slice(".", 1)):
				auras[key.get_slice(".", 1)] = {}
			auras[key.get_slice(".", 1)][key.get_slice(".", 2)] = JSON.parse_string(value)
		elif key.begins_with("cls."):
			GameData.hero_classes[key.get_slice(".", 1)][key.get_slice(".", 2)] = JSON.parse_string(value)
		elif "=" in a:
			TacticalBattle.cfg()["rules"][key] = float(value)
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	for stage in stages:
		print("\n## %s (wins of %d, margin)" % [Balance.SKIRMISH_STAGES[stage]["name"], n])
		var head := "%-12s" % ""
		for b in classes:
			head += " %-10s" % String(b[1]).substr(0, 9)
		print(head, "  all   hero fell  rounds")
		for a in classes:
			if only != "" and a[1] != only:
				continue
			var line := "%-12s" % a[1]
			var won_all := 0
			var fights := 0
			var fell := 0
			var rounds := 0
			var casts := {}
			for b in classes:
				if a == b:
					line += " %-10s" % "."
					continue
				var won := 0
				var margin := 0.0
				var sa := {"name": a[1], "faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]}
				var sb := {"name": b[1], "faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
				for i in n:
					var pair := [sa, sb] if i % 2 == 0 else [sb, sa]
					var mine := "attacker" if i % 2 == 0 else "defender"
					var tb := TacticalBattle.new(Balance.skirmish(pair, stage, i))
					for side_key in ["attacker", "defender"]:
						var hero = tb.battle[side_key].get("hero")
						if nopow != "" and hero != null and String(hero.get("class_id", "")) == nopow:
							tb._hero(side_key)["powers"] = []
						if hero != null and not hold.is_empty():
							tb._hero(side_key)["powers"] = (tb._hero(side_key)["powers"] as Array).filter(func(id): return not hold.has(id))
					tb.auto_finish()
					for id in count:
						var words := " casts %s" % String(GameData.powers[id]["name"])
						casts[id] = int(casts.get(id, 0)) + tb.log_lines.filter(func(l): return String(l).contains(words)).size()
					var r := tb.result()
					if r["winner"] == mine:
						won += 1
					margin += _troops_left(tb, String(r["winner"])) * (1.0 if r["winner"] == mine else -1.0)
					rounds += int(r["rounds"])
					for u in tb.sides[mine]:
						if u["is_hero"] and u["total_hp"] <= 0:
							fell += 1
				line += " %-10s" % ("%d(%+d)" % [won, roundi(100.0 * margin / n)])
				won_all += won
				fights += n
			print(line, "  %3d%%  %3d%%       %.1f" % [roundi(100.0 * won_all / fights), roundi(100.0 * fell / fights), float(rounds) / fights])
			for id in count:
				print("    %s: cast %d times in %d fights" % [GameData.powers[id]["name"], int(casts.get(id, 0)), fights])
	quit(0)


## As tools/tactical_report.gd: the share of their health the winner's troops have left.
func _troops_left(tb: TacticalBattle, winner: String) -> float:
	var start := 0.0
	var left := 0.0
	for u in tb.sides[winner]:
		if u["is_hero"]:
			continue
		start += float(u["start_hp"])
		left += clampf(float(u["total_hp"]), 0.0, float(u["start_hp"]))
	return left / maxf(1.0, start)
