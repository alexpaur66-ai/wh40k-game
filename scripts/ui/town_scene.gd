class_name TownScene
extends Control
## The stronghold as a place, the way Heroes 4 shows a town (decision 0019): the faction's
## sky and ground, Saša's painting of the keep, and every building the stronghold has
## raised standing on its own plot. A new building rises out of its dust; fires burn on
## braziers, chimneys smoke, warp lights pulse and crows (or burning skulls) cross the sky.
##
## Pictures: res://assets/gen/town/<faction>_<id> (rendered by tools/town/) unless a painted
## res://assets/art/buildings/<faction>_<id> exists, which then stands on the plot's foot.
## Where each goes: scripts/ui/town_layout.gd. Effects: assets/fx/town_* (FxSheet).
##
## Built in the 1600 x 900 game screen; the window scales it with everything else.
##
## The sky and the ground are TownGround's (decision 0026): painted from the terrain and
## battle paintings, the sky in layers that drift at their own pace, tinted by the day.
##
## Each picture (the ground, the walls, the keep, every building) is its own Piece on the
## stage, drawn far to near, with the light of its windows and fires added over it by a
## glow pass (glow_pass.gdshader, decision 0024) so a nearer building hides a farther
## one's glow. TownLife (decision 0024) fills the town with life: its garrison walks the
## roads among the pieces, banners stream from the wall towers, searchlights, gunships
## and far gunfire move in the sky, ash drifts down and smoke climbs from the keep. The
## banners are its holder's (set_flag); a taken town's come down and the taker's go up, and
## a victor's host marches through it (TownLife.fall and parade, Triumph, decision 0037).

signal building_clicked(building_id: String)

const LAYOUT := preload("res://scripts/ui/town_layout.gd")
const SIZE := Vector2(1600, 900)
const RISE_TIME := 1.6
## Each faction's effects (assets/fx/<name>, tools/fx/sets/town.json).
const FX := {
	"sororitas": {"flame": "town_flame", "glow": "town_glow_holy", "build": "town_build_holy", "critter": "town_crow", "smoke": Color(0.42, 0.36, 0.33), "dust": Color(0.66, 0.56, 0.45)},
	"space_marines": {"flame": "town_flame", "glow": "town_glow_blue", "build": "town_build_blue", "critter": "town_crow", "smoke": Color(0.4, 0.41, 0.44), "dust": Color(0.56, 0.57, 0.6)},
	"orks": {"flame": "town_flame", "glow": "town_glow_waaagh", "build": "town_build_boom", "critter": "town_crow", "smoke": Color(0.3, 0.25, 0.21), "dust": Color(0.5, 0.41, 0.32)},
	"chaos": {"flame": "town_flame_warp", "glow": "town_glow_warp", "build": "town_build_warp", "critter": "town_skull", "smoke": Color(0.22, 0.14, 0.15), "dust": Color(0.36, 0.2, 0.19)},
}

var faction := ""
var town_name := ""
## Building ids drawn now, one per plot at most.
var shown: Array = []
var hover := ""

var _town := {}
var _rise := {}  # building id -> seconds since it began to rise
var _masks := {}  # building id -> Image for clicks (quarter size)
var _fx := {}  # building id -> effect nodes
var _smoke_at: Array = []  # [Vector2, depth scale]
var _puffs: Array = []  # {p, v, age, life, r, and c (colour) for dust}
var _puff_tex: Texture2D
var _t := 0.0
var _shake := 0.0
var _next_critter := 3.0
var _tag: PanelContainer
var _tag_label: Label
var _stage: Node2D  # the pieces and the walkers, far to near
var _pieces := {}  # "base", "keep" or building id -> Piece
var _front: Node2D  # smoke and dust in front of everything
var _glow_mat: ShaderMaterial
var _shadow_mat: ShaderMaterial  # clouds' shadows over the ground and all on it (TownGround)
var life: TownLife
var _tint := Color.WHITE  # the day's light (TownGround.day_tint)


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	_puff_tex = gt


func setup(faction_id: String, built: Array) -> void:
	faction = faction_id
	_town = LAYOUT.TOWNS.get(faction, {})
	life = TownLife.new()
	_glow_mat = TownLife.glow_material(faction)
	_shadow_mat = TownGround.shadow_material(faction)
	life.make_sky(self)
	_stage = Node2D.new()
	_stage.name = "Stage"
	add_child(_stage)
	_front = FrontLayer.new()
	_front.scene = self
	add_child(_front)
	_add_piece("base", -INF)
	_add_piece("keep", -5000.0)
	_tag = UIKit.plaque("", 15)
	_tag.custom_minimum_size.x = 0
	_tag.visible = false
	_tag_label = _tag.get_child(0)
	add_child(_tag)
	life.setup(self, built)
	set_built(built, false)


## Shows what the stronghold has built. New buildings rise with dust when `animate`.
func set_built(built: Array, animate := true) -> void:
	var now: Array = []
	for pid in LAYOUT.PLOTS:
		var ids: Array = LAYOUT.PLOTS[pid]["buildings"]
		var pick := ""
		for bid in ids:
			if built.has(bid):
				pick = bid  # later ones in the list grow out of earlier ones
		if pick != "" and has_picture(pick):
			now.append(pick)
	for bid in shown:
		if not now.has(bid):
			_drop_fx(bid)
			_remove_piece(bid)
	for bid in now:
		if shown.has(bid):
			continue
		_add_piece(bid, float(_info(bid).get("z", 0.0)))
		# A building that replaces another on its plot (the Great Shrine) rises too.
		if animate:
			_rise[bid] = 0.0
			_build_burst(bid)
		else:
			_start_fx(bid)
	shown = now
	if life != null:
		life.set_built(built)
	sort_stage()
	queue_redraw()


## Whose banners fly over the town (decision 0037): the faction of the side that holds it, or
## "neutral" for a garrison nobody leads. The town's own faction until set.
func set_flag(flag_faction: String) -> void:
	if life != null:
		life.flag = flag_faction if flag_faction != "" else "neutral"


## The light of the game's day: warm early in the week, colder towards its end.
func set_day(day: int) -> void:
	_tint = TownGround.day_tint(day)
	if _stage != null:
		_stage.modulate = _tint
		_front.modulate = _tint
	queue_redraw()


## Whether this faction's town has a picture for the building.
func has_picture(bid: String) -> bool:
	return _town.get("buildings", {}).has(bid) and _tex(bid) != null


## True while a building is still rising.
func busy() -> bool:
	return not _rise.is_empty()


func _process(delta: float) -> void:
	_t += delta
	for bid in _rise.keys():
		_rise[bid] += delta
		if randf() < delta * 14.0:
			_dust(bid, 1)
		_redraw_piece(bid)
		if _rise[bid] >= RISE_TIME:
			_rise.erase(bid)
			_start_fx(bid)
	_shake = maxf(0.0, _shake - delta * 2.5)
	var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 4.0 if _shake > 0.0 else Vector2.ZERO
	_stage.position = off
	_front.position = off
	_shadow_mat.set_shader_parameter("origin", get_global_transform().origin)
	_update_smoke(delta)
	if life != null:
		life.update(delta)
	_front.queue_redraw()
	_next_critter -= delta
	if _next_critter <= 0.0:
		_next_critter = randf_range(9.0, 16.0)
		_send_critter()
	queue_redraw()


# --- Drawing ---------------------------------------------------------------------------

func _draw() -> void:
	var off := _stage.position if _stage != null else Vector2.ZERO
	TownGround.draw_sky(self, faction, _t, off, _tint)


# --- The stage: one piece per picture, far to near ----------------------------------------

## A picture on the stage (the ground, the walls, the keep or a building) and, over it, the
## light of its windows and fires.
class Piece:
	extends Node2D
	var scene: TownScene
	var bid := ""
	## Draw order: far first (the town layout's "z", minus the distance from the camera).
	var depth := 0.0
	var glow: PieceGlow

	func _draw() -> void:
		scene._draw_piece(self, bid)


class PieceGlow:
	extends Node2D
	var scene: TownScene
	var bid := ""

	func _draw() -> void:
		scene._draw_piece(self, bid, true)


## In front of everything: the smoke of chimneys and the dust of a rising building.
class FrontLayer:
	extends Node2D
	var scene: TownScene

	func _draw() -> void:
		scene._draw_smoke(self)


func _add_piece(bid: String, depth: float) -> void:
	if _pieces.has(bid):
		return
	var p := Piece.new()
	p.scene = self
	p.bid = bid
	p.depth = depth
	p.name = "Piece_" + bid
	p.material = _shadow_mat
	var g := PieceGlow.new()
	g.scene = self
	g.bid = bid
	g.material = _glow_mat
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# The painted ground (TownGround) has no windows; its bright earth must not glow.
	g.visible = bid != "base" or TownGround.picture(faction, "base") == _gen(faction + "_base")
	p.add_child(g)
	p.glow = g
	_stage.add_child(p)
	_pieces[bid] = p


func _remove_piece(bid: String) -> void:
	var p: Piece = _pieces.get(bid)
	if p != null:
		_pieces.erase(bid)
		p.queue_free()


func _redraw_piece(bid: String) -> void:
	var p: Piece = _pieces.get(bid)
	if p != null:
		p.queue_redraw()
		p.glow.queue_redraw()


## Puts the stage's pieces and walkers in order, far to near.
func sort_stage() -> void:
	var kids: Array = _stage.get_children().filter(func(n): return not n.is_queued_for_deletion())
	kids.sort_custom(func(a, b): return float(a.get("depth")) < float(b.get("depth")))
	for i in kids.size():
		if kids[i].get_index() != i:
			_stage.move_child(kids[i], i)


## The piece where `bid` stands (for effects that belong to it), or the stage.
func piece_node(bid: String) -> Node2D:
	return _pieces.get(bid, _stage)


func _draw_piece(ci: CanvasItem, bid: String, glow := false) -> void:
	if bid == "base":
		var base := TownGround.picture(faction, "base")
		if base != null:
			ci.draw_texture_rect(base, Rect2(Vector2.ZERO, SIZE), false)
	elif bid == "keep":
		_draw_keep(ci, glow)
	else:
		_draw_building(ci, bid, glow)


## Walls first, then the keep, then the plots from far to near.
func _draw_order() -> Array:
	var items: Array = []
	for bid in shown:
		items.append([float(_info(bid).get("z", 0.0)), bid])
	items.append([-5000.0, "keep"])
	items.sort_custom(func(a, b): return a[0] < b[0])
	return items.map(func(a): return a[1])


func _draw_keep(ci: CanvasItem, glow := false) -> void:
	var t := Art.tex("strongholds", faction)
	if t == null:
		return
	var r := keep_rect()
	var col := Color(1.16, 1.12, 1.04) if hover == "keep" and not glow else Color.WHITE
	ci.draw_texture_rect(t, r, false, col)


## Where the keep's painting stands.
func keep_rect() -> Rect2:
	var k: Dictionary = _town.get("keep", {})
	var a: Vector2 = k.get("anchor", Vector2(800, 400))
	var w: float = k.get("width", 420.0) * 0.92  # a little smaller, so its spires clear the top bar
	return Rect2(a - Vector2(w / 2.0, w * 0.9), Vector2(w, w))


func _draw_building(ci: CanvasItem, bid: String, glow := false) -> void:
	var t := _tex(bid)
	if t == null:
		return
	var r := picture_rect(bid)
	var col := Color(1.2, 1.15, 1.06) if hover == bid and not glow else Color.WHITE
	if _rise.has(bid):
		# Rises out of the ground: pushed up from below its foot, which hides what is
		# still underground, with a last little settle.
		var p: float = clampf(_rise[bid] / RISE_TIME, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0) + sin(p * PI) * 0.04
		var ts := Vector2(t.get_size())
		var shown_h := clampf(r.size.y * e, 0.0, r.size.y)
		var src := Rect2(Vector2.ZERO, Vector2(ts.x, ts.y * shown_h / r.size.y))
		var dst := Rect2(Vector2(r.position.x, r.end.y - shown_h), Vector2(r.size.x, shown_h))
		if glow:
			return  # its lights come on once it stands
		ci.draw_texture_rect_region(t, dst, src, Color(col.r, col.g, col.b, minf(1.0, p * 4.0)))
		return
	ci.draw_texture_rect(t, r, false, col)


## Where a building's picture is drawn on the screen.
func picture_rect(bid: String) -> Rect2:
	return place(faction, bid)


## Where a faction's building is drawn on the town screen (1600 x 900), whether this
## stronghold has it or not; an empty Rect2 if the town has no picture for it.
static func place(faction_id: String, bid: String) -> Rect2:
	var inf: Dictionary = LAYOUT.TOWNS.get(faction_id, {}).get("buildings", {}).get(bid, {})
	var painted := painting(faction_id, bid)
	if painted != null and not inf.is_empty():
		# A painted cut-out (trimmed to its shape, foot on the bottom edge) stands on the
		# plot's foot, as wide as the footprint and a little more.
		var a: Vector2 = inf["anchor"]
		var w: float = inf.get("foot_px", 160.0) * 1.35
		var ps := Vector2(painted.get_size())
		var h := w * ps.y / ps.x
		return Rect2(a - Vector2(w / 2.0, h * 0.95), Vector2(w, h))
	return inf.get("rect", Rect2())


## The building's picture in the town: Saša's painting if there is one, else the render.
static func picture(faction_id: String, bid: String) -> Texture2D:
	var painted := painting(faction_id, bid)
	return painted if painted != null else Art.tex("town", "%s_%s" % [faction_id, bid])


## Saša's painting of a building, if there is one. The walls' painting is a wide picture
## for the build card, so the town keeps its rendered walls.
static func painting(faction_id: String, bid: String) -> Texture2D:
	if bid == "walls":
		return null
	return Art.tex("buildings", "%s_%s" % [faction_id, bid])


func _draw_smoke(ci: CanvasItem) -> void:
	var col: Color = FX.get(faction, FX["sororitas"])["smoke"]
	for p in _puffs:
		var k: float = p["age"] / p["life"]
		var a := sin(k * PI) * (0.8 if p.has("c") else 0.5)
		var r: float = p["r"] * (0.6 + k * 1.6)
		ci.draw_texture_rect(_puff_tex, Rect2(p["p"] - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(p.get("c", col), a))


# --- Pictures and clicks ---------------------------------------------------------------

func _info(bid: String) -> Dictionary:
	return _town.get("buildings", {}).get(bid, {})


func _gen(id: String) -> Texture2D:
	return Art.tex("town", id)


func _tex(bid: String) -> Texture2D:
	return picture(faction, bid)


func _painted(bid: String) -> Texture2D:
	return painting(faction, bid)


## The building under a point (the nearest first), "keep", or "".
func building_at(p: Vector2) -> String:
	var order := _draw_order()
	order.reverse()
	for bid in order:
		if bid == "keep":
			if _hit(Art.tex("strongholds", faction), keep_rect(), p, "keep"):
				return "keep"
			continue
		if bid == "walls":
			continue  # the walls stand behind everything and would catch every click
		if _hit(_tex(bid), picture_rect(bid), p, bid):
			return bid
	return ""


func _hit(t: Texture2D, r: Rect2, p: Vector2, key: String) -> bool:
	if t == null or not r.has_point(p):
		return false
	var img: Image = _masks.get(key)
	if img == null:
		img = t.get_image()
		if img == null:
			return true
		if img.is_compressed():
			img.decompress()
		img.resize(maxi(1, img.get_width() / 4), maxi(1, img.get_height() / 4), Image.INTERPOLATE_NEAREST)
		_masks[key] = img
	var u := (p - r.position) / r.size
	var px := Vector2i(clampi(int(u.x * img.get_width()), 0, img.get_width() - 1), clampi(int(u.y * img.get_height()), 0, img.get_height() - 1))
	return img.get_pixelv(px).a > 0.7


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover(building_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var bid := building_at(event.position)
		if bid != "":
			Audio.sfx("ui_click")
			building_clicked.emit(bid)
			accept_event()


## What a click on the building does, for tests that have no mouse.
func _on_click_for_test(bid: String) -> void:
	building_clicked.emit(bid)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hover("")


func _set_hover(bid: String) -> void:
	if bid == hover:
		return
	_redraw_piece(hover)
	_redraw_piece(bid)
	hover = bid
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if bid != "" else Control.CURSOR_ARROW
	if bid == "":
		_tag.visible = false
	else:
		_tag_label.text = name_of(bid)
		_tag.reset_size()
		var r := keep_rect() if bid == "keep" else picture_rect(bid)
		var top := r.position.y + (r.size.y * 0.12 if bid == "keep" else 0.0)
		_tag.position = Vector2(r.get_center().x - _tag.size.x / 2.0, maxf(70.0, top - 30.0))
		_tag.visible = true
	queue_redraw()


func name_of(bid: String) -> String:
	if bid == "keep":
		return town_name if town_name != "" else "Stronghold"
	return GameData.building_name(bid, faction)


func _get_tooltip(at_position: Vector2) -> String:
	var bid := building_at(at_position)
	if bid == "" or bid == "keep":
		return "The stronghold's keep: raise new buildings here." if bid == "keep" else ""
	return String(GameData.building(bid).get("text", ""))


# --- Effects ---------------------------------------------------------------------------

## How many screen pixels a metre is at the building's distance.
func _ppm(bid: String) -> float:
	var z: float = absf(float(_info(bid).get("z", -80.0)))
	return 1333.0 / maxf(30.0, z)


func _start_fx(bid: String) -> void:
	_drop_fx(bid)
	if _painted(bid) != null:
		return  # the fires were placed on the render; a painting has its own firelight
	var inf := _info(bid)
	var fx: Dictionary = FX.get(faction, FX["sororitas"])
	var nodes: Array = []
	var ppm := _ppm(bid)
	if bid == "walls":
		ppm = 1333.0 / 165.0
	for p in inf.get("fires", []):
		nodes.append(_loop(fx["flame"], p, clampf(ppm * 0.05, 0.3, 1.1), bid))
	for p in inf.get("glows", []):
		nodes.append(_loop(fx["glow"], p, clampf(ppm * 0.05, 0.3, 1.0), bid))
	for p in inf.get("sparks", []):
		nodes.append(_loop("town_sparks", p, clampf(ppm * 0.035, 0.25, 0.7), bid))
	for p in inf.get("smokes", []):
		_smoke_at.append([p, ppm, bid])
	_fx[bid] = nodes


func _loop(sheet: String, at: Vector2, sc: float, bid := "") -> Node:
	var f := FxSheet.new()
	f.position = at
	f.px_scale = sc
	# On its own building's piece, so a nearer building or a passer-by stands in front of it.
	piece_node(bid).add_child(f)
	f.play(sheet, true, true)
	return f


func _drop_fx(bid: String) -> void:
	for n in _fx.get(bid, []):
		if is_instance_valid(n):
			n.queue_free()
	_fx.erase(bid)
	_smoke_at = _smoke_at.filter(func(s): return s[2] != bid)


## Dust and a faction flourish where a new building rises.
func _build_burst(bid: String) -> void:
	var inf := _info(bid)
	var r := picture_rect(bid)
	var a: Vector2 = inf.get("anchor", r.get_center())
	if bid == "walls":
		a = Vector2(800, r.end.y - 20)
	var w := minf(r.size.x, 420.0)
	_dust(bid, 18)
	for pair in [["town_build_dust", a + Vector2(0, 6), w / 150.0], [FX.get(faction, FX["sororitas"])["build"], a, w / 170.0]]:
		var f := FxSheet.new()
		f.position = pair[1]
		f.px_scale = pair[2]
		add_child(f)
		move_child(f, _tag.get_index())
		f.finished.connect(f.queue_free)
		f.play(pair[0], false)
	_shake = 1.0


func _update_smoke(delta: float) -> void:
	for p in _puffs:
		p["age"] += delta
		p["p"] += p["v"] * delta
	_puffs = _puffs.filter(func(p): return p["age"] < p["life"])
	for s in _smoke_at:
		if randf() < delta * 2.2:
			var ppm: float = s[1]
			_puffs.append({"p": s[0] + Vector2(randf_range(-1, 1), 0), "v": Vector2(randf_range(3, 9), -randf_range(10, 16)) * ppm / 14.0,
				"age": 0.0, "life": randf_range(3.0, 4.5), "r": ppm * randf_range(0.45, 0.7)})


## Clouds of dust rolling out from a rising building's foot, in front of it.
func _dust(bid: String, n: int) -> void:
	var r := picture_rect(bid)
	var a: Vector2 = _info(bid).get("anchor", Vector2(r.get_center().x, r.end.y))
	var w := minf(r.size.x, 420.0)
	if bid == "walls":
		a = Vector2(randf_range(80.0, 1520.0), r.end.y - 20.0)
		w = 260.0
	var col: Color = FX.get(faction, FX["sororitas"])["dust"]
	for i in n:
		var x := randf_range(-0.55, 0.55) * w
		_puffs.append({"p": a + Vector2(x, randf_range(-8.0, 4.0)), "v": Vector2(x * 0.4 + randf_range(-8.0, 8.0), -randf_range(4.0, 20.0)),
			"age": randf_range(0.0, 0.3), "life": randf_range(1.6, 3.0), "r": w * randf_range(0.09, 0.16),
			"c": col.lerp(Color.WHITE, randf_range(0.0, 0.15))})


## A crow or a burning skull crosses the sky now and then.
func _send_critter() -> void:
	var fx: Dictionary = FX.get(faction, FX["sororitas"])
	if not FxSheet.has(fx["critter"]):
		return
	var f := FxSheet.new()
	var left := randf() < 0.5
	var y := randf_range(110.0, 240.0)
	f.position = Vector2(-60.0 if left else SIZE.x + 60.0, y)
	f.flip = not left
	f.px_scale = randf_range(0.28, 0.42)
	f.tint = Color(0.75, 0.7, 0.7) if fx["critter"] == "town_crow" else Color.WHITE
	add_child(f)
	move_child(f, _tag.get_index())
	f.play(fx["critter"], true, true)
	var tw := create_tween()
	var dx := (SIZE.x + 120.0) * (1.0 if left else -1.0)
	tw.tween_property(f, "position", f.position + Vector2(dx, randf_range(-40, 40)), randf_range(14.0, 20.0))
	tw.tween_callback(f.queue_free)
