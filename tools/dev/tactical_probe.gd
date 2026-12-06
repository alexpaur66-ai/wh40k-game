extends SceneTree
## Scratch probe: runs one AI-vs-AI played battle and prints the log.
##   -- a=sororitas:hospitaller b=space_marines:captain stage=1 seed=3

func _initialize() -> void:
	GameData.ensure_loaded()
	var a := "sororitas:hospitaller"
	var b := "space_marines:captain"
	var stage := 1
	var seed := 3
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("a="): a = arg.substr(2)
		elif arg.begins_with("b="): b = arg.substr(2)
		elif arg.begins_with("stage="): stage = int(arg.substr(6))
		elif arg.begins_with("seed="): seed = int(arg.substr(5))
		elif "=" in arg:
			TacticalBattle.cfg()["rules"][arg.get_slice("=", 0)] = float(arg.get_slice("=", 1))
	var sides := [
		{"name": "A", "faction": a.get_slice(":", 0), "hero_class": a.get_slice(":", 1), "subfaction": GameData.subfaction_ids(a.get_slice(":", 0))[0]},
		{"name": "B", "faction": b.get_slice(":", 0), "hero_class": b.get_slice(":", 1), "subfaction": GameData.subfaction_ids(b.get_slice(":", 0))[0]},
	]
	var bt := Balance.skirmish(sides, stage, seed)
	var tb := TacticalBattle.new(bt)
	for u in tb.units:
		print("  %s %s x%d at %s A%d D%d hp%d dmg%s spd %d %s psy %s" % [u["side"], u["name"], u["count"], u["cell"], u["attack"], u["defense"], u["total_hp"], u["damage"], u["speed"], u["traits"], u.get("psy", 0)])
	print("  heal: ", bt["attacker"].get("_heal_pct"), " / ", bt["defender"].get("_heal_pct"))
	tb.auto_finish()
	var r := tb.result()
	for l in r["log"]:
		print("     ", l)
	print("   att ", r["attacker"]["stacks"], " hero ", r["attacker"]["hero_alive"])
	print("   def ", r["defender"]["stacks"], " hero ", r["defender"]["hero_alive"])
	var q := AutoResolver.new().resolve_now(Balance.skirmish(sides, stage, seed))
	print("  QUICK: ", q["winner"], " rounds ", q["rounds"], " att ", q["attacker"]["stacks"], q["attacker"]["hero_alive"], " def ", q["defender"]["stacks"], q["defender"]["hero_alive"])
	quit(0)
