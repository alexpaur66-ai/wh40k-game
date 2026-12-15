extends SceneTree
## Played battles with the battle AI on both sides, next to the quick battle on the same
## armies: win % of every hero class against the other seven in the three Skirmish
## stages. Shows whether the battlefield rules keep the factions as even as the quick
## battle does (docs/decisions/0012).
##   godot --headless --path . -s res://tools/tactical_report.gd | grep -v "^Godot Engine" > docs/tactical-report.md
## Options after "--": n=20 fights per pair, brief (one line per stage), and any rule
## from data/tactics.json as key=value to try it without editing the file.

func _initialize() -> void:
	GameData.ensure_loaded()
	var n := 20
	var brief := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		elif a == "brief":
			brief = true
		elif a.begins_with("traits="):
			# Keep only these traits, e.g. traits=jump (try the rules without the others).
			var keep := a.substr(7).split(",")
			var per_unit: Dictionary = TacticalBattle.cfg()["units"]
			for uid in per_unit:
				per_unit[uid] = (per_unit[uid] as Array).filter(func(t): return t in keep)
		elif a.begins_with("range."):
			# A weapon's reach, e.g. range.seraphim=4 (decision 0060).
			TacticalBattle.cfg()["ranges"][a.get_slice("=", 0).substr(6)] = int(a.get_slice("=", 1))
		elif a.begins_with("deploy="):
			for ctx in ["field", "lair"]:
				TacticalBattle.cfg()["field"]["deploy_in"][ctx] = int(a.substr(7))
		elif a.begins_with("trait."):
			# Give a unit a trait, e.g. trait.seraphim=normal_melee.
			var per: Dictionary = TacticalBattle.cfg()["units"]
			var uid := a.get_slice("=", 0).substr(6)
			per[uid] = (per.get(uid, []) as Array) + [a.get_slice("=", 1)]
		elif "=" in a:
			TacticalBattle.cfg()["rules"][a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	var rounds_total := 0
	var battles := 0
	var ms := 0
	if not brief:
		print("# Played battles report\n\nWin %% of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of %d fights per pair. \"Played\" is the hex battlefield with the battle AI commanding both sides; \"quick\" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd." % n)
	for stage in Balance.SKIRMISH_STAGES.size():
		var line := "%-12s" % Balance.SKIRMISH_STAGES[stage]["name"]
		if not brief:
			print("\n## %s\n| class | played | quick |\n|---|---|---|" % Balance.SKIRMISH_STAGES[stage]["name"])
		var fac := {}
		for a in classes:
			var tw := 0
			var qw := 0
			var total := 0
			for b in classes:
				if a == b:
					continue
				var sa := {"name": a[1], "faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]}
				var sb := {"name": b[1], "faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
				for i in n:
					var pair := [sa, sb] if i % 2 == 0 else [sb, sa]
					var mine := "attacker" if i % 2 == 0 else "defender"
					var t0 := Time.get_ticks_msec()
					var r := TacticalResolver.new().resolve_now(Balance.skirmish(pair, stage, i))
					ms += Time.get_ticks_msec() - t0
					rounds_total += int(r["rounds"])
					battles += 1
					if r["winner"] == mine:
						tw += 1
					if AutoResolver.new().resolve_now(Balance.skirmish(pair, stage, i))["winner"] == mine:
						qw += 1
					total += 1
			var tp := roundi(100.0 * tw / total)
			var qp := roundi(100.0 * qw / total)
			if not brief:
				print("| %s | %d | %d |" % [a[1], tp, qp])
			line += " %s %d/%d" % [String(a[1]).substr(0, 5), tp, qp]
			fac[a[0]] = fac.get(a[0], 0.0) + tp / 2.0
		if brief:
			var fl := ""
			for f in fac:
				fl += " %s %d" % [String(f).substr(0, 5), roundi(fac[f])]
			print(line, "  ||", fl)
		else:
			var parts: Array = []
			for f in fac:
				parts.append("%s %d" % [GameData.factions[f]["name"], roundi(fac[f])])
			print("\nPlayed, by faction: %s." % ", ".join(parts))
	if not brief:
		print("\nAverage length: %.1f rounds. Average time to resolve one played battle: %.0f ms." % [float(rounds_total) / battles, float(ms) / battles])
	quit(0)
