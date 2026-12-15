extends SceneTree
## Which powers each hero class casts in quick battles, and what each one is worth.
## godot --headless --path . -s res://tools/dev/power_probe.gd -- class=weirdboy stage=1 n=20
## Prints, for the class at the stage, its win rate against every typical class, how
## often each of its powers is cast per battle, and with "worth" the win rate with that
## one power held back (a big drop = a strong power). "all" probes every class.
## "take=<skill>" has the probed hero take a skill as decision 0041's tests do.
## "off=a,b" holds powers back in every run ("off=all" shows the class without powers).
## "set=<power>.<key>=<json>" tries another number first (e.g. set=foot_of_gork.stun_pct=30;
## "null" removes the key; "level" sets the power's level), so variants can run side by side.
## "sub=<id>" gives the probed hero that sub-faction (and its own powers, decision 0047);
## "sub=all" probes the class once per sub-faction of its faction. Foes keep their first.
## "school=<id>" gives a probed Librarian or Sorcerer that psychic school (decision 0057; the
## reports give the class's pick), "school=all" probes each of the five, "school=none" none.

var n := 20
var stage := 1
var only := ""
var worth := false
var take := ""  # "take=fire_discipline": the probed hero takes this skill (Balance.take_skill, decision 0041)
var held: Array = []  # "off=a,b" holds these powers back in every run ("off=all": every power)
var sub := ""  # "sub=<id>" or "sub=all": the probed hero's sub-faction (default: its faction's first)
var cur_sub := ""
var school := ""  # "school=<id>", "all" or "none": the probed hero's psychic school (decision 0057)
var cur_school := ""


func _initialize() -> void:
	GameData.ensure_loaded()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		elif a.begins_with("stage="):
			stage = int(a.substr(6))
		elif a.begins_with("class="):
			only = a.substr(6)
		elif a == "worth":
			worth = true
		elif a.begins_with("take="):
			take = a.substr(5)
		elif a.begins_with("off="):
			held = Array(a.substr(4).split(","))
		elif a.begins_with("sub="):
			sub = a.substr(4)
		elif a.begins_with("school="):
			school = a.substr(7)
		elif a.begins_with("knob="):
			var kv := a.substr(5).split("=")
			if kv[0] == "lasting_weight":
				Powers.lasting_weight = float(kv[1])
			elif kv[0] == "blow_weight":
				Powers.blow_weight = float(kv[1])
		elif a.begins_with("set="):
			var eq := a.find("=", 4)
			var path := a.substr(4, eq - 4).split(".")
			var value = JSON.parse_string(a.substr(eq + 1))
			var fx: Dictionary = GameData.powers[path[0]] if path[1] == "level" else GameData.powers[path[0]]["effect"]
			if value == null:
				fx.erase(path[1])
			else:
				fx[path[1]] = value
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	for c in classes:
		if only != "" and only != "all" and c[1] != only:
			continue
		var subs: Array = [GameData.subfaction_ids(c[0])[0]]
		if sub == "all":
			subs = GameData.subfaction_ids(c[0])
		elif sub != "":
			if not GameData.subfaction_ids(c[0]).has(sub):
				continue
			subs = [sub]
		var schools: Array = [""]
		if school != "" and Powers.takes_school({"class_id": c[1]}):
			schools = Powers.school_ids() + ["none"] if school == "all" else [school]
		for sf in subs:
			cur_sub = sf
			for sc in schools:
				cur_school = sc
				_probe(c, classes)
	quit()


func _probe(c: Array, classes: Array) -> void:
	var r := _run(c, classes, [])
	var line := "%s (%s%s) stage %d: wins %d%%  casts/battle:" % [c[1], cur_sub, (", " + cur_school) if cur_school != "" else "", stage, int(100.0 * r["wins"])]
	var casts: Dictionary = r["casts"]
	var ids: Array = casts.keys()
	ids.sort_custom(func(x, y): return float(casts[x]) > float(casts[y]))
	for id in ids:
		line += " %s %.2f" % [id, float(casts[id])]
	print(line)
	if worth:
		for id in ids:
			var r2 := _run(c, classes, [id])
			print("   without %-30s wins %d%% (%+d)" % [id, int(100.0 * r2["wins"]), int(round(100.0 * (r2["wins"] - r["wins"])))])


func _run(c: Array, classes: Array, off: Array) -> Dictionary:
	var wins := 0
	var total := 0
	var casts := {}
	for b in classes:
		var sa := {"faction": c[0], "hero_class": c[1], "subfaction": cur_sub}
		var sb := {"faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
		for i in n:
			var mine := "attacker" if i % 2 == 0 else "defender"
			var battle := Balance.skirmish([sa, sb] if i % 2 == 0 else [sb, sa], stage, i)
			var hero: Dictionary = battle[mine]["hero"]
			if cur_school != "":
				hero["school"] = "none" if cur_school == "none" else cur_school
				hero["powers"] = []
				Powers.sync(hero, 4)
			if take != "":
				Balance.take_skill(hero, take, int(Balance.TAKE_RANK[clampi(stage, 0, Balance.TAKE_RANK.size() - 1)]))
			hero["powers_off"] = off.duplicate() + (hero.get("powers", []).duplicate() if held == ["all"] else held)
			var res := AutoResolver.new().resolve_now(battle)
			total += 1
			if res["winner"] == mine:
				wins += 1
			for e in res["events"]:
				if e["t"] == "power" and e["side"] == mine:
					casts[e["power"]] = float(casts.get(e["power"], 0.0)) + 1.0
	for k in casts:
		casts[k] = float(casts[k]) / total
	return {"wins": float(wins) / total, "casts": casts}
