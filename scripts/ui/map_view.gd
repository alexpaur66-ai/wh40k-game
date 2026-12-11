class_name MapView
extends Node2D
## Draws the hex map and turns clicks into hex events.
##
## Layers. MapGround (decision 0025) bakes the ground once per map from the terrain
## paintings (all three variants, ragged soft seams, a colour grade per region) and draws it
## behind this node; its fog shader lies over the land, the places and their guards: drifting
## smoke over the unexplored, a cold veil over land out of sight. This node paints what
## changes rarely: standing crags, hills and ruins (cut-outs from tools/map/make_map_art.py),
## sludge pools, and the painted sites, lairs and strongholds. Headless, or until the bake is
## done, it also paints the old ground: shroud, terrain hex by hex with soft fades, a cloud
## edge. It repaints only when what the viewer knows changes. No hex outlines: hexes show
## only under the mouse, along the path and round the reach. The child MapOverlay repaints
## every frame: drifting cloud shadows, reach outline, lair markers with threat badges, hero tokens (they slide between hexes),
## the selection ring, the planned path and the hover outline. MapLights adds the
## flicker of the fires painted on sites and strongholds, and an FxLayer the embers
## that rise from them, the dust of marching heroes and the pixelfx effects of visits,
## level-ups and map powers (decision 0018). MapSky flies crows over everything.
## A marching hero bobs in step under a waving pennant of its faction; a hero class with
## a battle model (BM-hero_<class>, Art.figure) stands on the map as that figure.
##
## main.gd calls invalidate() after any change to the game state.

signal hex_clicked(cell: Vector2i)
signal hex_right_clicked(cell: Vector2i)
signal hex_hovered(cell: Vector2i)

const HEX_SIZE := 34.0
const TILE_WORLD := 230.0     # world pixels covered by one terrain painting
const BLEND := 0.24           # how far (in hex sizes) a terrain fades into its neighbour
const SHROUD_WORLD := 460.0   # world pixels covered by one shroud texture
const SHROUD_MARGIN := 2800.0 # the shroud continues this far past the map
const FOG := Color(0.143, 0.121, 0.094)   # mean colour of the shroud tile
const OBJECT_SIZE := 84.0
const TOWN_SIZE := 128.0
const HERO_SIZE := 46.0
const MARCH_SPEED := 430.0    # world pixels a second a marching token walks (about 7 hexes)
## The player's march speed (Prefs, the settings panel): a share of MARCH_SPEED.
static var march_scale := 1.0
const MARCH_EASE := 20.0      # how softly the token follows its path (rounds the corners)
const STRIDE := 9.0           # stride phase per second of a marching hero (bob and rock)
## Edge i of a hex faces Hex.neighbors()[i] and runs between these two corners.
const EDGE_CORNERS := [[0, 1], [5, 0], [4, 5], [3, 4], [2, 3], [1, 2]]

var gs: GameState
var viewer := 0:
	set(v):
		if v != viewer:
			viewer = v
			_shown.clear()
			_terrain_sig = -1
var selected_hero_id := -1
var path_preview: Array = []:
	set(v):
		path_preview = v
		_path_fight_known = false
		if _overlay:
			_overlay.queue_redraw()
var path_costs: Array = []
var reach: Dictionary = {}:
	set(v):
		reach = v
		_reach_dirty = true
		if _overlay:
			_overlay.queue_redraw()
var hover := Vector2i(-1, -1)
var _font: Font
var _right_down := false
var _dragged := false
var _visible_cache = null
var _terrain_sig := -1
var _threats := {}
var _reach_shown := {}        # the part of `reach` on explored land
var _reach_edges := PackedVector2Array()
var _reach_dirty := false
var _path_fight_known := false
var _path_fight := false
var _shown := {}              # hero id -> Vector2, where its token is drawn right now
var _overlay: MapOverlay
var _lights: MapLights
var _fx: FxLayer
var _fires: Array = []        # [world position, radius] of every fire painted on a site in sight
var _ember_t := 0.0
var _dust_at := {}            # hero id -> where its last dust was kicked up
var _march := {}              # hero id -> {"t": stride phase, "on": 0..1 how much it marches, "face": 1 right, -1 left}
var _trail := {}              # hero id -> the hexes' points it still has to walk, in order
var _carrot := {}             # hero id -> the point walking that trail exactly; the token eases after it
var _ambience: MapAmbience
var _life: MapLife
var _ground: MapGround        # the baked ground and the fog (decision 0025); inactive headless
var _place_cells := {}        # every hex where a place stands or stood (kept clear of decorations)
var _fog_viewer := -1         # whose knowledge the fog shows
var _fog_gs: GameState        # and of which game
var _hide_until := {}         # hero id -> _time until its token is hidden (between a teleport's leaving and arriving)
var _sky: MapSky
var _crows: Array = []        # flocks crossing the map: {"p", "v", "t", "offs"}
var _crow_t := 3.0
var _puff: Texture2D
var _time := 0.0
var _view := Rect2()          # the part of the world the camera shows, this frame


func _ready() -> void:
	_font = UIKit.display_font()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_puff = _make_puff()
	_overlay = MapOverlay.new()
	_overlay.map = self
	_overlay.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	add_child(_overlay)
	_lights = MapLights.new()
	_lights.map = self
	_lights.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	add_child(_lights)
	_fx = FxLayer.new()
	_fx.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	add_child(_fx)
	_sky = MapSky.new()
	_sky.map = self
	_sky.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sky)
	_ambience = MapAmbience.new()
	_ambience.map = self
	# The life of the places (decision 0024): guards at their lairs, lit windows, moving sludge.
	_life = MapLife.new()
	_life.setup(self)
	# The baked ground behind everything; the fog over the land, the places and their guards,
	# under the heroes, markers and effects (decision 0025).
	_ground = MapGround.new()
	_ground.setup(self)
	_ground.place_fog(_life.guards.get_index() + 1)


func _process(delta: float) -> void:
	_time += delta
	if gs == null or not visible:
		return
	# Godot culls a Control by its own rectangle: the effect layer must span the map, or
	# dust, embers and effects vanish whenever the map's top-left corner leaves the screen.
	var span := map_pixel_size()
	if _fx.size != span:
		_fx.size = span
	# A marching token walks the hexes it is given at a steady pace, one after another, easing
	# round the corners; it hurries a little when it falls behind (the computer's quick turns).
	for h in gs.data["heroes"]:
		if not h["alive"]:
			continue
		var id: int = h["id"]
		var target := hero_anchor(h)
		var drawn: bool = h["owner"] == viewer or visible_now().has(h["pos"])
		if not _shown.has(id) or not drawn:
			_snap(id, target)
			continue
		var m: Dictionary = _march.get(id, {"t": 0.0, "on": 0.0, "face": 1.0})
		var trail: Array = _trail.get(id, [])
		var carrot: Vector2 = _carrot.get(id, _shown[id])
		var last: Vector2 = trail[-1] if not trail.is_empty() else carrot
		if last.distance_to(target) > HEX_SIZE * 7.0:
			_snap(id, target)   # far jumps (load, revive) land at once
			continue
		if last.distance_to(target) > 0.5:
			trail.append(target)
		var moving := not trail.is_empty()
		if moving:
			var left := carrot.distance_to(trail[0])
			for i in range(1, trail.size()):
				left += (trail[i - 1] as Vector2).distance_to(trail[i])
			var step := MARCH_SPEED * march_scale * (1.0 + maxf(0.0, left / (HEX_SIZE * Hex.SQRT3) - 1.2) * 0.7) * delta
			if absf((trail[0] as Vector2).x - carrot.x) > 1.0:
				m["face"] = signf((trail[0] as Vector2).x - carrot.x)
			while step > 0.0 and not trail.is_empty():
				var nxt: Vector2 = trail[0]
				var d := carrot.distance_to(nxt)
				if d <= step:
					carrot = nxt
					step -= d
					trail.pop_front()
				else:
					carrot = carrot.move_toward(nxt, step)
					step = 0.0
		_trail[id] = trail
		_carrot[id] = carrot
		var cur: Vector2 = _shown[id]
		var shown := cur.lerp(carrot, 1.0 - exp(-delta * MARCH_EASE))
		if not moving and shown.distance_to(carrot) < 0.4:
			shown = carrot
		_shown[id] = shown
		var walking := moving or shown.distance_to(carrot) > 1.5
		if walking:
			# A marching hero kicks up dust every few strides.
			var dusted: Vector2 = _dust_at.get(id, cur)
			if dusted.distance_to(shown) > HEX_SIZE * 0.55:
				_dust_at[id] = shown
				_fx.dust(shown + Vector2(0, HERO_SIZE * 0.45), 0.45)
		# The stride keeps going through the short halt between two hexes, then settles.
		m["on"] = move_toward(float(m["on"]), 1.0 if walking else 0.0, delta * (6.0 if walking else 2.2))
		m["t"] = float(m["t"]) + delta * STRIDE * float(m["on"])
		_march[id] = m
	# Ash on the wind, smoke from the fires, motes over shrines, the sludge seething, lightning far off.
	var inv := get_global_transform_with_canvas().affine_inverse()
	_view = Rect2(inv * Vector2.ZERO, Vector2.ZERO).expand(inv * get_viewport_rect().size)
	_ambience.update(delta, _view, _fx)
	_life.update(delta, _view)
	_ground.tick(delta)
	# Embers rise from the fires on sites and strongholds in sight.
	_ember_t -= delta
	if _ember_t <= 0.0:
		_ember_t = randf_range(0.08, 0.22)
		if not _fires.is_empty():
			var f: Array = _fires[randi() % _fires.size()]
			_fx.drift(f[0] + Vector2(randf_range(-2, 2), -2.0))
	_fly_crows(delta)
	_overlay.queue_redraw()   # sliding heroes, pulsing ring, lair markers, cloud shadows
	_lights.queue_redraw()
	_sky.queue_redraw()


## Now and then a few crows cross the map, high over the land.
func _fly_crows(delta: float) -> void:
	_crow_t -= delta
	if _crow_t <= 0.0 and FxSheet.has(FxRecipes.MAP["crow"]):
		_crow_t = randf_range(9.0, 20.0)
		var size := map_pixel_size()
		var dir := 1.0 if randf() < 0.5 else -1.0
		var offs: Array = []
		for i in randi_range(1, 4):
			offs.append(Vector2(randf_range(-55, 55), randf_range(-30, 30)) * (1.0 if i > 0 else 0.0))
		_crows.append({"p": Vector2(-80.0 if dir > 0 else size.x + 80.0, randf_range(0.1, 0.9) * size.y),
			"v": Vector2(dir * randf_range(48.0, 72.0), randf_range(-10.0, 10.0)), "t": randf() * 3.0, "offs": offs})
	for c in _crows:
		c["p"] += c["v"] * delta
		c["t"] += delta
	var w := map_pixel_size().x
	_crows = _crows.filter(func(c): return c["p"].x > -200.0 and c["p"].x < w + 200.0)


## Puts a hero's token at `p` at once, its march forgotten.
func _snap(id: int, p: Vector2) -> void:
	_shown[id] = p
	_carrot[id] = p
	_trail[id] = []
	_dust_at[id] = p


## How far (world pixels) a hero's token still has to walk to reach its hex.
func march_lag(h: Dictionary) -> float:
	var id: int = h["id"]
	if not _shown.has(id):
		return 0.0
	var trail: Array = _trail.get(id, [])
	var left := (_shown[id] as Vector2).distance_to(_carrot.get(id, _shown[id]))
	var prev: Vector2 = _carrot.get(id, _shown[id])
	for p in trail:
		left += prev.distance_to(p)
		prev = p
	return left


## How a hero's token moves this frame: {"t": stride phase, "on": 0..1 marching, "face": 1 or -1}.
func march_of(id: int) -> Dictionary:
	return _march.get(id, {"t": 0.0, "on": 0.0, "face": 1.0})


## True while a teleporting hero is gone between its leaving and its arrival.
func hero_hidden(id: int) -> bool:
	return float(_hide_until.get(id, -1.0)) > _time


## Plays the effect of what a hero found where it stopped (events of GameState.move_hero):
## gold sparks for a cache, a beam for a relic, a pillar of light for a shrine, a sunburst for
## a captured site. Returns how long to let it show before a message covers the map (0: nothing played).
func visit_fx(h: Dictionary, obj: Variant, events: Array) -> float:
	var kind := ""
	if obj is Dictionary and obj.has("type"):
		kind = String(GameData.object_def(obj["type"]).get("kind", ""))
	for e in events:
		if e is Dictionary and e.has("artifact"):
			kind = "relic"
	var name := String(FxRecipes.MAP.get(kind, ""))
	if name == "" or not FxSheet.has(name) or not (h["owner"] == viewer or visible_now().has(h["pos"])):
		return 0.0
	var hold := {"relic": 2.4, "site": 1.8}.get(kind, 1.0) as float
	_fx_on_hero(h, name, {"hold": hold, "fade": 0.6})
	return 0.7


## A hero's level-up on the map, played as its level-up window closes; returns how long it shows.
func level_fx(h: Dictionary) -> float:
	var name := String(FxRecipes.MAP["level"])
	if not FxSheet.has(name) or not h["alive"] or not (h["owner"] == viewer or visible_now().has(h["pos"])):
		return 0.0
	_fx_on_hero(h, name, {"speed": 1.4})
	return 1.5


## A map power cast by a hero. `from` is where its token stood before (a teleport moves it):
## it fades out there in a warp flash and appears at its new hex; a march power wraps it in
## its family's glow for a while. Returns how long the effect wants before the next thing.
func power_fx(h: Dictionary, power_id: String, from: Vector2) -> float:
	var fx := FxRecipes.map_power(power_id)
	var id: int = h["id"]
	if fx.has("out"):
		var to := hero_anchor(h)
		_snap(id, to)
		_hide_until[id] = _time + 0.55
		var feet := Vector2(0, HERO_SIZE * 0.45)
		_fx.sheet(String(fx["out"]), from + feet, {"size": 0.75})
		_fx.sheet(String(fx["in"]), to + feet, {"size": 0.75, "delay": 0.45})
		return 1.3
	_fx_on_hero(h, String(fx["march"]), {"hold": 2.2, "fade": 0.8})
	return 0.0


func _fx_on_hero(h: Dictionary, name: String, o: Dictionary) -> void:
	var feet := FxRecipes.grounded(name)
	var off := Vector2(0, HERO_SIZE * 0.45) if feet else Vector2(0, -HERO_SIZE * 0.1)
	o["follow"] = func(): return hero_shown(h) + off
	_fx.sheet(name, hero_shown(h) + off, o)


func cell_center(c: Vector2i) -> Vector2:
	return Hex.to_pixel(c, HEX_SIZE)


func map_pixel_size() -> Vector2:
	return Vector2(HEX_SIZE * Hex.SQRT3 * (gs.width() + 0.5), HEX_SIZE * 1.5 * gs.height() + HEX_SIZE * 0.5)


## Where a hero's token rests. On a stronghold it stands to one side so the
## stronghold stays in view.
func hero_anchor(h: Dictionary) -> Vector2:
	var c := cell_center(h["pos"]) + Vector2(0, -6)
	if gs.town_at(h["pos"]) != null:
		c += Vector2(36, 4)
	return c


## Where a hero's token is drawn this frame.
func hero_shown(h: Dictionary) -> Vector2:
	var id: int = h["id"]
	if _shown.has(id):
		return _shown[id]
	return hero_anchor(h)


## Call after the game state changes. Repaints the terrain layer only when what the
## viewer knows has changed, so planning a path or opening a window costs nothing.
func invalidate() -> void:
	_threats.clear()
	_path_fight_known = false
	_reach_dirty = true
	if gs == null:
		return
	_visible_cache = gs.visible_cells(viewer)
	var sig := _state_signature()
	if sig != _terrain_sig:
		_terrain_sig = sig
		_find_fires()
		_ground.ensure()
		# Another seat or another game shows its own fog at once; a march rolls it back.
		_ground.update_fog(gs.player(viewer)["explored"], _visible_cache, viewer != _fog_viewer or gs != _fog_gs)
		_fog_viewer = viewer
		_fog_gs = gs
		queue_redraw()
	if _overlay:
		_overlay.queue_redraw()


## The fires painted on the sites and strongholds in sight, in world space, for the
## flicker and the embers. A purged lair's fires are out.
func _find_fires() -> void:
	_fires.clear()
	var seen := visible_now()
	for o in gs.data["objects"]:
		if not seen.has(o["pos"]) or gs.object_at(o["pos"]) == null:
			continue
		var def := GameData.object_def(o["type"])
		if String(def["kind"]) in ["lair", "cache"] and o["cleared"]:
			continue
		var tex := Art.tex("objects", o["type"])
		if tex != null:
			_add_fires("objects/" + String(o["type"]), tex, cell_center(o["pos"]), OBJECT_SIZE, 0.25)
	for town in gs.data["towns"]:
		if not seen.has(town["pos"]):
			continue
		var key := String(town["faction"]) + "_token"
		var tex := Art.tex("strongholds", key)
		if tex != null:
			_add_fires("strongholds/" + key, tex, cell_center(town["pos"]), TOWN_SIZE, 0.32)
	# Vents glow at the feet of some crags, the planet's fire showing through.
	for c: Vector2i in seen:
		if gs.in_bounds(c) and gs.terrain_at(c) == "#" and _rnd(c, 601) < 0.35 and Art.tex("map", "crag_01") != null:
			_fires.append([cell_center(c) + Vector2(lerpf(-9.0, 9.0, _rnd(c, 602)), lerpf(9.0, 15.0, _rnd(c, 603))), lerpf(2.2, 3.4, _rnd(c, 604))])
	# Bonfires and burning craters among the decorations burn too.
	_note_places()
	for c: Vector2i in seen:
		if not gs.in_bounds(c):
			continue
		var spot := _decor_spot(c)
		if spot.is_empty() or not DECOR_BURNING.has(String(spot[3])):
			continue
		var s: Vector2 = spot[1]
		var top_left: Vector2 = spot[0] - Vector2(s.x / 2.0, s.y)
		for a in Art.anchors("objects/" + String(spot[3])):
			_fires.append([top_left + Vector2(float(a[0]), float(a[1])) * s, maxf(2.5, float(a[2]) * s.x * 1.6)])
	if _ambience != null:
		_ambience.refresh()


## Same placement as _tex_at.
func _add_fires(key: String, tex: Texture2D, center: Vector2, size: float, lift: float) -> void:
	var s := Vector2(size, size * tex.get_height() / maxf(1.0, tex.get_width()))
	var top_left := center - Vector2(s.x / 2, s.y * (0.5 + lift))
	for a in Art.anchors(key):
		_fires.append([top_left + Vector2(float(a[0]), float(a[1])) * s, maxf(2.5, float(a[2]) * s.x * 1.6)])


func visible_now() -> Dictionary:
	if _visible_cache == null:
		_visible_cache = gs.visible_cells(viewer)
	return _visible_cache


func queue_redraw_all() -> void:
	_terrain_sig = -1
	invalidate()


func _state_signature() -> int:
	var explored: Dictionary = gs.player(viewer)["explored"]
	var seen: Dictionary = _visible_cache
	var parts: Array = [viewer, explored.size(), seen.hash()]
	for o in gs.data["objects"]:
		var visited: Array = o.get("visited", [])
		parts.append([o.get("owner", -1), o.get("cleared", false), visited.size(), gs.object_at(o["pos"]) != null])
	for t in gs.data["towns"]:
		parts.append(t["owner"])
	return hash(parts)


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


# --- Helpers -----------------------------------------------------------------

## A soft round blot, white in the middle and clear at the rim, for the cloud edge.
func _make_puff() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)


func _uvs(pts: PackedVector2Array, world: float) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(p / world)
	return uvs


## Which of its land's three paintings a hex wears: steady per hex.
func _variant(c: Vector2i) -> int:
	return 1 + mini(2, int(_rnd(c, 11) * 3.0))


## A steady pseudo-random number in 0..1 for a hex, so features never jump about.
func _rnd(c: Vector2i, salt: int) -> float:
	var h := (c.x * 73856093) ^ (c.y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h ^ (h >> 16)) % 10007) / 10007.0


func _col(c: Color, tint: Color) -> Color:
	return Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a)


func _ellipse(p: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var t := TAU * k / 14.0
		pts.append(p + Vector2(cos(t) * rx, sin(t) * ry))
	draw_colored_polygon(pts, col)


## The reach as the viewer may see it: only explored hexes, so the outline never
## gives away what lies under the shroud.
func reach_shown() -> Dictionary:
	if _reach_dirty:
		_reach_dirty = false
		_reach_shown = {}
		if gs != null:
			var explored: Dictionary = gs.player(viewer)["explored"]
			for c: Vector2i in reach:
				if explored.has(c):
					_reach_shown[c] = true
		_reach_edges = _boundary(_reach_shown)
	return _reach_shown


## The outline segments of a set of hexes (pairs of points for draw_multiline).
func _boundary(cells: Dictionary) -> PackedVector2Array:
	var segs := PackedVector2Array()
	for c: Vector2i in cells:
		var pts := Hex.corners(cell_center(c), HEX_SIZE - 1.5)
		var nb := Hex.neighbors(c)
		for i in 6:
			if not cells.has(nb[i]):
				var e: Array = EDGE_CORNERS[i]
				segs.append(pts[int(e[0])])
				segs.append(pts[int(e[1])])
	return segs


# --- Terrain layer -----------------------------------------------------------

func _draw() -> void:
	if gs == null:
		return
	var explored: Dictionary = gs.player(viewer)["explored"]
	var seen := visible_now()
	_note_places()
	# Baked ground and the fog shader carry the land, the shroud and the dimming of land out
	# of sight (decision 0025). Until the bake is done, and headless, the ground is drawn here.
	var baked := _ground != null and _ground.active()
	if not baked:
		_draw_ground_polys(explored, seen)

	# Features and decorations, top rows first so nearer ones overlap farther ones. No hex
	# outlines: the land reads as land, and hexes show only under the mouse, along the path and
	# round the reach.
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if explored.has(c):
				var tint := Color.WHITE if baked else _cell_tint(c, seen.has(c))
				_draw_feature(gs.terrain_at(c), c, cell_center(c), tint)
				_draw_decor(c, cell_center(c), tint)

	if not baked:
		_draw_cloud_edge(explored)

	for o in gs.data["objects"]:
		if explored.has(o["pos"]) and gs.object_at(o["pos"]) != null:
			_draw_object(o, seen.has(o["pos"]) or baked)
	for town in gs.data["towns"]:
		if explored.has(town["pos"]):
			_draw_town(town)


func _note_places() -> void:
	_place_cells.clear()
	for o in gs.data["objects"]:
		_place_cells[o["pos"]] = true
	for t in gs.data["towns"]:
		_place_cells[t["pos"]] = true


## The ground drawn hex by hex (headless, and for the frame or two before the bake is done).
func _draw_ground_polys(explored: Dictionary, seen: Dictionary) -> void:
	var terrain_defs: Dictionary = GameData.world["terrain"]
	# The shroud lies under everything and runs far past the map.
	var size := map_pixel_size()
	var m := SHROUD_MARGIN
	var shroud := PackedVector2Array([Vector2(-m, -m), Vector2(size.x + m, -m), size + Vector2(m, m), Vector2(-m, size.y + m)])
	var fog_tex := Art.tex("terrain", "shroud")
	if fog_tex != null:
		draw_colored_polygon(shroud, Color.WHITE, _uvs(shroud, SHROUD_WORLD), fog_tex)
	else:
		draw_colored_polygon(shroud, FOG)

	# Ground: one painting per terrain, laid in world space so its hexes join seamlessly.
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not explored.has(c):
				continue
			var pts := Hex.corners(cell_center(c), HEX_SIZE + 0.6)
			var t: String = gs.terrain_at(c)
			var tex := Art.terrain(t, _variant(c))
			var tint := _cell_tint(c, seen.has(c))
			if tex != null:
				draw_colored_polygon(pts, tint, _uvs(pts, TILE_WORLD), tex)
			else:
				draw_colored_polygon(pts, _col(Color(terrain_defs[t]["color"]), tint))
	# Where two terrains meet, each fades a little way into the other.
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if explored.has(c):
				_blend_edges(c, explored, seen)
	_draw_shade(explored)


## Land in sight is shown as it is; land seen earlier is dimmed and cooled. Painted
## ground gets no hex-to-hex variation (it would show the hexes); the code colours do.
func _cell_tint(c: Vector2i, in_sight: bool) -> Color:
	var v := 1.0 if Art.terrain(gs.terrain_at(c), 1) != null else 0.93 + 0.14 * _rnd(c, 7)
	if in_sight:
		return Color(v, v, v)
	return Color(0.64 * v, 0.62 * v, 0.7 * v)


## Strips of this hex's painting laid over each neighbour of another terrain, fading
## from full at the shared edge to nothing, so terrains meet in a soft line.
func _blend_edges(c: Vector2i, explored: Dictionary, seen: Dictionary) -> void:
	var t: String = gs.terrain_at(c)
	var tex := Art.terrain(t, _variant(c))
	if tex == null:
		return
	var nb := Hex.neighbors(c)
	var center := cell_center(c)
	var pts: PackedVector2Array
	var have := false
	var tint := _cell_tint(c, seen.has(c))
	for i in 6:
		var n: Vector2i = nb[i]
		if not explored.has(n) or not gs.in_bounds(n) or gs.terrain_at(n) == t:
			continue
		if not have:
			pts = Hex.corners(center, HEX_SIZE)
			have = true
		var e: Array = EDGE_CORNERS[i]
		var a := pts[int(e[0])]
		var b := pts[int(e[1])]
		var w := HEX_SIZE * BLEND * lerpf(0.8, 1.2, _rnd(c, 300 + i))
		var strip := PackedVector2Array([a, b, b + (b - center).normalized() * w, a + (a - center).normalized() * w])
		var solid := Color(tint, 0.75)
		var clear := Color(tint, 0.0)
		draw_polygon(strip, PackedColorArray([solid, solid, clear, clear]), _uvs(strip, TILE_WORLD), tex)


## Big soft shadows and a few lighter patches laid over the ground, so a wide stretch
## of one painting does not show its repeats.
func _draw_shade(explored: Dictionary) -> void:
	var size := map_pixel_size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gs.width(), gs.height(), "shade"])
	var n := int(size.x * size.y / 52000.0)
	for i in n:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		if not explored.has(Hex.from_pixel(p, HEX_SIZE)):
			continue
		var r := HEX_SIZE * rng.randf_range(1.8, 3.6)
		var dark := rng.randf() < 0.75
		var col := Color(0.0, 0.0, 0.0, rng.randf_range(0.12, 0.26)) if dark else Color(1.0, 0.85, 0.6, rng.randf_range(0.05, 0.09))
		draw_texture_rect(_puff, Rect2(p - Vector2(r, r * 0.75), Vector2(r, r * 0.75) * 2.0), false, col)


## Billows of cloud over every border between explored and unexplored land, so the
## known world ends in a soft edge instead of a saw of hexes.
func _draw_cloud_edge(explored: Dictionary) -> void:
	for c: Vector2i in explored:
		var nb := Hex.neighbors(c)
		var pts: PackedVector2Array
		var have := false
		for i in 6:
			var n: Vector2i = nb[i]
			if explored.has(n):
				continue
			if not have:
				pts = Hex.corners(cell_center(c), HEX_SIZE)
				have = true
			var e: Array = EDGE_CORNERS[i]
			var a := pts[int(e[0])]
			var b := pts[int(e[1])]
			var mid := (a + b) / 2.0
			var out := (mid - cell_center(c)).normalized()
			var r := HEX_SIZE * lerpf(0.78, 0.98, _rnd(c, 200 + i))
			_puff_at(mid + out * 4.0, r, 0.95)
			_puff_at(a + out * 3.0, r * 0.8, 0.8)


func _puff_at(p: Vector2, r: float, alpha: float) -> void:
	draw_texture_rect(_puff, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(FOG, alpha))


func _draw_feature(t: String, c: Vector2i, o: Vector2, tint: Color) -> void:
	if _standing(t, c, o, tint):
		return
	match t:
		"h":
			_feature_hills(c, o, tint)
		"#":
			_feature_crags(c, o, tint)
		"r":
			_feature_ruins(c, o, tint)
		"~":
			_feature_sludge(c, o, tint)
		".":
			_feature_plains(c, o, tint)


const STANDING := {"#": ["crag", 6, 2.3], "h": ["hill", 5, 2.2], "r": ["ruin", 6, 1.9]}   # kind, pictures, width in hex sizes


## Crags, hills and ruins stand on their hexes as cut-outs (tools/map/make_map_art.py; a
## painting in assets/art/map wins), the back one first, each on its contact shadow and
## tinted by the colour of its land. A hex with a place on it stays clear. False when the
## terrain has no cut-outs (then the old shapes are drawn).
func _standing(t: String, c: Vector2i, o: Vector2, tint: Color) -> bool:
	if not STANDING.has(t):
		return false
	var spec: Array = STANDING[t]
	var kind: String = spec[0]
	var count: int = spec[1]
	if Art.tex("map", kind + "_01") == null:
		return false
	if gs.object_at(c) != null or gs.town_at(c) != null:
		return true
	var col := _land_col(c, tint)
	var n := 1
	if (kind == "crag" and _rnd(c, 401) < 0.55) or (kind == "ruin" and _rnd(c, 402) < 0.3):
		n = 2
	for i in n:
		var tex := Art.tex("map", "%s_%02d" % [kind, 1 + mini(count - 1, int(_rnd(c, 410 + i) * count))])
		if tex == null:
			continue
		var w: float = HEX_SIZE * float(spec[2]) * (0.8 if n > 1 else 1.0) * lerpf(0.88, 1.12, _rnd(c, 420 + i))
		var s := Vector2(w, w * tex.get_height() / maxf(1.0, tex.get_width()))
		var dx := 0.0 if n == 1 else (-11.0 if i == 0 else 10.0)
		var feet := o + Vector2(dx + lerpf(-5.0, 5.0, _rnd(c, 430 + i)), (7.0 if i == 0 else 15.0) + lerpf(-3.0, 3.0, _rnd(c, 440 + i)))
		if n == 1:
			feet.y += 4.0
		draw_texture_rect(_puff, Rect2(feet + Vector2(-s.x * 0.56, -s.y * 0.14), Vector2(s.x * 1.12, s.y * 0.3)), false, Color(0, 0, 0, 0.4))
		draw_texture_rect(tex, Rect2(feet - Vector2(s.x / 2.0, s.y * 0.93), s), false, col)
	return true


## A tint for something standing on a hex: half way to the colour of its land.
func _land_col(c: Vector2i, tint: Color) -> Color:
	if _ground == null or not _ground.active():
		return tint
	var land := _ground.land_tint(c)
	return Color(tint.r * sqrt(land.r), tint.g * sqrt(land.g), tint.b * sqrt(land.b))


const DECOR_ANY := ["tank_wreck", "skull_pile", "dead_tree", "burning_crater", "gun_emplacement", "bonfire"]
const DECOR_ROAD := ["roadside_shrine", "fallen_statue", "skull_pile"]
const DECOR_SLUDGE := ["broken_pipes", "dead_tree"]
## Only these decorations burn: the anchors found on the others are red cloth and rust.
const DECOR_BURNING := ["decor_bonfire", "decor_burning_crater"]


## The painted decoration on a hex ("decor_<name>" in the objects art), or "" (steady per hex):
## about one bare ash plain in ten carries one; beside a road a shrine or a fallen statue, beside
## sludge broken pipes or a dead tree. Hexes where a place stands, or once stood, stay bare.
func decor_at(c: Vector2i) -> String:
	if gs.terrain_at(c) != "." or _rnd(c, 501) > 0.1 or _place_cells.has(c):
		return ""
	var pool: Array = DECOR_ANY
	for nb: Vector2i in Hex.neighbors(c):
		if gs.in_bounds(nb):
			var t := gs.terrain_at(nb)
			if t == "=":
				pool = DECOR_ROAD
				break
			if t == "~":
				pool = DECOR_SLUDGE
	var id: String = "decor_" + String(pool[mini(pool.size() - 1, int(_rnd(c, 502) * pool.size()))])
	return id if Art.tex("objects", id) != null else ""


## Where a decoration stands on its hex: [feet, size], or [] when the hex has none.
func _decor_spot(c: Vector2i) -> Array:
	var id := decor_at(c)
	if id == "":
		return []
	var tex := Art.tex("objects", id)
	var w := HEX_SIZE * 1.3 * lerpf(0.88, 1.1, _rnd(c, 503))
	var s := Vector2(w, w * tex.get_height() / maxf(1.0, tex.get_width()))
	var feet := cell_center(c) + Vector2(lerpf(-9.0, 9.0, _rnd(c, 504)), lerpf(-2.0, 8.0, _rnd(c, 505)))
	return [feet, s, tex, id]


func _draw_decor(c: Vector2i, _o: Vector2, tint: Color) -> void:
	var spot := _decor_spot(c)
	if spot.is_empty():
		return
	var feet: Vector2 = spot[0]
	var s: Vector2 = spot[1]
	draw_texture_rect(_puff, Rect2(feet + Vector2(-s.x * 0.52, -s.y * 0.12), Vector2(s.x * 1.04, s.y * 0.28)), false, Color(0, 0, 0, 0.38))
	draw_texture_rect(spot[2], Rect2(feet - Vector2(s.x / 2.0, s.y), s), false, _land_col(c, tint))


## A shape filled with a terrain's painting at a finer scale than the ground, so relief
## reads as made of the same stuff. Falls back to a flat colour.
func _tex_poly(pts: PackedVector2Array, code: String, col: Color) -> void:
	var tex := Art.terrain(code, 1)
	if tex == null:
		draw_colored_polygon(pts, col)
	else:
		draw_colored_polygon(pts, col, _uvs(pts, TILE_WORLD * 0.45), tex)


## Two or three rounded ridges, lit from the left.
func _feature_hills(c: Vector2i, o: Vector2, tint: Color) -> void:
	var n := 2 + int(_rnd(c, 1) * 1.99)
	var painted := Art.terrain("h", 1) != null
	for i in n:
		var fy := float(i) / maxf(1.0, n - 1.0)
		var p := o + Vector2(lerpf(-13.0, 13.0, _rnd(c, 10 + i)), lerpf(0.0, 15.0, fy))
		var w := lerpf(13.0, 19.0, _rnd(c, 20 + i))
		var h := w * lerpf(0.55, 0.8, _rnd(c, 30 + i))
		var body := PackedVector2Array()
		var lit := PackedVector2Array()
		for k in 9:
			var a := PI * k / 8.0
			var q := p + Vector2(-cos(a) * w, -sin(a) * h)
			body.append(q)
			if k <= 4:
				lit.append(q)
		lit.append(p + Vector2(-w * 0.25, 0))
		if painted:
			draw_texture_rect(_puff, Rect2(p + Vector2(-w * 1.1, -h * 0.35), Vector2(w * 2.4, h * 0.8)), false, Color(0, 0, 0, 0.35 * tint.r))
			_tex_poly(body, "h", _col(Color(0.5, 0.44, 0.38), tint))
			_tex_poly(lit, "h", _col(Color(1.0, 0.95, 0.88), tint))
			draw_polyline(body, _col(Color(0.06, 0.04, 0.03, 0.55), tint), 1.1, true)
		else:
			draw_colored_polygon(body, _col(Color(0.17, 0.125, 0.08, 0.94), tint))
			draw_colored_polygon(lit, _col(Color(0.56, 0.44, 0.27, 0.92), tint))
			draw_polyline(body, _col(Color(0.04, 0.03, 0.02, 0.85), tint), 1.3, true)


## Two or three jagged peaks: a lit face, a shadow face and an ember rim.
func _feature_crags(c: Vector2i, o: Vector2, tint: Color) -> void:
	var n := 2 + int(_rnd(c, 2) * 1.99)
	var painted := Art.terrain("#", 1) != null
	for i in n:
		var fy := float(i) / maxf(1.0, n - 1.0)
		var base := o + Vector2(lerpf(-13.0, 13.0, _rnd(c, 40 + i)), lerpf(4.0, 18.0, fy))
		var w := lerpf(12.0, 17.0, _rnd(c, 50 + i))
		var h := lerpf(26.0, 40.0, _rnd(c, 60 + i))
		var apex := base + Vector2(lerpf(-4.0, 4.0, _rnd(c, 70 + i)), -h)
		var l := base + Vector2(-w, 0)
		var r := base + Vector2(w, 0)
		var foot := base + Vector2(lerpf(-3.0, 4.0, _rnd(c, 80 + i)), 0)
		if painted:
			draw_texture_rect(_puff, Rect2(base + Vector2(-w * 1.3, -h * 0.25), Vector2(w * 2.8, h * 0.5)), false, Color(0, 0, 0, 0.45 * tint.r))
			_tex_poly(PackedVector2Array([l, apex, foot]), "h", _col(Color(0.78, 0.72, 0.68), tint))
			_tex_poly(PackedVector2Array([foot, apex, r]), "#", _col(Color(0.7, 0.66, 0.64), tint))
		else:
			draw_colored_polygon(PackedVector2Array([l, apex, foot]), _col(Color(0.42, 0.36, 0.31), tint))
			draw_colored_polygon(PackedVector2Array([foot, apex, r]), _col(Color(0.075, 0.065, 0.06), tint))
		draw_polyline(PackedVector2Array([l, apex, r]), _col(Color(0.02, 0.02, 0.02, 0.9), tint), 1.3, true)
		draw_line(apex, foot, _col(Color(0.02, 0.02, 0.02, 0.55), tint), 1.0, true)
		draw_line(apex.lerp(r, 0.1), apex.lerp(r, 0.72), _col(Color(0.95, 0.5, 0.18, 0.55), tint), 1.2, true)


## Broken walls of a dead hive, one or two with a window still glowing.
func _feature_ruins(c: Vector2i, o: Vector2, tint: Color) -> void:
	var n := 2 + int(_rnd(c, 3) * 1.99)
	var painted := Art.terrain("r", 1) != null
	for i in n:
		var fy := float(i) / maxf(1.0, n - 1.0)
		var b := o + Vector2(lerpf(-17.0, 17.0, _rnd(c, 90 + i)), lerpf(0.0, 15.0, fy))
		var w := lerpf(7.0, 11.0, _rnd(c, 100 + i))
		var h := lerpf(15.0, 27.0, _rnd(c, 110 + i))
		var notch := lerpf(0.35, 0.7, _rnd(c, 120 + i))
		var wall := PackedVector2Array([
			b + Vector2(-w, 0), b + Vector2(-w, -h), b + Vector2(-w * 0.35, -h),
			b + Vector2(0, -h * notch), b + Vector2(w * 0.45, -h * 0.82),
			b + Vector2(w, -h * 0.55), b + Vector2(w, 0)])
		if painted:
			draw_texture_rect(_puff, Rect2(b + Vector2(-w * 1.6, -h * 0.2), Vector2(w * 3.4, h * 0.45)), false, Color(0, 0, 0, 0.45 * tint.r))
			_tex_poly(wall, "r", _col(Color(0.62, 0.58, 0.55), tint))
		else:
			draw_colored_polygon(wall, _col(Color(0.085, 0.078, 0.072, 0.96), tint))
		draw_line(b + Vector2(-w, 0), b + Vector2(-w, -h), _col(Color(0.62, 0.53, 0.4, 0.75), tint), 1.5, true)
		draw_line(b + Vector2(-w, -h), b + Vector2(-w * 0.35, -h), _col(Color(0.62, 0.53, 0.4, 0.5), tint), 1.2, true)
		if _rnd(c, 125 + i) < 0.45:
			draw_rect(Rect2(b + Vector2(-w * 0.62, -h * 0.62), Vector2(2.4, 3.4)), _col(Color(1.0, 0.66, 0.24, 0.9), tint))


## Pools that glow a sick green (the baked ground has its own, decision 0025).
func _feature_sludge(c: Vector2i, o: Vector2, tint: Color) -> void:
	if _ground != null and _ground.active():
		return
	var a := 0.55 if Art.terrain("~", 1) != null else 1.0
	for i in 2:
		var p := o + Vector2(lerpf(-13.0, 13.0, _rnd(c, 130 + i)), lerpf(-9.0, 11.0, _rnd(c, 140 + i)))
		var rx := lerpf(8.0, 13.0, _rnd(c, 150 + i))
		_ellipse(p, rx, rx * 0.5, _col(Color(0.5, 0.85, 0.22, 0.32 * a), tint))
		_ellipse(p + Vector2(-rx * 0.2, -rx * 0.1), rx * 0.5, rx * 0.25, _col(Color(0.8, 1.0, 0.45, 0.38 * a), tint))


## Most plains are bare; some carry a few stones or a crack in the ash. The painted
## plains carry their own.
func _feature_plains(c: Vector2i, o: Vector2, tint: Color) -> void:
	if Art.terrain(".", 1) != null:
		return
	var r := _rnd(c, 5)
	if r < 0.28:
		for i in 3:
			var p := o + Vector2(lerpf(-18.0, 18.0, _rnd(c, 160 + i)), lerpf(-14.0, 14.0, _rnd(c, 170 + i)))
			var s := lerpf(1.6, 3.2, _rnd(c, 180 + i))
			_ellipse(p + Vector2(0.9, 0.9), s * 1.2, s * 0.8, _col(Color(0, 0, 0, 0.4), tint))
			_ellipse(p, s, s * 0.7, _col(Color(0.5, 0.47, 0.42, 0.95), tint))
	elif r < 0.42:
		var a := o + Vector2(lerpf(-17.0, -6.0, _rnd(c, 190)), lerpf(-10.0, 10.0, _rnd(c, 191)))
		var pts := PackedVector2Array([a])
		for i in 4:
			a += Vector2(lerpf(4.0, 9.0, _rnd(c, 192 + i)), lerpf(-5.0, 5.0, _rnd(c, 196 + i)))
			pts.append(a)
		draw_polyline(pts, _col(Color(0, 0, 0, 0.38), tint), 1.2, true)


# --- Tokens on the terrain layer ---------------------------------------------

func _tex_at(tex: Texture2D, center: Vector2, size: float, lift := 0.3, mod := Color.WHITE) -> void:
	var s := Vector2(size, size * tex.get_height() / maxf(1.0, tex.get_width()))
	draw_texture_rect(tex, Rect2(center - Vector2(s.x / 2, s.y * (0.5 + lift)), s), false, mod)


func _draw_object(o: Dictionary, in_sight: bool) -> void:
	var def := GameData.object_def(o["type"])
	var c := cell_center(o["pos"])
	var kind: String = def["kind"]
	var tex := Art.tex("objects", o["type"])
	var mod := Color.WHITE if in_sight else Color(0.72, 0.7, 0.76)
	if kind in ["lair", "cache"] and o["cleared"]:
		mod = Color(0.35, 0.32, 0.32, 0.85)
	if kind == "shrine" and _shrine_used_by_viewer(o):
		mod = Color(0.55, 0.55, 0.6)
	if tex != null:
		# a soft contact shadow seats the painting on the ground
		draw_texture_rect(_puff, Rect2(c + Vector2(-OBJECT_SIZE * 0.5, 2.0), Vector2(OBJECT_SIZE * 1.06, OBJECT_SIZE * 0.36)), false, Color(0, 0, 0, 0.42 * mod.a))
		_tex_at(tex, c, OBJECT_SIZE, 0.25, mod)
	else:
		draw_circle(c, 15, Color(0.15, 0.13, 0.1))


func _shrine_used_by_viewer(o: Dictionary) -> bool:
	for id in o["visited"]:
		var h = gs.hero_by_id(id)
		if h != null and h["owner"] == viewer:
			return true
	return false


func _draw_town(town: Dictionary) -> void:
	var c := cell_center(town["pos"])
	var owner_col := GameData.faction_color(gs.player(town["owner"])["faction"]) if town["owner"] >= 0 else Color.GRAY
	# a pool of the owner's colour on the ground
	draw_texture_rect(_puff, Rect2(c + Vector2(-HEX_SIZE * 1.5, -HEX_SIZE * 0.8), Vector2(HEX_SIZE * 3.0, HEX_SIZE * 1.9)), false, Color(owner_col.lightened(0.15), 0.55))
	var tex := Art.tex("strongholds", String(town["faction"]) + "_token")
	if tex != null:
		_tex_at(tex, c, TOWN_SIZE, 0.32)
	else:
		draw_rect(Rect2(c - Vector2(20, 16), Vector2(40, 32)), owner_col.darkened(0.3))
	# name plate
	var name: String = town["name"]
	var w := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14
	var plate := Rect2(c + Vector2(-w / 2, 36), Vector2(w, 18))
	draw_rect(plate, Color(0.06, 0.05, 0.04, 0.88))
	draw_rect(plate, owner_col.lightened(0.2), false, 1.5)
	draw_string(_font, plate.position + Vector2(7, 13.5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIKit.PARCHMENT)


## The battle rating for a lair or enemy on `cell`, as the selected hero would find it.
## Worked out once per change of the game state, not once per frame.
func threat_for(cell: Vector2i) -> Dictionary:
	var key := Vector3i(cell.x, cell.y, selected_hero_id)
	if _threats.has(key):
		return _threats[key]
	var out := {}
	var h = gs.hero_by_id(selected_hero_id)
	if h != null and h["alive"] and h["owner"] == viewer and gs.has_method("threat_at") and visible_now().has(cell):
		out = gs.call("threat_at", h, cell)
	_threats[key] = out
	return out


## True when the planned path ends in a fight. Worked out once per path.
func path_ends_in_fight() -> bool:
	if not _path_fight_known:
		_path_fight_known = true
		_path_fight = false
		var h = gs.hero_by_id(selected_hero_id)
		if h != null and not path_preview.is_empty():
			# A lair is remembered once seen. A hero or a garrison out of sight must not
			# be given away by the marker (the same rule as GameState.threat_at).
			var end: Vector2i = path_preview[-1]
			var pv: Dictionary = gs.battle_preview(h, end)
			_path_fight = not pv.is_empty() and (pv["context"] == "lair" or visible_now().has(end))
	return _path_fight


## Everything that moves or pulses. Redrawn every frame (cheap).
class MapOverlay:
	extends Node2D
	var map: MapView

	func _draw() -> void:
		if map == null or map.gs == null:
			return
		var gs := map.gs
		var seen := map.visible_now()
		var pulse := 0.5 + 0.5 * sin(map._time * 4.0)
		_cloud_shadows()
		_site_flags(seen)
		_town_banners()

		# How far the selected hero can go today: a faint wash and a gold outline.
		for c: Vector2i in map.reach_shown():
			draw_colored_polygon(Hex.corners(map.cell_center(c), MapView.HEX_SIZE), Color(1, 0.85, 0.4, 0.07))
		if map._reach_edges.size() >= 2:
			draw_multiline(map._reach_edges, Color(UIKit.GOLD, 0.5), 1.6)

		# Lair markers: crossed blades over uncleared lairs and guarded places, with a threat
		# word when known, and a gold glint beside them where the guards hold a relic (alone
		# over a purged lair whose relic still lies there).
		var explored: Dictionary = gs.player(map.viewer)["explored"]
		for o in gs.data["objects"]:
			var guarded := GameState.is_guarded(o)
			if not (guarded or GameData.object_def(o["type"])["kind"] == "lair") or not explored.has(o["pos"]):
				continue
			var p: Vector2 = map.cell_center(o["pos"]) + Vector2(0, -MapView.OBJECT_SIZE * 0.62)
			if o.has("artifact"):
				_glint(p + Vector2(25, 0) if guarded else p, pulse)
			if not guarded:
				continue
			_blades(p, Color(0.85, 0.2, 0.15), 1.0 + 0.12 * pulse)
			var th := map.threat_for(o["pos"])
			if not th.is_empty():
				_threat_badge(p + Vector2(0, -16), String(th.get("word", "")))

		_draw_path()

		# Heroes, far rows first.
		var heroes: Array = []
		for h in gs.data["heroes"]:
			if h["alive"] and (h["owner"] == map.viewer or seen.has(h["pos"])):
				heroes.append(h)
		heroes.sort_custom(func(a, b): return a["pos"].y < b["pos"].y)
		for h in heroes:
			if map.hero_hidden(int(h["id"])):
				continue
			var at := map.hero_shown(h)
			if h["id"] == map.selected_hero_id:
				draw_arc(at, MapView.HERO_SIZE / 2 + 7 + pulse * 2, 0, TAU, 48, Color(UIKit.GOLD, 0.6 + 0.4 * pulse), 2.5, true)
			_draw_hero(h, at)

		if gs.in_bounds(map.hover) and explored.has(map.hover):
			var hp := Hex.corners(map.cell_center(map.hover), MapView.HEX_SIZE - 1)
			hp.append(hp[0])
			draw_polyline(hp, Color(0, 0, 0, 0.5), 4.0, true)
			draw_polyline(hp, UIKit.GOLD, 2.0, true)

	## Each site's flag, in its holder's colour (grey while no one holds it), streaming on the wind.
	func _site_flags(seen: Dictionary) -> void:
		var gs := map.gs
		var explored: Dictionary = gs.player(map.viewer)["explored"]
		for o in gs.data["objects"]:
			if not explored.has(o["pos"]) or GameData.object_def(o["type"])["kind"] != "site":
				continue
			var col := Color(0.55, 0.55, 0.55) if o["owner"] < 0 else GameData.faction_color(gs.player(o["owner"])["faction"])
			if not seen.has(o["pos"]):
				col = col.darkened(0.3)
			var c: Vector2 = map.cell_center(o["pos"])
			_flag(c + Vector2(18, -14), col, float(o["pos"].x) * 1.7 + float(o["pos"].y) * 0.9)

	## A banner over each stronghold someone holds, in the holder's colour with its emblem.
	func _town_banners() -> void:
		var gs := map.gs
		var explored: Dictionary = gs.player(map.viewer)["explored"]
		for town in gs.data["towns"]:
			if town["owner"] < 0 or not explored.has(town["pos"]):
				continue
			var faction := String(gs.player(town["owner"])["faction"])
			var c: Vector2 = map.cell_center(town["pos"])
			_flag(c + Vector2(-MapView.TOWN_SIZE * 0.4, 6), GameData.faction_color(faction), float(town["pos"].x) * 1.3, 1.55, Art.emblem(faction))

	## A flag on a pole whose foot is at `foot`: the cloth ripples, rippling more toward its end.
	func _flag(foot: Vector2, col: Color, ph: float, k := 1.0, emblem: Texture2D = null) -> void:
		var top := foot + Vector2(0, -32) * k
		draw_line(foot, top, Color(0.1, 0.08, 0.06), 2.4 * k)
		draw_circle(top, 2.0 * k, UIKit.GOLD.darkened(0.15))
		var n := 6
		var w := map._time * 3.4 + ph
		var up := PackedVector2Array()
		var down := PackedVector2Array()
		for i in n + 1:
			var u := float(i) / n
			var wave := sin(w - u * 3.6) * (0.4 + 2.6 * u) * k
			up.append(top + Vector2(18.0 * u, 1.0 + wave) * Vector2(k, 1.0))
			down.append(top + Vector2(18.0 * u * 0.96 * k, (11.0 - 3.0 * u) * k + wave))
		for i in n:
			var shade := 1.0 - 0.22 * absf(sin(w - float(i) / n * 3.6 + 1.1))
			draw_colored_polygon(PackedVector2Array([up[i], up[i + 1], down[i + 1], down[i]]), Color(col.r * shade, col.g * shade, col.b * shade))
		var rim := up.duplicate()
		for i in range(n, -1, -1):
			rim.append(down[i])
		draw_polyline(rim, Color(0, 0, 0, 0.55), 1.0, true)
		if emblem != null:
			var mid := up[2].lerp(down[2], 0.5)
			var es := 8.5 * k
			draw_texture_rect(emblem, Rect2(mid - Vector2(es, es) / 2.0, Vector2(es, es)), false, Color(1, 1, 1, 0.9))

	## Shadows of the ash clouds drifting slowly over the land.
	func _cloud_shadows() -> void:
		var size := map.map_pixel_size()
		var t := map._time
		for i in 6:
			var r := 230.0 + 140.0 * fposmod(i * 0.618, 1.0)
			var span := size.x + r * 4.0
			var x := fposmod(fposmod(i * 0.381, 1.0) * span + t * (9.0 + 3.0 * (i % 3)), span) - r * 2.0
			var y := fposmod(i * 0.717 + 0.1, 1.0) * size.y + sin(t * 0.05 + i) * 30.0
			draw_texture_rect(map._puff, Rect2(Vector2(x, y) - Vector2(r * 1.6, r), Vector2(r * 3.2, r * 2.0)), false, Color(0.0, 0.0, 0.02, 0.16))

	func _draw_hero(h: Dictionary, ground: Vector2) -> void:
		var gs := map.gs
		var col := GameData.faction_color(gs.player(h["owner"])["faction"])
		var r := MapView.HERO_SIZE / 2
		var m := map.march_of(int(h["id"]))
		var on: float = m["on"]
		var ph: float = m["t"]
		var face: float = m["face"]
		# A marching hero bobs in step and rocks a little; its shadow stays on the ground.
		var bob := absf(sin(ph)) * 3.5 * on
		var c := ground - Vector2(0, bob)
		var fig := Art.figure("hero_" + String(h["class_id"]))
		draw_set_transform(ground + Vector2(2, r + 1), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, r * (1.05 - 0.08 * bob / 3.5), Color(0, 0, 0, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_pennant(c, r, col, h, on, face)
		if not fig.is_empty():
			_figure(fig, ground, c, r, col, on, face, ph, h)
		else:
			draw_set_transform(c, sin(ph) * 0.07 * on, Vector2.ONE)
			draw_circle(Vector2(2, 4), r + 3, Color(0, 0, 0, 0.5))
			draw_circle(Vector2.ZERO, r + 3, col.lightened(0.15))
			var med := Art.medallion_of(h)
			if med != null:
				draw_texture_rect(med, Rect2(-Vector2(r, r), Vector2(r, r) * 2), false)
			else:
				draw_circle(Vector2.ZERO, r, col)
			draw_arc(Vector2.ZERO, r + 3, 0, TAU, 40, UIKit.GOLD.darkened(0.2), 1.5, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# level badge
		var bp := c + Vector2(r * 0.8, -r * 0.8)
		draw_circle(bp, 9, Color(0.08, 0.06, 0.05))
		draw_arc(bp, 9, 0, TAU, 20, UIKit.GOLD, 1.2, true)
		draw_string(UIKit.caps_font(0), bp + Vector2(-10, 4.5), str(h["level"]), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, UIKit.GOLD)
		if h["owner"] == map.viewer:
			var frac: float = float(h["move_left"]) / maxf(1.0, HeroStats.compute(h)["move"])
			draw_rect(Rect2(ground + Vector2(-r, r + 6), Vector2(r * 2, 5)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(ground + Vector2(-r, r + 6), Vector2(r * 2 * frac, 5)), UIKit.GOOD)

	## The hero's battle model standing on a small base in its faction's colour: the march pose
	## while it marches, facing the way it goes, breathing while it waits. A hero of renown
	## (HeroHonours, decision 0035) stands a little larger every five levels, on a gilded ring
	## from level 5 and in its aura from level 10.
	func _figure(fig: Dictionary, ground: Vector2, c: Vector2, r: float, col: Color, on: float, face: float, ph: float, h: Dictionary) -> void:
		var tier := HeroHonours.tier(h)
		draw_set_transform(ground + Vector2(0, r * 0.82), 0.0, Vector2(1.0, 0.38))
		draw_circle(Vector2.ZERO, r * 0.95, Color(col.darkened(0.35), 0.9))
		draw_arc(Vector2.ZERO, r * 0.95, 0, TAU, 32, UIKit.GOLD.darkened(0.15), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if tier >= 1:
			HeroHonours.draw_ring(self, ground + Vector2(0, r * 0.82), r * 0.8, col, tier, map._time, 1.0)
		var tex: Texture2D = fig["move"] if on > 0.35 else fig["idle"]
		var ts := tex.get_size()
		var hgt := MapView.HERO_SIZE * 1.6 * HeroHonours.size_k(h)
		var w := hgt * ts.x / maxf(1.0, ts.y)
		var breath := 1.0 + (0.015 * sin(map._time * 1.7) if on < 0.1 else 0.0)
		var feet := c + Vector2(0, r * 0.82)
		if tier >= 2:
			HeroHonours.draw_aura(self, feet, hgt, HeroHonours.aura_color(h), map._time, 0.9, false)
		draw_set_transform(feet, sin(ph) * 0.05 * on, Vector2(face, breath))
		draw_texture_rect(tex, Rect2(Vector2(-w / 2.0, -hgt), Vector2(w, hgt)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if tier >= 2:
			HeroHonours.draw_aura(self, feet, hgt, HeroHonours.aura_color(h), map._time, 0.9, true)

	## A swallow-tailed pennant in the faction's colour on a pole at the hero's back, its emblem on
	## the cloth. It streams back and waves quickly on the march, and stirs slowly at rest.
	func _pennant(c: Vector2, r: float, col: Color, h: Dictionary, on: float, face: float) -> void:
		var base := c + Vector2(-r * 0.8 * face, -r * 0.2)
		var top := base + Vector2(0, -r * 1.9)
		draw_line(base, top, Color(0.1, 0.07, 0.05, 0.9), 3.4)
		draw_line(base, top, UIKit.GOLD.darkened(0.3), 1.6)
		draw_circle(top, 2.6, UIKit.GOLD)
		var length := r * (1.3 + 0.2 * on)
		var high := r * 0.7
		var n := 8
		var w := map._time * (2.2 + 5.5 * on) + float(int(h["id"])) * 1.7
		var up := PackedVector2Array()
		var down := PackedVector2Array()
		for i in n + 1:
			var u := float(i) / n
			var wave := sin(w - u * 4.2) * (1.0 + 3.0 * u) * (0.55 + 0.6 * on)
			var droop := u * u * r * 0.55 * (1.0 - on)
			var x := -face * length * u * (1.0 - 0.12 * (1.0 - on))
			up.append(top + Vector2(x, 2.0 + wave + droop))
			down.append(top + Vector2(x, 2.0 + high * (1.0 - 0.3 * u) + wave + droop))
		var cloth := col.darkened(0.12)
		for i in n:
			if i == n - 1:
				# the swallow tail: the cloth's end is notched
				var notch := up[n - 1].lerp(down[n - 1], 0.5).lerp(up[n].lerp(down[n], 0.5), 0.55)
				draw_colored_polygon(PackedVector2Array([up[i], up[i + 1], notch]), cloth)
				draw_colored_polygon(PackedVector2Array([down[i], notch, down[i + 1]]), cloth)
				draw_colored_polygon(PackedVector2Array([up[i], notch, down[i]]), cloth)
				draw_polyline(PackedVector2Array([up[i], up[i + 1], notch, down[i + 1], down[i]]), UIKit.GOLD.darkened(0.25), 1.2, true)
			else:
				var shade := 1.0 - 0.18 * absf(sin(w - float(i) / n * 4.2 + 1.2))
				draw_colored_polygon(PackedVector2Array([up[i], up[i + 1], down[i + 1], down[i]]), Color(cloth.r * shade, cloth.g * shade, cloth.b * shade))
				draw_line(up[i], up[i + 1], UIKit.GOLD.darkened(0.25), 1.2, true)
				draw_line(down[i], down[i + 1], UIKit.GOLD.darkened(0.25), 1.2, true)
		var emblem := Art.emblem(String(map.gs.player(h["owner"])["faction"]))
		if emblem != null:
			var mid := up[3].lerp(down[3], 0.5)
			var es := high * 0.72
			draw_texture_rect(emblem, Rect2(mid - Vector2(es, es) / 2.0, Vector2(es, es)), false, Color(1, 1, 1, 0.95))

	func _blades(p: Vector2, col: Color, s: float) -> void:
		draw_circle(p, 11 * s, Color(0.08, 0.04, 0.03, 0.9))
		draw_arc(p, 11 * s, 0, TAU, 24, col, 1.5, true)
		draw_line(p + Vector2(-6, 6) * s, p + Vector2(6, -6) * s, col.lightened(0.3), 2.2)
		draw_line(p + Vector2(6, 6) * s, p + Vector2(-6, -6) * s, col.lightened(0.3), 2.2)

	## The mark of a relic that waits: a four-pointed gold star in a dark disc, twinkling.
	func _glint(p: Vector2, pulse: float) -> void:
		draw_circle(p, 11, Color(0.08, 0.06, 0.03, 0.9))
		draw_arc(p, 11, 0, TAU, 24, UIKit.GOLD, 1.5, true)
		var long := 7.5 + 1.5 * pulse
		var short := 2.4
		var star := PackedVector2Array()
		for i in 8:
			var r := long if i % 2 == 0 else short
			star.append(p + Vector2(0, -r).rotated(i * TAU / 8.0))
		draw_colored_polygon(star, UIKit.GOLD.lightened(0.25 + 0.25 * pulse))
		draw_circle(p, 1.6, Color(1, 1, 0.9, 0.9))

	func _threat_badge(p: Vector2, word: String) -> void:
		var col: Color = {"Easy": UIKit.GOOD, "Favourable": UIKit.GOOD, "Even": UIKit.GOLD, "Risky": Color(0.95, 0.55, 0.2), "Deadly": UIKit.BAD}.get(word, UIKit.PARCHMENT)
		var f := UIKit.body_font()
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
		var r := Rect2(p - Vector2(w / 2, 14), Vector2(w, 15))
		draw_rect(r, Color(0.05, 0.04, 0.03, 0.85))
		draw_rect(r, col, false, 1.0)
		draw_string(f, r.position + Vector2(5, 12), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

	func _draw_path() -> void:
		if map.path_preview.is_empty() or map.path_costs.size() < map.path_preview.size():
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
			var rim := Hex.corners(c, MapView.HEX_SIZE - 1.5)
			rim.append(rim[0])
			draw_polyline(rim, Color(col, 0.28), 1.4, true)
			if i == map.path_preview.size() - 1:
				if map.path_ends_in_fight():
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


## The fires painted on sites and strongholds, flickering; drawn added onto the picture.
class MapLights:
	extends Node2D
	var map: MapView

	func _draw() -> void:
		if map == null:
			return
		var t := map._time
		if map._ambience != null:
			# The glow over shrines, tombs and relic houses, slowly breathing.
			for g in map._ambience.glows():
				var p: Vector2 = g[0]
				var r: float = g[2]
				var s: float = g[3]
				draw_texture_rect(map._puff, Rect2(p - Vector2(r, r * 0.8), Vector2(r, r * 0.8) * 2.0), false, Color(g[1], 0.22 * s))
				draw_texture_rect(map._puff, Rect2(p - Vector2(r, r * 0.8) * 0.4, Vector2(r, r * 0.8) * 0.8), false, Color((g[1] as Color).lightened(0.3), 0.3 * s))
			# Lightning far off lights the whole sky for a blink.
			if map._ambience.flash > 0.01:
				draw_rect(map._view.grow(40.0), Color(0.55, 0.62, 0.85, 0.16 * map._ambience.flash))
		for i in map._fires.size():
			var f: Array = map._fires[i]
			var p: Vector2 = f[0]
			var r: float = f[1]
			var ph := float(i) * 1.37
			var fl := 0.72 + 0.16 * sin(t * 7.3 + ph) + 0.12 * sin(t * 17.0 + ph * 2.3)
			draw_texture_rect(map._puff, Rect2(p - Vector2(r, r) * 2.4 * fl, Vector2(r, r) * 4.8 * fl), false, Color(1.0, 0.48, 0.14, 0.26 * fl))
			draw_texture_rect(map._puff, Rect2(p - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8), false, Color(1.0, 0.78, 0.42, 0.4 * fl))


## Crows crossing the map high over the land (pixelfx bird, decision 0018), with their faint
## shadows far below. Drawn last, crisp, above everything.
class MapSky:
	extends Node2D
	var map: MapView

	func _draw() -> void:
		if map == null or map._crows.is_empty():
			return
		var name := String(FxRecipes.MAP["crow"])
		var inf := FxSheet.info(name)
		var px: float = inf.get("scale", 0.55)
		for c in map._crows:
			var offs: Array = c["offs"]
			for i in offs.size():
				var t: float = c["t"] + i * 0.41
				var p: Vector2 = c["p"] + offs[i] + Vector2(0, sin(t * 1.3 + i) * 6.0)
				draw_texture_rect(map._puff, Rect2(p + Vector2(26, 70) - Vector2(9, 4), Vector2(18, 8)), false, Color(0, 0, 0, 0.16))
				FxSheet.draw_frame(self, name, FxSheet.frame_at(name, t, true), p, px, c["v"].x < 0.0)
