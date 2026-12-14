extends SceneTree
## What every battle power looks and sounds like on the battlefield (decision 0048), and which powers
## still share a look and a sound with another. A power is told apart by how it travels, what lands,
## the marks it leaves and the sound of its landing, in its discipline's colour.
##
##   godot --headless --path . -s res://tools/dev/power_looks.gd            # the table and the groups
##   godot --headless --path . -s res://tools/dev/power_looks.gd -- md      # as Markdown, for decision 0048


func _initialize() -> void:
	# Loaded here, not named: the battlefield's scripts need the game's autoloads (Audio), which a
	# script run with -s does not have while it is compiled.
	var fr: GDScript = load("res://scripts/ui/fx_recipes.gd")
	GameData.ensure_loaded()
	var md := OS.get_cmdline_user_args().has("md")
	var groups := {}
	var rows: Array = []
	var by_kind := {}
	for id in GameData.powers:
		var p: Dictionary = GameData.powers[id]
		if String(p.get("use", "")) == "map":
			continue
		var type := String(p["effect"]["type"])
		var l: Dictionary = fr.power(id, type)
		var sig: String = fr.signature(id)
		if not groups.has(sig):
			groups[sig] = []
		groups[sig].append(id)
		by_kind[l["land"]] = int(by_kind.get(l["land"], 0)) + 1
		rows.append([String(GameData.disciplines[p["discipline"]]["name"]), String(p["name"]), l["reach"] + (": " + String(l["way"]) if String(l["way"]) != "" else ""), l["land"], ", ".join(l["marks"]),
			_part(l["fly"]) + " / " + _part(l["hit"]) + ("" if l["then"] == "" else " + " + l["then"]), "%s, %s%s" % [l["cast_sfx"], l["reach_sfx"] + ", " if l["reach_sfx"] != "" else "", l["sfx"]]])
	rows.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	if md:
		print("| Discipline | Power | Travels | Lands | Leaves | Sheets (flies / lands) | Sounds |")
		print("|---|---|---|---|---|---|---|")
		for r in rows:
			print("| %s |" % " | ".join(r))
	else:
		for r in rows:
			print("  ".join(r))
	var shared := 0
	var lines: Array = []
	for sig in groups:
		if groups[sig].size() > 1:
			shared += groups[sig].size()
			lines.append("%d share %s: %s" % [groups[sig].size(), sig, ", ".join(groups[sig])])
	print("")
	print("battle powers %d, distinct looks and sounds %d, powers sharing one %d" % [rows.size(), groups.size(), shared])
	for l in lines:
		print(l)
	print("by what lands: ", by_kind)
	quit(0)


func _part(s: String) -> String:
	return "-" if s == "" else s
