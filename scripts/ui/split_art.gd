class_name SplitArt
extends Control
## The two armies of a battle as two paintings side by side, split by a slanted seam
## that burns where they meet. Used for the opening of a battle (the halves sweep in
## from their own sides and part again) and behind the quick battle.
##
##   var art := SplitArt.new()
##   art.left_tex = SplitArt.side_art(battle, "attacker", "space_marines")
##   art.right_tex = SplitArt.side_art(battle, "defender", "orks")
##   art.k = 0.0                      # then tween k to 1.0 to sweep them in
##   art.names = [["Space Marines", "Led by Captain Varn", col_a], ["Orks", "", col_b]]

var left_tex: Texture2D
var right_tex: Texture2D
## 0: both paintings off screen, 1: they meet in the middle.
var k := 1.0:
	set(v):
		k = v
		queue_redraw()
## 0..1: how hot the seam burns.
var seam := 0.0:
	set(v):
		seam = v
		queue_redraw()
## 0..1: a slow push-in on both paintings.
var zoom := 0.0:
	set(v):
		zoom = v
		queue_redraw()
## How bright the paintings are drawn (1 = as painted).
var light := 0.86
## How dark the screen behind goes while they slide in.
var backing := 0.5
## [[name, line under it, colour], ...] for the left and right side, or empty.
var names: Array = []
## The seam's lean, as a share of the height.
var slant := 0.16

var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The painting a side is shown with: its faction's battle scene, a hero's portrait for
## a side without one, or for guards their strongest unit.
static func side_art(battle: Dictionary, side: String, faction: String) -> Texture2D:
	if faction != "":
		var art := Art.tex("screens", "faction_" + faction)
		if art != null:
			return art
	var b: Dictionary = battle[side]
	if b["hero"] != null:
		var h := Art.hero_of(b["hero"])
		if h != null:
			return h
	var best: Texture2D = null
	var best_tier := -1
	for st in b["stacks"]:
		var tier := int(GameData.unit(st["unit"])["tier"])
		if tier <= best_tier:
			continue
		var art := Art.tex("units", String(st["unit"]) + "_full")
		if art == null:
			art = Art.unit(String(st["unit"]))
		if art != null:
			best = art
			best_tier = tier
	return best


func _process(delta: float) -> void:
	_t += delta
	if seam > 0.01:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var sl := h * slant
	var mid := w / 2.0
	var gone := (1.0 - k) * (mid + sl + 60.0)
	if backing > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, backing * k))
	var lp := PackedVector2Array([Vector2(-20.0 - gone, 0), Vector2(mid + sl - gone, 0), Vector2(mid - sl - gone, h), Vector2(-20.0 - gone, h)])
	var rp := PackedVector2Array([Vector2(mid + sl + gone, 0), Vector2(w + 20.0 + gone, 0), Vector2(w + 20.0 + gone, h), Vector2(mid - sl + gone, h)])
	_half(lp, left_tex, Rect2(Vector2(-gone, 0), Vector2(mid + sl, h)), false)
	# The same painting on both sides (a mirror match) is turned round on the right.
	_half(rp, right_tex, Rect2(Vector2(mid - sl + gone, 0), Vector2(w - mid + sl, h)), left_tex == right_tex)
	if seam > 0.01 and k > 0.98:
		var top := Vector2(mid + sl, 0)
		var bottom := Vector2(mid - sl, h)
		var soft := FxLayer.soft_tex()
		for i in 17:
			var q := top.lerp(bottom, i / 16.0)
			var r := 70.0 + 30.0 * sin(_t * 9.0 + i * 1.7)
			draw_texture_rect(soft, Rect2(q - Vector2(r * 0.6, r), Vector2(r * 0.6, r) * 2.0), false, Color(1.0, 0.42, 0.1, 0.45 * seam))
		draw_line(top, bottom, Color(1.0, 0.6, 0.2, 0.8 * seam), 9.0, true)
		draw_line(top, bottom, Color(1.0, 0.85, 0.55, seam), 4.0, true)
		draw_line(top, bottom, Color(1.0, 0.98, 0.9, seam), 1.5, true)
	var a := clampf(k * 1.6 - 0.6, 0.0, 1.0)
	if a > 0.0 and names.size() == 2:
		var font := UIKit.display_font()
		_name(font, names[0], Vector2(56.0 - gone, h - 150.0), HORIZONTAL_ALIGNMENT_LEFT, a)
		_name(font, names[1], Vector2(w - 56.0 - 760.0 + gone, 110.0), HORIZONTAL_ALIGNMENT_RIGHT, a)


## One army's half: its painting cropped to fill the slanted half.
func _half(pts: PackedVector2Array, tex: Texture2D, r: Rect2, mirror: bool) -> void:
	if tex == null:
		draw_colored_polygon(pts, Color(0.06, 0.05, 0.04))
		return
	var ts := tex.get_size()
	var shown := ts * maxf(r.size.x / ts.x, r.size.y / ts.y) * (1.0 + 0.05 * zoom)
	var off := r.position + (r.size - shown) / 2.0
	var uvs := PackedVector2Array()
	for q in pts:
		var uv := (q - off) / shown
		uvs.append(Vector2(1.0 - uv.x, uv.y) if mirror else uv)
	draw_colored_polygon(pts, Color(light, light * 0.98, light * 0.95), uvs, tex)


func _name(font: Font, entry: Array, at: Vector2, align: HorizontalAlignment, a: float) -> void:
	var title := String(entry[0])
	var sub := String(entry[1])
	var col: Color = entry[2]
	var width := 760.0
	var band := Rect2(at + Vector2(-30.0, -60.0), Vector2(width + 60.0, 112.0 if sub != "" else 76.0))
	var clear := Color(0, 0, 0, 0)
	var shade := Color(0, 0, 0, 0.6 * a)
	var pts := PackedVector2Array([band.position, Vector2(band.end.x, band.position.y), band.end, Vector2(band.position.x, band.end.y)])
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		draw_polygon(pts, PackedColorArray([shade, clear, clear, shade]))
	else:
		draw_polygon(pts, PackedColorArray([clear, shade, shade, clear]))
	draw_string_outline(font, at, title, align, width, 46, 10, Color(0, 0, 0, 0.9 * a))
	draw_string(font, at, title, align, width, 46, Color(col.lightened(0.45), a))
	if sub != "":
		draw_string_outline(font, at + Vector2(0, 40), sub, align, width, 24, 8, Color(0, 0, 0, 0.9 * a))
		draw_string(font, at + Vector2(0, 40), sub, align, width, 24, Color(UIKit.PARCHMENT, a))
