extends SceneTree
## Review tool: films a played battle, computer against computer, frame by frame, for clips of
## the battlefield's animation. Not part of the game or the tests. Run it with a fixed frame rate
## so the film keeps time however slowly frames are saved, then join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_battle.gd -- out=/tmp/film a=librarian b=weirdboy stage=2 seconds=40 seed=3
##   ffmpeg -framerate 30 -i /tmp/film/%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 battle.mp4
## shots=1 saves only every 15th frame (a contact sheet's worth) instead of all of them.
## units_a=burna_boyz:8,meganobz:2 (and units_b) sets a side's army instead of the stage's; b=none
## leaves that side without a hero, like neutral guards in a lair (units_b=plague_zombies:20).
## context=lair lair=zombie_pit (or context=siege) films that kind of battle; ground=# sets the
## terrain under the field (a terrain code: . = r h # ~). level_a=20 (and level_b) sets a hero's level
## for its looks only (decision 0035: a hero's honours every five levels), its stats stay the stage's.
## great=1 has the attacker's hero work its level 4 power at its first chance (decision 0036's
## great scenes); short=1 films the short cut of the scenes; fall=1 plays the scene of the
## defender's hero falling once the battle is joined (the scene only: the hero fights on).
## hosts=vanguard (or few, ranks) stands the hosts that way (FigureRig.HOST_STYLES, decision 0058).
## quick=1 films the quick battle of the same armies instead (the cards and their powers' looks).

const SCENE := "res://scripts/ui/tactical_scene.gd"

var main: Node
var out_dir := ""
var every := 1
var args := {"a": "librarian", "b": "weirdboy", "stage": "2", "seconds": "40", "seed": "3", "speed": "1", "fps": "30"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	out_dir = String(args.get("out", ""))
	every = 15 if args.has("shots") else 1
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _side(cls: String) -> Dictionary:
	var f: String = GameData.hero_classes[cls]["faction"]
	return {"name": GameData.factions[f]["name"], "faction": f, "hero_class": cls, "subfaction": GameData.subfaction_ids(f)[0]}


## quick=1: the quick battle's screen playing the same battle's result.
func _film_quick(battle: Dictionary) -> void:
	var scene: Node = load("res://scripts/ui/battle_scene.gd").new()   # loaded: it needs the autoloads
	main.overlay.add_child(scene)
	scene.setup(battle, AutoResolver.new().resolve_now(battle), "attacker")
	scene.time_scale = float(args["speed"])
	var closed := [false]
	scene.done.connect(func(): closed[0] = true)
	scene.play.call_deferred()
	var n := 0
	for f in int(float(args["seconds"]) * float(args["fps"])):
		await process_frame
		if closed[0]:
			break
		if out_dir != "" and f % every == 0:
			root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, n], 0.9)
			n += 1
	print("saved %d frames of the quick battle" % n)
	quit(0)


func _run() -> void:
	for i in 5:
		await process_frame
	GameData.ensure_loaded()
	if FigureRig.HOST_STYLES.has(String(args.get("hosts", ""))):
		FigureRig.host_style = String(args["hosts"])
	var cls := {"a": String(args["a"]), "b": String(args["b"])}
	var battle := Balance.skirmish([_side(cls["a"] if cls["a"] != "none" else "canoness"),
		_side(cls["b"] if cls["b"] != "none" else "canoness")], int(args["stage"]), int(args["seed"]))
	for k in ["a", "b"]:
		var side: Dictionary = battle["attacker" if k == "a" else "defender"]
		if args.has("units_" + k):
			var stacks: Array = []
			for part in String(args["units_" + k]).split(","):
				var uc := part.split(":")
				stacks.append({"unit": uc[0], "count": int(uc[1]) if uc.size() > 1 else 6})
			side["stacks"] = stacks
			if side["hero"] != null:
				side["hero"]["army"] = stacks.duplicate(true)
		if args.has("level_" + k) and side["hero"] != null:
			side["hero"]["level"] = int(args["level_" + k])
		if cls[k] == "none":
			side["hero"] = null
			side["player"] = -1
			side.erase("name")  # named like the guards of a lair
			battle["attacker_hero_id" if k == "a" else "defender_hero_id"] = -1
	# context=lair lair=zombie_pit, or context=siege: the backdrop and obstacles of that kind of battle.
	if args.has("context"):
		battle["context"] = String(args["context"])
	if args.has("lair"):
		battle["lair_type"] = String(args["lair"])
	if args.has("quick"):
		await _film_quick(battle)
		return
	var scene: Node = load(SCENE).new()
	if args.has("ground"):
		scene.ground = String(args["ground"])
	main.overlay.add_child(scene)
	var great := args.has("great")
	load("res://scripts/ui/prefs.gd").set_value("short_scenes", args.has("short"))   # loaded: Prefs needs the autoloads
	var steer := great or args.has("fall")   # the attacker's orders come from this script
	scene.setup(battle, {"attacker": "human" if steer else "ai", "defender": "ai"}, "attacker")
	scene.time_scale = float(args["speed"])
	var closed := [false]
	scene.done.connect(func(): closed[0] = true)
	scene.play.call_deferred()
	var frames := int(float(args["seconds"]) * float(args["fps"]))  # one frame per --fixed-fps tick
	var n := 0
	var cast := false
	var fell := not args.has("fall")
	for f in frames:
		await process_frame
		if closed[0] or scene._ended:
			break
		if not fell and scene._awaiting:
			fell = true
			var hero: Variant = null
			for k in scene._toks:
				if scene._toks[k].is_hero and scene._toks[k].side == "defender":
					hero = scene._toks[k]
			if hero != null:
				scene._pieces.hero_fall(hero)
		if steer and fell and scene._awaiting and not scene.tb.over and not scene._pieces.playing():
			# The attacker's orders: its hero's great power at the first chance, else the battle AI's.
			var u: Dictionary = scene.tb.active()
			var order: Dictionary = BattleAI.choose(scene.tb, u)
			if great and u["is_hero"] and not cast:
				for ab in scene.tb.abilities(u):
					# every level 4 power finds its own targets (all foes, all friends, the biggest, the hero)
					if int(GameData.powers.get(ab["id"], {}).get("level", 0)) >= 4 and ab["why"] == "":
						order = {"type": "cast", "power": String(ab["id"])}
						cast = true
						break
			scene._pick(order)
		if out_dir != "" and f % every == 0:
			root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, n], 0.9)
			n += 1
	print("saved %d frames" % n)
	quit(0)
