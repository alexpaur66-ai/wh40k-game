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
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.a *= smoothstep(cut - feather * 0.5, cut + feather * 0.5, UV.y);
	COLOR = c;
}
"""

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
	var shade := Color(1.04, 1.0, 0.97)
	far = Control.new()
	far.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	far.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(far)
	var back := _cover(art)
	back.modulate = shade
	back.offset_top = lift
	back.offset_bottom = lift
	far.add_child(back)
	var smoke := Art.tex("battle", "smoke")
	var haze := Color(0.3, 0.26, 0.24)
	if smoke != null:
		_drift(far, smoke, Rect2(0, _horizon - 110.0 * _k, view.x, 120.0 * _k), 7.0, Color(haze, 0.4))
	_embers = FxLayer.new()
	far.add_child(_embers)
	# The field: the same painting, clear above the horizon so the far part shows through.
	var front := _cover(art)
	front.modulate = shade
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FADE_SHADER
	mat.shader = sh
	mat.set_shader_parameter("cut", cut + PAINTED_FEATHER * 0.5)
	mat.set_shader_parameter("feather", PAINTED_FEATHER)
	front.material = mat
	add_child(front)
	ground = front
	if smoke != null:
		_drift(self, smoke, Rect2(0, _horizon - 40.0 * _k, view.x, 110.0 * _k), 5.0, Color(haze.lightened(0.25), 0.26))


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
	if mark != null:
		var tr := TextureRect.new()
		tr.texture = mark
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sz := Vector2(mark_h * float(mark.get_width()) / float(mark.get_height()), mark_h) * _k
		tr.size = sz
		tr.position = Vector2(view.x / 2.0 - sz.x / 2.0, horizon + (44.0 if ctx == "siege" else 34.0) * _k - sz.y)
		tr.modulate = Color(0.8, 0.76, 0.74)
		far.add_child(tr)
	if smoke != null:
		_drift(far, smoke, Rect2(0, horizon - 70.0 * _k, view.x, 100.0 * _k), -11.0, Color(haze.lightened(0.15), 0.5))
	_embers = FxLayer.new()
	far.add_child(_embers)

	ground = _layer(gr, DESIGN + 2.0 * MARGIN)
	add_child(ground)
	if smoke != null:
		# A low bank of fog where the field meets the land behind it.
		_drift(self, smoke, Rect2(0, horizon - 70.0 * _k, view.x, 120.0 * _k), 5.0, Color(haze.lightened(0.25), 0.3))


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
