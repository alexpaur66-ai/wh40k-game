extends SceneTree
## Review tool: films the chapter openings (decision 0051). Not part of the game or the tests. Run it
## with a fixed frame rate; either save frames and join them with ffmpeg, or let Godot write a film
## with its sound:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_cinematic.gd -- out=/tmp/cine [chapters=1,6] [stills=1] [short=1]
##   ffmpeg -framerate 30 -i /tmp/cine/ch1_%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 ch1.mp4
##   xvfb-run ... --fixed-fps 30 --write-movie /tmp/cine/ch1.avi -s res://tools/dev/film_cinematic.gd -- chapters=1
## stills=1 saves one frame a second instead of every frame (none are saved without out=).
## chapters= counts from 1; short=1 plays the short cut ("Short great scenes").

var main: Node
var out_dir := ""
var chapters: Array = []
var stills := false
var short := false
var _n := 0
var _rec := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("chapters="):
			for c in a.substr(9).split(","):
				chapters.append(int(c) - 1)
		elif a == "stills=1":
			stills = true
		elif a == "short=1":
			short = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if _rec != "" and out_dir != "":
		var every := 30 if stills else 1
		if _n % every == 0:
			root.get_texture().get_image().save_jpg("%s/%s_%05d.jpg" % [out_dir, _rec, _n / every], 0.9)
		_n += 1
	return false


func _run() -> void:
	for i in 5:
		await process_frame
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Campaign.ensure_loaded()
	if chapters.is_empty():
		for i in Campaign.chapter_count():
			chapters.append(i)
	var cine = load("res://scripts/ui/chapter_cinematic.gd")
	cine.wanted = true
	var prefs = load("res://scripts/ui/prefs.gd")
	prefs.set_value("short_scenes", short)
	for i: int in chapters:
		_rec = "ch%d" % (i + 1)
		_n = 0
		var plan: Array = cine.make_plan(i, short)
		print("chapter %d: %d shots, %.1f s" % [i + 1, plan.size(), cine.length_of(plan)])
		var film: Control = await cine.play(main, i)
		_rec = ""
		if film != null:
			film.queue_free()
		for k in 3:
			await process_frame
	prefs.set_value("short_scenes", false)
	quit()
