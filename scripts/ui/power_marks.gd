class_name PowerMarks
extends Control
## The marks a power leaves on a unit while it lasts (decision 0048): a burning unit burns, a stunned
## one has stars about its head, a shield stands as a dome, a ward as a wall of plates on the side that
## faces the foe, a guarded unit is chained in gold to the hero who takes its blows, wounds closing
## rise as motes, a unit that turns powers aside stands in a turning ring of runes, a silenced hero
## wears a seal, a curse hangs over its victim, a blessing glows at the feet, a pact bleeds, a hero
## kept from death wears a halo; of the psychic schools (decision 0057), a stack turned against its
## own side hangs from strings, a mantle of flame rings a unit that burns its attackers, a flying unit
## rides swirling air and a steadfast one wears a crown of light. Beside each unit a row of small
## badges names the powers on it.
##
## The battlefield (TacticalScene) owns one, laid over the units; it paints the ground part through
## paint_ground() before it draws the units and the marks through paint_marks() before their number
## plates; this layer adds their light and the badges on top. Marks are set from the battle's events as they
## play (power(), stunned(), round_passed()), so they appear when the power lands; whenever the battle
## waits for an order, from_rules() sets them again from the rules' own numbers (Powers), which win.
## A replay has only the events.
##
## Colours come from the family of the power's discipline (FxRecipes.FAMILY_COLOR). Sheets are the
## mark_* entries of tools/fx/sets/battle.json; the rest is drawn here.

## The looped sheets the marks play (kept in FxRecipes, which the tests read without the battlefield).
const SHEETS := FxRecipes.MARK_SHEETS

## How many badges show beside a unit at most.
const MAX_BADGES := 4
## Order in which marks are drawn, back to front.
const ORDER := ["deny", "bless", "flight", "guard", "curse", "control", "burn", "flame", "bleed", "regen", "shield", "ward", "stun",
	"silence", "steadfast", "reprieve"]

## Token key -> {mark: {"power": id, "col": Color, "rounds": int (-1: the whole battle), "warp": bool, "amount": 0..1}}
var marks := {}
## Token key -> power ids on the unit, oldest first (its badges).
var badges := {}
## The battlefield: its tokens and where on them things go (_tok, _toks, _foot, _head, _chest, _hex).
var scene: Node
var time_scale := 1.0

var _light: Control
var _t := 0.0
var _had_any := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_light = Control.new()
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(_paint.bind(_light, true))
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta * time_scale
	# Redraw while there are marks, and once more when the last one goes, so nothing stays drawn.
	var any := not marks.is_empty() or not badges.is_empty()
	if any or _had_any:
		queue_redraw()
		_light.queue_redraw()
	_had_any = any


func clear() -> void:
	marks.clear()
	badges.clear()
	queue_redraw()
	_light.queue_redraw()


## True if the unit with this token key carries the mark now.
func has_mark(key: String, mark: String) -> bool:
	return marks.has(key) and (marks[key] as Dictionary).has(mark)


# --- Setting marks ---------------------------------------------------------------------------

## A power has landed (a "power" event, decision 0048): each target that took it gets the power's
## marks; a cleansing lifts curses, burns and stuns, a stripping lifts blessings; the fallen lose all.
func power(e: Dictionary) -> void:
	var pid := String(e.get("power", ""))
	if not GameData.powers.has(pid):
		return
	var k := FxRecipes.kind_of(pid)
	var fx: Dictionary = GameData.powers[pid].get("effect", {})
	var fam := FxRecipes.family(pid)
	var col: Color = FxRecipes.FAMILY_COLOR[fam]
	var rounds := int(fx.get("rounds", -1))
	for tg in e.get("targets", []):
		var t = scene._tok(tg["side"], tg["slot"])
		if t == null:
			continue
		var status: Array = tg.get("status", [])
		if status.has("cleansed"):
			_lift(t.key, ["curse", "burn", "stun", "bleed", "silence"])
		if status.has("stripped"):
			_lift(t.key, ["bless", "ward", "shield", "deny", "regen", "guard", "reprieve"])
		if status.has("denied"):
			continue
		if tg.has("left") and int(tg["left"]) <= 0:
			forget(t.key)
			continue
		var took := false
		for m in k["marks"]:
			if m == "burn":
				if status.has("burn"):
					_put(t.key, "burn", pid, FxRecipes.FIRE_COLOR if fam != "warp" else col, int(fx.get("burn_rounds", Powers.BURN_ROUNDS)), fam == "warp")
					took = true
			elif m == "stun":
				if status.has("stun"):
					# Stars until the unit has lost as many turns as the stun takes (stunned()), not
					# until a round ends: a unit stunned after it acted loses its next round's turn.
					var turns := maxi(int(fx.get("stun_turns", 1)), int(marks.get(t.key, {}).get("stun", {}).get("turns", 0)))
					_put(t.key, "stun", pid, col, -1)
					marks[t.key]["stun"]["turns"] = turns
			elif m == "shield":
				if status.has("shield"):
					_put(t.key, "shield", pid, col, rounds)
					took = true
			elif m == "control":
				if status.has("controlled"):
					_put(t.key, "control", pid, col, -1)
					took = true
			else:
				_put(t.key, m, pid, col, rounds)
				took = true
		if took:
			_badge(t.key, pid)


## A turned unit has played its turn against its own side: the strings go (decision 0057).
func turned(side: String, slot: int) -> void:
	var t = scene._tok(side, slot) if scene != null else null
	if t != null:
		_lift(t.key, ["control"])


## A unit lost its turn to a stun: the stars go once it has lost every turn the stun took.
func stunned(side: String, slot: int) -> void:
	var t = scene._tok(side, slot)
	if t == null or not has_mark(t.key, "stun"):
		return
	var left := int(marks[t.key]["stun"].get("turns", 1)) - 1
	if left > 0:
		marks[t.key]["stun"]["turns"] = left
	else:
		_lift(t.key, ["stun"])


## A new round: marks that last a number of rounds count one down.
func round_passed() -> void:
	for key in marks.keys():
		var on: Dictionary = marks[key]
		for m in on.keys():
			var r := int(on[m].get("rounds", -1))
			if r > 0:
				r -= 1
				if r <= 0:
					on.erase(m)
				else:
					on[m]["rounds"] = r
		if on.is_empty():
			marks.erase(key)
	_tidy_badges()


## A unit fell or left the field: its marks go with it.
func forget(key: String) -> void:
	marks.erase(key)
	badges.erase(key)


## The rules' own numbers win (a played battle, whenever it waits for an order): every mark again
## from the combatants (TacticalBattle.units): burns, stuns and the shield's strength from their keys,
## the rest from the powers still on them ("effects").
func from_rules(units: Array) -> void:
	marks.clear()
	badges.clear()
	for u in units:
		var t = scene._tok_of(u)
		if t == null or int(u["total_hp"]) <= 0 or bool(u.get("fled", false)):
			continue
		var on := {}
		var ids: Array = []
		var burns: Dictionary = u.get("burns", {})
		if not burns.is_empty():
			var warp := false
			for b in burns:
				var bid := String(b)
				if GameData.powers.has(bid):
					ids.append(bid)
					warp = warp or FxRecipes.family(bid) == "warp"
			on["burn"] = {"power": "", "col": FxRecipes.FAMILY_COLOR["warp"] if warp else FxRecipes.FIRE_COLOR, "rounds": -1, "warp": warp, "amount": 1.0}
		if int(u.get("stunned", 0)) > 0:
			on["stun"] = {"power": "", "col": Color(1.0, 0.85, 0.4), "rounds": -1, "warp": false, "amount": 1.0, "turns": int(u["stunned"])}
		if int(u.get("controlled", 0)) > 0:
			on["control"] = {"power": "", "col": FxRecipes.FAMILY_COLOR["warp"], "rounds": -1, "warp": false, "amount": 1.0}
		for id in u.get("effects", []):
			var pid := String(id)
			if not GameData.powers.has(pid):
				continue
			var col: Color = FxRecipes.FAMILY_COLOR[FxRecipes.family(pid)]
			var any := false
			for m in FxRecipes.kind_of(pid)["marks"]:
				if m in ["burn", "stun", "control"]:
					continue
				if m == "shield" and int(u.get("shield", 0)) <= 0:
					continue
				if m == "reprieve" and int(u.get("reprieve", 0)) <= 0:
					continue
				on[m] = {"power": pid, "col": col, "rounds": -1, "warp": false, "amount": 1.0}
				any = true
			if any and not ids.has(pid):
				ids.append(pid)
		if on.has("shield"):
			on["shield"]["amount"] = clampf(float(u.get("shield", 0)) / maxf(1.0, float(u["start_hp"]) * 0.25), 0.25, 1.0)
		if not on.is_empty():
			marks[t.key] = on
		if not ids.is_empty():
			badges[t.key] = ids.slice(maxi(0, ids.size() - MAX_BADGES))


func _put(key: String, mark: String, pid: String, col: Color, rounds: int, warp := false) -> void:
	if not marks.has(key):
		marks[key] = {}
	marks[key][mark] = {"power": pid, "col": col, "rounds": rounds, "warp": warp, "amount": 1.0}


func _lift(key: String, which: Array) -> void:
	if not marks.has(key):
		return
	for m in which:
		marks[key].erase(m)
	if (marks[key] as Dictionary).is_empty():
		marks.erase(key)
	_tidy_badges()


func _badge(key: String, pid: String) -> void:
	var list: Array = badges.get(key, [])
	list.erase(pid)
	list.append(pid)
	badges[key] = list.slice(maxi(0, list.size() - MAX_BADGES))


## A badge stays while one of its power's marks does.
func _tidy_badges() -> void:
	for key in badges.keys():
		var on: Dictionary = marks.get(key, {})
		var keep: Array = []
		for pid in badges[key]:
			for m in on:
				if String(on[m].get("power", "")) == pid or (m == "burn" and String(on[m].get("power", "")) == ""):
					keep.append(pid)
					break
		if keep.is_empty():
			badges.erase(key)
		else:
			badges[key] = keep


# --- Drawing ---------------------------------------------------------------------------------

## Over everything: the badges (the colour of the marks is painted by the battlefield between its
## units and their number plates, paint_marks(); their light here, on the layer added on top).
func _draw() -> void:
	if scene != null:
		_paint_badges(self)


## The marks' colour, over the units and under their number plates.
func paint_marks(ci: CanvasItem) -> void:
	_paint(ci, false)


## Under the units: the rune ring of a unit that turns powers aside, a blessing's glow at the feet,
## and the gold chain from a guarding hero to the unit it guards.
func paint_ground(ci: CanvasItem) -> void:
	if marks.is_empty() or scene == null:
		return
	var hex: float = scene._hex
	for key in marks:
		var t = scene._toks.get(key)
		if t == null or not t.alive or t.alpha < 0.05:
			continue
		var on: Dictionary = marks[key]
		var foot: Vector2 = scene._foot(t)
		var r := hex * (1.0 if t.big else 0.78)
		if on.has("bless"):
			var c: Color = on["bless"]["col"]
			var p := 0.5 + 0.5 * sin(_t * 2.4 + _phase(key))
			_ellipse(ci, foot, r * 1.05, Color(c, (0.10 + 0.08 * p) * t.alpha), true)
			_ellipse(ci, foot, r * (0.9 + 0.08 * p), Color(c.lightened(0.2), 0.45 * t.alpha), false, 1.6)
		if on.has("deny"):
			_rune_ring(ci, foot, r * 1.25, on["deny"]["col"], t.alpha, _t * 0.6 + _phase(key), -1)
		if on.has("guard"):
			var hero = scene._tok(t.side, -1)
			if hero != null and hero.alive and hero != t:
				_chain(ci, scene._foot(hero), foot, on["guard"]["col"], t.alpha)


func _paint(ci: CanvasItem, light: bool) -> void:
	if scene == null:
		return
	var hex: float = scene._hex
	var px: float = hex / 50.0
	for key in marks:
		var t = scene._toks.get(key)
		if t == null or not t.alive or t.alpha < 0.05:
			continue
		var on: Dictionary = marks[key]
		var foot: Vector2 = scene._foot(t)
		var head: Vector2 = scene._head(t)
		var chest: Vector2 = scene._chest(t)
		var w := hex * (2.0 if t.big else 1.45)
		var a: float = t.alpha
		var ph := _phase(key)
		for m in ORDER:
			if not on.has(m):
				continue
			var c: Color = on[m]["col"]
			match m:
				"curse":
					# A smoke of ill omen about the victim, and a turning sigil over its head.
					_sheet(ci, SHEETS["curse"], foot + Vector2(0, -hex * 0.05), px * (1.6 if t.big else 1.3), Color(c.lightened(0.3), a), light, ph)
					var at := head + Vector2(-hex * 0.36 if on.has("silence") else 0.0, -hex * 0.34)
					_sigil(ci, at, hex * 0.24, c, a, light, _t * 0.8 + ph)
				"burn":
					# Flames about the unit's feet and up its front, the size of the unit.
					var name: String = SHEETS["burn_warp"] if on[m].get("warp", false) else SHEETS["burn"]
					var k := w / 96.0 / 0.9
					_sheet(ci, name, foot + Vector2(-w * 0.22, -hex * 0.02), k * 0.72, Color(1, 1, 1, 0.92 * a), light, ph)
					_sheet(ci, name, foot + Vector2(w * 0.24, hex * 0.04), k * 0.6, Color(1, 1, 1, 0.88 * a), light, ph + 1.7)
					_sheet(ci, name, foot + Vector2(w * 0.02, hex * 0.1), k * 0.85, Color(1, 1, 1, 0.95 * a), light, ph + 3.1)
				"bleed":
					_sheet(ci, SHEETS["bleed"], chest + Vector2(w * 0.14, 0), px * 2.0, Color(1, 1, 1, a), light, ph)
					_sheet(ci, SHEETS["bleed"], chest + Vector2(-w * 0.16, hex * 0.1), px * 1.6, Color(1, 1, 1, 0.9 * a), light, ph + 2.2)
				"regen":
					_motes(ci, foot, head, w, c, a, ph, light)
				"shield":
					_dome(ci, foot + Vector2(0, hex * 0.06), head, w, c, a, float(on[m].get("amount", 1.0)), ph, light)
				"ward":
					_ward(ci, t, foot, head, w, c, a, light)
				"stun":
					_sheet(ci, SHEETS["stun"], head + Vector2(0, hex * 0.32), px * 1.05, Color(1, 1, 1, a), light, ph)
				"silence":
					_seal(ci, head + Vector2(0, -hex * 0.22), hex * 0.26, c, a, light)
				"reprieve":
					_sheet(ci, SHEETS["reprieve"], head + Vector2(0, hex * 0.62), px * 1.0, Color(1, 1, 1, a), light, ph)
				"deny":
					# The front of the turning ring of runes stands before the unit (its back is
					# on the ground, paint_ground()).
					_rune_ring(ci, foot, hex * (1.0 if t.big else 0.78) * 1.25, c, a * (0.8 if light else 1.0), _t * 0.6 + ph, 1)
				"bless":
					if light:
						var p := 0.5 + 0.5 * sin(_t * 2.4 + ph)
						_ellipse(ci, foot, hex * (1.0 if t.big else 0.78) * (0.9 + 0.08 * p), Color(c, 0.35 * a), false, 5.0)
				"guard":
					_kite(ci, head + Vector2(0, -hex * 0.2), hex * 0.2, c, a, light)
				"control":
					_strings(ci, head, w, c, a, light, ph)
				"flame":
					# A mantle of flame at the shoulders, smaller than a burn at the feet.
					var kf := w / 96.0 / 0.9
					_sheet(ci, SHEETS["burn"], chest + Vector2(-w * 0.3, 0), kf * 0.42, Color(1, 1, 1, 0.8 * a), light, ph)
					_sheet(ci, SHEETS["burn"], chest + Vector2(w * 0.3, -hex * 0.04), kf * 0.42, Color(1, 1, 1, 0.8 * a), light, ph + 2.3)
				"flight":
					_air(ci, foot, w, c, a, light, ph)
				"steadfast":
					var p := 0.5 + 0.5 * sin(_t * 1.6 + ph)
					_ellipse(ci, head + Vector2(0, -hex * 0.16), hex * (0.22 + 0.02 * p), Color(c.lightened(0.35), (0.5 if light else 0.75) * a), false, 2.0)


## A stack turned against its own side: three strings from a point of light above it to its head and
## shoulders, swaying.
func _strings(ci: CanvasItem, head: Vector2, w: float, c: Color, a: float, light: bool, ph: float) -> void:
	var hand := head + Vector2(sin(_t * 1.3 + ph) * w * 0.06, -w * 0.55)
	var col := Color(c.lightened(0.25), (0.45 if light else 0.8) * a)
	for i in 3:
		var end := head + Vector2((float(i) - 1.0) * w * 0.28, w * (0.08 if i != 1 else -0.02))
		ci.draw_line(hand, end, col, 1.4, true)
	ci.draw_circle(hand, w * 0.035, Color(c.lightened(0.5), (0.6 if light else 0.9) * a))


## A flying unit: rings of swirling air turning under its feet.
func _air(ci: CanvasItem, foot: Vector2, w: float, c: Color, a: float, light: bool, ph: float) -> void:
	var col := Color(Color(0.85, 0.92, 1.0).lerp(c, 0.3), (0.35 if light else 0.6) * a)
	for i in 2:
		var turn := _t * (1.8 - 0.5 * i) + ph + i * 1.7
		_arc(ci, foot + Vector2(0, w * 0.04 * i), w * (0.32 + 0.1 * i), turn, turn + 2.2, col, 1.6)


## Small badges of the powers on each unit, in a row under its health bar.
func _paint_badges(ci: CanvasItem) -> void:
	var hex: float = scene._hex
	var s := clampf(hex * 0.3, 14.0, 22.0)
	for key in badges:
		var t = scene._toks.get(key)
		if t == null or not t.alive or t.alpha < 0.6:
			continue
		var list: Array = badges[key]
		var at: Vector2 = t.pos + t.offset + Vector2(-(s + 2.0) * list.size() / 2.0, hex * 0.56 + 3.0)
		for i in list.size():
			var r := Rect2(at + Vector2(i * (s + 2.0), 0), Vector2(s, s))
			var pid := String(list[i])
			var col: Color = FxRecipes.FAMILY_COLOR[FxRecipes.family(pid)]
			ci.draw_rect(r.grow(1.0), Color(0.04, 0.035, 0.03, 0.92))
			var tex := UIKit.badge("power", pid)
			if tex != null:
				ci.draw_texture_rect(tex, r, false)
			else:
				ci.draw_rect(r, Color(col, 0.6))
			ci.draw_rect(r.grow(1.0), Color(col, 0.9), false, 1.2)


func _sheet(ci: CanvasItem, name: String, at: Vector2, scale: float, tint: Color, light: bool, ph: float) -> void:
	var inf := FxSheet.info(name)
	if inf.is_empty():
		return
	var f := FxSheet.frame_at(name, _t + ph * 0.37, true)
	FxSheet.draw_frame(ci, name, f, at, scale * float(inf.get("scale", 1.0)), false, 0.0, tint, light)


## A shield: a dome of force over the unit, its rim bright, the lattice of the force field over it,
## stronger while the shield holds much.
func _dome(ci: CanvasItem, base: Vector2, head: Vector2, w: float, c: Color, a: float, amount: float, ph: float, light: bool) -> void:
	var h := maxf(base.y - head.y, w * 0.55)
	var rx := maxf(w * 0.56, h * 0.44)
	var ry := rx * 0.26
	var flick := 0.9 + 0.1 * sin(_t * 9.0 + ph)
	var st := (0.45 + 0.55 * amount) * flick * a
	var arc := PackedVector2Array()
	for i in 29:
		var ang := PI + PI * i / 28.0
		arc.append(base + Vector2(cos(ang) * rx, sin(ang) * h))
	var front := PackedVector2Array()
	for i in 17:
		var ang := PI * i / 16.0
		front.append(base + Vector2(-cos(ang) * rx, sin(ang) * ry))
	var fill := arc.duplicate()
	var under := front.slice(1, 16)
	under.reverse()
	fill.append_array(under)
	# The lattice of the force field, stretched to the dome (its first frames: the later ones
	# show blows striking it).
	var f := int(_t * 5.0 + ph * 3.0) % 5
	var k := h / 44.0
	if light:
		ci.draw_colored_polygon(fill, Color(c, 0.07 * st))
		ci.draw_polyline(arc, Color(c, 0.3 * st), 7.0, true)
		FxSheet.draw_frame(ci, SHEETS["shield"], f, base, k, false, 0.0, Color(c, 0.55 * st), true, (2.0 * rx / 91.0) / k)
	else:
		ci.draw_colored_polygon(fill, Color(c.darkened(0.25), 0.12 * st))
		FxSheet.draw_frame(ci, SHEETS["shield"], f, base, k, false, 0.0, Color(c.lightened(0.35), 0.8 * st), false, (2.0 * rx / 91.0) / k)
		ci.draw_polyline(arc, Color(c.lightened(0.45), 0.9 * st), 2.2, true)
		ci.draw_polyline(front, Color(c.lightened(0.3), 0.65 * st), 1.6, true)


## A wall of glowing plates on the side of the unit that faces the enemy.
func _ward(ci: CanvasItem, t, foot: Vector2, head: Vector2, w: float, c: Color, a: float, light: bool) -> void:
	var face := 1.0 if t.side == "attacker" else -1.0
	var h := foot.y - head.y
	var shimmer := 0.75 + 0.25 * sin(_t * 3.0 + _phase(t.key))
	var n := 4
	for i in n:
		var f := (i + 0.5) / n
		var y := foot.y - h * (0.08 + 0.84 * f)
		var bulge := sin(f * PI)
		var x := foot.x + face * w * (0.42 + 0.14 * bulge)
		var r := h * 0.13
		var pts := PackedVector2Array()
		for k in 6:
			var ang := PI / 6.0 + k * PI / 3.0
			pts.append(Vector2(x + cos(ang) * r * 0.62, y + sin(ang) * r))
		var lit := 0.55 + 0.45 * sin(_t * 4.0 - f * 5.0)
		if light:
			ci.draw_colored_polygon(pts, Color(c, 0.12 * lit * shimmer * a))
		else:
			ci.draw_colored_polygon(pts, Color(c.darkened(0.3), 0.18 * a))
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(c.lightened(0.35), (0.45 + 0.4 * lit) * shimmer * a), 1.5, true)


## Motes that rise from the feet as wounds close.
func _motes(ci: CanvasItem, foot: Vector2, head: Vector2, w: float, c: Color, a: float, ph: float, light: bool) -> void:
	var h := foot.y - head.y
	for i in 5:
		var k := fmod(_t * 0.45 + i * 0.2 + ph * 0.13, 1.0)
		var x := foot.x + sin(i * 2.3 + ph) * w * 0.34
		var y := foot.y - h * 0.9 * k
		var al := sin(k * PI) * a
		var s := 3.2 + 1.5 * (1.0 - k)
		if light:
			ci.draw_circle(Vector2(x, y), s * 2.2, Color(c, 0.22 * al))
		else:
			ci.draw_line(Vector2(x - s, y), Vector2(x + s, y), Color(c.lightened(0.4), 0.9 * al), 1.8)
			ci.draw_line(Vector2(x, y - s), Vector2(x, y + s), Color(c.lightened(0.4), 0.9 * al), 1.8)


## A seal over a silenced hero: a ring with a bar across it.
func _seal(ci: CanvasItem, at: Vector2, r: float, c: Color, a: float, light: bool) -> void:
	var p := 0.8 + 0.2 * sin(_t * 3.0)
	if light:
		ci.draw_circle(at, r * 1.5, Color(c, 0.16 * p * a))
		return
	ci.draw_circle(at, r, Color(0.06, 0.02, 0.08, 0.7 * a))
	ci.draw_arc(at, r, 0.0, TAU, 28, Color(c.lightened(0.2), 0.95 * p * a), 2.4, true)
	var d := Vector2.from_angle(-PI * 0.75) * r * 0.72
	ci.draw_line(at - d, at + d, Color(c.lightened(0.2), 0.95 * p * a), 2.6, true)


## A small kite shield over a guarded unit.
func _kite(ci: CanvasItem, at: Vector2, s: float, c: Color, a: float, light: bool) -> void:
	var pts := PackedVector2Array([at + Vector2(-s * 0.7, -s * 0.8), at + Vector2(s * 0.7, -s * 0.8), at + Vector2(s * 0.6, s * 0.1), at + Vector2(0, s), at + Vector2(-s * 0.6, s * 0.1)])
	var bob := sin(_t * 2.0) * 2.0
	for i in pts.size():
		pts[i].y += bob
	if light:
		ci.draw_circle(at + Vector2(0, bob), s * 1.6, Color(c, 0.18 * a))
		return
	ci.draw_colored_polygon(pts, Color(0.08, 0.06, 0.04, 0.85 * a))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(c.lightened(0.3), 0.95 * a), 2.0, true)
	ci.draw_line(at + Vector2(0, -s * 0.6 + bob), at + Vector2(0, s * 0.7 + bob), Color(c, 0.9 * a), 1.6)
	ci.draw_line(at + Vector2(-s * 0.4, -s * 0.2 + bob), at + Vector2(s * 0.4, -s * 0.2 + bob), Color(c, 0.9 * a), 1.6)


## Links of a gold chain on the ground from the hero to the unit it guards, running toward the unit.
func _chain(ci: CanvasItem, from: Vector2, to: Vector2, c: Color, a: float) -> void:
	var d := from.distance_to(to)
	if d < 4.0:
		return
	var n := int(d / 11.0)
	var mid := (from + to) / 2.0 + Vector2(0, d * 0.08)
	var shift := fmod(_t * 0.8, 1.0)
	for i in n:
		var k := (i + shift) / n
		var p := from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		var al := 0.35 + 0.55 * sin(k * PI)
		ci.draw_arc(p, 3.2, 0.0, TAU, 8, Color(c.lightened(0.2), al * a), 1.6, true)


## A ring of runes at the feet, slowly turning.
## A ring of runes about a unit's feet, turning: half -1 is its back (on the ground, behind the
## unit), 1 its front (over the unit), 0 all of it.
func _rune_ring(ci: CanvasItem, at: Vector2, r: float, c: Color, a: float, turn: float, half := 0) -> void:
	var from := PI if half == -1 else 0.0
	var to := TAU if half != 1 else PI
	_arc(ci, at, r, from, to, Color(c.lightened(0.2), minf(1.0, 0.75 * a)), 2.2)
	_arc(ci, at, r * 0.84, from, to, Color(c, minf(1.0, 0.4 * a)), 1.2)
	for i in 12:
		var ang := fposmod(turn + i * TAU / 12.0, TAU)
		if ang < from or ang > to:
			continue
		var p := at + Vector2(cos(ang) * r * 0.92, sin(ang) * r * 0.92 * 0.36)
		var g := r * 0.07
		var col := Color(c.lightened(0.45), minf(1.0, 0.95 * a))
		# Each rune a little upright glyph: a stave and a stroke across it.
		ci.draw_line(p + Vector2(0, g), p + Vector2(0, -g * 1.6), col, 1.8, true)
		ci.draw_line(p + Vector2(-g * 0.7, -g * (0.2 + 0.6 * (i % 3))), p + Vector2(g * 0.7, -g * (0.8 - 0.4 * (i % 2))), col, 1.5, true)


func _arc(ci: CanvasItem, at: Vector2, r: float, from: float, to: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var ang := lerpf(from, to, i / 24.0)
		pts.append(at + Vector2(cos(ang) * r, sin(ang) * r * 0.36))
	ci.draw_polyline(pts, col, w, true)


## The sigil of a curse over its victim: a ring and a star that turn.
func _sigil(ci: CanvasItem, at: Vector2, r: float, c: Color, a: float, light: bool, turn: float) -> void:
	var p := 0.8 + 0.2 * sin(_t * 2.6 + turn)
	if light:
		ci.draw_circle(at, r * 1.5, Color(c, 0.2 * p * a))
		return
	ci.draw_circle(at, r, Color(0.05, 0.02, 0.03, 0.55 * a))
	ci.draw_arc(at, r, 0.0, TAU, 28, Color(c.lightened(0.3), 0.95 * p * a), 2.2, true)
	var star := PackedVector2Array()
	for i in 6:
		var ang := turn - PI / 2.0 + (i * 2) % 5 * TAU / 5.0
		star.append(at + Vector2.from_angle(ang) * r * 0.78)
	ci.draw_polyline(star, Color(c.lightened(0.4), 0.95 * p * a), 1.6, true)


func _ellipse(ci: CanvasItem, at: Vector2, r: float, col: Color, filled: bool, w := 1.5) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var ang := i * TAU / 32.0
		pts.append(at + Vector2(cos(ang) * r, sin(ang) * r * 0.36))
	if filled:
		ci.draw_colored_polygon(pts.slice(0, 32), col)
	else:
		ci.draw_polyline(pts, col, w, true)


func _phase(key: String) -> float:
	return float(hash(key) % 1000) / 1000.0 * TAU
