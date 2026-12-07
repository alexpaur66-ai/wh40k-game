extends SceneTree
## Review tool: films a played battle, computer against computer, frame by frame, for clips of
## the battlefield's animation. Not part of the game or the tests. Run it with a fixed frame rate
## so the film keeps time however slowly frames are saved, then join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_battle.gd -- out=/tmp/film a=librarian b=weirdboy stage=2 seconds=40 seed=3
##   ffmpeg -framerate 30 -i /tmp/film/%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 battle.mp4
## shots=1 saves only every 15th frame (a contact sheet's worth) instead of all of them.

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


func _run() -> void:
	for i in 5:
		await process_frame
	GameData.ensure_loaded()
	var battle := Balance.skirmish([_side(String(args["a"])), _side(String(args["b"]))], int(args["stage"]), int(args["seed"]))
	var scene: Node = load(SCENE).new()
	main.overlay.add_child(scene)
	scene.setup(battle, {"attacker": "ai", "defender": "ai"}, "attacker")
	scene.time_scale = float(args["speed"])
	var closed := [false]
	scene.done.connect(func(): closed[0] = true)
	scene.play.call_deferred()
	var frames := int(float(args["seconds"]) * float(args["fps"]))  # one frame per --fixed-fps tick
	var n := 0
	for f in frames:
		await process_frame
		if closed[0] or scene._ended:
			break
		if out_dir != "" and f % every == 0:
			root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, n], 0.9)
			n += 1
	print("saved %d frames" % n)
	quit(0)
