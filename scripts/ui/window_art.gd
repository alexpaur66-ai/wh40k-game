class_name WindowArt
extends RefCounted
## Pictures behind the plain windows (decision 0028): the title, victory and defeat, a new
## week, the level-up ceremony and the campaign's cards. Each is a painting already in the
## game, moved slowly (a pan and a zoom, as a camera over a still), graded (a defeat
## drained of colour), and dressed with light: a shaft from above, fire glowing from below,
## embers rising or ash falling. Everything is cheap: tweens, one small shader, and a few
## dozen particles drawn in one pass.

## A painting's grade: as painted, drained and darkened for a defeat, or dimmed behind text.
const GRADES := {
	"": {"sat": 1.0, "bright": 1.0, "tint": Color.WHITE},
	"defeat": {"sat": 0.12, "bright": 0.62, "tint": Color(0.92, 0.95, 1.05)},
	"dim": {"sat": 0.85, "bright": 0.72, "tint": Color.WHITE},
	"warm": {"sat": 1.1, "bright": 1.0, "tint": Color(1.06, 1.0, 0.92)},
	"warp": {"sat": 1.15, "bright": 0.92, "tint": Color(1.02, 0.86, 1.14)},
}

const _GRADE_CODE := """
shader_type canvas_item;
uniform float sat = 1.0;
uniform float bright = 1.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec4 c = COLOR;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(l), c.rgb, sat) * bright * tint;
	COLOR = c;
}
"""

## A band of light that runs over the bright strokes of a title now and then.
const _SWEEP_CODE := """
shader_type canvas_item;
uniform float period = 7.0;
uniform float span = 620.0;
uniform float width = 70.0;
uniform float strength = 0.9;
varying vec2 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec4 c = COLOR;
	float t = mod(TIME + 1.5, period) / period;
	float x = -200.0 + clamp(t / 0.32, 0.0, 1.0) * (span + 400.0);
	float d = abs(local.x + local.y * 0.5 - x);
	float band = 1.0 - smoothstep(0.0, width, d);
	float bright = smoothstep(0.3, 0.62, dot(c.rgb, vec3(0.333)));
	c.rgb += vec3(1.0, 0.88, 0.62) * band * bright * strength;
	COLOR = c;
}
"""

static var _grade_shader: Shader
static var _sweep_shader: Shader


## A painting filling `parent`, cropped to cover it, panning and zooming slowly
## (`drift` seconds one way) and graded (GRADES). Returns it.
static func painting(parent: Control, tex: Texture2D, grade := "", drift := 26.0, zoom := 1.08) -> TextureRect:
	var r := Art.rect(tex, Vector2.ZERO)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grade != "" and GRADES.has(grade):
		r.material = grade_material(grade)
	parent.add_child(r)
	if drift > 0.0:
		ken_burns(r, drift, zoom)
	return r


## A slow camera move over a still: in, across, and back, for as long as it is shown.
static func ken_burns(r: Control, sec := 26.0, zoom := 1.08, travel := Vector2(-28, -12)) -> void:
	r.resized.connect(func(): r.pivot_offset = r.size / 2.0)
	r.pivot_offset = r.size / 2.0
	var tw := r.create_tween().set_loops()
	tw.tween_property(r, "scale", Vector2(zoom, zoom), sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(r, "position", travel, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(r, "scale", Vector2(zoom * 0.97 + 0.03, zoom * 0.97 + 0.03), sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(r, "position", -travel * 0.6, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func grade_material(grade: String) -> ShaderMaterial:
	if _grade_shader == null:
		_grade_shader = Shader.new()
		_grade_shader.code = _GRADE_CODE
	var g: Dictionary = GRADES.get(grade, GRADES[""])
	var m := ShaderMaterial.new()
	m.shader = _grade_shader
	m.set_shader_parameter("sat", g["sat"])
	m.set_shader_parameter("bright", g["bright"])
	var t: Color = g["tint"]
	m.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	return m


## The light sweep for a title's letters. `span` is about the title's width in pixels.
static func sweep_material(span := 620.0, period := 7.0) -> ShaderMaterial:
	if _sweep_shader == null:
		_sweep_shader = Shader.new()
		_sweep_shader.code = _SWEEP_CODE
	var m := ShaderMaterial.new()
	m.shader = _sweep_shader
	m.set_shader_parameter("span", span)
	m.set_shader_parameter("period", period)
	return m


## A full-window shade: dark at the edges, clear in the middle.
static func vignette(parent: Control, strength := 0.7) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, strength * 0.35), Color(0, 0, 0, strength)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## Shade over the left of `parent`, for words laid over a painting.
static func shade_left(parent: Control, strength := 0.6) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.32, 0.62])
	g.colors = PackedColorArray([Color(0, 0, 0, strength), Color(0, 0, 0, strength * 0.6), Color(0, 0, 0, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	return shade


## The first of these screens (assets/art/screens or assets/gen/screens) that exists, or
## null: a painted screen first, today's picture as the fallback.
static func screen(ids: Array) -> Texture2D:
	for id in ids:
		var t := Art.tex("screens", String(id))
		if t != null:
			return t
	return null


## The painted chapter card of a campaign chapter (screens/ch-<n>-<chapter id>), or null.
static func chapter_art(index: int, chapter_id: String) -> Texture2D:
	return Art.tex("screens", "ch-%d-%s" % [index + 1, chapter_id])


## The icon of a discipline's points (Faith, Warp Charge, Command, Waaagh! Energy, Favour):
## icons/points_<name in lower case, spaces to underscores>, or null.
static func points_icon(points_name: String) -> Texture2D:
	var key := points_name.to_lower().replace("!", "").strip_edges().replace(" ", "_")
	return UIKit.painted_icon("points_" + key)


## A bar with the discipline's points icon before it, when there is one.
static func with_icon(bar: Control, tex: Texture2D, size := 26.0) -> Control:
	if tex == null:
		return bar
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var r := Art.rect(tex, Vector2(size, size))
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.tooltip_text = bar.tooltip_text
	row.add_child(r)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # as high as the gauges beside it
	row.add_child(bar)
	row.tooltip_text = bar.tooltip_text
	return row


## A soft round glow of `col`, added to what is under it (fire light, a shaft's pool).
static func glow_texture(col: Color, soft := 0.0) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35 + soft * 0.3, 1.0])
	g.colors = PackedColorArray([col, Color(col, col.a * 0.4), Color(col, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	return gt


static func additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


## Fire light from below that breathes and flickers: a wide warm glow along the foot of
## `parent`.
static func fire_glow(parent: Control, col := Color(1.0, 0.45, 0.12, 0.55), height := 0.55) -> FireGlow:
	var f := FireGlow.new()
	f.texture = glow_texture(col)
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.material = additive()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.anchor_left = -0.25
	f.anchor_right = 1.25
	f.anchor_top = 1.0 - height
	f.anchor_bottom = 1.0 + height
	parent.add_child(f)
	return f


## Ash or embers over a window. `falling` ash drifts down grey; embers rise and glow.
static func motes(parent: Control, count := 60, falling := true) -> Motes:
	var m := Motes.new()
	m.count = count
	m.falling = falling
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(m)
	return m


## Light falling from above onto the middle of `parent`: a few soft rays that sway.
static func light_shaft(parent: Control, col := Color(1.0, 0.86, 0.55, 0.22), at := 0.5) -> LightShaft:
	var s := LightShaft.new()
	s.color = col
	s.at = at
	s.material = additive()
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	return s


## Slides `nodes` in from `from` one after another, fading them up. Each node should sit
## in a plain Control (not a container) so that nothing lays it out again while it moves.
static func slide_in(nodes: Array, from := Vector2(-70, 0), stagger := 0.08, sec := 0.45, delay := 0.0) -> void:
	for i in nodes.size():
		var n: Control = nodes[i]
		if not is_instance_valid(n):
			continue
		var home := n.position
		n.position = home + from
		n.modulate.a = 0.0
		var tw := n.create_tween()
		tw.tween_interval(delay + stagger * i)
		tw.tween_property(n, "position", home, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(n, "modulate:a", 1.0, sec * 0.8)


## Holds `c` (a button, a label) in a plain Control of its size, so slide_in can move it.
static func sleeve(c: Control) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = c.get_combined_minimum_size()
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(c)
	c.minimum_size_changed.connect(func():
		if is_instance_valid(holder) and is_instance_valid(c):
			holder.custom_minimum_size = c.get_combined_minimum_size())
	return holder


## The painting of a stronghold for a new week, a hero for a hero raised, a unit for a unit
## that comes: whatever stands for an event, or null.
static func for_event(e: Dictionary, faction: String) -> Texture2D:
	var title := String(e.get("title", "")).to_lower()
	if title.contains("spawn"):
		return Art.hero("chaos_spawn")
	if e.has("hero_class"):
		return Art.hero(String(e["hero_class"]))
	if title.contains("week"):
		return screen(["week"]) if screen(["week"]) != null else Art.tex("strongholds", faction)
	return null


## Glow that breathes like a fire: slow swell, quick flicker.
class FireGlow:
	extends TextureRect
	var _t := randf() * 10.0

	func _process(delta: float) -> void:
		_t += delta
		var f := 0.78 + 0.12 * sin(_t * 1.3) + 0.06 * sin(_t * 4.7 + 1.0) + 0.05 * sin(_t * 11.0 + 2.0)
		modulate.a = clampf(f, 0.0, 1.0)


## The unit whose painting stands for a sub-faction on the setup screens: the first unit
## its rules favour (data/subfactions.json "units", then "growth"), else a unit picked to
## look the part. Only a picture: no rule reads this.
const SIGNATURE := {"argent_shroud": "dominions", "ebon_chalice": "novitiates", "white_scars": "assault_intercessors",
	"bad_moons": "meganobz", "blood_axes": "nobz", "undivided": "chaos_marines", "khorne": "chosen",
	"nurgle": "possessed", "tzeentch": "havocs"}


static func signature_unit(faction: String, sub_id: String) -> String:
	var sd := GameData.subfaction(faction, sub_id)
	for key in ["units", "growth"]:
		var d: Dictionary = sd.get(key, {})
		for uid in d:
			if Art.unit(String(uid)) != null:
				return String(uid)
	if SIGNATURE.has(sub_id) and Art.unit(String(SIGNATURE[sub_id])) != null:
		return String(SIGNATURE[sub_id])
	var units: Array = GameData.factions.get(faction, {}).get("units", [])
	return String(units[mini(1, units.size() - 1)]) if not units.is_empty() else ""


## A sub-faction's look beside its words: its signature unit's painting in a unit frame,
## named underneath. Null when there is no painting.
## A painting of the sub-faction itself (screens/subfaction_<id>) wins; its round emblem
## (emblems/<id>), when painted, sits on the card's lower corner.
static func subfaction_card(faction: String, sub_id: String, size := Vector2(76, 95)) -> Control:
	var sd := GameData.subfaction(faction, sub_id)
	var own := Art.tex("screens", "subfaction_" + sub_id)
	var card: Control
	if own != null:
		card = UIKit.portrait_card(own, "", String(sd.get("name", sub_id)), size)
	else:
		var uid := signature_unit(faction, sub_id)
		if uid == "" or Art.unit(uid) == null:
			return null
		card = UIKit.portrait_card(Art.unit(uid), "", "%s: %s" % [sd.get("name", sub_id), GameData.unit(uid).get("name", uid)], size)
	var em := Art.emblem(sub_id)
	if em != null:
		var e := Art.rect(em, Vector2.ZERO)
		e.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k := size.x * 0.44
		e.anchor_left = 1.0
		e.anchor_right = 1.0
		e.anchor_top = 1.0
		e.anchor_bottom = 1.0
		e.offset_left = -k * 0.8
		e.offset_right = k * 0.2
		e.offset_top = -k * 0.8
		e.offset_bottom = k * 0.2
		card.add_child(e)
	return card


## Fills `holder` with a row wash of the chosen sub-faction's painting (screens/subfaction_<id>),
## else the faction's. `sub_index` is the sub-faction picker's selection (-1: none yet).
static func fill_wash(holder: Control, faction: String, sub_index: int, strength := 0.32) -> void:
	UIKit.clear(holder)
	var sids := GameData.subfaction_ids(faction)
	var ids := ["faction_" + faction]
	if sub_index >= 0 and sub_index < sids.size():
		ids.push_front("subfaction_" + String(sids[sub_index]))
	var w := row_wash(screen(ids), strength)
	w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(w)


## A faint painting behind a row of a form, cropped to the row and shaded to the right so
## the words stay readable. Put it first in a MarginContainer with the row after it.
static func row_wash(tex: Texture2D, strength := 0.34) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	if tex != null:
		var r := Art.rect(tex, Vector2.ZERO)
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.modulate = Color(1, 1, 1, strength)
		holder.add_child(r)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.7)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shade)
	return holder


## Particles drawn in one pass: grey ash falling, or embers rising.
class Motes:
	extends Control
	var count := 60
	var falling := true
	var _p: Array = []

	func _ready() -> void:
		for i in count:
			_p.append(_spawn(true))

	func _spawn(anywhere: bool) -> Dictionary:
		var s := size if size.x > 0 else Vector2(1600, 900)
		var y := randf() * s.y if anywhere else (-10.0 if falling else s.y + 10.0)
		var v := Vector2(randf_range(-14, 22), randf_range(18, 46)) if falling else Vector2(randf_range(-8, 30), -randf_range(26, 80))
		return {"p": Vector2(randf() * s.x, y), "v": v, "r": randf_range(1.0, 3.2), "ph": randf() * TAU, "a": randf_range(0.35, 0.9)}

	func _process(delta: float) -> void:
		for i in _p.size():
			var e: Dictionary = _p[i]
			e["ph"] += delta * 2.0
			var sway := Vector2(sin(e["ph"]) * 12.0, 0.0)
			e["p"] += (e["v"] + sway) * delta
			if e["p"].y > size.y + 14 or e["p"].y < -14 or e["p"].x > size.x + 14 or e["p"].x < -14:
				_p[i] = _spawn(false)
		queue_redraw()

	func _draw() -> void:
		for e in _p:
			var a: float = e["a"]
			if falling:
				var r: float = e["r"]
				draw_circle(e["p"], r * 2.2, Color(0.6, 0.58, 0.56, a * 0.12))
				draw_rect(Rect2(e["p"] - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), Color(0.74, 0.72, 0.7, a * 0.75))
			else:
				var fl: float = 0.55 + 0.45 * sin(e["ph"] * 2.0)
				draw_circle(e["p"], e["r"] * 3.2, Color(1.0, 0.45, 0.1, a * fl * 0.16))
				draw_circle(e["p"], e["r"], Color(1.0, 0.78, 0.38, a * fl))


## Soft rays from above, fanning down onto one spot, swaying slowly.
class LightShaft:
	extends Control
	var color := Color(1.0, 0.86, 0.55, 0.22)
	var at := 0.5
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var top := Vector2(size.x * at + sin(_t * 0.21) * 20.0, -40.0)
		for k in 6:
			var spread := 0.11 + 0.05 * k
			var sway := sin(_t * (0.3 + k * 0.07) + k) * 0.025
			var cx := size.x * (at + sway + (k - 2.5) * 0.018)
			var w := size.x * spread * 0.5
			var foot := size.y * 1.02
			var a := color.a * (0.55 + 0.45 * sin(_t * (0.5 + k * 0.11) + k * 1.7)) / (1.0 + k * 0.35)
			# Bright down the middle, fading to nothing at both edges and toward the foot.
			var tw := 26.0 + k * 14.0
			var pts := PackedVector2Array([top + Vector2(-tw, 0), top, top + Vector2(tw, 0), Vector2(cx + w, foot), Vector2(cx, foot), Vector2(cx - w, foot)])
			var cols := PackedColorArray([Color(color, 0.0), Color(color, a), Color(color, 0.0), Color(color, 0.0), Color(color, a * 0.12), Color(color, 0.0)])
			draw_polygon(pts, cols)
