extends SceneTree
## Win rates of every hero class against every other in the Skirmish stages, each
## side attacking in half the fights. godot --headless --path . -s res://tools/skirmish_report.gd

var n := 200
var brief := false
var only := -1  # "stage=2" runs the second stage alone


func _initialize() -> void:
	GameData.ensure_loaded()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		if a == "brief":
			brief = true
		if a.begins_with("stage="):
			only = int(a.substr(6)) - 1
		if a.begins_with("third="):
			Balance.typical_third = a.substr(6)   # "special" or a skill id: taken third (decision 0034)
		if a.begins_with("faction="):
			Balance.typical_third_faction = a.substr(8)   # only this faction's classes take it
		if a.begins_with("swap="):
			Balance.typical_swap = a.substr(5)   # the skill it replaces, if the build has it
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	print("# Skirmish report\n\nWin %% of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of %d fights. Regenerate with tools/skirmish_report.gd." % n) if not brief else null
	for stage in Balance.SKIRMISH_STAGES.size():
		if only >= 0 and stage != only:
			continue
		var summary := "%-12s" % Balance.SKIRMISH_STAGES[stage]["name"]
		var lo := 100
		var hi := 0
		if not brief:
			print("\n## ", Balance.SKIRMISH_STAGES[stage]["name"])
		var head := "| attacker \\ defender |"
		for b in classes:
			head += " %s |" % b[1]
		if not brief:
			print(head + " avg |")
			print("|---".repeat(classes.size() + 2) + "|")
		for a in classes:
			var line := "| %s |" % a[1]
			var total := 0.0
			for b in classes:
				var sa := {"faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]}
				var sb := {"faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
				var wins := 0
				for i in n:
					if i % 2 == 0:
						if AutoResolver.new().resolve_now(Balance.skirmish([sa, sb], stage, i))["winner"] == "attacker":
							wins += 1
					else:
						if AutoResolver.new().resolve_now(Balance.skirmish([sb, sa], stage, i))["winner"] == "defender":
							wins += 1
				line += " %d |" % int(100.0 * wins / n)
				if a != b:
					lo = mini(lo, int(100.0 * wins / n))
					hi = maxi(hi, int(100.0 * wins / n))
				total += float(wins) / n
			if not brief:
				print(line, " avg %d |" % int(100.0 * total / classes.size()))
			summary += " %s %d" % [a[1].substr(0, 5), int(100.0 * total / classes.size())]
		if brief:
			print(summary, "  cells %d..%d" % [lo, hi])
	quit()
