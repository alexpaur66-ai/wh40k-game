class_name TownMuster
extends RefCounted
## The stronghold's troops standing in its town (decision 0043): every stack of the garrison
## stands as its battle model (Art.figure, FigureRig) on the open ground before the dwellings
## on the left of the main road, and a visiting hero stands with its army on the right, so a
## glance at the town tells who holds it (Saša's play-test, 11 December: "soldier models
## should be visible in the town").
##   - Recruited troops come out of the door of the dwelling that mustered them and march to
##     their place; a stack moved from the garrison to the hero (or back) crosses the road to
##     its new place; a stack that leaves fades away.
##   - Each stack stands still and breathes, and now and then one raises its weapons.
##   - Everything stands in the town's world (metres) and is drawn on TownScene's stage among
##     the buildings, far to near, with TownLife's camera (TownLife.to_screen, ppm, depth_of).
## A unit with neither a battle model nor a cut-out does not stand.

## How tall a stack's picture stands, in metres (a battle model paints a group of three, so
## this is the group's height, drawn bigger than life as the town's walkers are); a machine
## (tier 4) and a hero stand taller.
const STAND_H := 5.2
const BIG := 1.25
const HERO := 1.15
## Where the stacks stand: the garrison's on the left of the main road, the visiting army's on
## the right, the first place nearest the road. The front rank stands before the dwellings; a
## second rank, further back, takes the rest. In metres of the town's world, clear of the main
## road, the gate's standards (x 8.2, y 53.5) and the crowd that lines the road in a triumph.
const PLACES := [Vector2(17.0, 54.0), Vector2(22.2, 55.2), Vector2(27.4, 56.4), Vector2(32.6, 57.6),
	Vector2(19.6, 59.6), Vector2(24.8, 60.8), Vector2(30.0, 62.0), Vector2(35.2, 63.4)]
## How fast troops march to their place (metres a second) and fade in or out (per second).
const MARCH := 4.5
const FADE := 1.8
## The gate, where troops from elsewhere come in (they climb into view from below).
const GATE := Vector2(0.0, 46.0)
## The most pictures a stack stands as in the town, so hosts keep to their places.
const TOWN_HOST := 12

var scene: TownScene
var faction := ""
var look := {}
## The stacks standing in the town: Stand nodes on the stage.
var stands: Array = []
var _first := true


func _init(s: TownScene) -> void:
	scene = s
	faction = s.faction
	look = TownLife.LOOK.get(faction, TownLife.LOOK["sororitas"])


## Who stands in the town: the garrison's stacks (an Array of {unit, count}) and the
## visiting hero (a hero Dictionary, or null) with its army. The town's buildings say from
## which door new troops come.
func set_troops(garrison: Array, hero, built: Array, available := {}) -> void:
	if scene.life != null:
		scene.life.set_stock(available)
	var want: Array = []   # [key, unit or hero figure id, place, is_hero, big, models]
	var left := 0
	for st: Dictionary in garrison:
		var uid := String(st.get("unit", ""))
		if left < PLACES.size() and _has_figure(uid):
			want.append([uid, uid, Vector2(-PLACES[left].x, PLACES[left].y), false, _big(uid), int(st.get("count", 1))])
			left += 1
	if hero != null:
		var right := 0
		var hid := "hero_" + String(hero.get("class_id", ""))
		if _has_figure(hid):
			want.append(["hero:%d" % int(hero.get("id", 0)), hid, PLACES[0], true, false, 1])
			right = 1
		for st: Dictionary in hero.get("army", []):
			var uid := String(st.get("unit", ""))
			if right < PLACES.size() and _has_figure(uid):
				want.append([uid, uid, PLACES[right], false, _big(uid), int(st.get("count", 1))])
				right += 1
	# The stacks already standing keep standing, and walk to their new place if it moved;
	# the nearest stand of the same troop answers, so a stack moved across walks across.
	var free := stands.filter(func(s): return is_instance_valid(s) and not s.leaving)
	var placed: Array = []
	for w: Array in want:
		var best: Stand = null
		var best_d := INF
		for s: Stand in free:
			if s.key != w[0]:
				continue
			var d: float = s.at.distance_to(w[2])
			if d < best_d:
				best = s
				best_d = d
		if best != null:
			free.erase(best)
			best.go_to(w[2])
			if not w[3]:
				_muster_host(best, String(w[1]), int(w[5]), w[4])
			placed.append(best)
			continue
		var s := _stand(w[0], w[1], w[3], w[4], int(w[5]))
		if s == null:
			continue
		var home: Vector2 = w[2]
		s.face_home(home)
		if _first:
			s.at = home
			s.fade = 1.0
		else:
			# New troops come out of their dwelling's door, or in at the gate.
			s.at = _door_of(String(w[1]), built)
			s.path = [home] if s.at == GATE else [_join_of(String(w[1]), built), home]
			s.fade = 0.0
		s.home = home
		placed.append(s)
	for s: Stand in free:
		s.leaving = true
	stands = placed + free
	_first = false


func _has_figure(id: String) -> bool:
	return id != "" and (not Art.figure(id).is_empty() or Art.cutout(id) != null)


func _big(uid: String) -> bool:
	return int(GameData.units.get(uid, {}).get("tier", 1)) >= 4


func _stand(key: String, fig_id: String, is_hero: bool, big: bool, models := 1) -> Stand:
	var n := 1 if is_hero else pictures_for(fig_id, models, big)
	var rig := _rig(fig_id, n, is_hero)
	if rig == null:
		return null
	var s := Stand.new()
	s.name = "Stand_" + key.replace(":", "_")
	s.key = key
	s.rig = rig
	s.tok = TownLife.LifeToken.new()
	s.tok.big = big
	s.height = STAND_H * (BIG if big else 1.0) * (HERO if is_hero else 1.0)
	s.rim = look.get("rim", Color(0, 0, 0, 0.5))
	s.modulate = look.get("tint", Color.WHITE)
	s.flourish_t = randf_range(4.0, 14.0)
	s.pictures = n
	scene._stage.add_child(s)
	return s


## How many pictures a stack of `models` stands as in the town (decision 0052): a host in ranks
## as on the battlefield (FigureRig.host_pictures), up to TOWN_HOST, so a garrison of sixty Boyz
## is a crowd and a lone Dreadnought stands alone.
static func pictures_for(uid: String, models: int, big: bool) -> int:
	var per := 1 if uid in FigureRig.ONE_TO_A_PICTURE else 3
	return mini(FigureRig.host_pictures(maxi(1, models), per, big), TOWN_HOST)


func _rig(fig_id: String, n: int, is_hero: bool) -> FigureRig:
	var fig := Art.figure(fig_id)
	if not fig.is_empty():
		return FigureRig.from_sheet(fig, 1, Art.figure_masks(fig_id)) if is_hero or n <= 1 else FigureRig.host(fig, Art.figure_masks(fig_id), n)
	if Art.cutout(fig_id) != null:
		var row := Art.cutout_row(fig_id)
		if is_hero or n <= 1:
			return FigureRig.from_cutout(Art.cutout(fig_id), Art.cutout_mask(fig_id), float(row.get("face", 1)), 1)
		return FigureRig.host({}, {}, n, Art.cutout(fig_id), Art.cutout_mask(fig_id), float(row.get("face", 1)))
	return null


## A stack whose numbers changed stands as a host of its new size.
func _muster_host(s: Stand, fig_id: String, models: int, big: bool) -> void:
	var n := pictures_for(fig_id, models, big)
	if n == s.pictures:
		return
	var rig := _rig(fig_id, n, false)
	if rig != null:
		s.rig = rig
		s.pictures = n


## The door of the dwelling in this town that musters `uid`, or the gate.
func _door_of(uid: String, built: Array) -> Vector2:
	var d := _dwelling_door(uid, built)
	return (TownLife.DOORS[d][0] as Vector2) if d != "" else GATE


## Where that dwelling's road meets the main road.
func _join_of(uid: String, built: Array) -> Vector2:
	var d := _dwelling_door(uid, built)
	return (TownLife.DOORS[d][1] as Vector2) if d != "" else GATE


func _dwelling_door(uid: String, built: Array) -> String:
	for bid: String in built:
		if int(GameData.building(bid).get("tier", 0)) > 0 and GameData.dwelling_units(faction, bid).has(uid):
			var door := bid.trim_suffix("b")
			if TownLife.DOORS.has(door):
				return door
	return ""


## A stack standing in the town, or marching to its place, or leaving.
class Stand:
	extends Node2D
	var key := ""
	var rig: FigureRig
	var tok: TownLife.LifeToken
	var height := 5.2          # metres
	var rim := Color(0, 0, 0, 0.5)
	var at := Vector2.ZERO     # where it stands on the ground (metres)
	var home := Vector2.ZERO   # its place
	var path: Array = []       # points still to march
	var fade := 1.0
	var leaving := false
	var depth := 0.0
	var flourish_t := 8.0
	var pictures := 1
	var _pose_t := 0.0
	var _clock := 0.0
	var _stride := 0.0

	## Marches to a new place (a stack moved across, or moved up a rank).
	func go_to(p: Vector2) -> void:
		if p.distance_to(home) < 0.01:
			return
		home = p
		path = [p]

	## Faces the main road from its place.
	func face_home(p: Vector2) -> void:
		tok.face = 1.0 if p.x < 0.0 else -1.0

	func _process(delta: float) -> void:
		_clock += delta
		var moving := false
		if not path.is_empty():
			var target: Vector2 = path[0]
			var step := TownMuster.MARCH * delta
			var to := target - at
			if to.length() <= step:
				at = target
				path.remove_at(0)
			else:
				at += to.normalized() * step
				moving = true
				var sx := TownLife.to_screen(Vector3(target.x, target.y, 0)).x - TownLife.to_screen(Vector3(at.x, at.y, 0)).x
				if absf(sx) > 0.5:
					tok.face = signf(sx)
			if path.is_empty():
				face_home(home)
		if leaving:
			fade = maxf(0.0, fade - delta * TownMuster.FADE)
			if fade <= 0.0:
				queue_free()
				return
		elif fade < 1.0:
			fade = minf(1.0, fade + delta * TownMuster.FADE)
		# Now and then a stack raises its weapons, as troops on parade do.
		if not moving:
			flourish_t -= delta
			if flourish_t <= 0.0:
				flourish_t = randf_range(9.0, 20.0)
				_pose_t = 0.9
		_pose_t = maxf(0.0, _pose_t - delta)
		_stride += delta * (9.0 if moving else 0.0)
		tok.pose = "move" if moving else ("attack" if _pose_t > 0.0 else "idle")
		tok.lean = sin(_stride) * 0.03 if moving else 0.0
		tok.alpha = fade
		var p3 := Vector3(at.x, at.y, 0.0)
		depth = TownLife.depth_of(p3)
		tok.pos = TownLife.to_screen(p3)
		queue_redraw()

	func _draw() -> void:
		var p3 := Vector3(at.x, at.y, 0.0)
		var h := height * TownLife.ppm(p3)
		var feet := tok.pos
		var bob := absf(sin(_stride)) * h * 0.02
		draw_set_transform(feet + Vector2(h * 0.06, 0), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, h * 0.3, Color(0, 0, 0, 0.34 * fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# A host's ranks stand about two metres apart (the battlefield's hex).
		rig.draw(self, tok, feet - Vector2(0, bob), h, h * 1.3, 2.2 * TownLife.ppm(p3), _clock, 1.0, rim)
