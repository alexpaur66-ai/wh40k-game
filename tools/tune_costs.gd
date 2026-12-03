extends SceneTree
## Suggests Requisition costs that make same-tier armies of equal value trade evenly.
##   godot --headless --path . -s res://tools/tune_costs.gd
## Works tier by tier: each faction's unit fights the reference faction's unit of that tier,
## and a bisection finds the budget at which they tie.
## It prints suggestions only; copy the ones you agree with into data/units.json.

const SIMS := 60
const REFERENCE := "space_marines"
const BUDGET := {1: 4000.0, 2: 8000.0, 3: 20000.0, 4: 40000.0}


func _initialize() -> void:
	GameData.ensure_loaded()
	if OS.get_cmdline_user_args().has("alt"):
		_tune_alternates()
		quit(0)
		return
	print("Fair Requisition cost per unit, measured against %s of the same tier." % REFERENCE)
	print("m = budget a faction needs to tie the reference (1.0 = fair).")
	for tier in [1, 2, 3, 4]:
		print("Tier %d" % tier)
		for f in GameData.faction_ids():
			var uid: String = GameData.factions[f]["units"][tier - 1]
			var cost: Dictionary = GameData.units[uid]["cost"]
			var m := 1.0 if f == REFERENCE else _tie_multiplier(f, tier)
			var fair_value := Balance.value(cost) / m
			var fair_req := fair_value - (Balance.value(cost) - float(cost["req"]))
			print("  %-18s m %.2f   req now %5d   fair req %5d" % [uid, m, int(cost["req"]), int(round(fair_req / 5.0) * 5)])

	# Mixed armies do not behave like single-tier ones (shooters, retaliation and random
	# targets interact), so also find one price multiplier per faction for mixed armies.
	print("")
	print("Faction-wide multiplier for mixed armies (geometric mean over early, mid and late game).")
	for f in GameData.faction_ids():
		if f == REFERENCE:
			continue
		var logs := 0.0
		var parts: Array = []
		for phase in PHASES:
			var m := _tie_multiplier_mixed(f, phase[0], phase[1])
			parts.append("%.2f" % m)
			logs += log(m)
		var mf := exp(logs / PHASES.size())
		print("  %-14s m %.2f  (%s)  -> multiply all Requisition costs by %.2f" % [f, mf, ", ".join(parts), 1.0 / mf])
	quit(0)


const PHASES := [[5000.0, [1, 2]], [15000.0, [1, 2, 3]], [40000.0, [1, 2, 3, 4]]]


func _tie_multiplier_mixed(f: String, budget: float, tiers: Array) -> float:
	var lo := log(0.25)
	var hi := log(4.0)
	var ref := Balance.army(REFERENCE, budget, tiers)
	for _i in 12:
		var mid := (lo + hi) / 2.0
		var mine := Balance.army(f, budget * exp(mid), tiers)
		var wins := 0
		for i in SIMS:
			var r := Balance.fight(null, mine, null, ref, 50 + i) if i % 2 == 0 else Balance.fight(null, ref, null, mine, 50 + i)
			if (i % 2 == 0) == (r["winner"] == "attacker"):
				wins += 1
		if wins * 2 >= SIMS:
			hi = mid
		else:
			lo = mid
	return exp((lo + hi) / 2.0)


## Budget multiplier at which faction f's tier army beats the reference's in half the fights.
func _tie_multiplier(f: String, tier: int) -> float:
	var lo := log(0.25)
	var hi := log(4.0)
	var ref := Balance.army(REFERENCE, BUDGET[tier], [tier])
	for _i in 12:
		var mid := (lo + hi) / 2.0
		var mine := Balance.army(f, BUDGET[tier] * exp(mid), [tier])
		var wins := 0
		for i in SIMS:
			var r := Balance.fight(null, mine, null, ref, 50 + i) if i % 2 == 0 else Balance.fight(null, ref, null, mine, 50 + i)
			if (i % 2 == 0) == (r["winner"] == "attacker"):
				wins += 1
		if wins * 2 >= SIMS:
			hi = mid
		else:
			lo = mid
	return exp((lo + hi) / 2.0)


## `-- alt`: price each alternate dwelling unit so it trades like the unit it replaces.
## Both are measured against every faction's first-choice unit of the same tier
## (geometric mean of the tie multipliers), so the choice is about style, not value.
func _tune_alternates() -> void:
	print("Alternate units: fair Requisition cost so they trade like the first-choice unit of their tier.")
	for tier in [1, 2, 3, 4]:
		print("Tier %d" % tier)
		for f in GameData.faction_ids():
			var a: String = GameData.factions[f]["units"][tier - 1]
			var b: String = GameData.factions[f]["alt_units"][tier - 1]
			var ma := _mean_vs_tier(a, tier)
			var mb := _mean_vs_tier(b, tier)
			var cost: Dictionary = GameData.units[b]["cost"]
			var fair_value := Balance.value(cost) * ma / mb
			var fair_req := fair_value - (Balance.value(cost) - float(cost["req"]))
			print("  %-22s vs %-18s m %.2f / %.2f   req now %5d   fair req %5d" % [b, a, mb, ma, int(cost["req"]), int(round(fair_req / 5.0) * 5)])


func _mean_vs_tier(uid: String, tier: int) -> float:
	var logs := 0.0
	var n := 0
	for f in GameData.faction_ids():
		var opp: String = GameData.factions[f]["units"][tier - 1]
		logs += log(_tie_units(uid, opp, BUDGET[tier]))
		n += 1
	return exp(logs / n)


## Budget multiplier at which a stack of `uid` beats a stack of `opp` worth `budget` in half the fights.
func _tie_units(uid: String, opp: String, budget: float) -> float:
	var lo := log(0.25)
	var hi := log(4.0)
	var ref := Balance.unit_army(opp, budget)
	for _i in 12:
		var mid := (lo + hi) / 2.0
		var mine := Balance.unit_army(uid, budget * exp(mid))
		var wins := 0
		for i in SIMS:
			var r := Balance.fight(null, mine, null, ref, 50 + i) if i % 2 == 0 else Balance.fight(null, ref, null, mine, 50 + i)
			if (i % 2 == 0) == (r["winner"] == "attacker"):
				wins += 1
		if wins * 2 >= SIMS:
			hi = mid
		else:
			lo = mid
	return exp((lo + hi) / 2.0)
