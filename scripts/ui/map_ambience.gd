class_name MapAmbience
extends RefCounted
## The world map's weather and the life of its places: ash drifting down on the wind, smoke
## going up from every fire in sight, motes and a slow glow over shrines, tombs and relic
## houses, bubbles on the toxic sludge and in plague pits, and now and then lightning far off.
## Effects are spawned only inside the camera's view, into the map's FxLayer; MapLights draws
## the glows and the lightning's flash. MapView owns one and calls update() every frame.

## A place's look by its object type: "glow" pulses over it, "mote" drifts up from it,
## "bubble" swells and pops on it, "smoke" darkens its chimneys' smoke, "spark" flies from its forges.
const LOOKS := {
	"necron_tomb": {"glow": Color(0.25, 1.0, 0.45), "mote": Color(0.4, 1.0, 0.55)},
	"waystone": {"glow": Color(0.55, 0.75, 1.0), "mote": Color(0.7, 0.85, 1.0)},
	"memorial": {"glow": Color(1.0, 0.78, 0.4), "mote": Color(1.0, 0.82, 0.45)},
	"reliquary": {"glow": Color(1.0, 0.8, 0.42), "mote": Color(1.0, 0.85, 0.5)},
	"zombie_pit": {"glow": Color(0.55, 0.85, 0.2), "bubble": Color(0.55, 0.8, 0.25)},
	"genestealer_lair": {"glow": Color(0.6, 0.35, 0.9), "mote": Color(0.7, 0.45, 1.0)},
	"hab_outbreak": {"smoke": true},
	"manufactorum": {"smoke": true, "spark": true},
	"refinery": {"smoke": true, "spark": true},
	"great_forge": {"glow": Color(1.0, 0.5, 0.15), "smoke": true, "spark": true},
	"candle_mile": {"glow": Color(1.0, 0.78, 0.42), "mote": Color(1.0, 0.82, 0.5)},
	"lantern_stair": {"glow": Color(1.0, 0.78, 0.42), "mote": Color(1.0, 0.82, 0.5)},
	"sanctorum": {"glow": Color(1.0, 0.82, 0.5), "mote": Color(1.0, 0.85, 0.55)},
	"null_spire": {"glow": Color(0.55, 0.3, 0.85), "mote": Color(0.65, 0.4, 1.0)},
}
const SLUDGE := "~"
const SLUDGE_COL := Color(0.5, 0.75, 0.22)

var map: MapView
## How bright the sky's flash is right now (0..1), for MapLights.
var flash := 0.0
var _t := 0.0
var _ash_t := 0.0
var _smoke_t := 0.0
var _mote_t := 0.0
var _bubble_t := 0.0
var _storm_t := 18.0
var _flicker: Array = []        # the flash's beats still to come: [time, strength]
var _places: Array = []         # {"p": centre, "look": {...}, "ph": phase} of places in sight
var _sludge: Array = []         # centres of the explored sludge hexes


## Finds the places in sight that have a look of their own, and the sludge the viewer has seen.
## Called whenever the map's fires are found again (what the viewer sees has changed).
func refresh() -> void:
	_places.clear()
	_sludge.clear()
	if map == null or map.gs == null:
		return
	var gs := map.gs
	var seen := map.visible_now()
	for o in gs.data["objects"]:
		if not seen.has(o["pos"]) or gs.object_at(o["pos"]) == null:
			continue
		var look: Dictionary = LOOKS.get(String(o["type"]), {})
		if look.is_empty():
			continue
		var kind := String(GameData.object_def(o["type"]).get("kind", ""))
		if kind == "lair" and o["cleared"]:
			continue   # a purged lair lies dead
		_places.append({"p": map.cell_center(o["pos"]) + Vector2(0, -MapView.OBJECT_SIZE * 0.18), "look": look, "ph": randf() * TAU})
	var explored: Dictionary = gs.player(map.viewer)["explored"]
	for c: Vector2i in explored:
		if gs.in_bounds(c) and gs.terrain_at(c) == SLUDGE:
			_sludge.append(map.cell_center(c))


## The glows MapLights draws this frame: [centre, colour, radius, strength].
func glows() -> Array:
	var out: Array = []
	for pl in _places:
		var look: Dictionary = pl["look"]
		if look.has("glow"):
			var s := 0.65 + 0.35 * sin(_t * 1.6 + float(pl["ph"]))
			out.append([pl["p"], look["glow"], MapView.OBJECT_SIZE * 0.55, s])
	return out


func update(delta: float, view: Rect2, fx: FxLayer) -> void:
	_t += delta
	fx.wind = Vector2(13.0 + 6.0 * sin(_t * 0.11), 3.0 * sin(_t * 0.07))
	var area := clampf(view.get_area() / (1000.0 * 600.0), 0.3, 3.0)
	# Ash drifts down everywhere; now and then a live ember among it.
	_ash_t -= delta
	while _ash_t <= 0.0:
		_ash_t += 0.11 / area
		var p := view.position + Vector2(randf(), randf()) * view.size
		if randf() < 0.1:
			fx.drift(p, Color(1.0, 0.5, 0.16))
		else:
			var g := randf_range(0.6, 0.85)
			fx.flake(p, Color(g, g * 0.95, g * 0.9, randf_range(0.5, 0.85)), randf_range(1.2, 2.1))
	# Smoke climbs from the fires painted on sites and strongholds.
	_smoke_t -= delta
	if _smoke_t <= 0.0:
		_smoke_t = 0.07
		var fires: Array = map._fires
		if not fires.is_empty():
			for i in 2:
				var f: Array = fires[randi() % fires.size()]
				var at: Vector2 = f[0]
				if view.grow(60.0).has_point(at):
					var g := randf_range(0.2, 0.32)
					fx.plume(at + Vector2(0, -2.0), clampf(float(f[1]) / 5.0, 0.6, 1.4), Color(g, g * 0.94, g * 0.9, 0.36))
	# Motes over holy and haunted places, sparks from forges, bubbles in plague pits.
	_mote_t -= delta
	if _mote_t <= 0.0:
		_mote_t = 0.12
		for pl in _places:
			var at: Vector2 = pl["p"]
			if not view.grow(80.0).has_point(at):
				continue
			var look: Dictionary = pl["look"]
			var r := MapView.OBJECT_SIZE * 0.32
			if look.has("mote") and randf() < 0.55:
				fx.drift(at + Vector2(randf_range(-r, r), randf_range(-r * 0.4, r * 0.5)), look["mote"])
			if look.has("spark") and randf() < 0.3:
				fx.embers(at + Vector2(randf_range(-r, r), randf_range(-r * 0.6, 0.0)), 2, 6.0, Color(1.0, 0.6, 0.2))
			if look.has("bubble") and randf() < 0.6:
				fx.bubble(at + Vector2(randf_range(-r, r), randf_range(-r * 0.2, r * 0.5)), look["bubble"], 1.0)
	# The sludge seethes.
	_bubble_t -= delta
	if _bubble_t <= 0.0 and not _sludge.is_empty():
		_bubble_t = 0.05
		for i in 2:
			var c: Vector2 = _sludge[randi() % _sludge.size()]
			if view.grow(40.0).has_point(c):
				var off := Vector2(randf_range(-0.7, 0.7), randf_range(-0.55, 0.55)) * MapView.HEX_SIZE
				fx.bubble(c + off, SLUDGE_COL, randf_range(0.8, 1.3))
	_weather(delta, view, fx)


## Lightning far off: the sky flickers, and a stroke comes down out on the shroud if any shows.
func _weather(delta: float, view: Rect2, fx: FxLayer) -> void:
	_storm_t -= delta
	if _storm_t <= 0.0:
		_storm_t = randf_range(22.0, 45.0)
		_flicker = [[_t, 1.0], [_t + 0.12, 0.45], [_t + 0.22, 0.8]]
		var land := Rect2(Vector2.ZERO, map.map_pixel_size())
		for i in 12:
			var p := view.position + Vector2(randf(), randf_range(0.2, 0.9)) * view.size
			if not land.has_point(p):
				fx.lightning(Vector2(p.x + randf_range(-80, 80), view.position.y - 20.0), p, Color(0.7, 0.8, 1.0), 0.4, 2.2)
				break
	flash = maxf(0.0, flash - delta * 5.0)
	while not _flicker.is_empty() and float(_flicker[0][0]) <= _t:
		flash = maxf(flash, float(_flicker[0][1]))
		_flicker.pop_front()
