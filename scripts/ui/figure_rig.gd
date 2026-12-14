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
## A large stack stands as a host (idea S1): up to HOST_MAX pictures in ranks on its hex, smaller the
## more there are, thinning as it takes losses. The one in front leads and is drawn as above; the
## ranks behind are drawn as sheared rectangles, which the renderer draws in a handful of calls
## (tools/dev/host_bench.gd), follow the leader a moment late, take up its pose one after another
## and fall one by one as the stack loses its share of models.
##
## Decision 0052 makes the host live more: a host of twelve pictures or more carries its side's
## standard in its ranks (two from thirty); every figure fires its own shot when the stack shoots
## (fire); a blow ripples through the ranks from the side it came from; figures now and then raise
## their weapons or shift their feet; a mauled stack stoops; a marching host kicks up dust; the
## victors cheer ("cheer" pose); and the fallen stay where they fell for the rest of the battle
## (draw_fallen), the dead lying in their death pose and a machine as a burnt-out hulk.
##
## A hero of renown has an escort (idea M2, HeroHonours): a banner bearer and honour guards in its
## faction's elite figures, standing behind the hero, following its poses and falling with it.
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

## The most pictures a host shows, and the most for big machines (one machine to a picture).
const HOST_MAX := 64
const BIG_MAX := 6
## How a host is shown (decision 0058). "ranks": every picture of the host the same small size, as
## decision 0052 drew it. "vanguard": the picture in front stands nearly as large as a figure alone
## and the ranks behind it stand in shadow, so the eye reads the unit first and the crowd second.
## "few": at most FEW_MAX larger pictures. The player picks in the settings, or with H on the
## battlefield; "ranks" until then.
const HOST_STYLES := ["ranks", "vanguard", "few"]
const HOST_STYLE_NAMES := {"ranks": "Ranks", "vanguard": "Vanguard", "few": "Few and large"}
const FEW_MAX := 12
const VANGUARD_K := 0.86       # the front picture beside a figure standing alone
const VANGUARD_SHADE := 0.34   # how much darker the ranks behind it stand
static var host_style := "ranks"
## A host of this many pictures carries its standard in its ranks; one of BANNER_TWO, two.
const BANNER_AT := 12
const BANNER_TWO := 30
## How long after it falls a figure is laid on the ground as one of the fallen, and the most
## fallen a stack leaves (a stack raised and cut down again adds more).
const BODY_AT := 1.25
const BODY_MAX := 96
## How far behind the leader each rank of a host marches, in seconds of battle time.
const RANK_LAG := 0.024
## How far a host stands toward the enemy from its hex's centre, in hexes: the back rank of a side
## stands at the field's edge, and the panels beside the field would hide it.
const HOST_LEAN := 0.2
## Battle models whose pose sheet paints one model, not a group of three: a host of them shows a
## picture for each model.
const ONE_TO_A_PICTURE := ["ancient", "ancient_at_stair", "ancient_chaos", "ancient_ork", "carnifex",
	"chained_one", "deff_dread", "defiler", "dreadnought", "exorcist", "great_unclean_one", "helbrute",
	"hive_tyrant", "killa_kans", "land_raider", "lascannon_turrets", "necron_overlord",
	"paragon_warsuits", "patriarch", "penitent_engine", "sentry_guns"]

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
var _figs: Array = []        # one per figure: {dx, dy, k, phase, fell}; the leader last
var _order: Array = []       # indices of _figs from the back rank to the front
var _shown := 0
var _prev_pose := "idle"     # the pose before this one: the ranks of a host take up a new pose late
var _ranks := 1
## The hero's escort (HeroHonours.escort): [{poses, masks, dx, dy, k, phase, delay, banner}], dx and
## dy in hexes from the hero's feet, k its size beside the hero's.
var escort: Array = []
var banner := {}             # {"col": Color, "emblem": Texture2D, "trim": Color}: the bearer's standard
var _fired := -9.0           # when the stack last fired (fire), on the rig's clock
var _fire_dir := Vector2.RIGHT
var _fire_col := Color(1.0, 0.85, 0.5)
## The fallen left on the field: [{at, h, w, tex, mirror, tilt, sink, char, fig, born}] in the
## battlefield's coordinates (draw_fallen), so they stay where they fell when the stack moves on.
var _fallen: Array = []
var _baked := {}             # index into _figs -> it lies among the fallen
var _whole_dead := false     # the whole stack has fallen and lies among the fallen
var _bodies_at := -9.0       # when draw_fallen last ran: the battlefield shows the fallen
var _frame_dt := 0.0
var _moved := false
var _read := false
var _half_w := 1.0           # half the host's width, in hexes (the ripple of a blow runs across it)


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


## A rig for a stack of `models` drawn as a host: `pictures` (host_pictures) pictures of its battle
## model, or of the figure cut out of its painting when `fig` is empty.
static func host(fig: Dictionary, silhouettes: Dictionary, pictures: int, cut: Texture2D = null, cut_mask: Texture2D = null, face := 1.0) -> FigureRig:
	var r := FigureRig.new()
	if fig.is_empty():
		r.poses = {"idle": cut}
		r.mask = cut_mask
		r.painted_face = face
		r.cutout = true
	else:
		r.poses = fig
		r.masks = silhouettes
	r.squad = clampi(pictures, 1, HOST_MAX)
	r._place()
	return r


## How many pictures a stack of `models` shows when each picture paints `per_picture` of them: one
## for each picture's worth up to six, then fewer than that as the host grows: about 23 for sixty
## models, 53 for five hundred, HOST_MAX from about twelve hundred (BIG_MAX for big machines, one
## to a picture).
static func host_pictures(models: int, per_picture: int, big := false) -> int:
	if models <= 0:
		return 1
	var n := ceili(float(models) / float(maxi(1, per_picture)))
	if big:
		return clampi(n, 1, BIG_MAX)
	if n <= 6:
		return n
	return clampi(int(round(6.0 + 14.0 * log(float(n) / 6.0))), 6, FEW_MAX if host_style == "few" else HOST_MAX)


## How large a figure of a squad or host of `n` pictures stands beside one standing alone.
static func size_k(n: int) -> float:
	if n <= 3:
		return [1.0, 1.0, 0.92, 0.82][maxi(n, 0)]
	if host_style == "few":
		return lerpf(0.78, 0.6, clampf(log(float(n) / 3.0) / log(float(FEW_MAX) / 3.0), 0.0, 1.0))
	return lerpf(0.76, 0.42, clampf(log(float(n) / 3.0) / log(float(HOST_MAX) / 3.0), 0.0, 1.0))


## How much larger than its ranks a host's front picture stands: 1 but for a vanguard, whose front
## picture is VANGUARD_K of a figure standing alone however small the ranks behind it are.
func lead_k() -> float:
	if squad <= 3 or host_style != "vanguard":
		return 1.0
	return maxf(1.0, VANGUARD_K / (size_k(squad) * float(_figs[-1]["k"])))


func _place() -> void:
	_figs.clear()
	if squad <= 3:
		for f: Array in FORMATION[squad]:
			_figs.append({"dx": float(f[0]), "dy": float(f[1]), "k": float(f[2]), "phase": randf() * TAU, "fell": -1.0, "rank": 0, "delay": 0.0})
	else:
		_figs = _host_layout(squad)
	_order = range(_figs.size())
	_order.sort_custom(func(a, b): return float(_figs[a]["dy"]) < float(_figs[b]["dy"]))
	_shown = squad
	_half_w = 0.2
	for f: Dictionary in _figs:
		_half_w = maxf(_half_w, absf(float(f["dx"])))


## A host of n > 3 pictures in ranks, the front rank nearest the eye: [{dx, dy, k, ...}] with dx and dy
## in hexes from the stack's feet. The block is wider and deeper the more there are (at most about
## 2.2 hexes by 1, so it keeps to its hex's neighbourhood), odd ranks are set half a file over, and
## every figure is nudged a little so the ranks look marched, not printed. The order of the list
## is the order they fall in: random, the leader (front and centre) last.
func _host_layout(n: int) -> Array:
	_ranks = clampi(ceili(sqrt(float(n) / 2.3)), 2, 7)
	var per := ceili(float(n) / float(_ranks))
	var f := clampf(float(n - 4) / float(HOST_MAX - 4), 0.0, 1.0)
	var width := lerpf(1.25, 2.6, sqrt(f))
	var depth := lerpf(0.42, 1.15, sqrt(f))
	var gap := width / float(per)
	var out: Array = []
	var left := n
	var lead := -1
	for r in _ranks:
		var m := mini(per, left)
		left -= m
		var y := -depth * float(r) / float(_ranks - 1)
		for i in m:
			var x := (float(i) - float(m - 1) / 2.0) * gap + (gap * 0.5 if r % 2 == 1 else 0.0)
			var fig := {"dx": x + randf_range(-0.14, 0.14) * gap, "dy": y + randf_range(-0.045, 0.045),
				"k": 1.0 - 0.045 * r, "phase": randf() * TAU, "fell": -1.0, "rank": r,
				"delay": 0.03 * r + randf_range(0.0, 0.07), "host": true}
			if r == 0 and (lead < 0 or absf(x) < absf(float(out[lead]["dx"]))):
				lead = out.size()
			out.append(fig)
	var leader: Dictionary = out[lead]
	out.remove_at(lead)
	out.shuffle()
	leader["dx"] = 0.0
	leader["dy"] = 0.07
	leader["k"] = 1.14
	leader["delay"] = 0.0
	# The standard is carried in the second rank, toward the middle; a great host carries two.
	var want := (2 if n >= BANNER_TWO else 1) if n >= BANNER_AT else 0
	var bearers: Array = out.filter(func(x): return int(x["rank"]) == 1)
	bearers.sort_custom(func(a, b): return absf(float(a["dx"])) < absf(float(b["dx"])))
	for i in mini(want, bearers.size()):
		var b: Dictionary = bearers[i * maxi(1, bearers.size() / 2) if i > 0 else 0]
		b["banner"] = true
	# Each figure's own clock for its idle business: raising its weapon, shifting its feet.
	for x: Dictionary in out:
		x["fidget"] = randf_range(2.0, 9.0)
	out.append(leader)
	return out


## The size of the figure in front (a host's leader) for a figure `h` tall that may be `max_w` wide,
## as draw() stands it: where the turn marker floats.
func lead_size(h: float, max_w: float) -> Vector2:
	h *= size_k(squad)
	if squad > 3:
		max_w *= size_k(squad)
	var w := width_for(h)
	if w > max_w:
		h *= max_w / w
		w = max_w
	var k: float = _figs[-1]["k"] if squad > 3 else 1.0
	return Vector2(w, h) * k * lead_k()


## How much ground the host covers, in hexes: its width and how deep its ranks go behind its
## feet (0 for a single figure or a squad of up to three).
func footprint() -> Vector2:
	if squad <= 3:
		return Vector2.ZERO
	var lo := 0.0
	var hi := 0.0
	var back := 0.0
	for f: Dictionary in _figs:
		lo = minf(lo, float(f["dx"]))
		hi = maxf(hi, float(f["dx"]))
		back = minf(back, float(f["dy"]))
	return Vector2(hi - lo, -back)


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
	h *= size_k(squad)     # three in a hex stand a little smaller, a host much smaller
	if squad > 3:
		max_w *= size_k(squad)
	var w := width_for(h)
	if w > max_w:
		h *= max_w / w
		w = max_w
	var alive: bool = t.alive
	var count: int = t.count
	var start: int = t.start
	if alive:
		sync_losses(count, start)
		if _whole_dead:
			_rise_again()
	_lay_fallen(t, pivot, h, w, hex)
	if not escort.is_empty():
		_draw_escort(ci, t, pivot, h, hex)
	if squad > 3:
		_draw_host(ci, t, pivot, h, w, hex, rim)
		return
	# Back figures first, so the front one stands before them.
	var order := range(_figs.size())
	order.sort_custom(func(a, b): return float(_figs[a]["dy"]) < float(_figs[b]["dy"]))
	for i: int in order:
		if _laid(i):
			continue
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
		var idx := squad - _shown - 1
		var f: Dictionary = _figs[idx]
		f["fell"] = -1.0
		f["rose"] = _clock
		_unlay(idx)
		_shown += 1


## A stack stood again in another host style in the middle of a battle (decision 0058) takes over
## from the rig it replaces: the fallen that one left on the field stay where they lie, and the
## models lost so far are down already, so no figure falls a second time. The old bodies belong
## to no figure of the new ranks: a stack healed afterwards gets its figures back, the bodies stay.
func take_over(old: FigureRig, count: int, start: int) -> void:
	_clock = old._clock
	_last_now = old._last_now
	_pose = old._pose
	_prev_pose = old._prev_pose
	_pose_since = old._pose_since
	_bodies_at = old._bodies_at
	for body: Dictionary in old._fallen:
		var lying := body.duplicate()
		lying["fig"] = -1
		lying["whole"] = false
		_fallen.append(lying)
	if squad <= 1:
		return
	var want := standing(squad, count, start)
	while _shown > want:
		_shown -= 1
		var idx := squad - _shown - 1
		_figs[idx]["fell"] = _clock - 60.0   # long down
		_baked[idx] = {}                     # counted among the fallen: neither drawn standing nor laid again


## How many figures of the squad stand now.
func shown() -> int:
	return _shown


## How many of a squad's `figures` still stand with `count` of its `start` models left: one falls
## each time it loses its share, and the last stands while any model lives.
static func standing(figures: int, count: int, start: int) -> int:
	if count <= 0:
		return 0
	return clampi(ceili(float(figures) * float(count) / float(maxi(1, start))), 1, figures)


## Moves the rig's clock to the scene's `now` once a frame, whoever asks first (draw or
## draw_fallen); `_frame_dt` keeps the step for the one who reads the motion.
func _advance(now: float, speed: float) -> void:
	if _last_now < 0.0:
		_last_now = now
	if now == _last_now and _moved:
		return
	_frame_dt = clampf(now - _last_now, 0.0, 0.1) * maxf(0.1, speed)
	_last_now = now
	_clock += _frame_dt
	_moved = true
	_read = false


func _tick(t, now: float, speed: float) -> void:
	_advance(now, speed)
	var dt := 0.0 if _read else _frame_dt
	_read = true
	var pose: String = t.pose
	if pose != _pose:
		_prev_pose = _pose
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
	var keep_trail := 0.12
	if squad > 3:
		keep_trail = maxf(keep_trail, RANK_LAG * _ranks + 0.03)
	if not escort.is_empty():
		keep_trail = maxf(keep_trail, 0.16)
	while _trail.size() > 2 and _clock - float(_trail[-1][0]) > keep_trail:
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
	var cheer := 0.0
	var shot := -1.0
	if not dying:
		# Breath and a slow sway of the upper body; a mauled stack stoops and pants.
		var hurt := _hurt(t)
		sy *= 1.0 + (0.014 + 0.02 * hurt) * sin(_clock * (1.7 + 1.6 * hurt) + phase)
		bend += 0.014 * sin(_clock * 0.83 + phase * 1.7)
		sy *= 1.0 - 0.06 * hurt
		bend += face * 0.05 * hurt
		if _pose == "cheer":
			cheer = _cheer(phase)
			pivot.y -= cheer * h * 0.09
		shot = _clock - _fired - 0.02
		if shot >= 0.0 and shot < 0.14:
			bend -= face * 0.06 * (1.0 - shot / 0.14)   # the recoil of its shot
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
	if cheer > 0.2 and poses.has("attack"):
		pose_name = "attack"      # the victors raise their weapons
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
	if shot >= 0.0 and shot < 0.14 and not dying:
		_muzzle(ci, pivot, h, w, face, shot, a, 1.2)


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


# --- Volleys, cheers and the fallen (decision 0052) -------------------------------------

## The stack shoots toward `dir`: every figure fires its own shot, the ranks a moment apart, in
## the colour `col` of its tracers.
func fire(dir: Vector2, col := Color(1.0, 0.85, 0.5)) -> void:
	_fired = _clock
	_fire_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	_fire_col = col


## A figure's muzzle flash and the first span of its tracer, `since` seconds into its shot: a hot
## glow at the gun and a streak running out toward the target. `at` is the figure's feet.
func _muzzle(ci: CanvasItem, at: Vector2, h: float, w: float, face: float, since: float, a: float, size: float) -> void:
	var x := since / 0.14
	var gun := at + Vector2(face * w * 0.3, -h * 0.56)
	var soft := FxLayer.soft_tex()
	var r := w * 0.34 * size * (1.0 - 0.5 * x)
	var hot := Color(_fire_col.lightened(0.55), (1.0 - x) * 0.95 * a)
	ci.draw_texture_rect(soft, Rect2(gun - Vector2(r, r), Vector2(r, r) * 2.0), false, hot)
	ci.draw_texture_rect(soft, Rect2(gun - Vector2(r, r) * 0.4, Vector2(r, r) * 0.8), false, Color(1, 1, 0.92, (1.0 - x) * a))
	var tail := gun + _fire_dir * w * (0.3 + 2.2 * x)
	var head := gun + _fire_dir * w * (0.9 + 3.4 * x)
	ci.draw_line(tail, head, Color(_fire_col, (1.0 - x) * 0.85 * a), maxf(1.2, w * 0.05 * size), true)


## How mauled the stack is: 0 above 40% of its health, up to 1 near none (the figures stoop).
func _hurt(t) -> float:
	var hf = t.get("hp_frac")
	if hf == null or not bool(t.alive):
		return 0.0
	return clampf((0.4 - float(hf)) / 0.4, 0.0, 1.0)


## A figure of a cheering host: how high it is in its jump, 0..1.
func _cheer(phase: float) -> float:
	return maxf(0.0, sin(_clock * 6.5 + phase * 2.0))


## How far a figure of a host is off the ground: the step of its march, the hop of a cheer.
func _bob(f: Dictionary, h: float, moving: bool) -> float:
	var phase: float = f["phase"]
	if moving:
		return absf(sin(_clock * 13.0 + phase)) * h * 0.045
	if _pose == "cheer":
		return _cheer(phase) * h * 0.09
	return 0.0


func _laid(i: int) -> bool:
	return _baked.has(i)


## Lays the figures that have begun to fall among the fallen, where they stand now, when the
## battlefield shows the fallen (draw_fallen has run lately): from then on draw_fallen draws them,
## so they stay where they fell. A whole stack in its death pose lies down one by one.
func _lay_fallen(t, pivot: Vector2, h: float, w: float, hex: float) -> void:
	if _clock - _bodies_at > 0.5:
		return
	var all := not bool(t.alive) and String(t.pose) == "death" and float(t.alpha) > 0.05
	var face: float = t.face
	var big: bool = t.big
	for i in _figs.size():
		if _baked.has(i):
			continue
		var f: Dictionary = _figs[i]
		var born: float = f["fell"]
		if born < 0.0:
			if not all:
				continue
			born = _pose_since + (float(f["delay"]) * 4.0 if squad > 3 else 0.08 * (squad - 1 - i))
		var k: float = f["k"]
		var at := pivot
		if squad > 3:
			at += Vector2((float(f["dx"]) + HOST_LEAN * face) * hex, float(f["dy"]) * hex)
		else:
			at += Vector2(float(f["dx"]) * w, float(f["dy"]) * hex)
		var body := {"at": at, "h": h * k, "w": w * k, "face": face, "born": born, "fig": i, "big": big,
			"phase": float(f["phase"]), "whole": all and float(f["fell"]) < 0.0}
		_fallen.append(body)
		_baked[i] = body
		if _fallen.size() > BODY_MAX:
			_fallen.pop_front()   # the oldest is trampled into the ash (it stays hidden)
	if all:
		_whole_dead = true


## A figure stands again (healed or raised): its body leaves the field.
func _unlay(i: int) -> void:
	if _baked.has(i):
		_fallen.erase(_baked[i])
		_baked.erase(i)


## A whole stack raised from the dead: the bodies of its last fall stand up.
func _rise_again() -> void:
	_whole_dead = false
	for body: Dictionary in _fallen.duplicate():
		if bool(body["whole"]):
			_unlay(int(body["fig"]))


## How many of the stack's figures lie on the field.
func fallen_count() -> int:
	return _fallen.size()


## Draws the stack's fallen where they fell, under every standing figure: each topples or sinks as
## it falls, raises a puff of ash as it lands and then lies on, darkened; a machine stays as a
## burnt-out hulk. The battlefield calls it every frame, before its figures (decision 0052).
func draw_fallen(ci: CanvasItem, now: float, speed: float) -> void:
	_advance(now, speed)
	_bodies_at = _clock
	if _fallen.is_empty():
		return
	var soft := FxLayer.soft_tex()
	# The ground under them first, so no stain lies over a body: blood soaking into the ash
	# under the fallen, a scorched patch under a wreck.
	for body: Dictionary in _fallen:
		var since := _clock - float(body["born"])
		if since < 0.35:
			continue
		var bw: float = body["w"] * (0.95 if body["big"] else 0.62)
		var grow := _ease((since - 0.35) / 1.4)
		var stain := Color(0.07, 0.05, 0.04, 0.5) if body["big"] else Color(0.13, 0.03, 0.02, 0.4)
		stain.a *= grow
		var r := Vector2(bw * (0.6 + 0.4 * grow), bw * 0.3 * (0.6 + 0.4 * grow))
		var c: Vector2 = body["at"] + Vector2(-float(body["face"]) * bw * 0.25, -bw * 0.04)
		ci.draw_texture_rect(soft, Rect2(c - r, r * 2.0), false, stain)
	for body: Dictionary in _fallen:
		var since := _clock - float(body["born"])
		var face: float = body["face"]
		var h: float = body["h"]
		var w: float = body["w"]
		var at: Vector2 = body["at"]
		var big: bool = body["big"]
		var tilt := 0.0
		var sink := 0.0
		var tex: Texture2D = poses["idle"]
		var burn := 0.0
		if since >= 0.0:
			if big:
				tilt = -face * 0.12 * _ease(since / 0.5)
				sink = 0.4 * _ease((since - 0.15) / 1.1)
				burn = clampf((since - 0.4) / 0.8, 0.0, 0.55)
			elif cutout:
				tilt = -face * 1.28 * _ease(since / 0.42) + face * 0.08 * sin(clampf((since - 0.42) / 0.2, 0.0, 1.0) * PI)
				sink = 0.18 * _ease((since - 0.6) / 0.8)
				burn = clampf((since - 0.55) / 0.6, 0.0, 0.32)
			else:
				tex = poses.get("death", poses["idle"])
				sink = 0.3 * _ease((since - 0.6) / 0.8)
				burn = clampf((since - 0.55) / 0.6, 0.0, 0.32)
			if since > 0.3 and since < 1.1:
				# The ash it raises as it hits the ground.
				var x := (since - 0.3) / 0.8
				var dw := w * (0.45 + 0.6 * x)
				ci.draw_set_transform_matrix(Transform2D.IDENTITY)
				ci.draw_texture_rect(soft, Rect2(at - Vector2(dw, dw * 0.42) + Vector2(-face * w * 0.2 * x, -h * 0.05), Vector2(dw, dw * 0.42) * 2.0), false, Color(0.5, 0.44, 0.36, 0.32 * (1.0 - x)))
		var mirror := face * (painted_face if cutout else 1.0)
		# Dimmed and warmed toward the ash they lie in, not greyed out.
		var col := Color(0.82, 0.74, 0.68).lerp(Color(0.2, 0.12, 0.09), burn)
		col.a = 0.95 if since < 2.0 else 0.88
		var xf := Transform2D(tilt, at) * Transform2D(Vector2(mirror, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
		var ts := tex.get_size()
		var keep := 1.0 - sink
		ci.draw_set_transform_matrix(xf)
		ci.draw_texture_rect_region(tex, Rect2(-w * 0.5, -h * keep, w, h * keep), Rect2(0, 0, ts.x, ts.y * keep), col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


# --- A host and an escort ---------------------------------------------------------------

## The host's ranks back to front: each rank where the leader was a moment ago, each figure in
## the stack's pose a moment late; the leader in front drawn in full (_draw_one), the rest as
## sheared rectangles, which batch.
func _draw_host(ci: CanvasItem, t, pivot: Vector2, h: float, w: float, hex: float, rim: Color) -> void:
	var alive: bool = t.alive
	var now_at: Vector2 = t.pos + t.offset
	var now_lift: float = t.lift
	var shift: Array = [Vector2.ZERO]
	for r in range(1, _ranks):
		var past := _sample(_clock - RANK_LAG * r)
		if past.is_empty():
			past = _trail[-1]
		shift.append((past[1] as Vector2) - now_at + Vector2(0, now_lift - float(past[2])))
	var moving := _vel.length() > 60.0
	var soft := FxLayer.soft_tex()
	var ground := pivot + Vector2(0, now_lift)
	var lead := _figs.size() - 1
	# Feet in their own small shadows, all first, so no shadow falls over a figure.
	var dust := Color(0.55, 0.47, 0.37, 0.0)
	if moving and alive:
		dust.a = clampf(_vel.length() / 900.0, 0.0, 1.0) * 0.2 * float(t.alpha)
	var behind := -_vel.normalized() if moving else Vector2.ZERO
	for i: int in _order:
		if _laid(i):
			continue
		var f: Dictionary = _figs[i]
		var fell: float = f["fell"]
		if (fell >= 0.0 and _clock - fell > 1.0) or (not alive and t.alpha < 0.3):
			continue
		var g: Vector2 = ground + Vector2((float(f["dx"]) + HOST_LEAN * float(t.face)) * hex, float(f["dy"]) * hex) + (shift[int(f["rank"])] as Vector2) * Vector2(1, 0)
		var sw := w * float(f["k"]) * 0.42
		ci.draw_texture_rect(soft, Rect2(g - Vector2(sw, sw * 0.3), Vector2(sw, sw * 0.3) * 2.0), false, Color(0, 0, 0, 0.42 * float(t.alpha)))
		if dust.a > 0.01 and i % 2 == 0:
			# A marching host kicks up the ash behind it.
			var dw := sw * (1.3 + 0.4 * sin(_clock * 9.0 + float(f["phase"])))
			ci.draw_texture_rect(soft, Rect2(g + behind * sw * 0.9 - Vector2(dw, dw * 0.45), Vector2(dw, dw * 0.45) * 2.0), false, dust)
	for i: int in _order:
		if _laid(i):
			continue
		var f: Dictionary = _figs[i]
		var fell: float = f["fell"]
		var dying := not alive or fell >= 0.0
		var since := 0.0
		if fell >= 0.0:
			since = _clock - fell
		elif not alive and _pose == "death":
			since = _clock - _pose_since - float(f["delay"]) * 4.0
		if dying and fell < 0.0 and since < 0.0 and float(t.alpha) > 0.5:
			dying = false       # the stack is falling: this one has not yet
		if fell >= 0.0 and since > 1.4:
			continue
		var at := pivot + Vector2((float(f["dx"]) + HOST_LEAN * float(t.face)) * hex, float(f["dy"]) * hex)
		var a: float = t.alpha
		if fell >= 0.0:
			a *= clampf(1.0 - (since - 0.8) / 0.6, 0.0, 1.0)
		elif f.has("rose"):
			a *= clampf((_clock - float(f["rose"])) / 0.35, 0.0, 1.0)
		var k: float = f["k"]
		if i == lead:
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			var lk := lead_k()
			_draw_one(ci, t, at, h * k * lk, w * k * lk, float(f["phase"]), dying, maxf(0.0, since), a, rim, true)
			continue
		at += shift[int(f["rank"])]
		_draw_quad(ci, t, poses, masks, mask, cutout, at, h * k, w * k, f, dying, maxf(0.0, since), a, moving, 0.04 + 0.03 * float(f["rank"]) + (VANGUARD_SHADE if host_style == "vanguard" else 0.0))
		if bool(f.get("banner", false)) and not dying and not banner.is_empty():
			# The host's standard, carried in its second rank (decision 0052).
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			var bh := h * k * 0.95
			_draw_banner(ci, at + Vector2(-float(t.face) * w * k * 0.1, -bh * 0.5 - _bob(f, h * k, moving)), bh, float(t.face), a, float(f["phase"]))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## One figure of a host's ranks or a hero's escort as a sheared rectangle: it breathes and sways,
## bobs while marching, takes up the stack's pose `f.delay` late, reels from a blow, and lies in its
## death pose (a cut-out topples) and sinks. `shade` darkens it (the ranks behind are in shadow).
func _draw_quad(ci: CanvasItem, t, pz: Dictionary, mz: Dictionary, cut_mask: Texture2D, cut: bool, at: Vector2, h: float, w: float, f: Dictionary, dying: bool, since: float, a: float, moving: bool, shade: float) -> void:
	if a <= 0.01:
		return
	var phase: float = f["phase"]
	var face: float = t.face
	var kick := BEND_CUTOUT if cut else BEND_SHEET
	var bend := 0.0
	var sy := 1.0
	var tilt := 0.0
	var sink := 0.0
	var bob := 0.0
	var pose := _pose
	var delay: float = f["delay"]
	if _pose == "hit":
		# A blow ripples through the ranks from the side it came from (the side the stack faces).
		var near := clampf((float(f["dx"]) * face / _half_w + 1.0) * 0.5, 0.0, 1.0)
		delay += 0.16 * (1.0 - near)
	var pose_t := _clock - _pose_since - delay
	if pose_t < 0.0:
		pose = _prev_pose
		pose_t = 1.0
	var raise := false
	var shot := -1.0
	if not dying:
		var hurt := _hurt(t)
		sy *= 1.0 + (0.016 + 0.02 * hurt) * sin(_clock * (1.7 + 1.6 * hurt) + phase)
		bend += 0.018 * sin(_clock * 0.83 + phase * 1.7)
		sy *= 1.0 - 0.06 * hurt
		bend += face * 0.05 * hurt
		if pose != "idle":
			bend += float(t.lean) * kick * 0.8
		bob = _bob(f, h, moving)
		if moving:
			bend += clampf(_vel.x / 2600.0, -0.14, 0.14) * (1.0 if cut else 0.5)
		elif pose == "idle" and f.has("fidget"):
			# Now and then a figure raises its weapon or shifts its feet.
			var cyc := fmod(_clock + phase * 3.0, float(f["fidget"]) + 6.0)
			if cyc < 0.6:
				raise = true
				bend += face * 0.06 * sin(cyc / 0.6 * PI) * (1.0 if cut else 0.5)
		elif pose == "cheer":
			raise = _cheer(phase) > 0.2
		if pose == "attack" and pose_t < 0.12:
			sy *= 1.0 - 0.07 * sin(pose_t / 0.12 * PI)
		elif pose == "hit":
			var e := exp(-pose_t * 7.0)
			bend -= face * 0.2 * e * cos(pose_t * 19.0) * (1.0 if cut else 0.5)
			sy *= 1.0 - 0.09 * exp(-pose_t * 12.0)
		shot = _clock - _fired - (0.03 + delay * 1.4 + fmod(phase, 1.0) * 0.14)
		if shot >= 0.0 and shot < 0.14:
			bend -= face * 0.07 * (1.0 - shot / 0.14)
	else:
		var big: bool = t.big
		if big:
			tilt = -face * 0.12 * _ease(since / 0.5)
			sink = 0.42 * _ease((since - 0.15) / 1.1)
		elif cut:
			tilt = -face * 1.28 * _ease(since / 0.42)
			sink = 0.3 * _ease((since - 0.6) / 0.8)
		else:
			sink = 0.35 * _ease((since - 0.6) / 0.8)
	var pose_name := "death" if dying else (pose if pz.has(pose) else "idle")
	if raise and pz.has("attack"):
		pose_name = "attack"
	var tex: Texture2D = pz["idle"] if cut else pz.get(pose_name, pz["idle"])
	var mirror := face * (painted_face if cut else 1.0)
	var burn: float = t.burn
	if dying:
		burn = maxf(burn, clampf((since - 0.55) / 0.6, 0.0, 0.85))
	var v := 1.0 - shade
	var col := Color(v, v, v).lerp(Color(0.1, 0.07, 0.05), burn * 0.85)
	col.a = a
	var sx := 1.0 + (1.0 - sy) * 0.6
	var xf := Transform2D(tilt, at + Vector2(0, -bob)) * Transform2D(Vector2(mirror * sx, 0.0), Vector2(-bend, sy), Vector2.ZERO)
	var ts := tex.get_size()
	var keep := 1.0 - sink
	var rect := Rect2(-w * 0.5, -h * keep, w, h * keep)
	var src := Rect2(0, 0, ts.x, ts.y * keep)
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect_region(tex, rect, src, col)
	var flash: float = t.flash if not dying else 0.0
	if flash > 0.02:
		var sil: Texture2D = cut_mask if cut or mz.is_empty() else mz.get(pose_name, mz["idle"])
		if sil != null:
			var fc: Color = t.flash_col
			var each := 0.55 + 0.45 * absf(sin(phase * 3.0))
			ci.draw_texture_rect_region(sil, rect, Rect2(0, 0, sil.get_size().x, sil.get_size().y * keep), Color(Color.WHITE.lerp(fc.lightened(0.5), 0.35), clampf(flash, 0.0, 1.0) * 0.85 * a * each))
	if shot >= 0.0 and shot < 0.14:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		_muzzle(ci, at - Vector2(0, bob), h, w, face, shot, a, 1.0)


## A hero's escort (HeroHonours.escort): the banner bearer and honour guards stand behind the hero,
## follow its march and its poses a moment late, outlined like the hero, and fall when it falls.
func _draw_escort(ci: CanvasItem, t, pivot: Vector2, h: float, hex: float) -> void:
	var alive: bool = t.alive
	var now_at: Vector2 = t.pos + t.offset
	var now_lift: float = t.lift
	var moving := _vel.length() > 60.0
	var soft := FxLayer.soft_tex()
	var order := range(escort.size())
	order.sort_custom(func(a, b): return float(escort[a]["dy"]) < float(escort[b]["dy"]))
	for j: int in order:
		var e: Dictionary = escort[j]
		var pz: Dictionary = e["poses"]
		var past := _sample(_clock - 0.05 - 0.03 * j)
		if past.is_empty():
			past = _trail[-1]
		var at := pivot + Vector2(float(e["dx"]) * hex * float(t.face), float(e["dy"]) * hex)
		at += (past[1] as Vector2) - now_at + Vector2(0, now_lift - float(past[2]))
		var eh := h * float(e["k"])
		var tex: Texture2D = pz["idle"]
		var ew := eh * tex.get_size().x / maxf(1.0, tex.get_size().y)
		var since := 0.0
		var dying := not alive
		if dying:
			since = _clock - _pose_since - 0.12 * (j + 1)
			if since < 0.0 and float(t.alpha) > 0.5:
				dying = false
		var a: float = t.alpha
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		ci.draw_texture_rect(soft, Rect2(at + Vector2(0, now_lift) - Vector2(ew * 0.45, ew * 0.13), Vector2(ew * 0.9, ew * 0.26)), false, Color(0, 0, 0, 0.5 * a))
		if bool(e.get("banner", false)) and not banner.is_empty():
			_draw_banner(ci, at + Vector2(-float(t.face) * ew * 0.12, -eh * 0.5), eh, float(t.face), a * (1.0 if not dying else clampf(1.0 - since / 0.5, 0.0, 1.0)), float(e["phase"]))
		var mz: Dictionary = e.get("masks", {})
		if not mz.is_empty() and not dying:
			# Outlined like the hero, so the escort reads against the ground.
			var sil: Texture2D = mz.get(_pose, mz["idle"]) if _pose != "death" else mz["idle"]
			var stx: Texture2D = sil
			for o in [Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(0, -1.4), Vector2(0, 1.1)]:
				ci.draw_set_transform_matrix(Transform2D(0.0, at + o) * Transform2D(Vector2(float(t.face), 0), Vector2(0, 1), Vector2.ZERO))
				ci.draw_texture_rect(stx, Rect2(-ew * 0.5, -eh, ew, eh), false, Color(0, 0, 0, 0.45 * a))
		_draw_quad(ci, t, pz, mz, null, false, at, eh, ew, e, dying, maxf(0.0, since), a, moving, 0.06)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The bearer's standard: a pole from its hands, a gilt crossbar and a cloth in the side's colour
## with its faction's emblem, rippling in the wind; `base` is where the hands hold it.
func _draw_banner(ci: CanvasItem, base: Vector2, h: float, face: float, a: float, phase: float) -> void:
	if a <= 0.01:
		return
	var col: Color = banner.get("col", Color(0.5, 0.1, 0.08))
	var trim: Color = banner.get("trim", Color(0.83, 0.65, 0.29))
	var sway := 0.03 * sin(_clock * 0.9 + phase) + clampf(-_vel.x / 5000.0, -0.08, 0.08)
	var top := base + Vector2(sway * h - face * h * 0.06, -h * 1.3)
	var iron := Color(0.12, 0.1, 0.08, a)
	ci.draw_line(base + Vector2(0, h * 0.3), top, iron, maxf(2.0, h * 0.035), true)
	var gold := Color(trim, a)
	var bar := h * 0.21
	ci.draw_line(top + Vector2(-bar, h * 0.04), top + Vector2(bar, h * 0.04), gold, maxf(2.0, h * 0.03), true)
	ci.draw_circle(top + Vector2(0, -h * 0.03), maxf(2.0, h * 0.035), gold)
	# The cloth: rows from the crossbar down, each pushed by a wave that grows toward the hem.
	var rows := 6
	var cw := bar * 1.75
	var ch := h * 0.5
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for j in rows + 1:
		var s := float(j) / rows
		var wave := sin(_clock * 2.6 - s * 3.2 + phase) * h * 0.035 * s - face * s * s * h * 0.05 + sway * h * s * 0.4
		var y := top.y + h * 0.06 + s * ch
		left.append(Vector2(top.x - cw * 0.5 + wave, y))
		right.append(Vector2(top.x + cw * 0.5 + wave, y))
	# A swallowtail hem.
	var hem := Vector2((left[rows].x + right[rows].x) * 0.5, left[rows].y - ch * 0.16)
	var pts := PackedVector2Array()
	pts.append_array(left)
	pts.append(hem)
	var rr := right.duplicate()
	rr.reverse()
	pts.append_array(rr)
	var cols := PackedColorArray()
	for j in rows + 1:
		cols.append(Color(col.lightened(0.08 - 0.05 * j), a))
	cols.append(Color(col.darkened(0.35), a))
	for j in rows + 1:
		cols.append(Color(col.darkened(0.05 * (rows - j)), a))
	ci.draw_polygon(pts, cols)
	var edge := pts.duplicate()
	edge.append(pts[0])
	ci.draw_polyline(edge, Color(trim, 0.85 * a), maxf(1.2, h * 0.014), true)
	var emblem: Texture2D = banner.get("emblem")
	if emblem != null:
		var mid := (left[2] + right[2]) * 0.5
		var es := cw * 0.62
		ci.draw_texture_rect(emblem, Rect2(mid - Vector2(es, es) * 0.5 + Vector2(0, es * 0.18), Vector2(es, es)), false, Color(1.0, 0.92, 0.7, 0.95 * a))
