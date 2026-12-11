class_name FigureRig
extends RefCounted
## A battle figure on the battlefield, animated in code (decision 0020). One rig per stack or hero.
##
## It draws either a real battle model (pose sheets BM-*, Art.figure: one picture per pose) or,
## until that is painted, the figure cut out of the unit's painting (Art.cutout: one picture for
## every pose). Either way the picture is laid on a strip of quads that the rig bends and squashes
## every frame, so even a single picture strides, winds up, lunges, reels and falls:
##   - waiting, it breathes and its upper body sways a little;
##   - marching, it leans into its stride, stretches as it rises and squashes as it lands;
##   - striking, it crouches before the blow, bends into the lunge and leaves a smear behind;
##   - hit, it flashes white, bends away from the blow and springs back;
##   - falling, it topples backwards (a machine shudders and sinks instead), chars from the
##     feet up and sinks into the ash.
## A squad cut from a painting of one model shows up to three figures (cutouts.json "squad"), and
## one of them falls each time the squad loses its share of models. A pose sheet already shows a group.
##
## The rig reads the token's state, which the battle's animations set (pose, lean, lift, offset,
## flash, burn, alpha, face); it keeps its own clocks so it needs nothing else from them.

const ROWS := 6
## How strongly the code bends a cut-out, which has no poses of its own, and a real model, whose
## poses already lean and strike.
const BEND_CUTOUT := 1.7
const BEND_SHEET := 0.6
## Where the figures of a squad stand: [across, in figure widths; back, in hexes; size]. The one in
## front comes last.
const FORMATION := {
	1: [[0.0, 0.0, 1.0]],
	2: [[-0.34, -0.22, 0.86], [0.18, 0.06, 1.0]],
	3: [[-0.46, -0.3, 0.8], [0.44, -0.26, 0.82], [0.0, 0.08, 1.0]],
}

static var _indices := PackedInt32Array()

var poses := {}              # pose -> Texture2D (a cut-out has only "idle")
var mask: Texture2D          # the cut-out's silhouette in white, for the outline and the flash
var masks := {}              # a battle model's: pose -> its silhouette (Art.figure_masks), or empty
var painted_face := 1.0      # which way the picture faces (1 right)
var cutout := false
var squad := 1

var _clock := 0.0            # seconds of battle time (follows the battle speed)
var _last_now := -1.0
var _pose := ""
var _pose_since := 0.0
var _prev_at := Vector2.INF
var _vel := Vector2.ZERO
var _prev_lift := 0.0
var _lift_vel := 0.0
var _land_at := -9.0
var _trail: Array = []       # [clock, at, lift] of the last moments, for the smear of a lunge
var _figs: Array = []        # one per figure: {dx, dy, k, phase, fell}
var _shown := 0


## A rig for a real battle model: `fig` is Art.figure(id), `silhouettes` Art.figure_masks(id). Saša's
## pose sheets paint a squad as a group of three, so a sheet stands once; `figures` > 1 is for a sheet
## that shows one model.
static func from_sheet(fig: Dictionary, figures := 1, silhouettes := {}) -> FigureRig:
	var r := FigureRig.new()
	r.poses = fig
	r.masks = silhouettes
	r.squad = clampi(figures, 1, 3)
	r._place()
	return r


## A rig for a figure cut out of a painting: Art.cutout(id) and its row in CutoutTable.
static func from_cutout(tex: Texture2D, silhouette: Texture2D, face: float, figures: int) -> FigureRig:
	var r := FigureRig.new()
	r.poses = {"idle": tex}
	r.mask = silhouette
	r.painted_face = face
	r.cutout = true
	r.squad = clampi(figures, 1, 3)
	r._place()
	return r


func _place() -> void:
	_figs.clear()
	for f: Array in FORMATION[squad]:
		_figs.append({"dx": float(f[0]), "dy": float(f[1]), "k": float(f[2]), "phase": randf() * TAU, "fell": -1.0})
	_shown = squad


## The picture's size in pixels for a figure `h` tall.
func width_for(h: float) -> float:
	var tex: Texture2D = poses["idle"]
	var ts := tex.get_size()
	return h * ts.x / maxf(1.0, ts.y)


## Draws the token's figures standing at `pivot` (the ground under it). `h` is a figure's height
## and `max_w` caps its width (a wide group painting is shrunk to fit its hex); `hex` is the
## battlefield's hex size, `now` the scene's clock and `speed` the battle speed; `rim` colours the
## outline (black, or gold for the one whose turn it is).
func draw(ci: CanvasItem, t, pivot: Vector2, h: float, max_w: float, hex: float, now: float, speed: float, rim: Color) -> void:
	_tick(t, now, speed)
	h *= [1.0, 1.0, 0.92, 0.82][squad]     # three in a hex stand a little smaller
	var w := width_for(h)
	if w > max_w:
		h *= max_w / w
		w = max_w
	var alive: bool = t.alive
	var count: int = t.count
	var start: int = t.start
	if alive:
		sync_losses(count, start)
	# Back figures first, so the front one stands before them.
	var order := range(_figs.size())
	order.sort_custom(func(a, b): return float(_figs[a]["dy"]) < float(_figs[b]["dy"]))
	for i: int in order:
		var f: Dictionary = _figs[i]
		var fell: float = f["fell"]
		var dying := not alive or fell >= 0.0
		var since := (_clock - fell) if fell >= 0.0 else (_clock - _pose_since - 0.08 * (squad - 1 - i) if _pose == "death" else 0.0)
		if fell >= 0.0 and since > 1.4:
			continue
		var at := pivot + Vector2(float(f["dx"]) * w, float(f["dy"]) * hex)
		var k: float = f["k"]
		var leader := i == _figs.size() - 1
		if not leader:
			at.y += float(t.lift) * 0.3        # the ones behind rise a little less
		var a: float = t.alpha
		if fell >= 0.0:
			a *= clampf(1.0 - (since - 0.8) / 0.6, 0.0, 1.0)
		elif f.has("rose"):
			a *= clampf((_clock - float(f["rose"])) / 0.35, 0.0, 1.0)   # a figure healed back fades in
		_draw_one(ci, t, at, h * k, w * k, float(f["phase"]), dying, maxf(0.0, since), a, rim, leader)


## Lets a squad's figures fall, or stand again, to match `count` of its `start` models: the back
## figures fall first and the one in front stands to the last; a squad healed or raised gets its
## fallen figures back, the last to fall first.
func sync_losses(count: int, start: int) -> void:
	if squad <= 1:
		return
	var want := standing(squad, count, start)
	while _shown > want:
		_shown -= 1
		_figs[squad - _shown - 1]["fell"] = _clock
	while _shown < want:
		var f: Dictionary = _figs[squad - _shown - 1]
		f["fell"] = -1.0
		f["rose"] = _clock
		_shown += 1


## How many figures of the squad stand now.
func shown() -> int:
	return _shown


## How many of a squad's `figures` still stand with `count` of its `start` models left: one falls
## each time it loses its share, and the last stands while any model lives.
static func standing(figures: int, count: int, start: int) -> int:
	if count <= 0:
		return 0
	return clampi(ceili(float(figures) * float(count) / float(maxi(1, start))), 1, figures)


func _tick(t, now: float, speed: float) -> void:
	if _last_now < 0.0:
		_last_now = now
	var dt := clampf(now - _last_now, 0.0, 0.1) * maxf(0.1, speed)
	_last_now = now
	_clock += dt
	var pose: String = t.pose
	if pose != _pose:
		_pose = pose
		_pose_since = _clock
	var at: Vector2 = t.pos + t.offset
	var lift: float = t.lift
	if _prev_at != Vector2.INF and dt > 0.0:
		_vel = _vel.lerp((at - _prev_at) / dt, 0.5)
		var lv := (lift - _prev_lift) / dt
		if _lift_vel < -250.0 and lift <= 0.5 and _prev_lift > 0.5:
			_land_at = _clock
		_lift_vel = lerpf(_lift_vel, lv, 0.5)
	_prev_at = at
	_prev_lift = lift
	_trail.push_front([_clock, at, lift])
	while _trail.size() > 2 and _clock - float(_trail[-1][0]) > 0.12:
		_trail.pop_back()


func _draw_one(ci: CanvasItem, t, pivot: Vector2, h: float, w: float, phase: float, dying: bool, since: float, a: float, rim: Color, leader: bool) -> void:
	if a <= 0.01:
		return
	var face: float = t.face
	var big: bool = t.big
	var bend := 0.0          # how far the top of the figure leans, as a share of its height (+ right)
	var sy := 1.0            # squash (< 1) and stretch (> 1), from the feet
	var tilt := 0.0          # a fall, about the feet
	var sink := 0.0          # how much of it has gone into the ground
	var kick := BEND_CUTOUT if cutout else BEND_SHEET
	var pose_t := _clock - _pose_since
	if not dying:
		# Breath and a slow sway of the upper body.
		sy *= 1.0 + 0.014 * sin(_clock * 1.7 + phase)
		bend += 0.014 * sin(_clock * 0.83 + phase * 1.7)
		# Whatever lean the battle gives it (a stride, a wind-up, a lunge).
		bend += float(t.lean) * kick
		# Leaning into fast movement, stretched by it; stretched as it rises, squashed as it lands.
		bend += clampf(_vel.x / 2600.0, -0.14, 0.14) * (1.0 if cutout else 0.5)
		sy *= 1.0 + clampf(absf(_lift_vel) / 3200.0, 0.0, 0.1)
		sy *= 1.0 + clampf(absf(_vel.x) / 9000.0, 0.0, 0.05) * (1.0 if leader else 0.5)
		var land := _clock - _land_at
		if land < 0.3:
			sy *= 1.0 - 0.14 * exp(-land * 14.0)
		if _pose == "attack" and pose_t < 0.12:
			# Gathering itself before the blow.
			sy *= 1.0 - 0.07 * sin(pose_t / 0.12 * PI)
		elif _pose == "hit":
			# Reels away from the blow and springs back.
			var e := exp(-pose_t * 7.0)
			bend -= face * 0.2 * e * cos(pose_t * 19.0) * (1.0 if cutout else 0.5)
			sy *= 1.0 - 0.09 * exp(-pose_t * 12.0)
	else:
		if big:
			# A machine shudders, leans a little and sinks into the ash.
			bend += sin(since * 55.0) * 0.03 * exp(-since * 3.0)
			tilt = -face * 0.12 * _ease(since / 0.5)
			sink = 0.42 * _ease((since - 0.15) / 1.1)
		elif cutout:
			# Topples backwards, bounces once and sinks.
			var fall := _ease(since / 0.42)
			tilt = -face * 1.28 * fall + face * 0.08 * sin(clampf((since - 0.42) / 0.2, 0.0, 1.0) * PI)
			sy *= 1.0 - 0.12 * fall
			sink = 0.3 * _ease((since - 0.6) / 0.8)
		else:
			# A real model lies in its own death pose; it only sinks.
			sink = 0.35 * _ease((since - 0.6) / 0.8)
	var pose_name := "death" if dying else (_pose if poses.has(_pose) else "idle")
	var tex: Texture2D = poses.get(pose_name, poses["idle"])
	var sil: Texture2D = mask
	if not masks.is_empty():
		sil = masks.get(pose_name, masks["idle"])
	if cutout:
		tex = poses["idle"]
		sil = mask
	# The picture faces where the token faces.
	var mirror := face * painted_face
	var burn: float = t.burn
	if dying:
		burn = maxf(burn, clampf((since - 0.55) / 0.6, 0.0, 0.85))
	var pts := _strip(pivot, w, h, bend, sy, tilt, sink)
	var uvs := _uvs(mirror, sink)
	var cols := PackedColorArray()
	var flash: float = t.flash if not dying else 0.0
	var flash_col: Color = t.flash_col
	for j in ROWS + 1:
		var s := float(j) / ROWS
		var c := Color.WHITE
		if flash > 0.01 and sil == null:
			# A painted model without a silhouette: it takes the blow's colour instead.
			c = c.lerp(flash_col.lightened(0.45), clampf(flash, 0.0, 1.0) * 0.75)
		if burn > 0.0:
			c = c.lerp(Color(0.1, 0.07, 0.05), clampf((burn * 1.15 - s) / 0.25, 0.0, 1.0) * minf(1.0, burn * 1.4))
		if not leader:
			c = c.darkened(0.12)
		c.a = a
		cols.append(c)
		cols.append(c)
	var rid := ci.get_canvas_item()
	var idx := _tri_indices()
	# An outline: the silhouette four times, a little offset, under the figure.
	if sil != null and rim.a > 0.0 and not dying:
		var rc := PackedColorArray()
		rc.resize(pts.size())
		rc.fill(Color(rim, rim.a * a))
		for o in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.2)]:
			ci.draw_set_transform(o)
			RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, rc, uvs, PackedInt32Array(), PackedFloat32Array(), sil.get_rid())
		ci.draw_set_transform(Vector2.ZERO)
	# A smear behind a fast lunge or leap: the figure as it was a moment ago.
	if leader and not dying and _vel.length() > 420.0:
		var now_at: Vector2 = _trail[0][1]
		for g in [[0.035, 0.3], [0.07, 0.15]]:
			var past := _sample(_clock - float(g[0]))
			if past.is_empty():
				continue
			var d: Vector2 = past[1] - now_at + Vector2(0, float(t.lift) - float(past[2]))
			var gc := PackedColorArray()
			gc.resize(pts.size())
			gc.fill(Color(1.0, 0.92, 0.8, a * float(g[1])))
			ci.draw_set_transform(d)
			RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, gc, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
		ci.draw_set_transform(Vector2.ZERO)
	RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
	# The flash of a blow: the silhouette in white (or the blow's colour) over the figure.
	if flash > 0.02 and sil != null:
		var fc := PackedColorArray()
		fc.resize(pts.size())
		fc.fill(Color(Color.WHITE.lerp(flash_col.lightened(0.5), 0.35), clampf(flash, 0.0, 1.0) * 0.85 * a))
		RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, fc, uvs, PackedInt32Array(), PackedFloat32Array(), sil.get_rid())


## The figure's strip: ROWS + 1 pairs of points from the feet up, bent, squashed, tipped and sunk.
func _strip(pivot: Vector2, w: float, h: float, bend: float, sy: float, tilt: float, sink: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var sx := 1.0 + (1.0 - sy) * 0.6
	var half := w * 0.5 * sx
	var rot := Transform2D(tilt, Vector2.ZERO)
	for j in ROWS + 1:
		var s := float(j) / ROWS
		var y := -s * (1.0 - sink) * h * sy
		var x := bend * h * pow(s, 1.6)
		pts.append(pivot + rot * Vector2(x - half, y))
		pts.append(pivot + rot * Vector2(x + half, y))
	return pts


func _uvs(mirror: float, sink: float) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	var u0 := 0.0 if mirror > 0.0 else 1.0
	for j in ROWS + 1:
		var s := sink + (1.0 - sink) * float(j) / ROWS
		uvs.append(Vector2(u0, 1.0 - s))
		uvs.append(Vector2(1.0 - u0, 1.0 - s))
	return uvs


static func _tri_indices() -> PackedInt32Array:
	if _indices.is_empty():
		for j in ROWS:
			var l := j * 2
			_indices.append_array(PackedInt32Array([l, l + 1, l + 3, l, l + 3, l + 2]))
	return _indices


## Where the token was `when` (from the trail), or [] if that is longer ago than the trail keeps.
func _sample(when: float) -> Array:
	for p: Array in _trail:
		if float(p[0]) <= when:
			return p
	return []


static func _ease(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
