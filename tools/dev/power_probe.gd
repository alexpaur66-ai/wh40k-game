extends SceneTree
## Dev probe: which powers the battle AI casts in played Skirmish battles.

func _initialize() -> void:
	GameData.ensure_loaded()
	var classes: Array = []
	for f in GameData.faction_ids():
		classes.append_array(GameData.factions[f]["hero_classes"])
	var casts := {}
	var battles := 0
	var raised := 0
	var backfires := 0
	var pp_left := {}
	for stage in 3:
		for i in classes.size():
			for j in classes.size():
				if i == j or GameData.hero_classes[classes[i]]["faction"] == GameData.hero_classes[classes[j]]["faction"]:
					continue
				var sides: Array = []
				for cls in [classes[i], classes[j]]:
					var f: String = GameData.hero_classes[cls]["faction"]
					sides.append({"name": GameData.factions[f]["name"], "faction": f, "hero_class": cls, "subfaction": GameData.subfaction_ids(f)[0]})
				var b := Balance.skirmish(sides, stage, 1000 + i * 10 + j)
				var r := TacticalResolver.new().resolve_now(b)
				battles += 1
				for e in r["events"]:
					if e["t"] == "psy":
						casts["warp_blast"] = int(casts.get("warp_blast", 0)) + 1
					if e["t"] == "power":
						casts[e["power"]] = int(casts.get(e["power"], 0)) + 1
						if e.has("backfire"):
							backfires += 1
						for t in e["targets"]:
							if int(t.get("raised", 0)) > 0:
								raised += 1
								if not t.has("cell"):
									print("RAISED WITHOUT CELL ", e)
				for s in ["attacker", "defender"]:
					if not r[s].has("hero_pp"):
						print("NO hero_pp ", s)
	print("battles ", battles, " raised ", raised, " backfires ", backfires)
	var ids: Array = casts.keys()
	ids.sort_custom(func(a, b): return casts[a] > casts[b])
	for id in ids:
		print("%-28s %d" % [id, casts[id]])
	quit(0)
