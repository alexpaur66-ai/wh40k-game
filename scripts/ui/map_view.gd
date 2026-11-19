class_name MapView
extends Node2D
## Draws the hex map and turns clicks into hex events.
##
## Terrain is textured with the art library (scripts/ui/art.gd) in world-space UVs so it
## flows across hexes; unexplored hexes are an ash-cloud shroud, explored hexes out of
## sight are dimmed. Tokens use the art for strongholds, sites, lairs and heroes and fall
## back to shapes drawn in code when a picture is missing. A child layer draws the
## things that change on every mouse move (hover, path, reach) so moving the mouse does
## not repaint the whole map.

signal hex_clicked(cell: Vector2i)
signal hex_right_clicked(cell: Vector2i)
signal hex_hovered(cell: Vector2i)

const HEX_SIZE := 34.0
const TILE_WORLD := 150.0     # world pixels covered by one terrain texture
const OBJECT_SIZE := 70.0
const TOWN_SIZE := 104.0
const HERO_SIZE := 46.0

var gs: GameState
var viewer := 0
var selected_hero_id := -1
var path_preview: Array = []:
	set(v):
		path_preview = v
		if _overlay:
			_overlay.queue_redraw()
var path_costs: Array = []
var reach: Dictionary = {}:
	set(v):
		reach = v
		if _overlay:
			_overlay.queue_redraw()
var hover := Vector2i(-1, -1)
var _font: Font
var _drag_from := Vector2.ZERO
var _right_down := false
var _dragged := false
var _visible_cache = null
var _overlay: MapOverlay
var _time := 0.0


func _ready() -> void:
	_font = UIKit.display_font()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_overlay = MapOverlay.new()
	_overlay.map = self
	add_child(_overlay)


func _process(delta: float) -> void:
	_time += delta
	if visible and _overlay:
		_overlay.queue_redraw()   # pulsing selection ring and lair markers


func cell_center(c: Vector2i) -> Vector2:
	return Hex.to_pixel(c, HEX_SIZE)


func map_pixel_size() -> Vector2:
	return Vector2(HEX_SIZE * Hex.SQRT3 * (gs.width() + 0.5), HEX_SIZE * 1.5 * gs.height() + HEX_SIZE * 0.5)


## Forget cached fog-of-war; call after the game state changes.
func invalidate() -> void:
	_visible_cache = null
	queue_redraw()
	if _overlay:
		_overlay.queue_redraw()


func visible_now() -> Dictionary:
	if _visible_cache == null:
		_visible_cache = gs.visible_cells(viewer)
	return _visible_cache


func queue_redraw_all() -> void:
	invalidate()


func _unhandled_input(event: InputEvent) -> void:
	if gs == null or not visible:
		return
	if event is InputEventMouseMotion:
		var c := Hex.from_pixel(get_global_mouse_position(), HEX_SIZE)
		if c != hover:
			hover = c
			hex_hovered.emit(c)
			_overlay.queue_redraw()
		if _right_down and event.relative.length() > 0.0:
			_dragged = true
	elif event is InputEventMouseButton:
		var c := Hex.from_pixel(get_global_mouse_position(), HEX_SIZE)
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and gs.in_bounds(c):
			hex_clicked.emit(c)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_right_down = true
				_dragged = false
			else:
				_right_down = false
				if not _dragged:
					hex_right_clicked.emit(c)


func _hex_uvs(pts: PackedVector2Array) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(p / TILE_WORLD)
	return uvs


func _variant(c: Vector2i) -> int:
	return 1 + int(abs(c.x * 73856093 ^ c.y * 19349663)) % 3


func _draw() -> void:
	if gs == null:
		return
	var explored: Dictionary = gs.player(viewer)["explored"]
	var seen := visible_now()
	var fog_tex := Art.tex("terrain", "shroud")
	if fog_tex == null:
		fog_tex = Art.terrain("#", 1)
	var terrain_defs: Dictionary = GameData.world["terrain"]

	# Shroud under everything, slightly bigger than the map.
	var size := map_pixel_size()
	var shroud := PackedVector2Array([Vector2(-200, -200), Vector2(size.x + 200, -200), size + Vector2(200, 200), Vector2(-200, size.y + 200)])
	if fog_tex != null:
		draw_colored_polygon(shroud, Color(0.38, 0.33, 0.3), _hex_uvs(shroud), fog_tex)
	else:
		draw_colored_polygon(shroud, Color(0.06, 0.05, 0.05))

	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not explored.has(c):
				continue
			var center := cell_center(c)
			var pts := Hex.corners(center, HEX_SIZE + 0.6)
			var t: String = gs.terrain_at(c)
			var tex := Art.terrain(t, _variant(c))
			var tint := Color.WHITE if seen.has(c) else Color(0.5, 0.48, 0.52)
			if tex != null:
				draw_colored_polygon(pts, tint, _hex_uvs(pts), tex)
			else:
				draw_colored_polygon(pts, Color(terrain_defs[t]["color"]) * tint)
			_draw_terrain_mark(t, center, tint)

	# Hex rims and the shroud edge.
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not explored.has(c):
				continue
			var pts := Hex.corners(cell_center(c), HEX_SIZE - 0.5)
			pts.append(pts[0])
			draw_polyline(pts, Color(0, 0, 0, 0.28), 1.2, true)

	for o in gs.data["objects"]:
		if explored.has(o["pos"]) and gs.object_at(o["pos"]) != null:
			_draw_object(o, seen.has(o["pos"]))
	for town in gs.data["towns"]:
		if explored.has(town["pos"]):
			_draw_town(town)
	for h in gs.data["heroes"]:
		if h["alive"] and (h["owner"] == viewer or seen.has(h["pos"])):
			_draw_hero(h)


func _draw_terrain_mark(t: String, center: Vector2, tint: Color) -> void:
	match t:
		"#":
			var col := Color(0.09, 0.08, 0.07) * tint
			col.a = 1.0
			draw_colored_polygon(PackedVector2Array([center + Vector2(-22, 16), center + Vector2(-8, -22), center + Vector2(0, -8), center + Vector2(8, -26), center + Vector2(24, 16)]), col)
			draw_polyline(PackedVector2Array([center + Vector2(-8, -22), center + Vector2(0, -8), center + Vector2(8, -26)]), Color(0.9, 0.5, 0.2, 0.35) * tint, 1.5)
		"h":
			draw_polyline(PackedVector2Array([center + Vector2(-20, 10), center + Vector2(-8, -6), center + Vector2(2, 4), center + Vector2(12, -8), center + Vector2(22, 10)]), Color(0, 0, 0, 0.35), 2.5, true)
		"~":
			draw_circle(center + Vector2(-8, 2), 5, Color(0.6, 0.9, 0.25, 0.25) * tint)
			draw_circle(center + Vector2(7, -5), 3.5, Color(0.6, 0.9, 0.25, 0.22) * tint)


func _tex_at(tex: Texture2D, center: Vector2, size: float, lift := 0.3, mod := Color.WHITE) -> void:
	var s := Vector2(size, size * tex.get_height() / maxf(1.0, tex.get_width()))
	draw_texture_rect(tex, Rect2(center - Vector2(s.x / 2, s.y * (0.5 + lift)), s), false, mod)


func _draw_object(o: Dictionary, in_sight: bool) -> void:
	var def := GameData.object_def(o["type"])
	var c := cell_center(o["pos"])
	var kind: String = def["kind"]
	var tex := Art.tex("objects", o["type"])
	var mod := Color.WHITE if in_sight else Color(0.6, 0.58, 0.6)
	if kind in ["lair", "cache"] and o["cleared"]:
		mod = Color(0.35, 0.32, 0.32, 0.85)
	if kind == "shrine" and _shrine_used_by_viewer(o):
		mod = Color(0.55, 0.55, 0.6)
	if tex != null:
		_tex_at(tex, c, OBJECT_SIZE, 0.25, mod)
	else:
		draw_circle(c, 15, Color(0.15, 0.13, 0.1))
	if kind == "site":
		var flag := Color(0.55, 0.55, 0.55) if o["owner"] < 0 else GameData.faction_color(gs.player(o["owner"])["faction"])
		var pole := c + Vector2(18, -14)
		draw_line(pole, pole + Vector2(0, -30), Color(0.1, 0.08, 0.06), 2.0)
		draw_colored_polygon(PackedVector2Array([pole + Vector2(0, -30), pole + Vector2(16, -26), pole + Vector2(0, -20)]), flag)


func _shrine_used_by_viewer(o: Dictionary) -> bool:
	for id in o["visited"]:
		var h = gs.hero_by_id(id)
		if h != null and h["owner"] == viewer:
			return true
	return false


func _draw_town(town: Dictionary) -> void:
	var c := cell_center(town["pos"])
	var owner_col := GameData.faction_color(gs.player(town["owner"])["faction"]) if town["owner"] >= 0 else Color.GRAY
	draw_circle(c + Vector2(0, 6), HEX_SIZE * 0.9, Color(owner_col, 0.28))
	var tex := Art.tex("strongholds", String(town["faction"]) + "_token")
	if tex != null:
		_tex_at(tex, c, TOWN_SIZE, 0.32)
	else:
		draw_rect(Rect2(c - Vector2(20, 16), Vector2(40, 32)), owner_col.darkened(0.3))
	# name plate
	var name: String = town["name"]
	var w := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14
	var plate := Rect2(c + Vector2(-w / 2, 26), Vector2(w, 18))
	draw_rect(plate, Color(0.06, 0.05, 0.04, 0.88))
	draw_rect(plate, owner_col.lightened(0.2), false, 1.5)
	draw_string(_font, plate.position + Vector2(7, 13.5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIKit.PARCHMENT)


func _draw_hero(h: Dictionary) -> void:
	var c := cell_center(h["pos"]) + Vector2(0, -6)
	var col := GameData.faction_color(gs.player(h["owner"])["faction"])
	var r := HERO_SIZE / 2
	draw_circle(c + Vector2(2, 4), r + 3, Color(0, 0, 0, 0.5))
	draw_circle(c, r + 3, col.lightened(0.15))
	var med := Art.medallion(h["class_id"])
	if med != null:
		draw_texture_rect(med, Rect2(c - Vector2(r, r), Vector2(r, r) * 2), false)
	else:
		draw_circle(c, r, col)
	draw_arc(c, r + 3, 0, TAU, 40, UIKit.GOLD.darkened(0.2), 1.5, true)
	# level badge
	draw_circle(c + Vector2(r * 0.8, -r * 0.8), 9, Color(0.08, 0.06, 0.05))
	draw_arc(c + Vector2(r * 0.8, -r * 0.8), 9, 0, TAU, 20, UIKit.GOLD, 1.2, true)
	draw_string(_font, c + Vector2(r * 0.8 - 10, -r * 0.8 + 4.5), str(h["level"]), HORIZONTAL_ALIGNMENT_CENTER, 20, 12, UIKit.GOLD)
	if h["owner"] == viewer:
		var frac: float = float(h["move_left"]) / maxf(1.0, HeroStats.compute(h)["move"])
		draw_rect(Rect2(c + Vector2(-r, r + 6), Vector2(r * 2, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(c + Vector2(-r, r + 6), Vector2(r * 2 * frac, 5)), UIKit.GOOD)


func threat_for(cell: Vector2i) -> Dictionary:
	var h = gs.hero_by_id(selected_hero_id)
	if h == null or not h["alive"] or h["owner"] != viewer or not gs.has_method("threat_at"):
		return {}
	if not visible_now().has(cell):
		return {}
	return gs.call("threat_at", h, cell)


## Hover, path, reach, selection pulse and lair markers. Redrawn every frame (cheap).
class MapOverlay:
	extends Node2D
	var map: MapView

	func _draw() -> void:
		if map == null or map.gs == null:
			return
		var gs := map.gs
		var seen := map.visible_now()
		for c in map.reach:
			if seen.has(c):
				draw_colored_polygon(Hex.corners(map.cell_center(c), MapView.HEX_SIZE - 3), Color(1, 0.85, 0.4, 0.10))
		var pulse := 0.5 + 0.5 * sin(map._time * 4.0)
		# lair markers: a red crossed-blades badge over uncleared, visible lairs
		var explored: Dictionary = gs.player(map.viewer)["explored"]
		for o in gs.data["objects"]:
			if GameData.object_def(o["type"])["kind"] != "lair" or o["cleared"] or not explored.has(o["pos"]):
				continue
			var p: Vector2 = map.cell_center(o["pos"]) + Vector2(0, -MapView.OBJECT_SIZE * 0.62)
			_blades(p, Color(0.85, 0.2, 0.15), 1.0 + 0.12 * pulse)
			var th := map.threat_for(o["pos"])
			if not th.is_empty():
				_threat_badge(p + Vector2(0, -16), String(th.get("word", "")))
		# selected hero ring
		var sel = gs.hero_by_id(map.selected_hero_id)
		if sel != null and sel["alive"]:
			var c: Vector2 = map.cell_center(sel["pos"]) + Vector2(0, -6)
			draw_arc(c, MapView.HERO_SIZE / 2 + 7 + pulse * 2, 0, TAU, 48, Color(UIKit.GOLD, 0.6 + 0.4 * pulse), 2.5, true)
		_draw_path()
		if gs.in_bounds(map.hover):
			var hp := Hex.corners(map.cell_center(map.hover), MapView.HEX_SIZE - 1)
			hp.append(hp[0])
			draw_polyline(hp, UIKit.GOLD, 2.0, true)

	func _blades(p: Vector2, col: Color, s: float) -> void:
		draw_circle(p, 11 * s, Color(0.08, 0.04, 0.03, 0.9))
		draw_arc(p, 11 * s, 0, TAU, 24, col, 1.5, true)
		draw_line(p + Vector2(-6, 6) * s, p + Vector2(6, -6) * s, col.lightened(0.3), 2.2)
		draw_line(p + Vector2(6, 6) * s, p + Vector2(-6, -6) * s, col.lightened(0.3), 2.2)

	func _threat_badge(p: Vector2, word: String) -> void:
		var col: Color = {"Easy": UIKit.GOOD, "Favourable": UIKit.GOOD, "Even": UIKit.GOLD, "Risky": Color(0.95, 0.55, 0.2), "Deadly": UIKit.BAD}.get(word, UIKit.PARCHMENT)
		var f := UIKit.body_font()
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
		var r := Rect2(p - Vector2(w / 2, 14), Vector2(w, 15))
		draw_rect(r, Color(0.05, 0.04, 0.03, 0.85))
		draw_rect(r, col, false, 1.0)
		draw_string(f, r.position + Vector2(5, 12), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

	func _draw_path() -> void:
		if map.path_preview.is_empty():
			return
		var h = map.gs.hero_by_id(map.selected_hero_id)
		if h == null:
			return
		var left: int = h["move_left"]
		var prev: Vector2 = map.cell_center(h["pos"])
		for i in map.path_preview.size():
			var cell: Vector2i = map.path_preview[i]
			var c := map.cell_center(cell)
			var ok: bool = int(map.path_costs[i]) <= left
			var col := UIKit.GOOD if ok else Color(0.95, 0.68, 0.2)
			var dir := (c - prev).normalized()
			var mid := prev.lerp(c, 0.5)
			if i == map.path_preview.size() - 1:
				var fight := not map.gs.battle_preview(h, cell).is_empty()
				if fight:
					_blades(c, UIKit.BAD, 1.4)
				else:
					draw_arc(c, 12, 0, TAU, 24, col, 3.0, true)
					draw_circle(c, 4, col)
			else:
				_chevron(c, dir, col)
			_chevron(mid, dir, Color(col, 0.7))
			prev = c

	func _chevron(p: Vector2, dir: Vector2, col: Color) -> void:
		var n := Vector2(-dir.y, dir.x)
		draw_polyline(PackedVector2Array([p - dir * 5 + n * 6, p + dir * 4, p - dir * 5 - n * 6]), Color(0, 0, 0, 0.6), 5.0, true)
		draw_polyline(PackedVector2Array([p - dir * 5 + n * 6, p + dir * 4, p - dir * 5 - n * 6]), col, 3.0, true)
