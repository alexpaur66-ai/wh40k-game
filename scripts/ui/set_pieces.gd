class_name SetPieces
extends Node
## The great scenes of a battle (decision 0036): each of the seven level 4 powers as a directed
## scene of about five seconds, an entrance for each of the four monster lords, and a hero's
## fall. In each, the field darkens around its actors (a veil under the effects, so the power
## burns bright in the dark), bars close in from above and below, the camera pulls back or
## leans in, the music falls silent, the thing arrives, the music slams back, and the ground
## keeps the mark for the rest of the battle. Space, Esc or Enter skips a scene; the settings'
## "Short great scenes" plays a quicker cut. Looks and sound only: the rules are TacticalBattle's
## and the numbers still come from the battle's own events.
##
## It also steers the battle's music (BattleMusic): muster, clash, last stand, lord themes.
##
## The battlefield (TacticalScene) owns one and calls it at a handful of moments:
##   pieces.attach(scene)                  # once its stage is built
##   pieces.begin_battle()                 # battle is joined: the muster plays
##   var held := pieces.hold_lords()       # before the hosts march in
##   await pieces.lords_enter(held)        # after: each monster lord makes its entrance
##   if pieces.stages(e): await pieces.power(e)   # a great power, instead of the plain look
##   await pieces.hero_fall(tok)           # a hero has fallen
##   pieces.after_event(e)                 # after each event: the music follows the fight
##   pieces.end_battle()                   # the end screens take the music

## The great powers: the dark that falls ("shade", how deep: "dark") and the colour of their light.
const LOOKS := {
	"orbital_bombardment": {"shade": Color(0.06, 0.012, 0.0), "light": Color(1.0, 0.6, 0.32), "dark": 0.62},
	"vortex_of_doom": {"shade": Color(0.008, 0.014, 0.06), "light": Color(0.55, 0.72, 1.0), "dark": 0.68},
	"foot_of_gork": {"shade": Color(0.02, 0.035, 0.0), "light": Color(0.62, 1.0, 0.35), "dark": 0.6},
	"gift_of_chaos": {"shade": Color(0.06, 0.0, 0.045), "light": Color(0.86, 0.38, 1.0), "dark": 0.66},
	"dark_apotheosis": {"shade": Color(0.07, 0.0, 0.012), "light": Color(1.0, 0.32, 0.36), "dark": 0.72},
	"spirit_of_the_martyr": {"shade": Color(0.035, 0.024, 0.0), "light": Color(1.0, 0.86, 0.5), "dark": 0.56},
	"green_tide": {"shade": Color(0.012, 0.03, 0.0), "light": Color(0.58, 1.0, 0.32), "dark": 0.5},
}
## The four monster lords (data/neutrals.json's bosses) and the colour of their coming.
const LORDS := {
	"great_unclean_one": {"shade": Color(0.02, 0.035, 0.004), "light": Color(0.72, 0.92, 0.3), "dark": 0.68},
	"patriarch": {"shade": Color(0.024, 0.0, 0.04), "light": Color(0.78, 0.46, 1.0), "dark": 0.8},
	"necron_overlord": {"shade": Color(0.0, 0.03, 0.016), "light": Color(0.42, 1.0, 0.56), "dark": 0.72},
	"hive_tyrant": {"shade": Color(0.04, 0.01, 0.03), "light": Color(0.95, 0.52, 0.78), "dark": 0.66},
}
const FALL_LOOK := {"shade": Color(0.012, 0.01, 0.018), "light": Color(1.0, 0.9, 0.68), "dark": 0.58}
const VEIL_SHADER := preload("res://scripts/ui/set_piece_veil.gdshader")

var ts: TacticalScene
var music := BattleMusic.new()
var veil: ColorRect           # the dark over the field, under the effects
var scars: Scars              # the marks left on the ground, under the figures
var lights: Lights            # shafts of light, reticles, eyes in the dark: over the veil
var _busy := false
var _skip := false
var _tws: Array = []
var _bars: Array = []
var _card: Control
var _saved_speed := -1.0
var _slow_left := 0.0         # seconds of slow motion still to run (unscaled)
var _pending: Array = []      # marks this scene will leave, placed at its blow or when it ends
var _had := {}                # token key -> its strength when first seen (for the music)
var _worked := {}             # "<side>:<power>" -> true: a great power's full scene plays once a battle
var _again := false           # this scene is a power worked before in this battle: the short cut


# --- Layers ------------------------------------------------------------------------

## The marks the great scenes leave on the ground, drawn under the figures until the battle ends.
class Scars:
	extends Control
	var items: Array = []     # {"k", "p", "s", "col", "born"}; temporary ones also "dur"
	var t := 0.0
	var time_scale := 1.0
	var glow: Control

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow = Control.new()
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = add
		glow.draw.connect(_draw_glow)
		add_child(glow)

	func add(k: String, p: Vector2, s: float, col: Color, dur := -1.0) -> void:
		items.append({"k": k, "p": p, "s": s, "col": col, "born": t, "dur": dur})
		queue_redraw()
		glow.queue_redraw()

	func _process(delta: float) -> void:
		if items.is_empty():
			return
		t += delta * time_scale
		items = items.filter(func(it: Dictionary) -> bool: return float(it["dur"]) < 0.0 or t - float(it["born"]) < float(it["dur"]))
		queue_redraw()
		glow.queue_redraw()

	func _draw() -> void:
		var soft := FxLayer.soft_tex()
		for it: Dictionary in items:
			var p: Vector2 = it["p"]
			var s: float = it["s"]
			var age: float = t - float(it["born"])
			var a := minf(1.0, age * 3.0)
			match String(it["k"]):
				"crater":
					_blot(soft, p, 46.0 * s, Color(0.03, 0.022, 0.016, 0.85 * a))
					_blot(soft, p, 30.0 * s, Color(0.0, 0.0, 0.0, 0.7 * a))
					_ring(p, 30.0 * s, Color(0.42, 0.33, 0.24, 0.55 * a), 3.0 * s)
					for i in 7:
						var off := Vector2.from_angle(i * 0.9 + p.x) * 44.0 * s
						_blot(soft, p + Vector2(off.x, off.y * 0.42), 9.0 * s, Color(0.05, 0.04, 0.03, 0.6 * a))
				"footprint":
					var c := Color(0.02, 0.018, 0.012, 0.82 * a)
					var r := 34.0 * s
					_blot(soft, p + Vector2(0, r * 0.18), r * 1.15, Color(0.03, 0.026, 0.018, 0.5 * a))
					_oval(p + Vector2(0, r * 0.25), Vector2(r * 0.95, r * 0.48), c)                 # the ball of the foot
					_oval(p + Vector2(-r * 0.05, r * 0.72), Vector2(r * 0.55, r * 0.26), c)        # the heel, nearer the eye
					for i in 4:                                                                   # the toes, further off
						var tx := (-0.72 + i * 0.48) * r
						_oval(p + Vector2(tx, -r * 0.28 - absf(i - 1.5) * r * 0.05), Vector2(r * 0.2, r * 0.11), c)
					_ring(p + Vector2(0, r * 0.25), r * 1.1, Color(0.4, 0.33, 0.22, 0.35 * a), 2.0 * s)
				"warp", "chaos", "holy":
					_blot(soft, p, 38.0 * s, Color(0.02, 0.01, 0.03, 0.55 * a) if it["k"] != "holy" else Color(0.05, 0.04, 0.02, 0.35 * a))
				"trample":
					for i in 5:
						var o := Vector2((i - 2) * 18.0 * s, sin(i * 2.3 + p.x) * 6.0 * s)
						_blot(soft, p + o, 16.0 * s, Color(0.06, 0.05, 0.03, 0.5 * a))
				"sludge":
					_blot(soft, p, 52.0 * s, Color(0.05, 0.07, 0.01, 0.75 * a))
					_blot(soft, p, 30.0 * s, Color(0.02, 0.04, 0.0, 0.7 * a))
				"shadow":
					# a great shadow falling on the ground, darker and wider as it comes down
					var k: float = clampf(age / maxf(0.01, float(it["dur"])), 0.0, 1.0)
					var col: Color = it["col"]
					var r := lerpf(20.0, 70.0, k * k) * s
					_blot(soft, p, r, Color(col, lerpf(0.1, 0.8, k)))
					# its edge caught by the fires, so it reads on dark ground
					_ring(p, r * 0.78, Color(0.75, 0.62, 0.42, 0.4 * k), 2.0 * s)

	func _draw_glow() -> void:
		var soft := FxLayer.soft_tex()
		for it: Dictionary in items:
			var p: Vector2 = it["p"]
			var s: float = it["s"]
			var age: float = t - float(it["born"])
			var col: Color = it["col"]
			var a := minf(1.0, age * 2.0)
			var breathe := 0.75 + 0.25 * sin(t * 2.2 + p.x * 0.05)
			match String(it["k"]):
				"crater":
					var heat := clampf(1.0 - age / 8.0, 0.0, 1.0)
					if heat > 0.0:
						glow.draw_texture_rect(soft, _flat(p, 30.0 * s), false, Color(1.0, 0.42, 0.12, 0.55 * heat))
				"warp":
					glow.draw_set_transform(p, 0.0, Vector2(1.0, 0.42))
					var rot := t * 0.35
					_glow_ring(Vector2.ZERO, 44.0 * s, Color(col, 0.42 * a * breathe), 2.2)
					_glow_ring(Vector2.ZERO, 30.0 * s, Color(col, 0.28 * a * breathe), 1.6)
					for i in 6:
						var q := Vector2.from_angle(rot + i * TAU / 6.0)
						glow.draw_line(q * 30.0 * s, q * 44.0 * s, Color(col, 0.4 * a * breathe), 1.6, true)
					glow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					glow.draw_texture_rect(soft, _flat(p, 40.0 * s), false, Color(col, 0.16 * a * breathe))
				"chaos":
					# the eight-pointed star burned into the ground
					glow.draw_set_transform(p, 0.0, Vector2(1.0, 0.42))
					var r := 40.0 * s
					for i in 8:
						var d := Vector2.from_angle(i * TAU / 8.0)
						var n := d.orthogonal()
						var tip := d * r
						glow.draw_line(d * r * 0.18, tip, Color(col, 0.5 * a * breathe), 2.2, true)
						glow.draw_line(tip, tip - d * r * 0.2 + n * r * 0.1, Color(col, 0.5 * a * breathe), 2.0, true)
						glow.draw_line(tip, tip - d * r * 0.2 - n * r * 0.1, Color(col, 0.5 * a * breathe), 2.0, true)
					_glow_ring(Vector2.ZERO, r * 0.18, Color(col, 0.5 * a * breathe), 2.0)
					glow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					glow.draw_texture_rect(soft, _flat(p, 36.0 * s), false, Color(col, 0.14 * a * breathe))
				"holy":
					glow.draw_texture_rect(soft, _flat(p, 46.0 * s), false, Color(col, 0.22 * a * breathe))
					glow.draw_set_transform(p, 0.0, Vector2(1.0, 0.42))
					_glow_ring(Vector2.ZERO, 36.0 * s, Color(col, 0.34 * a * breathe), 1.8)
					glow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				"sludge":
					glow.draw_texture_rect(soft, _flat(p, 34.0 * s), false, Color(col, 0.12 * a * breathe))

	func _flat(p: Vector2, r: float) -> Rect2:
		return Rect2(p - Vector2(r, r * 0.42), Vector2(r, r * 0.42) * 2.0)

	func _blot(soft: Texture2D, p: Vector2, r: float, c: Color) -> void:
		draw_texture_rect(soft, _flat(p, r), false, c)

	func _oval(p: Vector2, r: Vector2, c: Color) -> void:
		var pts := PackedVector2Array()
		for i in 20:
			pts.append(p + Vector2(cos(i * TAU / 20.0) * r.x, sin(i * TAU / 20.0) * r.y))
		draw_colored_polygon(pts, c)

	func _ring(p: Vector2, r: float, c: Color, w: float) -> void:
		var pts := PackedVector2Array()
		for i in 33:
			pts.append(p + Vector2(cos(i * TAU / 32.0) * r, sin(i * TAU / 32.0) * r * 0.42))
		draw_polyline(pts, c, w, true)

	func _glow_ring(p: Vector2, r: float, c: Color, w: float) -> void:
		var pts := PackedVector2Array()
		for i in 33:
			pts.append(p + Vector2.from_angle(i * TAU / 32.0) * r)
		glow.draw_polyline(pts, c, w, true)


## Light added over the veil: shafts from the sky, the reticles of an orbital strike, eyes in the dark.
class Lights:
	extends Control
	var items: Array = []     # {"k", "p", "w", "col", "t", "dur", "delay"}
	var time_scale := 1.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func add(k: String, p: Vector2, w: float, col: Color, dur: float, delay := 0.0) -> void:
		items.append({"k": k, "p": p, "w": w, "col": col, "t": -delay, "dur": maxf(0.05, dur)})

	func clear() -> void:
		items.clear()
		queue_redraw()

	func _process(delta: float) -> void:
		if items.is_empty():
			return
		for it: Dictionary in items:
			it["t"] = float(it["t"]) + delta * time_scale
		items = items.filter(func(it: Dictionary) -> bool: return float(it["t"]) < float(it["dur"]))
		queue_redraw()

	func _draw() -> void:
		var soft := FxLayer.soft_tex()
		for it: Dictionary in items:
			var t: float = it["t"]
			if t < 0.0:
				continue
			var f := t / float(it["dur"])
			var p: Vector2 = it["p"]
			var w: float = it["w"]
			var col: Color = it["col"]
			match String(it["k"]):
				"shaft":
					# a beam from above the field down to `p`: swells in fast, thins and fades
					var a := minf(1.0, f * 8.0) * pow(1.0 - f, 1.3)
					var ww := w * (1.0 - 0.45 * f)
					var top := p.y - 1400.0
					_beam(p, top, ww * 2.6, Color(col, 0.16 * a))
					_beam(p, top, ww, Color(col, 0.5 * a))
					_beam(p, top, ww * 0.28, Color(col.lightened(0.6), 0.9 * a))
					draw_texture_rect(soft, Rect2(p - Vector2(w * 1.6, w * 0.7), Vector2(w * 3.2, w * 1.4)), false, Color(col, 0.6 * a))
				"pillar":
					# a broad, soft column of light that holds: heaven opening, the warp pouring down
					var a := minf(1.0, f * 3.0) * minf(1.0, (1.0 - f) * 3.0)
					var top := p.y - 1400.0
					_beam(p, top, w, Color(col, 0.22 * a))
					_beam(p, top, w * 0.45, Color(col, 0.3 * a))
					draw_texture_rect(soft, Rect2(p - Vector2(w, w * 0.4), Vector2(w * 2.0, w * 0.8)), false, Color(col, 0.45 * a))
				"reticle":
					# a designator's mark: a ring that tightens on the target and a thin beam to the sky
					var a := minf(1.0, f * 6.0) * minf(1.0, (1.0 - f) * 4.0)
					var r := w * lerpf(1.6, 0.8, minf(1.0, f * 2.5))
					var blink := 0.6 + 0.4 * (1.0 if fmod(t * 6.0, 1.0) < 0.6 else 0.0)
					var pts := PackedVector2Array()
					for i in 33:
						pts.append(p + Vector2(cos(i * TAU / 32.0) * r, sin(i * TAU / 32.0) * r * 0.42))
					draw_polyline(pts, Color(col, 0.85 * a * blink), 2.0, true)
					for i in 4:
						var d := Vector2.from_angle(i * PI / 2.0)
						draw_line(p + Vector2(d.x, d.y * 0.42) * r * 0.6, p + Vector2(d.x, d.y * 0.42) * r * 1.25, Color(col, 0.85 * a * blink), 2.0, true)
					draw_line(p, p - Vector2(0, 1400), Color(col, 0.35 * a), 1.2, true)
					draw_texture_rect(soft, Rect2(p - Vector2(6, 6), Vector2(12, 12)), false, Color(col, 0.9 * a * blink))
				"eyes":
					# two eyes opening in the dark
					var a := minf(1.0, f * 4.0) * minf(1.0, (1.0 - f) * 5.0)
					var open := minf(1.0, f * 3.0)
					for sx in [-1.0, 1.0]:
						var e := p + Vector2(sx * w, 0)
						draw_texture_rect(soft, Rect2(e - Vector2(w * 0.9, w * 0.5), Vector2(w * 1.8, w)), false, Color(col, 0.5 * a))
						draw_texture_rect(soft, Rect2(e - Vector2(w * 0.45, w * 0.12 * open), Vector2(w * 0.9, w * 0.24 * open)), false, Color(col.lightened(0.5), 1.0 * a))

	func _beam(p: Vector2, top: float, w: float, c: Color) -> void:
		var pts := PackedVector2Array([Vector2(p.x - w * 0.5, top), Vector2(p.x + w * 0.5, top), Vector2(p.x + w * 0.5, p.y), Vector2(p.x - w * 0.5, p.y)])
		var clear := Color(c, 0.0)
		draw_polygon(pts, PackedColorArray([clear, clear, c, c]))


# --- Setting up --------------------------------------------------------------------

## Puts the layers on the battlefield's stage: the scars over the ground effects and under the
## figures, the veil over the figures and under the effects, the light over the veil.
func attach(scene: TacticalScene) -> void:
	ts = scene
	scene.add_child(self)
	var stage: Control = ts._stage
	scars = Scars.new()
	stage.add_child(scars)
	stage.move_child(scars, ts._unit_layer.get_index())
	veil = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = VEIL_SHADER
	veil.material = mat
	veil.visible = false
	stage.add_child(veil)
	stage.move_child(veil, ts._vfx.get_index())
	lights = Lights.new()
	stage.add_child(lights)
	stage.move_child(lights, ts._vfx.get_index())


func _process(delta: float) -> void:
	if ts == null or ts._vfx == null:
		return
	scars.time_scale = ts._vfx.time_scale
	lights.time_scale = ts._vfx.time_scale
	if veil.visible:
		(veil.material as ShaderMaterial).set_shader_parameter("size", veil.size)
	if _slow_left > 0.0:
		_slow_left -= delta / maxf(Engine.time_scale, 0.01)
		if _slow_left > 0.0:
			return
		_slow_left = 0.0
		var tw := _tw()
		tw.set_ignore_time_scale(true)
		tw.tween_method(func(v: float): Engine.time_scale = v, Engine.time_scale, 1.0, 0.35)


func _exit_tree() -> void:
	reset()


## True while a great scene plays (Space, Esc and Enter skip it).
func playing() -> bool:
	return _busy


func skip() -> void:
	if _busy:
		_skip = true


## Ends whatever scene is playing at once and puts the field back (the marks stay).
func reset() -> void:
	for tw in _tws:
		if tw != null and tw.is_valid():
			tw.kill()
	_tws.clear()
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	_slow_left = 0.0
	if veil != null:
		_set_veil(0.0)
		veil.visible = false
	if lights != null:
		lights.clear()
	for b in _bars:
		if is_instance_valid(b):
			b.queue_free()
	_bars.clear()
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null
	_place_marks()
	if ts != null and _saved_speed > 0.0:
		ts._speed = _saved_speed
	_saved_speed = -1.0
	if _busy:
		music.release(0.3)
	_busy = false
	_skip = false
	_again = false


# --- What the battlefield calls -----------------------------------------------------

static func is_great(power_id: String) -> bool:
	return LOOKS.has(power_id) and int(GameData.powers.get(power_id, {}).get("level", 0)) >= 4


## True when this event is a great power this scene stages (not while the battle hurries).
func stages(e: Dictionary) -> bool:
	return ts != null and not ts._fast and String(e.get("t", "")) == "power" and is_great(String(e.get("power", "")))


## Battle is joined: the muster plays.
func begin_battle() -> void:
	_worked.clear()
	music = BattleMusic.new()
	music.start()


## The battle is over: the end screens take the music.
func end_battle() -> void:
	music.stop()


## After each event the battlefield has shown: the clash comes with the first blow, the last
## stand when a side is nearly spent, and a fallen lord takes its theme with it.
func after_event(e: Dictionary) -> void:
	if not music.driving or ts == null:
		return
	var kind := String(e.get("t", ""))
	if kind in ["hit", "back", "psy"] or (kind == "power" and String(e.get("kind", "")) in ["blast", "curse"]):
		music.blooded()
	if music.lord != "" and not _lord_alive(music.lord):
		music.lord_falls()
	var left := _strengths()
	music.strength(float(left[0]), float(left[1]))


## The monster lord's unit id of a token, or "".
static func lord_of(t: TacticalScene.Tok) -> String:
	if t == null or t.is_hero or not LORDS.has(t.unit_id):
		return ""
	return t.unit_id if GameData.is_boss(t.unit_id) else ""


## Takes the monster lords off the field while the hosts march in, so each can make its
## entrance after. Returns them for lords_enter().
func hold_lords() -> Array:
	var held: Array = []
	if ts == null or ts._fast:
		return held
	for k in ts._toks.keys():
		var t: TacticalScene.Tok = ts._toks[k]
		if lord_of(t) != "":
			held.append(t)
			ts._toks.erase(k)
	return held


## Puts the held lords back, each with its entrance.
func lords_enter(held: Array) -> void:
	for t: TacticalScene.Tok in held:
		ts._toks[t.key] = t
		t.offset = Vector2.ZERO
		t.alpha = 0.0 if not ts._fast else 1.0
	for t: TacticalScene.Tok in held:
		if ts._fast or ts._aborted:
			t.alpha = 1.0
			t.lift = 0.0
			t.burn = 0.0
			music.lord_enters(t.unit_id)
			continue
		await _lord_entrance(t)


# --- The scenes' frame --------------------------------------------------------------

func _short() -> bool:
	return _again or Prefs.short_scenes()


## Seconds of a scene at the battle's pace (the scene never runs faster than 2x), for tweens and
## waits. The effect layers, the marks and the camera already run at that pace: they take plain
## seconds.
func _d(sec: float) -> float:
	return ts._dt(sec)


## Waits `sec` (at the battle's pace, not slowed by slow motion) or until the scene is skipped.
func _beat(sec: float) -> void:
	if _skip or ts._fast or ts._aborted or sec <= 0.0:
		return
	var left := _d(sec)
	while left > 0.0 and not _skip and not ts._fast and not ts._aborted:
		await get_tree().process_frame
		left -= get_process_delta_time() / maxf(Engine.time_scale, 0.01)


func _tw() -> Tween:
	var tw := create_tween()
	_tws.append(tw)
	if _tws.size() > 48:
		_tws = _tws.filter(func(t): return t != null and t.is_valid())
	return tw


## Runs `f` after `sec` of the scene, unless the scene is skipped first.
func _at(sec: float, f: Callable) -> void:
	var tw := _tw()
	tw.tween_interval(maxf(0.001, _d(sec)))
	tw.tween_callback(func():
		if not _skip and not ts._fast:
			f.call())


## The dark falls, the bars close in, the music stops and the title is shown.
func _open(look: Dictionary, spots: Array, title: String, over: String, line: String, around: Array = []) -> void:
	_busy = true
	_skip = false
	_saved_speed = ts._speed
	ts._speed = minf(ts._speed, 2.0)
	music.hush(_d(0.35))
	var shade: Color = look["shade"]
	var mat := veil.material as ShaderMaterial
	mat.set_shader_parameter("shade", shade)
	for i in 3:
		var sp := Vector3(-9999.0, -9999.0, 1.0)
		if i < spots.size():
			var p: Vector2 = spots[i]
			sp = Vector3(p.x, p.y, ts._hex * (2.1 if i == 0 else 1.8))
		mat.set_shader_parameter(["spot_a", "spot_b", "spot_c"][i], sp)
	veil.visible = true
	var tw := _tw()
	tw.tween_method(_set_veil, 0.0, float(look["dark"]) * (0.85 if _short() else 1.0), _d(0.45)).set_trans(Tween.TRANS_SINE)
	if not _short():
		_bars_in()
	if title != "":
		_card_in(title, over, line, look["light"], around if not around.is_empty() else spots.slice(-1))


## The dark lifts, the bars part and the music comes back over `back` seconds.
func _close(back := 0.25) -> void:
	_place_marks()
	if _skip:
		# Skipped: what the scene had in the air is cut, the field is put back at once.
		ts._vfx.clear()
		lights.clear()
		for tw in _tws:
			if tw != null and tw.is_valid():
				tw.kill()
		_tws.clear()
		if Engine.time_scale != 1.0:
			Engine.time_scale = 1.0
		_slow_left = 0.0
		ts._cam.reset()
		_settle()
	var tw := _tw()
	tw.tween_method(_set_veil, _veil_amount(), 0.0, _d(0.2 if _skip else 0.55)).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): veil.visible = false)
	_bars_out()
	_card_out()
	music.release(_d(back))
	if _saved_speed > 0.0:
		# The player may have changed the speed meanwhile: keep theirs.
		if is_equal_approx(ts._speed, minf(_saved_speed, 2.0)):
			ts._speed = _saved_speed
		_saved_speed = -1.0
	ts._cam.release_hold(0.6)
	_busy = false
	_skip = false
	_again = false


## A skipped scene's tweens are cut before they finish: put back what they would have put
## back (a caster in the air or still striking, a hopping or writhing figure, a flash, a lit sky).
func _settle() -> void:
	if ts._tint != null:
		ts._tint.color.a = 0.0
	if ts._backdrop != null:
		ts._backdrop.modulate = Color(1.0, 1.0, 1.0, ts._backdrop.modulate.a)
	for k in ts._toks:
		var t: TacticalScene.Tok = ts._toks[k]
		if not t.alive:
			continue
		t.lift = 0.0
		t.tilt = 0.0
		t.flash = 0.0
		t.burn = 0.0
		t.alpha = 1.0
		ts._to_idle(t, "attack")


func _set_veil(v: float) -> void:
	(veil.material as ShaderMaterial).set_shader_parameter("amount", v)


func _veil_amount() -> float:
	return float((veil.material as ShaderMaterial).get_shader_parameter("amount"))


func _bars_in() -> void:
	var h := ts._view.y * 0.085
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color(0.0, 0.0, 0.0, 0.94)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		b.offset_left = 0.0
		b.offset_right = 0.0
		b.offset_top = 0.0 if top else 0.0
		b.offset_bottom = 0.0
		ts.add_child(b)
		_bars.append(b)
		var tw := _tw()
		if top:
			tw.tween_property(b, "offset_bottom", h, _d(0.4)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(b, "offset_top", -h, _d(0.4)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _bars_out() -> void:
	for b in _bars:
		if not is_instance_valid(b):
			continue
		var bar: ColorRect = b
		var tw := create_tween()
		tw.tween_property(bar, "modulate:a", 0.0, _d(0.35))
		tw.tween_callback(bar.queue_free)
	_bars.clear()


## The scene's title, in the upper or the lower part of the field, whichever hides fewer
## figures and none of `focus` (the points the scene looks at; on a tie, the half away from
## them): who works it (small), its name (large) and its line from the game's own texts (small).
func _card_in(title: String, over: String, line: String, col: Color, focus: Array = []) -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_left = TacticalScene.SIDE_W + 10.0
	box.offset_right = -TacticalScene.SIDE_W - 10.0
	if over != "":
		var o := ts._outlined_label(over.to_upper(), 20, UIKit.PARCHMENT)
		o.add_theme_font_override("font", UIKit.caps_font(3))
		box.add_child(o)
	# Large, but no wider than about two thirds of the field: a long name ("Chaos Lord Vorkan
	# the Unbound has fallen") comes down a size or a few.
	var size := 62
	var room := (ts._view.x - 2.0 * TacticalScene.SIDE_W) * 0.66
	var wide := UIKit.display_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	while size > 30 and wide > room:
		size -= 2
		wide = UIKit.display_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var big := ts._outlined_label(title, size, col.lerp(UIKit.GOLD_HI, 0.35))
	box.add_child(big)
	if line != "":
		var l := ts._outlined_label(line, 20, UIKit.PARCHMENT.darkened(0.1))
		l.add_theme_font_override("font", UIKit.body_font())
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
		wide = maxf(wide, minf(room, UIKit.body_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x))
	var tall := (26.0 if over != "" else 0.0) + size * 1.3 + (30.0 if line != "" else 0.0)
	var top := ts._view.y * 0.12
	var low := ts._view.y - TacticalScene.BOTTOM_H - 176.0
	var y := top if _card_score(top, wide, tall, focus, false) <= _card_score(low, wide, tall, focus, true) else low
	box.offset_top = y
	box.offset_bottom = y + 170.0
	box.modulate.a = 0.0
	ts.add_child(box)
	box.scale = Vector2(1.06, 1.06)
	box.pivot_offset = Vector2((ts._view.x - 2.0 * TacticalScene.SIDE_W - 20.0) / 2.0, 85.0)
	_card = box
	# In for a breath, then gone before the blow, so the title never hides what it names.
	var tw := _tw()
	var grow := 0.6 if _short() else 1.4
	tw.tween_interval(_d(0.25))
	tw.tween_property(box, "modulate:a", 1.0, _d(0.3))
	tw.parallel().tween_property(box, "scale", Vector2.ONE, _d(grow)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(_d(0.0 if _short() else 0.35))
	tw.tween_property(box, "modulate:a", 0.0, _d(0.45))


## How badly a title `wide` x `tall` whose box starts at `y` would sit: one point for every
## figure it would hide, many for hiding what the scene looks at, half a point for being on the
## side the scene looks at (`low` says which side this is).
func _card_score(y: float, wide: float, tall: float, focus: Array, low: bool) -> float:
	var cx := ts._view.x / 2.0
	var mid := y + 85.0
	var r := Rect2(cx - wide / 2.0 - 10.0, mid - tall / 2.0, wide + 20.0, tall)
	var score := 0.0
	for k in ts._toks:
		var t: TacticalScene.Tok = ts._toks[k]
		if not t.alive or t.alpha <= 0.05:
			continue
		var c := ts._chest(t)
		var f := ts._foot(t)
		if r.intersects(Rect2(c.x - ts._hex * 0.7, c.y - ts._hex * 0.8, ts._hex * 1.4, f.y - c.y + ts._hex * 1.0)):
			score += 1.0
	var fy := 0.0
	for p: Vector2 in focus:
		fy += p.y
		if r.grow(ts._hex * 0.5).has_point(p):
			score += 50.0
	if not focus.is_empty() and (fy / focus.size() >= ts._view.y * 0.45) == low:
		score += 0.5
	return score


func _card_out() -> void:
	if _card == null or not is_instance_valid(_card):
		_card = null
		return
	var c := _card
	_card = null
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 0.0, _d(0.25))
	tw.tween_callback(c.queue_free)


## `p` moved in, if need be, so that an effect reaching `half` pixels to each side of it
## stays on the visible field (a target in a corner would have its vortex cut in half).
func _inside(p: Vector2, half: Vector2) -> Vector2:
	# The field, less what the side columns cover.
	var f := ts._field_rect().intersection(Rect2(TacticalScene.SIDE_W, 0.0, ts._view.x - 2.0 * TacticalScene.SIDE_W, ts._view.y))
	return Vector2(clampf(p.x, f.position.x + half.x, maxf(f.position.x + half.x, f.end.x - half.x)),
		clampf(p.y, f.position.y + half.y, maxf(f.position.y + half.y, f.end.y - half.y)))


## A mark this scene leaves, placed at its blow (or at the end if the scene is skipped first).
func _mark(k: String, p: Vector2, s: float, col: Color, delay := 0.0) -> void:
	var m := {"k": k, "p": p, "s": s, "col": col}
	_pending.append(m)
	_at(delay, func():
		if _pending.has(m):
			_pending.erase(m)
			scars.add(k, p, s, col))


func _place_marks() -> void:
	if scars == null:
		_pending.clear()
		return
	for m: Dictionary in _pending:
		scars.add(String(m["k"]), m["p"], float(m["s"]), m["col"])
	_pending.clear()


## The power's line in the game's own words: its text up to the first colon or full stop.
static func power_line(power_id: String) -> String:
	var text := String(GameData.powers.get(power_id, {}).get("text", ""))
	for stop in [":", ". "]:
		var i := text.find(stop)
		if i > 0:
			text = text.substr(0, i)
	return text.strip_edges().trim_suffix(".") + "." if text != "" else ""


## Slows the whole battlefield to `factor` for `real_sec` seconds of real time, then eases back.
func _slow_motion(factor: float, real_sec: float) -> void:
	if ts._fast or DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = factor
	_slow_left = real_sec


func _shake(amount: float, dir := Vector2.ZERO) -> void:
	ts._screen_shake(TacticalScene.SHAKE_MAX * amount, dir)


func _flash(col: Color, peak: float, dur: float) -> void:
	var tw := _tw()
	ts._tint.color = Color(col, 0.0)
	tw.tween_property(ts._tint, "color:a", peak, _d(0.05))
	tw.tween_property(ts._tint, "color:a", 0.0, _d(dur))


## The land behind the field lights up (a lance from orbit, a flash of the warp).
func _sky_flash(mult: float, dur: float) -> void:
	var tw := _tw()
	tw.tween_property(ts._backdrop, "modulate", Color(mult, mult * 0.94, mult * 0.9), _d(0.06))
	tw.tween_property(ts._backdrop, "modulate", Color.WHITE, _d(dur))


# --- The great powers ---------------------------------------------------------------

## A great power as a directed scene: the dark, the title, the caster gathering it, its arrival
## and the mark it leaves. The battlefield shows the numbers after, as for any power.
func power(e: Dictionary) -> void:
	var pid := String(e.get("power", ""))
	var look: Dictionary = LOOKS[pid]
	var col: Color = look["light"]
	var a: TacticalScene.Tok = ts._tok(e["side"], e.get("from", -1))
	var targets: Array = []
	for tg: Dictionary in e.get("targets", []):
		var t: TacticalScene.Tok = ts._tok(tg["side"], tg["slot"])
		if t != null:
			targets.append(t)
	var spots: Array = []
	if a != null:
		ts._active_key = a.key
		a.defending = false
		spots.append(ts._chest(a))
	if targets.size() == 1 and targets[0] != a:
		spots.append(ts._chest(targets[0]))
	# A power worked again in this battle (the Foot of Gork is not once a battle, and the
	# computer works it round after round) gets its full scene once; after that, the short cut.
	var worked_key := "%s:%s" % [e["side"], pid]
	_again = _worked.has(worked_key)
	_worked[worked_key] = true
	var around: Array = []
	if targets.size() > 1:
		for t: TacticalScene.Tok in targets:
			around.append(ts._chest(t))
	_open(look, spots, String(e.get("name", GameData.powers.get(pid, {}).get("name", ""))), a.name if a != null else "", power_line(pid), around)
	# The caster rises and gathers the power; the camera draws back to take in the field.
	var short := _short()
	if a != null:
		a.pose = "attack"
		var up := _tw()
		up.tween_property(a, "lift", ts._hex * 0.2, _d(0.35)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ts._cast_cue(a, col, true)
		ts._sheet(FxRecipes.power(pid, "buff")["cast"], a, {"size": 0.9})
	var f := ts._field_rect()
	ts._cam.hold(f.get_center(), -0.05, 0.7, 3.2 if not short else 0.9, 0.8)
	Audio.sfx("warp_blast" if FxRecipes.family(pid) in ["psy", "warp", "waaagh"] else "shrine", -10.0)
	await _beat(0.5 if short else 1.25)
	if not _skip:
		match pid:
			"orbital_bombardment":
				await _orbital(targets, col, short)
			"vortex_of_doom":
				await _vortex(a, targets, col, short)
			"foot_of_gork":
				await _foot_of_gork(targets, col, short)
			"gift_of_chaos":
				await _gift_of_chaos(a, targets, col, short)
			"dark_apotheosis":
				await _apotheosis(a, col, short)
			"spirit_of_the_martyr":
				await _martyr(a, e, col, short)
			"green_tide":
				await _green_tide(a, e, col, short)
	if a != null:
		var down := _tw()
		down.tween_property(a, "lift", 0.0, _d(0.25))
		down.tween_callback(ts._to_idle.bind(a, "attack"))
	for t: TacticalScene.Tok in targets:
		t.tilt = 0.0 if t.alive else t.tilt
	_close(0.12)


## Orbital Bombardment: designators mark every enemy, the sky lights up, and lances of fire
## come down one after another, each leaving a crater.
func _orbital(targets: Array, col: Color, short: bool) -> void:
	var red := Color(1.0, 0.22, 0.12)
	var k := 0
	for t: TacticalScene.Tok in targets:
		lights.add("reticle", ts._foot(t), ts._hex * 0.55, red, 1.3 if not short else 0.6, 0.07 * k)
		k += 1
	Audio.sfx("lasgun", -16.0)
	await _beat(0.35 if short else 1.0)
	if _skip:
		return
	_sky_flash(1.9, 0.9)
	Audio.sfx("battle_horn", -12.0)
	var gap := 0.08 if short else 0.17
	k = 0
	for t: TacticalScene.Tok in targets:
		var at := ts._foot(t)
		var delay := gap * k
		lights.add("shaft", at, ts._hex * 0.42, col.lerp(Color.WHITE, 0.4), 0.7, (delay))
		ts._sheet("lance_orbital", t, {"delay": delay, "size": 1.15})
		ts._sheet("pv_crater", t, {"delay": delay + 0.45, "size": 1.0})
		_at(delay + 0.4, func():
			Audio.sfx("explosion", -3.0)
			_shake(0.55)
			ts._vfx.dust(at, 1.4))
		_mark("crater", at, 1.0, col, delay + 0.45)
		k += 1
	await _beat(gap * targets.size() + 0.4)
	if _skip:
		return
	_flash(col, 0.15, 0.5)
	ts._cam.punch(ts._field_rect().get_center(), 0.05, 0.6)
	await _beat(0.35 if short else 0.6)


## Vortex of Doom: the air tears over the enemy's largest unit and swallows everything around it.
func _vortex(a: TacticalScene.Tok, targets: Array, col: Color, short: bool) -> void:
	if targets.is_empty():
		return
	var t: TacticalScene.Tok = targets[0]
	# The sheet's pivot is under the drawing; its hole sits 74 sheet pixels above it, and its
	# rings reach about 75 to each side and 35 above.
	var px := 1.5 * float(FxSheet.info("vortex").get("scale", 2.0)) * ts._vfx.sheet_scale
	var at := _inside(ts._chest(t), Vector2(75.0, 35.0) * px)
	ts._cam.hold(at, 0.06, 1.4 if not short else 0.4, 0.8, 0.6)
	ts._ground_fx.rune_circle(ts._foot(t), col, ts._hex * 1.7, 2.6 if not short else 1.0)
	ts._vfx.sheet("vortex", at + Vector2(0.0, 74.0 * px), {"hold": 2.2 if not short else 0.8, "size": 1.5, "fade": 0.4})
	Audio.sfx("warp_blast", -4.0)
	var n := 5 if not short else 2
	for i in n:
		_at(i * 0.38, func():
			ts._vfx.gather(at, col, 36, ts._hex * 4.2, 0.75)
			ts._vfx.gather(at, Color(0.35, 0.3, 0.26), 14, ts._hex * 3.2, 0.85)
			_shake(0.15 + 0.1 * i)
			if a != null:
				ts._vfx.lightning(ts._chest(a), at, col.lightened(0.3), 0.25, 2.0)
			var p0 := at + Vector2.from_angle(randf() * TAU) * ts._hex * 2.4
			ts._vfx.lightning(p0, at, col.lightened(0.5), 0.22, 1.6))
	await _beat(n * 0.38 + 0.3)
	if _skip:
		return
	ts._vfx.sheet("blast_plasma", at, {"size": 1.6})
	_flash(col.lerp(Color(0.85, 0.9, 1.0), 0.6), 0.24, 0.45)
	_sky_flash(1.5, 0.6)
	_shake(1.0)
	ts._cam.punch(at, 0.07, 0.5)
	Audio.sfx("explosion", 0.0)
	Audio.sfx("warp_blast", -2.0)
	_mark("warp", ts._foot(t), 1.3, col)
	await _beat(0.35 if short else 0.7)


## Foot of Gork: a shadow falls over the enemy's biggest mob, the ground shakes once, twice, and
## a great green foot comes down, leaving its print.
func _foot_of_gork(targets: Array, col: Color, short: bool) -> void:
	if targets.is_empty():
		return
	var t: TacticalScene.Tok = targets[0]
	var at := ts._foot(t)
	var fall := 1.5 if not short else 0.5
	scars.add("shadow", at, 1.3, Color(0.0, 0.0, 0.0), fall + 0.15)
	var thuds := 3 if not short else 1
	for i in thuds:
		_at(i * fall / thuds, func():
			Audio.sfx("stomp", -14.0 + 4.0 * i)
			_shake(0.2 + 0.12 * i)
			ts._ground_fx.ground_ring(at, col.darkened(0.2), ts._hex * (1.6 + 0.5 * i), 0.55, 2.0 + i)
			for j in 4:
				ts._vfx.dust(at + Vector2(randf_range(-2.5, 2.5), randf_range(-1.0, 1.0)) * ts._hex, 0.5))
	await _beat(fall)
	if _skip:
		return
	ts._sheet("stomp_gork", t, {"size": 1.5})
	ts._sheet("pv_ground_slam", t, {"size": 1.6, "delay": 0.1})
	Audio.sfx("stomp", 2.0)
	Audio.sfx("explosion", -3.0)
	_shake(1.0, Vector2.DOWN)
	ts._cam.punch(at, 0.06, 0.55)
	_flash(col, 0.12, 0.35)
	ts._ground_fx.ground_ring(at, col.lightened(0.2), ts._hex * 3.6, 0.8, 5.0)
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12.0)
		ts._vfx.dust(at + Vector2(d.x, d.y * 0.42) * ts._hex * 1.4, 1.1, Color(0.42, 0.36, 0.28), 0.05)
	# Everything on the field is thrown up a hand's breadth.
	for k in ts._toks:
		var o: TacticalScene.Tok = ts._toks[k]
		if o.alive and o != t:
			var hop := _tw()
			hop.tween_property(o, "lift", ts._hex * 0.1, _d(0.08)).set_ease(Tween.EASE_OUT)
			hop.tween_property(o, "lift", 0.0, _d(0.22)).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_mark("footprint", at, 1.25, col)
	await _beat(0.35 if short else 0.75)


## Gift of Chaos: the warp lashes out at the enemy hero and its flesh runs like wax.
func _gift_of_chaos(a: TacticalScene.Tok, targets: Array, col: Color, short: bool) -> void:
	if targets.is_empty():
		return
	var t: TacticalScene.Tok = targets[0]
	var at := ts._chest(t)
	ts._cam.hold(at, 0.05, 0.6, 1.2 if not short else 0.3, 0.5)
	var bolts := 5 if not short else 2
	for i in bolts:
		_at(i * 0.16, func():
			if a != null:
				ts._vfx.lightning(ts._chest(a), at, col.lightened(0.3), 0.26, 2.4))
	ts._sheet("hands_warp", t, {"size": 1.3, "delay": 0.15})
	Audio.sfx("chaos_gift", -2.0)
	Audio.sfx("warp_blast", -8.0)
	# The flesh runs: the target writhes and flashes.
	var writhe := _tw()
	for i in (6 if not short else 2):
		writhe.tween_property(t, "tilt", 0.1 * (1.0 if i % 2 == 0 else -1.0), _d(0.12))
		writhe.parallel().tween_property(t, "flash", 0.8, _d(0.06))
		writhe.tween_property(t, "flash", 0.1, _d(0.1))
	t.flash_col = col
	await _beat(1.5 if not short else 0.5)
	if _skip:
		return
	t.tilt = 0.0
	ts._sheet("pv_blood_nova", t, {"size": 1.4})
	_shake(0.8)
	ts._cam.punch(at, 0.06, 0.5)
	_flash(Color(0.9, 0.15, 0.3), 0.17, 0.4)
	Audio.sfx("explosion", -6.0)
	_mark("chaos", ts._foot(t), 1.1, col)
	await _beat(0.35 if short else 0.6)


## Dark Apotheosis: the Lord rises, the warp pours down on them out of the sky, and for this
## battle they are more than mortal.
func _apotheosis(a: TacticalScene.Tok, col: Color, short: bool) -> void:
	if a == null:
		return
	var at := ts._chest(a)
	var foot := ts._foot(a)
	ts._cam.hold(at, 0.06, 0.8, 1.2 if not short else 0.3, 0.6)
	var rise := _tw()
	rise.tween_property(a, "lift", ts._hex * 0.55, _d(1.0 if not short else 0.4)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lights.add("pillar", foot, ts._hex * 1.4, col, 2.0 if not short else 0.8)
	var bolts := 6 if not short else 2
	for i in bolts:
		_at(i * 0.2, func():
			var top := Vector2(at.x + randf_range(-1.2, 1.2) * ts._hex, ts._field_rect().position.y - ts._hex)
			ts._vfx.lightning(top, ts._chest(a), col.lightened(0.4), 0.28, 2.4)
			ts._vfx.gather(ts._chest(a), Color(0.9, 0.2, 0.3), 22, ts._hex * 3.0, 0.6)
			_shake(0.15))
	Audio.sfx("chaos_gift", -2.0)
	Audio.sfx("warp_blast", -6.0)
	await _beat(1.4 if not short else 0.45)
	if _skip:
		return
	ts._sheet("pv_void_implosion", a, {"size": 1.3})
	_flash(col, 0.18, 0.5)
	_sky_flash(0.45, 0.9)
	_shake(0.7)
	Audio.sfx("explosion", -4.0)
	var land := _tw()
	land.tween_property(a, "lift", 0.0, _d(0.18)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	land.tween_callback(func():
		ts._ground_fx.ground_ring(foot, col, ts._hex * 2.4, 0.6, 4.0)
		ts._vfx.dust(foot, 1.4))
	_mark("chaos", foot, 1.2, col, 0.18)
	await _beat(0.4 if short else 0.7)


## Where a raised stack will stand: the cell the rules found for it, or its own.
func _rise_at(tg: Dictionary) -> Vector2:
	var t: TacticalScene.Tok = ts._tok(tg["side"], tg["slot"])
	var cell: Vector2i = tg["cell"] if tg.has("cell") else (t.cell if t != null else Vector2i.ZERO)
	return ts._cell_pos(cell) + Vector2(0, ts._hex * 0.52)


## Spirit of the Martyr: heaven opens over the faithful, feathers fall, and the fallen rise.
func _martyr(a: TacticalScene.Tok, e: Dictionary, col: Color, short: bool) -> void:
	var from := ts._foot(a) if a != null else ts._field_rect().get_center()
	lights.add("pillar", from, ts._hex * 3.0, col, 2.6 if not short else 1.0)
	_sky_flash(1.35, 1.6)
	Audio.sfx("shrine", -2.0)
	Audio.sfx("heal", -4.0)
	var k := 0
	for tg: Dictionary in e.get("targets", []):
		var t: TacticalScene.Tok = ts._tok(tg["side"], tg["slot"])
		if t == null:
			continue
		var delay := 0.12 * k
		if int(tg.get("raised", 0)) > 0:
			var at := _rise_at(tg)
			lights.add("shaft", at, ts._hex * 0.6, col, 1.3, (0.4 + delay))
			_at(0.4 + delay, func():
				ts._vfx.sheet("raise_holy", at, {})
				ts._ground_fx.ground_ring(at, col, ts._hex * 1.3, 0.6, 3.0)
				Audio.sfx("revive", -4.0))
			_mark("holy", at, 1.0, col, 0.5 + delay)
		elif t.alive:
			ts._sheet("pv_angel_feathers", t, {"delay": delay})
		k += 1
	await _beat(1.9 if not short else 0.7)


## Green Tide: the Waaagh! is bellowed, the ground shakes under more boyz piling in from the
## edge of the field, and the broken mobs fill up again.
func _green_tide(a: TacticalScene.Tok, e: Dictionary, col: Color, short: bool) -> void:
	if a != null:
		ts._nums.stamp(ts._chest(a) - Vector2(0, ts._hex * 0.9), "WAAAGH!", col, 44)
	Audio.sfx("battle_start_orks" if Audio.has_sfx("battle_start_orks") else "battle_horn", -2.0)
	var f := ts._field_rect()
	var left := a == null or a.side == "attacker"
	var edge_x := f.position.x + (f.size.x * 0.06 if left else f.size.x * 0.94)
	var rows := 7 if not short else 3
	for i in rows:
		var y := f.position.y + f.size.y * (0.1 + 0.8 * i / maxf(1.0, rows - 1.0))
		var at := Vector2(edge_x, y)
		_at(i * 0.09, func():
			ts._vfx.dust(at, 1.6)
			ts._ground_fx.ground_ring(at, col, ts._hex * 1.6, 0.6, 3.0)
			if i % 2 == 0:
				Audio.sfx("stomp", -12.0)
				_shake(0.25))
		if i % 2 == 1:
			_mark("trample", at + Vector2((1.0 if left else -1.0) * ts._hex * 0.8, 0), 1.0, col, i * 0.09)
	var k := 0
	for tg: Dictionary in e.get("targets", []):
		var t: TacticalScene.Tok = ts._tok(tg["side"], tg["slot"])
		if t == null:
			continue
		var delay := 0.5 + 0.1 * k
		if int(tg.get("raised", 0)) > 0:
			var at := _rise_at(tg)
			_at(delay, func():
				ts._vfx.sheet("warp_in_waaagh", at, {})
				ts._vfx.dust(at, 1.3))
		elif t.alive:
			ts._sheet("heal_green", t, {"delay": delay})
		k += 1
	await _beat(1.8 if not short else 0.7)


# --- Monster lords -----------------------------------------------------------------

## A monster lord makes its entrance: the dark falls, the ground trembles, and it comes, each
## after its kind; its theme comes in as it is seen.
func _lord_entrance(t: TacticalScene.Tok) -> void:
	var id := t.unit_id
	var look: Dictionary = LORDS[id]
	var col: Color = look["light"]
	var fam_id := String(GameData.unit(id).get("family", ""))
	var fam_name := String(GameData.family(fam_id).get("name", ""))
	var line := String(CodexWindow.lore().get("units", {}).get(id, ""))
	var foot := ts._foot(t)
	var short := _short()
	t.alpha = 0.0
	_open(look, [foot - Vector2(0, ts._hex * 0.5)], t.name, fam_name, line)
	ts._cam.hold(foot - Vector2(0, ts._hex * 0.6), 0.05, 1.0 if not short else 0.4, 1.6 if not short else 0.5, 0.8)
	var tremor := 3 if not short else 1
	for i in tremor:
		_at(i * 0.4, func(): _shake(0.15 + 0.12 * i))
	var lead := 1.1 if not short else 0.4
	match fam_id:
		"plague":
			Audio.sfx("lair_zombies", -2.0)
			ts._vfx.sheet("miasma", foot, {"hold": 2.6 if not short else 1.0, "size": 1.5, "fade": 0.8})
			for i in 10:
				_at(i * 0.12, func(): ts._vfx.bubble(foot + Vector2(randf_range(-1.2, 1.2), randf_range(-0.3, 0.3)) * ts._hex, col, randf_range(0.8, 1.6)))
			t.lift = -ts._hex * 0.7
			t.burn = 0.8
			var up := _tw()
			up.tween_interval(_d(lead * 0.4))
			up.tween_property(t, "alpha", 1.0, _d(0.5))
			up.parallel().tween_property(t, "lift", 0.0, _d(lead + 0.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			up.parallel().tween_property(t, "burn", 0.0, _d(lead + 0.6))
			_mark("sludge", foot, 1.3, col, lead)
		"cult":
			Audio.sfx("lair_genestealers", -2.0)
			lights.add("eyes", ts._chest(t) - Vector2(0, ts._hex * 0.25), ts._hex * 0.12, col, (lead + 0.4))
			t.burn = 1.0
			var show := _tw()
			show.tween_interval(_d(lead * 0.6))
			show.tween_property(t, "alpha", 1.0, _d(0.35))
			show.tween_property(t, "burn", 0.0, _d(0.9))
		"necrons":
			Audio.sfx("lair_necrons", -2.0)
			for i in 6:
				_at(i * lead / 6.0, func():
					var p0 := ts._chest(t) + Vector2.from_angle(randf() * TAU) * ts._hex * 2.2
					ts._vfx.lightning(p0, ts._chest(t), col.lightened(0.3), 0.24, 2.0)
					Audio.sfx("gauss", -12.0))
			ts._vfx.sheet("warp_in_psy", foot, {"tint": Color(0.45, 1.0, 0.6), "size": 1.4, "delay": lead * 0.5})
			var phase := _tw()
			phase.tween_interval(_d(lead * 0.6))
			for v in [0.6, 0.1, 0.85, 0.3, 1.0]:
				phase.tween_property(t, "alpha", v, _d(0.08))
		"tyranids":
			scars.add("shadow", foot, 1.2, Color(0.0, 0.0, 0.0), lead)
			Audio.sfx("claw", -6.0)
			t.lift = ts._hex * 7.0
			var drop := _tw()
			drop.tween_interval(_d(lead - 0.35))
			drop.tween_callback(func(): t.alpha = 1.0)
			drop.tween_property(t, "lift", 0.0, _d(0.35)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			drop.tween_callback(func():
				ts._vfx.sheet("landing", foot, {"size": 1.6})
				ts._vfx.sheet("pv_ground_slam", foot, {"size": 1.5})
				for i in 10:
					var d := Vector2.from_angle(i * TAU / 10.0)
					ts._vfx.dust(foot + Vector2(d.x, d.y * 0.42) * ts._hex * 1.2, 1.2)
				Audio.sfx("stomp", 2.0)
				_shake(1.0, Vector2.DOWN))
			_mark("crater", foot, 0.8, col, lead)
		_:
			var fade := _tw()
			fade.tween_property(t, "alpha", 1.0, _d(lead))
	await _beat(lead)
	# Seen: the lord's theme slams in.
	t.alpha = 1.0
	music.lord_enters(id)
	music.release(_d(0.15))
	ts._ground_fx.ground_ring(foot, col, ts._hex * 2.4, 0.7, 4.0)
	ts._cam.punch(ts._chest(t), 0.05, 0.6)
	if not _skip:
		Audio.sfx("stomp", -4.0)
	await _beat(1.3 if not short else 0.5)
	t.lift = 0.0
	t.burn = 0.0
	t.alpha = 1.0
	_close(0.15)


func _lord_alive(unit_id: String) -> bool:
	for k in ts._toks:
		var t: TacticalScene.Tok = ts._toks[k]
		if t.unit_id == unit_id and t.alive and not t.is_hero:
			return true
	return false


# --- A hero's fall ---------------------------------------------------------------------

## A hero has fallen: the moment slows, the field goes dark around them, the music stops and a
## pale light takes them; then the battle goes on.
func hero_fall(t: TacticalScene.Tok) -> void:
	if t == null or ts._fast or ts._aborted:
		return
	var short := _short()
	var hero: Variant = ts.battle.get(t.side, {}).get("hero")
	var line := ""
	if hero is Dictionary:
		var h: Dictionary = hero
		var cls := String(GameData.hero_classes.get(String(h.get("class_id", "")), {}).get("name", ""))
		line = "%s, level %d" % [cls, int(h.get("level", 1))] if cls != "" else ""
	_open(FALL_LOOK, [ts._chest(t)], "%s has fallen" % t.name, ts._side_name(t.side), line)
	_slow_motion(0.35, 0.5 if short else 1.0)
	ts._cam.hold(ts._chest(t), 0.07, 0.5, 1.7 if not short else 0.5, 0.7)
	lights.add("shaft", ts._foot(t), ts._hex * 0.9, FALL_LOOK["light"], 2.6 if not short else 1.1)
	ts._vfx.embers(ts._chest(t), 26, ts._hex * 0.5, Color(1.0, 0.88, 0.6))
	Audio.sfx("battle_horn", -14.0)
	await _beat(0.9 if short else 2.4)
	_close(1.2)


# --- The music's measure of the fight ----------------------------------------------------

## Each side's share of its strength still standing, by hit points: [attacker, defender].
func _strengths() -> Array:
	var have := {"attacker": 0.0, "defender": 0.0}
	var had := {"attacker": 0.0, "defender": 0.0}
	for k in ts._toks:
		var t: TacticalScene.Tok = ts._toks[k]
		var per := float(GameData.unit(t.unit_id).get("hp", 10)) if not t.is_hero else 1.0
		if not _had.has(t.key):
			_had[t.key] = per * t.start if not t.is_hero else float(maxi(t.hp_now, 1))
		var was: float = _had[t.key]
		if not had.has(t.side):
			continue
		had[t.side] += was
		if t.alive:
			have[t.side] += minf(was, per * t.count if not t.is_hero else float(t.hp_now))
	var out: Array = []
	for side in ["attacker", "defender"]:
		out.append(float(have[side]) / float(had[side]) if float(had[side]) > 0.0 else 1.0)
	return out
