class_name BattleBackdrop
extends Control
## The battlefield's backdrop (decision 0027): a far layer (a burning sky over a skyline, the
## stronghold under siege or the lair, smoke and embers drifting along the horizon) and the ground
## under the hexes. Both are composed by tools/art/make_battlefields.py from paintings already in the
## game and live in assets/gen/battle, so a painting in assets/art/battle with the same name wins.
## When the camera (StageCam) shakes or zooms the stage, the far layer follows only part of the
## way, so the field stands out from the land behind it.
##
##   var bd := BattleBackdrop.make(battle, ground_code, defender_faction, view)   # null: none baked
##   var bd := BattleBackdrop.make_painted(battle, painting, defender_faction, view)   # a painted backdrop
##   stage.add_child(bd)

## The window size the layers were composed for, and how much bigger each layer is on every side.
const DESIGN := Vector2(1600, 900)
const MARGIN := Vector2(80, 45)
const SKY_H := 330.0
const HORIZON := 196.0
## How much of the stage's shake and zoom the far layer follows (1 = all of it).
const DEPTH := 0.35
const GROUND_NAMES := {".": "ash", "=": "road", "r": "ruins", "h": "hills", "#": "crags", "~": "sludge"}
const SKIES := ["sororitas", "space_marines", "orks", "chaos"]
## Lairs with no painting of their own borrow the nearest one's.
const LAIR_ART := {"plague_rift": "zombie_pit", "brood_temple": "genestealer_lair", "spore_crater": "genestealer_lair",
	"capillary_towers": "genestealer_lair", "overlord_vault": "necron_tomb"}
## The light of a lair's sky: plague green, xenos violet, tomb green.
const LAIR_TINT := {"zombie_pit": Color(0.86, 1.0, 0.78), "hab_outbreak": Color(0.9, 1.0, 0.84), "plague_rift": Color(0.84, 1.0, 0.74),
	"genestealer_lair": Color(0.9, 0.8, 1.0), "brood_temple": Color(0.88, 0.78, 1.0), "spore_crater": Color(0.86, 0.8, 1.0),
	"capillary_towers": Color(0.86, 0.78, 1.0), "necron_tomb": Color(0.78, 1.0, 0.86), "overlord_vault": Color(0.76, 1.0, 0.86)}
## The colour of the embers that rise from each skyline.
const EMBER := {"sororitas": Color(1.0, 0.7, 0.3), "space_marines": Color(0.95, 0.6, 0.3), "orks": Color(1.0, 0.55, 0.15),
	"chaos": Color(1.0, 0.3, 0.16), "wild": Color(1.0, 0.5, 0.2)}

## Where the land meets the sky in a painted backdrop (assets/art/screens/battle_*), as a share of
## its height: above it the far layer, below it the field. The paintings are composed alike.
const PAINTED_HORIZON := {"field": 0.15, "lair": 0.22, "siege": 0.14}
const PAINTED_FEATHER := 0.12
## How far a painted backdrop's far part is let down (design pixels), so a skyline painted along the
## very top edge shows under the header bar instead of behind it.
const PAINTED_LIFT := {"field": 56.0}
const FADE_SHADER := """
shader_type canvas_item;
uniform float cut = 0.18;
uniform float feather = 0.1;
uniform float mul = 1.0;
uniform vec3 base = vec3(0.0);
uniform vec3 pool = vec3(0.0);
uniform vec2 pool_at = vec2(0.5, 0.62);
uniform vec2 pool_r = vec2(0.42, 0.36);
uniform float calm = 0.0;
uniform vec3 calm_to = vec3(1.0);
uniform float soften = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	// The ground under the troops, calmed (decision 0058): its busiest detail softened, most of its
	// colour taken out and what is left turned cool and a little darker, so the warm figures of
	// every faction stand out against it instead of sinking into a field of their own browns.
	c.rgb = mix(c.rgb, textureLod(TEXTURE, UV, 2.5).rgb * COLOR.rgb, soften);
	vec3 rgb = c.rgb * mul;
	rgb += base * (vec3(1.0) - rgb);
	vec2 d = (UV - pool_at) / pool_r;
	rgb += pool * exp(-dot(d, d));
	rgb = mix(rgb, vec3(dot(rgb, vec3(0.299, 0.587, 0.114))) * calm_to, calm);
	c.rgb = rgb;
	c.a *= smoothstep(cut - feather * 0.5, cut + feather * 0.5, UV.y);
	COLOR = c;
}
"""

## The ground under the troops, calmed (decision 0058; see FADE_SHADER): how much of its colour goes,
## the cool grey it turns to (under 1: darker), and how much of its fine detail is smoothed away.
const GROUND_CALM := 0.62
const GROUND_CALM_TO := Vector3(0.80, 0.86, 0.95)
const GROUND_SOFTEN := 0.35

var time_scale := 1.0
var far: Control                 # the sky, the landmark, the far smoke and embers
var ground: TextureRect          # the ground under the hexes
var sky_key := "wild"
var _view := DESIGN
var _k := 1.0
var _off := Vector2.ZERO         # where the layers' top-left corner sits
var _drifts: Array = []          # Drift
var _embers: FxLayer
var _ember_t := 0.0
var _ember_col := Color(1.0, 0.5, 0.2)
var _horizon := -1.0             # window y of a painted backdrop's horizon (-1: the composed one's)
var _flashes: Flashes


## A smoke band that scrolls sideways forever, tiling its texture.
class Drift:
	extends Control
	var tex: Texture2D
	var speed := 8.0
	var u := 0.0
	var col := Color.WHITE
	var band := Rect2()

	func _draw() -> void:
		if tex == null:
			return
		var tw := band.size.y * float(tex.get_width()) / float(tex.get_height()) * 1.6
		var x := band.position.x - fposmod(u, tw)
		while x < band.end.x:
			draw_texture_rect(tex, Rect2(x, band.position.y, tw, band.size.y), false, col)
			x += tw


## Embers that rise from the bottom of the screen (or ash that falls) for as long as it lives:
## the end of a battle.
class Rising:
	extends FxLayer
	var area := Rect2()
	var col := Color(1.0, 0.55, 0.2)
	var falling := false
	var _next := 0.0

	func _process(delta: float) -> void:
		super._process(delta)
		_next -= delta
		if _next > 0.0 or area.size == Vector2.ZERO:
			return
		_next = randf_range(0.03, 0.08)
		if falling:
			flake(area.position + Vector2(randf() * area.size.x, randf() * area.size.y * 0.3), Color(0.6, 0.58, 0.56, randf_range(0.4, 0.8)), randf_range(1.2, 2.6))
		else:
			var at := area.position + Vector2(randf() * area.size.x, area.size.y * randf_range(0.7, 1.0))
			_add({"k": "ember", "p": at, "v": Vector2(randf_range(-8, 18), randf_range(-120, -50)), "col": col, "r": randf_range(1.2, 2.8),
				"dur": randf_range(2.5, 5.0), "ph": randf() * TAU, "light": true, "slow": true})


## The war beyond the field: guns flashing behind the skyline in salvos, lighting the smoke from
## below, and now and then lightning (warp-coloured over Chaos land). Light only, added; drawn
## only while a flash lives.
class Flashes:
	extends Control
	var horizon := 0.0
	var k := 1.0
	var col := Color(1.0, 0.62, 0.3)
	var bolt := Color(0.8, 0.86, 1.0)
	var bolt_chance := 0.12
	var lights: FxLayer           # draws the lightning
	var _items: Array = []        # {p, w, h, a, dur, t}
	var _next := 1.5

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func step(dt: float) -> void:
		_next -= dt
		if _next <= 0.0:
			_next = randf_range(1.4, 4.6)
			var w := size.x if size.x > 0.0 else 1600.0
			var at := Vector2(randf_range(0.06, 0.94) * w, horizon - randf_range(24.0, 70.0) * k)
			if randf() < bolt_chance and lights != null:
				var top := Vector2(at.x + randf_range(-40.0, 40.0) * k, maxf(60.0, horizon - 150.0 * k))
				lights.lightning(top, at + Vector2(randf_range(-30.0, 30.0), 20.0) * k, bolt, 0.3, 1.8 * k)
				_flash(Vector2(at.x, horizon - 80.0 * k), 420.0, 0.42, Color(bolt, 0.3), 0.5, 0.0)
			else:
				var n := 1 if randf() < 0.55 else randi_range(2, 4)
				var dir := 1.0 if randf() < 0.5 else -1.0
				for i in n:
					var p := at + Vector2(dir * i * randf_range(30.0, 80.0) * k, randf_range(-8.0, 8.0) * k)
					var d := i * randf_range(0.14, 0.32)
					_flash(p, randf_range(30.0, 46.0), 0.5, Color(col.lightened(0.35), 0.85), 0.16, d)
					_flash(p, randf_range(170.0, 290.0), 0.34, Color(col, 0.3), 0.6, d)
		if _items.is_empty():
			return
		for it: Dictionary in _items:
			it["t"] = float(it["t"]) + dt
		_items = _items.filter(func(it: Dictionary) -> bool: return float(it["t"]) < float(it["dur"]))
		queue_redraw()

	func _flash(p: Vector2, w: float, squash: float, c: Color, dur: float, delay: float) -> void:
		_items.append({"p": p, "w": w * k, "h": w * k * squash, "c": c, "dur": dur, "t": -delay})

	func _draw() -> void:
		var soft := FxLayer.soft_tex()
		for it: Dictionary in _items:
			var t: float = it["t"]
			if t < 0.0:
				continue
			var f: float = t / float(it["dur"])
			var c: Color = it["c"]
			var a := c.a * minf(1.0, f * 12.0) * pow(1.0 - f, 1.6)
			var sz := Vector2(float(it["w"]), float(it["h"])) * (0.8 + 0.3 * f)
			draw_texture_rect(soft, Rect2(it["p"] - sz / 2.0, sz), false, Color(c, a))


## The backdrop for a battle, or null when its pictures are not there (the caller keeps today's look).
## `code` is the terrain code of the ground, `faction` the faction whose land it is (the defender's).
static func make(battle: Dictionary, code: String, faction: String, view: Vector2) -> BattleBackdrop:
	var ctx := String(battle.get("context", "field"))
	var key := faction if faction in SKIES and ctx != "lair" else "wild"
	var sky := Art.tex("battle", "sky_" + key)
	var gr := Art.tex("battle", "ground_" + String(GROUND_NAMES.get(code, "ash")))
	if sky == null or gr == null:
		return null
	var bd := BattleBackdrop.new()
	bd.sky_key = key
	bd._build(battle, sky, gr, faction, view)
	return bd


## A painted backdrop (assets/art/screens/battle_<context> or battle_lair_<type>) laid whole behind
## the field, split at its horizon so its far part moves less than the field, with smoke and embers
## along the horizon like the composed land.
static func make_painted(battle: Dictionary, art: Texture2D, faction: String, view: Vector2) -> BattleBackdrop:
	var ctx := String(battle.get("context", "field"))
	var bd := BattleBackdrop.new()
	bd.sky_key = faction if faction in SKIES and ctx != "lair" else "wild"
	bd._build_painted(ctx, art, view)
	return bd


func _build_painted(ctx: String, art: Texture2D, view: Vector2) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = view
	_k = maxf(view.x / DESIGN.x, view.y / DESIGN.y)
	_ember_col = EMBER.get(sky_key, EMBER["wild"])
	var cut: float = PAINTED_HORIZON.get(ctx, 0.16)
	var sc := maxf(view.x / float(art.get_width()), view.y / float(art.get_height()))
	var drawn_h := float(art.get_height()) * sc
	var lift: float = float(PAINTED_LIFT.get(ctx, 0.0)) * _k
	cut += lift / drawn_h
	_horizon = (view.y - drawn_h) / 2.0 + cut * drawn_h
	var lit := _lift(art)
	var shade := Color(1.04, 1.0, 0.97)
	far = Control.new()
	far.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	far.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(far)
	var back := _cover(art)
	back.modulate = shade
	back.offset_top = lift
	back.offset_bottom = lift
	back.material = _painted_look(lit, -1.0, PAINTED_FEATHER)
	far.add_child(back)
	# Above the painting, the painting again upside down. This layer moves less than the field,
	# so a camera closing in on the top of the field (the muster, decision 0035) would otherwise
	# open a strip of black between the header and the sky.
	var cap := _cover(art)
	cap.flip_v = true
	cap.modulate = shade
	cap.offset_top = lift - view.y
	cap.offset_bottom = lift - view.y
	cap.material = back.material
	far.add_child(cap)
	var smoke := Art.tex("battle", "smoke")
	var haze := Color(0.3, 0.26, 0.24)
	if smoke != null:
		_drift(far, smoke, Rect2(0, _horizon - 110.0 * _k, view.x, 120.0 * _k), 7.0, Color(haze, 0.4))
	_embers = FxLayer.new()
	# Guns flash beyond an open field's skyline; a lair is walled in.
	if ctx != "lair":
		_add_flashes(_horizon + 20.0 * _k)
	far.add_child(_embers)
	# The field: the same painting, clear above the horizon so the far part shows through.
	var front := _cover(art)
	front.modulate = shade
	front.material = _painted_look(lit, cut + PAINTED_FEATHER * 0.5, PAINTED_FEATHER)
	_calm(front.material)
	front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # the softening reads a smaller copy
	add_child(front)
	ground = front
	if smoke != null:
		_drift(self, smoke, Rect2(0, _horizon - 40.0 * _k, view.x, 110.0 * _k), 5.0, Color(haze.lightened(0.25), 0.26))


## How a painted backdrop is lit so the field reads as well on a dark one as on a light one:
## dark paintings (a Necron tomb) get their blacks lifted and a pool of light in their own colour
## in the middle of the field, light ones only a faint pool. Measured once per painting from a
## small copy of it; {} when it cannot be read back (a headless run), and then it is drawn as it is.
const PAINTED_BRIGHT := 0.30
static var _lifts := {}
static func _lift(tex: Texture2D) -> Dictionary:
	var key := tex.resource_path
	if _lifts.has(key):
		return _lifts[key]
	var look := {}
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.resize(32, 18, Image.INTERPOLATE_BILINEAR)
		var sum := Color(0, 0, 0, 0)
		for y in range(4, 18):
			for x in 32:
				sum += img.get_pixel(x, y)
		var avg := Color(sum.r, sum.g, sum.b) / (14.0 * 32.0)
		var mean := avg.get_luminance()
		var dark := clampf((PAINTED_BRIGHT - mean) / 0.15, 0.0, 1.0)
		var hue := Color(avg.r, avg.g, avg.b) / maxf(0.05, maxf(avg.r, maxf(avg.g, avg.b)))
		var tint := hue.lerp(Color(1.0, 0.86, 0.68), 0.5)
		look = {"mul": clampf(PAINTED_BRIGHT / maxf(mean, 0.05), 1.0, 1.3), "base": tint * (0.1 * dark),
			"pool": tint * (0.05 + 0.1 * dark)}
	_lifts[key] = look
	return look


## Calms the ground layer's material (decision 0058).
func _calm(mat: Material) -> void:
	var sm := mat as ShaderMaterial
	if sm == null:
		return
	sm.set_shader_parameter("calm", GROUND_CALM)
	sm.set_shader_parameter("calm_to", GROUND_CALM_TO)
	sm.set_shader_parameter("soften", GROUND_SOFTEN)


static var _fade: Shader
func _painted_look(look: Dictionary, cut: float, feather: float) -> ShaderMaterial:
	if _fade == null:
		_fade = Shader.new()
		_fade.code = FADE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _fade
	mat.set_shader_parameter("cut", cut)
	mat.set_shader_parameter("feather", feather)
	if not look.is_empty():
		var base: Color = look["base"]
		var pool: Color = look["pool"]
		mat.set_shader_parameter("mul", float(look["mul"]))
		mat.set_shader_parameter("base", Vector3(base.r, base.g, base.b))
		mat.set_shader_parameter("pool", Vector3(pool.r, pool.g, pool.b))
	return mat


func _cover(tex: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _build(battle: Dictionary, sky: Texture2D, gr: Texture2D, faction: String, view: Vector2) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = view
	_k = maxf(view.x / DESIGN.x, view.y / DESIGN.y)
	_off = (view - DESIGN * _k) / 2.0 - MARGIN * _k
	var ctx := String(battle.get("context", "field"))
	var lair := String(battle.get("lair_type", ""))
	_ember_col = EMBER.get(sky_key, EMBER["wild"])

	far = Control.new()
	far.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	far.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(far)
	var sky_rect := _layer(sky, Vector2(DESIGN.x + 2.0 * MARGIN.x, SKY_H))
	if ctx == "lair" and LAIR_TINT.has(lair):
		sky_rect.modulate = LAIR_TINT[lair]
	far.add_child(sky_rect)
	var smoke := Art.tex("battle", "smoke")
	var horizon := _y(HORIZON)
	var haze := Color(0.32, 0.27, 0.24) if sky_key != "space_marines" else Color(0.5, 0.56, 0.64)
	if smoke != null:
		_drift(far, smoke, Rect2(0, horizon - 150.0 * _k, view.x, 130.0 * _k), 7.0, Color(haze, 0.55))
	# What the battle is fought for stands on the horizon: the stronghold under siege, or the lair.
	var mark: Texture2D = null
	var mark_h := 0.0
	if ctx == "siege" and faction != "":
		mark = Art.tex("strongholds", faction)
		mark_h = 250.0
	elif ctx == "lair" and lair != "":
		mark = Art.tex("objects", lair)
		if mark == null and LAIR_ART.has(lair):
			mark = Art.tex("objects", String(LAIR_ART[lair]))
		mark_h = 210.0
	_embers = FxLayer.new()
	# Guns flash and lightning strikes behind the skyline, in front of it the landmark.
	_add_flashes(horizon)
	if mark != null:
		var sz := Vector2(mark_h * float(mark.get_width()) / float(mark.get_height()), mark_h) * _k
		var at := Vector2(view.x / 2.0 - sz.x / 2.0, horizon + (44.0 if ctx == "siege" else 34.0) * _k - sz.y)
		var tr := _picture(mark, at, sz)
		tr.modulate = Color(0.8, 0.76, 0.74)
		far.add_child(tr)
		# Its windows, forges and warp lights glow and flicker (glow_pass.gdshader, decision 0024).
		var lit := _picture(mark, at, sz)
		lit.material = TownLife.glow_material(faction) if ctx == "siege" else _lair_glow(lair)
		far.add_child(lit)
	if smoke != null:
		_drift(far, smoke, Rect2(0, horizon - 70.0 * _k, view.x, 100.0 * _k), -11.0, Color(haze.lightened(0.15), 0.5))
	far.add_child(_embers)

	ground = _layer(gr, DESIGN + 2.0 * MARGIN)
	ground.material = _painted_look({}, -1.0, PAINTED_FEATHER)
	_calm(ground.material)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(ground)
	if smoke != null:
		# A low bank of fog where the field meets the land behind it.
		_drift(self, smoke, Rect2(0, horizon - 70.0 * _k, view.x, 120.0 * _k), 5.0, Color(haze.lightened(0.25), 0.3))


## A picture stretched over `at`, `sz` (window pixels).
func _picture(tex: Texture2D, at: Vector2, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = at
	tr.size = sz
	return tr


## The glow pass for a lair on the horizon, lit in its own sky's colour.
func _lair_glow(lair: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/ui/glow_pass.gdshader")
	m.set_shader_parameter("strength", 1.1)
	m.set_shader_parameter("halo", 1.0)
	m.set_shader_parameter("radius_px", 6.0)
	m.set_shader_parameter("tint", LAIR_TINT.get(lair, Color.WHITE))
	return m


## The war beyond the field on the far layer, over the sky and under the landmark and embers.
func _add_flashes(horizon: float) -> void:
	_flashes = Flashes.new()
	_flashes.horizon = horizon
	_flashes.k = _k
	_flashes.lights = _embers
	if sky_key == "chaos":
		_flashes.bolt = Color(1.0, 0.42, 0.78)
		_flashes.bolt_chance = 0.3
		_flashes.col = Color(1.0, 0.45, 0.3)
	elif sky_key == "space_marines":
		_flashes.col = Color(1.0, 0.78, 0.55)
	elif sky_key == "wild":
		_flashes.bolt = Color(0.7, 1.0, 0.7)
		_flashes.bolt_chance = 0.2
	far.add_child(_flashes)


## A layer picture at its place: `size` in design pixels from the layers' top-left corner.
func _layer(tex: Texture2D, size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = _off
	tr.size = size * _k
	return tr


func _drift(parent: Control, tex: Texture2D, band: Rect2, speed: float, col: Color) -> void:
	var d := Drift.new()
	d.tex = tex
	d.band = band
	d.speed = speed * _k
	d.u = randf() * 1000.0
	d.col = col
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(d)
	_drifts.append(d)


## A design y (window pixels at 1600x900) on this window.
func _y(design_y: float) -> float:
	return _off.y + (MARGIN.y + design_y) * _k


## The window y of the horizon.
func horizon_y() -> float:
	return _horizon if _horizon >= 0.0 else _y(HORIZON)


func _process(delta: float) -> void:
	var dt := delta * time_scale
	for d: Drift in _drifts:
		d.u += d.speed * dt
		d.queue_redraw()
	if _flashes != null and modulate.a > 0.3:
		_flashes.step(dt)
	if _embers != null:
		_embers.time_scale = time_scale
		_ember_t -= delta
		if _ember_t <= 0.0 and modulate.a > 0.3:
			_ember_t = randf_range(0.12, 0.3)
			var at := Vector2(randf_range(0.1, 0.9) * _view.x, horizon_y() - randf_range(10.0, 90.0) * _k)
			_embers.drift(at, _ember_col if randf() < 0.8 else Color(0.85, 0.8, 0.75))
	_follow_stage()


## The far layer follows only DEPTH of the stage's shake, roll and zoom.
func _follow_stage() -> void:
	var st := get_parent() as Control
	if st == null or far == null:
		return
	var s := st.scale.x
	if is_equal_approx(s, 1.0) and st.position == Vector2.ZERO and is_zero_approx(st.rotation):
		if far.scale != Vector2.ONE or far.position != Vector2.ZERO or far.rotation != 0.0:
			far.scale = Vector2.ONE
			far.position = Vector2.ZERO
			far.rotation = 0.0
		return
	var s2 := 1.0 + (s - 1.0) * DEPTH
	far.pivot_offset = st.pivot_offset
	far.scale = Vector2.ONE * (s2 / s)
	far.position = -st.position * (1.0 - DEPTH) / s
	far.rotation = -st.rotation * (1.0 - DEPTH)
