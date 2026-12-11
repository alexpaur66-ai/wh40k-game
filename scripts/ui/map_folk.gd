class_name MapFolk
extends RefCounted
## The folk and the working lights of the world map's places (decision 0044), so a held place
## looks held and worked, the way Heroes 4's mines and dwellings never stand still:
##   - a held site has two of its holder's lowest (novitiates, scouts, gretchin, cultists) at
##     work outside it, walking to and fro, stopping, turning; a held stronghold has two on
##     watch at its gate;
##   - a servo-skull hovers over each place the Imperium holds, its red eye glinting;
##   - a red beacon blinks on the highest point of every site and stronghold in sight, found
##     from the painting itself (amber over the Orks', violet over Chaos');
##   - under a dark sky (the Black Hour) searchlights sweep the land in front of every held
##     stronghold and the redoubts;
##   - forges, refineries and motor pools puff steam in a working rhythm.
## The walkers and skulls stand on the stage (MapDepth) back to front with everything else; the
## lights are drawn added, over the fog, by MapLights. Only places in sight live. MapView keeps
## one, calls refresh() when what the viewer sees changes and update() every frame.

## The holder's own that work outside a place.
const WORKER := {"sororitas": "novitiates", "space_marines": "scouts", "orks": "gretchin", "chaos": "cultists"}
const FOLK_H := 28.0             # how tall the folk stand (pixels)
const WALK := 13.0               # their pace (pixels a second)
const IMPERIAL := ["sororitas", "space_marines"]
const BEACON := {"orks": Color(1.0, 0.62, 0.18), "chaos": Color(0.8, 0.3, 1.0)}
const BEACON_IMPERIAL := Color(1.0, 0.16, 0.1)
## Places that puff steam as they work.
const STEAM := ["manufactorum", "refinery", "great_forge", "motor_pool", "forge_door", "works_gate", "iron_graves"]
## Lairs that keep searchlights.
const SEARCH := ["garrison_redoubt", "gun_gallery", "sergeants_post"]

var map: MapView
var _places: Array = []          # in sight: {key, center, feet, faction, kind, type, tex, size, sink, town}
var _crews := {}                 # place key -> Array of walkers {rig, tok, a, b, at, to, wait}
var _skulls := {}                # place key -> {ph}
var _tops := {}                  # texture path -> Vector2 (0..1) of its highest point
var _steam_t := 0.0
var _t := 0.0


## Finds the places in sight that live: held ones work, every site and stronghold blinks.
func refresh() -> void:
	_places.clear()
	var gs := map.gs
	if gs == null or map._depth == null:
		return
	var seen := map.visible_now()
	for p: Dictionary in map._depth.props:
		var kind := String(p["kind"])
		if kind != "place" and kind != "town":
			continue
		var pos: Vector2i
		var holder := -1
		var type := ""
		var what := ""
		if p.has("obj"):
			var o: Dictionary = p["obj"]
			pos = o["pos"]
			type = String(o["type"])
			what = String(GameData.object_def(type).get("kind", ""))
			holder = int(o.get("owner", -1)) if what == "site" else -1
			if what in ["lair", "cache"] and o.get("cleared", false):
				continue
		else:
			var t: Dictionary = p["town"]
			pos = t["pos"]
			holder = int(t["owner"])
			type = "town"
			what = "town"
		if not seen.has(pos):
			continue
		var faction := String(gs.player(holder)["faction"]) if holder >= 0 else ""
		_places.append({"key": "%d,%d" % [pos.x, pos.y], "center": map.cell_center(pos), "feet": p["feet"], "faction": faction,
			"kind": what, "type": type, "tex": p["tex"], "size": p["size"], "sink": p["sink"], "ph": float(pos.x * 1.9 + pos.y * 1.3)})
	# Crews come and go with their places' holders.
	var keep := {}
	for pl: Dictionary in _places:
		var f := String(pl["faction"])
		if f == "" or not (String(pl["kind"]) in ["site", "town"]):
			continue
		var key := String(pl["key"]) + ":" + f
		keep[key] = true
		if not _crews.has(key):
			_crews[key] = _crew(pl, f)
		if f in IMPERIAL:
			keep["skull:" + String(pl["key"])] = true
			if not _skulls.has(String(pl["key"])):
				_skulls[String(pl["key"])] = {"ph": randf() * TAU}
	for k in _crews.keys():
		if not keep.has(k):
			_crews.erase(k)
	for k in _skulls.keys():
		if not keep.has("skull:" + String(k)):
			_skulls.erase(k)


## Two of the holder's lowest for a place: at a stronghold they keep watch either side of the
## gate; at a site they walk between the door and the yard.
func _crew(pl: Dictionary, faction: String) -> Array:
	var unit := String(WORKER.get(faction, ""))
	var fig := Art.figure(unit)
	var out: Array = []
	if fig.is_empty():
		return out
	var feet: Vector2 = pl["feet"]
	var town := String(pl["kind"]) == "town"
	for i in 2:
		var rig := FigureRig.from_sheet(fig)
		var tok := TownLife.LifeToken.new()
		var a: Vector2
		var b: Vector2
		if town:
			var side := -1.0 if i == 0 else 1.0
			a = feet + Vector2(side * 34.0, 12.0)
			b = a + Vector2(side * 16.0, 3.0)
		else:
			a = feet + Vector2(-34.0 + i * 10.0, 16.0 + i * 6.0)
			b = feet + Vector2(randf_range(14.0, 30.0), randf_range(18.0, 26.0))
		tok.face = 1.0 if randf() < 0.5 else -1.0
		var at := a.lerp(b, randf())
		out.append({"rig": rig, "tok": tok, "a": a, "b": b, "at": at, "to": b if randf() < 0.5 else a, "wait": randf_range(0.0, 3.0)})
	return out


func update(delta: float, view: Rect2) -> void:
	_t += delta
	for key in _crews:
		for w: Dictionary in _crews[key]:
			var tok: TownLife.LifeToken = w["tok"]
			if float(w["wait"]) > 0.0:
				w["wait"] = float(w["wait"]) - delta
				tok.pose = "idle"
				continue
			var at: Vector2 = w["at"]
			var to: Vector2 = w["to"]
			if at.distance_to(to) < 0.6:
				# There: stand a while, look about, then go back.
				w["wait"] = randf_range(1.5, 5.0)
				w["to"] = w["a"] if to == w["b"] else w["b"]
				if randf() < 0.5:
					tok.face = -tok.face
				continue
			if absf(to.x - at.x) > 0.3:
				tok.face = signf(to.x - at.x)
			w["at"] = at.move_toward(to, WALK * delta)
			tok.pose = "move"
			tok.pos = w["at"]
	# Steam from the works, in a working rhythm.
	_steam_t -= delta
	if _steam_t <= 0.0:
		_steam_t = 0.55
		for pl: Dictionary in _places:
			if not (String(pl["type"]) in STEAM) or not view.grow(60.0).has_point(pl["center"]):
				continue
			var beat := fposmod(_t * 0.7 + float(pl["ph"]), 2.0)
			if beat < 0.6:
				var top := top_of(pl)
				map._fx.plume(top + Vector2(randf_range(-6, 6), 4.0), 0.7, Color(0.78, 0.76, 0.74, 0.32))


## The walkers and skulls in `view`, for the stage: {y, folk, ...}.
func items(view: Rect2) -> Array:
	var out: Array = []
	for key in _crews:
		for w: Dictionary in _crews[key]:
			var at: Vector2 = w["at"]
			if view.has_point(at):
				var rig: FigureRig = w["rig"]
				var tex: Texture2D = rig.poses.get("idle")
				var item := {"y": at.y, "folk": "walker", "w": w}
				if tex != null:
					var tok: TownLife.LifeToken = w["tok"]
					item["shadow"] = [tex, at, Vector2(rig.width_for(FOLK_H), FOLK_H), 0.7, tok.face * rig.painted_face]
				out.append(item)
	for pl: Dictionary in _places:
		if not _skulls.has(String(pl["key"])):
			continue
		var sk: Dictionary = _skulls[String(pl["key"])]
		var ph: float = sk["ph"]
		var feet: Vector2 = pl["feet"]
		var ground := feet + Vector2(sin(_t * 0.42 + ph) * 30.0, 12.0 + sin(_t * 0.84 + ph) * 8.0)
		if view.has_point(ground):
			out.append({"y": ground.y, "folk": "skull", "ground": ground, "ph": ph})
	return out


func draw_item(ci: CanvasItem, item: Dictionary) -> void:
	if String(item["folk"]) == "walker":
		var w: Dictionary = item["w"]
		var tok: TownLife.LifeToken = w["tok"]
		tok.pos = w["at"]
		var at: Vector2 = w["at"]
		ci.draw_set_transform(at + Vector2(1, 0), 0.0, Vector2(1.0, 0.34))
		ci.draw_circle(Vector2.ZERO, FOLK_H * 0.32, Color(0, 0, 0, 0.3))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var rig: FigureRig = w["rig"]
		rig.draw(ci, tok, at, FOLK_H, FOLK_H * 1.4, MapView.HEX_SIZE * 0.5, _t, 1.0, Color(0, 0, 0, 0.5))
	else:
		_skull(ci, item["ground"], float(item["ph"]))


## A servo-skull hovering high over its ground point, bobbing and drifting, its augmetic eye
## glinting red; its small shadow on the land below.
func _skull(ci: CanvasItem, ground: Vector2, ph: float) -> void:
	var lift := 62.0 + sin(_t * 2.1 + ph) * 4.0
	var p := ground - Vector2(0, lift)
	ci.draw_set_transform(ground + Vector2(lift * 0.12, 0), 0.0, Vector2(1.0, 0.4))
	ci.draw_circle(Vector2.ZERO, 3.5, Color(0, 0, 0, 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var face := 1.0 if cos(_t * 0.42 + ph) > 0.0 else -1.0
	# The anti-grav motor under it, faintly blue.
	ci.draw_circle(p + Vector2(0, 4.2), 2.2, Color(0.55, 0.75, 1.0, 0.3 + 0.12 * sin(_t * 9.0 + ph)))
	# The skull: a dull bone cranium, a darker jaw, one socket dark, one eye red.
	var bone := Color(0.66, 0.62, 0.54)
	ci.draw_circle(p + Vector2(0, -0.6), 3.3, bone)
	ci.draw_rect(Rect2(p + Vector2(-2.2, 0.8), Vector2(4.4, 2.2)), bone.darkened(0.25))
	ci.draw_rect(Rect2(p + Vector2(-2.8, 2.6), Vector2(5.6, 1.1)), Color(0.28, 0.25, 0.22))
	ci.draw_circle(p + Vector2(-1.2 * face, -0.4), 0.85, Color(0.1, 0.08, 0.07))
	ci.draw_circle(p + Vector2(1.3 * face, -0.4), 0.95, Color(1.0, 0.18, 0.08))


## The highest point of a place's painting (where its beacon blinks and its steam rises), in
## the world, as the stage leans it.
func top_of(pl: Dictionary) -> Vector2:
	var tex: Texture2D = pl["tex"]
	var feet: Vector2 = pl["feet"]
	var s: Vector2 = pl["size"]
	var rel := _top(tex)
	var p := feet + Vector2(-s.x / 2.0 + rel.x * s.x, -s.y * float(pl["sink"]) + rel.y * s.y)
	return map._depth.leaned(p, feet.y) if map._depth != null else p


## The highest opaque point of a picture (0..1 across and down), found once per picture.
func _top(tex: Texture2D) -> Vector2:
	if tex == null:
		return Vector2(0.5, 0.2)
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_rid())
	if _tops.has(key):
		return _tops[key]
	var out := Vector2(0.5, 0.15)
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var w := img.get_width()
		var h := img.get_height()
		var found := false
		for y in range(0, h, 2):
			var xs: Array = []
			for x in range(int(w * 0.18), int(w * 0.82), 2):
				if img.get_pixel(x, y).a > 0.6:
					xs.append(x)
			if xs.size() >= 1:
				out = Vector2(float(xs[xs.size() / 2]) / w, (float(y) + 2.0) / h)
				found = true
				break
		if not found:
			out = Vector2(0.5, 0.15)
	_tops[key] = out
	return out


## Beacons and searchlights, drawn added over the fog (MapLights).
func draw_lights(ci: CanvasItem) -> void:
	var puff: Texture2D = map._puff
	var view := map._view.grow(160.0)
	var dark := MapGround._dark_map(map.gs)
	for pl: Dictionary in _places:
		var c: Vector2 = pl["center"]
		if not view.has_point(c):
			continue
		var kind := String(pl["kind"])
		var faction := String(pl["faction"])
		var ph: float = pl["ph"]
		# A beacon on the highest point of sites and strongholds: a short blink every two seconds.
		if kind in ["site", "town"] and pl["tex"] != null:
			var col: Color = BEACON.get(faction, BEACON_IMPERIAL)
			var beat := fposmod(_t * 0.5 + ph * 0.37, 1.0)
			var on := clampf(1.0 - absf(beat - 0.1) / 0.08, 0.0, 1.0)
			if faction == "":
				on *= 0.45
			var top := top_of(pl)
			ci.draw_texture_rect(puff, Rect2(top - Vector2(9, 9), Vector2(18, 18)), false, Color(col, 0.35 * on))
			ci.draw_texture_rect(puff, Rect2(top - Vector2(2.5, 2.5), Vector2(5, 5)), false, Color(col.lightened(0.4), 0.9 * on))
		# Under a dark sky searchlights sweep the land in front of a held stronghold and the redoubts.
		if dark and ((kind == "town" and faction != "") or String(pl["type"]) in SEARCH):
			var feet: Vector2 = pl["feet"]
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				var from := feet + Vector2(side * 26.0, -48.0 if kind == "town" else -30.0)
				var sweep := sin(_t * (0.33 + 0.07 * i) + ph + i * 2.1)
				var spot := feet + Vector2(side * 40.0 + sweep * 95.0, 58.0 + cos(_t * 0.21 + ph + i) * 22.0)
				_beam(ci, from, spot, Color(1.0, 0.95, 0.78))


## A beam of light from `from` falling on the land at `to`: a soft cone and a bright pool.
func _beam(ci: CanvasItem, from: Vector2, to: Vector2, col: Color) -> void:
	var d := (to - from)
	var n := Vector2(-d.y, d.x).normalized()
	var wide := 15.0
	var pts := PackedVector2Array([from - n * 1.5, from + n * 1.5, to + n * wide, to - n * wide])
	var cols := PackedColorArray([Color(col, 0.16), Color(col, 0.16), Color(col, 0.0), Color(col, 0.0)])
	ci.draw_polygon(pts, cols)
	var mid := PackedVector2Array([from, to + n * wide * 0.35, to - n * wide * 0.35])
	ci.draw_polygon(mid, PackedColorArray([Color(col, 0.1), Color(col, 0.03), Color(col, 0.03)]))
	var puff: Texture2D = map._puff
	ci.draw_texture_rect(puff, Rect2(to - Vector2(22, 10), Vector2(44, 20)), false, Color(col, 0.2))
	ci.draw_texture_rect(puff, Rect2(to - Vector2(10, 4.5), Vector2(20, 9)), false, Color(col, 0.18))


## How many walkers work at the places in sight (for the tests).
func walkers() -> int:
	var n := 0
	for key in _crews:
		n += (_crews[key] as Array).size()
	return n


## How many servo-skulls hover over the places in sight (for the tests).
func skulls() -> int:
	return _skulls.size()
