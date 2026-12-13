extends SceneTree
## Review tool for decision 0052: stages the martyr's last blow, a wreck blowing apart, the fallen
## left on the field, a host's volley, its standard and the victors' cheer on the real battlefield
## (tests/ui_death_throes.gd) and saves a still of each moment; film=1 saves every frame too.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/death_throes_shots.gd -- out=/tmp/throes [film=1]
##   ffmpeg -framerate 30 -i /tmp/throes/film/%05d.jpg -c:v libx264 -pix_fmt yuv420p throes.mp4

const TestEnv := preload("res://tests/test_env.gd")
const SCENE := "res://scripts/ui/tactical_scene.gd"

var main: Node
var env
var shots_dir := ""
var _shot := 0
var _ok := true
var _film := false
var _frame := 0


func _initialize() -> void:
	env = TestEnv.new("death_throes_shots")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			shots_dir = a.substr(4)
		elif a == "film=1":
			_film = true
	DirAccess.make_dir_recursive_absolute(shots_dir + "/film")
	load("res://scripts/ui/prefs.gd").set_value("hints", false)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	if _film:
		RenderingServer.frame_post_draw.connect(_grab)
	_run.call_deferred()


func _grab() -> void:
	_frame += 1
	root.get_texture().get_image().save_jpg("%s/film/%05d.jpg" % [shots_dir, _frame], 0.9)


func _run() -> void:
	await _frames(5)
	var part = load("res://tests/ui_death_throes.gd").new()
	var done = await part.run(self)
	print("death throes shots: %s, %s" % ["ran" if done else "stopped", "all checks passed" if _ok else "SOME CHECKS FAILED"])
	quit(0 if _ok else 1)


func _open(battle: Dictionary, ctl: Dictionary, viewer: String, speed: float) -> Node:
	var scene: Node = load(SCENE).new()
	main.overlay.add_child(scene)
	scene.setup(battle, ctl, viewer)
	scene.time_scale = speed
	return scene


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		printerr("FAIL: " + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame


func _shot_as(name: String) -> void:
	await _frames(1)
	_shot += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [shots_dir, _shot, name])
