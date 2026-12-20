extends SceneTree
## Where the heroes stand in played battles (decision 0075): for each hero class and
## Skirmish stage, with the battle AI on both sides, the share of its troops' shots and
## blows struck within reach of their hero (the reach of its aura, 3 hexes for a class
## without one), the share of its troops' turns begun that near, the round in which the
## hero first chose to strike hand to hand on its own turn, and in how many battles it
## did (a blow it only answers with is not counted: the table says when a hero joins the
## fight, not when the fight reaches it). An aura is worth what it adds times the first
## number: read it before giving a hero one, or a stronger one.
##   godot --headless --path . -s res://tools/dev/hero_place.gd | grep -v "^Godot Engine"
## Options after "--": only=librarian one class, seeds=4 battles a pairing (half of them
## with the class attacking), stage=2 one stage. About 3 minutes whole.

func _initialize() -> void:
	GameData.ensure_loaded()
	var only := ""
	var seeds := 4
	var stages: Array = range(Balance.SKIRMISH_STAGES.size())
	for a in OS.get_cmdline_user_args():
		var key := a.get_slice("=", 0)
		var value := a.get_slice("=", 1)
		if key == "only":
			only = value
		elif key == "seeds":
			seeds = int(value)
		elif key == "stage":
			stages = [int(value)]
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	print("| class | stage | strikes near the hero | turns begun near | hero's first blow of its own | battles with one |")
	print("|---|---|---|---|---|---|")
	for a in classes:
		if only != "" and a[1] != only:
			continue
		for stage in stages:
			var inside := 0
			var strikes := 0
			var near := 0
			var turns := 0
			var first := 0.0
			var firsts := 0
			var battles := 0
			for b in classes:
				if b[1] == a[1]:
					continue
				var sa := {"name": a[1], "faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]}
				var sb := {"name": b[1], "faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
				for i in seeds:
					var mine := "attacker" if i % 2 == 0 else "defender"
					var tb := TacticalBattle.new(Balance.skirmish([sa, sb] if i % 2 == 0 else [sb, sa], stage, i))
					battles += 1
					var struck := false
					var guard := 0
					while not tb.over and guard < 20000:
						guard += 1
						var u: Dictionary = tb.active()
						var order := BattleAI.choose(tb, u)
						var type := String(order.get("type", ""))
						if String(u["side"]) == mine:
							var h: Dictionary = tb._hero(mine)
							var alive: bool = not h.is_empty() and h["total_hp"] > 0
							var hexes := int((h.get("aura", {}) as Dictionary).get("reach", 3)) if alive else 0
							if not u["is_hero"] and type in ["attack", "shoot"]:
								strikes += 1
								var from: Vector2i = order.get("from", u["cell"])
								if alive and Hex.distance(from, h["cell"]) <= hexes:
									inside += 1
							if not u["is_hero"] and type in ["attack", "shoot", "move", "defend", "wait", "teleport"]:
								turns += 1
								if alive and Hex.distance(u["cell"], h["cell"]) <= hexes:
									near += 1
							if u["is_hero"] and type == "attack" and not struck:
								struck = true
								first += tb.round_no
								firsts += 1
						if tb.act(order) != "":
							tb.act({"type": "defend"})
			var stage_name := String(Balance.SKIRMISH_STAGES[stage].get("name", str(stage)))
			print("| %s | %s | %d%% | %d%% | %s | %d of %d |" % [a[1], stage_name, 100 * inside / maxi(1, strikes), 100 * near / maxi(1, turns),
				("round %.1f" % (first / firsts)) if firsts > 0 else "none", firsts, battles])
	quit(0)
