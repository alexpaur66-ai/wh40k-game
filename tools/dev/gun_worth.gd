extends SceneTree
## What the guns are worth in played battles (decision 0064): for each faction over every
## pairing of two factions' classes, the share of its shooters' turns spent with an enemy
## next to them, shooting, striking hand to hand, moving and holding, and what its shots
## (the fire that answers a charge counted with them), its shooters' blows, its fighters
## and its hero deal in a battle; last, the damage shooters and fighters deal for each
## point of health they began with.
##   godot --headless --path . -s res://tools/dev/gun_worth.gd | grep -v "^Godot Engine"
## Options after "--": seeds=2 battles a pairing; any rule from data/tactics.json as
## key=value (overwatch_pct=0 is the field before the decision); trait.<unit>=<trait>.
func _initialize() -> void:
	GameData.ensure_loaded()
	var seeds := 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.substr(6))
		elif a.begins_with("trait."):
			var per: Dictionary = TacticalBattle.cfg()["units"]
			var uid := a.get_slice("=", 0).substr(6)
			per[uid] = (per.get(uid, []) as Array) + [a.get_slice("=", 1)]
		elif "=" in a:
			TacticalBattle.cfg()["rules"][a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	for stage in 3:
		var fac := {}
		for a in classes:
			for b in classes:
				if a[0] == b[0]:
					continue
				for s in seeds:
					var battle := Balance.skirmish([
						{"name": "A", "faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]},
						{"name": "B", "faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}], stage, 7 + s)
					var tb := TacticalBattle.new(battle)
					var guard := 0
					var kindof := {}
					for side in ["attacker", "defender"]:
						var f: String = a[0] if side == "attacker" else b[0]
						if not fac.has(f):
							fac[f] = {"turns_sh": 0, "eng": 0, "shoot": 0, "sh_attack": 0, "sh_move": 0, "sh_def": 0, "d_shot": 0.0, "d_shmelee": 0.0, "d_fighter": 0.0, "d_hero": 0.0, "wins": 0, "n": 0, "start_sh": 0.0, "start_fi": 0.0, "shots_n": 0, "first_eng": 0.0, "first_eng_n": 0}
						for u in tb.sides[side]:
							kindof["%s%d" % [side, int(u["index"])]] = "hero" if u["is_hero"] else ("sh" if u["ranged"] else "fi")
							if not u["is_hero"]:
								fac[f]["start_sh" if u["ranged"] else "start_fi"] += float(u["start_hp"])
					var seen_eng := {}
					while not tb.over and guard < 5000:
						guard += 1
						var u: Dictionary = tb.active()
						var f: String = a[0] if u["side"] == "attacker" else b[0]
						var o: Dictionary = BattleAI.choose(tb, u)
						var kind := String(o.get("type", "defend"))
						if not u["is_hero"] and u["ranged"]:
							fac[f]["turns_sh"] += 1
							if tb.engaged(u):
								fac[f]["eng"] += 1
								if not seen_eng.has(u["uid"]):
									seen_eng[u["uid"]] = true
									fac[f]["first_eng"] += tb.round_no
									fac[f]["first_eng_n"] += 1
							match kind:
								"shoot": fac[f]["shoot"] += 1
								"attack": fac[f]["sh_attack"] += 1
								"move": fac[f]["sh_move"] += 1
								_: fac[f]["sh_def"] += 1
						if tb.act(o) != "":
							tb.act({"type": "defend"})
					var res := tb.result()
					fac[a[0]]["n"] += 1
					fac[b[0]]["n"] += 1
					fac[a[0] if res["winner"] == "attacker" else b[0]]["wins"] += 1
					for e in res["events"]:
						if not (String(e["t"]) in ["hit", "back"]):
							continue
						var f: String = a[0] if String(e["side"]) == "attacker" else b[0]
						var k: String = kindof["%s%d" % [String(e["side"]), int(e["from"])]]
						var dealt := float(e["dmg"]) + minf(0.0, float(e["hp"]))
						if k == "hero":
							fac[f]["d_hero"] += dealt
						elif k == "fi":
							fac[f]["d_fighter"] += dealt
						elif e.get("ranged", false):
							fac[f]["d_shot"] += dealt
						else:
							fac[f]["d_shmelee"] += dealt
		print("== %s" % Balance.SKIRMISH_STAGES[stage]["name"])
		for f in fac:
			var x: Dictionary = fac[f]
			var t := maxf(1.0, float(x["turns_sh"]))
			var n := float(x["n"])
			print("  %-14s win %2d%% | shooters %d%% of troop hp | shooter turns: engaged %d%% (first in round %.1f), shoot %d%%, blow %d%%, move %d%%, hold %d%% | per battle: shots %.0f, shooters' blows %.0f, fighters %.0f, hero %.0f | per start hp: shooters %.2f, fighters %.2f" % [
				f, roundi(100.0 * x["wins"] / n), roundi(100.0 * x["start_sh"] / maxf(1.0, x["start_sh"] + x["start_fi"])),
				roundi(100.0 * x["eng"] / t), x["first_eng"] / maxf(1.0, x["first_eng_n"]), roundi(100.0 * x["shoot"] / t), roundi(100.0 * x["sh_attack"] / t), roundi(100.0 * x["sh_move"] / t), roundi(100.0 * x["sh_def"] / t),
				x["d_shot"] / n, x["d_shmelee"] / n, x["d_fighter"] / n, x["d_hero"] / n,
				(x["d_shot"] + x["d_shmelee"]) / maxf(1.0, x["start_sh"]), x["d_fighter"] / maxf(1.0, x["start_fi"])])
	quit(0)
