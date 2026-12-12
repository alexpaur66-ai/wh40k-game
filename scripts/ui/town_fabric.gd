class_name TownFabric
extends RefCounted
## What joins a stronghold's buildings into one town (decision 0054; Saša, 12 December: "the
## strongholds should join their built buildings better"):
##   - every building that stands has a paved court at its foot, and a street runs from that
##     court to the main road; neighbouring courts are joined by lanes once both stand. The
##     main road and the yard before the keep are always paved. All of it is one shape, its
##     joins melted together, edged with a kerb, in the faction's own paving: flagstones in
##     courses for the Sisters, great bolted plates for the Space Marines, riveted iron deck
##     plates with rust, mud and hazard-striped kerbs for the Orks, black slabs split by
##     smouldering cracks for Chaos (town_fabric.gdshader);
##   - a soft shadow pools round each building's foot, so it stands on the ground instead of
##     floating over it;
##   - lamps stand along the streets (candle stands, lumen posts, fire barrels, spiked
##     braziers), their light pooled on the paving, and strings of pennants (chains of skulls for
##     Chaos) hang across the main road between them;
##   - when a building rises, its court spreads from its foot and its street is laid from the
##     main road to it; its lamps are lit once the street reaches them.
## Everything stands in the town's world (metres) and is projected with TownLife's camera; the
## plots are read from the town layout at run time, so a plot added there is paved too.
## Nothing is saved and no rule changes.

const LAYOUT := preload("res://scripts/ui/town_layout.gd")

## Each faction's paving, kerbs and lamps. "ref" is how bright its painted ground is on
## average (so the paving takes the ground's light), "lamp" the kind of lamp.
const LOOKS := {
	"sororitas": {"style": 0, "a": Color(0.7, 0.5, 0.33), "b": Color(0.57, 0.39, 0.25), "grout": Color(0.3, 0.18, 0.1),
		"kerb": Color(0.58, 0.41, 0.27), "slab": Vector2(0.85, 0.52), "ragged": 0.06, "ref": 0.417, "lamp": "candles",
		"lamp_col": Color(1.0, 0.66, 0.34), "cloth": [Color(0.62, 0.07, 0.06), Color(0.86, 0.8, 0.68)]},
	"space_marines": {"style": 1, "a": Color(0.5, 0.51, 0.53), "b": Color(0.4, 0.42, 0.46), "grout": Color(0.15, 0.16, 0.19),
		"kerb": Color(0.36, 0.37, 0.4), "slab": Vector2(2.1, 2.1), "ragged": 0.04, "ref": 0.424, "lamp": "lumen",
		"lamp_col": Color(0.78, 0.86, 1.0), "cloth": [Color(0.1, 0.18, 0.42), Color(0.78, 0.62, 0.26)]},
	"orks": {"style": 2, "a": Color(0.38, 0.26, 0.17), "b": Color(0.29, 0.2, 0.15), "grout": Color(0.11, 0.07, 0.04),
		"kerb": Color(0.5, 0.35, 0.2), "slab": Vector2(1.9, 1.3), "ragged": 0.32, "ref": 0.22, "lamp": "barrel", "hazard": 1.0,
		"lamp_col": Color(1.0, 0.6, 0.25), "cloth": [Color(0.7, 0.1, 0.05), Color(0.06, 0.05, 0.04), Color(0.85, 0.65, 0.1)]},
	"chaos": {"style": 3, "a": Color(0.21, 0.12, 0.11), "b": Color(0.14, 0.085, 0.085), "grout": Color(0.05, 0.02, 0.02),
		"kerb": Color(0.12, 0.07, 0.07), "slab": Vector2(1.7, 1.7), "ragged": 0.18, "ref": 0.149, "lamp": "spikes",
		"crack": Color(1.0, 0.28, 0.1), "lamp_col": Color(1.0, 0.36, 0.2), "cloth": [Color(0.45, 0.04, 0.05), Color(0.2, 0.05, 0.06)]},
}

## Always paved: the main road from the gate to the keep, and the yard before the keep (metres).
const MAIN_ROAD := [Vector2(0, 42), Vector2(0, 104)]
const MAIN_HALF := 2.7
const YARD := Vector4(0.0, 99.0, 24.0, 14.5)
const STREET_HALF := 1.7
const LANE_HALF := 1.25
## Neighbouring plots joined by a lane once both stand.
const LANES := [["dwelling_1", "dwelling_2"], ["dwelling_3", "dwelling_4"], ["dwelling_4", "relic_vault"],
	["dwelling_3", "relic_vault"]]
## Lamps along the main road (both sides at each y); the gate's braziers stand at y 53 and 60.
const ROAD_LAMPS := [68.0, 79.0, 90.0]
const ROAD_LAMP_X := 4.1
## How long a court takes to spread and a street to be laid, after its building began to rise.
const LAY_DELAY := 0.9
const LAY_TIME := 1.8
## Lamps keep this far (metres) from where the troops stand (TownMuster.PLACES) and from plots.
const CLEAR := 3.2
## Until a building rises on a plot, the garrison camps there: one of Saša's painted objects
## (assets/art/objects) stands on each empty plot (supply tents, shrines, gun pits, Ork scrap
## heaps and fire pits, Chaos skull piles and staves), so a young stronghold is a camp waiting
## to become a town, not an empty plain. When a building rises, its camp fades into the dust.
## By faction, in the order of CAMP_PLOTS; a plot not listed takes them in turn.
const CAMP_PLOTS := ["dwelling_1", "dwelling_2", "dwelling_3", "dwelling_4", "relic_vault", "treasury", "power_hall"]
## The camps by the gate stand a little aside, clear of its standards.
const CAMP_SHIFT := {"dwelling_2": Vector2(-3.5, 1.0), "dwelling_3": Vector2(3.5, 1.0)}
const CAMPS := {
	"sororitas": ["cache", "decor_roadside_shrine", "memorial", "last_well", "hymnal_wall", "cache", "decor_roadside_shrine"],
	"space_marines": ["cache", "sergeants_post", "decor_gun_emplacement", "memorial", "garrison_redoubt", "cache", "last_well"],
	"orks": ["feral_camp", "decor_bonfire", "decor_tank_wreck", "decor_broken_pipes", "decor_skull_pile", "cache", "feral_camp"],
	"chaos": ["field_of_staves", "decor_skull_pile", "waystone", "decor_burning_crater", "iron_graves", "decor_dead_tree", "field_of_staves"],
}
const MAX_SEGS := 32
const MAX_COURTS := 20
const MAX_SHADES := 20
const MAX_LAMPS := 32

static var _mats := {}

var scene: TownScene
var faction := ""
var look := {}
var ground: FabricGround
var mat: ShaderMaterial
## Lamp and Garland nodes on the stage.
var lamps: Array = []
var garlands: Array = []
## Prop nodes on the stage: the camp on each empty plot, by plot id.
var props := {}
## Plots that stand: plot id -> {"w": foot (metres), "width": metres, "bid": building id}.
var plots := {}
## How far each plot's court and street are laid (0..1), and the seconds since it began.
var laid := {}
var _lay_t := {}
var _t := 0.0
var _dirty := true


## Takes the town's scene only: TownLife owns this, and a reference back to it would keep both alive
## after the town closes (both are RefCounted).
func _init(s: TownScene) -> void:
	scene = s
	faction = s.faction
	look = LOOKS.get(faction, LOOKS["sororitas"])
	mat = material_for(faction)
	ground = FabricGround.new()
	ground.fabric = self
	ground.material = mat
	ground.name = "Fabric"
	var base := s.piece_node("base")
	base.add_child(ground)
	base.move_child(ground, 0)


## The paving's material for a faction (town_fabric.gdshader), its look set.
static func material_for(faction_id: String) -> ShaderMaterial:
	if _mats.has(faction_id):
		return _mats[faction_id]
	var lk: Dictionary = LOOKS.get(faction_id, LOOKS["sororitas"])
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/ui/town_fabric.gdshader")
	m.set_shader_parameter("style", float(lk["style"]))
	m.set_shader_parameter("stone_a", lk["a"])
	m.set_shader_parameter("stone_b", lk["b"])
	m.set_shader_parameter("grout", lk["grout"])
	m.set_shader_parameter("kerb", lk["kerb"])
	m.set_shader_parameter("crack", lk.get("crack", Color.BLACK))
	m.set_shader_parameter("slab", lk["slab"])
	m.set_shader_parameter("ragged", float(lk["ragged"]))
	m.set_shader_parameter("hazard", float(lk.get("hazard", 0.0)))
	m.set_shader_parameter("ref_luma", float(lk["ref"]))
	m.set_shader_parameter("lamp_col", lk["lamp_col"])
	_mats[faction_id] = m
	return m


## The point of the town's ground (metres) under a point of the 1600 x 900 screen.
static func ground_at(sp: Vector2) -> Vector2:
	var xc := (sp.x - 800.0) / TownLife.FOCAL
	var yc := (450.0 - sp.y) / TownLife.FOCAL
	var dz := yc * cos(TownLife.PITCH) - sin(TownLife.PITCH)
	if dz > -0.002:
		return Vector2(0.0, 1000.0)
	var t := TownLife.CAM_Z / -dz
	return Vector2(t * xc, t * (yc * sin(TownLife.PITCH) + cos(TownLife.PITCH)))


## The plot a building stands on.
static func plot_of(bid: String) -> String:
	for pid: String in LAYOUT.PLOTS:
		if (LAYOUT.PLOTS[pid]["buildings"] as Array).has(bid):
			return pid
	return ""


## The stronghold's buildings changed (TownScene has already set what it shows): pave the
## plots that stand. One that is rising has its court spread and its street laid.
func set_built(_built: Array) -> void:
	var now := {}
	for bid: String in scene.shown:
		var pid := plot_of(bid)
		if pid == "" or pid == "walls" or pid == "keep":
			continue
		var inf: Dictionary = LAYOUT.TOWNS.get(faction, {}).get("buildings", {}).get(bid, {})
		if inf.is_empty():
			continue
		var w := ground_at(inf["anchor"])
		var r := TownScene.place(faction, bid)
		var width := clampf(r.size.x / TownLife.ppm(Vector3(w.x, w.y, 0.0)), 6.0, 26.0)
		now[pid] = {"w": w, "width": width, "bid": bid}
		if not plots.has(pid):
			var rising := scene._rise.has(bid)
			laid[pid] = 0.0 if rising else 1.0
			_lay_t[pid] = 0.0
	for pid: String in plots:
		if not now.has(pid):
			laid.erase(pid)
			_lay_t.erase(pid)
	plots = now
	_dirty = true
	_rebuild()


func update(delta: float) -> void:
	_t += delta
	for pid: String in laid.keys():
		if float(laid[pid]) >= 1.0:
			continue
		_lay_t[pid] = float(_lay_t[pid]) + delta
		laid[pid] = clampf((float(_lay_t[pid]) - LAY_DELAY) / LAY_TIME, 0.0, 1.0)
		_dirty = true
	if _dirty:
		_dirty = false
		_push()
	for l: Lamp in lamps:
		l.step(delta)
	for g: Garland in garlands:
		g.queue_redraw()


# --- The shapes ---------------------------------------------------------------------------

## The court before a standing plot: [centre, radii] in metres.
func court_of(pid: String) -> Array:
	var p: Dictionary = plots[pid]
	var w: Vector2 = p["w"]
	var width: float = p["width"]
	return [w + Vector2(0.0, 1.2), Vector2(width * 0.56, clampf(width * 0.3, 4.2, 7.5))]


## Where a plot's street leaves its court and where it meets the main road or the yard.
func street_of(pid: String) -> Array:
	if TownLife.DOORS.has(pid):
		var d: Array = TownLife.DOORS[pid]
		var door: Vector2 = d[0]
		var join: Vector2 = d[1]
		return [door, join, Vector2(0.0, join.y)]
	var w: Vector2 = plots[pid]["w"]
	var s := signf(w.x) if absf(w.x) > 0.5 else 1.0
	var door2 := w + Vector2(0.0, -3.0)
	return [door2, Vector2(s * 2.0, door2.y - 1.0)]


## Where a lane leaves a plot: its door (where the town's walkers go in), or its court's front.
func lane_end(pid: String) -> Vector2:
	if TownLife.DOORS.has(pid):
		return TownLife.DOORS[pid][0]
	return (court_of(pid)[0] as Vector2) + Vector2(0.0, -3.0)


## Where a plot's foot is shaded: [centre, radii].
func shade_of(pid: String) -> Array:
	var p: Dictionary = plots[pid]
	var w: Vector2 = p["w"]
	var width: float = p["width"]
	return [w + Vector2(0.0, 3.0), Vector2(width * 0.6, width * 0.36)]


func _push() -> void:
	var segs := PackedVector4Array()
	var seg_w := PackedVector4Array()
	var courts := PackedVector4Array()
	var court_k := PackedFloat32Array()
	var shades := PackedVector4Array()
	var shade_k := PackedFloat32Array()
	segs.append(Vector4(MAIN_ROAD[0].x, MAIN_ROAD[0].y, MAIN_ROAD[1].x, MAIN_ROAD[1].y))
	seg_w.append(Vector4(MAIN_HALF, 1.0, 0, 0))
	courts.append(YARD)
	court_k.append(1.0)
	for pid: String in plots:
		var k: float = laid.get(pid, 1.0)
		var c := court_of(pid)
		courts.append(Vector4(c[0].x, c[0].y, c[1].x, c[1].y))
		court_k.append(clampf(k * 1.6, 0.0, 1.0))
		var s := shade_of(pid)
		shades.append(Vector4(s[0].x, s[0].y, s[1].x, s[1].y))
		shade_k.append(0.34 * clampf(k * 3.0, 0.0, 1.0))
		# The street is laid from the main road towards the court.
		var pts := street_of(pid)
		pts.reverse()
		var total := 0.0
		for i in range(1, pts.size()):
			total += (pts[i] as Vector2).distance_to(pts[i - 1])
		var reach := total * clampf((k - 0.2) / 0.8, 0.0, 1.0)
		var run := 0.0
		for i in range(1, pts.size()):
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var len := a.distance_to(b)
			var part := clampf((reach - run) / maxf(len, 0.01), 0.0, 1.0)
			run += len
			segs.append(Vector4(a.x, a.y, b.x, b.y))
			seg_w.append(Vector4(STREET_HALF, part, 0, 0))
	for pair: Array in LANES:
		if plots.has(pair[0]) and plots.has(pair[1]):
			var k2 := minf(float(laid.get(pair[0], 1.0)), float(laid.get(pair[1], 1.0)))
			var a2 := lane_end(pair[0])
			var b2 := lane_end(pair[1])
			segs.append(Vector4(a2.x, a2.y, b2.x, b2.y))
			seg_w.append(Vector4(LANE_HALF, k2, 0, 0))
	# The keep's rock casts its shade on the yard.
	shades.append(Vector4(0.0, 117.0, 26.0, 8.0))
	shade_k.append(0.3)
	var lamp_v := PackedVector4Array()
	for l: Lamp in lamps:
		if l.lit > 0.0 and lamp_v.size() < MAX_LAMPS:
			lamp_v.append(Vector4(l.at.x, l.at.y, l.reach, 0.45 * l.lit))
	_set_array("segs", segs, MAX_SEGS)
	_set_array("seg_w", seg_w, MAX_SEGS)
	_set_array("courts", courts, MAX_COURTS)
	_set_floats("court_k", court_k, MAX_COURTS)
	_set_array("shades", shades, MAX_SHADES)
	_set_floats("shade_k", shade_k, MAX_SHADES)
	_set_array("lamps", lamp_v, MAX_LAMPS)
	mat.set_shader_parameter("seg_count", mini(segs.size(), MAX_SEGS))
	mat.set_shader_parameter("court_count", mini(courts.size(), MAX_COURTS))
	mat.set_shader_parameter("shade_count", mini(shades.size(), MAX_SHADES))
	mat.set_shader_parameter("lamp_count", mini(lamp_v.size(), MAX_LAMPS))
	# How far each lamp's street has been laid: it is lit once the paving reaches it.
	for l: Lamp in lamps:
		l.want = 1.0 if l.plot == "" else (1.0 if float(laid.get(l.plot, 1.0)) >= l.when else 0.0)


func _set_array(key: String, v: PackedVector4Array, n: int) -> void:
	var out := v.duplicate()
	if out.size() > n:
		out.resize(n)
	while out.size() < n:
		out.append(Vector4.ZERO)
	mat.set_shader_parameter(key, out)


func _set_floats(key: String, v: PackedFloat32Array, n: int) -> void:
	var out := v.duplicate()
	out.resize(n)
	mat.set_shader_parameter(key, out)


# --- Lamps and garlands ---------------------------------------------------------------------

## Puts lamps along the main road and each standing plot's street, and the garlands across the
## main road. Lamps already standing stay lit.
func _rebuild() -> void:
	var want := {}   # key -> [at, plot, when]
	for y: float in ROAD_LAMPS:
		for s in [-1.0, 1.0]:
			want["road:%d:%d" % [int(y), int(s)]] = [Vector2(s * ROAD_LAMP_X, y), "", 0.0]
	for pid: String in plots:
		var pts := street_of(pid)
		pts.reverse()
		# One lamp where the street leaves the main road and one where it reaches the court.
		var a: Vector2 = pts[0]
		var b: Vector2 = pts[pts.size() - 1]
		var mid: Vector2 = pts[1] if pts.size() > 2 else a.lerp(b, 0.5)
		var dir := (b - a).normalized()
		var side := dir.orthogonal() * (STREET_HALF + 0.9)
		var spots := [[mid + side, 0.55], [b.lerp(mid, 0.35) - side, 0.9]]
		for i in spots.size():
			var at: Vector2 = spots[i][0]
			if _clear(at, pid):
				want["%s:%d" % [pid, i]] = [at, pid, float(spots[i][1])]
	for l: Lamp in lamps.duplicate():
		if not want.has(l.key):
			lamps.erase(l)
			l.queue_free()
	for key: String in want:
		if lamps.any(func(l): return l.key == key):
			continue
		var w: Array = want[key]
		var l := Lamp.new()
		l.fabric = self
		l.key = key
		l.at = w[0]
		l.plot = w[1]
		l.when = w[2]
		l.kind = String(look["lamp"])
		l.phase = randf() * TAU
		l.depth = TownLife.depth_of(Vector3(l.at.x, l.at.y, 0.0))
		var rising: bool = l.plot != "" and float(laid.get(l.plot, 1.0)) < 1.0
		l.lit = 0.0 if rising else 1.0
		l.want = l.lit
		scene._stage.add_child(l)
		l.setup()
		lamps.append(l)
	_place_props()
	if garlands.is_empty():
		for y: float in ROAD_LAMPS.slice(1):
			var g := Garland.new()
			g.fabric = self
			g.a = Vector2(-ROAD_LAMP_X, y)
			g.b = Vector2(ROAD_LAMP_X, y)
			g.depth = TownLife.depth_of(Vector3(0.0, y + 0.1, 0.0))
			g.seed_v = randf() * 10.0
			scene._stage.add_child(g)
			garlands.append(g)
	scene.sort_stage()


## Pitches a camp on every empty plot; a plot whose building is rising has its camp fade.
func _place_props() -> void:
	var picks: Array = CAMPS.get(faction, CAMPS["sororitas"])
	var order: Array = CAMP_PLOTS.duplicate()
	for pid: String in LAYOUT.PLOTS:
		if not order.has(pid):
			order.append(pid)
	for i in order.size():
		var pid: String = order[i]
		if pid == "keep" or pid == "walls" or not LAYOUT.PLOTS.has(pid):
			continue
		var empty := not plots.has(pid)
		if empty and not props.has(pid):
			var inf := {}
			for bid: String in LAYOUT.PLOTS[pid]["buildings"]:
				inf = LAYOUT.TOWNS.get(faction, {}).get("buildings", {}).get(bid, {})
				if not inf.is_empty():
					break
			var tex := Art.tex("objects", String(picks[i % picks.size()]))
			if inf.is_empty() or tex == null:
				continue
			var pr := Prop.new()
			pr.fabric = self
			pr.tex = tex
			pr.at = ground_at(inf["anchor"]) + Vector2(0.0, 1.5) + CAMP_SHIFT.get(pid, Vector2.ZERO)
			pr.width = clampf(float(LAYOUT.PLOTS[pid].get("foot", 9.0)) * 1.15, 7.5, 12.0) * (0.8 if CAMP_SHIFT.has(pid) else 1.0)
			pr.depth = TownLife.depth_of(Vector3(pr.at.x, pr.at.y, 0.0))
			scene._stage.add_child(pr)
			pr.setup(TownLife.glow_material(faction))
			props[pid] = pr
		elif not empty and props.has(pid):
			var old: Prop = props[pid]
			props.erase(pid)
			if scene._rise.is_empty():
				old.queue_free()
			else:
				old.leaving = true


## Whether a lamp at `at` keeps clear of the troops' places, the gate's standards and every
## plot but its own.
func _clear(at: Vector2, own: String) -> bool:
	for p: Vector2 in TownMuster.PLACES:
		if at.distance_to(p) < CLEAR or at.distance_to(Vector2(-p.x, p.y)) < CLEAR:
			return false
	for pid: String in plots:
		if pid == own:
			continue
		var c := court_of(pid)
		var q: Vector2 = (at - c[0]) / (c[1] as Vector2)
		if q.length() < 1.05:
			return false
	return absf(at.x) > MAIN_HALF + 0.6


## A lamp of the town: where it stands, which plot's street it lights (none for the main road),
## and how far along that street's laying it is lit.
class Lamp:
	extends Node2D
	var fabric: TownFabric
	var key := ""
	var at := Vector2.ZERO
	var plot := ""
	var when := 0.0
	var kind := "candles"
	var phase := 0.0
	var depth := 0.0
	var lit := 1.0
	var want := 1.0
	var reach := 4.2
	var flame: FxSheet
	var glow: LampGlow

	func setup() -> void:
		glow = LampGlow.new()
		glow.lamp = self
		glow.material = TownLife._additive()
		add_child(glow)
		if kind in ["barrel", "spikes"]:
			var sheet := "town_flame_warp" if kind == "spikes" else "town_flame"
			if FxSheet.has(sheet):
				flame = FxSheet.new()
				add_child(flame)
				flame.play(sheet, true, true)
		_place()

	func step(delta: float) -> void:
		var was := lit
		lit = move_toward(lit, want, delta * 1.5)
		if was != lit:
			fabric._dirty = true
		if flame != null:
			flame.modulate.a = lit
			flame.visible = lit > 0.02
		queue_redraw()
		glow.queue_redraw()

	## The lamp's height (metres) to its light.
	func top_h() -> float:
		match kind:
			"lumen": return 3.4
			"barrel": return 1.15
			"spikes": return 2.3
		return 2.6

	func _place() -> void:
		if flame != null:
			var p3 := Vector3(at.x, at.y, top_h() - 0.1)
			flame.position = TownLife.to_screen(p3)
			flame.px_scale = clampf(TownLife.ppm(p3) * 0.026, 0.18, 0.6)

	func _draw() -> void:
		var p3 := Vector3(at.x, at.y, 0.0)
		var k := TownLife.ppm(p3)
		var foot := TownLife.to_screen(p3)
		var top := TownLife.to_screen(Vector3(at.x, at.y, top_h()))
		var iron := Color(0.11, 0.1, 0.1)
		var rim := Color(0.42, 0.36, 0.3)
		# Its shadow on the ground, cast away from the sun (upper left).
		draw_set_transform(foot + Vector2(0.35 * k, 0.05 * k), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 0.55 * k, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var w := maxf(1.5, 0.13 * k)
		match kind:
			"barrel":
				var bw := 0.75 * k
				var r := Rect2(top.x - bw / 2.0, top.y, bw, foot.y - top.y)
				draw_rect(r, Color(0.3, 0.16, 0.08))
				draw_rect(Rect2(r.position, Vector2(bw * 0.28, r.size.y)), Color(0.42, 0.24, 0.12))
				for f in [0.22, 0.75]:
					draw_rect(Rect2(r.position.x, r.position.y + r.size.y * f, bw, maxf(1.0, 0.07 * k)), Color(0.12, 0.09, 0.07))
				draw_set_transform(Vector2(top.x, top.y), 0.0, Vector2(1.0, 0.3))
				draw_circle(Vector2.ZERO, bw / 2.0, Color(0.95, 0.45, 0.12, 0.9 * lit + 0.1))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"spikes":
				draw_line(foot, top, iron, w * 1.2)
				draw_line(foot + Vector2(-w * 0.3, 0), top + Vector2(-w * 0.3, 0), Color(0.3, 0.12, 0.1), maxf(1.0, w * 0.3))
				var bw := 0.8 * k
				var bowl := PackedVector2Array([top + Vector2(-bw * 0.5, -0.1 * k), top + Vector2(bw * 0.5, -0.1 * k), top + Vector2(bw * 0.25, 0.3 * k), top + Vector2(-bw * 0.25, 0.3 * k)])
				draw_colored_polygon(bowl, Color(0.14, 0.08, 0.07))
				for sx in [-0.5, -0.17, 0.17, 0.5]:
					var b0: Vector2 = top + Vector2(sx * bw, -0.1 * k)
					draw_colored_polygon(PackedVector2Array([b0 + Vector2(-0.05 * k, 0), b0 + Vector2(0.05 * k, 0), b0 + Vector2(sx * 0.2 * k, -0.45 * k)]), Color(0.32, 0.2, 0.12))
			"lumen":
				draw_line(foot, top, iron, w)
				draw_line(foot + Vector2(-w * 0.35, 0), top + Vector2(-w * 0.35, 0), rim, maxf(1.0, w * 0.3))
				var arm := top + Vector2(0.45 * k, 0.05 * k)
				draw_line(top, arm, iron, maxf(1.2, w * 0.7))
				# A lumen in an iron cage under a little gilded hood.
				var c0 := arm + Vector2(0.0, 0.24 * k)
				draw_line(arm, c0, iron, maxf(1.0, 0.05 * k))
				draw_circle(c0, 0.16 * k, Color(0.9, 0.94, 1.0).lerp(Color(0.3, 0.32, 0.36), 1.0 - lit))
				draw_colored_polygon(PackedVector2Array([arm + Vector2(-0.24 * k, 0.1 * k), arm + Vector2(0.24 * k, 0.1 * k), arm + Vector2(0.0, -0.06 * k)]), Color(0.6, 0.47, 0.22))
			_:
				# An iron candle stand: a post, a crossbar and three candles.
				draw_line(foot, top, iron, w)
				draw_line(foot + Vector2(-w * 0.35, 0), top + Vector2(-w * 0.35, 0), rim, maxf(1.0, w * 0.3))
				var bar := 0.5 * k
				draw_line(top + Vector2(-bar, 0), top + Vector2(bar, 0), iron, maxf(1.2, w * 0.7))
				for cx in [-bar, 0.0, bar]:
					var c0: Vector2 = top + Vector2(cx, 0) - Vector2(0, (0.25 if cx == 0.0 else 0.0) * k)
					draw_line(c0, c0 - Vector2(0, 0.3 * k), Color(0.92, 0.86, 0.72), maxf(1.2, 0.09 * k))
				draw_circle(top + Vector2(0, -0.12 * k), 0.12 * k, Color(0.55, 0.42, 0.2))


## A lamp's light: a soft halo round its flame or glass, flickering.
class LampGlow:
	extends Node2D
	var lamp: Lamp

	func _draw() -> void:
		if lamp.lit <= 0.01:
			return
		var p3 := Vector3(lamp.at.x, lamp.at.y, lamp.top_h())
		var k := TownLife.ppm(p3)
		var c := TownLife.to_screen(p3)
		var t := lamp.fabric._t
		var f := 0.82 + 0.1 * sin(t * 7.3 + lamp.phase) + 0.08 * sin(t * 13.1 + lamp.phase * 2.0)
		var col: Color = lamp.fabric.look["lamp_col"]
		var puff: Texture2D = lamp.fabric.scene._puff_tex
		var r := k * (1.5 if lamp.kind != "barrel" else 1.9) * f
		var a := lamp.lit
		match lamp.kind:
			"lumen":
				c += Vector2(0.45 * k, 0.24 * k)
				f = 0.97 + 0.03 * sin(t * 2.0 + lamp.phase)
			"candles":
				for cx in [-0.5, 0.0, 0.5]:
					var cp := c + Vector2(cx * k, (-0.35 if cx == 0.0 else -0.33) * k - (0.25 * k if cx == 0.0 else 0.0))
					var ff := 0.8 + 0.2 * sin(t * (9.0 + cx * 3.0) + lamp.phase + cx * 4.0)
					draw_texture_rect(puff, Rect2(cp - Vector2(0.18, 0.3) * k, Vector2(0.36, 0.5) * k), false, Color(1.0, 0.85, 0.5, 0.9 * a * ff))
					draw_texture_rect(puff, Rect2(cp - Vector2(0.07, 0.14) * k, Vector2(0.14, 0.22) * k), false, Color(1.0, 0.97, 0.85, a * ff))
		draw_texture_rect(puff, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, 0.42 * a * f))
		draw_texture_rect(puff, Rect2(c - Vector2(r, r) * 2.4, Vector2(r, r) * 4.8), false, Color(col, 0.12 * a * f))


## A string of pennants (a chain hung with skulls and rags for Chaos) across the main road,
## between two of its lamps, swaying in the wind.
class Garland:
	extends Node2D
	var fabric: TownFabric
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var depth := 0.0
	var seed_v := 0.0

	func _draw() -> void:
		var h := 3.0 if fabric.look["lamp"] != "lumen" else 3.5
		if fabric.look["lamp"] == "barrel":
			h = 4.2
		var pa := Vector3(a.x, a.y, h)
		var pb := Vector3(b.x, b.y, h)
		var k := TownLife.ppm(pa)
		var t := fabric._t
		var cloth: Array = fabric.look["cloth"]
		var chaos: bool = fabric.look["lamp"] == "spikes"
		var orks: bool = fabric.look["lamp"] == "barrel"
		if orks:
			# Ork scrap poles hold the line up where there is no lamp post to.
			for p in [a, b]:
				var f0 := TownLife.to_screen(Vector3(p.x, p.y, 0.0))
				var f1 := TownLife.to_screen(Vector3(p.x, p.y, h + 0.2))
				draw_line(f0, f1, Color(0.2, 0.13, 0.08), maxf(1.5, 0.16 * k))
		var n := 22
		var pts := PackedVector2Array()
		var sway := sin(t * 0.9 + seed_v) * 0.25
		for i in n + 1:
			var u := float(i) / n
			var sag := 4.0 * u * (1.0 - u) * 1.1
			var p3 := pa.lerp(pb, u) + Vector3(0.0, sway * sag * 0.6, -sag)
			pts.append(TownLife.to_screen(p3))
		draw_polyline(pts, Color(0.08, 0.07, 0.06) if not chaos else Color(0.25, 0.2, 0.18), maxf(1.0, 0.05 * k))
		for i in range(1, n):
			if i % 2 == (1 if chaos else 0):
				continue
			var p: Vector2 = pts[i]
			var col: Color = cloth[(i / 2) % cloth.size()]
			var flap := sin(t * 3.1 + i * 0.9 + seed_v) * 0.18
			var w := 0.36 * k
			var ln := 0.62 * k
			if chaos:
				# A skull or a rag on the chain.
				if (i / 2) % 2 == 0:
					draw_circle(p + Vector2(0, 0.16 * k), 0.15 * k, Color(0.72, 0.66, 0.56))
					draw_circle(p + Vector2(-0.05 * k, 0.15 * k), 0.035 * k, Color(0.1, 0.05, 0.04))
					draw_circle(p + Vector2(0.05 * k, 0.15 * k), 0.035 * k, Color(0.1, 0.05, 0.04))
				else:
					var tip := p + Vector2(flap * ln, ln * 1.2)
					draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.4, 0), p + Vector2(w * 0.4, 0), tip + Vector2(w * 0.2, 0), tip]), col)
				continue
			var tip2 := p + Vector2(flap * ln, ln)
			if orks:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.5, 0), p + Vector2(w * 0.5, 0), tip2 + Vector2(w * 0.4, 0), tip2 + Vector2(-w * 0.4, 0)]), col)
			else:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.5, 0), p + Vector2(w * 0.5, 0), tip2]), col)
				draw_line(p + Vector2(-w * 0.5, 0), p + Vector2(w * 0.5, 0), col.lightened(0.3), maxf(1.0, 0.04 * k))


## One of Saša's painted objects standing in the town: its picture on its foot, as wide as
## its spot, a shadow under it and the light of its fires and candles glowing.
class Prop:
	extends Node2D
	var fabric: TownFabric
	var tex: Texture2D
	var at := Vector2.ZERO
	var width := 7.0
	var depth := 0.0
	var fade := 1.0
	var leaving := false
	var _glow: PropGlow

	func setup(glow_mat: Material) -> void:
		_glow = PropGlow.new()
		_glow.prop = self
		_glow.material = glow_mat
		add_child(_glow)

	func _process(delta: float) -> void:
		if leaving:
			# Its building rises in its place: it sinks into the dust.
			fade = maxf(0.0, fade - delta * 1.2)
			queue_redraw()
			_glow.queue_redraw()
			if fade <= 0.0:
				queue_free()

	func rect() -> Rect2:
		var p3 := Vector3(at.x, at.y, 0.0)
		var k := TownLife.ppm(p3)
		var foot := TownLife.to_screen(p3)
		var w := width * k
		var h := w * float(tex.get_height()) / float(tex.get_width())
		# The paintings stand on a patch of ground; its middle is about a fifth up the picture.
		return Rect2(foot - Vector2(w / 2.0, h * 0.8), Vector2(w, h))

	func _draw() -> void:
		var r := rect()
		var foot := TownLife.to_screen(Vector3(at.x, at.y, 0.0))
		draw_set_transform(foot + Vector2(r.size.x * 0.06, 0.0), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, r.size.x * 0.42, Color(0, 0, 0, 0.28 * fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(tex, r, false, Color(1, 1, 1, fade))


class PropGlow:
	extends Node2D
	var prop: Prop

	func _draw() -> void:
		draw_texture_rect(prop.tex, prop.rect(), false, Color(1, 1, 1, prop.fade))


## The paving itself: one rectangle over the ground, drawn by town_fabric.gdshader.
class FabricGround:
	extends Node2D
	var fabric: TownFabric

	func _draw() -> void:
		# From the far edge of the town (where the keep stands) to the foot of the screen.
		var top := TownLife.to_screen(Vector3(0.0, 150.0, 0.0)).y - 4.0
		draw_rect(Rect2(Vector2(-40.0, top), Vector2(TownScene.SIZE.x + 80.0, TownScene.SIZE.y - top + 40.0)), Color.WHITE)
