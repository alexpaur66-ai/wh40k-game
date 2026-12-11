class_name MapDepth
extends RefCounted
## Depth on the world map (decision 0044), the way the Heroes 4 adventure map stands up out of
## its ground:
##   - everything that stands on the land (crags, hills and ruins, decorations, the places and
##     strongholds, the guards outside the lairs, the folk at the places, the heroes) is drawn
##     back to front by where its feet are, so a hero walks behind a spire and in front of the
##     next one; a thing standing in front of a hero thins, so the hero still shows;
##   - each casts a shadow on the land away from the sun (high in the upper left, the same sun
##     that lights the baked ground's relief) and sits on a soft contact shadow;
##   - tall things lean a little out from the middle of the view, as under a real camera
##     looking down, so a pan shows them standing up from the land instead of lying on it;
##   - dead trees sway in the wind.
## The stage is a MapOverlay in "stage" mode, so it draws the heroes with the overlay's own
## hero drawing. MapView keeps one MapDepth, rebuilds its list of standing things when what the
## viewer knows changes (rebuild), and the stage draws it every frame, only inside the view.

## Where a standing thing's shadow ends, per unit of its height: right and down (the sun stands
## high in the upper left).
const SUN := Vector2(0.42, 0.27)
const SHADOW_A := 0.34
## How far the top of a tall thing leans out from the middle of the view at the view's edge,
## per unit of its height.
const LEAN := 0.055
## How a standing thing in front of a hero thins.
const THIN_A := 0.42
## The heights (in hex sizes) above and below its feet that a thing in view may reach.
const REACH_UP := 4.2
const REACH_DOWN := 1.2

var map: MapView
## Everything standing that never moves by itself, sorted by the y of its feet:
## {y, kind, cell, tex, feet, size, sink, col, cast, contact, contact_a, sway, obj, town}.
var props: Array = []
## While `record` is on, what the stage drew last, back to front: [label, y of the feet] with
## labels like "hero:3", "place:refinery", "town:orks", "guard", "folk", "relief", "decor".
var record := false
var drawn: Array = []
var _ys := PackedFloat32Array()
var _t := 0.0
var _view := Rect2()
var _mid := Vector2.ZERO


func rebuild() -> void:
	props.clear()
	_ys = PackedFloat32Array()
	var gs := map.gs
	if gs == null:
		return
	var explored: Dictionary = gs.player(map.viewer)["explored"]
	var seen := map.visible_now()
	var baked := map._ground != null and map._ground.active()
	map._note_places()
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not explored.has(c):
				continue
			var tint := Color.WHITE if baked else map._cell_tint(c, seen.has(c))
			_relief(gs, c, tint)
			_decor(c, tint)
	for o in gs.data["objects"]:
		if explored.has(o["pos"]) and gs.object_at(o["pos"]) != null:
			_place(o, seen.has(o["pos"]) or baked)
	for t in gs.data["towns"]:
		if explored.has(t["pos"]):
			_town(t)
	props.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	_ys.resize(props.size())
	for i in props.size():
		_ys[i] = float(props[i]["y"])


## True when the terrain's relief stands on the stage (it has cut-outs); MapView draws the old
## flat shapes for the rest.
static func stands(t: String) -> bool:
	return MapView.STANDING.has(t) and Art.tex("map", String(MapView.STANDING[t][0]) + "_01") != null


## Crags, hills and ruins: one or two cut-outs per hex (tools/map/make_map_art.py; a painting in
## assets/art/map wins), placed as MapView always placed them, tinted by the colour of their land.
func _relief(gs: GameState, c: Vector2i, tint: Color) -> void:
	var t := gs.terrain_at(c)
	if not stands(t) or gs.object_at(c) != null or gs.town_at(c) != null:
		return
	var spec: Array = MapView.STANDING[t]
	var kind: String = spec[0]
	var count: int = spec[1]
	var o := map.cell_center(c)
	var col := map._land_col(c, tint)
	var n := 1
	if (kind == "crag" and map._rnd(c, 401) < 0.55) or (kind == "ruin" and map._rnd(c, 402) < 0.3):
		n = 2
	for i in n:
		var tex := Art.tex("map", "%s_%02d" % [kind, 1 + mini(count - 1, int(map._rnd(c, 410 + i) * count))])
		if tex == null:
			continue
		var w: float = MapView.HEX_SIZE * float(spec[2]) * (0.8 if n > 1 else 1.0) * lerpf(0.88, 1.12, map._rnd(c, 420 + i))
		var s := Vector2(w, w * tex.get_height() / maxf(1.0, tex.get_width()))
		var dx := 0.0 if n == 1 else (-11.0 if i == 0 else 10.0)
		var feet := o + Vector2(dx + lerpf(-5.0, 5.0, map._rnd(c, 430 + i)), (7.0 if i == 0 else 15.0) + lerpf(-3.0, 3.0, map._rnd(c, 440 + i)))
		if n == 1:
			feet.y += 4.0
		props.append({"y": feet.y, "kind": "relief", "cell": c, "tex": tex, "feet": feet, "size": s, "sink": 0.93, "col": col,
			"cast": {"crag": 1.0, "ruin": 0.9, "hill": 0.45}[kind], "sway": 0.0,
			"contact": Rect2(feet + Vector2(-s.x * 0.56, -s.y * 0.14), Vector2(s.x * 1.12, s.y * 0.3)), "contact_a": 0.4})


## A painted decoration (MapView.decor_at): skull piles, wrecks, dead trees that sway, fires.
func _decor(c: Vector2i, tint: Color) -> void:
	var spot := map._decor_spot(c)
	if spot.is_empty():
		return
	var feet: Vector2 = spot[0]
	var s: Vector2 = spot[1]
	var id := String(spot[3])
	props.append({"y": feet.y, "kind": "decor", "cell": c, "tex": spot[2], "feet": feet, "size": s, "sink": 1.0, "col": map._land_col(c, tint),
		"cast": 0.8, "sway": 1.0 if id == "decor_dead_tree" else 0.0, "ph": map._rnd(c, 506) * TAU,
		"contact": Rect2(feet + Vector2(-s.x * 0.52, -s.y * 0.12), Vector2(s.x * 1.04, s.y * 0.28)), "contact_a": 0.38})


## The feet of a place painted round `center`: a little below the centre, where the painted
## ground of the place is.
static func place_feet(center: Vector2) -> Vector2:
	return center + Vector2(0, 10.0)


func _place(o: Dictionary, in_sight: bool) -> void:
	var def := GameData.object_def(o["type"])
	var c := map.cell_center(o["pos"])
	var kind: String = def["kind"]
	var tex := Art.tex("objects", o["type"])
	var mod := Color.WHITE if in_sight else Color(0.72, 0.7, 0.76)
	if kind in ["lair", "cache"] and o["cleared"]:
		mod = Color(0.35, 0.32, 0.32, 0.85)
	if kind == "shrine" and map._shrine_used_by_viewer(o):
		mod = Color(0.55, 0.55, 0.6)
	var feet := place_feet(c)
	var p := {"y": feet.y, "kind": "place", "cell": o["pos"], "tex": tex, "feet": feet, "col": mod, "cast": 1.0, "sway": 0.0, "obj": o,
		"contact": Rect2(c + Vector2(-MapView.OBJECT_SIZE * 0.5, 2.0), Vector2(MapView.OBJECT_SIZE * 1.06, MapView.OBJECT_SIZE * 0.36)),
		"contact_a": 0.42 * mod.a, "site": kind == "site"}
	if tex != null:
		var s := Vector2(MapView.OBJECT_SIZE, MapView.OBJECT_SIZE * tex.get_height() / maxf(1.0, tex.get_width()))
		p["size"] = s
		p["sink"] = (feet.y - c.y) / s.y + 0.75
	else:
		p["size"] = Vector2(30, 30)
		p["sink"] = 1.0
		p["cast"] = 0.0
	props.append(p)


func _town(t: Dictionary) -> void:
	var c := map.cell_center(t["pos"])
	var owner_col := GameData.faction_color(map.gs.player(t["owner"])["faction"]) if t["owner"] >= 0 else Color.GRAY
	var tex := Art.tex("strongholds", String(t["faction"]) + "_token")
	var feet := c + Vector2(0, 14.0)
	var p := {"y": feet.y, "kind": "town", "cell": t["pos"], "tex": tex, "feet": feet, "col": Color.WHITE, "cast": 1.0, "sway": 0.0, "town": t,
		"pool": owner_col, "contact": Rect2(c + Vector2(-MapView.TOWN_SIZE * 0.42, 4.0), Vector2(MapView.TOWN_SIZE * 0.84, MapView.TOWN_SIZE * 0.3)),
		"contact_a": 0.38}
	if tex != null:
		var s := Vector2(MapView.TOWN_SIZE, MapView.TOWN_SIZE * tex.get_height() / maxf(1.0, tex.get_width()))
		p["size"] = s
		p["sink"] = (feet.y - c.y) / s.y + 0.82
	else:
		p["size"] = Vector2(40, 32)
		p["sink"] = 1.0
		p["cast"] = 0.0
	props.append(p)


# --- Drawing -------------------------------------------------------------------------------

## How far a standing thing at `feet` leans (share of its height, + right): out from the middle
## of the view, a little more the farther from it, plus a dead tree's sway.
func lean_at(feet: Vector2) -> float:
	if _view.size.x <= 0.0:
		return 0.0
	return clampf((feet.x - _mid.x) / (_view.size.x * 0.5), -1.25, 1.25) * LEAN


## Where a point painted `up` pixels above the feet of a thing standing at `feet` is drawn,
## once it leans (for the fires, flags and lights on a place).
func leaned(p: Vector2, feet_y: float) -> Vector2:
	return p + Vector2((feet_y - p.y) * lean_at(p), 0.0)


## The props in view, as a range of indices into `props`.
func _range(view: Rect2) -> Vector2i:
	var hx := MapView.HEX_SIZE
	var lo := _ys.bsearch(view.position.y - hx * REACH_DOWN)
	var hi := _ys.bsearch(view.end.y + hx * REACH_UP, false)
	return Vector2i(lo, hi)


static func _in_x(p: Dictionary, view: Rect2) -> bool:
	var s: Vector2 = p["size"]
	var x: float = (p["feet"] as Vector2).x
	return x + s.x * 0.9 + s.y * SUN.x >= view.position.x and x - s.x * 0.9 <= view.end.x


## Draws the whole stage on `ci` (the stage MapOverlay): shadows first, then everything standing,
## back to front.
func draw_stage(ci: MapView.MapOverlay) -> void:
	var gs := map.gs
	if gs == null:
		return
	_t = map._time
	_view = map._view
	_mid = _view.get_center()
	var view := _view.grow(60.0)
	var r := _range(view)
	# The things that move: heroes, guards, the folk at the places.
	var dyn: Array = []
	var seen := map.visible_now()
	for h in gs.data["heroes"]:
		if h["alive"] and (h["owner"] == map.viewer or seen.has(h["pos"])) and not map.hero_hidden(int(h["id"])):
			var at := map.hero_shown(h)
			if view.grow(80.0).has_point(at):
				dyn.append({"y": at.y + MapView.HERO_SIZE * 0.41, "hero": h, "at": at})
	if map._life != null:
		for g in map._life.guard_items(view):
			dyn.append(g)
	if map._folk != null:
		for f in map._folk.items(view):
			dyn.append(f)
	dyn.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))

	# Contact shadows and cast shadows lie on the land under everything standing.
	for i in range(r.x, r.y):
		var p: Dictionary = props[i]
		if not _in_x(p, view):
			continue
		_contact(ci, p)
	for i in range(r.x, r.y):
		var p: Dictionary = props[i]
		if float(p["cast"]) > 0.0 and p["tex"] != null and _in_x(p, view):
			cast(ci, p["tex"], p["feet"], p["size"], float(p["sink"]), float(p["cast"]) * float((p["col"] as Color).a), 1.0)
	for d: Dictionary in dyn:
		_dyn_shadow(ci, d)
	if map._life != null:
		map._life.draw_devils(ci)

	# Where the heroes stand, so a thing in front of one can thin.
	var heroes: Array = []
	for d: Dictionary in dyn:
		if d.has("hero"):
			var at: Vector2 = d["at"]
			heroes.append([float(d["y"]), Rect2(at + Vector2(-16, -58), Vector2(32, 72))])

	# Everything standing, back to front.
	if record:
		drawn.clear()
	var j := 0
	for i in range(r.x, r.y):
		var p: Dictionary = props[i]
		var y: float = p["y"]
		while j < dyn.size() and float(dyn[j]["y"]) <= y:
			_draw_dyn(ci, dyn[j])
			j += 1
		if _in_x(p, view):
			_draw_prop(ci, p, _thinned(p, heroes))
			if record:
				drawn.append([_label(p), y])
	while j < dyn.size():
		_draw_dyn(ci, dyn[j])
		j += 1
	if map._life != null:
		map._life.draw_birds(ci, view)


func _label(p: Dictionary) -> String:
	if p.has("obj"):
		return "place:" + String(p["obj"]["type"])
	if p.has("town"):
		return "town:" + String(p["town"]["faction"])
	return String(p["kind"])


## THIN_A when the prop stands in front of a hero and over it, else 1.
func _thinned(p: Dictionary, heroes: Array) -> float:
	if heroes.is_empty() or String(p["kind"]) == "decor":
		return 1.0
	var s: Vector2 = p["size"]
	var feet: Vector2 = p["feet"]
	var rect := Rect2(feet - Vector2(s.x * 0.36, s.y * float(p["sink"]) * 0.92), Vector2(s.x * 0.72, s.y * float(p["sink"]) * 0.9))
	for hr in heroes:
		if float(hr[0]) < float(p["y"]) and rect.intersects(hr[1]):
			return THIN_A
	return 1.0


func _contact(ci: CanvasItem, p: Dictionary) -> void:
	var puff: Texture2D = map._puff
	if p.has("pool"):
		# A pool of the holder's colour on the ground round a stronghold.
		var t: Dictionary = p["town"]
		var c := map.cell_center(t["pos"])
		var hx := MapView.HEX_SIZE
		ci.draw_texture_rect(puff, Rect2(c + Vector2(-hx * 1.5, -hx * 0.8), Vector2(hx * 3.0, hx * 1.9)), false, Color((p["pool"] as Color).lightened(0.15), 0.5))
	ci.draw_texture_rect(puff, p["contact"], false, Color(0, 0, 0, float(p["contact_a"])))


## A standing picture's shadow on the land: its silhouette laid down away from the sun from its
## feet, soft at the rim. `face` -1 mirrors it.
func cast(ci: CanvasItem, tex: Texture2D, feet: Vector2, s: Vector2, sink: float, k: float, face: float) -> void:
	if k <= 0.0:
		return
	var a := SHADOW_A * k
	ci.draw_set_transform_matrix(Transform2D(Vector2(face, 0.0), Vector2(-SUN.x, -SUN.y), feet))
	var rect := Rect2(-s.x / 2.0, -s.y * sink, s.x, s.y * sink)
	var src := Rect2(0, 0, tex.get_width(), tex.get_height() * sink)
	ci.draw_texture_rect_region(tex, rect, src, Color(0, 0, 0, a * 0.7))
	ci.draw_set_transform_matrix(Transform2D(Vector2(face * 1.04, 0.0), Vector2(-SUN.x * 1.05, -SUN.y * 1.05), feet + Vector2(0.8, 0.6)))
	ci.draw_texture_rect_region(tex, rect, src, Color(0, 0, 0, a * 0.35))
	ci.draw_set_transform_matrix(Transform2D())


func _draw_prop(ci: MapView.MapOverlay, p: Dictionary, alpha: float) -> void:
	var feet: Vector2 = p["feet"]
	var s: Vector2 = p["size"]
	var sink: float = p["sink"]
	var col: Color = p["col"]
	col.a *= alpha
	var lean := lean_at(feet)
	if float(p["sway"]) > 0.0:
		var ph: float = p.get("ph", 0.0)
		lean += (sin(_t * 1.1 + ph) * 0.03 + sin(_t * 2.7 + ph * 1.7) * 0.012) * float(p["sway"])
	var tex: Texture2D = p["tex"]
	if tex == null:
		ci.draw_circle(feet - Vector2(0, 10), 15, Color(0.15, 0.13, 0.1, col.a))
	else:
		ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-lean, 1), feet))
		ci.draw_texture_rect(tex, Rect2(-s.x / 2.0, -s.y * sink, s.x, s.y), false, col)
		ci.draw_set_transform_matrix(Transform2D())
	if p.get("site", false):
		var o: Dictionary = p["obj"]
		var holder: int = o["owner"]
		var fc := Color(0.55, 0.55, 0.55) if holder < 0 else GameData.faction_color(map.gs.player(holder)["faction"])
		if not map.visible_now().has(o["pos"]):
			fc = fc.darkened(0.3)
		var c := map.cell_center(o["pos"])
		ci._flag(leaned(c + Vector2(18, -14), feet.y), Color(fc, col.a), float(o["pos"].x) * 1.7 + float(o["pos"].y) * 0.9)
	elif p.has("town"):
		var t: Dictionary = p["town"]
		if t["owner"] >= 0:
			var faction := String(map.gs.player(t["owner"])["faction"])
			var c := map.cell_center(t["pos"])
			ci._flag(leaned(c + Vector2(-MapView.TOWN_SIZE * 0.4, 6), feet.y), GameData.faction_color(faction), float(t["pos"].x) * 1.3, 1.55, Art.emblem(faction))


func _dyn_shadow(ci: CanvasItem, d: Dictionary) -> void:
	if d.has("hero"):
		var h: Dictionary = d["hero"]
		var fig := Art.figure("hero_" + String(h["class_id"]))
		if fig.is_empty():
			return
		var m := map.march_of(int(h["id"]))
		var tex: Texture2D = fig["move"] if float(m["on"]) > 0.35 else fig["idle"]
		var hgt := MapView.HERO_SIZE * 1.6
		var s := Vector2(hgt * tex.get_width() / maxf(1.0, tex.get_height()), hgt)
		var at: Vector2 = d["at"]
		cast(ci, tex, at + Vector2(0, MapView.HERO_SIZE * 0.41), s, 1.0, 0.85, float(m["face"]))
	elif d.has("shadow"):
		var sh: Array = d["shadow"]
		cast(ci, sh[0], sh[1], sh[2], 1.0, float(sh[3]), float(sh[4]))


func _draw_dyn(ci: MapView.MapOverlay, d: Dictionary) -> void:
	if record:
		drawn.append(["hero:%d" % int(d["hero"]["id"]) if d.has("hero") else ("guard" if d.has("guard") else "folk"), float(d["y"])])
	if d.has("hero"):
		var h: Dictionary = d["hero"]
		var at: Vector2 = d["at"]
		if h["id"] == map.selected_hero_id:
			var pulse := 0.5 + 0.5 * sin(map._time * 4.0)
			ci.draw_arc(at, MapView.HERO_SIZE / 2 + 7 + pulse * 2, 0, TAU, 48, Color(UIKit.GOLD, 0.6 + 0.4 * pulse), 2.5, true)
		ci._draw_hero(h, at)
	elif d.has("guard"):
		map._life.draw_guard(ci, d)
	elif d.has("folk"):
		map._folk.draw_item(ci, d)


## Draws the pictures of the places and strongholds in sight again, leaning as they lean, for the
## glow pass (MapGlow): only their lights come through (glow_pass.gdshader).
func draw_glow(ci: CanvasItem) -> void:
	var gs := map.gs
	if gs == null:
		return
	var seen := map.visible_now()
	var view := map._view.grow(120.0)
	var r := _range(view)
	for i in range(r.x, r.y):
		var p: Dictionary = props[i]
		var tex: Texture2D = p["tex"]
		if tex == null or not (String(p["kind"]) in ["place", "town"]) or not _in_x(p, view):
			continue
		if p.has("obj"):
			var o: Dictionary = p["obj"]
			if not seen.has(o["pos"]):
				continue
			var kind := String(GameData.object_def(o["type"])["kind"])
			if kind in ["lair", "cache"] and o["cleared"]:
				continue
		elif not seen.has((p["town"] as Dictionary)["pos"]):
			continue
		var feet: Vector2 = p["feet"]
		var s: Vector2 = p["size"]
		ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-lean_at(feet), 1), feet))
		ci.draw_texture_rect(tex, Rect2(-s.x / 2.0, -s.y * float(p["sink"]), s.x, s.y), false)
	ci.draw_set_transform_matrix(Transform2D())


## The props standing on a hex (for the tests and the tools).
func props_at(c: Vector2i) -> Array:
	return props.filter(func(p: Dictionary) -> bool: return p["cell"] == c)
