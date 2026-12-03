extends SceneTree
## What powers are worth to each hero class: how much bigger an army the same hero
## needs without its powers to break even against the hero who casts, in the Skirmish
## stages (typical build, each side attacking in half the fights). +0% = powers change
## nothing.
## godot --headless --path . -s res://tools/power_report.gd [-- n=60]
## With "base", it prints the class match-ups with every power held back instead, to
## tell what powers changed apart from what skills and sub-factions changed.

var n := 60


func _initialize() -> void:
	GameData.ensure_loaded()
	var base := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		if a == "base":
			base = true
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	if base:
		_base(classes)
		quit()
		return
	print("# Power report\n\nWhat a hero class's powers are worth in each Skirmish stage: how much bigger an army (in %%) the same hero without powers needs to win half of %d fights against the hero who casts. Typical build, first sub-faction, each side attacking in half the fights. Regenerate with tools/power_report.gd.\n" % n)
	var head := "| stage |"
	for c in classes:
		head += " %s |" % c[1]
	print(head)
	print("|---".repeat(classes.size() + 1) + "|")
	for stage in Balance.SKIRMISH_STAGES.size():
		var line := "| %s |" % Balance.SKIRMISH_STAGES[stage]["name"]
		for c in classes:
			line += " +%d%% |" % int(round((_worth(c, stage) - 1.0) * 100.0))
		print(line)
	quit()


## Army multiplier the hero without powers needs to break even (bisection in log space).
func _worth(c: Array, stage: int) -> float:
	var st: Dictionary = Balance.SKIRMISH_STAGES[stage]
	var side := {"faction": c[0], "hero_class": c[1], "subfaction": GameData.subfaction_ids(c[0])[0]}
	var lo := log(0.7)
	var hi := log(3.0)
	for _step in 9:
		var mid := (lo + hi) / 2.0
		var bigger := Balance.army(String(c[0]), float(st["budget"]) * exp(mid), st["tiers"])
		var wins := 0
		for i in n:
			var b := Balance.skirmish([side, side], stage, i)
			var plain := "defender" if i % 2 == 0 else "attacker"
			b[plain]["hero"]["powers"] = []
			b[plain]["stacks"] = bigger.duplicate(true)
			if AutoResolver.new().resolve_now(b)["winner"] == plain:
				wins += 1
		if wins * 2 >= n:
			hi = mid
		else:
			lo = mid
	return exp((lo + hi) / 2.0)


func _base(classes: Array) -> void:
	for stage in Balance.SKIRMISH_STAGES.size():
		var summary := "%-12s" % Balance.SKIRMISH_STAGES[stage]["name"]
		for a in classes:
			var total := 0.0
			for b in classes:
				var sa := {"faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]}
				var sb := {"faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
				var wins := 0
				for i in n:
					var battle := Balance.skirmish([sa, sb] if i % 2 == 0 else [sb, sa], stage, i)
					battle["attacker"]["hero"]["powers"] = []
					battle["defender"]["hero"]["powers"] = []
					if AutoResolver.new().resolve_now(battle)["winner"] == ("attacker" if i % 2 == 0 else "defender"):
						wins += 1
				total += float(wins) / n
			summary += " %s %d" % [a[1].substr(0, 5), int(100.0 * total / classes.size())]
		print(summary)
