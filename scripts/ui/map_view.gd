class_name MapView
extends Node2D
## Draws the hex map with placeholder shapes and turns clicks into hex events.
## All art is drawn in _draw() so there are no image assets yet.

signal hex_clicked(cell: Vector2i)
signal hex_right_clicked(cell: Vector2i)
signal hex_hovered(cell: Vector2i)

const HEX_SIZE := 34.0

var gs: GameState
var viewer := 0
var selected_hero_id := -1
var path_preview: Array = []
var path_costs: Array = []
var reach: Dictionary = {}
var hover := Vector2i(-1, -1)
var _font: Font
var _drag_from := Vector2.ZERO
var _right_down := false
var _dragged := false


func _ready() -> void:
	_font = ThemeDB.fallback_font


func cell_center(c: Vector2i) -> Vector2:
	return Hex.to_pixel(c, HEX_SIZE)


func map_pixel_size() -> Vector2:
	return Vector2(HEX_SIZE * Hex.SQRT3 * (gs.width() + 0.5), HEX_SIZE * 1.5 * gs.height() + HEX_SIZE * 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if gs == null or not visible:
		return
	if event is InputEventMouseMotion:
		var c := Hex.from_pixel(get_global_mouse_position(), HEX_SIZE)
		if c != hover:
			hover = c
			hex_hovered.emit(c)
			queue_redraw()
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


func _draw() -> void:
	if gs == null:
		return
	var explored: Dictionary = gs.player(viewer)["explored"]
	var visible_now := gs.visible_cells(viewer)
	var terrain_defs: Dictionary = GameData.world["terrain"]

	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			var center := cell_center(c)
			var pts := Hex.corners(center, HEX_SIZE - 0.5)
			if not explored.has(c):
				draw_colored_polygon(pts, Color(0.02, 0.02, 0.025))
				continue
			var t: String = gs.terrain_at(c)
			var col := Color(terrain_defs[t]["color"])
			col = col.lightened(0.04 * ((x * 7 + y * 13) % 3))
			draw_colored_polygon(pts, col)
			_draw_terrain_mark(t, center)
			if reach.has(c) and visible_now.has(c):
				draw_colored_polygon(Hex.corners(center, HEX_SIZE - 3), Color(1, 0.85, 0.4, 0.16))
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(0, 0, 0, 0.35), 1.0)

	for o in gs.data["objects"]:
		if explored.has(o["pos"]) and gs.object_at(o["pos"]) != null:
			_draw_object(o)
	for town in gs.data["towns"]:
		if explored.has(town["pos"]):
			_draw_town(town)

	_draw_path()

	for h in gs.data["heroes"]:
		if h["alive"] and (h["owner"] == viewer or visible_now.has(h["pos"])):
			_draw_hero(h)

	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if explored.has(c) and not visible_now.has(c):
				draw_colored_polygon(Hex.corners(cell_center(c), HEX_SIZE - 0.5), Color(0, 0, 0, 0.45))

	if gs.in_bounds(hover):
		var hp := Hex.corners(cell_center(hover), HEX_SIZE - 1)
		hp.append(hp[0])
		draw_polyline(hp, UIKit.GOLD, 2.0)


func _draw_terrain_mark(t: String, center: Vector2) -> void:
	match t:
		"h":
			draw_polyline(PackedVector2Array([center + Vector2(-14, 8), center + Vector2(-4, -6), center + Vector2(4, 4), center + Vector2(10, -4), center + Vector2(16, 8)]), Color(0, 0, 0, 0.35), 2.0)
		"r":
			draw_rect(Rect2(center + Vector2(-13, -2), Vector2(7, 12)), Color(0, 0, 0, 0.3))
			draw_rect(Rect2(center + Vector2(-2, -10), Vector2(6, 20)), Color(0, 0, 0, 0.3))
			draw_rect(Rect2(center + Vector2(8, 0), Vector2(6, 10)), Color(0, 0, 0, 0.3))
		"#":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-16, 12), center + Vector2(-4, -16), center + Vector2(4, -4), center + Vector2(10, -12), center + Vector2(18, 12)]), Color(0.12, 0.11, 0.1))
		"~":
			draw_circle(center + Vector2(-8, 2), 5, Color(0.5, 0.8, 0.2, 0.35))
			draw_circle(center + Vector2(7, -5), 4, Color(0.5, 0.8, 0.2, 0.35))
		"=":
			draw_circle(center, 4, Color(0, 0, 0, 0.15))


func _draw_object(o: Dictionary) -> void:
	var def := GameData.object_def(o["type"])
	var c := cell_center(o["pos"])
	var kind: String = def["kind"]
	match kind:
		"site":
			var flag := Color(0.55, 0.55, 0.55) if o["owner"] < 0 else GameData.faction_color(gs.player(o["owner"])["faction"])
			draw_circle(c, 15, Color(0.15, 0.13, 0.1))
			draw_arc(c, 15, 0, TAU, 24, flag, 3.0)
			var letter: String = {"manufactorum": "M", "refinery": "P", "reliquary": "R"}.get(o["type"], "?")
			_text(c + Vector2(0, 6), letter, 18, UIKit.PARCHMENT)
		"shrine":
			var used := _shrine_used_by_viewer(o)
			var col := Color(0.55, 0.75, 0.95) if not used else Color(0.4, 0.45, 0.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(13, 0), c + Vector2(0, 16), c + Vector2(-13, 0)]), col)
			_text(c + Vector2(0, 5), "*", 14, Color(0.1, 0.1, 0.15))
		"cache":
			draw_rect(Rect2(c - Vector2(10, 8), Vector2(20, 16)), Color(0.6, 0.45, 0.2))
			draw_rect(Rect2(c - Vector2(10, 8), Vector2(20, 16)), Color(0.2, 0.15, 0.05), false, 2.0)
		"lair":
			var col := Color(0.75, 0.15, 0.15) if not o["cleared"] else Color(0.3, 0.25, 0.25)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -17), c + Vector2(16, 13), c + Vector2(-16, 13)]), col)
			_text(c + Vector2(0, 10), "!" if not o["cleared"] else "x", 16, UIKit.PARCHMENT)


func _shrine_used_by_viewer(o: Dictionary) -> bool:
	for id in o["visited"]:
		var h = gs.hero_by_id(id)
		if h != null and h["owner"] == viewer:
			return true
	return false


func _draw_town(town: Dictionary) -> void:
	var c := cell_center(town["pos"])
	var fcol := GameData.faction_color(town["faction"])
	var owner_col := GameData.faction_color(gs.player(town["owner"])["faction"]) if town["owner"] >= 0 else Color.GRAY
	draw_rect(Rect2(c - Vector2(24, 20), Vector2(48, 40)), Color(0.12, 0.1, 0.08))
	draw_rect(Rect2(c - Vector2(20, 16), Vector2(40, 32)), fcol.darkened(0.3))
	for i in 4:
		draw_rect(Rect2(c + Vector2(-20 + i * 11, -24), Vector2(7, 8)), fcol.darkened(0.3))
	draw_rect(Rect2(c - Vector2(24, 20), Vector2(48, 40)), owner_col, false, 3.0)
	_text(c + Vector2(0, 36), town["name"], 12, UIKit.PARCHMENT)


func _draw_hero(h: Dictionary) -> void:
	var c := cell_center(h["pos"]) + Vector2(0, -2)
	var col := GameData.faction_color(gs.player(h["owner"])["faction"])
	var accent := Color(GameData.factions[gs.player(h["owner"])["faction"]]["accent"])
	if h["id"] == selected_hero_id:
		draw_circle(c, 19, UIKit.GOLD)
	draw_circle(c, 16, accent)
	draw_circle(c, 13, col)
	var cls: String = GameData.hero_classes[h["class_id"]]["name"]
	_text(c + Vector2(0, 6), cls.substr(0, 1), 18, Color.WHITE if col.get_luminance() < 0.6 else Color.BLACK)
	draw_circle(c + Vector2(13, -13), 8, Color(0.1, 0.08, 0.06))
	_text(c + Vector2(13, -9), str(h["level"]), 11, UIKit.GOLD)
	if h["owner"] == viewer:
		var frac: float = float(h["move_left"]) / maxf(1.0, HeroStats.compute(h)["move"])
		draw_rect(Rect2(c + Vector2(-14, 18), Vector2(28, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(c + Vector2(-14, 18), Vector2(28 * frac, 4)), UIKit.GOOD)


func _draw_path() -> void:
	if path_preview.is_empty():
		return
	var h = gs.hero_by_id(selected_hero_id)
	if h == null:
		return
	var left: int = h["move_left"]
	for i in path_preview.size():
		var c := cell_center(path_preview[i])
		var ok: bool = int(path_costs[i]) <= left
		var col := UIKit.GOOD if ok else Color(0.9, 0.7, 0.2)
		if i == path_preview.size() - 1:
			draw_arc(c, 10, 0, TAU, 20, col, 3.0)
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), col, 3.0)
			draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), col, 3.0)
		else:
			draw_circle(c, 5, col)


func _text(pos: Vector2, s: String, size: int, col: Color) -> void:
	draw_string_outline(_font, pos - Vector2(100, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 200, size, 3, Color(0, 0, 0, 0.8))
	draw_string(_font, pos - Vector2(100, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 200, size, col)
