class_name Minimap
extends Control
## The whole map in small at the top of the side panel, as in Heroes (decision 0021):
## the land the side has explored in its terrain's colour (dimmed where it is not in
## sight now), strongholds and captured sites in their holder's colour, unpurged lairs
## as red sparks, the side's heroes and the enemy heroes in sight as bright beads, and a
## gilt box round what the screen shows. A click or a drag there moves the view.
##
## The land is drawn by a child that repaints only when what the side knows changes;
## this node paints the marks and the view box every frame.

## main.gd: gs, map_view, camera, look_at_world(), _shown_player(), field_rect().
var main: Node
var _ground: Ground
var _sig := 0
var _check_t := 0.0
var _dragging := false
var _t := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	tooltip_text = "The map. Click or drag to look elsewhere."
	_ground = Ground.new()
	_ground.mini = self
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.show_behind_parent = true   # the marks this node draws lie on the land
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ground)
	resized.connect(func(): _ground.queue_redraw())


func _gs() -> GameState:
	return main.gs if main != null else null


## Map space (MapView's) to this control's space: [scale, offset].
func _fit() -> Array:
	var gs := _gs()
	if gs == null or main.map_view == null:
		return [1.0, Vector2.ZERO]
	var world: Rect2 = _world_rect()
	var k := minf((size.x - 6.0) / world.size.x, (size.y - 6.0) / world.size.y)
	var off := (size - world.size * k) / 2.0 - world.position * k
	return [k, off]


func _world_rect() -> Rect2:
	var hx := MapView.HEX_SIZE
	return Rect2(Vector2(-hx * Hex.SQRT3 / 2.0, -hx), main.map_view.map_pixel_size())


func to_mini(world: Vector2) -> Vector2:
	var f := _fit()
	return world * float(f[0]) + Vector2(f[1])


func to_world(p: Vector2) -> Vector2:
	var f := _fit()
	return (p - Vector2(f[1])) / maxf(0.0001, float(f[0]))


func _process(delta: float) -> void:
	var gs := _gs()
	if gs == null or not is_visible_in_tree():
		return
	_t += delta
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.25
		var sig := _signature()
		if sig != _sig:
			_sig = sig
			_ground.queue_redraw()
	queue_redraw()


## What the side knows: the land explored, what is in sight, who holds what.
func _signature() -> int:
	var gs := _gs()
	var pi: int = main._shown_player()
	var owners: Array = []
	for o in gs.data["objects"]:
		owners.append([o.get("owner", -1), o.get("cleared", false)])
	for t in gs.data["towns"]:
		owners.append(t["owner"])
	# The cells in sight by identity, not count: a hero walking through explored land
	# keeps the count but moves the bright patch.
	return hash([pi, gs.player(pi)["explored"].size(), main.map_view.visible_now().hash(), owners, size])


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_look(event.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_look(event.position)
		accept_event()


func _look(p: Vector2) -> void:
	if main == null or main.busy or main.modal_count > 0:
		return
	main.look_at_world(to_world(p))


func _draw() -> void:
	var gs := _gs()
	if gs == null:
		return
	var pi: int = main._shown_player()
	var explored: Dictionary = gs.player(pi)["explored"]
	var seen: Dictionary = main.map_view.visible_now()
	var k: float = _fit()[0]
	var r := maxf(2.0, MapView.HEX_SIZE * k * 0.9)
	# Strongholds and sites: a square in the holder's colour, gilt-rimmed for a stronghold.
	for o in gs.data["objects"]:
		if not explored.has(o["pos"]) or gs.object_at(o["pos"]) == null:
			continue
		var p := to_mini(main.map_view.cell_center(o["pos"]))
		var kind: String = GameData.object_def(o["type"]).get("kind", "")
		if kind == "lair":
			if not o.get("cleared", false):
				draw_circle(p, r * 0.55, Color(0, 0, 0, 0.7))
				draw_circle(p, r * 0.38, Color(0.95, 0.25, 0.12))
		elif kind == "site":
			var col := _owner_color(int(o.get("owner", -1)))
			draw_rect(Rect2(p - Vector2(r, r) * 0.6, Vector2(r, r) * 1.2), Color(0, 0, 0, 0.75))
			draw_rect(Rect2(p - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9), col)
		else:
			draw_circle(p, r * 0.32, Color(0.85, 0.75, 0.5, 0.8))
	for t in gs.data["towns"]:
		if not explored.has(t["pos"]):
			continue
		var p := to_mini(main.map_view.cell_center(t["pos"]))
		var s := r * 1.15
		draw_rect(Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(p - Vector2(s, s) * 0.8, Vector2(s, s) * 1.6), UIKit.GOLD)
		draw_rect(Rect2(p - Vector2(s, s) * 0.55, Vector2(s, s) * 1.1), _owner_color(int(t["owner"])))
	# Heroes: the side's own always, others only in sight. The chosen one pulses.
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	for h in gs.data["heroes"]:
		if not h["alive"]:
			continue
		if int(h["owner"]) != pi and not seen.has(h["pos"]):
			continue
		var p := to_mini(main.map_view.hero_shown(h))
		var col := _owner_color(int(h["owner"])).lightened(0.25)
		if int(h["id"]) == main.map_view.selected_hero_id:
			draw_arc(p, r * 1.5 + pulse * 1.5, 0, TAU, 20, Color(UIKit.GOLD_HI, 0.5 + 0.5 * pulse), 1.5, true)
		draw_circle(p, r * 0.95, Color(0, 0, 0, 0.85))
		draw_circle(p, r * 0.72, col)
		draw_circle(p - Vector2(r, r) * 0.2, r * 0.25, Color(1, 1, 1, 0.55))
	# What the screen shows now.
	var view: Rect2 = main.field_world_rect()
	var a := to_mini(view.position)
	var b := to_mini(view.end)
	var box := Rect2(a, b - a).intersection(Rect2(Vector2.ZERO, size).grow(-1.0))
	draw_rect(box.grow(1.0), Color(0, 0, 0, 0.6), false, 3.0)
	draw_rect(box, UIKit.GOLD_HI, false, 1.5)


func _owner_color(owner: int) -> Color:
	var gs := _gs()
	if owner < 0 or gs == null or owner >= gs.data["players"].size():
		return Color(0.62, 0.58, 0.5)
	return GameData.faction_color(String(gs.player(owner)["faction"]))


## The land: one small hex per explored cell in its terrain's colour, the rest shroud.
class Ground:
	extends Control
	var mini: Minimap

	func _draw() -> void:
		if mini == null:
			return
		var gs: GameState = mini._gs()
		if gs == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.035))
		var pi: int = mini.main._shown_player()
		var explored: Dictionary = gs.player(pi)["explored"]
		var seen: Dictionary = mini.main.map_view.visible_now()
		var terrain_defs: Dictionary = GameData.world["terrain"]
		var fit := mini._fit()
		var k: float = fit[0]
		var off: Vector2 = fit[1]
		var fog := MapView.FOG.darkened(0.25)
		for y in gs.height():
			for x in gs.width():
				var c := Vector2i(x, y)
				var centre := Hex.to_pixel(c, MapView.HEX_SIZE) * k + off
				var pts := Hex.corners(centre, MapView.HEX_SIZE * k + 0.45)
				if not explored.has(c):
					draw_colored_polygon(pts, fog)
					continue
				var t: String = gs.terrain_at(c)
				var col := Color(String(terrain_defs[t]["color"])).lightened(0.18)
				if not seen.has(c):
					col = col.darkened(0.42)
				draw_colored_polygon(pts, col)
