class_name MapLife
extends RefCounted
## The world map's own life (decision 0024), over MapView and MapAmbience (decision 0022), the
## way the Heroes 4 adventure map never stands still:
##   - the guards of every lair and guarded place stand outside it in sight of the land, their
##     battle figures breathing, turning to watch a hero who comes near, and now and then
##     rearing up as if to strike;
##   - carrion birds wheel over the lairs where the guards still wait;
##   - every lit window, forge and fire in the paintings of the sites and strongholds glows and
##     flickers (MapGlow, glow_pass.gdshader, the same pass as the towns');
##   - the toxic sludge moves: slow pale veins of light crawl over it (MapWater,
##     sludge_shimmer.gdshader);
##   - dust devils wander over the ash plains on the wind.
## Everything is drawn only inside the camera's view. MapView owns one, adds its layers in
## _ready (under the overlay, so heroes and markers stay on top) and calls update() every frame.
## The guards, the dust devils and the birds are drawn on MapView's stage, back to front with
## everything else standing on the land (MapDepth, decision 0044).

const GUARD_H := 58.0            # how tall a lair's guards stand on the map (pixels)
const BIRD_R := 34.0

var map: MapView
var glow: MapGlow
var water: MapWater
var _t := 0.0
var _devils: Array = []          # {p, v, t, life, r}
var _devil_t := 4.0
var _rigs := {}                  # object key -> {rig, tok, unit, face, rear_t}
var _shown_guards: Array = []    # the guards guard_items() found this frame
## The guarded places whose guards reared up since the soundscape last looked (MapSoundscape
## growls for them).
var reared: Array = []


func setup(m: MapView) -> void:
	map = m
	water = MapWater.new()
	water.life = self
	var wm := ShaderMaterial.new()
	wm.shader = load("res://scripts/ui/sludge_shimmer.gdshader")
	water.material = wm
	m.add_child(water)
	m.move_child(water, 0)
	glow = MapGlow.new()
	glow.life = self
	var gm := ShaderMaterial.new()
	gm.shader = load("res://scripts/ui/glow_pass.gdshader")
	gm.set_shader_parameter("strength", 0.85)
	gm.set_shader_parameter("radius_px", 7.0)
	gm.set_shader_parameter("tint", Color(1.0, 0.9, 0.75))
	glow.material = gm
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.add_child(glow)
	# Over the stage (MapDepth draws the places and the guards back to front), under the fog.
	m.move_child(glow, m._stage.get_index() + 1)


func update(delta: float, view: Rect2) -> void:
	_t += delta
	_wander(delta, view)
	glow.queue_redraw()
	water.queue_redraw()


## A dust devil now and then on the ash plains in sight, drifting with the wind.
func _wander(delta: float, view: Rect2) -> void:
	_devil_t -= delta
	if _devil_t <= 0.0:
		_devil_t = randf_range(7.0, 15.0)
		var gs := map.gs
		var seen := map.visible_now()
		var plains: Array = []
		for c: Vector2i in seen:
			if gs.in_bounds(c) and gs.terrain_at(c) == "." and gs.object_at(c) == null and view.grow(-40.0).has_point(map.cell_center(c)):
				plains.append(c)
		if not plains.is_empty():
			var c: Vector2i = plains[randi() % plains.size()]
			_devils.append({"p": map.cell_center(c), "v": Vector2(randf_range(14.0, 26.0), randf_range(-6.0, 6.0)), "t": 0.0,
				"life": randf_range(7.0, 11.0), "r": randf_range(0.8, 1.15), "dust": 0.0})
	for d: Dictionary in _devils:
		d["t"] = float(d["t"]) + delta
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * delta + Vector2(sin(float(d["t"]) * 1.3), cos(float(d["t"]) * 0.9)) * 6.0 * delta
		d["dust"] = float(d["dust"]) - delta
		if float(d["dust"]) <= 0.0:
			d["dust"] = 0.35
			map._fx.dust(d["p"], 0.35 * float(d["r"]), Color(0.45, 0.4, 0.33))
	_devils = _devils.filter(func(d): return float(d["t"]) < float(d["life"]))


## The guards that stand outside an object, as {unit, count}: the stack drawn is the strongest one
## with a figure to draw. Empty when it has no guards or none can be drawn.
static func guard_shown(obj: Dictionary) -> Dictionary:
	if not GameState.is_guarded(obj):
		return {}
	var best := {}
	var best_tier := -1
	for g: Dictionary in obj.get("guards", []):
		var u := String(g["unit"])
		if Art.figure(u).is_empty() and Art.cutout(u) == null:
			continue
		var tier := int(GameData.units.get(u, {}).get("tier", 1))
		if tier > best_tier:
			best_tier = tier
			best = g
	return best


func _rig_for(key: String, unit: String) -> Dictionary:
	var r: Dictionary = _rigs.get(key, {})
	if not r.is_empty() and r["unit"] == unit:
		return r
	var rig: FigureRig
	var fig := Art.figure(unit)
	if not fig.is_empty():
		rig = FigureRig.from_sheet(fig)
	else:
		var row := Art.cutout_row(unit)
		rig = FigureRig.from_cutout(Art.cutout(unit), Art.cutout_mask(unit), float(row.get("face", 1)), int(row.get("squad", 1)))
	var tok := TownLife.LifeToken.new()
	tok.face = -1.0 if randf() < 0.5 else 1.0
	tok.big = int(GameData.units.get(unit, {}).get("tier", 1)) >= 4
	r = {"rig": rig, "tok": tok, "unit": unit, "rear_t": randf_range(4.0, 12.0), "pose_t": 0.0}
	_rigs[key] = r
	return r


## The guards standing outside each guarded place the viewer has found, inside `view`, for the
## stage: {y, guard, feet, h, key, birds, shadow}. Turns them to watch a hero who comes near and
## now and then rears them up, as if to strike.
func guard_items(view: Rect2) -> Array:
	var gs := map.gs
	var out: Array = []
	if gs == null:
		return out
	var explored: Dictionary = gs.player(map.viewer)["explored"]
	var seen := map.visible_now()
	var hero = gs.hero_by_id(map.selected_hero_id)
	var keep := {}
	var dt := map.get_process_delta_time()
	for o in gs.data["objects"]:
		if not explored.has(o["pos"]) or gs.object_at(o["pos"]) == null:
			continue
		var g := guard_shown(o)
		if g.is_empty():
			continue
		var c: Vector2 = map.cell_center(o["pos"])
		if not view.grow(20.0).has_point(c):
			continue
		var key := "%d,%d" % [o["pos"].x, o["pos"].y]
		keep[key] = true
		var r := _rig_for(key, String(g["unit"]))
		var tok: TownLife.LifeToken = r["tok"]
		var in_sight := seen.has(o["pos"])
		# They watch a hero who comes near; now and then they rear up, as if to strike.
		if in_sight and hero != null and hero["alive"]:
			var hp: Vector2 = map.hero_shown(hero)
			if hp.distance_to(c) < MapView.HEX_SIZE * 5.0 and absf(hp.x - c.x) > 4.0:
				tok.face = signf(hp.x - c.x)
		r["rear_t"] = float(r["rear_t"]) - dt
		if float(r["rear_t"]) <= 0.0:
			r["rear_t"] = randf_range(6.0, 14.0)
			if in_sight:
				r["pose_t"] = 0.55
				reared.append(o)
				if reared.size() > 6:
					reared.pop_front()
		r["pose_t"] = maxf(0.0, float(r["pose_t"]) - dt)
		tok.pose = "attack" if float(r["pose_t"]) > 0.0 else "idle"
		tok.lean = 0.06 * sin(float(r["pose_t"]) / 0.55 * PI) * tok.face
		var feet := c + Vector2(MapView.HEX_SIZE * 0.5, MapView.HEX_SIZE * 0.55)
		tok.pos = feet
		var h := GUARD_H * (1.15 if tok.big else 1.0)
		# Remembered, not seen: the figure stands faded like the land around it.
		tok.alpha = 1.0 if in_sight else 0.7
		var item := {"y": feet.y, "guard": true, "feet": feet, "h": h, "key": key, "in_sight": in_sight,
			"lair": GameData.object_def(o["type"])["kind"] == "lair", "over": c + Vector2(0, -MapView.OBJECT_SIZE * 0.9),
			"seed": float(o["pos"].x * 7 + o["pos"].y * 3)}
		var rig: FigureRig = r["rig"]
		var tex: Texture2D = rig.poses.get("idle")
		if tex != null:
			var w := minf(rig.width_for(h), h * 1.5)
			item["shadow"] = [tex, feet, Vector2(w, h), 0.8 * tok.alpha, tok.face * rig.painted_face]
		out.append(item)
	out.append_array(_band_items(view, seen, hero, keep, dt))
	for k in _rigs.keys():
		if not keep.has(k):
			_rigs.erase(k)
	_shown_guards = out
	return out


## The roaming bands in sight (decision 0049), standing on their own hex as their strongest
## kind of figure. A band seen where it did not stand before walks there (the march it made
## in the night, played when the map opens); bands out of sight are not drawn.
func _band_items(view: Rect2, seen: Dictionary, hero, keep: Dictionary, dt: float) -> Array:
	var out: Array = []
	var gs := map.gs
	for b in gs.data.get("bands", []):
		if not seen.has(b["pos"]):
			continue
		var g := band_shown(b)
		if g.is_empty():
			continue
		var c: Vector2 = map.cell_center(b["pos"])
		if not view.grow(20.0).has_point(c):
			continue
		var key := "band:%d" % int(b["id"])
		keep[key] = true
		var r := _rig_for(key, String(g["unit"]))
		var tok: TownLife.LifeToken = r["tok"]
		var feet := c + Vector2(0, MapView.HEX_SIZE * 0.3)
		var at: Vector2 = r.get("at", feet)
		if at.distance_to(feet) > MapView.HEX_SIZE * 12.0:
			at = feet
		if at.distance_to(feet) > 1.0:
			at = at.move_toward(feet, dt * MapView.HEX_SIZE * 2.2)
			tok.pose = "move"
			if absf(feet.x - at.x) > 1.0:
				tok.face = signf(feet.x - at.x)
		else:
			at = feet
			r["pose_t"] = maxf(0.0, float(r["pose_t"]) - dt)
			tok.pose = "attack" if float(r["pose_t"]) > 0.0 else "idle"
			if hero != null and hero["alive"]:
				var hp: Vector2 = map.hero_shown(hero)
				if hp.distance_to(c) < MapView.HEX_SIZE * 5.0 and absf(hp.x - c.x) > 4.0:
					tok.face = signf(hp.x - c.x)
			r["rear_t"] = float(r["rear_t"]) - dt
			if float(r["rear_t"]) <= 0.0:
				r["rear_t"] = randf_range(6.0, 14.0)
				r["pose_t"] = 0.55
		r["at"] = at
		tok.lean = 0.0
		tok.pos = at
		tok.alpha = 1.0
		var h := GUARD_H * (1.15 if tok.big else 1.0)
		var item := {"y": at.y, "guard": true, "feet": at, "h": h, "key": key, "in_sight": true, "lair": false, "band": true,
			"over": at + Vector2(0, -h), "seed": float(int(b["id"]) * 7)}
		var rig: FigureRig = r["rig"]
		var tex: Texture2D = rig.poses.get("idle")
		if tex != null:
			var w := minf(rig.width_for(h), h * 1.5)
			item["shadow"] = [tex, at, Vector2(w, h), 0.8, tok.face * rig.painted_face]
		out.append(item)
	return out


## The stack a band shows on the map: its strongest kind with a figure to draw.
static func band_shown(band: Dictionary) -> Dictionary:
	var best := {}
	var best_tier := -1
	for g: Dictionary in band.get("guards", []):
		var u := String(g["unit"])
		if Art.figure(u).is_empty() and Art.cutout(u) == null:
			continue
		var tier := int(GameData.units.get(u, {}).get("tier", 1))
		if tier > best_tier:
			best_tier = tier
			best = g
	return best


## One guard of guard_items(), on its pool of shadow, breathing.
func draw_guard(ci: CanvasItem, item: Dictionary) -> void:
	var r: Dictionary = _rigs.get(String(item["key"]), {})
	if r.is_empty():
		return
	var tok: TownLife.LifeToken = r["tok"]
	var feet: Vector2 = item["feet"]
	var h: float = item["h"]
	ci.draw_set_transform(feet + Vector2(2, 0), 0.0, Vector2(1.0, 0.34))
	ci.draw_circle(Vector2.ZERO, h * 0.38, Color(0, 0, 0, 0.32))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var rig: FigureRig = r["rig"]
	rig.draw(ci, tok, feet, h, h * 1.5, MapView.HEX_SIZE, _t, 1.0, Color(0, 0, 0, 0.6))


## The dust devils, low over the plains (under everything standing).
func draw_devils(ci: CanvasItem) -> void:
	for d: Dictionary in _devils:
		_devil(ci, d)


## Carrion birds wheel over the lairs whose guards wait in sight (over everything standing).
func draw_birds(ci: CanvasItem, _view: Rect2) -> void:
	for g: Dictionary in _shown_guards:
		if g["lair"] and g["in_sight"]:
			_birds(ci, g["over"], float(g["seed"]))


func _birds(ci: CanvasItem, over: Vector2, seed: float) -> void:
	var name := String(FxRecipes.MAP["crow"])
	if not FxSheet.has(name):
		return
	var inf := FxSheet.info(name)
	var px: float = float(inf.get("scale", 0.55)) * 0.55
	for i in 2:
		var a := _t * (0.55 + 0.1 * i) + seed + i * 2.6
		var p := over + Vector2(cos(a) * BIRD_R * (1.0 + 0.2 * i), sin(a) * BIRD_R * 0.38)
		var flip := -sin(a) < 0.0
		ci.draw_texture_rect(map._puff, Rect2(p + Vector2(-5, 46), Vector2(10, 4)), false, Color(0, 0, 0, 0.14))
		FxSheet.draw_frame(ci, name, FxSheet.frame_at(name, _t + i * 0.37 + seed, true), p, px, flip)


## Draws the pictures of the sites and strongholds in view again, for the glow pass: only their
## lights come through (glow_pass.gdshader). They lean as the stage leans them (MapDepth).
func draw_glow(ci: CanvasItem) -> void:
	if map._depth != null:
		map._depth.draw_glow(ci)


## The sludge hexes in view, each a fan from its centre (bright) to its corners (none), so the
## moving light fades out before the hex's edge.
func draw_water(ci: CanvasItem) -> void:
	var gs := map.gs
	if gs == null:
		return
	var explored: Dictionary = gs.player(map.viewer)["explored"]
	var seen := map.visible_now()
	var view := map._view.grow(60.0)
	for c: Vector2i in explored:
		if not gs.in_bounds(c) or gs.terrain_at(c) != "~":
			continue
		var o := map.cell_center(c)
		if not view.has_point(o):
			continue
		var k := 1.0 if seen.has(c) else 0.45
		var pts := Hex.corners(o, MapView.HEX_SIZE * 1.12)
		var mid := Color(1, 1, 1, k)
		var rim := Color(1, 1, 1, 0.0)
		for i in 6:
			var j := (i + 1) % 6
			ci.draw_primitive(PackedVector2Array([o, pts[i], pts[j]]), PackedColorArray([mid, rim, rim]), PackedVector2Array())


func _devil(ci: CanvasItem, d: Dictionary) -> void:
	var t: float = d["t"]
	var life_t: float = d["life"]
	var a := clampf(t / 1.2, 0.0, 1.0) * clampf((life_t - t) / 1.5, 0.0, 1.0)
	var p: Vector2 = d["p"]
	var s: float = d["r"]
	var puff: Texture2D = map._puff
	for i in 9:
		var u := float(i) / 8.0
		var ang := t * 7.0 + u * 5.0
		var rad := (3.0 + u * u * 16.0) * s
		var q := p + Vector2(cos(ang) * rad * 0.5 + sin(t * 2.0 + u * 3.0) * 4.0 * u, -u * 46.0 * s)
		var r := (5.0 + u * 13.0) * s
		ci.draw_texture_rect(puff, Rect2(q - Vector2(r, r * 0.55), Vector2(r * 2.0, r * 1.1)), false, Color(0.5, 0.45, 0.37, 0.07 * a * (1.4 - u * 0.6)))


class MapGlow:
	extends Node2D
	var life: MapLife

	func _draw() -> void:
		life.draw_glow(self)


class MapWater:
	extends Node2D
	var life: MapLife

	func _draw() -> void:
		life.draw_water(self)
