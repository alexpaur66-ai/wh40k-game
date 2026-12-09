extends SceneTree
## Review tool: films battle figures up close as they go through every animation (decision 0020):
## waiting, marching, a blow struck, a blow taken, a squad losing figures, and falling. Not part of
## the game or the tests. Figures come from Art.figure (battle models) or else Art.cutout, exactly as
## on the battlefield. Join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_figures.gd -- out=/tmp/figs ids=intercessors,boyz,seraphim,hero_canoness
##   ffmpeg -framerate 30 -i /tmp/figs/%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 figures.mp4

const SCENE := "res://scripts/ui/tactical_scene.gd"
const HEX := 92.0

var out_dir := ""
var ids: Array = ["intercessors", "boyz", "seraphim", "hero_captain"]
var toks: Array = []
var stage: Control
var _now := 0.0
var _frame := 0
var _cap := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out_dir = kv[1]
		elif kv.size() == 2 and kv[0] == "ids":
			ids = Array(kv[1].split(","))
	_run.call_deferred()


func _run() -> void:
	GameData.ensure_loaded()
	var view := Vector2(root.size)
	stage = Control.new()
	stage.size = view
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.draw.connect(_paint)
	root.add_child(stage)
	var tok_class = load(SCENE).Tok
	for i in ids.size():
		var id := String(ids[i])
		var t = tok_class.new()
		t.is_hero = id.begins_with("hero_")
		t.unit_id = "" if t.is_hero else id
		var u: Dictionary = {} if t.is_hero else GameData.unit(id)
		t.big = not t.is_hero and int(u.get("tier", 1)) >= 4
		t.count = 1 if t.is_hero or t.big else 12
		t.start = t.count
		t.side = "attacker" if i % 2 == 0 else "defender"
		t.face = 1.0
		t.pos = Vector2(lerpf(view.x * 0.11, view.x * 0.86, float(i) / maxf(1.0, ids.size() - 1.0)) - HEX * 0.6, view.y * 0.62)
		t.fig = Art.figure(id)
		if not t.fig.is_empty():
			t.rig = FigureRig.from_sheet(t.fig, not t.is_hero and not t.big)
		else:
			var row := Art.cutout_row(id)
			var many: bool = not t.is_hero and not t.big
			t.rig = FigureRig.from_cutout(Art.cutout(id), Art.cutout_mask(id), float(row.get("face", 1)), int(row.get("squad", 1)) if many else 1)
		toks.append(t)

	_cap = "Waiting"
	await _hold(1.6)
	_cap = "Marching"
	for t in toks:
		_march(t, 1.0)
	await _hold(1.6)
	for t in toks:
		t.face = -1.0
		_march(t, -1.0)
	await _hold(1.6)
	for t in toks:
		t.face = 1.0
	_cap = "Striking"
	for t in toks:
		_strike(t)
	await _hold(1.4)
	_cap = "Struck"
	for t in toks:
		_struck(t)
	await _hold(1.2)
	_cap = "Losing models"
	for t in toks:
		if t.count > 1:
			_tw().tween_property(t, "count", 3, 1.2)
		_struck(t)
	await _hold(1.8)
	_cap = "Falling"
	for t in toks:
		t.alive = false
		t.pose = "death"
		var tw := _tw()
		tw.tween_interval(0.7)
		tw.tween_property(t, "burn", 0.85, 0.5)
		tw.tween_property(t, "alpha", 0.0, 0.4)
	await _hold(2.2)
	quit(0)


func _tw() -> Tween:
	return stage.create_tween()


func _march(t, dir: float) -> void:
	var step := 0.17
	for i in 8:
		var tw := _tw()
		tw.tween_interval(step * i)
		tw.tween_callback(func(): t.pose = "move" if i % 2 == 0 else "idle")
		tw.tween_property(t, "pos", t.pos + Vector2(dir * HEX * 0.17 * (i + 1), 0), step)
		tw.parallel().tween_property(t, "lift", HEX * 0.1, step * 0.5).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(t, "lean", dir * 0.07 + (0.05 if i % 2 == 0 else -0.05), step * 0.5)
		tw.tween_property(t, "lift", 0.0, step * 0.5).set_trans(Tween.TRANS_SINE)
	var end := _tw()
	end.tween_interval(step * 8 + 0.05)
	end.tween_callback(func(): t.pose = "idle")
	end.tween_property(t, "lean", 0.0, 0.12)


func _strike(t) -> void:
	t.pose = "attack"
	var tw := _tw()
	tw.tween_property(t, "lift", HEX * 0.14, 0.1)
	tw.parallel().tween_property(t, "lean", -0.065, 0.1)
	tw.tween_property(t, "offset", Vector2(HEX * 0.7, 0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(t, "lean", 0.13, 0.11)
	tw.tween_property(t, "offset", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(t, "lift", 0.0, 0.15)
	tw.parallel().tween_property(t, "lean", 0.0, 0.2)
	tw.tween_callback(func(): t.pose = "idle")


func _struck(t) -> void:
	t.pose = "hit"
	t.face = 1.0
	t.flash_col = Color(1.0, 0.42, 0.32)
	t.flash = 0.75
	var tw := _tw()
	tw.tween_property(t, "flash", 0.0, 0.25)
	var sh := _tw()
	for i in 3:
		sh.tween_property(t, "offset", Vector2(-6.0 * (3 - i), randf_range(-2, 2)), 0.035)
	sh.tween_property(t, "offset", Vector2.ZERO, 0.12)
	var back := _tw()
	back.tween_interval(0.45)
	back.tween_callback(func(): t.pose = "idle")


func _hold(sec: float) -> void:
	var frames := int(sec * 30.0)
	for f in frames:
		_now += 1.0 / 30.0
		stage.queue_redraw()
		await process_frame
		if out_dir != "":
			root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, _frame], 0.9)
		_frame += 1


func _paint() -> void:
	var view := stage.size
	stage.draw_rect(Rect2(Vector2.ZERO, view), Color(0.16, 0.13, 0.1))
	var ground := Art.terrain(".", 1)
	if ground != null:
		stage.draw_texture_rect(ground, Rect2(Vector2(0, view.y * 0.45), Vector2(view.x, view.y * 0.55)), true, Color(0.6, 0.56, 0.5))
	var font := ThemeDB.fallback_font
	stage.draw_string(font, Vector2(40, 70), _cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.95, 0.82, 0.5))
	for t in toks:
		var foot: Vector2 = t.pos + t.offset + Vector2(0, -float(t.lift))
		var sw := HEX * 0.9
		stage.draw_set_transform(t.pos + t.offset, 0.0, Vector2(1.0, 0.34))
		stage.draw_circle(Vector2.ZERO, sw, Color(0, 0, 0, 0.45 * float(t.alpha)))
		stage.draw_set_transform(Vector2.ZERO)
		var h := HEX * (3.0 if t.big else 2.5) * (1.12 if t.is_hero else 1.0)
		t.rig.draw(stage, t, foot, h, HEX * (3.2 if t.big else 2.6), HEX, _now, 1.0, Color(0, 0, 0, 0.5))
		stage.draw_string(font, t.pos + Vector2(-HEX, HEX * 0.7), String(ids[toks.find(t)]), HORIZONTAL_ALIGNMENT_CENTER, HEX * 2.0, 22, Color(0.9, 0.85, 0.75))
