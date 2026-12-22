class_name TacticalScene
extends Control
## A battle played by hand on the hex battlefield, in the manner of Heroes 4
## (docs/decisions/0012). The rules live in TacticalBattle; this screen shows them and
## takes the orders.
##
##   var scene := TacticalScene.new()
##   overlay.add_child(scene)
##   scene.setup(battle, {"attacker": "human", "defender": "ai"}, "attacker")
##   await scene.play()          # returns once the player has pressed Continue
##   scene.result                # the docs/battle-interface.md result
##
## control[side] is "human" (orders come from the mouse and keys) or "ai" (BattleAI
## commands). With two humans the players take the mouse in turn, as in hotseat Heroes.
## Automate hands the side whose turn it is to the battle AI and can be taken back.
## viewer is "attacker", "defender" or "neutral" and only words the end banner.
##
## setup_replay(battle, result, viewer) plays a finished battle back from its events
## instead (the defender's "Watch the battle").
##
## Orders: click a lit hex to move, an enemy to shoot or charge (the hex you charge from
## follows the mouse), W to wait, D to defend, C for the hero's powers, A to automate.
## A hero's powers are the spell rules' (Powers); C lists them with their cost, and a
## power aimed at one unit then waits for a click on a friend or a foe.

signal done
signal _picked(action: Dictionary)

# --- Pacing (seconds at 1x) ------------------------------------------------------
const FACE_OFF := 1.2
const STEP := 0.085              # one hex of walking
const WIND_UP := 0.10
const DELIVERY_MELEE := 0.18
const DELIVERY_RANGED := 0.16
const DELIVERY_PSY := 0.26
const RESULT := 0.30
const HITSTOP := 0.05
const BIG_HIT := 0.3
const SHAKE_MAX := 8.0
const BACK_SCALE := 0.7
const LAST_BLOW_SCALE := 1.8
const HEAL_TIME := 0.5
const AI_PAUSE := 0.28           # a beat before the computer acts, so the eye can follow
const NOTE_TIME := 0.22          # "Waits", "Holds"
const END_HOLD := 1.2

const HEADER_H := 58.0
const BOTTOM_H := 118.0
const SIDE_W := 196.0
## The forged icon on each order button.
const ORDER_ICONS := {"wait": "wait", "defend": "defend", "cast": "power", "waaagh": "attack", "glory": "attack", "oath": "attack", "miracle": "power", "pact": "power", "strike": "attack", "auto": "automate", "finish": "end_turn", "retreat": "stronghold", "skip": "next_hero", "speed": "speed"}

const HIT_COLOR := Color(1.0, 0.42, 0.32)
const BACK_COLOR := Color(0.55, 0.8, 1.0)
const PACT_COLOR := Color(0.71, 0.55, 1.0)       # a dark pact's words and the warp's toll (decision 0069)
const WAAAGH_COLOR := Color(0.56, 0.82, 0.42)    # the Waaagh! (decision 0070): its shout, its rings, its words
const GLORY_COLOR := Color(0.93, 0.74, 0.32)    # Chance for Glory (decision 0073): the Chaos Lord's ring and words
const OATH_COLOR := Color(0.96, 0.9, 0.72)       # the Oath of Moment (decision 0071): parchment over the sworn enemy
const MIRACLE_COLOR := Color(1.0, 0.94, 0.66)    # a Miracle die (decision 0072): candle gold over the stack it guides
const PSY_COLOR := Color(0.62, 0.55, 1.0)
const HEAL_COLOR := Color(0.75, 0.95, 0.45)
const REACH_COLOR := Color(0.83, 0.65, 0.29)
const TELE_COLOR := Color(0.55, 0.82, 1.0)   # teleport strike (decision 0067): the cold light of a teleporter
const SMOKE_COLOR := Color(0.66, 0.66, 0.63)  # smoke on the ground (decision 0082)
const FIRE_COLOR := Color(1.0, 0.56, 0.16)    # burning ground (decision 0084)
const HALLOW_COLOR := Color(0.98, 0.86, 0.5)  # hallowed ground (decision 0084)
const DARK_COLOR := Color(0.36, 0.22, 0.52)   # a power's darkness (decision 0084)
const ZONE_NAMES := {"smoke": "Smoke", "cursed": "Cursed earth", "vortex": "Vortex", "fire": "Holy fire", "hallowed": "Hallowed ground", "dark": "Darkness"}
const WALKERS := ["dreadnought", "deff_dread", "helbrute", "paragon_warsuits", "defiler", "killa_kans"]
## Steel, not flesh: hits on these throw sparks instead of blood.
const CASED := ["bolter", "shoota", "heavy"]   # guns that throw out spent cases
const MACHINES := ["dreadnought", "deff_dread", "helbrute", "paragon_warsuits", "defiler", "killa_kans", "exorcist", "necron_warriors"]
## How each terrain's painting is darkened to sit under the figures.
const GROUND_TINT := {
	".": Color(0.76, 0.72, 0.66), "=": Color(0.68, 0.64, 0.6), "r": Color(0.84, 0.8, 0.76),
	"h": Color(0.68, 0.62, 0.56), "#": Color(0.94, 0.9, 0.86), "~": Color(0.62, 0.64, 0.54),
}

## Where the obstacle cut-outs stand and burn (tools/art/make_battlefields.py).
const _DRESS := preload("res://scripts/ui/battle_dress_table.gd")

## Speed the player picked last, kept between battles.
static var remembered_speed := 1.0
static var _vignette: GradientTexture2D

var battle: Dictionary
var result: Dictionary = {}
var tb: TacticalBattle
## The map terrain the battle is fought on ("." ash plains, "=" road, "r" ruins, "h" hills,
## "#" crags, "~" sludge); "" lets the seed pick. A siege fights on the road before the
## walls and a lair in the ruins, whatever this says.
var ground := ""
var control := {"attacker": "human", "defender": "ai"}
var viewer_side := "attacker"
var time_scale := 1.0

var _replay := false
var _auto := {"attacker": false, "defender": false}
var _toks := {}                  # "side:slot" -> Tok
var _obstacles := {}             # Vector2i -> kind
var _objectives := {}            # Vector2i -> the side that holds it ("" for nobody): ground worth holding
var _sworn := {}                 # Vector2i -> true: objectives sworn to the Dark Gods (decision 0081), ringed in violet
var _held := {}                  # side -> [objectives held, the damage they give it this round]
var _stains: Array = []          # where stacks fell
var _cols := 13
var _rows := 9
var _hex := 50.0                 # hex size (centre to corner)
var _origin := Vector2.ZERO      # stage position of hex (0, 0)'s centre
var _view := Vector2(1600, 900)
var _speed := 1.0
var _fast := false               # skip animation (Finish now, Skip, abort)
var _retreat_armed := false      # Retreat was pressed once; a second press sounds it
var _finish_now := false
var _aborted := false
var _closed := false
var _ended := false
var _awaiting := false
var _casting := ""               # power id while the player picks its target
var _strike_instead := false   # [F]: the Chosen in a fight strike instead of walking out to fire (decision 0068)
var _turn_said := ""           # the turn's own line, before the pact's note
var _said := ""                # what the line under the field last said, without its centring
var _pacts := {}               # uid -> true: [P] has this stack make a dark pact with its blows (decision 0069)
var _glory_keys := {}          # token key -> true while its Chance for Glory is on: ringed until the round ends (decision 0073)
var _waaagh_keys := {}         # token key -> true while its side's Waaagh! is on: ringed until the round ends (decision 0070)
var _oath_keys := {}           # token key -> true while an Oath of Moment is sworn against it: marked until the round ends (decision 0071)
var _swearing := false         # O was pressed: the next click on an enemy swears the oath against it
var _miracle_for := -1         # uid of the stack told with [E] to spend a Miracle die on its shot or blow (decision 0072)
var _tele := {}                  # hexes the acting stack may teleport to (decision 0067): cell -> true
var _zones := {}                 # what powers left on the ground (decision 0082): id -> {"kind", "side", "centre", "cells", "rounds"}
var _gating := -1                # the stack picked for a gate power, while the player picks its hex
var _gate := {}                  # the hexes that stack may be set down on: cell -> true
var _hover := Vector2i(-1, -1)
var _mouse := Vector2.ZERO
var _reach := {}
var _plan := {}                  # what a click on the hovered hex would do
var _active_key := ""
var _t := 0.0
var _tweens: Array = []
var _round_n := 0
var _book: Control = null         # the spellbook, while it is open (B)

var _stage: Control
var _backdrop: Control
var _layered: BattleBackdrop     # the backdrop composed from the paintings, when there is one
var _grid: Layer
var _unit_layer: Layer
var _tint: ColorRect
var _fx: BattleScene.BattleFx
var _vfx: FxLayer                # dust, flashes, smoke and fire over the tokens
var _ground_fx: FxLayer          # under the tokens: rings on the ground, rune circles, scorches
var _marks: PowerMarks           # what powers leave on units while they last (decision 0048)
var _nums: FxNumbers             # damage that pops, "Destroyed", the round's banner, the turn marker
var _cam: StageCam               # shakes and zooms the stage (the field, not the panels)
var _pieces: SetPieces           # great powers, monster lords' entrances, a hero's fall; the battle music (decision 0036)
var _intro: SplitArt             # the two armies' paintings before battle is joined
var _outro: TextureRect          # the winner's painting behind the banner
var _ember_t := 0.0
var _haze_t := 0.0
var _title_label: Label
var _round_label: Label
var _big_title: Label
var _banner: Label
var _order_box: VBoxContainer
var _active_card: HBoxContainer
var _reach_edge_key := ""                      # _reach_outline: what the kept outline was made for
var _reach_edge := PackedVector2Array()
var _aura_edge_key := ""                       # _aura_outline: the same for a hero's aura
var _aura_edge := PackedVector2Array()
var _hover_card: HBoxContainer
var _message: RichTextLabel
var _buttons := {}
var _orders_box: VBoxContainer
var _continue_row: HBoxContainer
var _log_box: RichTextLabel
var _log_shown := 0
var _power_menu: Control
var _herald_box: VBoxContainer    # the herald's call during the muster (decision 0035)
var _herald_tw: Tween              # the herald's fade in and out, cut short when the muster ends
var _muster_pace := 1.0           # 0.5 while "Short great scenes" is on


## One stack or hero on the field. Plain data; the unit layer draws it.
class Tok:
	extends RefCounted
	var key := ""
	var side := ""
	var slot := 0
	var name := ""
	var unit_id := ""
	var is_hero := false
	var tex: Texture2D
	var cell := Vector2i.ZERO
	var pos := Vector2.ZERO       # the hex centre it stands on, in stage pixels
	var offset := Vector2.ZERO    # lunges and shakes
	var lift := 0.0               # wind-up and jump height
	var count := 0
	var start := 1
	var hp_frac := 1.0
	var hp_now := 0
	var alive := true
	var alpha := 1.0
	var tilt := 0.0
	var flash := 0.0
	var flash_col := Color.WHITE
	var defending := false
	var big := false
	var sfx := "blade"
	var phase := 0.0              # where in its idle breathing this token is
	var burn := 0.0               # 0..1: how far a fallen stack has charred to black
	var lean := 0.0               # forward lean while striking, in radians
	var fig := {}                 # its battle model's poses (Art.figure), empty: drawn as a card
	var fig_id := ""              # whose battle model that is: a unit id, or hero_<class>
	var rig: FigureRig            # draws and animates its figure(s) (decision 0020); null: a card
	var pose := "idle"            # the pose its model shows now
	var face := 1.0               # 1 faces right, -1 left (models are painted facing right)
	var honour := 0               # a hero's honours by level (HeroHonours.tier, decision 0035)
	var aura := Color.WHITE       # the light a hero of renown stands in


## A canvas that hands its drawing and input to the scene.
class Layer:
	extends Control
	var painter: Callable
	var on_input: Callable

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)

	func _gui_input(event: InputEvent) -> void:
		if on_input.is_valid():
			on_input.call(event)


# --- Setting up ------------------------------------------------------------------

## A battle to be played. ctl: {"attacker": "human" | "ai", "defender": ...}.
func setup(b: Dictionary, ctl: Dictionary, viewer: String) -> void:
	battle = b
	control = {"attacker": String(ctl.get("attacker", "human")), "defender": String(ctl.get("defender", "ai"))}
	viewer_side = viewer
	tb = TacticalBattle.new(b)
	_cols = tb.cols
	_rows = tb.rows
	_build()


## A finished played battle to watch again, from its events.
func setup_replay(b: Dictionary, r: Dictionary, viewer: String) -> void:
	battle = b
	result = r
	viewer_side = viewer
	control = {"attacker": "ai", "defender": "ai"}
	_replay = true
	for e in r.get("events", []):
		if e["t"] == "deploy":
			_cols = int(e["cols"])
			_rows = int(e["rows"])
			break
	_build()


func _build() -> void:
	GameData.ensure_loaded()
	_speed = remembered_speed
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if is_inside_tree():
		_view = get_viewport_rect().size
	_layout()

	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.028, 0.022)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_backdrop = _make_backdrop()
	_stage.add_child(_backdrop)
	_grid = Layer.new()
	_grid.painter = _paint_grid
	_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # obstacles are filled with painted ground
	_grid.modulate.a = 0.0
	_stage.add_child(_grid)
	_ground_fx = FxLayer.new()
	_ground_fx.sheet_scale = _hex / 50.0
	_stage.add_child(_ground_fx)
	_unit_layer = Layer.new()
	_unit_layer.painter = _paint_units
	_unit_layer.on_input = _on_field_input
	_unit_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_unit_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_unit_layer.mouse_exited.connect(func(): _set_hover(Vector2i(-1, -1)))
	_stage.add_child(_unit_layer)
	_marks = PowerMarks.new()
	_marks.scene = self
	_stage.add_child(_marks)
	_vfx = FxLayer.new()
	_vfx.sheet_scale = _hex / 50.0   # the pixelfx sheets' scales suit a hex of 50 pixels
	_stage.add_child(_vfx)
	_tint = ColorRect.new()
	_tint.color = Color(PSY_COLOR, 0.0)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_tint)
	_fx = BattleScene.BattleFx.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_fx)
	_nums = FxNumbers.new()
	_stage.add_child(_nums)
	_cam = StageCam.new()
	_cam.stage = _stage
	add_child(_cam)
	_pieces = SetPieces.new()
	_pieces.attach(self)

	_build_header()
	_build_order_column()
	_build_command_column()
	_build_bottom()

	_big_title = _outlined_label(String(battle.get("title", _default_title())), 54, UIKit.PARCHMENT)
	_big_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_big_title.position = Vector2(-700, -50)
	_big_title.size = Vector2(1400, 100)
	_big_title.modulate.a = 0.0
	add_child(_big_title)
	_banner = _outlined_label("", 84, UIKit.GOLD)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-600, -70)
	_banner.size = Vector2(1200, 140)
	_banner.modulate.a = 0.0
	add_child(_banner)


## The largest hex size that fits the field between the header, the two side columns
## and the bottom bar of the real window.
func _layout() -> void:
	var avail := Rect2(SIDE_W + 8.0, HEADER_H + 8.0, _view.x - 2.0 * SIDE_W - 16.0, _view.y - HEADER_H - BOTTOM_H - 16.0)
	var by_w := avail.size.x / (Hex.SQRT3 * (_cols + 0.5))
	var by_h := avail.size.y / (1.5 * (_rows - 1) + 2.0)
	_hex = floorf(minf(by_w, by_h))
	var field := Vector2(Hex.SQRT3 * _hex * (_cols + 0.5), _hex * (1.5 * (_rows - 1) + 2.0))
	_origin = avail.position + (avail.size - field) / 2.0 + Vector2(Hex.SQRT3 * _hex / 2.0, _hex)
	# Figures stand taller than their hex: leave the top row headroom under the header.
	_origin.y += minf(_hex * 0.3, maxf(0.0, (avail.size.y - field.y) / 2.0 + _hex * 0.3))


func _cell_pos(c: Vector2i) -> Vector2:
	return _origin + Hex.to_pixel(c, _hex)


func _cell_at(p: Vector2) -> Vector2i:
	return Hex.from_pixel(p - _origin, _hex)


func _in_field(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < _cols and c.y < _rows


func _default_title() -> String:
	return {"lair": "Assault on the lair", "siege": "Siege of the stronghold"}.get(String(battle.get("context", "field")), "Battle in the field")


func _outlined_label(text: String, size: int, col: Color) -> Label:
	var l := UIKit.label(text, size, col)
	l.add_theme_font_override("font", UIKit.display_font())
	l.add_theme_constant_override("outline_size", maxi(6, size / 6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_backdrop() -> Control:
	var ctx := String(battle.get("context", "field"))
	var art: Texture2D = null
	if battle.has("lair_type"):
		art = Art.tex("screens", "battle_lair_" + String(battle["lair_type"]))
	if art == null:
		art = Art.tex("screens", "battle_" + ctx)
	if art == null:
		art = Art.tex("screens", "battle_field")
	# Until a backdrop is painted for it (assets/art/screens), the battle stands in front of a land
	# composed from the paintings: the defender's sky and skyline, its stronghold or the lair on the
	# horizon, the battle's ground under the hexes (decision 0027).
	# A painted backdrop is laid whole, split at its horizon, with the same smoke and embers.
	var land := _faction_of("defender")
	if land == "" or int(battle["defender"].get("player", -1)) < 0:
		land = _faction_of("attacker") if ctx != "siege" else land
	if art != null and art.resource_path.begins_with("res://assets/art/"):
		_layered = BattleBackdrop.make_painted(battle, art, land, _view)
	else:
		_layered = BattleBackdrop.make(battle, _ground_code(), land, _view)
	if _layered != null:
		_layered.modulate.a = 0.0
		return _layered
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if art != null:
		var tr := Art.rect(art, Vector2.ZERO)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate = Color(0.92, 0.88, 0.84)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
	else:
		var glow := BattleScene.EmberGround.new()
		glow.context = ctx
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(glow)
	if Art.terrain(_ground_code(), 1) != null:
		var ground_layer := Layer.new()
		ground_layer.painter = _paint_ground
		ground_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ground_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(ground_layer)
	holder.modulate.a = 0.0
	return holder


## The terrain the field is painted with: the map's own ground where the battle is
## fought (a siege fights on the stronghold's paving, a lair among ruins when the map
## does not say); a skirmish picks one by its seed.
func _ground_code() -> String:
	var ctx := String(battle.get("context", "field"))
	if ctx == "siege":
		return "="
	if ctx == "lair":
		return "r"
	if ground != "":
		return ground
	var pick := [".", ".", "h", "#", "r"]
	return pick[absi(hash(battle.get("seed", 0))) % pick.size()]


## The hex field's bounds on the stage.
func _field_rect() -> Rect2:
	var tl := _origin - Vector2(Hex.SQRT3 * _hex / 2.0, _hex)
	return Rect2(tl, Vector2(Hex.SQRT3 * _hex * (_cols + 0.5), _hex * (1.5 * (_rows - 1) + 2.0)))


## The painted ground under the field: the terrain's painting, darkened, broken up with
## shadow so its tiling does not show, and fading into the dark at the edges.
func _paint_ground(ci: Control) -> void:
	var tex := Art.terrain(_ground_code(), 1)
	if tex == null:
		return
	var area := Rect2(Vector2(SIDE_W - 24.0, HEADER_H - 24.0), _view - Vector2(2.0 * SIDE_W - 48.0, HEADER_H + BOTTOM_H - 48.0))
	var ts := clampf(_hex * 7.5, 260.0, 512.0)
	var tint: Color = GROUND_TINT.get(_ground_code(), GROUND_TINT["."])
	var y := area.position.y
	while y < area.end.y:
		var hgt := minf(ts, area.end.y - y)
		var x := area.position.x
		while x < area.end.x:
			var w := minf(ts, area.end.x - x)
			ci.draw_texture_rect_region(tex, Rect2(x, y, w, hgt), Rect2(Vector2.ZERO, tex.get_size() * Vector2(w / ts, hgt / ts)), tint)
			x += ts
		y += ts
	var soft := FxLayer.soft_tex()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([battle.get("seed", 0), "ground"])
	for i in 16:
		var p := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		var r := _hex * rng.randf_range(1.6, 3.6)
		ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r * 0.7), Vector2(r, r * 0.7) * 2.0), false, Color(0.02, 0.015, 0.01, rng.randf_range(0.18, 0.4)))
	for i in 5:
		var p := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		var r := _hex * rng.randf_range(2.0, 3.5)
		ci.draw_texture_rect(soft, Rect2(p - Vector2(r, r * 0.7), Vector2(r, r * 0.7) * 2.0), false, Color(1.0, 0.5, 0.2, 0.05))
	ci.draw_texture_rect(_vignette_tex(), area, false, Color(0.035, 0.028, 0.022))


## Clear in the middle, dark at the rim: laid over the ground so it fades into the night.
static func _vignette_tex() -> Texture2D:
	if _vignette == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.62, 0.9, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.95)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_vignette = t
	return _vignette


func _build_header() -> void:
	var top := Panel.new()
	top.add_theme_stylebox_override("panel", UIKit.piece("bar_top"))
	top.position = Vector2.ZERO
	top.size = Vector2(_view.x, HEADER_H)
	add_child(top)
	var row := UIKit.hbox(16)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 90
	row.offset_right = -90
	row.offset_top = 4
	row.offset_bottom = -6
	top.add_child(row)
	var left := _side_title("attacker")
	left.custom_minimum_size.x = 380
	row.add_child(left)
	var mid := UIKit.hbox(16)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_label = UIKit.outline(UIKit.label(String(battle.get("title", _default_title())), 22, UIKit.GOLD), 4)
	_title_label.add_theme_font_override("font", UIKit.display_spaced(1))
	_title_label.clip_text = false
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(_title_label)
	_round_label = UIKit.outline(UIKit.caps("", 16, UIKit.PARCHMENT), 4)
	_round_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(_round_label)
	row.add_child(mid)
	var right := _side_title("defender")
	right.custom_minimum_size.x = 380
	row.add_child(right)
	# Each side's medallion over its end of the bar.
	for side in ["attacker", "defender"]:
		var fid := _faction_of(side)
		if fid == "":
			continue
		var med := UIKit.medallion(Art.emblem(fid), 70)
		med.position = Vector2(8, 3) if side == "attacker" else Vector2(_view.x - 78, 3)
		top.add_child(med)


## "Attacker" over the side's name in its colour; the defender's reads from the right.
func _side_title(side: String) -> Control:
	var v := UIKit.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var role := UIKit.outline(UIKit.caps("Attacker" if side == "attacker" else "Defender", 13, UIKit.DIM), 3)
	v.add_child(role)
	var l := UIKit.label(_side_name(side), 18, _side_color(side).lightened(0.35))
	l.add_theme_font_override("font", UIKit.display_spaced(1))
	l.clip_text = true
	l.custom_minimum_size.x = 360
	v.add_child(l)
	if side == "defender":
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return v


func _side_name(side: String) -> String:
	var b: Dictionary = battle[side]
	if String(b.get("name", "")) != "":
		return String(b["name"])
	var fid := _faction_of(side)
	if int(b["player"]) < 0 or fid == "":
		return "Neutral guards"
	return String(GameData.factions[fid]["name"])


func _faction_of(side: String) -> String:
	var b: Dictionary = battle[side]
	if b["hero"] != null:
		return String(GameData.hero_classes[b["hero"]["class_id"]]["faction"])
	for s in b["stacks"]:
		var f := String(GameData.unit(s["unit"])["faction"])
		return f if GameData.factions.has(f) else ""
	return ""


## Each side's colour on the field: its faction colour, and a bone grey for guards or
## for a defender of the attacker's own faction, so the two never look alike.
func _side_color(side: String) -> Color:
	var fid := _faction_of(side)
	if fid == "" or (side == "defender" and fid == _faction_of("attacker")):
		return Color(0.62, 0.58, 0.5)
	return GameData.faction_color(fid).lightened(0.15)


func _build_order_column() -> void:
	var p := UIKit.panel()
	p.position = Vector2(4, HEADER_H + 6)
	p.size = Vector2(SIDE_W - 8, _view.y - HEADER_H - BOTTOM_H - 12)
	add_child(p)
	var v := UIKit.vbox(6)
	p.add_child(v)
	v.add_child(UIKit.heading("Order", 15))
	_order_box = UIKit.vbox(5)
	_order_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_order_box.clip_contents = true
	v.add_child(_order_box)


func _build_command_column() -> void:
	var p := UIKit.panel()
	p.position = Vector2(_view.x - SIDE_W + 4, HEADER_H + 6)
	p.size = Vector2(SIDE_W - 8, _view.y - HEADER_H - BOTTOM_H - 12)
	add_child(p)
	var v := UIKit.vbox(10)
	p.add_child(v)
	v.add_child(UIKit.heading("Orders", 15))
	# The orders and their dividers, hidden together when the battle is over.
	_orders_box = UIKit.vbox(10)
	v.add_child(_orders_box)
	if not _replay:
		_add_button(_orders_box, "wait", "Wait  [W]", _on_wait, "Act later this round, after everyone else.")
		_add_button(_orders_box, "defend", "Defend  [D]", _on_defend, "Hold this ground: more defence until its next turn.")
		_add_button(_orders_box, "cast", "Power  [C]", _on_cast, "The hero's battle power.")
		_add_button(_orders_box, "waaagh", "Waaagh!  [G]", _on_waaagh, _waaagh_words("Once a battle: until the round ends"))
		_add_button(_orders_box, "glory", "Glory  [G]", _on_glory, "Chance for Glory, once a battle: %s. He still has his turn." % _glory_words())
		_add_button(_orders_box, "oath", "Oath  [O]", _on_oath, "Once a round: then click an enemy, and %s. The stack still has its turn." % _oath_words())
		_add_button(_orders_box, "miracle", "Miracle  [E]", _on_miracle, "Spend a Miracle die on this stack's shot or blow: %s. Press again to keep the die. %s" % [_miracle_words(), _miracle_gain_words()])
		_add_button(_orders_box, "pact", "Pact  [P]", _on_pact, "Make a dark pact with this stack's shot or blow: it deals more, and the warp may take some of them first. Press again to take it back.")
		_add_button(_orders_box, "strike", "Strike  [F]", _on_strike, "The Chosen in a fight: strike hand to hand instead of walking out to fire. Press again to fire.")
		_orders_box.add_child(UIKit.rule())
		_add_button(_orders_box, "auto", "Automate  [A]", _on_automate, "Let your officers fight this battle for you. Press again to take command back.")
		_add_button(_orders_box, "finish", "Finish now", _on_finish_now, "Fight the rest of the battle at once.")
		_add_button(_orders_box, "retreat", "Retreat", _on_retreat, "Quit the field: the hero escapes to a stronghold, the army is lost.")
		_opening_buttons()
	else:
		_add_button(_orders_box, "skip", "Skip  [Space]", _on_skip, "Jump to the end of the battle.")
	_add_button(_orders_box, "speed", "Speed %d×" % int(_speed), _cycle_speed, "How fast the battle plays.")
	_orders_box.add_child(UIKit.rule())
	_log_box = UIKit.rich("", 60)
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_box.scroll_following = true
	_log_box.add_theme_font_size_override("normal_font_size", 14)
	_log_box.add_theme_font_size_override("bold_font_size", 14)
	_log_box.add_theme_color_override("default_color", UIKit.DIM.lightened(0.2))
	_log_box.tooltip_text = "What has happened so far. Scroll to read back."
	v.add_child(_log_box)
	v.add_child(UIKit.rule())
	var help := UIKit.label("Lit hexes: move there.\nEnemy: shoot or charge.\nThe hex you charge from follows the mouse.\nDashed line: how far the weapon reaches at full strength." if not _replay else "A battle fought while you were away.", 14, UIKit.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)


## While the battle opens (the paintings, the march, the muster) no unit waits for an order yet:
## a unit's orders stay dimmed and Retreat hidden until the first turn begins and
## _refresh_buttons sets them. Automate and Finish now show as they will then, since both
## already work during the opening.
func _opening_buttons() -> void:
	for id in ["wait", "defend", "cast"]:
		(_buttons[id] as Button).disabled = true
	(_buttons["retreat"] as Button).visible = false
	(_buttons["waaagh"] as Button).visible = false
	(_buttons["glory"] as Button).visible = false
	(_buttons["oath"] as Button).visible = false
	(_buttons["miracle"] as Button).visible = false
	(_buttons["pact"] as Button).visible = false
	(_buttons["strike"] as Button).visible = false
	(_buttons["auto"] as Button).visible = control["attacker"] == "human" or control["defender"] == "human"
	(_buttons["finish"] as Button).visible = not _humans_in_command()


func _add_button(parent: Control, id: String, text: String, on_press: Callable, tip: String) -> void:
	var b := UIKit.icon_button(text, ORDER_ICONS.get(id, ""), on_press, tip)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 40)
	# The column is narrow: its labels are set a size smaller, and one that is still too
	# long is cut short instead of widening the column past the window's edge.
	b.add_theme_font_size_override("font_size", 15)
	b.clip_text = true
	parent.add_child(b)
	_buttons[id] = b


func _build_bottom() -> void:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UIKit.piece("bar_bottom"))
	p.position = Vector2(0, _view.y - BOTTOM_H + 2)
	p.size = Vector2(_view.x, BOTTOM_H - 2)
	add_child(p)
	var row := UIKit.hbox(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	row.offset_top = 8
	row.offset_bottom = -8
	p.add_child(row)
	_active_card = UIKit.hbox(10)
	_active_card.custom_minimum_size = Vector2(470, 0)
	row.add_child(_active_card)
	var mid := UIKit.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_message = UIKit.rich("")
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.fit_content = true
	_message.scroll_active = false
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(_message)
	_continue_row = UIKit.hbox(10)
	_continue_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(_continue_row)
	row.add_child(mid)
	_hover_card = UIKit.hbox(10)
	_hover_card.custom_minimum_size = Vector2(470, 0)
	_hover_card.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(_hover_card)


# --- Tokens ----------------------------------------------------------------------

func _key(side: String, slot: int) -> String:
	return "%s:%d" % [side, slot]


func _tok(side, slot) -> Tok:
	return _toks.get(_key(String(side), int(slot)))


func _tok_of(u: Dictionary) -> Tok:
	return _toks.get(_key(String(u["side"]), int(u["index"])))


func _make_tokens(deploy: Dictionary) -> void:
	_obstacles.clear()
	for o in deploy.get("obstacles", []):
		_obstacles[o["cell"]] = String(o["kind"])
	_objectives.clear()
	_sworn.clear()
	_zones.clear()
	for c in deploy.get("objectives", []):
		_objectives[c] = ""
	for d in deploy["units"]:
		var side := String(d["side"])
		var slot := int(d["slot"])
		var b: Dictionary = battle[side]
		var t := Tok.new()
		t.key = _key(side, slot)
		t.side = side
		t.slot = slot
		t.cell = d["cell"]
		t.pos = _cell_pos(t.cell)
		if slot == -1:
			var hero: Dictionary = b["hero"]
			t.is_hero = true
			t.name = String(hero["name"])
			t.count = 1
			t.tex = Art.hero_of(hero)
			t.fig_id = "hero_" + String(hero["class_id"])
			t.fig = Art.figure(t.fig_id)
			t.sfx = String(GameData.hero_classes[hero["class_id"]].get("sfx", "chainsword"))
			t.hp_now = int(HeroStats.compute(hero)["hp"])
			t.honour = HeroHonours.tier(hero)
			t.aura = HeroHonours.aura_color(hero)
			_make_rig(t, Art.hero_cutout_id(hero))
			if t.rig != null:
				t.rig.escort = HeroHonours.escort(hero)
				t.rig.banner = HeroHonours.banner(hero)
		else:
			var st: Dictionary = b["stacks"][slot]
			var u: Dictionary = GameData.unit(st["unit"])
			t.unit_id = String(st["unit"])
			t.name = String(u["name"])
			t.count = int(st["count"])
			t.tex = Art.unit(t.unit_id)
			t.fig_id = t.unit_id
			t.fig = Art.figure(t.fig_id)
			t.big = int(u["tier"]) >= 4
			t.sfx = String(u.get("sfx", "bolter" if u["ranged"] else "blade"))
			t.start = maxi(t.count, 1)
			_make_rig(t, t.unit_id)
		t.start = maxi(t.count, 1)
		t.phase = randf() * TAU
		t.face = -1.0 if side == "defender" else 1.0
		_toks[t.key] = t
	_grid.queue_redraw()
	_light_obstacles()
	# Figures are drawn at a third of their size: smooth that with mipmaps.
	if _unit_layer != null:
		_unit_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## The token's figure (decision 0020): its battle model when that is painted (pose sheet BM-*),
## else the figure cut out of its painting, animated in code; with neither it stays a card.
## A stack stands as a host of pictures of its model, more of them the more models it has
## (decision 0035, FigureRig.host_pictures); a hero stands alone, with its escort from level 15.
func _make_rig(t: Tok, cut_id: String) -> void:
	if t.is_hero:
		if not t.fig.is_empty():
			t.rig = FigureRig.from_sheet(t.fig, 1, Art.figure_masks(t.fig_id))
			return
		var htex := Art.cutout(cut_id)
		if htex != null:
			t.rig = FigureRig.from_cutout(htex, Art.cutout_mask(cut_id), float(Art.cutout_row(cut_id).get("face", 1)), 1)
			t.fig = t.rig.poses
		return
	if not t.fig.is_empty():
		var per := 1 if t.unit_id in FigureRig.ONE_TO_A_PICTURE else 3
		var n := FigureRig.host_pictures(t.start, per, t.big)
		t.rig = FigureRig.host(t.fig, Art.figure_masks(t.fig_id), n)
		t.rig.banner = HeroHonours.faction_banner(String(GameData.units.get(t.unit_id, {}).get("faction", "")))   # a great host carries its standard (decision 0052)
		return
	var tex := Art.cutout(cut_id)
	if tex == null:
		return
	var row := Art.cutout_row(cut_id)
	t.rig = FigureRig.host({}, {}, FigureRig.host_pictures(t.start, 1, t.big), tex, Art.cutout_mask(cut_id), float(row.get("face", 1)))
	t.rig.banner = HeroHonours.faction_banner(String(GameData.units.get(t.unit_id, {}).get("faction", "")))
	t.fig = t.rig.poses       # so the battle's animations treat it as a figure (a death pose, not a card's tip)


func _sync_from_rules() -> void:
	if tb == null:
		return
	for u in tb.units:
		var t := _tok_of(u)
		if t == null or bool(u.get("fled", false)):
			continue   # a hero who retreated has left the field
		t.count = int(u["count"]) if u["total_hp"] > 0 else 0
		t.hp_frac = clampf(float(u["total_hp"]) / maxf(1.0, float(u["start_hp"])), 0.0, 1.0)
		t.hp_now = maxi(0, int(u["total_hp"]))
		t.cell = u["cell"]
		t.pos = _cell_pos(t.cell)
		t.offset = Vector2.ZERO
		t.lift = 0.0
		t.defending = bool(u["defending"])
		if u["total_hp"] <= 0 and t.alive:
			_fall(t, true)
	_marks.from_rules(tb.units)


# --- Who commands ------------------------------------------------------------------

func _is_ai_turn(u: Dictionary) -> bool:
	var side := String(u["side"])
	return control[side] != "human" or _auto[side]


func _humans_in_command() -> bool:
	for side in ["attacker", "defender"]:
		if control[side] == "human" and not _auto[side]:
			return true
	return false


func _two_humans() -> bool:
	return control["attacker"] == "human" and control["defender"] == "human"


# --- The battle loop ---------------------------------------------------------------

## Plays the battle to its end, waits for Continue, then emits `done`. Await it.
func play() -> void:
	await _face_off()
	if _replay:
		for e in result.get("events", []):
			if _aborted:
				break
			await _show([e])
	else:
		await _show(tb.take_events())
		while not tb.over and not _aborted:
			var u := tb.active()
			_begin_turn(u)
			var action := {}
			if _finish_now:
				_fast = true
				tb.auto_finish()
				await _show(tb.take_events())
				break
			if _is_ai_turn(u):
				await _wait(AI_PAUSE)
				if _aborted:
					break
				if _finish_now or not _is_ai_turn(u):
					continue  # the player pressed Finish now or took command back
				action = BattleAI.choose(tb, u)
			else:
				action = await _player_action()
				if _aborted:
					break
				if String(action.get("type", "")) == "_again":
					continue
			_end_turn_ui()
			var why := tb.act(action)
			if why != "":
				_say("[color=#cf4f40]%s[/color]" % why)
				Audio.sfx("ui_deny")
				continue
			await _show(tb.take_events())
			_refresh_log()
		if not _aborted:
			result = tb.result()
	_fast = false
	_pieces.end_battle()
	if not _aborted:
		if _replay:
			_sync_from_result()
		else:
			_sync_from_rules()
		_refresh_log()
		await _outcome()
	done.emit()


func _player_action() -> Dictionary:
	_awaiting = true
	_refresh_plan()
	var a: Dictionary = await _picked
	_awaiting = false
	_casting = ""
	_gating = -1
	_gate = {}
	return a


func _pick(a: Dictionary) -> void:
	if _awaiting:
		_picked.emit(a)


func _begin_turn(u: Dictionary) -> void:
	_marks.from_rules(tb.units)
	var t := _tok_of(u)
	_active_key = t.key if t != null else ""
	if t != null:
		t.defending = false
	_reach = {} if _is_ai_turn(u) else tb.reach(u)
	_tele = {}
	_gating = -1
	_gate = {}
	_sync_zones()
	_strike_instead = false
	_swearing = false
	if _miracle_for != int(u["uid"]):
		_miracle_for = -1
	if not _is_ai_turn(u):
		for c in tb.teleport_cells(u):
			_tele[c] = true
	_casting = ""
	_close_power_menu()
	_refresh_order()
	_refresh_cards()
	_refresh_buttons()
	var who := ""
	if _two_humans() and not _is_ai_turn(u):
		who = "%s commands. " % _side_name(String(u["side"]))
	if _is_ai_turn(u):
		_say("[color=#8f8a7e]%s: %s acts…[/color]" % [_side_name(String(u["side"])), u["name"]])
	elif u["ranged"] and tb.fires_on_the_move(u) and tb.engaged(u):
		# The Chosen in a fight (decision 0068).
		_say("%s[b]%s[/b]: [b]Chosen Marauders[/b]: click an enemy and they walk out of the fight and fire (F has them strike hand to hand instead), or a lit hex to move." % [who, u["name"]])
	elif u["ranged"] and tb.fires_on_the_move(u):
		_say("%s[b]%s[/b]: click an enemy to shoot (it walks into its weapon's reach of %d hexes first, then fires), or a lit hex to move." % [who, u["name"], tb.range_of(u)])
	elif u["ranged"] and tb.can_shoot(u) and tb.has_trait(u, "long_range"):
		# Braced guns (decision 0068): no reach to speak of.
		_say("%s[b]%s[/b]: click an enemy to shoot (their braced guns fire at full strength at any distance), or a lit hex to move." % [who, u["name"]])
	elif u["ranged"] and tb.can_shoot(u):
		_say("%s[b]%s[/b]: click an enemy to shoot (full strength within %d hexes, the dashed line), or a lit hex to move." % [who, u["name"], tb.range_of(u)])
	elif u["ranged"]:
		_say("%s[b]%s[/b]: the enemy is too close to shoot. Fight hand to hand, or move away." % [who, u["name"]])
	elif not _tele.is_empty():
		_say("%s[b]%s[/b]: click a lit hex to move, or an enemy in reach to charge. [b]Teleport strike[/b], once a battle: click any hex with a blue mark (at least %d hexes from every enemy) and they appear there; it takes their turn." % [who, u["name"], int(TacticalBattle.trait_info("teleport").get("keep", 3))])
	elif _free_blast(u) != "":
		_say("%s[b]%s[/b]: click an enemy to strike with the mind. The warp blast is free once a round, and the hero still has its turn after it." % [who, u["name"]])
	elif _may_tend(u):
		_say("%s[b]%s[/b]: click one of your wounded stacks within %d hexes to tend it. Tending is free once a round, and the hero still has its turn after it.  [color=#8f8a7e]C: powers.  D: hold.[/color]" % [who, u["name"], int(tb.rule("tend_reach", 0))])
	elif int((u.get("aura", {}) as Dictionary).get("pct", 0)) > 0 and tb.living(String(u["side"])).size() > 1:
		var turned := ""
		if _aura_null_words(u["aura"]) != "":
			# The Canoness's Null Rod (decision 0074), in the same reach.
			turned = " and %s (%s)%s" % [_aura_null_words(u["aura"]), String(u["aura"]["null_name"]), ", as does it among them" if bool(u["aura"].get("self", false)) else ""]
		_say("%s[b]%s[/b]: its troops inside the gilt line, within %d hexes of it, deal %d%% more damage (%s)%s. Click a lit hex to move, or an enemy in reach to charge.  [color=#8f8a7e]C: powers.  D: hold.[/color]" % [who, u["name"], int(u["aura"]["reach"]), int(u["aura"]["pct"]), u["aura"]["name"], turned])
	elif not tb.abilities(u).is_empty():
		var spent := "the warp blast is spent for this round. Now " if bool(u.get("blasted", false)) else ""
		if bool(u.get("tended", false)):
			spent = "the wounded are tended for this round. Now "
		_say("%s[b]%s[/b]: %sclick a lit hex to move, or an enemy in reach to charge.  [color=#8f8a7e]C: powers.  D: hold.[/color]" % [who, u["name"], spent])
	else:
		_say("%s[b]%s[/b]: click a lit hex to move, or an enemy in reach to charge." % [who, u["name"]])
	if not _is_ai_turn(u) and tb.glory_problem(u) == "":
		# Chance for Glory (decisions 0069 and 0073): the Chaos Lord's to take, once a battle.
		_say(_said + "  [color=#d9b25f]G: take the [b]Chance for Glory[/b], once a battle: %s.[/color]" % _glory_words())
	elif not _is_ai_turn(u) and int(u.get("glory_pct", 0)) > 0:
		_say(_said + "  [color=#d9b25f][b]Chance for Glory[/b] is on until the round ends: his blows hand to hand, and the ones he answers with, deal %d%% more.[/color]" % int(u["glory_pct"]))
	if not _is_ai_turn(u) and _aura_ward_words(u.get("aura", {})) != "" and tb.living(String(u["side"])).size() > 1:
		# A hero whose presence wards its troops (decision 0071: the Librarian).
		_say(_said + "  [color=#9db8ff][b]%s[/b]: its troops inside the blue line take %d%% less damage%s.[/color]" % [String(u["aura"]["name"]), int(u["aura"]["ward"]), ", and so does it among them" if bool(u["aura"].get("self", false)) else ""])
	if not _is_ai_turn(u) and _aura_null_words(u.get("aura", {})) != "" and int(u["aura"].get("pct", 0)) <= 0 and tb.living(String(u["side"])).size() > 1:
		# A hero whose presence turns the warp aside (decision 0074: the Canoness's Null Rod).
		_say(_said + "  [color=#9db8ff][b]%s[/b]: its troops within %d hexes of it %s%s.[/color]" % [String(u["aura"]["null_name"]), int(u["aura"]["reach"]), _aura_null_words(u["aura"]), ", and so does it among them" if bool(u["aura"].get("self", false)) else ""])
	if not _is_ai_turn(u) and tb.waaagh_problem(u) == "":
		# The Waaagh! (decision 0070): this stack may raise the shout.
		_say(_said + "  [color=#8fd06a]G: call the [b]Waaagh![/b], once a battle: %s.[/color]" % _waaagh_words("until the round ends"))
	elif not _is_ai_turn(u) and u.has("waaagh"):
		_say(_said + "  [color=#8fd06a][b]The Waaagh! is on[/b] until the round ends: %s.[/color]" % _waaagh_gift_words(u["waaagh"]))
	if not _is_ai_turn(u) and tb.oath_problem(u) == "":
		# The Oath of Moment (decision 0071): this stack may swear it for its side.
		_say(_said + "  [color=#efe2b4]O: swear the [b]Oath of Moment[/b] against an enemy, once a round: +%d%% damage to it until the round ends.[/color]" % int(u.get("oath_pct", 0)))
	elif not _is_ai_turn(u) and int(u.get("oath_pct", 0)) > 0 and not tb.oath_target(String(u["side"])).is_empty():
		_say(_said + "  [color=#efe2b4][b]Oath of Moment[/b]: sworn against %s until the round ends.[/color]" % _unit_words(tb.oath_target(String(u["side"]))))
	_turn_said = _said
	if not _is_ai_turn(u) and tb.pact_pct(u) > 0:
		_say(_turn_said + _pact_note(u))
	if not _is_ai_turn(u) and tb.has_trait(u, "miracle_dice"):
		_say(_turn_said + _miracle_note(u))
	_refresh_plan()
	_turn_cue(t)


## The unit whose turn it is: a ring of light runs out from its feet and a chevron bobs over it.
func _turn_cue(t: Tok) -> void:
	if t == null or _fast or not t.alive or _nums == null:
		return
	var col := UIKit.GOLD.lerp(_side_color(t.side), 0.25)
	_ground_fx.ground_ring(_foot(t), col, _hex * 1.05, _dt(0.5), 3.0)
	_nums.mark(func() -> Vector2: return _head(t), col.lightened(0.2))


## The top of a token as drawn: its card's top edge, or its model's head.
func _head(t: Tok) -> Vector2:
	var top := _card_size().y
	if t.rig != null:
		top = _fig_size(t).y - 6.0
	return t.pos + t.offset + Vector2(0, _hex * 0.56 - 6.0 - t.lift - top)


func _end_turn_ui() -> void:
	_reach = {}
	_tele = {}
	_plan = {}
	_casting = ""
	_gating = -1
	_gate = {}
	_close_power_menu()


## Adds what happened since the last call to the battle log beside the field.
func _refresh_log() -> void:
	if _log_box == null:
		return
	var lines: Array = tb.log_lines if tb != null else result.get("log", [])
	while _log_shown < lines.size():
		var line := String(lines[_log_shown])
		_log_shown += 1
		if line.begins_with("—"):
			_log_box.append_text("[center][color=#c9ae78]%s[/color][/center]\n" % line.replace("—", "").strip_edges())
		else:
			_log_box.append_text(line.strip_edges() + "\n")


func _say(bbcode: String) -> void:
	_said = bbcode
	if _message != null:
		_message.text = "[center]%s[/center]" % bbcode


## Dark pacts (decision 0069): true while the stack whose turn it is has been told to
## make one with its blows.
func _pact_on(u: Dictionary) -> bool:
	return _pacts.get(int(u["uid"]), false) and tb.pact_pct(u) > 0


## P or the button "Pact": the stack whose turn it is makes a dark pact with its blow, or
## takes it back. False when it is nobody's to make.
func _on_pact() -> bool:
	var u := tb.active() if tb != null and _awaiting else {}
	if u.is_empty() or tb.pact_pct(u) <= 0:
		return false
	_pacts[int(u["uid"])] = not _pacts.get(int(u["uid"]), false)
	_say(_turn_said + _pact_note(u))
	Audio.sfx("pw_curse" if _pact_on(u) else "ui_click", -10.0)
	_refresh_buttons()
	_work_out_plan()
	queue_redraw()
	return true


## True for troops who walk out of a fight and fire (the Chosen, decision 0068) while an
## enemy stands next to them: F or the button "Strike" has them strike instead.
func _may_strike_instead(u: Dictionary) -> bool:
	return not u.is_empty() and not u["is_hero"] and tb.has_trait(u, "marauders") and tb.engaged(u)


## F or the button "Strike": the Chosen in a fight strike hand to hand, or fire after all.
func _on_strike() -> void:
	_strike_instead = not _strike_instead
	if tb != null and _awaiting:
		_refresh_buttons()
	_work_out_plan()
	queue_redraw()


## What the line under the field says of the acting stack's pact, and how to change it.
func _pact_note(u: Dictionary) -> String:
	# How often the warp takes its toll is the stack's own (decision 0077: the Chaos Icon).
	if _pact_on(u):
		return "  [color=#b48cff][b]Dark Pact[/b] sworn: +%d%% to its blow, and %d times in 100 the warp takes a tenth of them first (P takes it back).[/color]" % [tb.pact_pct(u), tb.pact_fail(u)]
	return "  [color=#b48cff]P: make a [b]dark pact[/b] with its blow (+%d%%; %d times in 100 the warp takes a tenth of them first).[/color]" % [tb.pact_pct(u), tb.pact_fail(u)]


## Miracle dice (decision 0072): true while the stack whose turn it is has been told to
## spend one on its shot or blow, and its side still holds one.
func _miracle_on(u: Dictionary) -> bool:
	return _miracle_for == int(u["uid"]) and tb.miracle_problem(u) == ""


## What a Miracle die does to a shot or a blow, in the data's numbers.
func _miracle_words() -> String:
	var pct := int(TacticalBattle.trait_info("miracle_dice").get("pct", 0))
	return "no roll is made and every one of them deals the most its weapon can" + (", and %d%% more" % pct if pct > 0 else "")


## How a side comes by Miracle dice, in the data's numbers.
func _miracle_gain_words() -> String:
	var info := TacticalBattle.trait_info("miracle_dice")
	var ways: Array = []
	if int(info.get("per_round", 0)) > 0:
		ways.append("as each round begins")
	if int(info.get("per_fallen", 0)) > 0:
		ways.append("whenever one of your stacks is destroyed")
	if ways.is_empty():
		return ""
	var last := String(ways.pop_back())
	return "A die comes %s." % (last if ways.is_empty() else "%s and %s" % [", ".join(ways), last])


## What the line under the field says of the acting stack's Miracle dice.
func _miracle_note(u: Dictionary) -> String:
	var dice := tb.miracle_dice(String(u["side"]))
	if _miracle_on(u):
		return "  [color=#ffe9a0][b]Miracle[/b] called: %s (E keeps the die). Dice held: %d.[/color]" % [_miracle_words(), dice]
	if dice > 0:
		return "  [color=#ffe9a0]E: spend a [b]Miracle die[/b] on its shot or blow (%d held): %s.[/color]" % [dice, _miracle_words()]
	return "  [color=#b8a878]No Miracle die is held. %s[/color]" % _miracle_gain_words()


## E, or the button: the stack whose turn it is spends a Miracle die on its shot or
## blow (decision 0072); E again keeps the die.
func _on_miracle() -> void:
	if not _awaiting or tb == null:
		return
	var u := tb.active()
	if u.is_empty() or not tb.has_trait(u, "miracle_dice"):
		return
	if _miracle_for == int(u["uid"]):
		_miracle_for = -1
		Audio.sfx("ui_click", -10.0)
	else:
		var why := tb.miracle_problem(u)
		if why != "":
			_say("[color=#cf4f40]%s[/color]" % why)
			Audio.sfx("ui_deny")
			return
		_miracle_for = int(u["uid"])
		Audio.sfx("pw_bless", -10.0)
	_say(_turn_said + _miracle_note(u))
	_work_out_plan()
	queue_redraw()


## What the Waaagh! gives, in the data's numbers (decision 0070).
## What the Chaos Lord's Chance for Glory gives, with the data's number.
func _glory_words() -> String:
	return "until the round ends his blows hand to hand, and the ones he answers with, deal %d%% more" % int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))


func _waaagh_words(lead: String) -> String:
	var info := TacticalBattle.trait_info("waaagh")
	var s := "%s the Orks walk %d hexes farther and strike %d%% harder hand to hand" % [lead, int(info.get("move", 0)), int(info.get("pct", 0))]
	if int(info.get("ward_pct", 0)) > 0:
		s += ", and take %d%% less damage" % int(info.get("ward_pct", 0))
	return s


## What the Waaagh! gives one stack while it is on (TacticalBattle.waaagh_gift).
func _waaagh_gift_words(gift: Dictionary) -> String:
	var s := "it walks %d hexes farther and strikes %d%% harder hand to hand" % [int(gift["move"]), int(gift["pct"])]
	if int(gift["ward"]) > 0:
		s += ", and takes %d%% less damage" % int(gift["ward"])
	return s


## What a hero's aura wards off its troops (decision 0071), in words: "take 20% less
## damage (Mental Fortress)"; "" for an aura that wards nothing.
func _aura_ward_words(aura: Dictionary) -> String:
	if int(aura.get("ward", 0)) <= 0:
		return ""
	return "take %d%% less damage (%s)" % [int(aura["ward"]), String(aura.get("name", "Aura"))]


## What a hero's aura turns aside of the warp (decision 0074), in words: "take 40% less
## harm from powers and warp blasts"; "" for an aura that turns nothing aside.
func _aura_null_words(aura: Dictionary) -> String:
	if int(aura.get("null", 0)) <= 0:
		return ""
	return "take %d%% less harm from powers and warp blasts" % int(aura["null"])


## The name of what turns the warp aside from the unit where it stands now ("" if
## nothing does).
func _null_name(u: Dictionary) -> String:
	if int(u.get("aura_null_pct", 0)) <= 0:
		return ""
	for h in tb.sides[u["side"]]:
		if h["is_hero"] and h["total_hp"] > 0 and int((h.get("aura", {}) as Dictionary).get("null", 0)) > 0:
			return String(h["aura"].get("null_name", "Aura"))
	return ""


## The name of the aura that wards the unit where it stands now ("" if none does).
## What the ward a leader's life gives a stack is called (decision 0077: Da Boss' Ladz;
## decision 0080: Sworn Protectors).
func _lead_name(u: Dictionary) -> String:
	var t := tb.lead_trait(u)
	return String(TacticalBattle.trait_info(t if t != "" else "da_boss_ladz").get("name", "Ward"))


## The name of the living hero of the unit's side ("their hero" if it has none).
func _leader_name(u: Dictionary) -> String:
	for h in tb.sides[String(u["side"])]:
		if h["is_hero"] and h["total_hp"] > 0:
			return String(h["name"])
	return "their hero"


func _ward_name(u: Dictionary) -> String:
	if int(u.get("aura_ward_pct", 0)) <= 0:
		return ""
	for h in tb.sides[u["side"]]:
		if h["is_hero"] and h["total_hp"] > 0 and int((h.get("aura", {}) as Dictionary).get("ward", 0)) > 0:
			return String(h["aura"].get("name", "Aura"))
	return "Aura"


## What the Oath of Moment gives, in the data's numbers (decision 0071).
func _oath_words() -> String:
	return "until the round ends the Space Marines deal %d%% more damage to it with shots and blows" % int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0))


## A unit as the lines under the field name it: "12 Boyz", or a hero's name.
func _unit_words(u: Dictionary) -> String:
	return String(u["name"]) if u["is_hero"] else "%d %s" % [int(u["count"]), String(u["name"])]


# --- Orders from the player --------------------------------------------------------

func _on_wait() -> void:
	_pick({"type": "wait"})


## G, or the button: the stack whose turn it is calls its side's Waaagh! and still acts.
func _on_waaagh() -> void:
	if not _awaiting or tb == null:
		return
	var why := tb.waaagh_problem(tb.active())
	if why != "":
		_say("[color=#cf4f40]%s[/color]" % why)
		Audio.sfx("ui_deny")
		return
	_pick({"type": "waaagh"})


## G, or the button: the Chaos Lord takes his Chance for Glory and still acts.
func _on_glory() -> void:
	if not _awaiting or tb == null:
		return
	var why := tb.glory_problem(tb.active())
	if why != "":
		_say("[color=#cf4f40]%s[/color]" % why)
		Audio.sfx("ui_deny")
		return
	_pick({"type": "glory"})


## O, or the button: the next click on an enemy swears the side's Oath of Moment against
## it (decision 0071); O again, or Escape, takes the aim back.
func _on_oath() -> void:
	if not _awaiting or tb == null:
		return
	if _swearing:
		_swearing = false
		_say(_turn_said)
	else:
		var why := tb.oath_problem(tb.active())
		if why != "":
			_say("[color=#cf4f40]%s[/color]" % why)
			Audio.sfx("ui_deny")
			return
		if _power_menu != null or _casting != "":
			_on_cast()   # the power is put away first
		_swearing = true
		_say("[color=#efe2b4][b]Oath of Moment[/b]: click the enemy to swear it against; %s.[/color]  [color=#8f8a7e]O or Esc: not now.[/color]" % _oath_words())
		Audio.sfx("ui_click", -6.0)
	_refresh_plan()
	queue_redraw()


func _on_defend() -> void:
	_pick({"type": "defend"})


func _on_cast() -> void:
	if not _awaiting or tb == null:
		return
	if _power_menu != null:
		_close_power_menu()
		return
	var u := tb.active()
	var abs := tb.abilities(u)
	if abs.is_empty():
		return
	_swearing = false   # an oath being aimed is put away first: one aim at a time
	if _casting != "":
		_casting = ""
		_begin_turn(u)
		return
	if abs.size() == 1 and int(abs[0]["cost"]) == 0:
		_choose_power(abs[0])
	else:
		_open_power_menu(u, abs)


## The hero's powers with their cost; one that cannot be cast now is greyed out and
## its tooltip says why.
func _open_power_menu(u: Dictionary, abs: Array) -> void:
	_close_power_menu()
	var p := UIKit.panel()
	var v := UIKit.vbox(6)
	p.add_child(v)
	v.add_child(UIKit.title("Powers", 18))
	var pool := _points_text(u)
	if pool != "":
		v.add_child(UIKit.label(pool, 15, UIKit.GOLD))
	v.add_child(UIKit.rule())
	for ab in abs:
		var price := "free" if int(ab["cost"]) == 0 else "%d %s" % [int(ab["cost"]), ab["points"]]
		var tip := String(ab["text"])
		if String(ab["why"]) != "":
			tip += "\n" + String(ab["why"])
		if ab.get("held", false):
			tip += "\nHeld back on the hero screen: your officers will not cast it, you can."
		var b := UIKit.button("%s  ·  %s" % [ab["name"], price], _choose_power.bind(ab), tip)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 40)
		b.disabled = String(ab["why"]) != ""
		var row := UIKit.hbox(8)
		row.add_child(_power_icon(ab, not b.disabled))
		row.add_child(b)
		v.add_child(row)
	v.add_child(UIKit.rule())
	var cancel := UIKit.button("Cancel  [Esc]", _close_power_menu)
	cancel.focus_mode = Control.FOCUS_NONE
	v.add_child(cancel)
	add_child(p)
	# Beside the orders column, clear of its buttons.
	p.position = Vector2(_view.x - SIDE_W - p.get_combined_minimum_size().x - 22.0, HEADER_H + 96.0)
	_power_menu = p


## The picture beside a power on the list. The free warp blast and the tending of the
## wounded are not the spell rules' powers: the blast gets the blast picture in the warp's
## own colour, the tending the healing picture in the colour of healing.
func _power_icon(ab: Dictionary, usable: bool) -> Control:
	if GameData.powers.has(String(ab["id"])):
		var tile := UIKit.power_tile(String(ab["id"]), 40, usable)
		tile.tooltip_text = ""
		return tile
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.04)
	sb.border_color = PSY_COLOR.darkened(0.15) if usable else Color("#3a3328")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(3)
	box.add_theme_stylebox_override("panel", sb)
	box.custom_minimum_size = Vector2(40, 40)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tend := String(ab["id"]) == TacticalBattle.TEND
	if tend and usable:
		sb.border_color = HEAL_COLOR.darkened(0.3)
	var r := Art.rect(Art.icon("power_heal" if tend else "power_blast"), Vector2(30, 30))
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = (HEAL_COLOR if tend else PSY_COLOR).lightened(0.35) if usable else Color(0.45, 0.43, 0.4)
	box.add_child(r)
	return box


func _close_power_menu() -> void:
	if _power_menu != null and is_instance_valid(_power_menu):
		_power_menu.queue_free()
	_power_menu = null


## A power picked from the list or the button: one aimed at a single unit waits for
## the click on its target, any other is cast at once.
func _choose_power(ab: Dictionary) -> void:
	_close_power_menu()
	if not _awaiting:
		return
	if String(ab["why"]) != "":
		_say("[color=#cf4f40]%s[/color]" % String(ab["why"]))
		Audio.sfx("ui_deny")
		return
	var aim := String(ab["target"])
	if aim in Powers.AIM_ENEMY or aim == "ally":
		_casting = String(ab["id"])
		var whom := "one of your own units"
		match aim:
			"enemy":
				whom = "an enemy"
			"area":
				whom = "an enemy: it and everyone around it are struck"
			"line":
				whom = "an enemy up to %d hexes away: the line runs from the hero through it" % int(GameData.powers[String(ab["id"])]["effect"].get("length", 6))
			"chain":
				whom = "an enemy: the power leaps on from it"
		if not TacticalBattle.gate_of(_casting).is_empty():
			whom = "one of your stacks on foot, then the hex to set it down on"
		_say("[color=#b9a6ff][b]%s[/b][/color]: click %s. %s  [color=#8f8a7e](C or Esc to cancel)[/color]" % [ab["name"], whom, ab["text"]])
		_refresh_plan()
	else:
		_pick({"type": "cast", "power": String(ab["id"])})


## "Faith: 12 of 20" for a hero with a pool of power points, else "".
func _points_text(u: Dictionary) -> String:
	if int(u.get("pp_max", 0)) <= 0:
		return ""
	var points: String = GameData.disciplines.get(String(u.get("discipline", "")), {}).get("points", "Points")
	return "%s: %d of %d" % [points, int(u.get("pp", 0)), int(u["pp_max"])]


## Automate hands a side to its officers (the battle AI); pressed again it gives the
## command back. It acts on the side whose unit is up; while a side nobody at the table
## commands is acting, it acts on every side a person owns.
func _on_automate() -> void:
	if tb == null or tb.over:
		return
	var side := _automate_side()
	if side != "":
		_auto[side] = not _auto[side]
	else:
		var hand_over := _humans_in_command()
		for s in ["attacker", "defender"]:
			if control[s] == "human":
				_auto[s] = hand_over
	if _humans_in_command():
		_finish_now = false
	_refresh_buttons()
	_pick({"type": "_again"})


## The side the Automate button speaks for right now ("" for all the players' sides).
func _automate_side() -> String:
	var u := tb.active() if tb != null else {}
	if not u.is_empty() and control[String(u["side"])] == "human":
		return String(u["side"])
	return ""


func _on_finish_now() -> void:
	if tb == null or tb.over or _humans_in_command():
		return
	_finish_now = true
	_fast = true
	_pick({"type": "_again"})


## Retreat (decision 0029) asks to be pressed twice: the first press says what it
## costs, the second sounds it.
func _on_retreat() -> void:
	if not _awaiting or tb == null or tb.over:
		return
	var u := tb.active()
	var side := String(u["side"])
	var why := tb.retreat_problem(side)
	if why != "":
		_say("[color=#cf4f40]%s[/color]" % why)
		Audio.sfx("ui_deny")
		return
	if not _retreat_armed:
		_retreat_armed = true
		var b: Dictionary = battle[side]
		_say("[color=#cf4f40]Retreat?[/color] %s escapes to the %s and lives to fight again, but the army is lost. Press Retreat again to sound it." % [b["hero"]["name"], b["retreat"]])
		(_buttons["retreat"] as Button).text = "Sound retreat!"
		return
	_pick({"type": "retreat"})


func _on_skip() -> void:
	_fast = true
	_kill_tweens()


func _cycle_speed() -> void:
	_speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}.get(_speed, 1.0)
	remembered_speed = _speed
	Prefs.set_value("battle_speed", _speed)   # the settings panel shows it, and the next battle starts at it
	(_buttons["speed"] as Button).text = "Speed %d×" % int(_speed)


func _refresh_buttons() -> void:
	if _replay or tb == null:
		return
	var u := tb.active()
	var mine := not u.is_empty() and not _is_ai_turn(u)
	(_buttons["wait"] as Button).disabled = not mine or bool(u.get("waited", false))
	(_buttons["defend"] as Button).disabled = not mine
	var cast: Button = _buttons["cast"]
	var abs: Array = tb.abilities(u) if mine else []
	cast.disabled = not abs.any(func(ab): return String(ab["why"]) == "")
	if abs.is_empty():
		cast.text = "Power  [C]"
		cast.tooltip_text = "Only a hero with a battle power can use this."
	elif abs.size() == 1 and int(abs[0]["cost"]) == 0:
		cast.text = "%s  [C]" % String(abs[0]["name"])
		cast.tooltip_text = String(abs[0]["text"])
	else:
		cast.text = "Powers  [C]"
		cast.tooltip_text = "The hero's powers and what they cost. %s" % _points_text(u)
	# The Waaagh! (decision 0070): offered on the turn of a stack that may call it.
	(_buttons["waaagh"] as Button).visible = mine and tb.waaagh_problem(u) == ""
	# Chance for Glory (decision 0073): offered on the Chaos Lord's turn until he takes it.
	(_buttons["glory"] as Button).visible = mine and tb.glory_problem(u) == ""
	# The Oath of Moment (decision 0071): offered while the side has not sworn it this round.
	(_buttons["oath"] as Button).visible = mine and tb.oath_problem(u) == ""
	# A Miracle die (decision 0072): offered while the side holds one for this stack.
	(_buttons["miracle"] as Button).visible = mine and tb.miracle_problem(u) == ""
	# A dark pact (decision 0069) and the Chosen's blow instead of their shot (decision
	# 0068) had keys only: a person with the mouse now has a button for each (decision 0076).
	var pact: Button = _buttons["pact"]
	pact.visible = mine and tb.pact_pct(u) > 0
	pact.text = "Pact sworn  [P]" if pact.visible and _pact_on(u) else "Pact  [P]"
	var strike: Button = _buttons["strike"]
	strike.visible = mine and _may_strike_instead(u)
	strike.text = "Fire  [F]" if _strike_instead else "Strike  [F]"
	var auto: Button = _buttons["auto"]
	var side := _automate_side()
	var handed_over: bool = _auto[side] if side != "" else not _humans_in_command()
	auto.text = "Take over  [A]" if handed_over else "Automate  [A]"
	auto.visible = control["attacker"] == "human" or control["defender"] == "human"
	(_buttons["finish"] as Button).visible = not _humans_in_command()
	var retreat: Button = _buttons["retreat"]
	_retreat_armed = false
	retreat.text = "Retreat"
	retreat.visible = mine and GameState.can_retreat(battle, String(u["side"]))
	retreat.disabled = not mine or tb.retreat_problem(String(u["side"])) != ""


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if Audio.settings_open():
		return   # the settings panel is over the battlefield: its keys wait
	if _pieces != null and _pieces.playing():
		# A great scene is playing: Space, Esc or Enter skips it; other keys wait.
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
			_pieces.skip()
		get_viewport().set_input_as_handled()
		return
	var handled := true
	if _ended:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_close()
	elif _replay:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
			_on_skip()
	else:
		match event.keycode:
			KEY_W:
				_on_wait()
			KEY_D:
				_on_defend()
			KEY_C:
				_on_cast()
			KEY_F:
				# The Chosen in a fight: strike hand to hand, or walk out and fire (decision 0068).
				_on_strike()
			KEY_P:
				# The troops of Chaos: make a dark pact with the blow, or not (decision 0069).
				if not _on_pact():
					handled = false
			KEY_G:
				# The Orks: call the Waaagh!, once a battle (decision 0070). The Chaos Lord:
				# take the Chance for Glory, once a battle (decision 0073).
				var gu := tb.active() if tb != null and _awaiting else {}
				if not gu.is_empty() and tb.has_trait(gu, "waaagh"):
					_on_waaagh()
				elif not gu.is_empty() and tb.has_trait(gu, "chance_for_glory"):
					_on_glory()
				else:
					handled = false
			KEY_O:
				# The Space Marines: swear the Oath of Moment, once a round (decision 0071).
				var ou := tb.active() if tb != null and _awaiting else {}
				if not ou.is_empty() and tb.has_trait(ou, "oath_of_moment"):
					_on_oath()
				else:
					handled = false
			KEY_E:
				# The Adepta Sororitas: spend a Miracle die on the blow, or keep it (decision 0072).
				var eu := tb.active() if tb != null and _awaiting else {}
				if not eu.is_empty() and tb.has_trait(eu, "miracle_dice"):
					_on_miracle()
				else:
					handled = false
			KEY_A:
				_on_automate()
			KEY_B:
				_open_spellbook()
			KEY_H:
				_next_host_style()
			KEY_ESCAPE:
				if _swearing:
					_on_oath()
				elif _power_menu != null or _casting != "":
					_on_cast()
			_:
				handled = false
	if handled:
		get_viewport().set_input_as_handled()


## H: the next way of standing hosts (FigureRig.HOST_STYLES, decision 0058), kept in the settings.
## Every stack's figures are stood again at once, so the three can be compared on the same battle.
func _next_host_style() -> void:
	var i := FigureRig.HOST_STYLES.find(FigureRig.host_style)
	var style := String(FigureRig.HOST_STYLES[(i + 1) % FigureRig.HOST_STYLES.size()])
	Prefs.set_value("host_style", style)
	FigureRig.host_style = style
	_restand_hosts()
	_say("[color=#d9b25f]Hosts stand as: %s[/color] (H changes it)" % String(FigureRig.HOST_STYLE_NAMES[style]))


## Stands every living stack's figures again in the current host style.
func _restand_hosts() -> void:
	for key in _toks:
		var t: Tok = _toks[key]
		if t.is_hero or t.rig == null or not t.alive:
			continue
		var old: FigureRig = t.rig
		t.fig = Art.figure(t.fig_id)
		_make_rig(t, t.unit_id)
		if t.rig == null:
			t.rig = old
			continue
		t.rig.banner = old.banner
		t.rig.take_over(old, t.count, t.start)
	_grid.queue_redraw()


## B: the spellbook of the hero of the side giving orders (decision 0032). It only shows;
## the battle waits for orders meanwhile, as before.
func _open_spellbook() -> void:
	if _book != null and is_instance_valid(_book):
		return
	var side := viewer_side
	if _two_humans() and _active_key != "":
		side = _active_key.get_slice(":", 0)
	var h: Variant = battle.get(side, {}).get("hero")
	if h == null:
		return
	_book = Control.new()
	_book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book.theme = UIKit.theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book.add_child(center)
	var book := Spellbook.new()
	center.add_child(book)
	book.setup(h)
	add_child(_book)
	Audio.sfx("ui_open")
	book.closed.connect(func():
		Audio.sfx("ui_close")
		_book.queue_free()
		_book = null)


func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		_set_hover(_cell_at(event.position))
		if _plan.get("kind", "") == "attack":
			_refresh_plan()  # the hex to charge from follows the mouse inside the target's hex
	elif event is InputEventMouseButton and event.pressed:
		_mouse = event.position
		_set_hover(_cell_at(event.position))
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _ended:
				return
			if _replay:
				_on_skip()
			else:
				click_cell(_hover)
		elif event.button_index == MOUSE_BUTTON_RIGHT and _casting != "":
			_on_cast()
		_unit_layer.accept_event()


func _set_hover(c: Vector2i) -> void:
	if not _in_field(c):
		c = Vector2i(-1, -1)
	if c == _hover:
		return
	_hover = c
	_refresh_plan()
	_refresh_hover_card()


## Gives the order a click on `cell` means for the unit whose turn it is. Public so
## tests can play a battle without a mouse.
func click_cell(cell: Vector2i) -> void:
	if not _awaiting:
		return
	_hover = cell
	_refresh_plan()
	match String(_plan.get("kind", "")):
		"move":
			_pick({"type": "move", "to": cell})
		"shoot":
			var shot := {"type": "shoot", "target": _plan["target"]}
			if _plan.has("from"):
				shot["from"] = _plan["from"]
			if _plan.get("pact", false):
				shot["pact"] = true
			if _plan.get("miracle", false):
				shot["miracle"] = true
			_pick(shot)
		"attack":
			var blow := {"type": "attack", "target": _plan["target"], "from": _plan["from"]}
			if _plan.get("pact", false):
				blow["pact"] = true
			if _plan.get("miracle", false):
				blow["miracle"] = true
			_pick(blow)
		"cast":
			var cast := {"type": "cast", "power": _plan["power"], "target": _plan["target"]}
			if _plan.has("to"):
				cast["to"] = _plan["to"]   # a gate's hex (decision 0082)
			_pick(cast)
		"gate_pick":
			_pick_for_gate(int(_plan["target"]))
		"oath":
			_swearing = false
			_pick({"type": "oath", "target": _plan["target"]})
		"teleport":
			_pick({"type": "teleport", "to": cell})
		_:
			if String(_plan.get("why", "")) != "":
				_say("[color=#cf4f40]%s[/color]" % String(_plan["why"]))
				Audio.sfx("ui_deny")


## Works out what a click on the hovered hex would do, for the highlight, the forecast
## and the click itself: {"kind": "move" | "shoot" | "attack" | "cast" | "", ...}.
func _refresh_plan() -> void:
	_work_out_plan()
	if _unit_layer == null or not is_inside_tree() or is_queued_for_deletion():
		return  # a new cursor while the screen is taken down would make the window look for a control that is going
	# The forged cursor says what the click would do (decision 0021).
	var kind := "pointer"
	match String(_plan.get("kind", "")):
		"move":
			kind = "move"
		"attack":
			kind = "attack"
		"shoot":
			kind = "shoot"
		"cast", "teleport", "oath", "gate_pick":
			kind = "cast"
		_:
			if _plan.has("why"):
				kind = "blocked"
			elif not _awaiting and not _ended and not _replay and tb != null and not tb.over and _in_field(_hover):
				kind = "busy"
	_unit_layer.mouse_default_cursor_shape = Cursors.shape(kind)


func _work_out_plan() -> void:
	_plan = {}
	if not _awaiting or tb == null or tb.over or not _in_field(_hover):
		return
	var u := tb.active()
	if u.is_empty():
		return
	var target := tb.unit_at(_hover)
	if _swearing:
		# The Oath of Moment (decision 0071) is being sworn: a click names the enemy.
		if not target.is_empty() and tb.oath_problem(u, target) == "":
			_plan = {"kind": "oath", "target": target["uid"], "head": "Oath of Moment", "text": "Sworn against them until the round ends\nThe Space Marines deal %d%% more to them\nIt does not take this stack's turn" % int(u.get("oath_pct", 0))}
		else:
			_plan = {"kind": "", "why": "Click an enemy to swear the oath against, or press O to keep it for later."}
		return
	if _casting != "":
		var ab := tb._ability(u, _casting)
		var valid: Array = tb.power_targets(u, _casting)
		var aim := target
		if aim.is_empty():
			# A fallen stack can be raised where it fell.
			for c in valid:
				if c["total_hp"] <= 0 and c["cell"] == _hover:
					aim = c
		var gate := TacticalBattle.gate_of(_casting)
		if not gate.is_empty() and _gating >= 0 and _gate.has(_hover):
			# A gate (decision 0082): the stack is picked, this is the hex it is set down on.
			_plan = {"kind": "cast", "power": _casting, "target": _gating, "to": _hover, "head": String(ab.get("name", "Power")),
				"text": "%s step out of the warp here\nIt takes the hero's turn, not theirs" % String(tb.unit(_gating)["name"])}
			if _objectives.has(_hover) and _objectives[_hover] != String(u["side"]) and tb.can_take(tb.unit(_gating), _hover):
				_plan["text"] = String(_plan["text"]) + "\nAnd they take this ground"
			var harm := tb.hazard_at(tb.unit(_gating), _hover)
			if harm > 0:
				_plan["text"] = String(_plan["text"]) + "\n[color=#cf4f40]%s[/color]" % _hazard_words(tb.unit(_gating), _hover)
		elif not gate.is_empty() and not aim.is_empty() and valid.has(aim):
			_plan = {"kind": "gate_pick", "target": aim["uid"], "head": String(ab.get("name", "Power")),
				"text": "Click them, then a hex with a blue mark\nAt least %d hexes from every enemy" % int(gate.get("keep", 2))}
		elif not gate.is_empty() and _gating >= 0:
			_plan = {"kind": "", "why": "Click a hex with a blue mark to set them down on, or another of your stacks."}
		elif not aim.is_empty() and valid.has(aim):
			_plan = {"kind": "cast", "power": _casting, "target": aim["uid"], "head": String(ab.get("name", "Power")), "text": _power_words(u, ab, aim)}
			var ground := TacticalBattle.ground_of(_casting)
			if String(ground.get("kind", "")) in ["smoke", "hallowed", "dark"]:
				_plan["cells"] = Hex.within(aim["cell"], int(ground.get("radius", 1)))
			if String(ground.get("kind", "")) == "hallowed":
				_plan["text"] = String(_plan["text"]) + "\nThe ground stays hallowed for %d rounds:\nyours on it mend %d as each round ends" % [
					int(ground.get("rounds", 2)), int(Powers.strength(_casting, u) * float(ground.get("pct", 50)) / 100.0)]
			if String(ab.get("target", "")) in ["area", "line", "chain"]:
				# What the power would cover and whom it would strike, for the highlight.
				var own: Array = tb.sides[u["side"]]
				var foes: Array = tb.sides[TacticalBattle.other(String(u["side"]))]
				var struck: Array = Powers.hits(_casting, u, own, foes, aim)
				_plan["hits"] = struck.map(func(c): return c["uid"])
				_plan["cells"] = Powers.area_cells(_casting, u, aim["cell"]) if String(ab["target"]) != "chain" else struck.map(func(c): return c["cell"])
				_plan["text"] = _area_words(u, ab, struck)
		elif String(ab.get("target", "enemy")) == "ally":
			_plan = {"kind": "", "why": "Pick one of your own units the power can help."}
		elif _casting == TacticalBattle.WARP_BLAST and not target.is_empty() and target["side"] != u["side"] and not tb.sees(u["cell"], target["cell"]):
			_plan = _hidden_plan(u["cell"], target)
		else:
			_plan = {"kind": "", "why": "Pick an enemy the power can harm."}
		return
	if target.is_empty():
		if _reach.has(_hover):
			_plan = {"kind": "move", "path": tb.path_to(u, _hover, _reach)}
			if tb.hazard_at(u, _hover) > 0:
				# What a power left on the ground would do to them there (decision 0082).
				_plan["head"] = _hazard_head(u, _hover)
				_plan["text"] = _hazard_words(u, _hover)
			if _objectives.has(_hover) and _objectives[_hover] != String(u["side"]) and not tb.can_take(u, _hover):
				# Defenders of the Faith (decision 0080): the enemy's Battle Sisters stand beside it.
				var guards: Array = tb.defenders_at(_hover, String(_objectives[_hover]))
				_plan["head"] = String(TacticalBattle.trait_info("defenders_of_the_faith").get("name", "Defended"))
				_plan["text"] = "The %s stand beside this ground:\nit stays theirs while they do" % (guards[0]["name"] if not guards.is_empty() else "enemy")
				if guards.is_empty() and tb.takes_later(u, _hover):
					# For the Dark Gods (decision 0081): sworn ground falls a round late.
					_plan["head"] = String(TacticalBattle.trait_info("for_the_dark_gods").get("name", "Sworn ground"))
					_plan["text"] = "This ground is sworn to the Dark Gods:\nit is yours when a round begins with them on it"
			elif _objectives.has(_hover) and _objectives[_hover] != String(u["side"]):
				_plan["head"] = "Ground worth holding"
				_plan["text"] = "Take it: your side strikes %d%% harder\nfrom the next round, while it holds it" % tb.ground_worth(u)
				if tb.ground_worth(u) > int(tb.rule("hold_pct", 0)):
					_plan["text"] += "\nGet Da Good Bitz: %d%% for anyone else" % int(tb.rule("hold_pct", 0))
			elif _objectives.has(_hover) and tb.ground_worth(u) > int(tb.ground_pct.get(_hover, 0)):
				# Ground its side holds already, worth more in the Boyz' hands (decision 0077).
				_plan["head"] = "Get Da Good Bitz"
				_plan["text"] = "Your side holds this ground for %d%%.\nWith the Boyz on it: %d%% from the next round" % [int(tb.ground_pct.get(_hover, 0)), tb.ground_worth(u)]
		elif _tele.has(_hover):
			# Teleport strike (decision 0067): a free hex beyond its walk, far enough from the enemy.
			_plan = {"kind": "teleport", "head": "Teleport strike", "text": "They vanish and appear here\nOnce a battle; it takes their turn"}
			if _objectives.has(_hover) and tb.can_take(u, _hover):
				_plan["text"] = String(_plan["text"]) + "\nAnd they take this ground"
		elif _obstacles.has(_hover):
			var tall: bool = TacticalBattle.cfg().get("tall", []).has(String(_obstacles[_hover]))
			_plan = {"kind": "", "why": "%s blocks the way%s." % [_obstacle_name(String(_obstacles[_hover])), " and the view: no shot flies past it" if tall else ""]}
		else:
			_plan = {"kind": "", "why": "It cannot get there this turn."}
		return
	if target["side"] == u["side"]:
		# A hero who tends the wounded tends the stack under the mouse (decision 0065).
		if int(u.get("tend", 0)) > 0 and not target["is_hero"]:
			_plan = _tend_plan(u, target)
		return
	# The Chosen walk out of a fight and fire (decision 0068), unless [F] says to strike.
	var breaks: bool = not tb.can_shoot(u) and not _strike_instead and not tb.fire_cells(u, target, _reach).is_empty()
	if tb.can_shoot(u) or breaks:
		var stand: Vector2i = u["cell"]
		if breaks or tb.range_mult(u, stand, target) < 1.0:
			# Troops that fire on the move walk into their weapon's reach first (decision
			# 0060): as few steps as it takes, and of those the hex nearest the mouse.
			var least := INF
			for c in tb.fire_cells(u, target, _reach):
				var d := float(Hex.distance(u["cell"], c)) * 1000.0 + _mouse.distance_to(_cell_pos(c)) / maxf(1.0, _hex)
				if d < least:
					least = d
					stand = c
		if not tb.aims(u, stand, target["cell"]):
			_plan = _hidden_plan(stand, target)
			return
		var fc := tb.forecast(u, target, true, stand, _pact_on(u), _miracle_on(u))
		_plan = {"kind": "shoot", "target": target["uid"], "text": _forecast_words(fc, target, true, tb.range_of(u)) + _pact_offer(u) + _miracle_offer(u), "pact": _pact_on(u), "miracle": _miracle_on(u)}
		if stand != u["cell"]:
			_plan["from"] = stand
			_plan["path"] = tb.path_to(u, stand, _reach)
			_plan["text"] = ("Walks out of the fight, then fires\n[F] to strike hand to hand instead\n" if breaks else "Walks into reach, then fires\n") + String(_plan["text"])
		return
	var cells := tb.melee_cells(u, target, _reach)
	var blast := _free_blast(u)
	if cells.is_empty():
		if blast != "" and not tb.power_targets(u, blast).has(target):
			_plan = _hidden_plan(u["cell"], target)
			return
		if blast != "":
			# A psyker out of sword's reach strikes with the mind.
			_plan = {"kind": "cast", "power": blast, "target": target["uid"], "head": "Warp blast", "text": _power_words(u, tb._ability(u, blast), target)}
			return
		_plan = {"kind": "", "why": "Out of reach this turn." if not u["ranged"] else "The enemy is too close to shoot, and that one is out of reach."}
		return
	# Charge from the reachable neighbour of the target nearest to the mouse.
	var from: Vector2i = cells[0]
	var best := INF
	for c in cells:
		var d := _mouse.distance_squared_to(_cell_pos(c))
		if c == u["cell"]:
			d -= _hex * _hex * 0.6  # staying put is the easy default
		if d < best:
			best = d
			from = c
	var fc2 := tb.forecast(u, target, false, from, _pact_on(u), _miracle_on(u))
	var path: Array = tb.path_to(u, from, _reach) if from != u["cell"] else []
	var words := _forecast_words(fc2, target, false) + _glory_offer(u) + _pact_offer(u) + _miracle_offer(u)
	if blast != "":
		words += "\n[C] to use the power instead"
	_plan = {"kind": "attack", "target": target["uid"], "from": from, "path": path, "text": words, "pact": _pact_on(u), "miracle": _miracle_on(u)}


## The plate's last line for troops that could make a dark pact and have not been told to.
func _pact_offer(u: Dictionary) -> String:
	if tb.pact_pct(u) <= 0 or _pact_on(u):
		return ""
	return "\n[P] to make a dark pact: +%d%%" % tb.pact_pct(u)


## The plate's last line for troops whose side holds a Miracle die they have not been
## told to spend (decision 0072).
## The plate's offer of the Chaos Lord's Chance for Glory (decision 0073), while he may take it.
func _glory_offer(u: Dictionary) -> String:
	if tb.glory_problem(u) != "":
		return ""
	return "\n[G] to take the Chance for Glory: +%d%% until the round ends" % int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))


func _miracle_offer(u: Dictionary) -> String:
	if _miracle_on(u) or tb.miracle_problem(u) != "":
		return ""
	return "\n[E] to spend a Miracle die: no roll, the most it can deal"


## The plan for an enemy something tall hides from `from`: no order, the reason, and the
## hex in the way for the picture.
func _hidden_plan(from: Vector2i, target: Dictionary) -> Dictionary:
	var at := tb.blocker(from, target["cell"])
	if not tb.smoke_at(at) and at == target["cell"] and tb.dark_at(at) > 0:
		# A power's darkness (decision 0084): seen only from near.
		var near := tb.dark_at(at)
		return {"kind": "", "why": "Darkness hides that enemy: it is shot at only from %d hexes or nearer." % near,
			"head": "Out of sight", "text": "Darkness hides it from here\nOnly from %d hexes or nearer" % near,
			"blocker": at, "sight_from": from, "sight_to": target["cell"]}
	var what := "Smoke" if tb.smoke_at(at) else _obstacle_name(String(_obstacles.get(at, "")))
	return {"kind": "", "why": "%s hides that enemy: no shot or warp blast flies past it." % what,
		"head": "Out of sight", "text": "%s hides it from here\nNo shot or warp blast flies past" % what,
		"blocker": at, "sight_from": from, "sight_to": target["cell"]}


## True while the hero whose turn it is may tend a wounded stack from where it stands
## (decision 0065: free once a round, within tend_reach hexes).
func _may_tend(u: Dictionary) -> bool:
	var ab := tb._ability(u, TacticalBattle.TEND)
	return not ab.is_empty() and String(ab["why"]) == ""


## The plan for one of the hero's own stacks under the mouse: tend it, or why not ({} for
## a stack with no wounds).
func _tend_plan(u: Dictionary, target: Dictionary) -> Dictionary:
	var ab := tb._ability(u, TacticalBattle.TEND)
	if ab.is_empty() or target["total_hp"] >= target["start_hp"]:
		return {}
	if bool(u.get("tended", false)):
		return {"kind": "", "why": "The hero has tended the wounded this round."}
	if not tb.tend_targets(u, u["cell"]).has(target):
		var hexes := int(tb.rule("tend_reach", 0))
		var far := Hex.distance(u["cell"], target["cell"]) > hexes
		return {"kind": "", "why": ("Too far to tend: the hero tends troops within %d hexes." % hexes) if far else "Nothing can heal it now."}
	return {"kind": "cast", "power": TacticalBattle.TEND, "target": target["uid"], "head": "Tend the wounded", "text": _power_words(u, ab, target)}


## The power a hero falls back on when a click on an enemy cannot be a shot or a charge:
## one that costs nothing and strikes a single enemy ("" if it has none).
func _free_blast(u: Dictionary) -> String:
	for ab in tb.abilities(u):
		if String(ab["target"]) == "enemy" and int(ab.get("cost", 0)) == 0 and String(ab.get("why", "")) == "":
			return String(ab["id"])
	return ""


## What the forecast plate says about a power aimed at `aim`.
func _power_words(u: Dictionary, ab: Dictionary, aim: Dictionary) -> String:
	var id := String(ab.get("id", ""))
	var ground := TacticalBattle.ground_of(id)
	if String(ground.get("kind", "")) == "smoke":
		return "Smoke over these hexes for %d rounds\nNobody in it shoots or is shot at\nNo shot or warp blast flies through it" % int(ground.get("rounds", 2))
	if String(ground.get("kind", "")) == "dark":
		return "Darkness over these hexes for %d rounds\nTroops in it are shot at only from\n%d hexes or nearer, and fire out as ever" % [int(ground.get("rounds", 2)), int(ground.get("within", 2))]
	match String(ab.get("kind", "blast")):
		"blast":
			var dmg := tb.power_damage(u, id, aim)
			var cover := ""
			if id == TacticalBattle.WARP_BLAST and tb.blast_cover(u, aim) < 1.0:
				cover = "\n%d%%: the target is in cover" % int(round(tb.blast_cover(u, aim) * 100.0))
			if _ward_name(aim) != "":
				# Its hero's presence wards it (decision 0071).
				cover += "\n%s: it takes %d%% less" % [_ward_name(aim), int(aim["aura_ward_pct"])]
			if int(aim.get("lead_ward_pct", 0)) > 0:
				# Da Boss' Ladz (decision 0077): the Nobz while their Warboss lives.
				cover += "\n%s: it takes %d%% less" % [_lead_name(aim), int(aim["lead_ward_pct"])]
			if _null_name(aim) != "":
				# Its hero's presence turns the warp aside (decision 0074).
				cover += "\n%s: powers take %d%% less from it" % [_null_name(aim), int(aim["aura_null_pct"])]
			return "%d damage, %s%s\nNo blow in return" % [dmg, _slain_words(aim, dmg, dmg), cover]
		"heal":
			if id == TacticalBattle.TEND:
				var back := tb.tend_amount(u, aim)
				var up := int(ceil(float(int(aim["total_hp"]) + back) / float(aim["hp_each"]))) - int(aim["count"])
				return "Restores %d health%s\nFree: the hero keeps its turn" % [back, ("\n%d of the fallen stand up again" % up) if up > 0 else ""]
			return "Restores up to %d health" % tb.power_healing(u, id)
	var words := _effect_words(id)
	if words != "":
		return words
	return "Cursed for the rest of the battle" if String(ab.get("kind", "")) == "curse" else "Blessed for the rest of the battle"


## What an area, line or chain power would do to everyone it reaches.
func _area_words(u: Dictionary, ab: Dictionary, struck: Array) -> String:
	var id := String(ab.get("id", ""))
	var foes := 0
	var friends := 0
	var dmg := 0
	for c in struck:
		if c["side"] == u["side"]:
			friends += 1
		else:
			foes += 1
		dmg += tb.power_damage(u, id, c)
	var s := "Strikes %d %s" % [foes, "enemy" if foes == 1 else "enemies"]
	if friends > 0:
		s += " [color=#cf4f40]and %d of your own[/color]" % friends
	if String(ab.get("kind", "")) == "blast":
		s += "\n%d damage in all" % dmg
	var more := _effect_words(id)
	if more != "":
		s += "\n" + more.split("\n")[0]
	var ground := TacticalBattle.ground_of(id)
	match String(ground.get("kind", "")):
		"vortex":
			s += "\nThe vortex stays %d rounds: it strikes all\nbeside it as each ends, then drifts" % int(ground.get("rounds", 2))
		"cursed":
			s += "\nThe ground stays cursed for %d rounds" % int(ground.get("rounds", 3))
		"fire":
			s += "\nThe ground burns on for %d rounds:\nan enemy that ends its move there burns" % int(ground.get("rounds", 2))
	return s


## What a blessing or curse changes, in a few short lines, from its numbers in
## data/powers.json. It lasts until the battle ends.
func _effect_words(power_id: String) -> String:
	var fx: Dictionary = GameData.powers.get(power_id, {}).get("effect", {})
	var parts: Array = []
	var dealt := int(fx.get("damage_pct", 0))
	if dealt != 0:
		parts.append("Deals %d%% %s damage" % [absi(dealt), "more" if dealt > 0 else "less"])
	if int(fx.get("ward_pct", 0)) > 0:
		parts.append("Takes %d%% less damage" % int(fx["ward_pct"]))
	if int(fx.get("vulnerable_pct", 0)) > 0:
		parts.append("Takes %d%% more damage" % int(fx["vulnerable_pct"]))
	var plain: Array = []
	for key in ["attack", "defense", "speed"]:
		var n := int(fx.get(key, 0))
		if n != 0:
			plain.append("%s%d %s" % ["+" if n > 0 else "", n, "defence" if key == "defense" else key])
	if not plain.is_empty():
		parts.append(", ".join(plain))
	var resist := int(fx.get("resist_pct", 0))
	if resist > 0:
		parts.append("%d%% less harm from powers" % resist)
	elif resist < 0:
		parts.append("Loses %d points of protection against powers" % -resist)
	parts.append_array(_more_effect_words(fx))
	if fx.has("rounds"):
		parts.append("For %d round%s" % [int(fx["rounds"]), "" if int(fx["rounds"]) == 1 else "s"])
	if parts.size() > 4:
		parts.resize(4)
	return "\n".join(parts)


## The lasting keys the plain numbers above do not cover (decision 0046).
func _more_effect_words(fx: Dictionary) -> Array:
	var out: Array = []
	if fx.has("burn"):
		out.append("Burns for %d more rounds" % int(fx.get("burn_rounds", Powers.BURN_ROUNDS)))
	if fx.has("stun_pct"):
		out.append("Stuns" if int(fx["stun_pct"]) >= 100 else "%d%% chance to stun" % int(fx["stun_pct"]))
	if fx.has("shield_pct"):
		out.append("Shield of %d%% of its health" % int(fx["shield_pct"]))
	if fx.has("again"):
		out.append("Acts once more")
	if fx.has("counters"):
		out.append("Strikes back at %s" % ("every attacker" if int(fx["counters"]) >= 3 else "%d attackers a round" % (int(fx["counters"]) + 1)))
	if fx.get("first_strike", false):
		out.append("Strikes back first")
	if fx.has("regen_pct"):
		out.append("Regains %d%% health a round" % int(fx["regen_pct"]))
	if fx.has("shot_ward_pct"):
		out.append("Takes %d%% less from shots" % int(fx["shot_ward_pct"]))
	if fx.has("melee_ward_pct"):
		out.append("Takes %d%% less in close combat" % int(fx["melee_ward_pct"]))
	if fx.has("deny_pct"):
		out.append("%d%% chance to turn enemy powers aside" % int(fx["deny_pct"]))
	if fx.get("immune_stun", false):
		out.append("Cannot be stunned")
	if fx.get("cleanse", false):
		out.append("Lifts curses, burns and stuns")
	if fx.get("strip", false):
		out.append("Strips every blessing")
	if fx.has("armour_pierce"):
		out.append("Ignores %d%% of defence" % int(fx["armour_pierce"]))
	if fx.has("charge_pct"):
		out.append("%d%% more on the charge" % int(fx["charge_pct"]))
	if fx.get("long_range", false):
		out.append("No long-range penalty")
	if fx.has("burn_shots"):
		out.append("Its shots set targets burning")
	if fx.get("guard", false):
		out.append("The hero takes its blows")
	if fx.has("reprieve"):
		out.append("Survives a killing blow once")
	if fx.has("power_vuln_pct"):
		out.append("Takes %d%% more from powers" % int(fx["power_vuln_pct"]))
	if fx.has("bleed_pct"):
		out.append("Loses %d%% health a round" % int(fx["bleed_pct"]))
	if fx.get("no_heal", false):
		out.append("Cannot be healed")
	if fx.has("doctrine_pct"):
		out.append("Combat doctrines: +%d%% by the round" % int(fx["doctrine_pct"]))
	if fx.has("mob_pct"):
		out.append("Up to %d%% more by mob size" % int(fx["mob_pct"]))
	if fx.has("hero_bane_pct"):
		out.append("%d%% more against heroes" % int(fx["hero_bane_pct"]))
	if fx.get("silenced", false):
		out.append("No more powers this battle")
	return out


## The round label's tooltip says what each side's held ground gives it this round
## (from the battle's "hold" events, so a replay shows it too).
func _held_words(e: Dictionary) -> void:
	_held[String(e["side"])] = [int(e["held"]), int(e["pct"])]
	var parts: Array = []
	for side in ["attacker", "defender"]:
		var h: Array = _held.get(side, [0, 0])
		if int(h[0]) > 0:
			parts.append("%s holds %d: +%d%% damage" % [_side_name(side), h[0], h[1]])
	_round_label.tooltip_text = "Ground worth holding. %s" % (", ".join(parts) if not parts.is_empty() else "Nobody holds any.")


func _forecast_words(fc: Dictionary, target: Dictionary, ranged: bool, reach := 0) -> String:
	var s := "%s damage, %s" % [_range_words(int(fc["min"]), int(fc["max"])), _slain_words(target, int(fc["min"]), int(fc["max"]))]
	# The Waaagh! is named on its own line: what is left is the charge, or a weak blow.
	var surge := int(fc.get("waaagh", 0))
	# Rapid fire (decision 0078) too: it is the boltgun's own, not a charge.
	var rapid := int(fc.get("rapid", 0))
	var mult: float = float(fc["mult"]) / (1.0 + surge / 100.0) / (1.0 + int(fc.get("glory", 0)) / 100.0) / (1.0 + rapid / 100.0)
	if mult < 0.999:
		var why := "shooters fight poorly up close"
		if ranged:
			var far := "beyond its weapon's reach of %d hexes" % reach if reach > 0 else "long range"
			var cover: bool = fc.get("cover", false)
			# Cover alone takes exactly its share; anything less than that is distance too.
			var both := cover and mult < 1.0 - float(TacticalBattle.cfg().get("rules", {}).get("cover_pct", 0)) / 100.0 - 0.001
			why = ("the target is in cover and %s" % far) if both else ("the target is in cover" if cover else far)
			if fc.get("indirect", false):
				# Indirect fire (decision 0067): the shot falls on troops the gun cannot see.
				var blind := float(TacticalBattle.trait_info("indirect").get("pct", 50)) / 100.0
				why = "indirect fire at troops it cannot see" + (", %s" % far if mult < blind - 0.001 else "")
		s += "\n%d%%: %s" % [int(round(mult * 100.0)), why]
	elif mult > 1.001:
		# Full Throttle (decision 0079): the Stormboyz' charge after any leap.
		s += "\n%s: +%d%%" % ["Full Throttle: a charge after any leap" if fc.get("throttle", false) else "Charge", int(round((mult - 1.0) * 100.0))]
	var ram: Array = fc.get("pistons", [0, 0])
	if int(ram[1]) > 0:
		# Piston-driven Brutality (decision 0079): the Deff Dread's klaws on a charge.
		s += "\nPiston-driven Brutality: %s of it no armour turns" % _range_words(int(ram[0]), int(ram[1]))
	if int(fc.get("trip_more", 0)) > 0 or int(fc.get("trip", 0)) > 0:
		# Shooty Power Trip (decision 0079): the Killa Kans' die.
		s += "\nShooty Power Trip: a die adds %d%% or %d%%" % [int(fc.get("trip", 0)), int(fc.get("trip_more", 0))]
		if int(fc.get("trip_toll", 0)) > 0:
			s += ", or their guns kick back (%d)" % int(fc["trip_toll"])
	if surge > 0:
		s += "\nWaaagh!: +%d%% hand to hand" % surge
	if rapid > 0:
		s += "\nRapid fire: +%d%% within %d hexes" % [rapid, int(TacticalBattle.trait_info("rapid_fire").get("within", 0))]
	if int(fc.get("focus", 0)) > 0:
		s += "\nTarget Elimination: +%d%% at the enemy they fired at last" % int(fc["focus"])
	if int(fc.get("fervour", 0)) > 0:
		# Impetuous Fervour (decision 0080): the Novitiates' every attack.
		s += "\nImpetuous Fervour: +%d%%%s" % [int(fc["fervour"]), " at the objective" if fc.get("fervour_near", false) else ""]
	if int(fc.get("storm", 0)) > 0:
		# Storm of Retribution (decision 0080): at an enemy that destroyed Sisters.
		s += "\nStorm of Retribution: +%d%% at those who destroyed Sisters" % int(fc["storm"])
	if int(fc.get("wisdom", 0)) > 0:
		# Wisdom of the Ancients (decision 0081): within reach of a Dreadnought.
		s += "\nWisdom of the Ancients: +%d%% beside the Dreadnought" % int(fc["wisdom"])
	elif fc.get("wisdom_lost", false):
		s += "\nBeyond the Dreadnought's reach: no Wisdom of the Ancients"
	if int(fc.get("big_game", 0)) > 0:
		s += "\nRighteous Paragons: +%d%% against vehicles and monsters" % int(fc["big_game"])
	if int(fc.get("oath", 0)) > 0:
		s += "\nOath of Moment: +%d%% against the sworn enemy" % int(fc["oath"])
	if target.has("waaagh") and int(target["waaagh"]["ward"]) > 0:
		s += "\nThe Waaagh! is on it: it takes %d%% less" % int(target["waaagh"]["ward"])
	if int(target.get("aura_ward_pct", 0)) > 0:
		s += "\n%s: it takes %d%% less" % [_ward_name(target), int(target["aura_ward_pct"])]
	if int(target.get("lead_ward_pct", 0)) > 0:
		s += "\n%s: it takes %d%% less" % [_lead_name(target), int(target["lead_ward_pct"])]
	if int(fc.get("shock", 0)) > 0:
		s += "\nShock Assault: +%d%% at the objective" % int(fc["shock"])
	if int(fc.get("glory", 0)) > 0:
		s += "\nChance for Glory: +%d%% hand to hand until the round ends" % int(fc["glory"])
	if int(fc.get("pact", 0)) > 0:
		# A dark pact (decision 0069): what it adds, and what the warp may take first.
		var due := ("takes %d of them first" % int(fc["pact_slain"])) if int(fc.get("pact_slain", 0)) > 0 else "wounds them first (%d)" % int(fc.get("pact_toll", 0))
		s += "\nDark Pact: +%d%%; %d in 100 the warp %s" % [int(fc["pact"]), int(fc.get("pact_fail", 0)), due]
		if int(fc.get("ascension", 0)) > 0:
			# Dark Ascension (decision 0081): made within reach of a Helbrute.
			s += "\nDark Ascension: %d%% of that beside the Helbrute" % int(fc["ascension"])
		s += "\n[P] to strike without it"
	if fc.get("miracle", false):
		# A Miracle die (decision 0072): the blow is not rolled.
		s += "\nMiracle die: no roll, every one deals its most"
		s += "\n[E] to keep the die"
	if int(fc.get("aura", 0)) > 0:
		s += "\n%s: +%d%%" % [fc["aura_name"], int(fc["aura"])]
	elif fc.get("aura_lost", false) or fc.get("ward_lost", false):
		s += "\nBeyond its hero's reach: no %s" % fc["aura_name"]
	if fc.get("overwatch", false):
		s += "\nOverwatch: it fires first as they come in, %s" % _range_words(int(fc["ow_min"]), int(fc["ow_max"]))
	if fc["back"]:
		s += "\n%s: %s" % ["Fires back" if ranged else "Strikes back", _range_words(int(fc["back_min"]), int(fc["back_max"]))]
		if int(fc.get("terror", 0)) > 0:
			# Terrifying Assault (decision 0081): the Raptors' enemy answers weaker.
			s += "\nTerrifying Assault: its blow back is %d%% weaker" % int(fc["terror"])
	elif fc.get("indirect", false):
		s += "\nNo fire in return: it does not see them"
	elif not fc.get("fallen", false):
		s += "\nNo blow in return"
	if fc.get("fallen", false):
		s += "\nFor the Chapter!: its fallen fire as they drop, %s" % _range_words(int(fc["fallen_min"]), int(fc["fallen_max"]))
	return s


## The living enemy a stack with Target Elimination fired at with its last shot
## (decision 0078), or {}.
func _marked_by(u: Dictionary) -> Dictionary:
	if not tb.has_trait(u, "target_elimination") or int(u.get("focus", -1)) < 0:
		return {}
	for c in tb.sides[TacticalBattle.other(String(u["side"]))]:
		if int(c["uid"]) == int(u["focus"]) and int(c["total_hp"]) > 0:
			return c
	return {}


func _range_words(lo: int, hi: int) -> String:
	return str(lo) if lo == hi else "%d-%d" % [lo, hi]


func _slain_words(target: Dictionary, lo: int, hi: int) -> String:
	if target["is_hero"]:
		return "would fell the hero" if lo >= int(target["total_hp"]) else ("may fell the hero" if hi >= int(target["total_hp"]) else "hero stands")
	var a := tb._slain_by(target, lo)
	var b := tb._slain_by(target, hi)
	return "%s slain" % _range_words(a, b)


func _obstacle_name(kind: String) -> String:
	return {"rubble": "Rubble", "crater": "A crater", "wreck": "A wreck", "ruin": "A ruin", "bones": "A heap of bones", "wall": "The wall"}.get(kind, "Something")


# --- Side panels -------------------------------------------------------------------

func _refresh_order() -> void:
	if _order_box == null or tb == null:
		return
	UIKit.clear(_order_box)
	var room := int((_order_box.size.y if _order_box.size.y > 10.0 else _view.y - HEADER_H - BOTTOM_H - 70.0) / 62.0)
	var order := tb.turn_order(maxi(4, room))
	var first := true
	for id in order:
		if int(id) < 0:
			_order_box.add_child(_round_divider(tb.round_no + 1))
			continue
		var u := tb.unit(int(id))
		var t := _tok_of(u)
		if t == null:
			continue
		# Who acts now sits in a gilt card; the rest are a line each with their side's mark.
		# Each shows its portrait with its number, and how much of it still stands.
		var row := PanelContainer.new()
		if first:
			row.add_theme_stylebox_override("panel", UIKit.piece("frame_card", Color.WHITE, [8, 4, 6, 4]))
		else:
			var sb := StyleBoxEmpty.new()
			sb.content_margin_left = 9
			sb.content_margin_right = 6
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			row.add_theme_stylebox_override("panel", sb)
		var h := UIKit.hbox(7)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var mark := ColorRect.new()
		mark.color = _side_color(t.side)
		mark.custom_minimum_size = Vector2(3, 40)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(mark)
		var pic := UIKit.portrait_card(t.tex, "" if t.is_hero else str(int(u["count"])), "", Vector2(42, 52), t.is_hero)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if t.side == "defender":
			for c in pic.get_children():
				if c is TextureRect:
					(c as TextureRect).flip_h = true
		h.add_child(pic)
		var txt := UIKit.vbox(2)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.alignment = BoxContainer.ALIGNMENT_CENTER
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# The name may take two lines (play-test F12: "Plague Zo..." was cut on one). The
		# number stands on the portrait, so no line repeats it under the bar.
		var nm := UIKit.label(t.name, _order_name_size(t.name), UIKit.GOLD if first else UIKit.PARCHMENT)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.max_lines_visible = 2   # no overrun setting: with one, the label may shrink to nothing
		nm.add_theme_constant_override("line_spacing", -3)
		txt.add_child(nm)
		var left := float(maxi(0, int(u["total_hp"]))) / maxf(1.0, float(u["start_hp"]))
		var hp := UIKit.mini_bar(left, UIKit.GOOD.lerp(UIKit.BAD, 1.0 - left), Vector2(0, 5))
		hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.add_child(hp)
		h.add_child(txt)
		# The mouse on a line shows that unit on the field, as the field's own hover does.
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.tooltip_text = "%s\n%d%% of its strength stands." % [t.name, roundi(left * 100.0)]
		var cell: Vector2i = u["cell"]
		UIKit.hover_glow(row)
		# Deferred: a line can lose the mouse while the order or the whole screen is being
		# taken down, and the hover must not change the screen then.
		row.mouse_entered.connect(func(): _hover_from_order.call_deferred(cell, true))
		row.mouse_exited.connect(func(): _hover_from_order.call_deferred(cell, false))
		_order_box.add_child(row)
		first = false


## The size of a name in the order: 15, or 13 when one of its words would not fit the line
## ("Plaguebearers", "Dreadnought"), so no word is broken in the middle.
func _order_name_size(name: String) -> int:
	var room := (_order_box.size.x if _order_box != null and _order_box.size.x > 10.0 else 152.0) - 74.0
	var font := UIKit.body_font()
	for w in name.split(" ", false):
		if font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > room:
			return 13
	return 15


## The mouse came onto (or left) the order's line for the unit on `cell`.
func _hover_from_order(cell: Vector2i, entered: bool) -> void:
	if _closed or not is_inside_tree() or is_queued_for_deletion():
		return
	if entered:
		_set_hover(cell)
	elif _hover == cell:
		_set_hover(Vector2i(-1, -1))


## "Round 2" between two thin lines, where the next round starts in the order.
func _round_divider(n: int) -> Control:
	var h := UIKit.hbox(8)
	for i in 3:
		if i == 1:
			h.add_child(UIKit.label("Round %d" % n, 14, UIKit.DIM))
			continue
		var line := ColorRect.new()
		line.color = UIKit.PANEL_EDGE
		line.custom_minimum_size = Vector2(0, 1)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(line)
	return h


## A card's notes laid in rows of about NOTE_ROW letters, two rows at most (the rest runs
## off the second row and is read in the tooltip).
const NOTE_ROW := 50

func _note_rows(notes: Array) -> Array:
	var rows: Array = [""]
	for n in notes:
		var last := String(rows[rows.size() - 1])
		if last == "":
			rows[rows.size() - 1] = String(n)
		elif rows.size() < 2 and last.length() + 3 + String(n).length() > NOTE_ROW:
			rows.append(String(n))
		else:
			rows[rows.size() - 1] = last + " · " + String(n)
	return rows


func _refresh_cards() -> void:
	if _active_card == null:
		return
	UIKit.clear(_active_card)
	if tb != null and not tb.active().is_empty():
		_fill_card(_active_card, tb.active(), true)
	_refresh_hover_card()


func _refresh_hover_card() -> void:
	if _hover_card == null:
		return
	UIKit.clear(_hover_card)
	if tb == null or not _in_field(_hover):
		return
	var u := tb.unit_at(_hover)
	if not u.is_empty() and (tb.active().is_empty() or u["uid"] != tb.active()["uid"]):
		_fill_card(_hover_card, u, false)


## Portrait, name and numbers of one unit, for the bottom bar.
func _fill_card(box: HBoxContainer, u: Dictionary, acting: bool) -> void:
	var t := _tok_of(u)
	var pic := UIKit.portrait_card(t.tex if t != null else null, "", String(u["name"]), Vector2(76, 95), bool(u["is_hero"]))
	var v := UIKit.vbox(2)
	var head := UIKit.hbox(8)
	var nm := UIKit.label(String(u["name"]) if u["is_hero"] else "%d %s" % [int(u["count"]), u["name"]], 19, _side_color(String(u["side"])).lightened(0.4))
	# A hero's name in the display face; a stack's count and name in the caps face, since
	# numbers never go in the display face (its 1 reads as I).
	nm.add_theme_font_override("font", UIKit.display_spaced(1) if u["is_hero"] else UIKit.caps_font(1))
	head.add_child(nm)
	if acting:
		head.add_child(UIKit.label("acts now", 15, UIKit.GOLD))
	v.add_child(head)
	var stats := UIKit.hbox(12)
	stats.add_child(UIKit.icon_label("attack", str(int(u["attack"])), 17, UIKit.PARCHMENT, "Attack"))
	stats.add_child(UIKit.icon_label("defense", str(tb._defense_of(u)), 17, UIKit.GOOD if u["defending"] else UIKit.PARCHMENT, "Defence"))
	stats.add_child(UIKit.icon_label("damage", "%d-%d" % [int(u["damage"][0]), int(u["damage"][1])], 17, UIKit.PARCHMENT, "Damage of each one"))
	var hp_text := "%d / %d" % [int(u["total_hp"]), int(u["start_hp"])] if u["is_hero"] else "%d each" % int(u["hp_each"])
	stats.add_child(UIKit.icon_label("health", hp_text, 17, UIKit.PARCHMENT, "Health"))
	var surge: int = int((u.get("waaagh", {}) as Dictionary).get("move", 0))   # the Waaagh!'s longer walk (decision 0070)
	var ramp := tb.ramp_move(u)   # the Land Raider's Assault Ramp (decision 0078)
	if surge > 0:
		stats.add_child(UIKit.icon_label("speed", "%d+%d" % [int(u["speed"]), surge], 17, WAAAGH_COLOR, "Speed: acts earlier, moves this many hexes; the Waaagh! adds %d until the round ends" % surge))
	elif ramp > 0:
		stats.add_child(UIKit.icon_label("speed", "%d+%d" % [int(u["speed"]), ramp], 17, UIKit.GOLD, "Speed: acts earlier, moves this many hexes; the Assault Ramp adds %d in a turn it begins next to the Land Raider" % ramp))
	else:
		stats.add_child(UIKit.icon_label("speed", str(int(u["speed"])), 17, UIKit.PARCHMENT, "Speed: acts earlier, moves this many hexes"))
	v.add_child(stats)
	var notes: Array = []
	var note_tips: Array = []
	if u["ranged"]:
		if tb.has_trait(u, "long_range"):
			notes.append("Reach: the whole field")
			note_tips.append("Reach: its shots deal full damage at any distance.")
		else:
			notes.append("Reach %d" % tb.range_of(u))
			note_tips.append("Reach %d: its shots deal full damage within %d hexes and %d%% beyond." % [tb.range_of(u), tb.range_of(u), int(tb.rule("long_range_pct", 40))])
	for tr in u.get("traits", []):
		var info := TacticalBattle.trait_info(String(tr))
		notes.append(String(info["name"]))
		if String(info.get("text", "")) != "":
			note_tips.append("%s: %s" % [info["name"], info["text"]])
	if int(u.get("psy", 0)) > 0:
		notes.append("Warp blast %d" % int(u["psy"]))
	if int(u.get("tend", 0)) > 0:
		notes.append("Tends %d" % int(u["tend"]))
		note_tips.append("Tends %d: once a round, free, the hero gives one wounded stack of its troops within %d hexes up to %d health back, and its fallen stand up again as far as that reaches." % [int(u["tend"]), int(tb.rule("tend_reach", 0)), int(u["tend"])])
	var aura: Dictionary = u.get("aura", {})
	if int(aura.get("pct", 0)) > 0:
		# A hero whose presence is an aura (decision 0066).
		notes.append("%s +%d%%" % [aura["name"], int(aura["pct"])])
		note_tips.append("%s: its troops within %d hexes of it deal %d%% more damage." % [aura["name"], int(aura["reach"]), int(aura["pct"])])
	elif _aura_ward_words(aura) != "":
		# A hero whose presence wards its troops (decision 0071).
		notes.append("%s %d%%" % [aura["name"], int(aura["ward"])])
		note_tips.append("%s: its troops within %d hexes of it %s%s." % [aura["name"], int(aura["reach"]), _aura_ward_words(aura), "; so does it while one of them stands that near" if bool(aura.get("self", false)) else ""])
	elif int(u.get("aura_pct", 0)) > 0:
		var lord: Dictionary = tb.aura_hero(String(u["side"])).get("aura", {})
		notes.append("%s +%d%%" % [lord.get("name", "Aura"), int(u["aura_pct"])])
		note_tips.append("%s: its hero stands within %d hexes of it, so it deals %d%% more damage." % [lord.get("name", "Aura"), int(lord.get("reach", 0)), int(u["aura_pct"])])
	if int(aura.get("null", 0)) > 0:
		# A hero whose presence turns the warp aside (decision 0074).
		notes.append("%s %d%%" % [aura["null_name"], int(aura["null"])])
		note_tips.append("%s: its troops within %d hexes of it %s%s." % [aura["null_name"], int(aura["reach"]), _aura_null_words(aura), "; so does it while one of them stands that near" if bool(aura.get("self", false)) else ""])
	elif _null_name(u) != "":
		notes.append("%s %d%%" % [_null_name(u), int(u["aura_null_pct"])])
		note_tips.append("%s: its hero stands near it, so powers and warp blasts take %d%% less from it." % [_null_name(u), int(u["aura_null_pct"])])
	if _ward_name(u) != "" and int(aura.get("ward", 0)) <= 0:
		# What its hero's presence wards off it here (decision 0071).
		notes.append("Warded %d%%" % int(u["aura_ward_pct"]))
		note_tips.append("%s: %s, so it takes %d%% less damage." % [_ward_name(u), "one of its stacks stands near it" if u["is_hero"] else "its hero stands near it", int(u["aura_ward_pct"])])
	if int(u.get("lead_ward_pct", 0)) > 0:
		# Da Boss' Ladz (decision 0077) and Sworn Protectors (decision 0080), while their leader lives.
		notes.append("Warded %d%%" % int(u["lead_ward_pct"]))
		note_tips.append("%s: %s lives, so they take %d%% less damage." % [_lead_name(u), _leader_name(u), int(u["lead_ward_pct"])])
	if u.has("waaagh"):
		# The Waaagh! (decision 0070), while it is on.
		notes.append("The Waaagh! is on")
		note_tips.append("The Waaagh! is on until the round ends: %s." % _waaagh_gift_words(u["waaagh"]))
	if u.get("sworn", false):
		# The Oath of Moment (decision 0071) is sworn against it.
		notes.append("Sworn enemy")
		note_tips.append("Sworn enemy: an Oath of Moment is sworn against it. Until the round ends the Space Marines deal %d%% more damage to it with shots and blows." % int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0)))
	var pool := _points_text(u)
	if pool != "":
		notes.append(pool)
	if u["defending"]:
		notes.append("Defending")
	if not u["is_hero"] and tb.has_trait(u, "thievin_scavengers") and tb.scavenging(u):
		# Thievin' Scavengers (decision 0079): by ground their side holds.
		var loot := TacticalBattle.trait_info("thievin_scavengers")
		notes.append("Scavenging")
		note_tips.append("Scavenging: they stand on or next to ground their side holds. When the next round begins, %d times in 100 their hero gets %d points for its powers back." % [int(loot.get("chance", 0)), int(loot.get("points", 0))])
	if not u["is_hero"] and tb.has_trait(u, "defenders_of_the_faith") and tb.defending_ground(u):
		# Defenders of the Faith (decision 0080): beside ground their side holds.
		notes.append("Defends the ground")
		note_tips.append("Defends the ground: they stand next to ground their side holds. While they do, an enemy that steps onto it does not take it.")
	if tb.smoke_at(u["cell"]):
		# Smoke on its hex (decision 0082).
		notes.append("In smoke")
		note_tips.append("In smoke: nobody on a hex under smoke shoots or is shot at, and no shot or warp blast flies through it. An enemy next to it still sees it, and blows are struck as ever.")
	if tb.dark_at(u["cell"]) > 0:
		# A power's darkness on its hex (decision 0084).
		notes.append("In darkness")
		note_tips.append("In darkness: it is shot at only from %d hexes or nearer, and fires out as ever. Blows are struck as ever." % tb.dark_at(u["cell"]))
	if not tb.hallowed_for(u, u["cell"]).is_empty():
		# Hallowed ground of its own side under it (decision 0084).
		var hz := tb.hallowed_for(u, u["cell"])
		notes.append("Hallowed ground")
		note_tips.append("On hallowed ground: when the round ends it is cleansed and gets back up to %d health." % int(Powers.strength(String(hz["power"]), tb.units[int(hz["caster"])]) * float(TacticalBattle.ground_of(String(hz["power"])).get("pct", 50)) / 100.0))
	if int(u.get("wisdom_pct", 0)) > 0:
		# Wisdom of the Ancients (decision 0081): within reach of a Dreadnought.
		var wis := TacticalBattle.trait_info("wisdom_of_the_ancients")
		notes.append("Wisdom +%d%%" % int(u["wisdom_pct"]))
		note_tips.append("%s: a Dreadnought stands within %d hexes of it, so it deals %d%% more damage." % [String(wis.get("name", "Wisdom")), int(wis.get("reach", 0)), int(u["wisdom_pct"])])
	if tb.pact_pct(u) > 0 and tb.ascension_pct(u) > 0:
		# Dark Ascension (decision 0081): within reach of a Helbrute.
		var asc := TacticalBattle.trait_info("dark_ascension")
		notes.append("Ascension +%d%%" % tb.ascension_pct(u))
		note_tips.append("%s: %s, so a dark pact it makes adds %d%% more damage on top." % [String(asc.get("name", "Dark Ascension")), "its own pacts carry it" if tb.has_trait(u, "dark_ascension") else "a Helbrute stands within %d hexes of it" % int(asc.get("reach", 0)), tb.ascension_pct(u)])
	if not u["is_hero"] and tb.has_trait(u, "for_the_dark_gods") and _swears_ground(u):
		# For the Dark Gods (decision 0081): on or next to ground their side holds.
		notes.append("For the Dark Gods")
		note_tips.append("For the Dark Gods: they stand on or next to ground their side holds. When a round begins with them there the ground is sworn: an enemy that steps onto it takes it only when a round begins with it still standing there.")
	if tb.marked_for_retribution(u):
		# Storm of Retribution (decision 0080): it destroyed a stack of Sisters.
		notes.append("Marked for retribution")
		note_tips.append("Marked for retribution: it destroyed Sisters in this battle, so the %s deal %d%% more damage to it." % [_and_units("storm_of_retribution", TacticalBattle.other(String(u["side"]))), int(TacticalBattle.trait_info("storm_of_retribution").get("pct", 0))])
	var marked := _marked_by(u)
	if not marked.is_empty():
		# Target Elimination (decision 0078): the enemy its last shot was fired at.
		notes.append("Marked: %s" % marked["name"])
		note_tips.append("Marked: its last shot was fired at the %s, so its next shot at them deals %d%% more." % [marked["name"], int(TacticalBattle.trait_info("target_elimination").get("pct", 0))])
	if u["retaliated"]:
		notes.append("Struck back")
	elif int(u.get("back_used", 0)) > 0:
		notes.append("Struck back once")
	if not notes.is_empty():
		if u["retaliated"]:
			note_tips.append("Struck back: it has answered a blow this round and will not answer another.")
		elif int(u.get("back_used", 0)) > 0:
			note_tips.append("Struck back once: it has answered a blow this round and will answer another.")
		# Many rules now speak on a card (decision 0074): the notes that do not fit one row
		# go on a second, and what a second cannot hold is in the tooltip.
		for row in _note_rows(notes):
			var nl := UIKit.label(row, 15, UIKit.DIM)
			nl.clip_text = true
			nl.custom_minimum_size.x = 370
			nl.tooltip_text = "\n".join(note_tips)
			nl.mouse_filter = Control.MOUSE_FILTER_STOP if not note_tips.is_empty() else Control.MOUSE_FILTER_IGNORE
			v.add_child(nl)
	# Blessings and curses on it, which last until the battle ends.
	var effects: Array = u.get("effects", [])
	if not effects.is_empty():
		var names: Array = []
		var tips: Array = []
		for id in effects:
			var pw: Dictionary = GameData.powers.get(id, {})
			names.append(String(pw.get("name", id)))
			tips.append("%s: %s" % [pw.get("name", id), pw.get("text", "")])
		var el := UIKit.label(" · ".join(names), 15, BattleScene.BUFF_COLOR.darkened(0.1))
		el.clip_text = true
		el.custom_minimum_size.x = 370
		el.tooltip_text = "\n".join(tips)
		el.mouse_filter = Control.MOUSE_FILTER_STOP
		v.add_child(el)
	if box == _hover_card:
		box.add_child(v)
		box.add_child(pic)
	else:
		box.add_child(pic)
		box.add_child(v)


# --- Playback ----------------------------------------------------------------------

func _tw() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	if _tweens.size() > 64:
		_tweens = _tweens.filter(func(t): return t != null and t.is_valid())
	return tw


func _kill_tweens() -> void:
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()
	if _stage != null:
		_stage.position = Vector2.ZERO
		_tint.color.a = 0.0
		_big_title.modulate.a = 0.0
		_backdrop.modulate.a = 1.0
		_grid.modulate.a = 1.0
	if _vfx != null:
		_vfx.clear()
	if _ground_fx != null:
		_ground_fx.clear()
	if _nums != null:
		_nums.clear()
	if _cam != null:
		_cam.reset()
	if _pieces != null:
		_pieces.reset()
	if _intro != null:
		_intro.queue_free()
		_intro = null
	for k in _toks:
		var t: Tok = _toks[k]
		t.offset = Vector2.ZERO
		t.lift = 0.0
		t.lean = 0.0
		t.flash = 0.0
		t.pos = _cell_pos(t.cell)
		if not t.alive:
			t.alpha = 0.0


func _dt(sec: float) -> float:
	return sec / (_speed * time_scale)


func _wait(sec: float) -> void:
	if _fast or _aborted or sec <= 0.0:
		return
	await get_tree().create_timer(_dt(sec)).timeout


## Loads the effect sheets this battle's units and heroes will use, while the armies face off,
## so the first blow does not wait on the disk.
func _preload_fx() -> void:
	var names := {}
	for k in _toks:
		var t: Tok = _toks[k]
		names[FxRecipes.melee(t.sfx)] = true
		var shot := FxRecipes.shot(t.sfx)
		for part in ["muzzle", "fly", "hit", "flame"]:
			if shot.has(part):
				names[shot[part]] = true
		if t.is_hero:
			var h: Variant = battle[t.side].get("hero")
			if h is Dictionary:
				for ab in (h as Dictionary).get("powers", []):
					if not GameData.powers.has(String(ab)):
						continue
					var look := FxRecipes.power(String(ab), String(GameData.powers[String(ab)]["effect"].get("type", "buff")))
					for part in ["cast", "fly", "hit", "then", "raise"]:
						if String(look[part]) != "":
							names[look[part]] = true
					for m in look["marks"]:
						if FxRecipes.MARK_SHEETS.has(m):
							names[FxRecipes.MARK_SHEETS[m]] = true
					if FxRecipes.REACH_SHEET.has(look["reach"]):
						names[FxRecipes.REACH_SHEET[look["reach"]]] = true
					names[FxRecipes.KIND_FX["deny"]["sheet"]] = true   # a foe that turns the power aside
	for n in ["hit_spark", "hit_blood", "hit_crit", "blast_small", FxRecipes.MACHINE_DEATH, FxRecipes.HERO_DEATH]:
		names[n] = true
	for n in names:
		FxSheet.tex(String(n))
		FxSheet.tex(String(n), true)


func _face_off() -> void:
	_pieces.begin_battle()   # the muster (decision 0036)
	Audio.sfx("battle_horn")
	Audio.sfx("battle_start", -4.0)
	_round_label.text = "Battle is joined"
	var left := SplitArt.side_art(battle, "attacker", _faction_of("attacker"))
	var right := SplitArt.side_art(battle, "defender", _faction_of("defender"))
	if not _fast and (left != null or right != null):
		await _play_intro(left, right)
		return
	var tw := _tw()
	tw.tween_property(_backdrop, "modulate:a", 1.0, _dt(0.5))
	tw.parallel().tween_property(_grid, "modulate:a", 1.0, _dt(0.7))
	var tt := _tw()
	tt.tween_property(_big_title, "modulate:a", 1.0, _dt(0.3))
	tt.tween_interval(_dt(0.5))
	tt.tween_property(_big_title, "modulate:a", 0.0, _dt(0.3))
	await _wait(0.25)


## Before battle is joined each army's painting sweeps in from its own side; they meet
## on a burning seam under the battle's name, then part to show the field.
func _play_intro(left: Texture2D, right: Texture2D) -> void:
	_intro = SplitArt.new()
	_intro.left_tex = left
	_intro.right_tex = right
	_intro.k = 0.0
	_intro.names = [[_side_name("attacker"), _hero_line("attacker"), _side_color("attacker")],
		[_side_name("defender"), _hero_line("defender"), _side_color("defender")]]
	add_child(_intro)
	move_child(_intro, _big_title.get_index())
	var zoom := _tw()
	zoom.tween_property(_intro, "zoom", 1.0, _dt(2.2))
	var tw := _tw()
	tw.tween_property(_intro, "k", 1.0, _dt(0.45)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _wait(0.45)
	if _intro == null:
		return
	Audio.sfx("stomp", -4.0)
	_screen_shake(SHAKE_MAX * 0.6)
	var seam := _tw()
	seam.tween_property(_intro, "seam", 1.0, _dt(0.08))
	seam.tween_property(_intro, "seam", 0.55, _dt(0.4))
	var tt := _tw()
	tt.tween_property(_big_title, "modulate:a", 1.0, _dt(0.25))
	# The field is made ready behind the paintings.
	_backdrop.modulate.a = 1.0
	_grid.modulate.a = 1.0
	await _wait(0.85)
	if _intro == null:
		return
	var out := _tw()
	out.tween_property(_intro, "k", 0.0, _dt(0.45)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	out.parallel().tween_property(_intro, "seam", 0.0, _dt(0.2))
	out.parallel().tween_property(_big_title, "modulate:a", 0.0, _dt(0.3))
	await _wait(0.45)
	if _intro != null:
		_intro.queue_free()
		_intro = null


## "Led by Captain Varn" under a side's name; nothing for guards.
func _hero_line(side: String) -> String:
	var b: Dictionary = battle[side]
	if b["hero"] != null:
		return "Led by %s" % Epithets.titled(b["hero"])
	return ""


## Animates a list of battle events, updating the tokens as it goes.
func _show(evs: Array) -> void:
	if _nums != null and not evs.is_empty():
		_nums.unmark()
	for e in evs:
		if _aborted:
			return
		match String(e["t"]):
			"deploy":
				_make_tokens(e)
				if not _fast:
					_preload_fx()
				var lords := _pieces.hold_lords()   # a monster lord makes its own entrance (decision 0036)
				await _march_in()
				await _pieces.lords_enter(lords)
			"round":
				_round_n = int(e["n"])
				_waaagh_keys.clear()   # the Waaagh! ends with its round
				_glory_keys.clear()    # and the Chaos Lord's chance
				_oath_keys.clear()     # and so does an oath
				if _round_n > 1:
					_marks.round_passed()
				_round_label.text = "Round %d" % _round_n
				if _round_n > 1:
					if not _fast:
						# A new round opens with its banner over the field.
						var f := _field_rect()
						_nums.banner(f.get_center() + Vector2(0, -f.size.y * 0.08), "Round %d" % _round_n, UIKit.GOLD, minf(f.size.x * 0.6, 640.0))
						Audio.sfx("stomp", -14.0)
					await _wait(0.45)
			"move":
				await _anim_move(e)
			"hit", "back", "psy":
				await _anim_blow(e)
			"heal":
				await _anim_heal(e)
			"power":
				await _anim_power(e)
			"tick":
				await _anim_tick(e)
			"stunned":
				await _anim_note(e, "Stunned", BattleScene.CURSE_COLOR.lightened(0.3))
				_marks.stunned(String(e["side"]), int(e["slot"]))
			"controlled":
				# A stack turned by a power plays its turn against its own side (decision 0057).
				await _anim_note(e, "Dominated" if String(e.get("mode", "")) == "dominate" else "Bewildered", FxRecipes.FAMILY_COLOR["warp"])
				_marks.turned(String(e["side"]), int(e["slot"]))
			"objective":
				_objectives[e["cell"]] = String(e["side"])
				if not e.get("again", false):
					_sworn.erase(e["cell"])   # taken: whatever it was sworn to is over
				_grid.queue_redraw()
				if not _fast:
					_nums.stamp(_cell_pos(e["cell"]) + Vector2(0, -_hex * 0.9), "Da good bitz!" if e.get("bitz", false) else "Ground taken", _side_color(String(e["side"])), 24)
					Audio.sfx("stomp", -16.0)
					await _wait(0.3)
			"defended":
				await _anim_defended(e)
			"sworn":
				await _anim_sworn(e)
			"ground":
				await _anim_ground(e)
			"hold":
				_held_words(e)
			"scavenge":
				await _anim_scavenge(e)
			"waaagh":
				await _anim_waaagh(e)
			"glory":
				await _anim_glory(e)
			"oath":
				await _anim_oath(e)
			"miracle":
				await _anim_miracle(e)
			"rout":
				await _anim_rout(e)
			"retreat":
				await _anim_retreat(e)
			"wait":
				await _anim_note(e, "Waits", UIKit.PARCHMENT)
			"defend":
				var t := _tok(e["side"], e["slot"])
				if t != null:
					t.defending = true
					if not _fast:
						_vfx.aura(_chest(t), UIKit.GOOD, 0.8, _dt(0.55))
				await _anim_note(e, "Holds", UIKit.GOOD)
		_pieces.after_event(e)


func _march_in() -> void:
	if _fast:
		return
	var k := 0
	for key in _toks:
		var t: Tok = _toks[key]
		t.offset = Vector2(-_view.x * 0.3 if t.side == "attacker" else _view.x * 0.3, 0)
		t.alpha = 0.0
		var tw := _tw()
		tw.tween_interval(_dt(0.1 + 0.04 * (k % 7)))
		tw.tween_property(t, "offset", Vector2.ZERO, _dt(0.55)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(t, "alpha", 1.0, _dt(0.35))
		tw.tween_callback(func(): _vfx.dust(_foot(t), 1.3 if t.big else 0.9))
		k += 1
	await _wait(FACE_OFF)
	for key in _toks:
		var t: Tok = _toks[key]
		t.offset = Vector2.ZERO
		t.alpha = 1.0 if t.alive else 0.0
	await _muster()


## The muster shot (idea S1, decision 0035): before the first order the camera closes in and
## travels down the attacker's host, across the field and down the defender's, then draws back.
## It stops on each hero while a herald names it with its epithets. A click or a key cuts it short;
## "Short great scenes" plays it at twice the pace.
func _muster() -> void:
	if _fast or _aborted or _toks.is_empty() or _stage == null:
		return
	var f := _field_rect()
	var half := f.size * 0.5 / MUSTER_ZOOM
	# "Short great scenes" (decision 0036) makes it a quicker cut: the same path at twice the pace.
	var pace := 0.5 if Prefs.short_scenes() else 1.0
	_muster_pace = pace
	var legs: Array = []            # [top, bottom, hero Tok or null] per side
	for side in ["attacker", "defender"]:
		var lo := INF
		var hi := -INF
		var xs := 0.0
		var n := 0
		var hero: Tok = null
		for k in _toks:
			var t: Tok = _toks[k]
			if t.side != side or not t.alive:
				continue
			lo = minf(lo, t.pos.y)
			hi = maxf(hi, t.pos.y)
			xs += t.pos.x
			n += 1
			if t.is_hero:
				hero = t
		if n == 0:
			continue
		var x := xs / n + _hex * 0.5 * (1.0 if side == "attacker" else -1.0)
		var top := _muster_clamp(Vector2(x, lo - _hex * 0.8), f, half)
		var bottom := _muster_clamp(Vector2(x, hi - _hex * 0.4), f, half)
		legs.append([top, bottom, hero])
	if legs.is_empty():
		return
	var home := Vector3(f.get_center().x, f.get_center().y, 1.0)
	var catcher := Control.new()
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.focus_mode = Control.FOCUS_ALL
	var skip := [false]
	catcher.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed):
			skip[0] = true
			catcher.accept_event())   # the key that skips gives no order
	add_child(catcher)
	catcher.grab_focus()
	var mt := _tw()
	var at := home
	var first: Vector2 = legs[0][0]
	mt.tween_method(_muster_cam, at, Vector3(first.x, first.y, MUSTER_ZOOM), _dt(0.55 * pace)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	at = Vector3(first.x, first.y, MUSTER_ZOOM)
	var elapsed := 0.55 * pace
	var calls: Array[Tween] = []
	for i in legs.size():
		var leg: Array = legs[i]
		var top: Vector2 = leg[0]
		var bottom: Vector2 = leg[1]
		if i > 0:
			mt.tween_method(_muster_cam, at, Vector3(top.x, top.y, MUSTER_ZOOM), _dt(0.6 * pace)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			at = Vector3(top.x, top.y, MUSTER_ZOOM)
			elapsed += 0.6 * pace
		var span := maxf(1.0, bottom.y - top.y)
		var down := maxf(0.9, span / (_hex * 1.5) * 0.22) * pace
		var hero: Tok = leg[2]
		if hero != null:
			# The camera stops on the hero while the herald names it (play-test H1: passing
			# it, the name was called with the hero already under the top bar), then goes on.
			var stop := _muster_clamp(Vector2(top.x, hero.pos.y - _hex * 0.5), f, half)
			var k := clampf((stop.y - top.y) / span, 0.0, 1.0)
			var at_hero := Vector3(stop.x, stop.y, MUSTER_ZOOM)
			if k > 0.02:
				var d1 := maxf(0.4 * pace, down * k)
				mt.tween_method(_muster_cam, at, at_hero, _dt(d1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				elapsed += d1
			var call := _tw()
			call.tween_interval(_dt(elapsed))
			call.tween_callback(_herald.bind(hero))
			calls.append(call)
			mt.tween_interval(_dt(HERALD_HOLD * pace))
			elapsed += HERALD_HOLD * pace
			at = at_hero
			if k < 0.98:
				var d2 := maxf(0.4 * pace, down * (1.0 - k))
				mt.tween_method(_muster_cam, at, Vector3(bottom.x, bottom.y, MUSTER_ZOOM), _dt(d2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				elapsed += d2
		else:
			mt.tween_method(_muster_cam, at, Vector3(bottom.x, bottom.y, MUSTER_ZOOM), _dt(down)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			elapsed += down
		at = Vector3(bottom.x, bottom.y, MUSTER_ZOOM)
	mt.tween_method(_muster_cam, at, home, _dt(0.6 * pace)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	while mt.is_valid() and mt.is_running() and not skip[0] and not _aborted and not _fast:
		await get_tree().process_frame
	if mt.is_valid():
		mt.kill()
	# A skipped muster calls no more names: the herald's pending calls and its own fade go too.
	for call in calls:
		if call.is_valid():
			call.kill()
	if _herald_tw != null and _herald_tw.is_valid():
		_herald_tw.kill()
	_muster_cam(home)
	_stage.pivot_offset = Vector2.ZERO
	if _herald_box != null:
		var out := _tw()
		out.tween_property(_herald_box, "modulate:a", 0.0, _dt(0.25 if not skip[0] else 0.1))
	catcher.queue_free()


const MUSTER_ZOOM := 1.75
const HERALD_HOLD := 0.9          # the muster's camera holds on a hero while the herald names it


## Keeps the muster's focus where the zoomed view still shows field, not the dark beyond it.
func _muster_clamp(p: Vector2, f: Rect2, half: Vector2) -> Vector2:
	var g := f.grow_individual(_hex * 2.2, _hex * 1.1, _hex * 2.2, 0.0)
	return Vector2(clampf(p.x, g.position.x + half.x, maxf(g.position.x + half.x, g.end.x - half.x)),
		clampf(p.y, g.position.y + half.y, maxf(g.position.y + half.y, g.end.y - half.y)))


## The stage as the muster's camera sees it: v.x, v.y the point held at the field's centre, v.z
## the zoom.
func _muster_cam(v: Vector3) -> void:
	if _stage == null:
		return
	var c := _field_rect().get_center()
	var p := Vector2(v.x, v.y)
	_stage.pivot_offset = p
	_stage.scale = Vector2.ONE * v.z
	_stage.position = c - p


## The herald names a hero as the muster passes it: its name, and its epithets (decision 0035),
## or its level and title while it has none.
func _herald(t: Tok) -> void:
	var b: Dictionary = battle[t.side]
	if not (b.get("hero") is Dictionary):
		return
	var hero: Dictionary = b["hero"]
	if _herald_box == null:
		_herald_box = VBoxContainer.new()
		_herald_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_herald_box.alignment = BoxContainer.ALIGNMENT_CENTER
		_herald_box.add_theme_constant_override("separation", 0)
		_herald_box.add_child(_outlined_label("", 46, UIKit.PARCHMENT))
		_herald_box.add_child(_outlined_label("", 26, UIKit.GOLD))
		add_child(_herald_box)
	# In the bottom bar, empty while the battle opens, so the call covers no figure (play-test H1).
	_herald_box.position = Vector2(SIDE_W, _view.y - BOTTOM_H + 4.0)
	_herald_box.size = Vector2(_view.x - 2.0 * SIDE_W, BOTTOM_H - 8.0)
	var words := Epithets.herald(hero)
	if words == "":
		var title := String(HeroStats.title(hero).get("name", ""))
		words = "Level %d" % int(hero.get("level", 1)) + (", %s" % title if title != "" else "")
	(_herald_box.get_child(0) as Label).text = String(hero["name"])
	(_herald_box.get_child(1) as Label).text = words
	(_herald_box.get_child(0) as Label).add_theme_color_override("font_color", _side_color(t.side).lightened(0.35))
	_herald_box.modulate.a = 0.0
	if _herald_tw != null and _herald_tw.is_valid():
		_herald_tw.kill()
	var tw := _tw()
	_herald_tw = tw
	tw.tween_property(_herald_box, "modulate:a", 1.0, _dt(0.2))
	tw.tween_interval(_dt(1.0 * _muster_pace))
	tw.tween_property(_herald_box, "modulate:a", 0.0, _dt(0.35))
	Audio.sfx("battle_horn", -12.0)


func _anim_move(e: Dictionary) -> void:
	var t := _tok(e["side"], e["slot"])
	if t == null:
		return
	_active_key = t.key
	t.defending = false
	var path: Array = e["path"]
	if path.is_empty():
		return
	if e.get("teleport", false):
		var gate_id := String(e.get("gate", ""))
		await _anim_teleport(t, _cell_pos(path[-1]), String(GameData.powers[gate_id]["name"]) if GameData.powers.has(gate_id) else "Teleport strike")
		t.pos = _cell_pos(path[-1])
		t.cell = path[-1]
		t.lift = 0.0
		t.pose = "idle"
		return
	if not _fast:
		if e.get("jump", false):
			var to := _cell_pos(path[-1])
			var dur := clampf(t.pos.distance_to(to) / 900.0, 0.28, 0.6)
			var pushed: bool = e.get("pushed", false)
			var scuttle: bool = e.get("scuttle", false)   # a Scuttling Walker (decision 0081): on its own legs, no jets
			var borne: bool = e.get("flight", false) or scuttle
			Audio.sfx("hit_armour" if pushed else "march", -4.0, 0.2)
			_vfx.dust(_foot(t), 1.5)
			if not pushed and not borne:
				_vfx.embers(_foot(t), 6, 14.0, Color(1.0, 0.7, 0.35))
			if pushed:
				# Hurled back by Telekinesis (decision 0057): thrown, still facing its foe.
				t.pose = "hit"
			else:
				t.pose = "move"
				if absf(_cell_pos(path[-1]).x - t.pos.x) > 1.0:
					t.face = signf(_cell_pos(path[-1]).x - t.pos.x)
			if not pushed and not borne:
				# Jump packs fire under the squad and carry it over (pixelfx's jet, decision 0018).
				var cs := _card_size()
				var jet := func() -> Vector2: return t.pos + t.offset + Vector2(0, _hex * 0.56 - 6.0 - t.lift)
				for side in [-1.0, 1.0]:
					_vfx.sheet(FxRecipes.JET, jet.call(), {"follow": func() -> Vector2: return jet.call() + Vector2(side * cs.x * 0.22, -4.0),
						"hold": dur + 0.1, "fade": 0.15, "size": 0.8})
			var tw := _tw()
			tw.tween_property(t, "pos", to, _dt(dur)).set_trans(Tween.TRANS_QUAD if pushed else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if pushed else Tween.EASE_IN_OUT)
			var up := _tw()
			up.tween_property(t, "lift", _hex * (0.45 if pushed else (0.3 if scuttle else 1.3)), _dt(dur * 0.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			up.tween_property(t, "lift", 0.0, _dt(dur * 0.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await _wait(dur)
			if not _fast:
				Audio.sfx("stomp", -8.0)
				_vfx.dust(to + Vector2(0, _hex * 0.52), 1.7)
				_vfx.sheet(FxRecipes.LANDING, to + Vector2(0, _hex * 0.52), {"size": 0.9})
				var squash := _tw()
				squash.tween_property(t, "lift", -_hex * 0.05, _dt(0.05))
				squash.tween_property(t, "lift", 0.0, _dt(0.12)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			var heavy := t.unit_id in WALKERS
			var i := 0
			for c in path:
				if _fast:
					break
				if i % 2 == 0:
					Audio.sfx("stomp" if heavy else "march", -9.0 if heavy else -11.0)
				var tw := _tw()
				tw.tween_property(t, "pos", _cell_pos(c), _dt(STEP))
				var bob := _tw()
				bob.tween_property(t, "lift", _hex * (0.05 if heavy else 0.1), _dt(STEP * 0.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				bob.tween_property(t, "lift", 0.0, _dt(STEP * 0.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
				# A stride: the figure leans into its march and rocks from foot to foot.
				var going := signf(_cell_pos(c).x - t.pos.x)
				if going != 0.0:
					t.face = going
				t.pose = "move" if i % 2 == 0 else "idle"
				var rock := _tw()
				rock.tween_property(t, "lean", going * 0.07 + (0.05 if i % 2 == 0 else -0.05) * (0.5 if heavy else 1.0), _dt(STEP * 0.5))
				if heavy or i % 2 == 1:
					_vfx.dust(_foot(t), 1.1 if heavy else 0.6)
				if heavy:
					_vfx.sheet(FxRecipes.LANDING, _cell_pos(c) + Vector2(0, _hex * 0.52), {"size": 0.45, "delay": STEP * 0.5})
				await _wait(STEP)
				i += 1
	t.cell = path[-1]
	t.pos = _cell_pos(t.cell)
	t.lift = 0.0
	t.pose = "idle"
	if not _fast:
		var stand := _tw()
		stand.tween_property(t, "lean", 0.0, _dt(0.12))
	else:
		t.lean = 0.0


## Teleport strike (decision 0067): the stack is gone in a crack of cold light and stands
## on `to` as the light opens there.
func _anim_teleport(t: Tok, to: Vector2, words := "Teleport strike") -> void:
	if _fast:
		t.alpha = 1.0
		return
	var from := t.pos
	var foot := Vector2(0, _hex * 0.52)
	Audio.sfx("pw_map_teleport", -3.0)
	_float_text(from + Vector2(0, -_hex * 1.3), words, TELE_COLOR.lightened(0.3), maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	_ground_fx.rune_circle(from + foot, TELE_COLOR, _hex * 0.9, _dt(0.7))
	_vfx.gather(from, TELE_COLOR, 18, _hex * 1.2, _dt(0.3))
	t.flash_col = TELE_COLOR.lightened(0.5)
	var out := _tw()
	out.tween_property(t, "flash", 1.0, _dt(0.22))
	out.tween_property(t, "alpha", 0.0, _dt(0.12))
	await _wait(0.36)
	_vfx.lightning(from + Vector2(0, -_hex * 1.6), from + foot, TELE_COLOR.lightened(0.4), _dt(0.25), 3.0)
	_vfx.aura(from, TELE_COLOR, 1.1, _dt(0.4))
	# The far end: the light opens first, then they stand in it.
	_ground_fx.rune_circle(to + foot, TELE_COLOR, _hex * 0.9, _dt(0.8))
	_ground_fx.ground_ring(to + foot, TELE_COLOR, _hex * 1.3, _dt(0.45), 3.0)
	await _wait(0.22)
	t.pos = to
	_vfx.lightning(to + Vector2(0, -_hex * 1.6), to + foot, TELE_COLOR.lightened(0.4), _dt(0.25), 3.0)
	_vfx.aura(to, TELE_COLOR, 1.3, _dt(0.5))
	_vfx.dust(to + foot, 1.4)
	Audio.sfx("stomp", -7.0)
	if _cam != null:
		_cam.shake(4.0)
	var back := _tw()
	back.tween_property(t, "alpha", 1.0, _dt(0.1))
	back.tween_property(t, "flash", 0.0, _dt(0.3))
	await _wait(0.4)
	t.alpha = 1.0
	t.flash = 0.0


## The Waaagh! (decision 0070): the shout over the field, the ground shaking, and every
## stack it carries lit and ringed until the round ends.
func _anim_waaagh(e: Dictionary) -> void:
	var lit: Array = []
	for slot in e["slots"]:
		var t := _tok(e["side"], slot)
		if t != null and t.alive:
			_waaagh_keys[t.key] = true
			lit.append(t)
	if _fast:
		return
	var f := _field_rect()
	_nums.banner(f.get_center() + Vector2(0, -f.size.y * 0.08), "WAAAGH!", WAAAGH_COLOR, minf(f.size.x * 0.7, 720.0), 56)
	Audio.sfx("battle_start_orks", -2.0)
	Audio.sfx("stomp", -8.0)
	_cam.shake(0.9)
	for t in lit:
		_vfx.aura(_chest(t), WAAAGH_COLOR, 1.1, _dt(0.9))
		_ground_fx.ground_ring(_foot(t), WAAAGH_COLOR, _hex * 1.2, _dt(0.6), 3.0)
	await _wait(0.9)


## The Oath of Moment (decision 0071): the name is spoken, and the sworn enemy carries
## the oath's mark until the round ends.
func _anim_oath(e: Dictionary) -> void:
	var t := _tok(e["to_side"], e["to"])
	if t == null or not t.alive:
		return
	_oath_keys[t.key] = true
	if _fast:
		return
	var a := _tok(e["side"], e["from"])
	if a != null:
		_active_key = a.key
		_vfx.aura(_chest(a), OATH_COLOR, 0.8, _dt(0.5))
	Audio.sfx("pw_bless", -8.0)
	_ground_fx.ground_ring(_foot(t), OATH_COLOR, _hex * 1.3, _dt(0.6), 3.0)
	_float_text(t.pos + Vector2(0, -_hex * 1.15), "Oath of Moment!", OATH_COLOR, maxf(0.45, _dt(0.9)), 20, HORIZONTAL_ALIGNMENT_CENTER, 18.0)
	await _wait(NOTE_TIME)


## A side is granted Miracle dice (decision 0072): for a fallen stack the words rise
## where it fell.
func _anim_miracle(e: Dictionary) -> void:
	if _fast or not e.has("slot"):
		return
	var t := _tok(e["side"], e["slot"])
	if t == null:
		return
	var at := t.pos + Vector2(0, -_hex * 0.9)
	Audio.sfx("pw_bless", -12.0)
	_float_text(at, "A Miracle die" if int(e["got"]) == 1 else "%d Miracle dice" % int(e["got"]), MIRACLE_COLOR, maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	await _wait(NOTE_TIME * 0.6)


func _anim_note(e: Dictionary, text: String, col: Color) -> void:
	var t := _tok(e["side"], e["slot"])
	if t == null or _fast:
		return
	_active_key = t.key
	_float_text(t.pos + Vector2(0, -_hex * 1.15), text, col, maxf(0.45, _dt(0.8)), 18, HORIZONTAL_ALIGNMENT_CENTER, 18.0)
	await _wait(NOTE_TIME)


func _anim_blow(e: Dictionary) -> void:
	var a := _tok(e["side"], e["from"])
	var t := _tok(e["to_side"], e["to"])
	if a == null or t == null:
		return
	var kind := String(e["t"])
	var is_back := kind == "back"
	var hp_max := maxf(1.0, float(e.get("hp_max", 1)))
	var before := t.hp_frac
	var after := clampf(float(e.get("hp", 0)) / hp_max, 0.0, 1.0)
	if not is_back:
		_active_key = a.key
		a.defending = false
	var ranged: bool = e.get("ranged", false)
	var by := "psy" if kind == "psy" else (a.sfx if ranged else "")
	# A blow struck as the stack falls: a Sister's last blow (decision 0052), or a power's
	# "last_blow" (decision 0047). The stack stands for it, then falls.
	# Hellblasters a shot destroyed stand for their last shot the same way (decision 0068).
	var martyr := is_back and (bool(e.get("martyr", false)) or bool(e.get("last_blow", false)) or (bool(e.get("last_shot", false)) and bool(e.get("fell", false))))
	if _fast:
		_apply_blow(t, e, after, by)
		if martyr:
			await DeathThroes.martyr_falls(self, a)
		return
	if martyr:
		await DeathThroes.martyr_rises(self, a, "Martyr's Last Blow" if e.get("martyr", false) else ("For the Chapter!" if e.get("last_shot", false) else "Strikes as it falls"))
	var is_last: bool = e.get("last", false)
	var scale := (BACK_SCALE if is_back else 1.0) * (LAST_BLOW_SCALE if is_last else 1.0)
	var from_c := _chest(a)
	var to_c := _chest(t)
	var dir := (t.pos - a.pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT if a.side == "attacker" else Vector2.LEFT
	var away := dir.x < 0.0       # pixelfx effects face right: mirror those that go left
	var lean := 0.13 * signf(dir.x) if absf(dir.x) > 0.2 else 0.0
	# The free warp blast goes as its caster's family does (decision 0058): colour, way and sound.
	var psy_look := FxRecipes.warp_blast(_faction_of(a.side)) if kind == "psy" else {}
	var col: Color = psy_look["color"] if kind == "psy" else (BACK_COLOR if is_back else _tracer_color(a))
	var share := clampf(before - after, 0.0, 1.0)
	var dead := int(e["left"]) <= 0
	var big := share >= BIG_HIT or dead
	var steel := t.unit_id in MACHINES
	# What lands on the target, and pixelfx's freeze on contact (decision 0018).
	var hit_fx := ""
	var stop := HITSTOP if big else 0.0
	var push := 1.0

	# Wind-up: the striker rises and draws back; a psyker gathers the warp about them.
	a.face = -1.0 if away else 1.0
	a.pose = "attack"
	var wind := _tw()
	wind.tween_property(a, "lift", _hex * 0.14, _dt(WIND_UP * scale))
	wind.parallel().tween_property(a, "lean", -lean * 0.5, _dt(WIND_UP * scale))
	if kind == "psy":
		_vfx.aura(from_c, col, 0.6, _dt(0.5))
		_sheet(psy_look["cast"], a, {"size": 0.6})
	await _wait(WIND_UP * scale)

	# Delivery.
	if kind == "psy":
		var snd := String(psy_look["sfx"])
		Audio.sfx(snd if Audio.has_sfx(snd) else "warp_blast")
		var fly := _deliver(String(psy_look["way"]), a, t, col, String(psy_look["fly"]), 0.0, true)
		if fly <= 0.0:
			_fx.bolt(from_c, to_c, col, _dt(DELIVERY_PSY * scale * 1.2))
		var tint := _tw()
		_tint.color = Color(col, 0.0)
		tint.tween_property(_tint, "color:a", 0.16, _dt(DELIVERY_PSY * scale * 0.4))
		tint.tween_property(_tint, "color:a", 0.0, _dt(DELIVERY_PSY * scale))
		await _wait(maxf(DELIVERY_PSY * scale, fly))
		hit_fx = String(psy_look["hit"])
	elif ranged:
		Audio.sfx(a.sfx, -3.0 if is_back else 0.0)
		if a.rig != null:
			a.rig.fire(dir, col.lightened(0.2))   # every figure of the host fires (decision 0052)
		var muzzle := from_c + dir * _card_size().x * 0.55
		var shot := FxRecipes.shot(a.sfx)
		var travel := DELIVERY_RANGED * scale
		if shot.has("flame"):
			var reach := _flame(String(shot["flame"]), muzzle, to_c, DELIVERY_RANGED * scale * 2.6)
			if reach <= 0.0:
				_vfx.flame(muzzle, to_c, _dt(DELIVERY_RANGED * scale * 2.2))
		else:
			if not shot.has("muzzle") or _muzzle(String(shot["muzzle"]), muzzle, away, 1.2 if a.big else 1.0) <= 0.0:
				_vfx.muzzle(muzzle, dir, col.lightened(0.25), 1.3 if a.big else 1.0)
			if a.sfx in CASED:
				_vfx.casings(from_c - dir * _card_size().x * 0.1, dir, _foot(a).y, 2 + mini(3, a.count / 10))
			var trail := col
			var fly := _fly(String(shot.get("fly", "")), muzzle, to_c, float(shot.get("speed", 20.0)), 0.0, trail)
			if fly > 0.0:
				travel = maxf(travel, fly)
				for v in int(shot.get("volley", 1)) - 1:
					var off := Vector2(0, 7.0 * (v + 1))
					_fly(String(shot["fly"]), muzzle + off, to_c + off, float(shot.get("speed", 20.0)), 0.05 * (v + 1), trail)
				travel = maxf(travel, _volley(a, t, shot, dir, trail, is_back))
			else:
				_fx.tracer(muzzle, to_c, col, _dt(DELIVERY_RANGED * scale * 1.4), 2.0 if is_back else 3.5)
				if a.big and not is_back:
					_fx.tracer(muzzle + Vector2(0, 8), to_c + Vector2(0, 8), col, _dt(DELIVERY_RANGED * scale * 1.6), 2.5)
		hit_fx = String(shot.get("hit", ""))
		var kick := _tw()
		kick.tween_property(a, "offset", -dir * _hex * 0.08, _dt(0.04))
		kick.tween_property(a, "offset", Vector2.ZERO, _dt(0.16)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await _wait(travel)
	else:
		var lunge_t := DELIVERY_MELEE * scale
		var swing := FxRecipes.melee(a.sfx)
		var act := FxRecipes.act_hit(swing)
		var lunge := _tw()
		lunge.tween_property(a, "offset", dir * _hex * (0.45 if is_back else 0.7), _dt(lunge_t)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		lunge.parallel().tween_property(a, "lean", lean, _dt(lunge_t * 0.6))
		if a.unit_id in WALKERS:
			Audio.sfx("stomp", -2.0)
		Audio.sfx(a.sfx, -3.0 if is_back else 0.0)
		_vfx.dust(_foot(a), 0.8)
		# The swing is laid so that the blow pixelfx times lands on the target as the lunge ends.
		var hit_at: float = minf(float(act["t"]), 0.45)
		var dist := maxf(_hex, a.pos.distance_to(t.pos))
		var px := clampf(dist / float(act["target_x"]), 1.2, 3.2) * (1.15 if a.big or a.is_hero else 1.0)
		var at := _foot(t) - Vector2((-1.0 if away else 1.0) * float(act["target_x"]) * px, 0.0)
		var played := _vfx.sheet(swing, at, {"px": px, "flip": away, "delay": maxf(0.0, lunge_t - hit_at)})
		await _wait(maxf(lunge_t, hit_at))
		if played <= 0.0:
			_vfx.slash(to_c - dir * _hex * 0.25, dir, Color(1.0, 0.92, 0.75), 1.3 if a.big else 1.0)
		else:
			stop = clampf(float(act["freeze"]), 0.03, 0.14) * (1.0 if big else 0.5)
			push = clampf(float(act["push"]) / 2.0, 0.6, 1.8)
		hit_fx = "hit_crit" if big and not is_back else ("hit_spark" if steel or t.is_hero else "hit_blood")
		var back := _tw()
		back.tween_property(a, "offset", Vector2.ZERO, _dt(DELIVERY_MELEE * scale)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var settle := _tw()
	settle.tween_property(a, "lift", 0.0, _dt(0.15))
	settle.parallel().tween_property(a, "lean", 0.0, _dt(0.2))
	settle.tween_callback(_to_idle.bind(a, "attack"))

	# Impact: the effect bursts on the target, everything holds still for a heartbeat, then it reels.
	if t.alive:
		t.pose = "hit"
		t.face = 1.0 if away else -1.0
		var recover := _tw()
		recover.tween_interval(_dt(0.45))
		recover.tween_callback(_to_idle.bind(t, "hit"))
	var hit_at_p := to_c + Vector2(randf_range(-10, 10), randf_range(-14, 8))
	var drawn := 0.0
	if hit_fx != "":
		drawn = _sheet(hit_fx, t, {"flip": away, "size": 1.15 if big else 0.9})
	if drawn <= 0.0 or kind != "psy":
		_vfx.impact(hit_at_p, col, (0.8 + share * 0.8) * (0.6 if drawn > 0.0 else 1.0), not steel and kind != "psy")
	if kind == "psy" and drawn <= 0.0:
		_vfx.aura(to_c, col, 0.9, _dt(0.5))
	elif kind == "psy" and String(psy_look["way"]) in ["lob", "crawl"]:
		_ground_fx.decal(_foot(t), 0.9, "scorch")   # what came down or came up leaves its mark
	elif ranged and a.big and not is_back and not (a.sfx in ["flamer", "burna"]) and not hit_fx.begins_with("blast"):
		if _sheet("blast_small", t, {"size": 0.55 + share * 0.5}) <= 0.0:
			_vfx.blast(hit_at_p, 0.55 + share * 0.6)
	Audio.sfx("hit_armour" if (t.is_hero or t.big) and Audio.has_sfx("hit_armour") else "hit_flesh", -8.0 if is_back else -5.0)
	# A heavy blow flashes white-hot before it reddens.
	t.flash_col = col.lerp(Color.WHITE, 0.55) if big else col
	t.flash = 1.0 if big else 0.75
	var fl := _tw()
	fl.tween_property(t, "flash", 0.0, _dt(0.3 if big else 0.25))
	if big:
		_screen_shake(SHAKE_MAX * clampf(share * 2.0, 0.35, 1.0), dir)
		_cam.punch(to_c, 0.07 if is_last else 0.03 + 0.02 * share)
		_ground_fx.ground_ring(_foot(t), col.lightened(0.2), _hex * (1.3 if dead else 1.05), 0.45, 3.5)
	if hit_fx.begins_with("blast") or (kind == "psy" and big):
		_ground_fx.decal(_foot(t) + Vector2(randf_range(-0.3, 0.3) * _hex, randf_range(-0.05, 0.1) * _hex), 0.8 + share, "scorch")
	await _hit_stop(stop)
	_shake_tok(t, (3.0 + 6.0 * share) * push, dir)

	# Result: the number rises, the count ticks down, the bar drops.
	var slain := ("%d slain" % int(e["slain"])) if int(e["slain"]) > 0 and not t.is_hero else ""
	_pop_number(t, "-%d" % int(e["dmg"]), BACK_COLOR if is_back else HIT_COLOR, clampf(share * 2.2, 0.05, 1.0) * (0.6 if is_back else 1.0), dir, slain)
	if int(e.get("pistons", 0)) > 0:
		# Piston-driven Brutality (decision 0079): the charge that rams the klaws home.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Piston-driven Brutality!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	elif e.get("charge", false):
		# Full Throttle (decision 0079): a charge after a leap too short for anyone else.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Full Throttle!" if e.get("throttle", false) else "Charge!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if int(e.get("trip", 0)) > 0:
		# Shooty Power Trip (decision 0079): what the Killa Kans' die added.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Power trip: +%d%%" % int(e["trip"]), UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("indirect", false):
		# Indirect fire (decision 0067): the word rises over the gun that fired blind.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Indirect fire", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("overwatch", false):
		# Guns answer a charge (decision 0064): the word rises over the stack that fired.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Overwatch!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("rapid", false) and not is_back:
		# Rapid fire (decision 0078): boltguns at close range.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Rapid fire!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("focus", false):
		# Target Elimination (decision 0078): a shot at the enemy the stack fired at last.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Target Elimination!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("fervour", false) and not is_back:
		# Impetuous Fervour (decision 0080): the Novitiates' blow at whoever stands at an objective.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Impetuous Fervour!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("terror", false) and not is_back:
		# Terrifying Assault (decision 0081): the Raptors fall upon them, and the answer is weaker.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Terrifying Assault!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("ascension", false) and not is_back:
		# Dark Ascension (decision 0081): a pact made beside a Helbrute.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Dark Ascension!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("storm", false) and not is_back:
		# Storm of Retribution (decision 0080): fire at the enemy that destroyed Sisters.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Storm of Retribution!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("shock", false):
		# Shock Assault (decision 0068): a blow at whoever stands at an objective.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Shock Assault!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if e.get("miracle", false):
		# A Miracle die (decision 0072): the blow the Emperor guided.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Miracle!", MIRACLE_COLOR, maxf(0.45, _dt(0.8)), 18, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
		if not _fast:
			_vfx.aura(_chest(a), MIRACLE_COLOR, 0.8, _dt(0.5))
	if e.get("pact", false):
		# A dark pact (decision 0069): the blow the warp lent its strength to.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "Dark Pact!", PACT_COLOR, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if is_back and e.get("last_shot", false) and not e.get("fell", false):
		# For the Chapter! (decision 0068): the troops a shot felled fire as they drop.
		_float_text(a.pos + Vector2(0, -_hex * 1.3), "For the Chapter!", UIKit.GOLD, maxf(0.45, _dt(0.8)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	_apply_blow(t, e, after, by)
	await _wait(RESULT * scale)
	if martyr:
		await DeathThroes.martyr_falls(self, a)
	if dead and t.is_hero and not _fast:
		_round_label.text = "%s has fallen!" % t.name
		await _pieces.hero_fall(t)
		_round_label.text = "Round %d" % _round_n


## A living model still in `pose` stands easy again.
func _to_idle(t: Tok, pose: String) -> void:
	if t.alive and t.pose == pose:
		t.pose = "idle"


# --- pixelfx effects (decision 0018) -------------------------------------------------

## Plays a baked effect on a token: at its feet if the effect stands on the ground, else at its
## chest. Returns how long it plays, or 0 if there is no such sheet (callers then draw their own).
func _sheet(name: String, t: Tok, o := {}) -> float:
	if name == "" or _fast or t == null:
		return 0.0
	return _vfx.sheet(name, _foot(t) if FxRecipes.grounded(name) else _chest(t), o)


## Sends a projectile sheet (a bolt, a plasma ball, a rocket, a psychic orb) from `a` to `b` at
## `hexes_per_sec`. Returns its flight time, or 0 if there is no such sheet.
func _fly(name: String, a: Vector2, b: Vector2, hexes_per_sec: float, delay := 0.0, trail := Color(0, 0, 0, 0)) -> float:
	if name == "" or _fast or not FxSheet.has(name):
		return 0.0
	var dur := clampf(a.distance_to(b) / maxf(1.0, hexes_per_sec * _hex * Hex.SQRT3), 0.08, 0.7)
	var looped: bool = FxSheet.info(name).get("loop", false)
	var o := {"to": b, "hold": dur, "delay": delay, "trail": trail}
	if looped:
		o["angle"] = (b - a).angle()
	_vfx.sheet(name, a, o)
	return dur + delay


## Sends harm from `a` to one enemy `t` the way `way` says (FxRecipes.WAYS, decision 0058): the
## free warp blast of each family and every power aimed at one enemy has its own, so that they no
## longer all cross the field as a ball of light. `fly` is the ball of an orb or a lob; `pillar`
## draws the column of light of a blast from above (a power that falls has its own sheet for that).
## Returns when it lands, in seconds; 0 when there is nothing to show.
func _deliver(way: String, a: Tok, t: Tok, col: Color, fly := "", delay := 0.0, pillar := false) -> float:
	if _fast or a == null or t == null or a == t:
		return 0.0
	if way == "" or way == "orb":
		return _fly(fly, _chest(a), _chest(t), 9.0, delay, col)
	return _vfx.deliver(way, _chest(a), _chest(t), col, {"unit": _hex, "fly": fly, "delay": delay, "pillar": pillar,
		"top": _field_rect().position.y, "foot_from": _foot(a), "foot_to": _foot(t),
		"head": _head(a) + Vector2(0, _hex * 0.12), "ground": _ground_fx})


## A squad fires as a squad: besides the shot that lands, more rounds fly from across its ranks
## (more the bigger it is), some striking home and some kicking up the dirt about the target.
## Returns the longest flight.
func _volley(a: Tok, t: Tok, shot: Dictionary, dir: Vector2, trail: Color, is_back: bool) -> float:
	var name := String(shot.get("fly", ""))
	if a.is_hero or a.big or name == "" or _fast:
		return 0.0
	var extra := clampi(a.count / 6, 0, 2 if is_back else 4)
	var cs := _card_size()
	var longest := 0.0
	for i in extra:
		var from := _chest(a) + dir * cs.x * 0.45 + Vector2(randf_range(-0.2, 0.2) * cs.x, randf_range(-0.3, 0.3) * cs.y)
		var miss := randf() < 0.4
		var to := _chest(t) + Vector2(randf_range(-0.3, 0.3) * cs.x, randf_range(-0.3, 0.25) * cs.y)
		if miss:
			to = _foot(t) + Vector2(randf_range(-0.9, 0.9) * _hex, randf_range(-0.12, 0.2) * _hex)
		var delay := 0.04 + 0.05 * i + randf() * 0.03
		_vfx.muzzle(from, dir, trail.lightened(0.35), 0.6, delay)
		var f := _fly(name, from, to, float(shot.get("speed", 20.0)), delay, trail)
		if miss and f > 0.0:
			_vfx.dust(to, 0.32, Color(0.42, 0.36, 0.28), f)
		longest = maxf(longest, f)
	return longest


## A number that pops out over a token: damage, healing, a power's toll.
func _pop_number(t: Tok, text: String, col: Color, weight: float, dir := Vector2.ZERO, sub := "") -> void:
	if _nums == null or _fast:
		return
	var at := _head(t) + Vector2(0, -8.0)
	at.y = maxf(at.y, HEADER_H + 44.0)
	_nums.number(at, text, col, weight, dir, sub)


## A flamer's jet from the muzzle `a` that reaches `b`, held for `dur`. Returns `dur`, or 0.
func _flame(name: String, a: Vector2, b: Vector2, dur: float) -> float:
	var inf := FxSheet.info(name)
	if inf.is_empty() or _fast:
		return 0.0
	var px := float(inf.get("scale", 2.0)) * _vfx.sheet_scale
	var reach := 112.0 * px      # fire/flamethrower's own reach, in its pixels
	var away := b.x < a.x
	var d := b - a
	var ang := d.angle() if not away else (Vector2(-d.x, d.y)).angle() * -1.0
	_vfx.sheet(name, a, {"hold": dur, "fade": dur * 0.3, "flip": away, "angle": ang, "stretch": clampf(d.length() / reach, 0.5, 2.5)})
	return dur


## The flash at a muzzle at `at` (the sheet stands on the ground with its flash 26 of its pixels up).
func _muzzle(name: String, at: Vector2, away: bool, size: float) -> float:
	var inf := FxSheet.info(name)
	if inf.is_empty() or _fast:
		return 0.0
	var px := float(inf.get("scale", 2.0)) * _vfx.sheet_scale * size
	return _vfx.sheet(name, at + Vector2((4.0 if away else -4.0) * px, 26.0 * px), {"px": px, "flip": away})


## pixelfx's freeze on contact: every tween and effect holds still for `sec`, then goes on.
func _hit_stop(sec: float) -> void:
	if _fast or sec <= 0.0:
		return
	var held: Array = []
	for tw in _tweens:
		if tw != null and tw.is_valid() and tw.is_running():
			tw.pause()
			held.append(tw)
	_vfx.freeze(_dt(sec))
	await get_tree().create_timer(_dt(sec)).timeout
	for tw in held:
		if tw.is_valid():
			tw.play()


func _apply_blow(t: Tok, e: Dictionary, after: float, by := "") -> void:
	t.hp_frac = after
	t.hp_now = maxi(0, int(e.get("hp", 0)))
	# A stack destroyed by a blow it answers as it falls (a martyr's last blow, a power's
	# "last_blow") keeps its figures standing until it has struck: DeathThroes.martyr_falls
	# takes the count to nothing and lays them down.
	var holds := String(e["t"]) == "hit" and (bool(e.get("martyr", false)) or bool(e.get("last_blow", false)) or bool(e.get("last_shot", false)))
	if holds and int(e["left"]) <= 0:
		return
	t.count = int(e["left"])
	if t.count <= 0 and t.alive:
		_fall(t, _fast, by)


## A stack or hero dies: it tips over, greys out and leaves a mark on its hex. `by` is the
## weapon that killed it ("gauss" flays it apart in green light).
func _fall(t: Tok, at_once: bool, by := "") -> void:
	t.alive = false
	t.hp_frac = 0.0
	t.count = 0
	t.defending = false
	if _marks != null:
		_marks.forget(t.key)
	_stains.append(t.cell)
	if _grid != null:
		_grid.queue_redraw()
	if at_once:
		t.alpha = 0.0
		return
	Audio.sfx("death_hero" if t.is_hero else ("death_big" if t.big else "death"))
	# It chars from the foot up, sinks and tips, and is gone in smoke and embers.
	var c := _chest(t)
	_death_cue(t, c)
	if t.unit_id in MACHINES or t.big:
		if _sheet(FxRecipes.MACHINE_DEATH, t) <= 0.0:
			_vfx.blast(c, 1.1)
	elif t.is_hero:
		_sheet(FxRecipes.HERO_DEATH, t, {"size": 1.2})
	elif by == "gauss" and FxSheet.has(FxRecipes.GAUSS_DEATH):
		# The card itself comes apart: pixelfx's card is 30 of its pixels wide.
		var cs := _card_size()
		_vfx.sheet(FxRecipes.GAUSS_DEATH, t.pos + t.offset + Vector2(0, _hex * 0.56 - 6.0 - t.lift), {"px": cs.x / 30.0})
		var gone := _tw()
		gone.tween_property(t, "alpha", 0.0, _dt(0.12))
		return
	_vfx.smoke(_foot(t) - Vector2(0, _hex * 0.2), 1.3 if t.big else 1.0)
	_vfx.embers(c, 18, _card_size().x * 0.35)
	if not t.fig.is_empty():
		# A model falls in its own death pose, lies a moment, chars and fades.
		t.pose = "death"
		var fade := _tw()
		fade.tween_interval(_dt(0.7))
		fade.tween_property(t, "burn", 0.85, _dt(0.5))
		fade.tween_property(t, "alpha", 0.0, _dt(0.4))
		return
	var tw := _tw()
	tw.tween_property(t, "burn", 1.0, _dt(0.6)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(t, "tilt", deg_to_rad(-22.0 if t.side == "attacker" else 22.0), _dt(0.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(t, "lift", -_hex * 0.2, _dt(0.65)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(t, "alpha", 0.0, _dt(0.35))


## A stack or hero is gone: its fate is stamped over it and the field lurches toward it; a
## machine's wreck burns on and smokes, a scorch left under it.
func _death_cue(t: Tok, c: Vector2) -> void:
	if _nums == null:
		return
	if t.is_hero:
		_nums.stamp(c, "Fallen", UIKit.GOLD, 32)
	else:
		_nums.stamp(c + Vector2(0, _hex * 0.15), "Destroyed", Color(0.96, 0.4, 0.28), 26)
	_cam.punch(c, 0.05 if t.is_hero or t.big else 0.03, 0.5)
	if t.unit_id in MACHINES or t.big:
		_screen_shake(SHAKE_MAX * 0.75)
		_ground_fx.decal(_foot(t), 1.6, "scorch")
		_vfx.smolder(_foot(t) + Vector2(randf_range(-0.15, 0.15) * _hex, -_hex * 0.1), 1.25 if t.big else 1.0)


func _anim_heal(e: Dictionary) -> void:
	if e.get("tend", false) and not _fast:
		# A hero tends one stack (decision 0065): it turns to them and a thread of light runs over.
		var a := _tok(e["side"], e.get("from", -1))
		var to := _tok(e["side"], e.get("slot", -1))
		if a != null and a.alive and to != null:
			_active_key = a.key
			a.defending = false
			_float_text(a.pos + Vector2(0, -_hex * 1.35), "Tends the wounded", HEAL_COLOR.lightened(0.3), maxf(0.6, _dt(1.2)), 19, HORIZONTAL_ALIGNMENT_CENTER, 20.0)
			a.pose = "attack"
			_vfx.aura(_chest(a), HEAL_COLOR, 0.8, _dt(0.6))
			_vfx.beam(_chest(a), _chest(to), HEAL_COLOR.lightened(0.15), _hex * 0.09, 0.6)
			await _wait(0.3)
			a.pose = "idle"
	var hp: Dictionary = e.get("hp", {})
	var hp_max: Dictionary = e.get("hp_max", {})
	var any := false
	for slot in e["left"]:
		var t := _tok(e["side"], slot)
		if t == null or not t.alive:
			continue
		var n := int(e["left"][slot])
		var gained := n - t.count
		var frac := t.hp_frac
		if hp.has(slot):
			frac = clampf(float(hp[slot]) / maxf(1.0, float(hp_max.get(slot, 1))), 0.0, 1.0)
			t.hp_now = int(hp[slot])
		if gained == 0 and frac <= t.hp_frac + 0.001:
			continue
		any = true
		t.count = n
		t.hp_frac = frac
		if _fast:
			continue
		if gained > 0:
			_pop_number(t, "+%d" % gained, HEAL_COLOR, 0.35)
		_vfx.aura(_chest(t), HEAL_COLOR, 0.9, _dt(0.7))
		_ground_fx.ground_ring(_foot(t), HEAL_COLOR, _hex * 0.9, 0.6, 2.5)
		t.flash_col = HEAL_COLOR
		t.flash = 0.5
		var tw := _tw()
		tw.tween_property(t, "flash", 0.0, _dt(HEAL_TIME))
	if any and not _fast:
		Audio.sfx("heal")
		await _wait(HEAL_TIME)


## A hero's power from the spell rules (scripts/core/powers.gd). The hero rises and the power
## gathers about them in its discipline's colour (FxRecipes, decision 0018); it travels as its kind
## does (decision 0048: a bolt, a beam, a leaping chain, a sigil on the ground, a ring from the hero,
## a sweep over the ranks, a thread of light to a friend); what lands shows what it does; then each
## target's new numbers, and the marks it leaves on them (PowerMarks).
func _anim_power(e: Dictionary) -> void:
	var a := _tok(e["side"], e.get("from", -1))
	var kind := String(e.get("kind", "blast"))
	var look := FxRecipes.power(String(e.get("power", "")), kind)
	# Each discipline has its colour (holy gold, Librarius blue, the warp's violet, the Waaagh!'s green).
	var col: Color = look["color"]
	var disc: Dictionary = GameData.disciplines.get(String(GameData.powers.get(e.get("power", ""), {}).get("discipline", "")), {})
	var psychic: bool = disc.get("psychic", false)
	var hostile := kind in ["blast", "curse"]
	var targets: Array = e.get("targets", [])
	if a != null:
		_active_key = a.key
		a.defending = false
	# A level 4 power is a scene of its own (SetPieces, decision 0036); the numbers below follow it.
	var staged := _pieces.stages(e)
	if staged:
		await _pieces.power(e)
	if not _fast and not staged:
		if a != null:
			_float_text(a.pos + Vector2(0, -_hex * 1.35), String(e.get("name", "")), col.lightened(0.3), maxf(0.6, _dt(1.2)), 19, HORIZONTAL_ALIGNMENT_CENTER, 20.0)
			# Casting: the hero rises a little and the power gathers.
			a.pose = "attack"
			var up := _tw()
			up.tween_property(a, "lift", _hex * 0.16, _dt(0.2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			if _sheet(String(look["cast"]), a, {"size": 0.85}) > 0.0:
				_vfx.aura(_chest(a), col, 0.7, _dt(0.6))
			else:
				_vfx.aura(_chest(a), col, 1.2, _dt(0.8))
			_cast_cue(a, col, psychic, hostile)
		Audio.sfx(String(look["cast_sfx"]), -5.0)
		if psychic or kind == "blast":
			var tint := _tw()
			_tint.color = Color(col, 0.0)
			tint.tween_property(_tint, "color:a", 0.16 if look["reach"] == "storm" else 0.12, _dt(0.12))
			tint.tween_property(_tint, "color:a", 0.0, _dt(0.35))
		if e.has("cells"):
			# The ground the power covers flares in its colour.
			for c in e["cells"]:
				if _in_field(c):
					_ground_fx.ground_ring(_cell_pos(c) + Vector2(0, _hex * 0.25), col.lightened(0.1), _hex * 0.8, 0.5, 2.5)
		if a != null:
			await _wait(0.3)
			# Released: a ring of force runs out over the ground from the caster.
			if not _fast:
				_ground_fx.ground_ring(_foot(a), col.lightened(0.2), _hex * 1.7, 0.55, 3.5)
				_screen_shake(SHAKE_MAX * (0.3 if hostile else 0.12))
		# It travels as its kind does; each target's landing waits for it.
		var when := _power_travel(a, look, e, targets)
		# It lands: each target gets its effect, and the numbers come at the last effect's strike.
		var strike := 0.0
		var first := 99.0
		for tg in targets:
			var t := _tok(tg["side"], tg["slot"])
			if t == null:
				continue
			if tg.has("status") and (tg["status"] as Array).has("denied"):
				# Turned aside: the power breaks on a ring of runes.
				var dd := float(when.get(t.key, 0.0))
				_sheet(FxRecipes.KIND_FX["deny"]["sheet"], t, {"size": 0.7, "delay": dd, "tint": col.lightened(0.3)})
				first = minf(first, dd)
				continue
			var name := String(look["hit"])
			if int(tg.get("raised", 0)) > 0 and look["raise"] != "":
				name = String(look["raise"])
			var delay := float(when.get(t.key, 0.0))
			first = minf(first, delay)
			var played := _sheet(name, t, {"size": look["hit_size"], "delay": delay, "hold": look["hold"], "fade": 0.4, "tint": look["tint"]})
			if played > 0.0:
				strike = maxf(strike, delay + minf(float(FxSheet.info(name).get("peak", 0.2)), 0.8))
				if look["then"] != "":
					_sheet(String(look["then"]), t, {"size": 0.8, "delay": delay + 0.35, "tint": look["then_tint"]})
			else:
				strike = maxf(strike, delay + 0.2)
			if look["land"] == "drain" and int(tg.get("dmg", 0)) > 0 and a != null and t != a:
				# What it tore away flows back into the caster.
				var back := String(FxRecipes.FAMILY_FX[look["family"]].get("fly", "orb_warp"))
				var f2 := _fly(back, _chest(t), _chest(a), 6.0, delay + 0.25, col)
				strike = maxf(strike, f2)
		# Its sound at the first landing, the travel's own before it.
		var land_sfx := String(look["sfx"])
		if first >= 99.0:
			first = 0.0
		if first <= 0.02:
			Audio.sfx(land_sfx, -3.0)
		else:
			var snd := _tw()
			snd.tween_interval(_dt(first))
			snd.tween_callback(func(): Audio.sfx(land_sfx, -3.0))
		await _wait(strike)
		if a != null:
			var down := _tw()
			down.tween_property(a, "lift", 0.0, _dt(0.25))
			down.tween_callback(_to_idle.bind(a, "attack"))
	var struck := false
	for tg in targets:
		var t := _tok(tg["side"], tg["slot"])
		if t == null:
			continue
		if not _fast:
			if not FxSheet.has(String(look["hit"])):
				_vfx.aura(_chest(t), col, 0.9, _dt(0.6))
			t.flash_col = col
			t.flash = 0.6
			var tw := _tw()
			tw.tween_property(t, "flash", 0.0, _dt(0.35))
			var dmg := int(tg.get("dmg", 0))
			var healed := int(tg.get("healed", 0))
			if dmg > 0:
				var slain := ("%d slain" % int(tg["slain"])) if int(tg.get("slain", 0)) > 0 and not t.is_hero else ""
				var weight := clampf(float(dmg) / maxf(1.0, float(t.hp_now)) * 2.2, 0.15, 1.0)
				_pop_number(t, "-%d" % dmg, HIT_COLOR, weight, Vector2.ZERO, slain)
				_vfx.impact(_chest(t), col, 0.7, false)
				_shake_tok(t, 4.0)
				_ground_fx.ground_ring(_foot(t), col.lightened(0.2), _hex * 1.15, 0.45, 3.0)
				if kind == "blast":
					_ground_fx.decal(_foot(t), 1.0, "scorch")
				if not struck:
					struck = true
					_cam.punch(_chest(t), 0.035, 0.45)
					_screen_shake(SHAKE_MAX * 0.5)
			elif healed > 0:
				var raised := int(tg.get("raised", 0))
				_pop_number(t, "+%d" % raised if raised > 0 else "+%d health" % healed, HEAL_COLOR, 0.35)
			var words := _status_words(tg.get("status", []))
			if words != "":
				_float_text(t.pos + Vector2(0, -_hex * 1.55), words, col.lightened(0.35), maxf(0.6, _dt(1.3)), 15, HORIZONTAL_ALIGNMENT_CENTER, 18.0)
		if tg.has("left"):
			var left := int(tg["left"])
			if tg.has("hp"):
				t.hp_frac = clampf(float(tg["hp"]) / maxf(1.0, float(tg.get("hp_max", 1))), 0.0, 1.0)
				t.hp_now = maxi(0, int(tg["hp"]))
			if left > 0 and not t.alive:
				# Raised from the dead: it stands again where the rules found room.
				if tg.has("cell"):
					t.cell = tg["cell"]
					t.pos = _cell_pos(t.cell)
				t.alive = true
				t.alpha = 1.0
				t.tilt = 0.0
				t.burn = 0.0
				t.lift = 0.0
				t.pose = "idle"
			t.count = left
			if left <= 0 and t.alive:
				_fall(t, _fast, "psy")
	# What the power leaves on its targets while it lasts (decision 0048).
	_marks.power(e)
	if a != null and e.has("drained"):
		# The caster drank of what the power tore away.
		var top2 := float(e.get("caster_hp_max", float(a.hp_now) / maxf(a.hp_frac, 0.001)))
		a.hp_now = maxi(0, int(e.get("caster_hp", a.hp_now)))
		a.hp_frac = clampf(float(a.hp_now) / maxf(top2, 1.0), 0.0, 1.0)
		if not _fast:
			_pop_number(a, "+%d health" % int(e["drained"]), HEAL_COLOR, 0.35)
	if a != null and e.has("backfire"):
		# The power kicked back at its caster.
		var top := float(e.get("caster_hp_max", float(a.hp_now) / maxf(a.hp_frac, 0.001)))
		a.hp_now = maxi(0, int(e.get("caster_hp", a.hp_now)))
		a.hp_frac = clampf(float(a.hp_now) / maxf(top, 1.0), 0.0, 1.0)
		if not _fast:
			_fx.float_text(a.pos + Vector2(0, -_hex * 1.0), "-%d" % int(e["backfire"]), BACK_COLOR, maxf(0.5, _dt(1.0)), 19, HORIZONTAL_ALIGNMENT_CENTER, 22.0)
			_sheet("zap_waaagh", a, {"size": 0.8})
			_shake_tok(a, 5.0)
	await _wait(0.5)
	# A hero the power has killed falls in a scene of its own.
	for tg in targets:
		var t := _tok(tg["side"], tg["slot"])
		if t != null and t.is_hero and not t.alive and tg.has("left") and int(tg["left"]) <= 0 and not _fast:
			_round_label.text = "%s has fallen!" % t.name
			await _pieces.hero_fall(t)
			_round_label.text = "Round %d" % _round_n


## Defenders of the Faith (decision 0080): an enemy stepped onto ground the Battle
## Sisters stand beside, and it stays theirs: the words rise over them and over the ground.
func _anim_defended(e: Dictionary) -> void:
	_refresh_cards()
	if _fast:
		return
	if e.get("sworn", false):
		# For the Dark Gods (decision 0081): the ground is sworn, and falls a round late.
		_nums.stamp(_cell_pos(e["cell"]) + Vector2(0, -_hex * 0.9), "Sworn to the Dark Gods", _side_color(String(e["side"])), 22)
		Audio.sfx("stomp", -18.0)
		await _wait(0.45)
		return
	var guards := _tok(e["side"], e["slot"])
	if guards != null and guards.alive:
		_float_text(guards.pos + Vector2(0, -_hex * 1.3), "Defenders of the Faith!", _side_color(String(e["side"])), maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
		_vfx.aura(_chest(guards), _side_color(String(e["side"])), 0.7, _dt(0.5))
	_nums.stamp(_cell_pos(e["cell"]) + Vector2(0, -_hex * 0.9), "Ground defended", _side_color(String(e["side"])), 22)
	Audio.sfx("stomp", -18.0)
	await _wait(0.45)


## --- Powers that work the ground (decision 0082) -----------------------------------

## The screen's picture of what lies on the ground, from the rules (events keep it in
## step while a round's end is being told).
func _sync_zones() -> void:
	_zones.clear()
	if tb == null:
		return
	for z in tb.zones:
		_zones[int(z["id"])] = {"kind": String(z["kind"]), "side": String(z["side"]), "centre": z["centre"], "cells": tb.zone_cells(z), "rounds": int(z["rounds"])}


## A gate: the stack is picked; its hexes light up and the next click sets it down.
func _pick_for_gate(uid: int) -> void:
	var u := tb.active()
	var c := tb.unit(uid)
	_gating = uid
	_gate = {}
	for cell in tb.gate_cells(u, _casting, c):
		_gate[cell] = true
	Audio.sfx("ui_click")
	_say("[color=#b9a6ff][b]%s[/b][/color]: now click a hex with a blue mark to set the %s down on (at least %d hexes from every enemy), or another of your stacks.  [color=#8f8a7e](C or Esc to cancel)[/color]" % [
		String(GameData.powers[_casting]["name"]), c["name"], int(TacticalBattle.gate_of(_casting).get("keep", 2))])
	_refresh_plan()


## "Cursed earth" or "Vortex of Doom": what lies on the hex that would harm the unit.
func _hazard_head(u: Dictionary, cell: Vector2i) -> String:
	if not tb.cursed_for(u, cell).is_empty():
		return "Cursed earth"
	if not tb.fire_for(u, cell).is_empty():
		return "Burning ground"
	return "The vortex"


func _hazard_words(u: Dictionary, cell: Vector2i) -> String:
	var z := tb.cursed_for(u, cell)
	if not z.is_empty():
		return "Ending their move here curses them:\n%s" % String(GameData.powers[String(z["power"])]["name"])
	if not tb.fire_for(u, cell).is_empty():
		return "Ending their move here sets them alight:\nabout %d damage over the rounds it burns" % tb.hazard_at(u, cell)
	return "It strikes here when the round ends:\nabout %d damage, friend or foe" % tb.hazard_at(u, cell)


## A power lays something on the ground, the ground takes hold of a unit, a vortex
## strikes and drifts, and it all ends.
func _anim_ground(e: Dictionary) -> void:
	var id := int(e.get("id", -1))
	var kind := String(e.get("kind", ""))
	var col := _zone_color(kind)
	match String(e["what"]):
		"laid":
			_zones[id] = {"kind": kind, "side": String(e["side"]), "centre": e["centre"], "cells": e["cells"], "rounds": int(e["rounds"])}
			_refresh_cards()
			if _fast:
				return
			var at := _cell_pos(e["centre"])
			if kind == "smoke":
				for c in e["cells"]:
					if _in_field(c):
						_vfx.smoke(_cell_pos(c) + Vector2(0, -_hex * 0.2), 1.5, Color(0.5, 0.5, 0.48), _dt(1.4))
				_nums.stamp(at + Vector2(0, -_hex * 0.9), "Smoke!", SMOKE_COLOR.lightened(0.25), 24)
				Audio.sfx("pw_wave", -8.0)
			elif kind == "cursed":
				_ground_fx.ground_ring(at + Vector2(0, _hex * 0.3), col, _hex * 2.2, _dt(0.6), 3.0)
				_nums.stamp(at + Vector2(0, -_hex * 0.9), "The earth is cursed", col.lightened(0.3), 22)
			elif kind == "fire":
				_ground_fx.ground_ring(at + Vector2(0, _hex * 0.3), col, _hex * 2.2, _dt(0.6), 3.0)
				_nums.stamp(at + Vector2(0, -_hex * 0.9), "The ground burns on", col.lightened(0.3), 22)
				Audio.sfx("pw_burn", -8.0)
			elif kind == "hallowed":
				_ground_fx.ground_ring(at + Vector2(0, _hex * 0.3), col, _hex * 2.2, _dt(0.6), 3.0)
				_nums.stamp(at + Vector2(0, -_hex * 0.9), "Hallowed ground", col.lightened(0.2), 22)
				Audio.sfx("pw_bless", -8.0)
			elif kind == "dark":
				for c in e["cells"]:
					if _in_field(c):
						_vfx.smoke(_cell_pos(c) + Vector2(0, -_hex * 0.2), 1.5, Color(0.1, 0.05, 0.16), _dt(1.4))
				_nums.stamp(at + Vector2(0, -_hex * 0.9), "Darkness gathers", col.lightened(0.45), 24)
				Audio.sfx("pw_curse", -8.0)
			else:
				_ground_fx.ground_ring(at + Vector2(0, _hex * 0.3), col, _hex * 2.2, _dt(0.6), 3.0)
				_nums.stamp(at + Vector2(0, -_hex * 0.9), "The vortex stays", col.lightened(0.3), 22)
			await _wait(0.45)
		"takes":
			var t := _tok(e["side"], e["slot"])
			_marks.from_rules(tb.units)
			_refresh_cards()
			if _fast or t == null:
				return
			var turned: bool = (e.get("status", []) as Array).has("denied")
			_float_text(t.pos + Vector2(0, -_hex * 1.3), "Turned aside" if turned else ("Catches fire!" if kind == "fire" else String(e.get("name", "Cursed earth"))), col.lightened(0.3), maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
			if kind == "fire":
				_sheet("flamer", t, {"size": 0.6})
				Audio.sfx("pw_burn", -8.0)
			elif not turned:
				_vfx.gather(_chest(t), col, 22, _hex * 1.6, 0.4)
				Audio.sfx("pw_curse", -8.0)
			await _wait(0.4)
		"strikes":
			if not _fast:
				var at := _cell_pos(e["cell"])
				_ground_fx.ground_ring(at + Vector2(0, _hex * 0.3), col, _hex * 2.4, _dt(0.5), 4.0)
				_vfx.gather(at, col.lightened(0.2), 30, _hex * 2.2, 0.45)
				_nums.stamp(at + Vector2(0, -_hex * 1.1), "The vortex feeds", col.lightened(0.3), 22)
				Audio.sfx("pw_nova", -6.0)
				_cam.shake(5.0)
			await _anim_tick({"targets": e.get("targets", [])})
		"mends":
			# Hallowed ground (decision 0084): the round ends and it mends who stands on it.
			if not _fast:
				var at := _cell_pos(e["cell"])
				_ground_fx.ground_ring(at + Vector2(0, _hex * 0.3), col, _hex * 2.2, _dt(0.5), 3.0)
				_nums.stamp(at + Vector2(0, -_hex * 1.1), "Hallowed ground", col.lightened(0.2), 22)
				Audio.sfx("pw_regen", -8.0)
			_marks.from_rules(tb.units)
			await _anim_tick({"targets": e.get("targets", [])})
			_refresh_cards()
		"drifts":
			if _zones.has(id):
				_zones[id]["centre"] = e["to"]
				_zones[id]["cells"] = e["cells"]
				_zones[id]["rounds"] = int(_zones[id]["rounds"]) - 1
			if not _fast:
				_vfx.lightning(_cell_pos(e["from"]), _cell_pos(e["to"]), col.lightened(0.3), _dt(0.3), 2.5)
				await _wait(0.3)
		"ends":
			_zones.erase(id)
			_refresh_cards()
			if not _fast and kind == "vortex" and e.has("cells") and not (e["cells"] as Array).is_empty():
				_nums.stamp(_cell_pos(e["cells"][0]) + Vector2(0, -_hex * 0.9), "The vortex closes", col.lightened(0.3), 20)
				await _wait(0.3)


## The colour of a zone a power left on the ground, by its kind.
func _zone_color(kind: String) -> Color:
	match kind:
		"smoke":
			return SMOKE_COLOR
		"cursed":
			return PACT_COLOR
		"fire":
			return FIRE_COLOR
		"hallowed":
			return HALLOW_COLOR
		"dark":
			return DARK_COLOR
	return PSY_COLOR


## What powers left on the ground. Under the troops: cursed earth, the vortex's shadow
## and the smoke's bed; over them (`veil`): the smoke that drifts across the stacks in
## it, the vortex's turning arms, and how many rounds each stays.
func _paint_zones(ci: Control, veil: bool) -> void:
	if _zones.is_empty():
		return
	var soft := FxLayer.soft_tex()
	var pulse := 0.5 + 0.5 * sin(_t * 2.0)
	for id in _zones:
		var z: Dictionary = _zones[id]
		var kind := String(z["kind"])
		var col := _zone_color(kind)
		for c in z["cells"]:
			if not _in_field(c):
				continue
			var p := _cell_pos(c)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([c, kind, veil])
			match kind:
				"smoke":
					if not veil:
						ci.draw_colored_polygon(_hex_points(p, 0.97), Color(SMOKE_COLOR.darkened(0.35), 0.34))
					for k in (3 if veil else 5):
						var ph := rng.randf() * TAU
						var q := p + Vector2(sin(_t * 0.35 + ph) * _hex * 0.2 + rng.randf_range(-0.42, 0.42) * _hex, (rng.randf_range(-0.85, -0.25) if veil else rng.randf_range(-0.2, 0.3)) * _hex + cos(_t * 0.27 + ph) * _hex * 0.07)
						var r := _hex * rng.randf_range(0.6, 0.95)
						ci.draw_texture_rect(soft, Rect2(q - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), false, Color(SMOKE_COLOR.lightened(0.2), 0.34 if veil else 0.6))
				"cursed":
					if veil:
						continue
					ci.draw_colored_polygon(_hex_points(p, 0.95), Color(0.16, 0.03, 0.2, 0.3 + 0.06 * pulse))
					for k in 3:
						var a := p + Vector2(rng.randf_range(-0.45, 0.45) * _hex, rng.randf_range(-0.25, 0.3) * _hex)
						var b := a + Vector2(rng.randf_range(-0.3, 0.3) * _hex, rng.randf_range(-0.14, 0.14) * _hex)
						ci.draw_line(a, b, Color(PACT_COLOR.lightened(0.15), 0.5 + 0.3 * pulse), 1.5, true)
				"vortex":
					if not veil:
						ci.draw_colored_polygon(_hex_points(p, 0.95), Color(0.05, 0.03, 0.12, 0.26 + 0.06 * pulse))
				"fire":
					# Embers on the earth, and tongues of flame that lick up over whoever stands there.
					if not veil:
						ci.draw_colored_polygon(_hex_points(p, 0.95), Color(0.5, 0.14, 0.02, 0.3 + 0.08 * pulse))
					for k in (3 if veil else 5):
						var ph := rng.randf() * TAU
						var flick := 0.75 + 0.25 * sin(_t * (6.0 + rng.randf() * 4.0) + ph)
						var base := p + Vector2(rng.randf_range(-0.55, 0.55) * _hex, (rng.randf_range(-0.05, 0.3) if veil else rng.randf_range(-0.25, 0.35)) * _hex)
						var w := _hex * rng.randf_range(0.14, 0.24)
						var h := _hex * rng.randf_range(0.45, 0.8) * flick * (0.8 if veil else 1.0)
						var lean := sin(_t * 2.3 + ph) * w * 0.6
						ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(lean, -h), base + Vector2(w, 0)]), Color(1.0, 0.42, 0.08, 0.5 if veil else 0.7))
						ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.5, 0), base + Vector2(lean * 0.6, -h * 0.6), base + Vector2(w * 0.5, 0)]), Color(1.0, 0.86, 0.4, 0.55 if veil else 0.8))
					if not veil:
						ci.draw_texture_rect(soft, Rect2(p - Vector2(_hex, _hex * 0.6), Vector2(_hex * 2.0, _hex * 1.2)), false, Color(1.0, 0.5, 0.12, 0.16 + 0.06 * pulse))
				"hallowed":
					# Pale gold on the earth and motes that rise from it.
					if veil:
						for k in 3:
							var ph := rng.randf() * TAU
							var rise := fposmod(_t * 0.22 + rng.randf(), 1.0)
							var m := p + Vector2(rng.randf_range(-0.5, 0.5) * _hex + sin(_t + ph) * _hex * 0.05, _hex * (0.3 - rise * 1.1))
							ci.draw_circle(m, 1.8, Color(HALLOW_COLOR.lightened(0.3), 0.75 * (1.0 - rise)))
					else:
						ci.draw_colored_polygon(_hex_points(p, 0.95), Color(HALLOW_COLOR, 0.14 + 0.05 * pulse))
						ci.draw_texture_rect(soft, Rect2(p - Vector2(_hex, _hex * 0.6), Vector2(_hex * 2.0, _hex * 1.2)), false, Color(HALLOW_COLOR, 0.2 + 0.08 * pulse))
				"dark":
					# A pool of night on the earth and a veil of it over whoever stands there.
					if not veil:
						ci.draw_colored_polygon(_hex_points(p, 0.97), Color(0.04, 0.01, 0.08, 0.5))
					for k in (3 if veil else 4):
						var ph := rng.randf() * TAU
						var q := p + Vector2(sin(_t * 0.3 + ph) * _hex * 0.18 + rng.randf_range(-0.4, 0.4) * _hex, (rng.randf_range(-0.9, -0.2) if veil else rng.randf_range(-0.2, 0.3)) * _hex + cos(_t * 0.22 + ph) * _hex * 0.06)
						var r := _hex * rng.randf_range(0.65, 1.0)
						ci.draw_texture_rect(soft, Rect2(q - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), false, Color(0.05, 0.01, 0.1, 0.4 if veil else 0.62))
		var mid := _cell_pos(z["centre"])
		if not veil:
			var edge := _outline_of(z["centre"], 1)
			for i in range(0, edge.size() - 1, 2):
				ci.draw_line(edge[i], edge[i + 1], Color(col, 0.55 + 0.2 * pulse), 2.0, true)
			if kind == "vortex":
				var r0 := _hex * 1.15
				ci.draw_texture_rect(soft, Rect2(mid - Vector2(r0, r0 * 0.62), Vector2(r0 * 2.0, r0 * 1.24)), false, Color(0.02, 0.0, 0.06, 0.95))
			continue
		if kind == "vortex":
			# The tear itself: arms that turn about its heart, over whoever stands in it.
			var r := _hex * 1.25
			var heart := mid + Vector2(0, -_hex * 0.25)
			for arm in 4:
				var a0 := _t * 2.2 + arm * TAU / 4.0
				var pts := PackedVector2Array()
				for k in 16:
					var f := float(k) / 15.0
					pts.append(heart + Vector2(cos(a0 + f * 3.4), sin(a0 + f * 3.4) * 0.55) * r * (0.1 + 0.9 * f))
				ci.draw_polyline(pts, Color(PSY_COLOR.lightened(0.4), 0.8), 3.0, true)
				ci.draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.35), 1.0, true)
		# How long it stays, under its middle hex.
		var rounds := int(z["rounds"])
		if rounds > 0:
			var words := "%s: %d round%s" % [String(ZONE_NAMES.get(kind, "Ground")), rounds, "" if rounds == 1 else "s"]
			var at := mid + Vector2(-_hex * 1.5, _hex * 1.08)
			ci.draw_string_outline(UIKit.body_font(), at, words, HORIZONTAL_ALIGNMENT_CENTER, _hex * 3.0, 13, 4, Color(0.04, 0.03, 0.03, 0.85))
			ci.draw_string(UIKit.body_font(), at, words, HORIZONTAL_ALIGNMENT_CENTER, _hex * 3.0, 13, Color(col.lightened(0.45), 0.95))


## For the Dark Gods (decision 0081): a round begins with the Cultists on or next to
## ground their side holds, and they swear it to the Dark Gods.
func _anim_sworn(e: Dictionary) -> void:
	_sworn[e["cell"]] = true
	_refresh_cards()
	_grid.queue_redraw()
	if _fast:
		return
	var zealots := _tok(e["side"], e["slot"])
	if zealots != null and zealots.alive:
		_float_text(zealots.pos + Vector2(0, -_hex * 1.3), "For the Dark Gods!", _side_color(String(e["side"])), maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
		_vfx.aura(_chest(zealots), _side_color(String(e["side"])), 0.7, _dt(0.5))
	_nums.stamp(_cell_pos(e["cell"]) + Vector2(0, -_hex * 0.9), "Ground sworn", _side_color(String(e["side"])), 22)
	Audio.sfx("stomp", -18.0)
	await _wait(0.45)


## Do these Cultists stand on or next to ground their side holds (decision 0081)?
func _swears_ground(u: Dictionary) -> bool:
	for c in tb.objectives:
		if tb.objectives[c] == u["side"] and tb.zealots_at(c, String(u["side"])).has(u):
			return true
	return false


## The living stacks of `side_key` that carry `trait_id`, by name ("Retributors").
func _and_units(trait_id: String, side_key: String) -> String:
	var names: Array = []
	for c in tb.sides[side_key]:
		if c["total_hp"] > 0 and not c["is_hero"] and tb.has_trait(c, trait_id) and not names.has(String(c["name"])):
			names.append(String(c["name"]))
	return " and ".join(names) if not names.is_empty() else "enemy"


## Thievin' Scavengers (decision 0079): the Gretchin bring their hero what they stole by
## the ground their side holds: the words rise over them, and the points over the hero.
func _anim_scavenge(e: Dictionary) -> void:
	_refresh_cards()
	if _fast:
		return
	var grots := _tok(e["side"], e["slot"])
	var boss: Tok = null
	var points := "points"
	for u in tb.sides[String(e["side"])]:
		if u["is_hero"]:
			boss = _tok(e["side"], u["index"])
			points = String(GameData.disciplines.get(String(u.get("discipline", "")), {}).get("points", "points"))
	if grots != null and grots.alive:
		_float_text(grots.pos + Vector2(0, -_hex * 1.3), "Thievin' Scavengers!", _side_color(String(e["side"])), maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	if boss != null and boss.alive:
		_float_text(boss.pos + Vector2(0, -_hex * 1.3), "+%d %s" % [int(e["points"]), points], UIKit.GOLD, maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
		_vfx.aura(_chest(boss), UIKit.GOLD, 0.7, _dt(0.5))
	Audio.sfx("stomp", -18.0)
	await _wait(0.45)


## What else a power did to one unit, in a few words for the floating text.
func _status_words(status: Array) -> String:
	var names := {"stun": "Stunned", "burn": "Burning", "shield": "Shielded", "cleansed": "Cleansed", "stripped": "Stripped",
		"denied": "Turned aside", "again": "Again!"}
	var out: Array = []
	for st in status:
		if names.has(st):
			out.append(names[st])
	return ", ".join(out)


## The end of a round: burns bite, wounds close, the price of a pact is paid (Powers.round_end).
func _anim_tick(e: Dictionary) -> void:
	if e.has("demise"):
		await DeathThroes.wreck_blows(self, e["demise"], e.get("targets", []))   # Deadly Demise (decision 0052)
	var any := false
	for tg in e.get("targets", []):
		var t := _tok(tg["side"], tg["slot"])
		if t == null or not t.alive:
			continue
		any = true
		t.hp_now = maxi(0, int(tg["hp"]))
		t.hp_frac = clampf(float(tg["hp"]) / maxf(1.0, float(tg.get("hp_max", 1))), 0.0, 1.0)
		var why := String(tg.get("why", ""))
		if not _fast:
			if why == "pact":
				# A dark pact (decision 0069): the warp takes its due before the blow.
				_float_text(t.pos + Vector2(0, -_hex * 1.3), "The warp takes its due", PACT_COLOR, maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
				_vfx.gather(_chest(t), PACT_COLOR, 22, _hex * 1.6, 0.4)
				Audio.sfx("pw_curse", -8.0)
			elif why == "trip":
				# Shooty Power Trip (decision 0079): the Killa Kans' own guns kick back.
				_float_text(t.pos + Vector2(0, -_hex * 1.3), "The guns kick back!", UIKit.GOLD, maxf(0.45, _dt(0.9)), 17, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
				Audio.sfx("stomp", -12.0)
			if int(tg.get("dmg", 0)) > 0:
				var slain := ("%d slain" % int(tg["slain"])) if int(tg.get("slain", 0)) > 0 and not t.is_hero else ""
				_pop_number(t, "-%d" % int(tg["dmg"]), HIT_COLOR if why == "burn" else (PACT_COLOR if why == "pact" else BACK_COLOR), 0.3, Vector2.ZERO, slain)
				if why == "burn":
					_sheet("flamer", t, {"size": 0.5})
				_shake_tok(t, 2.5)
			elif int(tg.get("healed", 0)) > 0:
				_pop_number(t, "+%d health" % int(tg["healed"]), HEAL_COLOR, 0.3)
				_vfx.aura(_chest(t), HEAL_COLOR, 0.6, _dt(0.5))
		var left := int(tg["left"])
		t.count = left
		if left <= 0 and t.alive:
			_fall(t, _fast, "psy")
	if any and not _fast:
		await _wait(0.5)


## A hero working a power: runes burn open on the ground under them, light is drawn in from
## all about (or, for a blessing, rises about them), and a psyker crackles with the warp.
func _cast_cue(a: Tok, col: Color, psychic: bool, hostile := true) -> void:
	_ground_fx.rune_circle(_foot(a), col.lightened(0.15), _hex * 0.95, 1.3)
	if hostile:
		_vfx.gather(_chest(a), col.lightened(0.25), 26, _hex * 2.0, 0.42)
	else:
		# A blessing or a prayer: light rises from the ground about the hero instead of rushing in.
		_vfx.aura(_foot(a) + Vector2(0, -_hex * 0.2), col.lightened(0.25), 1.1, _dt(0.7))
	if psychic:
		for i in 3:
			var p0 := _chest(a) + Vector2.from_angle(randf() * TAU) * _hex * 0.45
			_vfx.lightning(p0, p0 + Vector2.from_angle(randf() * TAU) * _hex * 0.6, col.lightened(0.5), 0.22, 1.4, 0.08 * i)


## How a power travels from its caster, by its kind (decision 0048), and when it lands on each
## target: token key -> seconds from now. Plays the travel's own sound.
func _power_travel(a: Tok, look: Dictionary, e: Dictionary, targets: Array) -> Dictionary:
	var when := {}
	if _fast:
		return when
	var col: Color = look["color"]
	var reach := String(look["reach"])
	var fx: Dictionary = GameData.powers.get(String(e.get("power", "")), {}).get("effect", {})
	var toks: Array = []
	for tg in targets:
		var t := _tok(tg["side"], tg["slot"])
		if t != null:
			toks.append(t)
	var rs := String(look["reach_sfx"])
	if rs != "":
		Audio.sfx(rs, -6.0)
	match reach:
		"bolt":
			# One enemy: the power crosses the field its own way (FxRecipes.WAYS, decision 0058).
			var k := 0
			for t in toks:
				if a == null or t == a:
					continue
				var f := _deliver(String(look["way"]), a, t, col, String(look["fly"]), 0.06 * k)
				if f <= 0.0 and look["fly"] == "" and FxSheet.has(String(look["hit"])):
					f = 0.06 * k
				elif f <= 0.0:
					_fx.bolt(_chest(a), _chest(t), col, _dt(0.3))
					f = 0.3
				when[t.key] = f
				k += 1
		"touch":
			# A thread of light runs to the friend.
			for t in toks:
				if a != null and t != a:
					_vfx.beam(_chest(a), _chest(t), col.lightened(0.15), _hex * 0.09, 0.6)
				when[t.key] = 0.14
		"self":
			if a != null:
				_sheet(FxRecipes.REACH_SHEET["self"], a, {"size": 0.9, "tint": col.lightened(0.1)})
				_vfx.aura(_chest(a), col, 1.3, _dt(0.7))
			for t in toks:
				when[t.key] = 0.22
		"line":
			# A beam from the hero through its line; each target burns as it passes.
			var end: Vector2 = _chest(toks[-1]) if not toks.is_empty() else Vector2.ZERO
			var cells: Array = e.get("cells", [])
			if not cells.is_empty():
				end = _cell_pos(cells[-1]) + (_chest(a) - a.pos if a != null else Vector2(0, -_hex * 0.6))
			if a != null and end != Vector2.ZERO:
				var bc := FxRecipes.FIRE_COLOR if look["land"] == "burn" and look["family"] != "warp" else col
				_vfx.beam(_chest(a), end, bc.lightened(0.1), _hex * 0.24, 0.75)
				if look["land"] == "burn":
					_vfx.flame(_chest(a), end, 0.55)
				var span := maxf(1.0, _chest(a).distance_to(end))
				for t in toks:
					when[t.key] = 0.06 + 0.16 * _chest(a).distance_to(_chest(t)) / span
		"chain":
			# The power leaps from the hero to the first target, then on from each to the next.
			var prev: Vector2 = _chest(a) if a != null else Vector2.ZERO
			var i := 0
			for t in toks:
				var d := 0.04 + 0.15 * i
				if prev != Vector2.ZERO:
					_vfx.lightning(prev, _chest(t), col.lightened(0.35), 0.34, 2.6, d)
					_vfx.lightning(prev, _chest(t), col.lightened(0.6), 0.22, 1.2, d + 0.05)
				_sheet(FxRecipes.REACH_SHEET["chain"], t, {"size": 0.55, "delay": d + 0.02, "tint": col.lightened(0.4)})
				prev = _chest(t)
				when[t.key] = d + 0.04
				i += 1
		"area":
			# A sigil burns on the ground, then the power falls on it, outward from the aimed hex.
			var anchor := _tok(e.get("anchor", {}).get("side", ""), e.get("anchor", {}).get("slot", -99)) if e.has("anchor") else null
			if anchor == null and not toks.is_empty():
				anchor = toks[0]
			if anchor != null:
				var r := _hex * (float(fx.get("radius", 1)) + 0.6) * 1.6
				_ground_fx.rune_circle(_foot(anchor), col.lightened(0.2), r, 1.6)
				_ground_fx.ground_ring(_foot(anchor), col, r, 0.9, 4.0)
				for t in toks:
					var d := float(Hex.distance(t.cell, anchor.cell))
					when[t.key] = 0.3 + 0.1 * d
				var boom := _tw()
				boom.tween_interval(_dt(0.42))
				boom.tween_callback(func():
					_ground_fx.ground_ring(_foot(anchor), col.lightened(0.3), r * 1.15, 0.6, 5.0)
					if String(look["land"]) in ["blast", "burn", "stun"]:
						_ground_fx.decal(_foot(anchor), 1.4, "scorch"))
		"nova":
			# A ring rings out from the hero over everyone it reaches.
			if a != null:
				var r := _hex * (float(fx.get("radius", 2)) + 0.5) * 1.75
				_ground_fx.ground_ring(_foot(a), col.lightened(0.25), r, 0.6, 6.0)
				_ground_fx.ground_ring(_foot(a), col, r * 0.7, 0.45, 3.0)
				_vfx.aura(_chest(a), col, 1.6, _dt(0.5))
				for t in toks:
					when[t.key] = 0.08 * float(Hex.distance(t.cell, a.cell))
		"storm":
			# The power sweeps the enemy's ranks from the near side to the far; a storm of the mind
			# strikes from above.
			var sorted := toks.duplicate()
			if a != null:
				sorted.sort_custom(func(p, q): return absf(p.pos.x - a.pos.x) < absf(q.pos.x - a.pos.x))
			var i := 0
			for t in sorted:
				var d := 0.05 + 0.09 * i
				when[t.key] = d
				if look["land"] in ["blast", "stun"]:
					var top := Vector2(_chest(t).x + randf_range(-0.3, 0.3) * _hex, _field_rect().position.y)
					_vfx.lightning(top, _chest(t), col.lightened(0.45), 0.3, 2.2, d)
				else:
					_ground_fx.ground_ring(_foot(t), col.darkened(0.1), _hex * 1.1, 0.7, 3.0)
				i += 1
		_:
			# A wave runs out from the hero over its own ranks.
			if a != null:
				var far := 1.0
				for t in toks:
					far = maxf(far, float(Hex.distance(t.cell, a.cell)))
				_ground_fx.ground_ring(_foot(a), col.lightened(0.2), _hex * (far + 0.8) * 1.75, 0.35 + 0.07 * far, 3.0)
				for t in toks:
					when[t.key] = 0.06 + 0.07 * float(Hex.distance(t.cell, a.cell))
			else:
				for t in toks:
					when[t.key] = 0.1
	return when


## The round limit is reached and the side with less left quits the field.
func _anim_rout(e: Dictionary) -> void:
	var any := false
	for slot in e.get("slots", []):
		var t := _tok(e["side"], slot)
		if t == null or not t.alive:
			continue
		any = true
		if not _fast:
			_float_text(t.pos + Vector2(0, -_hex * 1.2), "Routed", UIKit.BAD, maxf(0.5, _dt(1.0)), 19, HORIZONTAL_ALIGNMENT_CENTER, 20.0)
		t.hp_now = 0
		_flee(t)
	if any and not _fast:
		_round_label.text = "The field is lost"
		await _wait(0.8)


## A side sounds the retreat (decision 0029): its hero and every stack still standing
## turn and run for their own edge of the field. The hero lives; the troops are lost.
func _anim_retreat(e: Dictionary) -> void:
	var side := String(e["side"])
	var hero := _tok(side, -1)
	if hero != null and hero.alive and not _fast:
		_float_text(hero.pos + Vector2(0, -_hex * 1.3), "Retreat!", UIKit.GOLD, maxf(0.6, _dt(1.2)), 22, HORIZONTAL_ALIGNMENT_CENTER, 20.0)
	for slot in e.get("slots", []):
		var t := _tok(side, slot)
		if t != null and t.alive:
			t.hp_now = 0
			_flee(t)
	if hero != null and hero.alive:
		_flee(hero)
		hero.count = 1   # the hero lives; it only leaves the field
	if not _fast:
		Audio.sfx("march", -6.0)
		_round_label.text = "%s quits the field" % _side_name(side)
		await _wait(0.9)


## A routed stack turns and runs for its own edge of the field.
func _flee(t: Tok) -> void:
	t.alive = false
	t.hp_frac = 0.0
	t.count = 0
	t.defending = false
	if _fast:
		t.alpha = 0.0
		return
	_vfx.dust(_foot(t), 1.2)
	t.pose = "move"
	t.face = -1.0 if t.side == "attacker" else 1.0
	var away := Vector2(-1.0 if t.side == "attacker" else 1.0, 0.0) * _hex * 3.0
	var tw := _tw()
	tw.tween_property(t, "offset", away, _dt(0.7)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(t, "alpha", 0.0, _dt(0.7))


## A replay has no rules to ask, so before the outcome its tokens are set to the
## result's numbers: whatever the events showed, the banner and the field agree.
func _sync_from_result() -> void:
	for side in ["attacker", "defender"]:
		var r: Dictionary = result.get(side, {})
		var stacks: Array = r.get("stacks", [])
		for i in stacks.size():
			var t := _tok(side, i)
			if t == null:
				continue
			var n := int(stacks[i]["count"])
			if n <= 0 and t.alive:
				_fall(t, true)
			elif n > 0:
				t.count = n
		var hero_tok := _tok(side, -1)
		if hero_tok != null and hero_tok.alive and r.has("hero_alive") and not r["hero_alive"]:
			_fall(hero_tok, true)


## Rising words over the field, kept below the header for the top row.
func _float_text(at: Vector2, text: String, col: Color, dur := 1.0, size := 22, align := HORIZONTAL_ALIGNMENT_CENTER, rise := 10.0) -> void:
	at.y = maxf(at.y, HEADER_H + size + rise + 6.0)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		# Kept clear of the side panels too (play-test F31: a caster in the outer column).
		var half := minf(260.0, UIKit.caps_font(1).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) / 2.0 + 6.0
		at.x = clampf(at.x, SIDE_W + half, maxf(SIDE_W + half, _view.x - SIDE_W - half))
	_fx.float_text(at, text, col, dur, size, align, rise)


func _tracer_color(t: Tok) -> Color:
	match t.sfx:
		"flamer", "burna":
			return Color(1.0, 0.55, 0.1)
		"gauss":
			return Color(0.4, 1.0, 0.5)
		"lascannon", "plasma", "lasgun":
			return Color(0.6, 0.85, 1.0)
	return Color(1.0, 0.82, 0.42)


## A struck token is knocked back along `dir`, shudders and settles.
func _shake_tok(t: Tok, amount: float, dir := Vector2.ZERO) -> void:
	var tw := _tw()
	if dir != Vector2.ZERO:
		tw.tween_property(t, "offset", dir * amount * 1.5, _dt(0.04)).set_ease(Tween.EASE_OUT)
	for i in 3:
		var jitter := Vector2(randf_range(-amount, amount), randf_range(-amount, amount) * 0.5) * 0.6
		tw.tween_property(t, "offset", dir * amount * (0.9 - 0.3 * i) + jitter, _dt(0.035))
	tw.tween_property(t, "offset", Vector2.ZERO, _dt(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Shakes the field (StageCam): `amount` up to SHAKE_MAX, leaning along `dir`.
func _screen_shake(amount: float, dir := Vector2.ZERO) -> void:
	if _cam != null and not _fast:
		_cam.shake(clampf(amount / SHAKE_MAX, 0.0, 1.0) * 0.8, dir)


# --- The end -----------------------------------------------------------------------

func _outcome() -> void:
	Hints.put_away(self)   # the battle's hints (retreat, the battlefield) are past (play-test F25)
	_active_key = ""
	_reach = {}
	_plan = {}
	UIKit.clear(_active_card)
	UIKit.clear(_hover_card)
	if _order_box != null:
		UIKit.clear(_order_box)
	for id in _buttons:
		(_buttons[id] as Button).visible = false
	_orders_box.visible = false
	var winner := String(result.get("winner", "attacker"))
	var neutral := viewer_side == "neutral" or (_two_humans() and not _replay)
	var won: bool = winner == viewer_side or neutral
	var fled := String(result.get("retreat", ""))
	_banner.text = "VICTORY" if won else ("RETREAT" if fled == viewer_side else "DEFEAT")
	if neutral:
		_banner.text = "%s triumph" % _side_name(winner) if fled == "" else "%s retreats" % _side_name(fled)
		_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_color_override("font_color", UIKit.GOLD if won else UIKit.BAD)
	_show_winner_art(winner)
	_victory_moment(winner, won)
	Audio.stop_music()
	Audio.sting("win" if won else "lose")
	_banner.pivot_offset = _banner.size / 2
	_banner.scale = Vector2(1.4, 1.4)
	var tw := _tw()
	tw.tween_property(_banner, "modulate:a", 1.0, _dt(0.4))
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, _dt(0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var rounds := int(result.get("rounds", _round_n))
	_round_label.text = "Over after %d round%s" % [rounds, "" if rounds == 1 else "s"]
	_say(_losses_line())
	await _wait(END_HOLD)
	var cont := UIKit.button("Continue  [Space]", _close)
	cont.focus_mode = Control.FOCUS_NONE
	cont.custom_minimum_size = Vector2(220, 42)
	UIKit.make_primary(cont)
	_continue_row.add_child(cont)
	_ended = true
	while not _closed:
		await get_tree().process_frame


## The winning army's painting rises behind the banner and slowly draws closer.
func _show_winner_art(winner: String) -> void:
	var art := SplitArt.side_art(battle, winner, _faction_of(winner))
	if art == null or _stage == null:
		return
	_outro = Art.rect(art, Vector2.ZERO)
	_outro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_outro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_outro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outro.modulate = Color(0.78, 0.76, 0.74, 0.0)
	_outro.pivot_offset = _view / 2.0
	_stage.add_child(_outro)
	var tw := _tw()
	tw.tween_property(_outro, "modulate:a", 0.66, _dt(0.9))
	tw.parallel().tween_property(_outro, "scale", Vector2(1.06, 1.06), 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The end of a battle (decision 0027): the field slowly closes in on the winners while their
## painting rises behind the banner, and embers climb over everything (ash falls on a defeat).
func _victory_moment(winner: String, won: bool) -> void:
	if _stage == null or _fast or _aborted:
		return
	var rise := BattleBackdrop.Rising.new()
	rise.area = Rect2(Vector2.ZERO, _view)
	rise.col = Color(1.0, 0.62, 0.22) if won else Color(0.72, 0.66, 0.6)
	rise.falling = not won
	add_child(rise)
	move_child(rise, _banner.get_index())
	var at := _field_rect().get_center()
	var sum := Vector2.ZERO
	var n := 0
	for k in _toks:
		var t: Tok = _toks[k]
		if t.side == winner and t.alive:
			sum += t.pos
			n += 1
	if n > 0:
		at = at.lerp(sum / n, 0.6)
	# The victors raise their weapons and cheer (decision 0052).
	for k in _toks:
		var w: Tok = _toks[k]
		if w.side == winner and w.alive and w.rig != null:
			w.pose = "cheer"
	# Let the last blow's shake die away first: the camera puts the stage back when it is done.
	var waited := 0.0
	while _cam != null and _cam.busy() and waited < 0.8 and not _closed:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if _closed or _stage == null:
		return
	_stage.pivot_offset = at
	var tw := _tw()
	tw.tween_property(_stage, "scale", Vector2.ONE * 1.07, 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _losses_line() -> String:
	var parts: Array = []
	for side in ["attacker", "defender"]:
		var lost := 0
		var had := 0
		var b: Dictionary = battle[side]
		var r: Dictionary = result.get(side, {})
		for i in b["stacks"].size():
			had += int(b["stacks"][i]["count"])
			if r.has("stacks"):
				lost += int(b["stacks"][i]["count"]) - int(r["stacks"][i]["count"])
		var hero_note := ""
		if b["hero"] != null and r.has("hero_alive") and not r["hero_alive"]:
			hero_note = ", and [color=#cf4f40]%s has fallen[/color]" % String(b["hero"]["name"])
		parts.append("%s lost %d of %d%s" % [_side_name(side), lost, had, hero_note])
	return ".   ".join(parts) + "."


func _close() -> void:
	_closed = true
	FxSheet.forget()


## Ends the scene at once with no outcome (the game is being left).
func abort() -> void:
	_aborted = true
	_close_power_menu()
	_fast = true
	_kill_tweens()
	_closed = true
	if _awaiting:
		_picked.emit({"type": "_again"})


# --- Drawing -----------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _unit_layer != null:
		_unit_layer.queue_redraw()
	if _vfx != null:
		_vfx.time_scale = _speed * time_scale
		_ground_fx.time_scale = _vfx.time_scale
		_marks.time_scale = _vfx.time_scale
		_nums.time_scale = _vfx.time_scale
		_cam.time_scale = _vfx.time_scale
		if _layered != null:
			_layered.time_scale = _vfx.time_scale
		# Ash and sparks drift over the field, more of them from the fires.
		_ember_t -= delta
		if _ember_t <= 0.0 and _grid != null and _grid.modulate.a > 0.5:
			_ember_t = randf_range(0.1, 0.26)
			var fires: Array = _vfx.spot_points()
			if not fires.is_empty() and randf() < 0.4:
				_vfx.drift(fires[randi() % fires.size()] + Vector2(randf_range(-10, 10), -6.0))
			else:
				var f := _field_rect()
				var at := f.position + Vector2(randf(), randf()) * f.size
				if randf() < 0.45:
					var g := randf_range(0.55, 0.8)
					_vfx.flake(at, Color(g, g * 0.95, g * 0.9, randf_range(0.4, 0.75)), randf_range(1.1, 1.9))
				else:
					_vfx.drift(at, Color(1.0, 0.5, 0.16) if randf() < 0.75 else Color(0.8, 0.75, 0.7))
		# Low banks of smoke roll slowly across the field, under the fighting.
		_haze_t -= delta
		if _haze_t <= 0.0 and _grid != null and _grid.modulate.a > 0.5:
			_haze_t = randf_range(1.2, 2.2)
			var f := _field_rect()
			_ground_fx.haze(f.position + Vector2(randf_range(-0.1, 0.9), randf()) * f.size, _hex * randf_range(2.2, 3.6), Color(0.22, 0.19, 0.16, randf_range(0.1, 0.16)), randf_range(9.0, 13.0))


func _hex_points(center: Vector2, scale := 1.0) -> PackedVector2Array:
	return Hex.corners(center, _hex * scale)


## The edge of a weapon's reach from `cell` (decision 0060), as pairs of points: every side
## of a hex within `ring` hexes whose neighbour on the field lies beyond. Kept until the
## hex, the reach or the field's place on the screen changes.
func _reach_outline(cell: Vector2i, ring: int) -> PackedVector2Array:
	var key := "%s|%d|%s|%.2f" % [str(cell), ring, str(_origin), _hex]
	if key == _reach_edge_key:
		return _reach_edge
	_reach_edge_key = key
	_reach_edge = _outline_of(cell, ring)
	return _reach_edge


## The edge of a hero's aura (decision 0066), kept like the reach's until the hero moves.
func _aura_outline(cell: Vector2i, ring: int) -> PackedVector2Array:
	var key := "%s|%d|%s|%.2f" % [str(cell), ring, str(_origin), _hex]
	if key != _aura_edge_key:
		_aura_edge_key = key
		_aura_edge = _outline_of(cell, ring)
	return _aura_edge


## The outer edge of the hexes within `ring` of `cell`, as pairs of points.
func _outline_of(cell: Vector2i, ring: int) -> PackedVector2Array:
	var edge := PackedVector2Array()
	for x in tb.cols:
		for y in tb.rows:
			var c := Vector2i(x, y)
			if Hex.distance(c, cell) > ring:
				continue
			var pc := _cell_pos(c)
			var pts := _hex_points(pc)
			for nb in Hex.neighbors(c):
				if Hex.distance(nb, cell) <= ring or not _in_field(nb):
					continue
				# The side the two hexes share is the one whose middle lies between them.
				var mid: Vector2 = (pc + _cell_pos(nb)) * 0.5
				var side := 0
				var least := INF
				for i in 6:
					var d := mid.distance_squared_to((pts[i] + pts[(i + 1) % 6]) * 0.5)
					if d < least:
						least = d
						side = i
				edge.append(pts[side])
				edge.append(pts[(side + 1) % 6])
	return edge


## The board over the painted ground: faint hexes, wreckage, and scorched marks where
## stacks fell. Redrawn only when it changes.
func _paint_grid(ci: Control) -> void:
	var soft := FxLayer.soft_tex()
	var painted := Art.terrain(_ground_code(), 1) != null or _layered != null
	if not painted:
		var f := _field_rect()
		for i in 4:
			var g := 24.0 - i * 6.0
			ci.draw_rect(f.grow(g), Color(0.03, 0.025, 0.02, 0.1))
	for x in _cols:
		for y in _rows:
			var c := Vector2i(x, y)
			var p := _cell_pos(c)
			var h := float(absi(hash(c)) % 100) / 100.0
			var pts := _hex_points(p, 0.97)
			if _layered != null:
				# Hexes barely show on the painted land: a breath of shade every other one.
				ci.draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.015 + 0.035 * h))
			elif painted:
				ci.draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.02 + 0.05 * h))
			else:
				ci.draw_colored_polygon(pts, Color(0.21 + 0.07 * h, 0.165 + 0.05 * h, 0.12 + 0.035 * h, 0.4))
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(0.95, 0.82, 0.55, (0.055 if _layered != null else 0.13) if painted else 0.26), 1.0, true)
	# Where a stack fell the ground is burnt black and bloodied.
	for c in _stains:
		var p := _cell_pos(c) + Vector2(0, _hex * 0.2)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([c, "scorch"])
		ci.draw_texture_rect(soft, Rect2(p - Vector2(_hex * 0.95, _hex * 0.5), Vector2(_hex * 1.9, _hex * 1.0)), false, Color(0.02, 0.015, 0.01, 0.8))
		for k in 5:
			var q := p + Vector2(rng.randf_range(-0.5, 0.5) * _hex, rng.randf_range(-0.22, 0.22) * _hex)
			var r := _hex * rng.randf_range(0.12, 0.26)
			ci.draw_texture_rect(soft, Rect2(q - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), false, Color(0.32, 0.03, 0.02, 0.4))
	for c in _obstacles:
		_paint_obstacle(ci, c, String(_obstacles[c]))
	for c in _objectives:
		_paint_objective(ci, c, String(_objectives[c]))


## Ground worth holding: a ringed hex in its holder's colour (gold while nobody's), with
## a standard planted in it.
func _paint_objective(ci: Control, c: Vector2i, holder: String) -> void:
	var p := _cell_pos(c)
	var col := UIKit.GOLD if holder == "" else _side_color(holder)
	var pts := _hex_points(p, 0.9)
	ci.draw_colored_polygon(pts, Color(col, 0.16 if holder == "" else 0.26))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(col, 0.85), 2.5, true)
	var inner := _hex_points(p, 0.72)
	inner.append(inner[0])
	ci.draw_polyline(inner, Color(col, 0.4), 1.0, true)
	if _sworn.has(c) and holder != "":
		# Sworn to the Dark Gods (decision 0081): a violet ring outside the holder's.
		var outer := _hex_points(p, 1.02)
		outer.append(outer[0])
		ci.draw_polyline(outer, Color(PACT_COLOR, 0.9), 2.0, true)
	# The standard: a pole and a pennant.
	var foot := p + Vector2(0, _hex * 0.28)
	var top := p + Vector2(0, -_hex * 0.62)
	ci.draw_line(foot, top, Color(0.1, 0.08, 0.06, 0.9), 4.0, true)
	ci.draw_line(foot, top, Color(0.75, 0.66, 0.45), 2.0, true)
	var flag := PackedVector2Array([top, top + Vector2(_hex * 0.42, _hex * 0.12), top + Vector2(0, _hex * 0.26)])
	ci.draw_colored_polygon(flag, Color(col.darkened(0.1), 0.95))
	flag.append(flag[0])
	ci.draw_polyline(flag, Color(0.08, 0.06, 0.05, 0.9), 1.0, true)


## A shape filled with a terrain painting laid in stage space, so neighbouring pieces
## of the same stone line up.
func _fill_tex(ci: Control, pts: PackedVector2Array, code: String, tint: Color, span := 4.0) -> void:
	var tex := Art.terrain(code, 1)
	if tex == null:
		ci.draw_colored_polygon(pts, Color(tint.r * 0.2, tint.g * 0.18, tint.b * 0.16))
		return
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append(q / (_hex * span))
	ci.draw_colored_polygon(pts, tint, uvs, tex)


func _rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _outline(ci: Control, pts: PackedVector2Array, col: Color, w := 1.5) -> void:
	var line := pts.duplicate()
	line.append(pts[0])
	ci.draw_polyline(line, col, w, true)


## How wide each kind of obstacle cut-out stands, in hexes.
const DRESS_WIDTH := {"rubble": 1.5, "crater": 1.85, "wreck": 1.8, "ruin": 1.4, "bones": 1.85, "wall": 1.6}
## Where Saša's obstacle paintings burn (shares of the picture): the wreck's open hatch, the
## crater's floor.
const PAINTED_FIRES := {"wreck": [[0.45, 0.43]], "crater": [[0.5, 0.66]]}


## The cut-out an obstacle is drawn with (tools/art/make_battlefields.py, decision 0027), picked
## for its hex: {"tex", "rect", "fires"}; empty when it has none and is drawn in code.
func _dressed(c: Vector2i, kind: String) -> Dictionary:
	var wide: float = DRESS_WIDTH.get(kind, 1.6)
	var at := _cell_pos(c) + Vector2(0, _hex * 0.42)
	# A painted obstacle (assets/art/battle/<kind>, siege_wall for a wall) wins over the cut-outs.
	var painted := Art.tex("battle", "siege_wall" if kind == "wall" else kind)
	if painted != null:
		var used := _used_rect(painted)
		var k := _hex * wide / maxf(1.0, used.size.x)
		var pr := Rect2(at - Vector2((used.position.x + used.size.x * 0.5) * k, used.end.y * k * 0.97), Vector2(painted.get_width(), painted.get_height()) * k)
		return {"tex": painted, "rect": pr, "fires": PAINTED_FIRES.get(kind, []), "flip": c.x * 2 >= _cols and kind != "wall", "at": at}
	# The broken wall of a siege is a stretch of the defenders' own stronghold.
	var key := kind if kind != "wall" else "wall_" + _faction_of("defender")
	var rows: Array = _DRESS.OBSTACLES.get(key, [])
	if rows.is_empty():
		return {}
	var row: Dictionary = rows[absi(hash([c.x * 7 + c.y, kind])) % rows.size()]
	var tex := Art.tex("battle", String(row["id"]))
	if tex == null:
		return {}
	var sz := Vector2(_hex * wide, _hex * wide * float(tex.get_height()) / float(tex.get_width()))
	var foot: Array = row["foot"]
	var r := Rect2(at - Vector2(sz.x * float(foot[0]), sz.y * float(foot[1])), sz)
	# Mirrored copies on the far side of the field face the other way.
	var flip := c.x * 2 >= _cols
	return {"tex": tex, "rect": r, "fires": row["fires"], "flip": flip, "at": at}


## The part of a picture that is not clear, in its own pixels (all of it when the picture cannot be
## read back, as in a headless run). Asked once per picture.
static var _used := {}
static func _used_rect(tex: Texture2D) -> Rect2:
	var key := tex.resource_path
	if _used.has(key):
		return _used[key]
	var r := Rect2(Vector2.ZERO, tex.get_size())
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var u := img.get_used_rect()
		if u.size.x > 4 and u.size.y > 4:
			r = Rect2(u)
	_used[key] = r
	return r


## Wreckage and walls on the field: cut-outs of the paintings where there are some, else drawn
## with the stone of the battle's own ground. Fires in them flicker on the effects layer
## (_light_obstacles).
func _paint_obstacle(ci: Control, c: Vector2i, kind: String) -> void:
	var p := _cell_pos(c)
	var s := _hex
	var dressed := _dressed(c, kind)
	if not dressed.is_empty():
		var r: Rect2 = dressed["rect"]
		var at: Vector2 = dressed["at"]
		var blot := FxLayer.soft_tex()
		# A contact shadow, darkest right under it.
		ci.draw_texture_rect(blot, Rect2(at - Vector2(r.size.x * 0.56, s * 0.3), Vector2(r.size.x * 1.12, s * 0.62)), false, Color(0, 0, 0, 0.5))
		ci.draw_texture_rect(blot, Rect2(at - Vector2(r.size.x * 0.36, s * 0.16), Vector2(r.size.x * 0.72, s * 0.3)), false, Color(0, 0, 0, 0.55))
		var dr := r
		if dressed["flip"]:
			# A negative width mirrors the picture inside the rectangle that starts at the same
			# corner (the renderer flips it and takes the size's magnitude), so the corner stays.
			dr = Rect2(r.position, Vector2(-r.size.x, r.size.y))
		ci.draw_texture_rect(dressed["tex"], dr, false, Color(0.94, 0.9, 0.86))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c, kind])
	var soft := FxLayer.soft_tex()
	var edge := Color(0.05, 0.04, 0.03, 0.85)
	# Every obstacle sits in its own shadow.
	ci.draw_texture_rect(soft, Rect2(p + Vector2(-s * 0.95, -s * 0.35), Vector2(s * 1.9, s * 1.0)), false, Color(0, 0, 0, 0.6))
	match kind:
		"wall":
			var w := s * 1.5
			var top := p + Vector2(-w / 2.0, -s * 0.95)
			var body := Rect2(top, Vector2(w, s * 1.55))
			_fill_tex(ci, _rect_pts(body), "=", Color(0.72, 0.66, 0.6), 2.5)
			_fill_tex(ci, _rect_pts(Rect2(top, Vector2(w, s * 0.28))), "=", Color(0.9, 0.84, 0.76), 2.5)
			for i in 3:
				var merlon := Rect2(top + Vector2(w * (0.04 + 0.34 * i), -s * 0.2), Vector2(w * 0.24, s * 0.22))
				_fill_tex(ci, _rect_pts(merlon), "=", Color(0.9, 0.84, 0.76), 2.5)
				ci.draw_rect(merlon, edge, false, 1.2)
			for i in 3:
				var yy := top.y + s * (0.5 + 0.34 * i)
				ci.draw_line(Vector2(top.x, yy), Vector2(top.x + w, yy), Color(0, 0, 0, 0.4), 1.5)
			_vgrad(ci, Rect2(top + Vector2(0, s * 0.9), Vector2(w, s * 0.65)), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
			ci.draw_rect(body, edge, false, 1.5)
			ci.draw_circle(p + Vector2(0, -s * 0.2), s * 0.1, Color(1.0, 0.7, 0.3, 0.9))
		"crater":
			var rim_w := PackedVector2Array()
			for k in 20:
				var q := Vector2.from_angle(TAU * k / 20.0) * s * rng.randf_range(0.68, 0.78)
				rim_w.append(p + Vector2(q.x, q.y * 0.62))
			_fill_tex(ci, rim_w, "#", Color(0.85, 0.8, 0.74), 3.0)
			ci.draw_texture_rect(soft, Rect2(p + Vector2(-s * 0.62, -s * 0.36), Vector2(s * 1.24, s * 0.8)), false, Color(0.0, 0.0, 0.0, 0.95))
			ci.draw_texture_rect(soft, Rect2(p + Vector2(-s * 0.4, -s * 0.2), Vector2(s * 0.8, s * 0.5)), false, Color(0.0, 0.0, 0.0, 0.9))
			_outline(ci, rim_w, Color(0.8, 0.7, 0.5, 0.35), 1.2)
		"wreck":
			var body := PackedVector2Array([p + Vector2(-s * 0.7, s * 0.3), p + Vector2(-s * 0.55, -s * 0.25), p + Vector2(s * 0.2, -s * 0.45), p + Vector2(s * 0.7, -s * 0.1), p + Vector2(s * 0.62, s * 0.32)])
			_fill_tex(ci, body, "#", Color(0.62, 0.62, 0.66), 2.0)
			var hatch := PackedVector2Array([p + Vector2(-s * 0.45, -s * 0.2), p + Vector2(s * 0.2, -s * 0.38), p + Vector2(s * 0.5, -s * 0.1), p + Vector2(-s * 0.2, s * 0.06)])
			_fill_tex(ci, hatch, "=", Color(0.72, 0.7, 0.68), 1.5)
			_outline(ci, hatch, Color(0.05, 0.04, 0.03, 0.7), 1.2)
			_outline(ci, body, Color(0.75, 0.62, 0.4, 0.6), 1.5)
			ci.draw_line(p + Vector2(s * 0.1, -s * 0.42), p + Vector2(s * 0.75, -s * 0.8), Color(0.12, 0.11, 0.1), 5.0)
			ci.draw_line(p + Vector2(s * 0.1, -s * 0.42), p + Vector2(s * 0.75, -s * 0.8), Color(0.62, 0.55, 0.42, 0.7), 1.5)
			_vgrad(ci, Rect2(p + Vector2(-s * 0.7, s * 0.0), Vector2(s * 1.4, s * 0.32)), Color(0, 0, 0, 0), Color(0, 0, 0, 0.45))
			ci.draw_circle(p + Vector2(-s * 0.2, -s * 0.05), s * 0.08, Color(1.0, 0.7, 0.3, 0.95))
		"ruin":
			for i in 3:
				var x := p.x - s * 0.6 + i * s * 0.45
				var hgt := s * rng.randf_range(0.6, 1.25)
				var r := Rect2(Vector2(x, p.y + s * 0.35 - hgt), Vector2(s * 0.34, hgt))
				var pts := _rect_pts(r)
				pts[1] += Vector2(0, s * rng.randf_range(0.0, 0.25))   # broken tops
				_fill_tex(ci, pts, "r", Color(0.95, 0.9, 0.85), 2.0)
				_vgrad(ci, Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5)), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
				_outline(ci, pts, edge, 1.2)
				ci.draw_rect(Rect2(Vector2(x + s * 0.1, p.y + s * 0.35 - hgt * 0.7), Vector2(s * 0.12, s * 0.16)), Color(1.0, 0.62, 0.22, 0.75))
		"bones":
			for i in 7:
				var a := rng.randf() * TAU
				var q := p + Vector2(rng.randf_range(-s * 0.5, s * 0.5), rng.randf_range(-s * 0.25, s * 0.3))
				ci.draw_line(q, q + Vector2.from_angle(a) * s * 0.3, Color(0.05, 0.04, 0.03, 0.6), 4.0)
				ci.draw_line(q, q + Vector2.from_angle(a) * s * 0.3, Color(0.8, 0.76, 0.62, 0.9), 2.5)
			ci.draw_circle(p + Vector2(0, -s * 0.12), s * 0.17, Color(0.82, 0.78, 0.64))
			ci.draw_circle(p + Vector2(-s * 0.06, -s * 0.14), s * 0.04, Color(0.05, 0.04, 0.03))
			ci.draw_circle(p + Vector2(s * 0.06, -s * 0.14), s * 0.04, Color(0.05, 0.04, 0.03))
		_:
			var rocks: Array = []
			for i in 5:
				var q := p + Vector2(rng.randf_range(-s * 0.5, s * 0.5), rng.randf_range(-s * 0.3, s * 0.35))
				rocks.append([q, s * rng.randf_range(0.18, 0.36)])
			rocks.sort_custom(func(a, b): return a[0].y < b[0].y)
			for rk in rocks:
				var q: Vector2 = rk[0]
				var r: float = rk[1]
				# A boulder: dark flanks, and a lit top face set a little higher.
				var rock := PackedVector2Array()
				var face := PackedVector2Array()
				for k in 7:
					var d := Vector2.from_angle(TAU * k / 7.0 + rng.randf() * 0.5) * r * Vector2(1.0, 0.8) * rng.randf_range(0.75, 1.0)
					rock.append(q + d)
					face.append(q + d * 0.62 - Vector2(0, r * 0.38))
				_fill_tex(ci, rock, "#", Color(0.75, 0.7, 0.66), 1.6)
				_fill_tex(ci, face, "h", Color(1.0, 0.94, 0.86), 1.6)
				_vgrad(ci, Rect2(q - Vector2(r, -r * 0.1), Vector2(r * 2.0, r * 0.7)), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
				_outline(ci, rock, edge, 1.2)
				_outline(ci, face, Color(1.0, 0.9, 0.72, 0.3), 1.0)


## Fires that keep burning in the wreckage, on the effects layer.
func _light_obstacles() -> void:
	if _vfx == null:
		return
	_vfx.clear_spots()
	for c in _obstacles:
		var p := _cell_pos(c)
		var dressed := _dressed(c, String(_obstacles[c]))
		if not dressed.is_empty():
			var r: Rect2 = dressed["rect"]
			for f in dressed["fires"]:
				var fx: float = f[0]
				if dressed["flip"]:
					fx = 1.0 - fx
				_vfx.spot(r.position + Vector2(fx, float(f[1])) * r.size, Color(1.0, 0.55, 0.2), _hex * 0.4)
			continue
		match String(_obstacles[c]):
			"wall":
				_vfx.spot(p + Vector2(0, -_hex * 0.2), Color(1.0, 0.55, 0.18), _hex * 0.55)
			"wreck":
				_vfx.spot(p + Vector2(-_hex * 0.2, -_hex * 0.05), Color(1.0, 0.5, 0.15), _hex * 0.7)
			"crater":
				_vfx.spot(p + Vector2(0, _hex * 0.05), Color(1.0, 0.35, 0.1), _hex * 0.45)
			"ruin":
				_vfx.spot(p + Vector2(-_hex * 0.1, -_hex * 0.2), Color(1.0, 0.6, 0.22), _hex * 0.5)


## A vertical fade between two colours over a rectangle.
func _vgrad(ci: Control, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(_rect_pts(r), PackedColorArray([top, top, bottom, bottom]))


## The mark of a sworn enemy: a ring on the ground around its hex with four ticks
## pointing in, like the reticle of a bolter's sight.
func _paint_oath_mark(ci: Control, at: Vector2, alpha: float) -> void:
	var rx := _hex * 0.98
	var ry := rx * 0.62
	var pts := PackedVector2Array()
	for i in 37:
		var ang := TAU * i / 36.0
		pts.append(at + Vector2(cos(ang) * rx, sin(ang) * ry))
	ci.draw_polyline(pts, Color(0, 0, 0, 0.45 * alpha), 5.0, true)
	ci.draw_polyline(pts, Color(OATH_COLOR, alpha), 2.4, true)
	for i in 4:
		var ang := TAU * i / 4.0
		var dir := Vector2(cos(ang) * rx, sin(ang) * ry)
		ci.draw_line(at + dir * 0.72, at + dir * 1.16, Color(0, 0, 0, 0.45 * alpha), 5.0, true)
		ci.draw_line(at + dir * 0.72, at + dir * 1.16, Color(OATH_COLOR, alpha), 2.4, true)


## The same reticle small, over the sworn enemy's head, where its ranks do not hide it.
func _paint_oath_sign(ci: Control, at: Vector2, alpha: float) -> void:
	var r := maxf(9.0, _hex * 0.2)
	for pass_no in 2:
		var col := Color(0, 0, 0, 0.6 * alpha) if pass_no == 0 else Color(OATH_COLOR, alpha)
		var w := 5.0 if pass_no == 0 else 2.2
		ci.draw_arc(at, r, 0.0, TAU, 28, col, w, true)
		for i in 4:
			var dir := Vector2.RIGHT.rotated(TAU * i / 4.0)
			ci.draw_line(at + dir * r * 0.45, at + dir * r * 1.45, col, w, true)
	ci.draw_circle(at, 2.2, Color(OATH_COLOR, alpha))


## Chance for Glory (decision 0073): the Chaos Lord takes his chance; the words rise over
## him and a gilt ring lies under him until the round ends.
func _anim_glory(e: Dictionary) -> void:
	var t := _tok(e["side"], e["from"])
	if t == null or not t.alive:
		return
	_glory_keys[t.key] = true
	if _fast:
		return
	_float_text(t.pos + Vector2(0, -_hex * 1.6), "Chance for Glory!", GLORY_COLOR, maxf(0.45, _dt(1.0)), 20, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
	Audio.sfx("pw_cast_warp", -6.0)
	_vfx.aura(_chest(t), GLORY_COLOR, 1.2, _dt(0.9))
	_ground_fx.ground_ring(_foot(t), GLORY_COLOR, _hex * 1.3, _dt(0.6), 3.0)
	await _wait(0.7)


## Everything that changes from frame to frame: highlights, the planned order, the
## tokens (back rows first), then their count plates and health bars on top.
func _paint_units(ci: Control) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	# Chance for Glory (decision 0073): a gilt ring under the Chaos Lord while it is on.
	for key in _glory_keys:
		var gt: Tok = _toks.get(key)
		if gt == null or not gt.alive:
			continue
		var gp := _hex_points(gt.pos, 0.86)
		ci.draw_colored_polygon(gp, Color(GLORY_COLOR, 0.14 + 0.08 * pulse))
		gp.append(gp[0])
		ci.draw_polyline(gp, Color(GLORY_COLOR, 0.75 + 0.25 * pulse), 3.4, true)
	# The Waaagh! (decision 0070): a green ring under every stack it carries, on either side's turn.
	for key in _waaagh_keys:
		var wt: Tok = _toks.get(key)
		if wt == null or not wt.alive:
			continue
		var wp := _hex_points(wt.pos, 0.86)
		ci.draw_colored_polygon(wp, Color(WAAAGH_COLOR, 0.16 + 0.08 * pulse))
		wp.append(wp[0])
		ci.draw_polyline(wp, Color(WAAAGH_COLOR, 0.75 + 0.25 * pulse), 3.4, true)
	# The Oath of Moment (decision 0071): the sworn enemy stands in a parchment reticle.
	for key in _oath_keys:
		var ot: Tok = _toks.get(key)
		if ot == null or not ot.alive:
			continue
		_paint_oath_mark(ci, ot.pos, 0.7 + 0.3 * pulse)
	# Where the acting unit can go.
	if _awaiting and _casting == "":
		for c in _reach:
			ci.draw_colored_polygon(_hex_points(_cell_pos(c), 0.93), Color(REACH_COLOR, 0.13))
		if _layered != null:
			# The grid is faint on the painted land, so the move range draws its own lines.
			for c in _reach:
				var rim := _hex_points(_cell_pos(c), 0.93)
				rim.append(rim[0])
				ci.draw_polyline(rim, Color(REACH_COLOR, 0.38 + 0.12 * pulse), 1.3, true)
		# Teleport strike (decision 0067): a small cold mark on every hex beyond its walk
		# where the acting stack may appear.
		for c in _tele:
			if _reach.has(c):
				continue
			var tp := _cell_pos(c)
			var d := _hex * (0.1 + 0.015 * pulse)
			var mark := PackedVector2Array([tp + Vector2(0, -d), tp + Vector2(d, 0), tp + Vector2(0, d), tp + Vector2(-d, 0)])
			ci.draw_colored_polygon(mark, Color(TELE_COLOR, 0.3 + 0.15 * pulse))
			mark.append(mark[0])
			ci.draw_polyline(mark, Color(TELE_COLOR, 0.7), 1.2, true)
	# A gate (decision 0082): the same cold mark on every hex the picked stack may be set down on.
	if _awaiting and _casting != "" and _gating >= 0:
		for c in _gate:
			var gp := _cell_pos(c)
			var gd := _hex * (0.1 + 0.015 * pulse)
			var gmark := PackedVector2Array([gp + Vector2(0, -gd), gp + Vector2(gd, 0), gp + Vector2(0, gd), gp + Vector2(-gd, 0)])
			ci.draw_colored_polygon(gmark, Color(TELE_COLOR, 0.3 + 0.15 * pulse))
			gmark.append(gmark[0])
			ci.draw_polyline(gmark, Color(TELE_COLOR, 0.7), 1.2, true)
		var picked: Tok = _tok_of(tb.unit(_gating))
		if picked != null:
			var pr := _hex_points(picked.pos, 0.93)
			pr.append(pr[0])
			ci.draw_polyline(pr, Color(TELE_COLOR, 0.95), 3.0, true)
	# Enemies the acting unit can strike this turn.
	if _awaiting and tb != null and not tb.over:
		var u := tb.active()
		if not u.is_empty():
			if _casting != "":
				# Everyone the chosen power can be aimed at, friend or foe.
				for c in tb.power_targets(u, _casting):
					if not _in_field(c["cell"]) or (c["total_hp"] <= 0 and not tb.unit_at(c["cell"]).is_empty()):
						continue
					var cp := _hex_points(_cell_pos(c["cell"]), 0.93)
					cp.append(cp[0])
					ci.draw_polyline(cp, Color(PSY_COLOR if c["side"] != u["side"] else HEAL_COLOR, 0.45 + 0.3 * pulse), 2.5, true)
			else:
				var shoot := tb.can_shoot(u)
				var has_blast := _free_blast(u) != ""
				if shoot and not tb.has_trait(u, "long_range"):
					# The acting shooter's reach (decision 0060): a dashed line around the
					# hexes its weapon reaches at full strength from where it stands. Braced
					# guns that reach the whole field (decision 0068) have no such line.
					var edge := _reach_outline(u["cell"], tb.range_of(u))
					for i in range(0, edge.size(), 2):
						ci.draw_dashed_line(edge[i], edge[i + 1], Color(1.0, 0.9, 0.62, 0.6 + 0.15 * pulse), 2.0, 7.0)
				for f in tb.living(TacticalBattle.other(String(u["side"]))):
					var by_hand := shoot or not tb.melee_cells(u, f, _reach).is_empty() or not tb.fire_cells(u, f, _reach).is_empty()
					var blast: bool = has_blast and tb.sees(u["cell"], f["cell"])   # the blast needs a line of sight
					if by_hand or blast:
						var pts := _hex_points(_cell_pos(f["cell"]), 0.93)
						pts.append(pts[0])
						# An enemy beyond the weapon's reach, which no walk brings into it, is ringed faintly.
						var weak: bool = shoot and tb.range_mult(u, u["cell"], f) < 1.0 and tb.fire_cells(u, f, _reach).is_empty()
						ci.draw_polyline(pts, Color(UIKit.BAD if by_hand else PSY_COLOR, (0.2 if weak else 0.45) + 0.3 * pulse * (0.4 if weak else 1.0)), 1.5 if weak else 2.5, true)
				# The acting side's hero's aura (decision 0066): a gilt line around the hexes
				# where its troops fight harder, and a gilt ring under each stack inside it.
				var lord := tb.aura_hero(String(u["side"]))
				if not lord.is_empty() and tb.living(String(u["side"])).size() > 1:
					var ae := _aura_outline(lord["cell"], int(lord["aura"]["reach"]))
					# Gilt where its troops fight harder; blue where they are warded (decision 0071).
					var gilt := UIKit.GOLD.lightened(0.25) if int(lord["aura"].get("pct", 0)) > 0 else PSY_COLOR.lightened(0.2)
					for i in range(0, ae.size(), 2):
						ci.draw_line(ae[i], ae[i + 1], Color(gilt, 0.16 + 0.05 * pulse), 7.0, true)
						ci.draw_line(ae[i], ae[i + 1], Color(gilt, 0.7 + 0.15 * pulse), 2.5, true)
					for c in tb.living(String(u["side"])):
						if int(c.get("aura_pct", 0)) > 0 or int(c.get("aura_ward_pct", 0)) > 0:
							var ap := _hex_points(_cell_pos(c["cell"]), 0.82)
							ci.draw_colored_polygon(ap, Color(gilt, 0.07 + 0.03 * pulse))
							ap.append(ap[0])
							ci.draw_polyline(ap, Color(gilt, 0.55 + 0.15 * pulse), 2.0, true)
				if int(u.get("tend", 0)) > 0 and not bool(u.get("tended", false)):
					# The wounded a hero could tend from here (decision 0065).
					for c in tb.tend_targets(u, u["cell"]):
						var tp := _hex_points(_cell_pos(c["cell"]), 0.93)
						tp.append(tp[0])
						ci.draw_polyline(tp, Color(HEAL_COLOR, 0.4 + 0.3 * pulse), 2.5, true)
	# The acting unit's hex.
	var act: Tok = _toks.get(_active_key)
	if act != null and act.alive and not _ended:
		var pts := _hex_points(_cell_pos(act.cell), 0.95)
		ci.draw_colored_polygon(pts, Color(UIKit.GOLD, 0.12 + 0.1 * pulse))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(UIKit.GOLD, 0.7 + 0.3 * pulse), 3.0, true)
	# The hovered hex and the order a click would give.
	if _in_field(_hover) and not _ended:
		var hp := _hex_points(_cell_pos(_hover), 0.95)
		hp.append(hp[0])
		ci.draw_polyline(hp, Color(1, 0.95, 0.8, 0.8), 2.0, true)
	var kind := String(_plan.get("kind", ""))
	if _plan.has("blocker"):
		# The line of sight a tall obstacle cuts: a dashed line that stops at it, and its hex ringed.
		var cut := _cell_pos(_plan["blocker"])
		ci.draw_dashed_line(_cell_pos(_plan["sight_from"]), cut, Color(UIKit.BAD, 0.75), 2.5, 9.0)
		var ring := _hex_points(cut, 0.95)
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(UIKit.BAD, 0.85), 3.0, true)
	if kind == "gate_pick":
		var pick_tok: Tok = _tok_of(tb.unit(int(_plan["target"])))
		if pick_tok != null:
			ci.draw_arc(pick_tok.pos + Vector2(0, -_hex * 0.4), _hex * 0.46, 0.0, TAU, 24, Color(TELE_COLOR, 0.95), 2.5, true)
	if kind == "oath":
		# The Oath of Moment (decision 0071): the mark the enemy would carry.
		var sworn_tok: Tok = _tok_of(tb.unit(int(_plan["target"])))
		if sworn_tok != null:
			_paint_oath_mark(ci, sworn_tok.pos, 1.0)
	if kind == "teleport" and act != null and _in_field(_hover):
		# Teleport strike (decision 0067): no path is walked; the hex lights in cold blue.
		var land := _cell_pos(_hover)
		ci.draw_colored_polygon(_hex_points(land, 0.93), Color(TELE_COLOR, 0.22 + 0.08 * pulse))
		ci.draw_dashed_line(act.pos, land, Color(TELE_COLOR, 0.6), 2.0, 5.0)
		var lr := _hex_points(land, 0.93)
		lr.append(lr[0])
		ci.draw_polyline(lr, Color(TELE_COLOR, 0.9), 2.5, true)
	if kind in ["move", "attack", "shoot"]:
		var prev: Vector2 = act.pos if act != null else Vector2.ZERO
		for c in _plan.get("path", []):
			var q := _cell_pos(c)
			ci.draw_line(prev, q, Color(UIKit.GOLD, 0.55), 3.0, true)
			ci.draw_circle(q, 4.5, Color(UIKit.GOLD, 0.9))
			prev = q
		if kind == "attack":
			var from_p := _cell_pos(_plan["from"])
			var fp := _hex_points(from_p, 0.9)
			ci.draw_colored_polygon(fp, Color(UIKit.BAD, 0.22))
			var target: Tok = _tok_of(tb.unit(int(_plan["target"])))
			if target != null:
				_arrow(ci, from_p, target.pos, UIKit.BAD)
	if kind == "shoot" and act != null:
		var target: Tok = _tok_of(tb.unit(int(_plan["target"])))
		if target != null:
			# A unit that fires on the move shoots from the hex it walks to.
			var muzzle: Vector2 = _cell_pos(_plan["from"]) if _plan.has("from") else act.pos
			if _plan.has("from"):
				ci.draw_colored_polygon(_hex_points(muzzle, 0.9), Color(1.0, 0.82, 0.42, 0.2))
			ci.draw_dashed_line(muzzle + Vector2(0, -_hex * 0.4), target.pos + Vector2(0, -_hex * 0.4), Color(1.0, 0.82, 0.42, 0.75), 2.0, 9.0)
			ci.draw_arc(target.pos + Vector2(0, -_hex * 0.4), _hex * 0.42, 0.0, TAU, 24, Color(1.0, 0.82, 0.42, 0.9), 2.0, true)
	elif kind == "cast" and act != null:
		if _plan.has("cells"):
			# The ground an area, line or chain power would cover, and whom it would strike.
			for c in _plan["cells"]:
				if not _in_field(c):
					continue
				ci.draw_colored_polygon(_hex_points(_cell_pos(c), 0.9), Color(PSY_COLOR, 0.16 + 0.08 * pulse))
			for uid in _plan.get("hits", []):
				var hit: Tok = _tok_of(tb.unit(int(uid)))
				if hit != null:
					ci.draw_arc(hit.pos + Vector2(0, -_hex * 0.4), _hex * 0.42, 0.0, TAU, 24, Color(PSY_COLOR if hit.side != act.side else UIKit.BAD, 0.85), 2.0, true)
		var target: Tok = _tok_of(tb.unit(int(_plan["target"])))
		if target != null and _plan.has("to"):
			# A gate (decision 0082): the hex they are set down on lights in cold blue.
			var set_down := _cell_pos(_plan["to"])
			ci.draw_colored_polygon(_hex_points(set_down, 0.93), Color(TELE_COLOR, 0.22 + 0.08 * pulse))
			ci.draw_dashed_line(target.pos, set_down, Color(TELE_COLOR, 0.6), 2.0, 5.0)
			var sr := _hex_points(set_down, 0.93)
			sr.append(sr[0])
			ci.draw_polyline(sr, Color(TELE_COLOR, 0.9), 2.5, true)
		elif target != null:
			ci.draw_arc(target.pos + Vector2(0, -_hex * 0.4), _hex * 0.46, 0.0, TAU, 24, Color(PSY_COLOR if target.side != act.side else HEAL_COLOR, 0.95), 2.5, true)

	_paint_zones(ci, false)
	if _marks != null:
		_marks.paint_ground(ci)
	var list: Array = _toks.values()
	list.sort_custom(func(a, b): return a.pos.y + a.offset.y < b.pos.y + b.offset.y or (a.pos.y + a.offset.y == b.pos.y + b.offset.y and a.pos.x < b.pos.x))
	# The fallen lie where they fell, under everyone standing (decision 0052).
	for t in list:
		if t.rig != null:
			t.rig.draw_fallen(ci, _t, _speed * time_scale)
	for t in list:
		_paint_token(ci, t, t.key == _active_key and not _ended)
	if _marks != null:
		_marks.paint_marks(ci)
	_paint_zones(ci, true)   # smoke drifts over the troops in it, under their plates
	for t in list:
		_paint_plate(ci, t)
	# The Oath of Moment (decision 0071): a reticle over the sworn enemy, above its ranks.
	for key in _oath_keys:
		var st: Tok = _toks.get(key)
		if st != null and st.alive:
			_paint_oath_sign(ci, _head(st) + Vector2(0, -_hex * 0.3), 0.75 + 0.25 * sin(_t * 4.0))
	if (kind in ["shoot", "attack", "cast", "move", "teleport", "oath"] or _plan.has("blocker")) and _plan.has("text"):
		_paint_forecast(ci, String(_plan["text"]), kind, String(_plan.get("head", "")))


func _arrow(ci: Control, from: Vector2, to: Vector2, col: Color) -> void:
	var dir := (to - from).normalized()
	var tip := to - dir * _hex * 0.55
	var base := from + dir * _hex * 0.25
	ci.draw_line(base, tip, Color(col, 0.9), 4.0, true)
	var n := Vector2(-dir.y, dir.x)
	ci.draw_colored_polygon(PackedVector2Array([tip + dir * 12.0, tip + n * 8.0, tip - n * 8.0]), Color(col, 0.95))


func _card_size() -> Vector2:
	var w := _hex * 1.5
	return Vector2(w, w * 1.25)


## Where blows land and auras gather: the middle of the token's painting.
func _chest(t: Tok) -> Vector2:
	return t.pos + t.offset + Vector2(0, _hex * 0.56 - 6.0 - t.lift - _card_size().y * 0.5)


## Where the token stands on the ground.
func _foot(t: Tok) -> Vector2:
	return t.pos + t.offset + Vector2(0, _hex * 0.52)


## A token is its painting as a standing card: a shadow and a ring in its side's colour
## on the ground, the painting breathing and drifting a little in its frame, gold for a
## hero. A fallen stack chars from the foot up (burn), then fades.
func _paint_token(ci: Control, t: Tok, acting: bool) -> void:
	if t.alpha <= 0.01:
		return
	var cs := _card_size()
	var foot := _hex * 0.56
	var at := t.pos + t.offset
	var col := _side_color(t.side)
	var soft := FxLayer.soft_tex()
	var a := t.alpha
	# Shadow and ring stay on the ground while the figure lifts; a high jump shrinks the shadow.
	# A host's ring takes in its ranks (decision 0035).
	var ground_p := at + Vector2(0, foot - 4.0)
	var up := clampf(t.lift / (_hex * 1.3), 0.0, 1.0)
	var rx := cs.x * 0.56
	var squash := 0.34
	var fp := t.rig.footprint() if t.rig != null else Vector2.ZERO
	if fp.x > 0.0:
		rx = maxf(rx, (fp.x * 0.5 + 0.38) * _hex)
		var ry := (fp.y * 0.5 + 0.3) * _hex
		ground_p += Vector2(FigureRig.HOST_LEAN * t.face, -fp.y * 0.42) * _hex
		squash = clampf(ry / rx, 0.34, 0.62)
	var sw := rx / 0.56 * 0.8 * (1.0 - 0.37 * up)
	ci.draw_texture_rect(soft, Rect2(ground_p - Vector2(sw, sw * squash), Vector2(sw, sw * squash) * 2.0), false, Color(0, 0, 0, 0.75 * a * (1.0 - 0.4 * up)))
	if t.alive and t.honour >= 1:
		HeroHonours.draw_ring(ci, ground_p, rx, col, t.honour, _t, a)
	ci.draw_set_transform(ground_p, 0.0, Vector2(1.0, squash))
	if t.alive and t.honour < 1:
		ci.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 40, Color(col.darkened(0.2), 0.9 * a), 4.0, true)
		ci.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 40, Color(col.lightened(0.35), a), 1.5, true)
	if acting:
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		ci.draw_arc(Vector2.ZERO, rx * (1.21 + 0.07 * pulse) + (6.0 if t.honour >= 1 else 0.0), 0.0, TAU, 40, Color(UIKit.GOLD, (0.55 + 0.45 * pulse) * a), 3.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pivot := at + Vector2(0, foot - 6.0 - t.lift)
	if acting:
		# The one whose turn it is stands in a warm light.
		var g := maxf(cs.x * 1.05, rx * 1.5)
		var mid := pivot - Vector2(0, cs.y * 0.5)
		ci.draw_texture_rect(soft, Rect2(mid - Vector2(g, g * 1.15), Vector2(g, g * 1.15) * 2.0), false, Color(1.0, 0.72, 0.3, (0.2 + 0.06 * sin(_t * 4.0)) * a))
	if t.honour >= 2 and t.alive:
		HeroHonours.draw_aura(ci, pivot, _fig_height(t), t.aura, _t, a, false)

	if t.rig != null:
		_paint_figure(ci, t, pivot, acting)
		if t.honour >= 2 and t.alive:
			HeroHonours.draw_aura(ci, pivot, _fig_height(t), t.aura, _t, a, true)
		return
	var breath := 1.0 + (0.012 * sin(_t * 1.7 + t.phase) if t.alive else 0.0)
	var flip := -1.0 if t.side == "defender" else 1.0
	ci.draw_set_transform(pivot, t.tilt + t.lean, Vector2(flip * breath, breath))
	var rect := Rect2(Vector2(-cs.x / 2.0, -cs.y), cs)
	var grey := 1.0 if t.alive else 0.6
	ci.draw_rect(rect.grow(3.0), Color(0.02, 0.018, 0.015, 0.95 * a))
	if t.tex != null:
		# A living painting: the view drifts slowly over the canvas.
		var ts := t.tex.get_size()
		var z := 0.92
		var pan := Vector2(sin(_t * 0.31 + t.phase), cos(_t * 0.23 + t.phase * 1.3)) * ts * (1.0 - z) * 0.5
		ci.draw_texture_rect_region(t.tex, rect, Rect2(ts * (1.0 - z) / 2.0 + pan, ts * z), Color(grey, grey, grey, a))
	else:
		ci.draw_rect(rect, Color(0.12, 0.1, 0.08, a))
	# Darker toward the foot, so the count reads.
	_vgrad(ci, Rect2(rect.position + Vector2(0, rect.size.y * 0.58), Vector2(rect.size.x, rect.size.y * 0.42)), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5 * a))
	if t.burn > 0.0:
		var h := rect.size.y * t.burn
		var char_r := Rect2(Vector2(rect.position.x, rect.end.y - h), Vector2(rect.size.x, h))
		ci.draw_rect(char_r, Color(0.035, 0.025, 0.02, 0.94 * a))
		_vgrad(ci, Rect2(Vector2(rect.position.x, char_r.position.y - 9.0), Vector2(rect.size.x, 9.0)), Color(1.0, 0.45, 0.1, 0.0), Color(1.0, 0.6, 0.2, 0.95 * a))
	if t.flash > 0.01:
		ci.draw_rect(rect, Color(t.flash_col.lightened(0.3), t.flash * 0.8 * a))
	var frame := UIKit.GOLD if t.is_hero else col.lightened(0.15)
	if acting:
		frame = Color(1.0, 0.9, 0.6)
	ci.draw_rect(rect.grow(1.5), Color(frame, a), false, 2.5 if (t.is_hero or acting) else 1.8)
	if t.is_hero:
		ci.draw_rect(rect.grow(-3.5), Color(UIKit.GOLD, 0.5 * a), false, 1.0)
	_corners(ci, rect.grow(1.5), frame, a, t.is_hero)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if t.tex == null and t.alpha > 0.5:
		var font := UIKit.display_font()
		ci.draw_string(font, pivot + Vector2(-cs.x / 2.0, -cs.y * 0.45), t.name.substr(0, 2), HORIZONTAL_ALIGNMENT_CENTER, cs.x, 22, Color(UIKit.GOLD, 0.7))


## A battle model (pose sheets BM-*, decision 0018) or the figure cut out of its painting (decision
## 0020) standing on its hex, animated by its FigureRig from what the battle's animations set.
func _paint_figure(ci: Control, t: Tok, pivot: Vector2, acting: bool) -> void:
	var h := _fig_height(t)
	var max_w := _fig_max_w(t)
	var rim := Color(0.0, 0.0, 0.0, 0.5)
	if acting:
		rim = Color(UIKit.GOLD, 0.55 + 0.35 * sin(_t * 4.0))
	t.rig.draw(ci, t, pivot + Vector2(0, 6.0), h, max_w, _hex, _t, _speed * time_scale, rim)


## How tall a token's figure is drawn, and how wide it may be. A hero stands taller every five
## levels (HeroHonours).
func _fig_height(t: Tok) -> float:
	return _hex * (3.0 if t.big else 2.5) * ((1.12 * (1.0 + 0.06 * t.honour)) if t.is_hero else 1.0)


func _fig_max_w(t: Tok) -> float:
	return _hex * (3.2 if t.big else 2.6)


## The front figure's size as FigureRig draws it (a squad of three stands smaller, a wide picture
## is shrunk to fit its hex): where the turn marker floats above it.
func _fig_size(t: Tok) -> Vector2:
	return t.rig.lead_size(_fig_height(t), _fig_max_w(t))


## Brackets on a card's corners; studs on a hero's.
func _corners(ci: Control, r: Rect2, col: Color, a: float, hero: bool) -> void:
	var l := minf(r.size.x, r.size.y) * (0.22 if hero else 0.16)
	var w := 3.0 if hero else 2.2
	var c := Color(col.lightened(0.3), a)
	for k in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
		var q: Vector2 = k[0]
		var d: Vector2 = k[1]
		ci.draw_line(q, q + Vector2(d.x * l, 0), c, w)
		ci.draw_line(q, q + Vector2(0, d.y * l), c, w)
		if hero:
			ci.draw_circle(q, 3.2, Color(UIKit.GOLD.lightened(0.35), a))


## Count and health sit on top of every token, so a unit in the row below never hides them.
func _paint_plate(ci: Control, t: Tok) -> void:
	if not t.alive or t.alpha < 0.6:
		return
	var cs := _card_size()
	var foot := _hex * 0.56
	var at := t.pos + t.offset + Vector2(0, -t.lift)
	var font := UIKit.caps_font(0)  # numbers never in the display face: its 1 reads as I
	var col := _side_color(t.side)
	var bar := Rect2(at + Vector2(-cs.x / 2.0, foot - 5.0), Vector2(cs.x, 5.0))
	ci.draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.85))
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * t.hp_frac, bar.size.y)), col.lightened(0.25))
	var text := str(t.hp_now) if t.is_hero else str(t.count)
	var fs := 17
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# Beside the count, the sign of what the unit is for (UnitRole, decision 0058), in its side's colour.
	var sign_w := 19.0
	var plate := Rect2(at + Vector2(cs.x / 2.0 - tw - 9.0 - sign_w, foot - 30.0), Vector2(tw + 10.0 + sign_w, 22.0))
	if t.side == "defender":
		plate.position.x = at.x - cs.x / 2.0 - 1.0
	ci.draw_rect(plate, Color(0.05, 0.04, 0.035, 0.92))
	ci.draw_rect(plate, Color(UIKit.GOLD if t.is_hero else col.lightened(0.3), 0.9), false, 1.2)
	HeroHonours.draw_frame(ci, plate, t.honour, 0.9)
	var sign_r := Rect2(plate.position + Vector2(4.0, 4.0), Vector2(14.0, 14.0))
	ci.draw_rect(Rect2(plate.position + Vector2(1.0, 1.0), Vector2(sign_w + 1.0, plate.size.y - 2.0)), Color(col.darkened(0.45), 0.85))
	UnitRole.draw(ci, sign_r, UnitRole.of(t.unit_id, t.is_hero), UIKit.GOLD.lightened(0.2) if t.is_hero else col.lightened(0.55))
	ci.draw_string(font, plate.position + Vector2(5.0 + sign_w, 17.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.GOLD if t.is_hero else Color.WHITE)
	if t.defending:
		var icon := Art.icon("defense")
		var ir := Rect2(at + Vector2(-cs.x / 2.0 - 4.0 if t.side == "attacker" else cs.x / 2.0 - 18.0, foot - cs.y - 8.0), Vector2(22, 22))
		ci.draw_rect(ir.grow(1.0), Color(0.05, 0.04, 0.035, 0.9))
		if icon != null:
			ci.draw_texture_rect(icon, ir, false, UIKit.GOOD.lightened(0.2))
		else:
			ci.draw_rect(ir, UIKit.GOOD, false, 2.0)


## A small plate by the target saying what the order would do.
func _paint_forecast(ci: Control, text: String, kind: String, title := "") -> void:
	var font := UIKit.body_font()
	var lines := text.split("\n")
	var fs := 17
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var head := {"shoot": "Shoot", "attack": "Charge", "cast": "Power"}.get(kind, "") as String
	if title != "":
		head = title
	w = maxf(w, UIKit.display_font().get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	var size := Vector2(w + 20.0, 28.0 + lines.size() * 21.0)
	var at := _cell_pos(_hover) + Vector2(_hex * 0.95, -size.y / 2.0)
	if at.x + size.x > _view.x - SIDE_W - 6.0:
		at.x = _cell_pos(_hover).x - _hex * 0.95 - size.x
	at.x = maxf(at.x, SIDE_W + 6.0)   # never under the order list
	at.y = clampf(at.y, HEADER_H + 4.0, _view.y - BOTTOM_H - size.y - 4.0)
	ci.draw_rect(Rect2(at, size), Color(0.06, 0.05, 0.04, 0.94))
	ci.draw_rect(Rect2(at, size), Color(UIKit.GOLD, 0.8), false, 1.5)
	ci.draw_string(UIKit.display_font(), at + Vector2(10, 20), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UIKit.GOLD)
	var y := 42.0
	for i in lines.size():
		ci.draw_string(font, at + Vector2(10, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.PARCHMENT if i == 0 else UIKit.DIM.lightened(0.25))
		y += 21.0
