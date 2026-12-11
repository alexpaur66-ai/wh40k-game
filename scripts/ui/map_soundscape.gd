class_name MapSoundscape
extends Node2D
## The world map's sounds (decision 0044): every place on known land sounds from where it
## stands, so the camera hears what it looks at. A forge clanks and hisses, a refinery pumps,
## a shrine's choir sings, a plague pit bubbles under its flies, a tomb hums, a stronghold
## sounds like its faction; sludge, crags and ruins have their own beds. The nearest places
## are loudest and panned to their side of the screen; zoomed out, more of them are heard,
## each fainter. Crows call from the flocks that cross the map and wheel over lairs, guards
## that rear up growl, bells toll at shrines now and then, and thunder follows the lightning.
##
## The sounds are made by tools/audio/map_sounds.py into assets/audio/ambience/map/ (CC0
## recordings and synthesis; credits beside them). All of them play on the Ambience bus, so
## its volume slider governs them, and they fall silent when the map is hidden or another
## screen's music plays (a stronghold, a battle). MapView owns one.

const DIR := "res://assets/audio/ambience/map/"
const VOICES := 7            # loops heard at once
const TICK := 0.2            # seconds between two looks at what is near
const SILENT := -60.0
const RISE := 18.0           # dB a second a voice fades in
const FALL := 26.0           # and out
const SHAPE := 1.6           # how quickly a sound fades with distance (power of 1 - d / reach)

## What a place sounds like, by its type. Lairs with neutral guards sound like their family
## (FAMILY); a type not listed here sounds like its kind (KIND), or not at all.
const BY_TYPE := {
	"manufactorum": "forge", "great_forge": "forge", "forge_door": "forge", "works_gate": "forge",
	"refinery": "refinery", "last_well": "refinery",
	"motor_pool": "engine", "iron_graves": "engine", "muster_square": "engine",
	"reliquary": "holy", "memorial": "holy", "wayside_shrine": "holy", "scholam": "holy",
	"pilgrims_gate": "holy", "candle_mile": "holy", "kneeling_stone": "holy", "hymnal_wall": "holy",
	"lantern_stair": "holy", "sanctorum": "holy", "field_of_staves": "holy", "standing_choir": "holy",
	"choir_band": "holy", "choir_watch": "holy", "great_congregation": "holy", "ring_wardens": "holy",
	"penitent_gate": "holy", "penitent_postern": "holy",
	"waystone": "warp", "warp_nexus": "warp", "null_spire": "warp", "long_trace": "warp",
	"auspex_relay": "relay", "gun_gallery": "relay", "sanctum_stair": "relay", "sergeants_post": "relay",
	"hall_of_slabs": "relay", "stair_head": "relay",
	"muster_camp": "camp", "proving_ground": "camp", "trade_post": "camp", "garrison_redoubt": "camp",
	"turned_den": "cult", "sluice_gate": "cult",
	"feral_camp": "town_orks", "scrap_gate": "town_orks", "sump_tribe": "town_orks", "feral_stockade": "town_orks",
}
const KIND := {"site": "forge", "shrine": "holy", "blessing": "holy", "school": "holy", "font": "warp",
	"watchtower": "relay", "camp": "camp", "trade": "camp", "lair": "camp"}
const FAMILY := {"plague": "plague", "cult": "cult", "necrons": "tomb", "tyranids": "hive"}
## The beds of the land, by terrain (the ash plains' wind is Audio's amb_map under everything).
const BEDS := {"~": "bed_sludge", "#": "bed_crag", "r": "bed_ruin"}
## How loud each sound is beside it, in dB (the files are all -22 LUFS).
const LOUD := {
	"forge": -1.0, "refinery": -2.0, "engine": -3.0, "holy": -3.0, "warp": -2.0, "tomb": -2.0,
	"plague": -1.0, "hive": -1.0, "cult": -2.0, "camp": -3.0, "fire": -9.0, "relay": -5.0,
	"town_sororitas": 0.0, "town_space_marines": 0.0, "town_orks": 0.0, "town_chaos": 0.0,
	"bed_sludge": -4.0, "bed_crag": -6.0, "bed_ruin": -6.0,
}
const GROWLERS := ["tyranids", "plague", "cult"]

var map: MapView
var heard := {}               # sound id -> {"db", "at"}: what the last look heard, loudest first
var _sources: Array = []      # {"id", "at", "db"}: every place that sounds
var _cells: Array = []        # [world position, bed id or ""] of every known hex
var _voices: Array = []       # {"p": AudioStreamPlayer2D, "id", "db", "target", "at"}
var _shots: Array = []        # AudioStreamPlayer2D for the one-off calls
var _streams := {}
var _tick := 0.0
var _bell_t := 14.0
var _bird_t := 6.0
var _thunder := []            # seconds until a thunder is heard, one per flash
var _flash_was := 0.0
var calls_made: Array = []    # the one-off calls made, newest last (for the tests)
var looks := 0                # how many times it has listened (for the tests)


func setup(m: MapView) -> void:
	map = m
	m.add_child(self)
	for i in VOICES:
		_voices.append({"p": _player(), "id": "", "db": SILENT, "target": SILENT, "at": Vector2.ZERO})
	for i in 3:
		_shots.append(_player())


func _player() -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.bus = "Ambience"
	p.max_distance = 1.0e6
	p.attenuation = 0.0          # the distance is heard in the volume set here
	p.panning_strength = 0.8
	add_child(p)
	return p


func _stream(id: String, looped: bool) -> AudioStream:
	if not _streams.has(id):
		var path := DIR + id + ".ogg"
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = looped
		_streams[id] = s
	return _streams[id]


## The sound of a map object, or "" for a silent one. A lair sounds only while guarded, and
## like the family of its guards when they are neutral monsters.
static func sound_of(o: Dictionary) -> String:
	var kind := String(GameData.object_def(String(o["type"])).get("kind", ""))
	if kind == "lair":
		var guards: Array = o.get("guards", [])
		if guards.is_empty():
			return ""
		var fam := GameState.guard_family(guards)
		if FAMILY.has(fam):
			return FAMILY[fam]
	if BY_TYPE.has(o["type"]):
		return BY_TYPE[o["type"]]
	return KIND.get(kind, "")


## Gathers what sounds on the land the viewer knows (MapView.invalidate calls it when the
## places or the fog change). Lairs are heard only in sight: their guards may have gone.
func refresh() -> void:
	_sources.clear()
	_cells.clear()
	var gs := map.gs
	if gs == null:
		return
	var explored: Dictionary = gs.player(map.viewer)["explored"]
	var seen := map.visible_now()
	for o in gs.data["objects"]:
		if not explored.has(o["pos"]):
			continue
		var id := sound_of(o)
		var lair := String(GameData.object_def(String(o["type"])).get("kind", "")) == "lair"
		if id == "" or (lair and not seen.has(o["pos"])):
			continue
		_sources.append({"id": id, "at": map.cell_center(o["pos"]), "db": float(LOUD.get(id, -3.0))})
	for t in gs.data["towns"]:
		if explored.has(t["pos"]):
			var id := "town_" + String(t.get("faction", ""))
			if LOUD.has(id):
				_sources.append({"id": id, "at": map.cell_center(t["pos"]), "db": float(LOUD[id])})
	for f in map._fires:
		_sources.append({"id": "fire", "at": f[0], "db": float(LOUD["fire"])})
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if explored.has(c):
				_cells.append([map.cell_center(c), String(BEDS.get(gs.terrain_at(c), ""))])
	_tick = 0.0


## True while the map is what the player hears: shown, and its music (or none) playing.
func live() -> bool:
	if map == null or map.gs == null or not map.is_visible_in_tree():
		return false
	var audio := get_node_or_null("/root/Audio")
	if audio == null:
		return true
	var music := String(audio.call("current_music"))
	return music == "" or music.begins_with("map_")


func _process(delta: float) -> void:
	var on := live()
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		listen(map._view if on else Rect2())
		_assign(on)
	for v: Dictionary in _voices:
		var p: AudioStreamPlayer2D = v["p"]
		if not p.playing:
			continue
		var target: float = v["target"] if on else SILENT
		var db: float = v["db"]
		db = move_toward(db, target, (RISE if target > db else FALL) * delta)
		v["db"] = db
		p.volume_db = db
		p.position = p.position.lerp(v["at"], 1.0 - exp(-delta * 3.0))
		if db <= SILENT + 0.5 and target <= SILENT:
			p.stop()
			v["id"] = ""
	if on:
		_calls(delta)
	else:
		# A call still ringing (a bell, a growl, thunder) fades out with the map, so it does not
		# carry over into a stronghold, a battle or the next player's turn.
		_thunder.clear()
		for q: AudioStreamPlayer2D in _shots:
			if q.playing:
				q.volume_db = move_toward(q.volume_db, SILENT, FALL * 2.0 * delta)
				if q.volume_db <= SILENT + 0.5:
					q.stop()


## How many one-off calls are ringing now.
func calls_playing() -> int:
	return _shots.filter(func(q: AudioStreamPlayer2D) -> bool: return q.playing).size()


## How strongly a sound `d` world pixels from the middle of the view is heard (0..1).
func _near(d: float, reach: float) -> float:
	return pow(clampf(1.0 - d / reach, 0.0, 1.0), SHAPE)


## The reach of hearing for a view: about half its diagonal, so the whole screen is heard and
## a zoomed-out view hears more, each place fainter.
static func reach_of(view: Rect2) -> float:
	return maxf(380.0, view.size.length() * 0.55)


## Works out what is heard from the middle of `view` into `heard` (an empty view hears nothing).
func listen(view: Rect2) -> void:
	looks += 1
	heard.clear()
	if view.size == Vector2.ZERO:
		return
	var mid := view.get_center()
	var reach := reach_of(view)
	var far := clampf(1.0 - (view.size.x - 1500.0) / 2500.0, 0.55, 1.0)   # zoomed far out, all of it fainter
	var power := {}
	var where := {}
	var best := {}
	for s: Dictionary in _sources:
		var g := _near(mid.distance_to(s["at"]), reach)
		if g <= 0.0:
			continue
		var id: String = s["id"]
		var w := g * g * db_to_linear(float(s["db"])) * far
		power[id] = float(power.get(id, 0.0)) + w
		where[id] = (where.get(id, Vector2.ZERO) as Vector2) + (s["at"] as Vector2) * w
		best[id] = maxf(float(best.get(id, 0.0)), w)
	# The land's beds: by the share of the heard land that is sludge, crag or ruin.
	var total := 0.0
	var share := {}
	for c: Array in _cells:
		var g := _near(mid.distance_to(c[0]), reach)
		if g <= 0.0:
			continue
		total += g
		if c[1] != "":
			share[c[1]] = float(share.get(c[1], 0.0)) + g
			where[c[1]] = (where.get(c[1], Vector2.ZERO) as Vector2) + (c[0] as Vector2) * g
	for id in share:
		var part := clampf(float(share[id]) / maxf(total, 0.001) * 1.8, 0.0, 1.0)
		power[id] = part * part * db_to_linear(float(LOUD[id])) * far
		where[id] = (where[id] as Vector2) / float(share[id])
		best[id] = power[id]
	var ids := power.keys()
	ids.sort_custom(func(a, b): return float(power[a]) > float(power[b]))
	for id: String in ids:
		# Several of one kind sound louder than one, but not without end.
		var db := minf(linear_to_db(float(power[id])) * 0.5, linear_to_db(float(best[id])) * 0.5 + 3.0)
		if db < -40.0:
			continue
		var at: Vector2 = where[id]
		if not id.begins_with("bed_"):
			at /= float(power[id])
		heard[id] = {"db": db, "at": at}


## Gives the loudest sounds a voice, fading out the ones no longer among them.
func _assign(on: bool) -> void:
	var want: Array = heard.keys().slice(0, VOICES) if on else []
	for v: Dictionary in _voices:
		if v["id"] != "" and not (v["id"] in want):
			v["target"] = SILENT
	for id: String in want:
		var v: Dictionary = {}
		for u: Dictionary in _voices:
			if u["id"] == id:
				v = u
		if v.is_empty():
			for u: Dictionary in _voices:
				if u["id"] == "" and not (u["p"] as AudioStreamPlayer2D).playing:
					v = u
					break
			if v.is_empty():
				continue
			var s := _stream(id, true)
			if s == null:
				continue
			var p: AudioStreamPlayer2D = v["p"]
			v["id"] = id
			v["db"] = SILENT
			p.stream = s
			p.volume_db = SILENT
			p.position = heard[id]["at"]
			p.play(randf() * maxf(0.0, s.get_length() - 0.5))
		v["target"] = float(heard[id]["db"])
		v["at"] = heard[id]["at"]


## The voices playing now: sound id -> its volume in dB.
func playing() -> Dictionary:
	var out := {}
	for v: Dictionary in _voices:
		if v["id"] != "":
			out[v["id"]] = v["db"]
	return out


# --- one-off calls -------------------------------------------------------------


func _calls(delta: float) -> void:
	var view: Rect2 = map._view
	var mid := view.get_center()
	# Crows call from the flocks crossing the view (each flock keeps its own time to call).
	for c: Dictionary in map._crows:
		var p: Vector2 = c["p"]
		if not view.grow(80.0).has_point(p):
			continue
		var t := float(c.get("call_t", randf_range(0.3, 2.0))) - delta
		if t <= 0.0:
			t = randf_range(2.5, 6.0)
			call_at("crow_%d" % randi_range(1, 3), p, -6.0)
		c["call_t"] = t
	# The carrion birds over the lairs in sight.
	_bird_t -= delta
	if _bird_t <= 0.0:
		_bird_t = randf_range(7.0, 15.0)
		var lairs: Array = []
		for g: Dictionary in map._life._shown_guards:
			if g["lair"] and g["in_sight"] and view.has_point(g["over"]):
				lairs.append(g["over"])
		if not lairs.is_empty():
			call_at("crow_%d" % randi_range(1, 3), lairs.pick_random(), -10.0)
	# Guards that rear up growl, if they are beasts.
	for o: Dictionary in map._life.reared:
		var at := map.cell_center(o["pos"])
		var fam := GameState.guard_family(o.get("guards", []))
		if fam in GROWLERS and view.grow(60.0).has_point(at) and randf() < 0.7:
			call_at("growl_%d" % randi_range(1, 4), at, -4.0)
	map._life.reared.clear()
	# Now and then a bell tolls at a shrine that is heard.
	_bell_t -= delta
	if _bell_t <= 0.0:
		_bell_t = randf_range(24.0, 48.0)
		for id in ["holy", "town_sororitas"]:
			if heard.has(id) and float(heard[id]["db"]) > -20.0:
				call_at("bell_%d" % randi_range(1, 2), heard[id]["at"], -6.0)
				break
	# Thunder rolls in a second or two after a flash.
	var flash: float = map._ambience.flash
	if flash > 0.9 and _flash_was < 0.5:
		_thunder.append(randf_range(0.7, 2.4))
	_flash_was = flash
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i] = float(_thunder[i]) - delta
		if float(_thunder[i]) <= 0.0:
			_thunder.remove_at(i)
			call_at("thunder_%d" % randi_range(1, 2), mid + Vector2(randf_range(-0.4, 0.4) * view.size.x, -view.size.y), -5.0)


## Plays a one-off call at `at`, fainter with distance from the middle of the view.
func call_at(id: String, at: Vector2, db: float) -> bool:
	var view: Rect2 = map._view
	var g := 1.0 if id.begins_with("thunder") else _near(view.get_center().distance_to(at), reach_of(view) * 1.3)
	if g <= 0.0:
		return false
	var s := _stream(id, false)
	if s == null:
		return false
	var p: AudioStreamPlayer2D = null
	for q: AudioStreamPlayer2D in _shots:
		if not q.playing:
			p = q
			break
	if p == null:
		return false
	p.stream = s
	p.position = at
	p.volume_db = db + linear_to_db(g)
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()
	calls_made.append(id)
	if calls_made.size() > 20:
		calls_made.pop_front()
	return true
