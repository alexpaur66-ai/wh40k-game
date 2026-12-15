extends SceneTree
## What a played battle is made of: how the troops spend their turns (shots, charges, moves), when the
## first blow hand to hand falls, how long a battle lasts and who deals the damage. The battle AI plays
## both sides of every pairing of hero classes of two different factions (48 pairings) in each of the
## three Skirmish stages. The rethink of battles (decisions 0058 on) measures every rules stage with it.
##   godot --headless --path . -s res://tools/dev/battle_shape.gd | grep -v "^Godot Engine"
## Options after "--": seed=7 (the dice; seeds=3 plays seeds 7, 8 and 9), stage=2 (one stage only,
## 0-based), brief (one line per stage), and any rule from data/tactics.json as key=value to try it
## without editing the file (long_range_pct=25); range.<unit>=N tries a weapon's reach and deploy=N
## how far in the lines begin.

const KINDS := ["shoot", "attack", "move", "defend", "wait", "cast", "retreat"]


func _initialize() -> void:
	GameData.ensure_loaded()
	var seed := 7
	var seeds := 1
	var only := -1
	var brief := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			seed = int(a.substr(5))
		elif a.begins_with("seeds="):
			seeds = int(a.substr(6))
		elif a.begins_with("stage="):
			only = int(a.substr(6))
		elif a == "brief":
			brief = true
		elif a.begins_with("range."):
			TacticalBattle.cfg()["ranges"][a.get_slice("=", 0).substr(6)] = int(a.get_slice("=", 1))
		elif a.begins_with("deploy="):
			for ctx in ["field", "lair"]:
				TacticalBattle.cfg()["field"]["deploy_in"][ctx] = int(a.substr(7))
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
	for stage in Balance.SKIRMISH_STAGES.size():
		if only >= 0 and stage != only:
			continue
		var dmg := {"shot": 0, "melee": 0, "blast": 0, "power": 0}
		var acts := {"shooter": {}, "fighter": {}, "hero": {}}
		var by_fac := {}
		var rounds := 0
		var battles := 0
		var first_blow := 0
		var first_blow_n := 0
		var full := 0      # shots fired at full damage
		var far := 0       # shots fired beyond the weapon's full range
		var walked := 0    # shots fired after a walk (troops that fire on the move)
		var stalled := 0   # battles that ran to the round limit
		var duels := 0     # of those, the ones that had come down to the two heroes alone
		for a in classes:
			for b in classes:
				if a[0] == b[0]:
					continue
				for s in seeds:
					var battle := Balance.skirmish([
						{"name": "A", "faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]},
						{"name": "B", "faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}], stage, seed + s)
					var tb := TacticalBattle.new(battle)
					var guard := 0
					var blow_round := -1
					var duel := false
					while not tb.over and guard < 5000:
						guard += 1
						var u: Dictionary = tb.active()
						var la: Array = tb.living("attacker")
						var ld: Array = tb.living("defender")
						duel = la.size() == 1 and ld.size() == 1 and la[0]["is_hero"] and ld[0]["is_hero"]
						var o: Dictionary = BattleAI.choose(tb, u)
						var who := "hero" if u["is_hero"] else ("shooter" if u["ranged"] else "fighter")
						var kind := String(o.get("type", "defend"))
						if kind == "shoot":
							if o.has("from"):
								walked += 1
							if tb.range_mult(u, o.get("from", u["cell"]), tb.unit(int(o["target"]))) >= 1.0:
								full += 1
							else:
								far += 1
						if tb.act(o) != "":
							tb.act({"type": "defend"})
							kind = "defend"
						acts[who][kind] = int(acts[who].get(kind, 0)) + 1
						if blow_round < 0 and kind == "attack":
							blow_round = tb.round_no
					if blow_round > 0:
						first_blow += blow_round
						first_blow_n += 1
					var res := tb.result()
					rounds += int(res["rounds"])
					if int(res["rounds"]) >= int(tb.rule("max_rounds", 40)):
						stalled += 1
						if duel:
							duels += 1
					battles += 1
					for e in res["events"]:
						var fac: String = a[0] if String(e.get("side", "")) == "attacker" else b[0]
						if not by_fac.has(fac):
							by_fac[fac] = {"shot": 0, "melee": 0, "other": 0}
						match String(e["t"]):
							"hit", "back":
								var k := "shot" if e.get("ranged", false) else "melee"
								dmg[k] += int(e["dmg"])
								by_fac[fac][k] += int(e["dmg"])
							"psy":
								dmg["blast"] += int(e["dmg"])
								by_fac[fac]["other"] += int(e["dmg"])
							"power":
								for t in e.get("targets", []):
									dmg["power"] += int(t.get("dmg", 0))
									by_fac[fac]["other"] += int(t.get("dmg", 0))
		var troop := {}
		var troop_total := 0
		for who in ["shooter", "fighter"]:
			for k in acts[who]:
				troop[k] = int(troop.get(k, 0)) + int(acts[who][k])
				troop_total += int(acts[who][k])
		var total := 0
		for k in dmg:
			total += int(dmg[k])
		var name := String(Balance.SKIRMISH_STAGES[stage]["name"])
		var shots := full + far
		print("%-12s %d battles, %.1f rounds each (%d at the round limit, %d of them duels of two heroes); troops' turns: %d%% shots, %d%% charges and blows, %d%% moves, %d%% holding or waiting; first blow hand to hand in round %.1f; %d%% of shots within the weapon's reach, %d%% fired on the move" % [
			name, battles, float(rounds) / maxf(1.0, battles), stalled, duels,
			_pct(troop.get("shoot", 0), troop_total), _pct(troop.get("attack", 0), troop_total), _pct(troop.get("move", 0), troop_total),
			_pct(int(troop.get("defend", 0)) + int(troop.get("wait", 0)), troop_total),
			float(first_blow) / maxf(1.0, first_blow_n), _pct(full, shots), _pct(walked, shots)])
		if brief:
			continue
		print("   damage: shots %d%%, hand to hand %d%%, warp blasts %d%%, powers %d%%" % [_pct(dmg["shot"], total), _pct(dmg["melee"], total), _pct(dmg["blast"], total), _pct(dmg["power"], total)])
		for f in by_fac:
			var t := int(by_fac[f]["shot"]) + int(by_fac[f]["melee"]) + int(by_fac[f]["other"])
			print("   %-14s shots %3d%%  hand to hand %3d%%  powers and blasts %3d%%" % [f, _pct(by_fac[f]["shot"], t), _pct(by_fac[f]["melee"], t), _pct(by_fac[f]["other"], t)])
		for who in ["shooter", "fighter", "hero"]:
			var line := "   %-8s" % who
			var n := 0
			for k in acts[who]:
				n += int(acts[who][k])
			for k in KINDS:
				if acts[who].has(k):
					line += "  %s %d%%" % [k, _pct(acts[who][k], n)]
			print(line)
	quit(0)


func _pct(part, whole) -> int:
	return int(round(100.0 * float(part) / maxf(1.0, float(whole))))
