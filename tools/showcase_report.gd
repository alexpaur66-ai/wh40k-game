extends SceneTree
## Builds every showcase of data/showcase.json (decision 0056) and prints what each one stages:
## the map and day, the person's heroes and armies, the bands beside them, the target and how a
## battle against it would go. A thread adding a showcase runs it to see that the entry stages
## what it promises; the build keeper runs it to list what a morning build lets Saša try.
##   godot --headless --path . -s res://tools/showcase_report.gd | grep -v "^Godot Engine"
##   ... -- build=2026-12-13      only the showcases of one morning build
##   ... -- only=hosts             one showcase, every variant
## Exits 1 when an entry does not build or data/showcase.json has problems.

func _initialize() -> void:
	GameData.ensure_loaded()
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var bad := 0
	for p in Showcase.problems():
		print("PROBLEM ", p)
		bad += 1
	var last_build := ""
	for e in Showcase.all():
		if args.has("build") and String(e["build"]) != String(args["build"]):
			continue
		if args.has("only") and String(e["id"]) != String(args["only"]):
			continue
		if String(e["build"]) != last_build:
			last_build = String(e["build"])
			print("\n== Build of %s" % last_build)
		print("\n%s: %s (PR %s)\n  %s" % [e["id"], e["title"], ", ".join(e.get("prs", []).map(func(n): return str(int(n)))), e["summary"]])
		var vs := Showcase.variants(e)
		for vi in vs.size():
			var label := String(vs[vi].get("label", ""))
			var then := Showcase.then_of(e, vi)
			if not Showcase.has_game(e):
				print("  [%s] then %s" % [label if label != "" else "-", JSON.stringify(then)])
				continue
			var gs := Showcase.build(String(e["id"]), vi)
			if gs == null:
				print("  [%s] DOES NOT BUILD: %s" % [label, Showcase.last_error])
				bad += 1
				continue
			print("  [%s] %s, day %d, then %s" % [label if label != "" else "-", gs.data["map_name"], int(gs.data["day"]), String(then.get("do", ""))])
			for pi in gs.data["players"].size():
				var p: Dictionary = gs.data["players"][pi]
				print("    %s (%s, %s%s): towns %d" % [p["name"], p["faction"], p.get("subfaction", ""), ", computer " + String(p["ai"]) if String(p.get("ai", "")) != "" else "",
					gs.towns_of(pi).size()])
				for h in gs.heroes_of(pi):
					print("      %s L%d at %s, move %d, powers %d, pp %d/%d, skills %s" % [h["name"], int(h["level"]), h["pos"], int(h["move_left"]),
						h.get("powers", []).size(), int(h.get("pp", 0)), Powers.max_points(h), h["skills"]])
					print("        army %s (worth %d)" % [_army(h["army"]), int(_worth(h["army"]))])
			for t in gs.towns_of(0):
				if t["buildings"].size() > 1 or not t["garrison"].is_empty():
					print("    %s: %s; ready %s; garrison %s" % [t["name"], ", ".join(t["buildings"]), t["available"], _army(t["garrison"])])
			var me = Showcase._hero_of(gs, 0)
			for b in gs.data.get("bands", []):
				if me != null and Hex.distance(b["pos"], me["pos"]) <= 3:
					var kind := Bands.offer_kind(gs, me, b)
					print("    band %s at %s (%d from the hero)%s: %s, %s" % [b["family"], b["pos"], Hex.distance(b["pos"], me["pos"]),
						" STRIKES" if int(b["strike"]) >= 0 else "", _army(b["guards"]), "offers to " + kind if kind != "" else "fights"])
			var t := Showcase.target(gs)
			if t != GameState.NOWHERE and me != null:
				var pv := gs.battle_preview(me, t)
				if pv.is_empty():
					print("    target %s: no battle there" % t)
				else:
					var fc := GameState.battle_forecast(pv)
					print("    target %s: %s, %s (win %d%%, losses %d%%, hero falls %d%%) against %s" % [t, pv["context"],
						GameState.threat_word(fc["safe"], fc["losses"]), int(fc["win"] * 100), int(fc["losses"] * 100), int(fc["hero_falls"] * 100),
						_army(pv["defender"]["stacks"])])
			var amb := gs.next_ambush(0)
			if not amb.is_empty():
				var fa := GameState.battle_forecast(amb)
				print("    ambush as the turn begins: %s (win %d%%)" % [GameState.threat_word(fa["safe"], fa["losses"]), int(fa["win"] * 100)])
			var san = load("res://tests/sanity.gd").new()
			san.check(gs, e["id"])
			if int(san.get("count")) > 0:
				print("    SANITY: %s" % str(san.get("fails").keys()))
				bad += 1
	print("\n%s" % ("ALL SHOWCASES BUILD" if bad == 0 else "%d PROBLEM(S)" % bad))
	quit(0 if bad == 0 else 1)


static func _army(stacks: Array) -> String:
	return ", ".join(stacks.map(func(s): return "%d %s" % [int(s["count"]), s["unit"]]))


static func _worth(stacks: Array) -> float:
	var w := 0.0
	for s in stacks:
		w += Balance.unit_value(String(s["unit"])) * int(s["count"])
	return w
