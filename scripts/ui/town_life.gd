class_name TownLife
extends RefCounted
## The life of a stronghold town (decision 0024), over TownScene's pictures, the way Heroes 4
## keeps its towns moving:
##   - every lit window, stained glass, forge and fire in the keep painting and the buildings
##     glows and flickers (glow_pass.gdshader on each piece, glow_material());
##   - the garrison is about: sentries stand by the braziers at the gate, and squads of the units
##     the stronghold musters walk its streets between the gate, the keep and every building that
##     stands, along the lanes between neighbours, going in at the doors (their figures cut from
##     Saša's paintings, animated by FigureRig, drawn among the buildings far to near);
##   - (decision 0054) troops ready to muster wait in drilling bands before their dwelling, a
##     patrol marches round the yard, the machines the town raises roll down the main road and
##     jump troops leap over the roofs; the paving, lamps and camps are TownFabric's;
##   - banners in the faction's colour stream from the wall towers; the braziers at the gate burn;
##     the keep's fires glow and throw embers, its chimneys and pyres smoke;
##   - servo-skulls drift round the keep of an Imperial town;
##   - the sky is never still: gunships (an Ork jet, a Chaos drake) cross it, searchlights sweep it
##     from the Imperial walls, Ork tracer fire and flak climb into it, a warp rift pulses over a
##     Chaos town, far guns flash beyond the hills, lightning strikes now and then;
##   - ash drifts down on the wind.
## Banners fly the colours of whoever holds the stronghold (its owner's faction, plain and dark for a
## neutral garrison): on the wall towers and on two standards by the gate braziers. When a
## stronghold falls (decision 0037) the old banners strain, tear loose and fall burning, and the
## taker's are hoisted and unfurl (fall()); a host can march in from the gate and up the main road
## to the keep, standards held high, the garrison lining the road and cheering (parade()).
## Everything stands in the town's world (metres; camera at (0, 0, 24) looking along +Y, pitched
## 12.5 degrees down, a 30 mm lens: tools/town/scene.py) and is projected onto the 1600 x 900
## screen with the same camera the buildings were rendered with, so a walker is the right size
## wherever it stands and passes behind the buildings in front of it.

const FOCAL := 1333.3333   # 30 mm lens, 36 mm sensor, 1600 px wide
const CAM_Z := 24.0
const PITCH := 0.21816616  # 12.5 degrees below level
## The town is drawn bigger than life (BUILDING_SCALE in tools/town/layout.py), and its people
## bigger still, as town screens draw them, so a squad reads at a glance.
const SCALE := 1.6
## A battle model's picture (a group of three, the back ones standing higher) is this much
## taller than one figure of the cut-outs.
const MODEL_H := 1.6
const SIZE := Vector2(1600, 900)

## Each faction's light and air. "tint" is the dusk light on a walker's painting, "light" the
## colour the windows' glow takes, "craft" what crosses the sky.
const LOOK := {
	"sororitas": {"tint": Color(0.94, 0.86, 0.78), "light": Color(1.0, 0.88, 0.66), "ash": Color(0.78, 0.73, 0.68, 0.7), "flash": Color(1.0, 0.72, 0.42),
		"craft": "gunship", "craft_col": Color(0.2, 0.15, 0.14), "beam": Color(1.0, 0.9, 0.72), "skulls": true, "glow": 0.8, "rim": Color(0.1, 0.06, 0.04, 0.55)},
	"space_marines": {"tint": Color(0.84, 0.88, 0.96), "light": Color(1.0, 0.94, 0.84), "ash": Color(0.8, 0.82, 0.86, 0.7), "flash": Color(0.85, 0.9, 1.0),
		"craft": "gunship", "craft_col": Color(0.1, 0.13, 0.2), "beam": Color(0.85, 0.92, 1.0), "skulls": true, "glow": 0.95, "rim": Color(0.05, 0.06, 0.1, 0.6)},
	"orks": {"tint": Color(1.0, 0.93, 0.86), "light": Color(1.0, 0.82, 0.55), "ash": Color(0.32, 0.29, 0.26, 0.75), "flash": Color(1.0, 0.66, 0.3),
		"craft": "jet", "craft_col": Color(0.28, 0.1, 0.07), "tracers": true, "glow": 0.8, "rim": Color(0.08, 0.05, 0.03, 0.55)},
	"chaos": {"tint": Color(1.0, 0.86, 0.82), "light": Color(1.0, 0.62, 0.48), "ash": Color(0.3, 0.26, 0.26, 0.75), "flash": Color(1.0, 0.35, 0.3),
		"craft": "drake", "craft_col": Color(0.1, 0.04, 0.05), "rift": true, "glow": 0.85, "rim": Color(0.06, 0.02, 0.02, 0.6)},
}

## Where fire burns and smoke rises on Saša's keep paintings, [x, y] in 0..1 of the painting
## (picked by eye on assets/art/strongholds/<faction>.webp; the windows glow by themselves).
const KEEP := {
	"sororitas": {"fires": [[0.137, 0.3], [0.847, 0.494], [0.556, 0.55]], "smoke": [[0.137, 0.285], [0.847, 0.48]]},
	"space_marines": {"fires": [[0.337, 0.472], [0.481, 0.49], [0.423, 0.752], [0.628, 0.41], [0.59, 0.405]], "smoke": [[0.818, 0.235], [0.857, 0.262]],
		"lamps": [[0.745, 0.414, 0.0], [0.224, 0.297, PI]]},
	"orks": {"fires": [[0.716, 0.095], [0.332, 0.52], [0.293, 0.547], [0.208, 0.5]], "smoke": [[0.293, 0.22], [0.716, 0.08], [0.332, 0.5]]},
	"chaos": {"fires": [[0.265, 0.75], [0.517, 0.8], [0.293, 0.205], [0.77, 0.32]], "smoke": [[0.293, 0.19]]},
}

## The wall towers (tools/town/models_sororitas.py _curtain), and how high each faction's roof
## rises (the banner pole stands on its tip).
const TOWERS := [Vector2(-110, 150), Vector2(-70, 158), Vector2(-28, 162), Vector2(28, 162), Vector2(70, 158), Vector2(110, 150)]
const TOWER_TOP := {"sororitas": 24.6, "space_marines": 16.1, "orks": 23.0, "chaos": 23.5}

## The braziers along the road at the gate (make_town.py _foreground): where their flames burn.
const GATE_FIRES := {
	"sororitas": [Vector3(-4.2, 53, 3.9), Vector3(4.2, 53, 3.9), Vector3(-4.2, 60, 3.9), Vector3(4.2, 60, 3.9)],
	"space_marines": [Vector3(-4.2, 53, 3.9), Vector3(4.2, 53, 3.9), Vector3(-4.2, 60, 3.9), Vector3(4.2, 60, 3.9)],
	"orks": [Vector3(-4.2, 53, 4.2), Vector3(4.2, 53, 4.2), Vector3(-4.2, 60, 4.2), Vector3(4.2, 60, 4.2)],
	"chaos": [Vector3(-5.1, 53, 1.65), Vector3(5.1, 53, 1.65), Vector3(-5.1, 60, 1.65), Vector3(5.1, 60, 1.65)],
}

## The roads (make_town.py): the main road runs from the gate (y 53, the screen's foot) to the
## keep's rock; each plot's road joins it. [where the walker goes in, where its road meets
## the main road]. A walker walks from one place to another along these.
const SPINE_X := 0.0
const GATE := Vector2(0, 50)
const KEEP_FOOT := Vector2(0, 106)   # the foot of the keep's rock, where walkers go up into it
const DOORS := {
	"dwelling_1": [Vector2(-32.5, 68.0), Vector2(-6, 72)],
	"dwelling_2": [Vector2(-12.0, 57.0), Vector2(-1, 56)],
	"dwelling_3": [Vector2(12.0, 56.5), Vector2(1, 56)],
	"dwelling_4": [Vector2(36.0, 75.0), Vector2(6, 74)],
	"power_hall": [Vector2(-32.5, 102.5), Vector2(-18, 99)],
	"treasury": [Vector2(31.0, 121.0), Vector2(17, 111)],
	"relic_vault": [Vector2(28.0, 79.0), Vector2(3, 82)],
}
## Troops ready to muster (decision 0054) wait before their dwelling's door, a band more for every
## CROWD_PER of them, up to four bands, on these spots (metres), clear of the garrison's and the
## visiting army's places and of the gate's standards.
const CROWD_SPOTS := {
	"dwelling_1": [Vector2(-29.6, 66.4), Vector2(-32.2, 65.0), Vector2(-27.0, 67.8), Vector2(-34.8, 65.9)],
	"dwelling_2": [Vector2(-9.7, 59.4), Vector2(-12.3, 59.9), Vector2(-14.7, 59.1), Vector2(-11.0, 57.6)],
	"dwelling_3": [Vector2(9.7, 59.2), Vector2(12.2, 59.7), Vector2(14.6, 58.9), Vector2(11.0, 57.4)],
	"dwelling_4": [Vector2(32.3, 72.6), Vector2(29.9, 73.8), Vector2(34.4, 70.9), Vector2(27.9, 72.3)],
}
const CROWD_PER := 8
## Now and then a patrol of the first troops marches in step from the gate round the yard and back
## (PATROL_N bands in file, PATROL_GAP metres apart), a machine of the stronghold's rolls down the
## main road from its dwelling to the gate, and jump troops leap from one door to another over
## the roofs (seconds between them; a machine or a leap only when their dwelling stands).
const PATROL_EVERY := Vector2(32.0, 55.0)
const PATROL_N := 4
const PATROL_GAP := 2.7
const PATROL_PATH := [Vector2(0.8, 47.0), Vector2(0.8, 88.0), Vector2(-9.0, 95.0), Vector2(0.0, 101.5), Vector2(9.0, 95.0), Vector2(-0.8, 88.0), Vector2(-0.8, 47.0)]
const MACHINE_EVERY := Vector2(40.0, 70.0)
const MACHINE_H := 6.2
const LEAP_EVERY := Vector2(14.0, 26.0)
const LEAP_PEAK := 11.0
## Units with jump packs, and machines that roll the roads instead of walking them.
const JUMPERS := ["seraphim", "assault_intercessors", "stormboyz", "raptors"]
const MACHINES := ["exorcist", "paragon_warsuits", "dreadnought", "land_raider", "deff_dread", "killa_kans", "helbrute", "defiler"]
## How tall a walker stands, in metres, before SCALE.
const HEIGHT := {"sororitas": 1.85, "space_marines": 2.2, "orks": 2.05, "chaos": 2.15}
## Paintings that read as a block when small, and machines: they do not walk the town.
const NO_WALK := ["celestian_sacresants", "paragon_warsuits", "exorcist", "killa_kans", "helbrute", "defiler", "deff_dread", "dreadnought", "land_raider"]
const HEIGHT_OF := {"gretchin": 1.2, "cultists": 1.8, "nobz": 2.3, "meganobz": 2.5, "terminators": 2.5, "possessed": 2.5,
	"novitiates": 1.75, "scouts": 1.95, "chosen": 2.25, "paragon_warsuits": 3.0}

## The standards by the gate braziers (left, right): where they stand, and their pole and cloth
## in metres. They fly whoever holds the town, walls or no walls.
const STANDARDS := [Vector2(-8.2, 53.5), Vector2(8.2, 53.5)]
const STANDARD_POLE := 6.2
const STANDARD_CLOTH := Vector2(3.8, 2.3)
## Banners by index: the wall towers 0..5, then the gate standards 6 and 7.
const GATE_FLAG := 6
## A stronghold falls (decision 0037): its banners strain for TUG seconds, then tear loose one
## pole after another (the gate's first), fall burning for FALL seconds; once all are down the
## taker's are hoisted, one after another, and unfurl.
const TUG := 0.9
const POLE_GAP := 0.2
const FALL := 1.7
const HOIST_PAUSE := 0.8
const HOIST := 1.0
const UNFURL := 0.6
## A neutral garrison's banner: dark and plain.
const NEUTRAL_BANNER := Color(0.25, 0.23, 0.21)
## A host marching in (parade()): its pace in metres a second, how far apart its ranks march, and
## how much taller than the walkers its figures are drawn, so a host reads as one.
const MARCH_SPEED := 3.4
const RANK_GAP := 4.3
const HOST_SCALE := 1.25
## Marching in: where it comes from (off the screen's foot, to the left, so the host is seen
## striding in at the gate) and where its leader halts, before the keep. Marching out: how far down
## the road from the keep its leader has come when the scene opens, and where it halts, between the
## gate's braziers.
const MARCH_FROM := Vector2(-13.0, 30.0)
const HALT_IN := 84.0
const OUT_START := 11.0
const HALT_OUT := 56.5

static var _glow_mats := {}

var scene: TownScene
var faction := ""
var look := {}
var fx: FxLayer
var sky: SkyLayer
var sky_light: SkyLight
var keep_light: KeepLight
var banners: Banners
var beams: Beams
var walkers: Array = []     # Walker nodes on the stage
var skulls: Array = []      # Skull nodes on the stage
var units: Array = []       # unit ids the garrison is drawn from
var _doors: Array = []      # DOORS keys whose building stands
var _door_units := {}       # door -> unit id its building musters
var _t := 0.0
var _spawn_t := 0.0
var _ash_t := 0.0
var _smoke_t := 0.0
var _ember_t := 0.0
var _craft_t := 6.0
var _flash_t := 3.0
var _bolt_t := 14.0
var _tracer_t := 2.0
var _crafts: Array = []     # {kind, p, v, t, w}
var _flashes: Array = []    # {p, t, life, r, col}
var _bolts: Array = []      # {pts, t, life, col}
var _tracers: Array = []    # {p, v, t, life}
var sky_flash := 0.0
## The faction whose banners fly ("neutral" for a garrison nobody leads); the town's own unless set.
var flag := ""
## While a stronghold falls: the banners coming down, and the seconds since they began to.
var old_flag := ""
var fall_t := -1.0
var _poles := 8             # banners at the fall's start (the standards, and the towers if walls stand)
var _tops := {}             # banner index -> where its pole's top was last drawn (stage coordinates)
var _falling_at := {}       # banner index -> where its torn cloth was last drawn
## A host marching or standing in review: no one else walks the roads then.
var pageant := false
var marchers: Array = []    # Marcher nodes on the stage
var standards: Array = []   # the gate's Standard nodes
## The paving, streets, lamps and garlands that join the buildings (decision 0054).
var fabric: TownFabric
## Troops ready to muster: unit id -> how many (TownMuster.set_troops passes it on), and the bands
## waiting before each dwelling's door.
var stock := {}
var crowds := {}            # door -> Array of Walker
var _here := {}             # door -> the building standing there
var _patrol_t := 12.0
var _machine_t := 20.0
var _leap_t := 6.0


## The glow pass for a faction's town: how its windows and fires light up (decision 0024).
static func glow_material(faction_id: String) -> ShaderMaterial:
	if _glow_mats.has(faction_id):
		return _glow_mats[faction_id]
	var lk: Dictionary = LOOK.get(faction_id, LOOK["sororitas"])
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/ui/glow_pass.gdshader")
	m.set_shader_parameter("strength", float(lk.get("glow", 1.0)))
	m.set_shader_parameter("halo", 1.0)
	m.set_shader_parameter("radius_px", 6.0)
	m.set_shader_parameter("tint", lk["light"])
	_glow_mats[faction_id] = m
	return m


## A point of the town's world (metres) on the screen: (x, y, how far in front of the camera).
static func project(p: Vector3) -> Vector3:
	var c := cos(PITCH)
	var s := sin(PITCH)
	var d := p.y * c + (CAM_Z - p.z) * s
	d = maxf(d, 1.0)
	return Vector3(800.0 + FOCAL * p.x / d, 450.0 - FOCAL * (p.y * s + (p.z - CAM_Z) * c) / d, d)


static func to_screen(p: Vector3) -> Vector2:
	var q := project(p)
	return Vector2(q.x, q.y)


## Screen pixels a metre measures at a point.
static func ppm(p: Vector3) -> float:
	return FOCAL / project(p).z


## Draw order of a point: minus its distance from the camera, as the town layout's "z".
static func depth_of(p: Vector3) -> float:
	return -Vector3(p.x, p.y, p.z - CAM_Z).length()


## The sky's layers go in before the stage, so the ground and the walls stand in front of them.
func make_sky(s: TownScene) -> void:
	scene = s
	faction = s.faction
	look = LOOK.get(faction, LOOK["sororitas"])
	if flag == "":
		flag = faction
	sky = SkyLayer.new()
	sky.life = self
	s.add_child(sky)
	sky_light = SkyLight.new()
	sky_light.life = self
	sky_light.material = _additive()
	s.add_child(sky_light)


func setup(s: TownScene, built: Array) -> void:
	scene = s
	fx = FxLayer.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.wind = Vector2(16.0, 0.0)
	s.add_child(fx)
	fabric = TownFabric.new(s, self)
	keep_light = KeepLight.new()
	keep_light.life = self
	keep_light.material = _additive()
	s.piece_node("keep").add_child(keep_light)
	if look.get("beam") != null:
		beams = Beams.new()
		beams.life = self
		beams.depth = -9998.0
		beams.material = _additive()
		s._stage.add_child(beams)
	if look.get("skulls", false):
		for i in 2:
			var k := Skull.new()
			k.life = self
			k.phase = i * PI + randf() * 0.6
			s._stage.add_child(k)
			skulls.append(k)
	# Shafts of the low sun across the town, over everything but the bars (decision 0026).
	var shafts := Shafts.new()
	shafts.col = look["light"]
	shafts.material = _additive()
	s.add_child(shafts)
	s.move_child(shafts, s._front.get_index() + 1)
	for i in STANDARDS.size():
		var st := Standard.new()
		st.life = self
		st.index = GATE_FLAG + i
		st.at = STANDARDS[i]
		st.depth = depth_of(Vector3(st.at.x, st.at.y, 0.0))
		s._stage.add_child(st)
		standards.append(st)
	for p: Vector3 in GATE_FIRES.get(faction, []):
		var sheet := String(TownScene.FX.get(faction, TownScene.FX["sororitas"])["flame"])
		var f := FxSheet.new()
		f.position = to_screen(p)
		f.px_scale = clampf(ppm(p) * 0.05, 0.3, 1.1)
		s.piece_node("base").add_child(f)
		f.play(sheet, true, true)


## The stronghold's buildings changed: who walks its roads, and the banners on its walls.
func set_built(built: Array) -> void:
	if fabric != null:
		fabric.set_built(built)
	_here.clear()
	_doors.clear()
	_door_units.clear()
	units.clear()
	for door: String in DOORS:
		var here := ""
		for bid: String in built:
			if bid == door or bid.begins_with(door + "_") or (door.begins_with("dwelling") and bid == door + "b"):
				here = bid
		if here == "":
			continue
		_here[door] = here
		_doors.append(door)
		var us := GameData.dwelling_units(faction, here) if GameData.building(here).get("tier", 0) > 0 else []
		for u: String in us:
			if _walks(u):
				_door_units[door] = u
				units.append(u)
	# The garrison's first troops are always about, built or not.
	var first: Array = GameData.factions.get(faction, {}).get("units", [])
	if not first.is_empty() and _walks(String(first[0])) and not units.has(first[0]):
		units.append(String(first[0]))
	var walls := scene.piece_node("walls")
	if built.has("walls") and walls != scene._stage and banners == null:
		banners = Banners.new()
		banners.life = self
		walls.add_child(banners)
	elif not built.has("walls") and banners != null:
		banners.queue_free()
		banners = null
	if walkers.is_empty():
		_muster()
	_crowd()


## Whether a unit's figure can walk the town: it has a battle model or a cut-out to draw and
## is not a machine.
func _walks(unit_id: String) -> bool:
	var u: Dictionary = GameData.units.get(unit_id, {})
	return not u.is_empty() and int(u.get("tier", 1)) <= 3 and (not Art.figure(unit_id).is_empty() or Art.cutout(unit_id) != null) and not unit_id in NO_WALK


## Sentries at the gate's braziers, and a few bands already on their way.
func _muster() -> void:
	if units.is_empty():
		return
	var first: Array = GameData.factions.get(faction, {}).get("units", [])
	var u := String(first[0]) if not first.is_empty() and units.has(first[0]) else String(units[0])
	for p in [Vector2(-6.6, 61.0), Vector2(6.6, 61.0)]:
		var w := _walker(u)
		if w == null:
			return
		w.at = p
		w.sentry = true
		w.tok.face = 1.0 if p.x < 0.0 else -1.0
		w.turn_t = randf_range(4.0, 12.0)
	for i in _bands():
		_send(true)


## How many bands walk the town at once: more as it grows.
func _bands() -> int:
	return clampi(1 + _doors.size() / 2, 1, 5)


## A new walker: from one place to another, mid-way when `midway` (the town was just opened).
func _send(midway := false) -> void:
	var places: Array = ["gate", "gate", "keep"] + _doors
	var a := String(places[randi() % places.size()])
	var b := a
	for i in 6:
		b = String(places[randi() % places.size()])
		if b != a:
			break
	if a == b:
		return
	var u := String(_door_units.get(b, _door_units.get(a, units[randi() % units.size()] if not units.is_empty() else "")))
	if u == "":
		return
	var w := _walker(u)
	if w == null:
		return
	w.path = _route(a, b)
	w.at = w.path[0]
	w.path.remove_at(0)
	w.fade = 0.0
	if midway:
		# Somewhere along the way already, standing in the town.
		var hops := randi() % maxi(1, w.path.size())
		for i in hops:
			w.at = w.path[0]
			w.path.remove_at(0)
		w.fade = 1.0
	# A painting of one model walks as a squad in file, two or three a few paces apart; a
	# painting of a squad walks as it is.
	var n := randi_range(2, 3) if Art.figure(u).is_empty() and int(Art.cutout_row(u).get("squad", 1)) > 1 else 1
	for i in range(1, n):
		var f := _walker(u)
		if f == null:
			break
		f.path = w.path.duplicate()
		f.lead = w
		f.gap = 2.2 * i
		f.at = w.at + (w.at - (w.path[0] if not w.path.is_empty() else w.at)).normalized() * f.gap
		f.fade = w.fade


## One walker of unit `u`: its battle model (a pose sheet paints a group of three, which walks
## as one band, a little taller than one man), else the figure cut out of its painting.
func _walker(u: String) -> Walker:
	var rig: FigureRig = null
	var k := SCALE
	var fig := Art.figure(u)
	if not fig.is_empty():
		rig = FigureRig.from_sheet(fig, 1, Art.figure_masks(u))
		k *= MODEL_H
	elif Art.cutout(u) != null:
		var row := Art.cutout_row(u)
		rig = FigureRig.from_cutout(Art.cutout(u), Art.cutout_mask(u), float(row.get("face", 1)), 1)
	if rig == null:
		return null
	var w := Walker.new()
	w.life = self
	w.rig = rig
	w.tok = LifeToken.new()
	w.height = float(HEIGHT_OF.get(u, HEIGHT.get(faction, 2.0))) * k
	w.speed = randf_range(1.15, 1.5) * (0.85 if w.height > 2.6 * k else 1.0)
	w.stride_ph = randf() * TAU
	w.modulate = look["tint"]
	scene._stage.add_child(w)
	walkers.append(w)
	return w


## The road from one place to another: up its own road to the main road, along it, and down
## the other's road.
func _route(a: String, b: String) -> Array:
	for pair: Array in TownFabric.LANES:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			# Neighbours: along the lane between their doors.
			return [DOORS[a][0], DOORS[b][0]]
	var pts: Array = []
	var ya := _join_y(a)
	var yb := _join_y(b)
	if a == "gate":
		pts.append(GATE)
	elif a == "keep":
		pts.append(KEEP_FOOT)
	else:
		pts.append(DOORS[a][0])
		pts.append(DOORS[a][1])
	pts.append(Vector2(SPINE_X + randf_range(-1.2, 1.2), ya))
	pts.append(Vector2(SPINE_X + randf_range(-1.2, 1.2), yb))
	if b == "gate":
		pts.append(GATE)
	elif b == "keep":
		pts.append(KEEP_FOOT)
	else:
		pts.append(DOORS[b][1])
		pts.append(DOORS[b][0])
	return pts


func _join_y(place: String) -> float:
	if place == "gate":
		return GATE.y
	if place == "keep":
		return KEEP_FOOT.y
	return (DOORS[place][1] as Vector2).y


## The stronghold's troops ready to muster changed (unit id -> how many): the bands waiting before
## their dwellings grow or thin.
func set_stock(available: Dictionary) -> void:
	stock = available.duplicate()
	_crowd()


## How many bands wait before a door: none when nothing is ready, then one, and one more for every
## CROWD_PER more, up to the spots there are; and which troop they are.
func crowd_at(door: String) -> Array:
	var here := String(_here.get(door, ""))
	if here == "" or not CROWD_SPOTS.has(door) or int(GameData.building(here).get("tier", 0)) <= 0:
		return ["", 0]
	for u: String in GameData.dwelling_units(faction, here):
		var n := int(stock.get(u, 0))
		if n > 0 and _walks(u):
			return [u, clampi(1 + (n - 1) / CROWD_PER, 1, (CROWD_SPOTS[door] as Array).size())]
	return ["", 0]


func _crowd() -> void:
	if scene == null or scene._stage == null:
		return
	for door: String in CROWD_SPOTS:
		var want := crowd_at(door)
		var have: Array = crowds.get(door, []).filter(func(w): return is_instance_valid(w) and not w.leaving)
		# A different troop (the other dwelling of the tier) sends the old band away.
		if not have.is_empty() and have[0].unit != want[0]:
			for w: Walker in have:
				w.leaving = true
			have = []
		while have.size() > int(want[1]):
			var w: Walker = have.pop_back()
			# Mustered: they march off down the road to the gate.
			w.sentry = false
			w.path = [Vector2(signf(w.at.x) * 3.2, w.at.y - 1.0), GATE]
		var spots: Array = CROWD_SPOTS[door]
		for i in range(have.size(), int(want[1])):
			var w := _walker(String(want[0]))
			if w == null:
				break
			w.unit = String(want[0])
			w.at = spots[i]
			w.sentry = true
			w.drill = true
			w.turn_t = randf_range(6.0, 16.0)
			w.tok.face = -signf(w.at.x)
			w.fade = 0.0 if crowds.has(door) else 1.0
			have.append(w)
		crowds[door] = have


## A patrol, a machine and jump troops, each in its own time.
func _happenings(delta: float) -> void:
	_patrol_t -= delta
	if _patrol_t <= 0.0:
		_patrol_t = randf_range(PATROL_EVERY.x, PATROL_EVERY.y)
		_patrol()
	_machine_t -= delta
	if _machine_t <= 0.0:
		_machine_t = randf_range(MACHINE_EVERY.x, MACHINE_EVERY.y)
		_machine()
	_leap_t -= delta
	if _leap_t <= 0.0:
		_leap_t = randf_range(LEAP_EVERY.x, LEAP_EVERY.y)
		_leap()


## The first troops of the garrison march in step from the gate, round the yard and back out.
func _patrol() -> void:
	var first: Array = GameData.factions.get(faction, {}).get("units", [])
	var u := ""
	for c in first.slice(0, 2):
		if _walks(String(c)) and not Art.figure(String(c)).is_empty():
			u = String(c)
			break
	if u == "":
		return
	var lead: Walker = null
	for i in PATROL_N:
		var w := _walker(u)
		if w == null:
			return
		w.unit = u
		w.path = PATROL_PATH.duplicate()
		w.at = PATROL_PATH[0] - Vector2(0.0, PATROL_GAP * i)
		w.speed = 1.55
		w.stride_ph = 0.0
		w.fade = 0.0
		w.patrol = true
		if lead != null:
			w.lead = lead
			w.gap = PATROL_GAP
		lead = w


## The machines this stronghold musters (a Dreadnought, a Defiler, a Deff Dread...).
func machines() -> Array:
	var out: Array = []
	for door: String in _here:
		for u: String in GameData.dwelling_units(faction, String(_here[door])):
			if u in MACHINES and not Art.figure(u).is_empty():
				out.append([u, door])
	return out


## One of them comes out of its dwelling and rolls down the main road to the gate, raising dust.
func _machine() -> void:
	var ms := machines()
	if ms.is_empty():
		return
	var pick: Array = ms[randi() % ms.size()]
	var u := String(pick[0])
	var door := String(pick[1])
	var rig := FigureRig.from_sheet(Art.figure(u), 1, Art.figure_masks(u))
	var w := Walker.new()
	w.life = self
	w.rig = rig
	w.tok = LifeToken.new()
	w.tok.big = true
	w.unit = u
	w.machine = true
	w.height = MACHINE_H
	w.speed = 1.05
	w.modulate = look["tint"]
	w.path = _route(door, "gate")
	w.at = w.path[0]
	w.path.remove_at(0)
	w.fade = 0.0
	scene._stage.add_child(w)
	walkers.append(w)


## Jump troops leap from one door to another (or from the keep's foot), jets burning, over the
## roofs, and land in a puff of dust.
func _leap() -> void:
	var u := ""
	var from := ""
	for door: String in _here:
		for c: String in GameData.dwelling_units(faction, String(_here[door])):
			if c in JUMPERS and (not Art.figure(c).is_empty() or Art.cutout(c) != null):
				u = c
				from = door
	if u == "":
		return
	var places: Array = _doors.filter(func(d): return d != from) + ["keep"]
	var to := String(places[randi() % places.size()])
	var a: Vector2 = DOORS[from][0]
	var b: Vector2 = KEEP_FOOT if to == "keep" else DOORS[to][0]
	if randf() < 0.5:
		var swap := a
		a = b
		b = swap
	var w := _walker(u)
	if w == null:
		return
	w.unit = u
	w.at = a
	w.path = [b]
	w.speed = 7.5
	w.leap_from = a
	w.leap_len = a.distance_to(b)
	w.fade = 0.0


static func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


## Where a point of the keep painting (0..1) is on the screen.
func keep_point(uv: Array) -> Vector2:
	var r := scene.keep_rect()
	return r.position + Vector2(float(uv[0]), float(uv[1])) * r.size


func update(delta: float) -> void:
	_t += delta
	for w: Walker in walkers.duplicate():
		w.step(delta)
	walkers = walkers.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())
	var going := walkers.filter(func(w): return not w.sentry and w.lead == null).size()
	_spawn_t -= delta
	if _spawn_t <= 0.0 and going < _bands() and not units.is_empty() and not pageant:
		_spawn_t = randf_range(2.5, 6.0)
		_send()
	if not pageant:
		_happenings(delta)
	if fabric != null:
		fabric.update(delta)
	for m: Marcher in marchers:
		m.step(delta)
	if fall_t >= 0.0:
		_fall_step(delta)
	for st: Standard in standards:
		st.queue_redraw()
	for k: Skull in skulls:
		k.step(delta)
	scene.sort_stage()
	_air(delta)
	_sky_life(delta)
	sky.queue_redraw()
	sky_light.queue_redraw()
	keep_light.queue_redraw()
	if banners != null:
		banners.queue_redraw()
	if beams != null:
		beams.queue_redraw()


## Ash on the wind, smoke from the keep, embers from its fires.
func _air(delta: float) -> void:
	fx.wind = Vector2(15.0 + 6.0 * sin(_t * 0.13), 2.0 * sin(_t * 0.07))
	_ash_t -= delta
	while _ash_t <= 0.0:
		_ash_t += 0.09
		var p := Vector2(randf_range(-40.0, SIZE.x), randf_range(-20.0, SIZE.y * 0.8))
		if randf() < 0.08:
			fx.drift(p, Color(1.0, 0.52, 0.18))
		else:
			var c: Color = look["ash"]
			fx.flake(p, Color(c, c.a * randf_range(0.6, 1.0)), randf_range(1.3, 2.4))
	var keep: Dictionary = KEEP.get(faction, {})
	_smoke_t -= delta
	if _smoke_t <= 0.0:
		_smoke_t = 0.16
		var smokes: Array = keep.get("smoke", [])
		if not smokes.is_empty():
			var at := keep_point(smokes[randi() % smokes.size()])
			var g := randf_range(0.18, 0.3) if faction in ["orks", "chaos"] else randf_range(0.34, 0.48)
			fx.plume(at, randf_range(0.8, 1.2), Color(g, g * 0.95, g * 0.92, 0.32))
	_ember_t -= delta
	if _ember_t <= 0.0:
		_ember_t = randf_range(0.06, 0.18)
		var fires: Array = keep.get("fires", [])
		if not fires.is_empty():
			fx.drift(keep_point(fires[randi() % fires.size()]) + Vector2(randf_range(-3, 3), -4.0))
		var gate: Array = GATE_FIRES.get(faction, [])
		if not gate.is_empty() and randf() < 0.5:
			fx.drift(to_screen(gate[randi() % gate.size()]) + Vector2(0, -6.0))


## Gunships and far guns, lightning and tracer fire.
func _sky_life(delta: float) -> void:
	_craft_t -= delta
	if _craft_t <= 0.0:
		_craft_t = randf_range(16.0, 30.0)
		var dir := 1.0 if randf() < 0.5 else -1.0
		var kind := String(look["craft"])
		var spd := randf_range(70.0, 95.0) if kind == "jet" else randf_range(34.0, 48.0)
		_crafts.append({"kind": kind, "p": Vector2(-120.0 if dir > 0.0 else SIZE.x + 120.0, randf_range(78.0, 118.0)),
			"v": Vector2(dir * spd, randf_range(-3.0, 3.0)), "t": 0.0, "w": randf_range(0.8, 1.15)})
	for c: Dictionary in _crafts:
		c["t"] = float(c["t"]) + delta
		c["p"] = (c["p"] as Vector2) + (c["v"] as Vector2) * delta
		if c["kind"] == "jet" and randf() < delta * 10.0:
			fx.plume(c["p"] - (c["v"] as Vector2).normalized() * 22.0, 0.5, Color(0.12, 0.1, 0.09, 0.4))
	_crafts = _crafts.filter(func(c): return (c["p"] as Vector2).x > -200.0 and (c["p"] as Vector2).x < SIZE.x + 200.0)
	# Far guns: a flash beyond the hills, now one, now a salvo.
	_flash_t -= delta
	if _flash_t <= 0.0:
		_flash_t = randf_range(2.5, 7.0)
		var x := randf_range(60.0, SIZE.x - 60.0)
		for i in (1 if randf() < 0.6 else randi_range(3, 5)):
			_flashes.append({"p": Vector2(x + randf_range(-70.0, 70.0), randf_range(150.0, 175.0)), "t": -i * randf_range(0.12, 0.3),
				"life": randf_range(0.5, 0.9), "r": randf_range(40.0, 80.0), "col": look["flash"]})
	for f: Dictionary in _flashes:
		f["t"] = float(f["t"]) + delta
	_flashes = _flashes.filter(func(f): return float(f["t"]) < float(f["life"]))
	# Lightning: red warp storms over Chaos, pale far strokes elsewhere.
	_bolt_t -= delta
	if _bolt_t <= 0.0:
		_bolt_t = randf_range(6.0, 12.0) if look.get("rift", false) else randf_range(18.0, 34.0)
		var col := Color(1.0, 0.4, 0.55) if look.get("rift", false) else Color(0.75, 0.82, 1.0)
		var a := Vector2(randf_range(100.0, SIZE.x - 100.0), 40.0)
		var b := a + Vector2(randf_range(-160.0, 160.0), randf_range(120.0, 150.0))
		_bolts.append({"pts": _jag(a, b, 7, 26.0), "t": 0.0, "life": 0.45, "col": col})
		sky_flash = 1.0
	for b: Dictionary in _bolts:
		b["t"] = float(b["t"]) + delta
	_bolts = _bolts.filter(func(b): return float(b["t"]) < float(b["life"]))
	sky_flash = maxf(0.0, sky_flash - delta * 4.0)
	# Ork dakka: tracer streams climbing out of the camp at nothing in particular.
	if look.get("tracers", false):
		_tracer_t -= delta
		if _tracer_t <= 0.0:
			_tracer_t = randf_range(2.0, 5.0)
			var from := Vector2(randf_range(150.0, SIZE.x - 150.0), 230.0)
			var dir := Vector2(randf_range(-0.6, 0.6), -1.0).normalized()
			for i in randi_range(5, 10):
				_tracers.append({"p": from + Vector2(randf_range(-4, 4), 0), "v": dir.rotated(randf_range(-0.06, 0.06)) * randf_range(380.0, 460.0), "t": -i * 0.09, "life": 0.9})
		for tr: Dictionary in _tracers:
			tr["t"] = float(tr["t"]) + delta
			if float(tr["t"]) > 0.0:
				tr["p"] = (tr["p"] as Vector2) + (tr["v"] as Vector2) * delta
		_tracers = _tracers.filter(func(tr): return float(tr["t"]) < float(tr["life"]))


static func _jag(a: Vector2, b: Vector2, n: int, amp: float) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var side := (b - a).orthogonal().normalized()
	for i in range(1, n):
		var u := float(i) / n
		pts.append(a.lerp(b, u) + side * randf_range(-amp, amp) * (1.0 - u * 0.5))
	pts.append(b)
	return pts


# --- A walker ---------------------------------------------------------------------------

## What FigureRig reads from a token (tactical_scene.gd's Tok has the same fields).
class LifeToken:
	extends RefCounted
	var pos := Vector2.ZERO
	var offset := Vector2.ZERO
	var lift := 0.0
	var face := 1.0
	var pose := "idle"
	var lean := 0.0
	var big := false
	var burn := 0.0
	var flash := 0.0
	var flash_col := Color.WHITE
	var alpha := 1.0
	var alive := true
	var count := 1
	var start := 1


## One of the garrison, on its way or standing guard.
class Walker:
	extends Node2D
	var life: TownLife
	var rig: FigureRig
	var tok: LifeToken
	var height := 2.5           # metres, SCALE included
	var speed := 1.3            # metres a second
	var at := Vector2.ZERO      # where it stands on the ground (metres)
	var path: Array = []        # points still to walk
	var lead: Walker            # the one in front, for a squad walking in file
	var gap := 0.0
	var sentry := false
	var turn_t := 0.0
	var wait := 0.0
	var fade := 1.0             # comes out of a door and goes in at one
	var leaving := false
	var stride_ph := 0.0
	var walking := 0.0
	var depth := 0.0
	var unit := ""
	## Waiting before its dwelling: now and then it raises its weapons, as troops at drill do.
	var drill := false
	## Marching in a patrol: in step, and it fades in and out at the gate.
	var patrol := false
	## A machine: it raises dust as it goes.
	var machine := false
	## A jump: where it took off and how far it goes; it flies an arc over the town.
	var leap_from := Vector2.ZERO
	var leap_len := 0.0
	var hop := 0.0
	var _pose_t := 0.0
	var _dust_t := 0.0
	var _clock := 0.0

	func step(delta: float) -> void:
		_clock += delta
		var moving := false
		if sentry:
			turn_t -= delta
			if turn_t <= 0.0:
				turn_t = randf_range(5.0, 14.0)
				tok.face = -tok.face if not drill else -signf(at.x)
				if drill and randf() < 0.6:
					_pose_t = 0.85
		elif wait > 0.0:
			wait -= delta
		elif not path.is_empty():
			var target: Vector2 = path[0]
			var spd := speed
			if lead != null and is_instance_valid(lead):
				# Keep its pace behind the one in front.
				var d := at.distance_to(lead.at)
				spd = speed * clampf((d - gap * 0.5) / maxf(0.5, gap * 0.5), 0.0, 1.4)
			var step_len := spd * delta
			var to := target - at
			if to.length() <= step_len:
				at = target
				path.remove_at(0)
			else:
				at += to.normalized() * step_len
			var sx := TownLife.to_screen(Vector3(target.x, target.y, 0)).x - TownLife.to_screen(Vector3(at.x, at.y, 0)).x
			if absf(sx) > 0.5:
				tok.face = signf(sx)
			moving = step_len > 0.001
		elif not leaving:
			leaving = true
		if leaving:
			fade = maxf(0.0, fade - delta * 1.6)
			if fade <= 0.0:
				queue_free()
		elif fade < 1.0:
			fade = minf(1.0, fade + delta * 1.6)
		walking = move_toward(walking, 1.0 if moving else 0.0, delta * 4.0)
		stride_ph += delta * minf(speed, 1.6) * 4.2 * walking
		_pose_t = maxf(0.0, _pose_t - delta)
		if leap_len > 0.0:
			# Up in an arc and down again, jets burning while it is aloft.
			var u := clampf(at.distance_to(leap_from) / leap_len, 0.0, 1.0)
			hop = sin(u * PI) * TownLife.LEAP_PEAK * clampf(leap_len / 30.0, 0.55, 1.0)
			if hop > 0.4 and life.fx != null:
				var jet := TownLife.to_screen(Vector3(at.x, at.y, hop))
				life.fx.drift(jet + Vector2(randf_range(-3, 3), 2.0), Color(1.0, 0.6, 0.25))
				if randf() < 0.5:
					life.fx.plume(jet, 0.35, Color(0.3, 0.28, 0.26, 0.3))
			if path.is_empty() and not leaving and life.fx != null:
				life.fx.plume(TownLife.to_screen(Vector3(at.x, at.y, 0.0)), 0.9, Color(0.5, 0.42, 0.34, 0.45))
				leap_len = 0.0
				hop = 0.0
		if machine and moving and life.fx != null:
			_dust_t -= delta
			if _dust_t <= 0.0:
				_dust_t = 0.22
				var g := TownLife.to_screen(Vector3(at.x + randf_range(-1.5, 1.5), at.y - 0.5, 0.0))
				life.fx.plume(g, randf_range(0.7, 1.1), Color(0.45, 0.38, 0.3, 0.32))
		var p3 := Vector3(at.x, at.y, 0.0)
		depth = TownLife.depth_of(p3)
		tok.pos = TownLife.to_screen(Vector3(at.x, at.y, hop))
		tok.pose = "move" if walking > 0.5 or hop > 0.4 else ("attack" if _pose_t > 0.0 else "idle")
		tok.lean = sin(stride_ph) * 0.035 * walking if hop <= 0.4 else 0.12 * tok.face
		tok.alpha = fade
		queue_redraw()

	func _draw() -> void:
		var p3 := Vector3(at.x, at.y, 0.0)
		var k := TownLife.ppm(p3)
		var h := height * k
		var bob := absf(sin(stride_ph)) * h * (0.012 if machine else 0.025) * walking
		var feet := tok.pos
		var ground := TownLife.to_screen(p3)
		# Its shadow stays on the ground, smaller and fainter the higher it flies.
		var sk := 1.0 / (1.0 + hop * 0.12)
		draw_set_transform(ground + Vector2(h * 0.08, 0), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, h * 0.24 * sk, Color(0, 0, 0, 0.32 * fade * sk))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		rig.draw(self, tok, feet - Vector2(0, bob), h, h * (1.9 if machine else 1.4), 40.0, _clock, 1.0, life.look["rim"])


# --- A host marching in (decision 0037) -------------------------------------------------

## A host marches along the main road, in step, its standards high. Inward (`outward` false), it
## comes in at the gate off the screen's foot and up the road towards the keep; outward, it comes out
## of the keep and down the road to halt between the gate's braziers, its leader in front, as a
## victor shows itself to the town (the painted figures stride towards the viewer, so this way they
## are seen as painted). `ranks` from the front: each {"id": figure id (a unit, or
## "hero_<class>"), "cut": the cut-out to fall back on, "n": figures abreast (1 to 3), "hero": bool,
## "big": bool}. `host_flag` is the faction whose standards it carries. With `crowd`, the garrison
## lines the road and cheers; without, the streets empty. Returns the seconds until its leader halts.
func parade(ranks: Array, host_flag: String, crowd := true, outward := false) -> float:
	pageant = true
	for w: Walker in walkers:
		if crowd and w.sentry:
			continue
		w.sentry = false
		w.path.clear()
		w.leaving = true
	if crowd:
		_line_the_road()
	var gap_sum := 0.0
	var lead_from := 0.0
	var lead_len := 0.0
	for r in ranks.size():
		var rank: Dictionary = ranks[r]
		var n := clampi(int(rank.get("n", 1)), 1, 3)
		var big: bool = rank.get("big", false)
		if r > 0:
			gap_sum += RANK_GAP * (1.3 if big or bool(ranks[r - 1].get("big", false)) else 1.0)
		var spread := 1.35 if n == 2 else 2.1
		for j in n:
			var xo := 0.0 if n == 1 else (float(j) / (n - 1) * 2.0 - 1.0) * spread
			var m := _marcher(String(rank["id"]), String(rank.get("cut", "")), _host_height(String(rank["id"]), big, bool(rank.get("hero", false))))
			if m == null:
				continue
			if outward:
				# Out of the keep's gate at the foot of its rock, and down the road towards the viewer;
				# the files fan out a little as they come.
				m.path = PackedVector2Array([Vector2(xo * 0.45, KEEP_FOOT.y - 2.0), Vector2(xo, minf(HALT_OUT + gap_sum, KEEP_FOOT.y - 3.0))])
				m.measure()
				m.s = OUT_START - gap_sum
				m.tok.face = -1.0 if xo < 0.0 else 1.0
			else:
				# The leader starts already past the braziers; the column stretches back down the road and
				# off the screen, each rank its gap behind the one before.
				m.path = PackedVector2Array([MARCH_FROM + Vector2(xo * 0.6, 0.0), Vector2(xo, GATE.y - 1.0), Vector2(xo, maxf(HALT_IN - gap_sum, GATE.y + 4.0))])
				m.measure()
				m.s = m.length_to(1) + 8.0 - gap_sum
			m.speed = MARCH_SPEED
			m.hero = rank.get("hero", false)
			m.max_w = 1.9 if big else 1.4
			if not m.hero and n > 1 and j in [0, n - 1] and r == (1 if ranks.size() > 1 and bool(ranks[0].get("hero", false)) else 0):
				m.standard = host_flag   # the outer files of the first rank behind the leader bear the standards
				m.std_side = -1.0 if xo < 0.0 else 1.0
			if r == 0:
				lead_from = m.s
				lead_len = m.length
	return maxf(0.0, (lead_len - lead_from) / MARCH_SPEED)


## The garrison lines both sides of the main road, facing it, a few paces back from the host.
func _line_the_road() -> void:
	if units.is_empty():
		return
	var y := 64.0
	var i := 0
	while y < 96.0:
		for side in [-1.0, 1.0]:
			var u := String(units[(i + (1 if side > 0.0 else 0)) % units.size()])
			var m := _marcher(u, u, _host_height(u, false, false) / HOST_SCALE)
			if m == null:
				continue
			var at := Vector2(side * randf_range(5.6, 6.4), y + randf_range(-1.0, 1.0))
			m.path = PackedVector2Array([at])
			m.measure()
			m.tok.face = -side
			m.cheer = true
			m._cheer_t = randf_range(0.2, 2.5)
		y += 6.5
		i += 1


## A host's figure: its battle model (Art.figure) if painted, else the figure cut from its painting.
func _marcher(id: String, cut: String, h: float) -> Marcher:
	var rig: FigureRig = null
	var fig := Art.figure(id)
	if not fig.is_empty():
		rig = FigureRig.from_sheet(fig, 1, Art.figure_masks(id))
	else:
		for c: String in [id, cut]:
			var tex := Art.cutout(c) if c != "" else null
			if tex != null:
				rig = FigureRig.from_cutout(tex, Art.cutout_mask(c), float(Art.cutout_row(c).get("face", 1)), 1)
				break
	if rig == null:
		return null
	var m := Marcher.new()
	m.life = self
	m.rig = rig
	m.tok = LifeToken.new()
	m.height = h
	m.modulate = look["tint"]
	scene._stage.add_child(m)
	marchers.append(m)
	return m


## How tall a figure of the host is drawn, in metres with SCALE: its unit's height (a machine half as
## tall again, a hero a fifth taller than its faction's troops), a little more than the walkers.
static func _host_height(id: String, big: bool, hero: bool) -> float:
	var f := ""
	if id.begins_with("hero_"):
		f = String(GameData.hero_classes.get(id.substr(5), {}).get("faction", ""))
	else:
		f = String(GameData.units.get(id, {}).get("faction", ""))
	var base: float = HEIGHT_OF.get(id, HEIGHT.get(f, 2.0))
	if big:
		base *= 1.55
	elif hero:
		base *= 1.2
	return base * SCALE * HOST_SCALE


## A sky full of salute: the faction's craft cross in formation.
func flyover() -> void:
	var kind := String(look["craft"])
	var spd := 80.0 if kind == "jet" else 46.0
	for i in 3:
		var back := 0.0 if i == 0 else 52.0
		var up := 0.0 if i == 0 else (-18.0 if i == 1 else 18.0)
		_crafts.append({"kind": kind, "p": Vector2(-120.0 - back, 100.0 + up), "v": Vector2(spd, 0.0), "t": 0.0, "w": 1.05 if i == 0 else 0.92})
	_craft_t = maxf(_craft_t, 30.0)


## The guns beyond the walls fire a salute: a salvo of far flashes, and the sky lights.
func salute() -> void:
	var x := randf_range(300.0, SIZE.x - 300.0)
	for i in randi_range(5, 7):
		_flashes.append({"p": Vector2(x + (i - 3) * randf_range(70.0, 110.0), randf_range(150.0, 172.0)), "t": -i * 0.16,
			"life": randf_range(0.6, 0.9), "r": randf_range(55.0, 90.0), "col": look["flash"]})
	sky_flash = maxf(sky_flash, 0.6)


## One of a host: marching along its path in step with the rest, or standing in the crowd that lines
## the road, cheering now and then. Drawn like a walker, with a standard behind it if it bears one.
class Marcher:
	extends Node2D
	var life: TownLife
	var rig: FigureRig
	var tok: LifeToken
	var height := 3.0           # metres, SCALE included
	var max_w := 1.4            # widest it may be drawn, in heights
	var path := PackedVector2Array()
	var _lens: Array = []       # metres from the path's start to each of its points
	var length := 0.0
	var s := 0.0                # metres along the path; below 0 it has not come into view yet
	var speed := 3.0
	var hero := false
	var standard := ""          # the faction whose standard it bears, or ""
	var std_side := 1.0
	var cheer := false
	var _cheer_t := 1.0
	var _hop := -1.0
	var _salute := false
	var _raise := 0.0
	var at := Vector2.ZERO
	var depth := 0.0
	var walking := 0.0
	var fade := 0.0
	var _clock := 0.0

	func measure() -> void:
		_lens = [0.0]
		for i in range(1, path.size()):
			_lens.append(float(_lens[-1]) + path[i - 1].distance_to(path[i]))
		length = float(_lens[-1])

	func length_to(i: int) -> float:
		return float(_lens[clampi(i, 0, _lens.size() - 1)])

	func step(delta: float) -> void:
		_clock += delta
		var moving := s < length and path.size() > 1
		if moving:
			s = minf(length, s + speed * delta)
			if s >= length and hero and rig.poses.has("attack") and not rig.cutout:
				_raise = 0.9   # the leader halts and raises its weapon to the town
		var before := at
		at = _point(maxf(0.0, s))
		var sx := TownLife.to_screen(Vector3(at.x, at.y, 0)).x - TownLife.to_screen(Vector3(before.x, before.y, 0)).x
		if absf(sx) > 0.3 and moving:
			tok.face = signf(sx)
		fade = clampf(s / 1.5 + 1.0, 0.0, 1.0) if path.size() > 1 else minf(1.0, fade + delta * 1.5)
		walking = move_toward(walking, 1.0 if moving and s > -2.0 else 0.0, delta * 3.0)
		tok.pose = "move" if walking > 0.5 else "idle"
		if _raise > 0.0:
			_raise -= delta
			tok.pose = "attack"
		if _raise > 0.0:
			_raise -= delta
			tok.pose = "attack"
		# The host marches in step: every stride on the same beat.
		var stride := life._t * MARCH_SPEED * 4.2
		tok.lean = sin(stride) * 0.035 * walking
		if cheer:
			_cheer_t -= delta
			if _cheer_t <= 0.0:
				_cheer_t = randf_range(1.2, 3.6)
				_hop = 0.0
				_salute = randf() < 0.45 and rig.poses.has("attack") and not rig.cutout
			if _hop >= 0.0:
				_hop += delta
				if _hop > 0.42:
					_hop = -1.0
				elif _salute:
					tok.pose = "attack"   # weapons raised in salute
		depth = TownLife.depth_of(Vector3(at.x, at.y, 0.0))
		tok.pos = TownLife.to_screen(Vector3(at.x, at.y, 0.0))
		tok.alpha = fade
		queue_redraw()

	func _point(d: float) -> Vector2:
		if path.size() == 1:
			return path[0]
		for i in range(1, path.size()):
			if d <= float(_lens[i]) or i == path.size() - 1:
				var seg := maxf(0.001, float(_lens[i]) - float(_lens[i - 1]))
				return path[i - 1].lerp(path[i], clampf((d - float(_lens[i - 1])) / seg, 0.0, 1.0))
		return path[-1]

	func _draw() -> void:
		if fade <= 0.01:
			return
		var p3 := Vector3(at.x, at.y, 0.0)
		var k := TownLife.ppm(p3)
		var h := height * k
		var stride := life._t * MARCH_SPEED * 4.2
		var bob := absf(sin(stride)) * h * 0.025 * walking
		if _hop >= 0.0:
			bob += sin(_hop / 0.42 * PI) * h * 0.08
		var feet := tok.pos
		draw_set_transform(feet + Vector2(h * 0.08, 0), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, h * 0.26, Color(0, 0, 0, 0.34 * fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if standard != "":
			# The standard: a pole held at the bearer's side, its cloth streaming above the host.
			var base := feet + Vector2(std_side * h * 0.26, -h * 0.3 - bob)
			var top := base - Vector2(0, h * 1.25)
			draw_line(base, top, Color(0.1, 0.08, 0.06, fade), maxf(1.5, h * 0.025))
			draw_line(top - Vector2(h * 0.09, 0), top + Vector2(h * 0.09, 0), Color(0.85, 0.68, 0.3, fade), maxf(1.5, h * 0.025))
			draw_circle(top - Vector2(0, h * 0.03), maxf(1.5, h * 0.035), Color(0.85, 0.68, 0.3, fade))
			var lk := TownLife.flag_look(standard)
			TownLife.draw_cloth(self, top + Vector2(0, h * 0.02), h * 0.62, h * 0.42, Color(lk[0], fade), life._t * 3.1 + std_side * 1.7, lk[1])
		var rim: Color = Color(0.96, 0.76, 0.32, 0.85) if hero else life.look["rim"]
		rig.draw(self, tok, feet - Vector2(0, bob), h, h * max_w, 40.0, _clock, 1.0, rim)


# --- Servo-skulls -----------------------------------------------------------------------

## A servo-skull drifting round the keep, its eye a red light, a faint glow under it.
class Skull:
	extends Node2D
	var life: TownLife
	var phase := 0.0
	var depth := 0.0
	var _p := Vector3.ZERO
	var _t := 0.0

	func step(delta: float) -> void:
		_t += delta
		var a := phase + _t * 0.09
		_p = Vector3(cos(a) * 26.0, 96.0 + sin(a) * 16.0, 15.0 + 3.0 * sin(_t * 0.6 + phase) + 0.6 * sin(_t * 2.3))
		depth = TownLife.depth_of(_p)
		queue_redraw()

	func _draw() -> void:
		var c := TownLife.to_screen(_p)
		var r := clampf(0.55 * TownLife.ppm(_p), 4.0, 12.0)
		var face := signf(cos(phase + _t * 0.09 + PI / 2.0)) if absf(cos(phase + _t * 0.09)) > 0.05 else 1.0
		draw_circle(c + Vector2(0, r * 1.6), r * 0.7, Color(0.6, 0.8, 1.0, 0.12))
		draw_line(c + Vector2(0, r * 0.6), c + Vector2(-face * r * 0.4, r * 1.8), Color(0.15, 0.13, 0.12), maxf(1.0, r * 0.18))
		draw_circle(c, r, Color(0.78, 0.72, 0.62))
		draw_rect(Rect2(c + Vector2(-r * 0.62, r * 0.25), Vector2(r * 1.24, r * 0.75)), Color(0.72, 0.66, 0.57))
		draw_arc(c, r, PI * 0.9, PI * 2.1, 12, Color(0.95, 0.9, 0.82, 0.6), maxf(1.0, r * 0.15))
		draw_circle(c + Vector2(-r * 0.36, r * 0.05), r * 0.27, Color(0.08, 0.06, 0.05))
		draw_circle(c + Vector2(r * 0.36, r * 0.05), r * 0.27, Color(0.08, 0.06, 0.05))
		var eye := c + Vector2(face * r * 0.36, r * 0.05)
		var pulse := 0.75 + 0.25 * sin(_t * 5.0 + phase)
		draw_circle(eye, r * 0.16, Color(1.0, 0.25, 0.12, pulse))
		draw_circle(eye, r * 0.5, Color(1.0, 0.2, 0.1, 0.18 * pulse))
		draw_rect(Rect2(c + Vector2(-r * 0.15, -r * 1.15), Vector2(r * 0.3, r * 0.3)), Color(0.35, 0.3, 0.25))


# --- Banners on the wall towers ---------------------------------------------------------

class Banners:
	extends Node2D
	var life: TownLife

	func _draw() -> void:
		var top_z: float = TOWER_TOP.get(life.faction, 23.0)
		for i in TOWERS.size():
			var tw: Vector2 = TOWERS[i]
			var foot3 := Vector3(tw.x, tw.y, top_z)
			var foot := TownLife.to_screen(foot3)
			if foot.x < -60.0 or foot.x > SIZE.x + 60.0:
				continue
			var k := TownLife.ppm(foot3) * 1.6
			life.draw_flag(self, i, foot, k, 4.6, Vector2(3.6, 2.2), 14.0)


## A standard by the gate braziers, flying whoever holds the town.
class Standard:
	extends Node2D
	var life: TownLife
	var index := GATE_FLAG
	var at := Vector2.ZERO      # where its foot stands (metres)
	var depth := 0.0

	func _draw() -> void:
		var p3 := Vector3(at.x, at.y, 0.0)
		var foot := TownLife.to_screen(p3)
		var k := TownLife.ppm(p3)
		# An iron foot on a stone block, its shadow on the ground.
		draw_set_transform(foot + Vector2(0.5 * k, 0), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 0.9 * k, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(foot - Vector2(0.45 * k, 0.55 * k), Vector2(0.9 * k, 0.55 * k)), Color(0.16, 0.14, 0.12))
		draw_rect(Rect2(foot - Vector2(0.45 * k, 0.55 * k), Vector2(0.9 * k, 0.12 * k)), Color(0.36, 0.31, 0.25))
		life.draw_flag(self, index, foot - Vector2(0, 0.5 * k), k, STANDARD_POLE, STANDARD_CLOTH, STANDARD_POLE * 0.9)


## The colour of a faction's banners and the emblem on them: [Color, Texture2D or null]. The cloth
## is the faction's colour on the map (factions.json "color"), so a town flies the same colour as its
## flag on the map and a taken town's new banners are told from the old at a glance. A garrison
## nobody leads ("neutral") flies a plain dark rag.
static func flag_look(f: String) -> Array:
	if GameData.factions.has(f):
		return [GameData.faction_color(f).darkened(0.12), Art.emblem(f)]
	return [NEUTRAL_BANNER, null]


## The stronghold is taken (decision 0037): the banners of `from_flag` strain, tear loose and fall
## burning; then `to_flag`'s are hoisted and unfurl. Returns the seconds until the last has unfurled.
func fall(from_flag: String, to_flag: String) -> float:
	old_flag = from_flag
	flag = to_flag
	fall_t = 0.0
	_falling_at.clear()
	_poles = STANDARDS.size() + (TOWERS.size() if banners != null else 0)
	return fall_length()


## How long a fall takes, from the first strain to the last banner unfurled.
func fall_length() -> float:
	return _hoist_at(_poles - 1) + HOIST + UNFURL


## The order in which banner `i` comes down and goes up: the gate's standards first, then the
## towers from left to right.
func _pole_order(i: int) -> int:
	return i - GATE_FLAG if i >= GATE_FLAG else i + STANDARDS.size()


func _tear_at(order: int) -> float:
	return TUG + order * POLE_GAP


func _hoist_at(order: int) -> float:
	return _tear_at(_poles - 1) + HOIST_PAUSE + order * POLE_GAP


## What banner `i` shows now: {"flag" (the faction flying, "" while the pole stands bare),
## "hoist" (0 at the pole's foot .. 1 at its top), "unfurl" (0 furled .. 1 streaming), "tug"
## (0 .. 1, the old banner straining), "fall" (seconds the torn banner has been falling, -1 none)}.
func flag_state(i: int) -> Dictionary:
	if fall_t < 0.0:
		return {"flag": flag, "hoist": 1.0, "unfurl": 1.0, "tug": 0.0, "fall": -1.0}
	var o := _pole_order(i)
	var tear := _tear_at(o)
	var t := fall_t
	if t < tear:
		return {"flag": old_flag, "hoist": 1.0, "unfurl": 1.0, "tug": clampf((t - (tear - TUG)) / TUG, 0.0, 1.0), "fall": -1.0}
	var fallen := t - tear
	var hoist := _hoist_at(o)
	if t < hoist:
		return {"flag": "", "hoist": 0.0, "unfurl": 0.0, "tug": 0.0, "fall": fallen if fallen < FALL else -1.0}
	return {"flag": flag, "hoist": clampf((t - hoist) / HOIST, 0.0, 1.0), "unfurl": clampf((t - hoist - HOIST) / UNFURL, 0.0, 1.0),
		"tug": 0.0, "fall": fallen if fallen < FALL else -1.0}


## Draws banner `i`: its pole standing at `foot`, `pole` metres tall, its cloth `cloth` metres long
## and high, `k` pixels to the metre; a torn cloth falls at most `drop` metres.
func draw_flag(ci: CanvasItem, i: int, foot: Vector2, k: float, pole: float, cloth: Vector2, drop: float) -> void:
	var top := foot - Vector2(0, pole * k)
	_tops[i] = top
	ci.draw_line(foot, top, Color(0.08, 0.06, 0.05), maxf(1.5, 0.18 * k))
	ci.draw_circle(top, maxf(1.5, 0.2 * k), Color(0.85, 0.68, 0.3))
	var st := flag_state(i)
	var w := _t * 2.8 + i * 1.9
	var fallen: float = st["fall"]
	if fallen >= 0.0:
		_draw_torn(ci, i, top, k, cloth, drop, fallen, w)
	else:
		_falling_at.erase(i)
	var f: String = st["flag"]
	if f == "":
		return
	var lk := flag_look(f)
	var hoist := _ease(float(st["hoist"]))
	var u: float = st["unfurl"]
	# Furled while it climbs the pole, then it shakes out with a snap past its length and back.
	var open := 1.0 if u >= 1.0 else _ease(u) + sin(u * PI) * 0.12
	var tug: float = st["tug"]
	var head := foot.lerp(top, 0.1 + 0.9 * hoist) + Vector2(0, 0.25 * k)
	var length := cloth.x * k * (0.16 + 0.84 * open) * (1.0 + 0.07 * tug * sin(_t * 31.0 + i))
	var high := cloth.y * k * (1.08 - 0.08 * open)
	var wave := w + tug * 1.4 * sin(_t * 19.0 + i * 2.3)
	if u <= 0.0 and hoist < 1.0:
		wave = w * 0.4   # a furled bundle hardly stirs
	TownLife.draw_cloth(ci, head, length, high, lk[0], wave, lk[1] if open > 0.6 else null)


## The old banner torn loose: tumbling down from the pole's top, crumpling, drifting on the wind and
## charring as it burns, gone after FALL seconds.
func _draw_torn(ci: CanvasItem, i: int, top: Vector2, k: float, cloth: Vector2, drop: float, s: float, w: float) -> void:
	var lk := flag_look(old_flag)
	var down := minf(drop, 4.5 * s * s if s < 0.5 else 1.125 + 4.5 * (s - 0.5)) * k
	var side := 1.0 if i % 2 == 0 else -1.0
	var at := top + Vector2((1.4 * s + 0.35 * sin(s * 5.0)) * k, down)
	var spin := side * (0.5 * s + 0.35 * sin(s * 4.0 + i)) + 0.9 * minf(1.0, s)
	var a := clampf((FALL - s) / 0.5, 0.0, 1.0)
	var burnt := clampf(s / FALL, 0.0, 1.0)
	var col := Color(lk[0]).lerp(Color(0.08, 0.05, 0.04), burnt * 0.75)
	_falling_at[i] = at
	var length := cloth.x * k * (1.0 - 0.35 * minf(1.0, s))
	var high := cloth.y * k * (1.0 - 0.3 * minf(1.0, s * 0.8))
	ci.draw_set_transform(at, spin, Vector2.ONE)
	col.a = a
	TownLife.draw_cloth(ci, Vector2.ZERO, length, high, col, w * 1.6 + s * 6.0, lk[1] if burnt < 0.55 else null)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Each frame of a fall: sparks where a banner tears loose, embers trailing the burning cloth, a
## burst of light where a new banner unfurls; the sounds of it.
func _fall_step(delta: float) -> void:
	var before := fall_t
	fall_t += delta
	if before <= 0.0:
		Audio.sfx("battle_horn", -6.0)
	for i in _tops.keys():
		var o := _pole_order(int(i))
		if o >= _poles:
			continue
		var top: Vector2 = _tops[i]
		var tear := _tear_at(o)
		if before < tear and fall_t >= tear:
			fx.embers(top, 10, 10.0)
			fx.smoke(top, 0.45, Color(0.18, 0.15, 0.13, 0.7), 1.2)
			if o == 0:
				Audio.sfx("blade", -4.0)
		var shown := _hoist_at(o) + HOIST
		if before < shown and fall_t >= shown:
			fx.embers(top, 14, 14.0, Color(1.0, 0.85, 0.45))
			fx.aura(top, Color(1.0, 0.86, 0.5), 0.45, 0.6)
			if o == 0:
				Audio.sfx("capture")
	for i in _falling_at:
		if randf() < delta * 22.0:
			fx.drift(_falling_at[i] + Vector2(randf_range(-6, 6), randf_range(-4, 8)))
	if fall_t > fall_length() + 0.2:
		fall_t = -1.0
		_falling_at.clear()


static func _ease(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## A banner of cloth hanging from a pole's top and streaming on the wind to the right, its
## waves running out to its swallow-tailed end.
static func draw_cloth(ci: CanvasItem, top: Vector2, length: float, high: float, col: Color, w: float, emblem: Texture2D = null) -> void:
	var n := 7
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / n
		var wave := sin(w - u * 3.8) * (0.4 + 2.4 * u) * high * 0.12
		up.append(top + Vector2(length * u, wave))
		down.append(top + Vector2(length * u * 0.97, high * (1.0 - 0.18 * u) + wave * 1.1))
	var cloth := col.darkened(0.1)
	for i in n:
		var shade := 1.0 - 0.24 * absf(sin(w - float(i) / n * 3.8 + 1.1))
		var c := Color(cloth.r * shade, cloth.g * shade, cloth.b * shade, col.a)
		var cs := PackedColorArray([c, c, c])
		if i == n - 1:
			# The swallow tail: the cloth's end is notched.
			var notch := up[i].lerp(down[i], 0.5).lerp(up[n].lerp(down[n], 0.5), 0.6)
			ci.draw_primitive(PackedVector2Array([up[i], up[n], notch]), cs, PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([up[i], notch, down[i]]), cs, PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([down[i], notch, down[n]]), cs, PackedVector2Array())
		else:
			ci.draw_primitive(PackedVector2Array([up[i], up[i + 1], down[i + 1]]), cs, PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([up[i], down[i + 1], down[i]]), cs, PackedVector2Array())
	var rim := up.duplicate()
	for i in range(n, -1, -1):
		rim.append(down[i])
	ci.draw_polyline(rim, Color(0, 0, 0, 0.45 * col.a), 1.0, true)
	ci.draw_polyline(up, Color(0.9, 0.72, 0.35, 0.7 * col.a), maxf(1.0, high * 0.06), true)
	if emblem != null:
		var mid := up[2].lerp(down[2], 0.5)
		var es := high * 0.62
		ci.draw_texture_rect(emblem, Rect2(mid - Vector2(es, es) / 2.0, Vector2(es, es)), false, Color(1, 1, 1, 0.92 * col.a))


# --- The keep's firelight and lamps -----------------------------------------------------

## Long shafts of light from the low sun on the left (where the sky's glow is), falling
## across the town, each swaying and breathing slowly on its own (decision 0026).
class Shafts:
	extends Node2D
	var col := Color(1.0, 0.8, 0.5)
	var t := 0.0
	const SUN := Vector2(224.0, 139.0)
	# Angle below the horizon (radians), width at the far end, strength.
	const RAYS := [[0.14, 70.0, 0.9], [0.24, 110.0, 0.6], [0.33, 60.0, 1.0], [0.43, 130.0, 0.7], [0.55, 80.0, 0.8], [0.68, 55.0, 0.5]]

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		for i in RAYS.size():
			var r: Array = RAYS[i]
			var a: float = float(r[0]) + sin(t * 0.07 + i * 1.7) * 0.025
			var w: float = float(r[1]) * (1.0 + 0.25 * sin(t * 0.11 + i))
			var k: float = float(r[2]) * (0.55 + 0.45 * sin(t * 0.23 + i * 2.1))
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			var mid := SUN + d * 620.0
			var far := SUN + d * 1500.0
			var c0 := Color(col, 0.0)
			var c1 := Color(col, 0.13 * k)
			_strip(SUN, mid, 3.0, w * 0.45, c0, c1)
			_strip(mid, far, w * 0.45, w, c1, c0)

	## A band from `a` to `b`, `wa` and `wb` wide, bright along its middle and fading to
	## nothing at its edges, its middle going from colour `ca` to `cb`.
	func _strip(a: Vector2, b: Vector2, wa: float, wb: float, ca: Color, cb: Color) -> void:
		var n := (b - a).normalized().orthogonal()
		var e0 := Color(ca, 0.0)
		var e1 := Color(cb, 0.0)
		for side in [-1.0, 1.0]:
			draw_polygon(PackedVector2Array([a, a + n * wa * side, b + n * wb * side, b]), PackedColorArray([ca, e0, e1, cb]))


class KeepLight:
	extends Node2D
	var life: TownLife

	func _draw() -> void:
		var keep: Dictionary = KEEP.get(life.faction, {})
		var t := life._t
		var puff: Texture2D = life.scene._puff_tex
		var w := life.scene.keep_rect().size.x
		var fires: Array = keep.get("fires", [])
		for i in fires.size():
			var p := life.keep_point(fires[i])
			var fl := 0.7 + 0.18 * sin(t * 7.1 + i * 1.7) + 0.12 * sin(t * 15.3 + i * 2.9)
			var r := w * 0.05 * fl
			draw_texture_rect(puff, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.5, 0.16, 0.35 * fl))
			draw_texture_rect(puff, Rect2(p - Vector2(r, r) * 0.4, Vector2(r, r) * 0.8), false, Color(1.0, 0.8, 0.45, 0.4 * fl))
		# The Space Marines' keep lamps sweep the plain below.
		for lm in keep.get("lamps", []):
			var o := life.keep_point(lm)
			var a: float = float(lm[2]) + 0.35 * sin(t * 0.4 + float(lm[2]))
			TownLife.draw_beam(self, o, a + 0.25, w * 0.75, w * 0.05, Color(0.85, 0.92, 1.0, 0.16))


## A beam of light from `o` along angle `a`: bright at its source, fading out at its end.
static func draw_beam(ci: CanvasItem, o: Vector2, a: float, length: float, half_end: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var s := d.orthogonal()
	var e := o + d * length
	var pts := PackedVector2Array([o + s * half_end * 0.06, o - s * half_end * 0.06, e - s * half_end, e + s * half_end])
	var cols := PackedColorArray([col, col, Color(col, 0.0), Color(col, 0.0)])
	ci.draw_polygon(pts, cols)
	var core := PackedVector2Array([o, e.lerp(o, 0.3) - s * half_end * 0.15, e.lerp(o, 0.3) + s * half_end * 0.15])
	ci.draw_polygon(core, PackedColorArray([Color(col, col.a * 1.6), Color(col, 0.0), Color(col, 0.0)]))


# --- The searchlights on the walls ------------------------------------------------------

class Beams:
	extends Node2D
	var life: TownLife
	var depth := -9998.0

	func _draw() -> void:
		if life.banners == null:
			return  # no walls, no searchlights
		var col: Color = life.look["beam"]
		var t := life._t
		var top_z: float = TOWER_TOP.get(life.faction, 23.0)
		for i in [1, 4]:
			var tw: Vector2 = TOWERS[i]
			var o := TownLife.to_screen(Vector3(tw.x, tw.y, top_z - 3.0))
			var a := -PI / 2.0 + 0.55 * sin(t * (0.21 + 0.04 * i) + i * 2.1)
			TownLife.draw_beam(self, o, a, 620.0, 46.0, Color(col, 0.1))


# --- The sky ----------------------------------------------------------------------------

## What crosses the sky, drawn as dark shapes against it: gunships, the Ork jet, the drake.
class SkyLayer:
	extends Node2D
	var life: TownLife

	func _draw() -> void:
		for c: Dictionary in life._crafts:
			var p: Vector2 = c["p"]
			var dir := signf((c["v"] as Vector2).x)
			var s: float = c["w"]
			var t: float = c["t"]
			var col: Color = life.look["craft_col"]
			match String(c["kind"]):
				"gunship":
					_gunship(p + Vector2(0, sin(t * 0.8) * 2.0), dir, s, col)
				"jet":
					_jet(p + Vector2(0, sin(t * 3.0) * 3.0), dir, s, col, t)
				"drake":
					_drake(p + Vector2(0, sin(t * 1.4) * 5.0), dir, s, col, t)

	func _poly(p: Vector2, dir: float, s: float, pts: Array, col: Color) -> void:
		var out := PackedVector2Array()
		for q: Vector2 in pts:
			out.append(p + Vector2(q.x * dir, q.y) * s)
		draw_colored_polygon(out, col)

	## A heavy gunship seen from the side: a blunt hull, a raised cockpit, stub wings, a tail fin.
	func _gunship(p: Vector2, dir: float, s: float, col: Color) -> void:
		_poly(p, dir, s, [Vector2(-34, -2), Vector2(-24, -9), Vector2(16, -9), Vector2(28, -5), Vector2(34, 0), Vector2(28, 5), Vector2(-28, 5)], col)
		_poly(p, dir, s, [Vector2(14, -9), Vector2(22, -14), Vector2(30, -12), Vector2(28, -6)], col.lightened(0.08))
		_poly(p, dir, s, [Vector2(-10, 0), Vector2(8, 0), Vector2(-4, 12), Vector2(-16, 12)], col.darkened(0.2))
		_poly(p, dir, s, [Vector2(-34, -2), Vector2(-40, -16), Vector2(-30, -16), Vector2(-22, -8)], col)
		draw_line(p + Vector2(-26 * dir, -9) * s, p + Vector2(14 * dir, -9) * s, Color(1, 1, 1, 0.12), 1.0)

	## A crude Ork jet: a fat engine, a big gun on the nose, wings bolted on askew.
	func _jet(p: Vector2, dir: float, s: float, col: Color, t: float) -> void:
		_poly(p, dir, s, [Vector2(-26, -4), Vector2(-14, -8), Vector2(16, -7), Vector2(26, -2), Vector2(16, 4), Vector2(-24, 4)], col)
		_poly(p, dir, s, [Vector2(-4, 0), Vector2(10, 0), Vector2(-6, 13), Vector2(-14, 12)], col.darkened(0.25))
		_poly(p, dir, s, [Vector2(-26, -4), Vector2(-34, -15), Vector2(-26, -15), Vector2(-18, -6)], col)
		draw_line(p + Vector2(24 * dir, -1) * s, p + Vector2(36 * dir, -1) * s, col.darkened(0.3), 2.0 * s)
		draw_line(p + Vector2(-6 * dir, -8) * s, p + Vector2(8 * dir, -8) * s, Color(0.9, 0.8, 0.2, 0.5), 1.5 * s)

	## A daemon engine on great wings: a long neck and tail, the wings beating slowly.
	func _drake(p: Vector2, dir: float, s: float, col: Color, t: float) -> void:
		var beat := sin(t * 3.2)
		_poly(p, dir, s, [Vector2(-30, 0), Vector2(-14, -5), Vector2(10, -6), Vector2(22, -12), Vector2(30, -11), Vector2(24, -6), Vector2(12, 3), Vector2(-14, 4), Vector2(-36, 6)], col)
		# The far wing, then the near one: each a fan of two triangles from the shoulder.
		var tip := Vector2(-20, -30 * beat - 6)
		_tri(p, dir, s, [Vector2(-4, -3), Vector2(6, -4), tip * Vector2(0.7, 0.75) + Vector2(8, 0)], col.darkened(0.25))
		_tri(p, dir, s, [Vector2(-8, -4), Vector2(6, -5), tip + Vector2(10, 0)], col.lightened(0.06))
		_tri(p, dir, s, [Vector2(-8, -4), tip + Vector2(10, 0), tip], col.lightened(0.06))
		_tri(p, dir, s, [Vector2(-8, -4), tip, Vector2(-24, -6 * beat - 2)], col)

	## A triangle, drawn without triangulation (it cannot fail when the wing folds flat).
	func _tri(p: Vector2, dir: float, s: float, pts: Array, col: Color) -> void:
		var out := PackedVector2Array()
		for q: Vector2 in pts:
			out.append(p + Vector2(q.x * dir, q.y) * s)
		draw_primitive(out, PackedColorArray([col, col, col]), PackedVector2Array())


## Light in the sky, added: far guns beyond the hills, lightning, engine glow, tracers, the rift.
class SkyLight:
	extends Node2D
	var life: TownLife

	func _draw() -> void:
		var puff: Texture2D = life.scene._puff_tex
		var t := life._t
		if life.look.get("rift", false):
			# A wound in the sky, turning slowly and pulsing.
			var c := Vector2(1180, 88)
			var pulse := 0.75 + 0.25 * sin(t * 0.9)
			for i in 5:
				var a := t * 0.12 * (1.0 if i % 2 == 0 else -1.3) + i * 1.3
				var r := Vector2(170.0 - i * 22.0, 42.0 - i * 4.0) * (0.92 + 0.08 * sin(t * 0.7 + i))
				draw_set_transform(c, a * 0.15, Vector2.ONE)
				var col := Color(0.85, 0.2, 0.55) if i % 2 == 0 else Color(1.0, 0.45, 0.25)
				draw_texture_rect(puff, Rect2(-r, r * 2.0), false, Color(col, 0.38 * pulse))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for f: Dictionary in life._flashes:
			var k: float = f["t"]
			if k < 0.0:
				continue
			var life_t: float = f["life"]
			var a := (1.0 - k / life_t) * (1.0 if k > 0.06 else k / 0.06)
			var r: float = f["r"] * (0.7 + 0.5 * k / life_t)
			var p: Vector2 = f["p"]
			draw_texture_rect(puff, Rect2(p - Vector2(r * 1.6, r), Vector2(r * 3.2, r * 2.0)), false, Color(f["col"], 0.45 * a))
			draw_texture_rect(puff, Rect2(p - Vector2(r, r) * 0.35, Vector2(r, r) * 0.7), false, Color(Color(f["col"]).lightened(0.5), 0.7 * a))
		for b: Dictionary in life._bolts:
			var a := 1.0 - float(b["t"]) / float(b["life"])
			var on := 1.0 if fmod(float(b["t"]), 0.12) < 0.08 else 0.35
			var col: Color = b["col"]
			draw_polyline(b["pts"], Color(col, 0.35 * a * on), 6.0, true)
			draw_polyline(b["pts"], Color(Color(col).lightened(0.6), 0.9 * a * on), 1.6, true)
		if life.sky_flash > 0.01:
			var col: Color = life._bolts[0]["col"] if not life._bolts.is_empty() else Color(0.7, 0.8, 1.0)
			draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE.x, 260.0)), Color(col, 0.12 * life.sky_flash))
		for tr: Dictionary in life._tracers:
			if float(tr["t"]) < 0.0:
				continue
			var p: Vector2 = tr["p"]
			var v: Vector2 = tr["v"]
			var a := 1.0 - float(tr["t"]) / float(tr["life"])
			draw_line(p, p - v * 0.035, Color(1.0, 0.75, 0.3, 0.8 * a), 2.0)
		for c: Dictionary in life._crafts:
			var p: Vector2 = c["p"]
			var dir := signf((c["v"] as Vector2).x)
			var s: float = c["w"]
			var blink := 1.0 if fmod(float(c["t"]) * 1.3, 1.0) < 0.12 else 0.0
			match String(c["kind"]):
				"gunship":
					var e := p + Vector2(-30 * dir, 1) * s
					draw_texture_rect(puff, Rect2(e - Vector2(10, 6) * s, Vector2(20, 12) * s), false, Color(0.7, 0.85, 1.0, 0.6))
					draw_circle(p + Vector2(-38 * dir, -16) * s, 1.6 * s, Color(1.0, 0.2, 0.15, blink))
				"jet":
					var e := p + Vector2(-27 * dir, 0) * s
					draw_texture_rect(puff, Rect2(e - Vector2(12, 6) * s, Vector2(24, 12) * s), false, Color(1.0, 0.55, 0.2, 0.7))
				"drake":
					var e := p + Vector2(28 * dir, -10) * s
					draw_texture_rect(puff, Rect2(e - Vector2(6, 6) * s, Vector2(12, 12) * s), false, Color(1.0, 0.3, 0.15, 0.6 + 0.3 * sin(float(c["t"]) * 6.0)))
