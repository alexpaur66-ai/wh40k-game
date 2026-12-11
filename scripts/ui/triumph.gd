class_name Triumph
extends Control
## Triumph and ruin (decision 0037): two short scenes played in a stronghold town, looks only.
##
##   - The triumph: when a war is won, before the victory and the war record, the victor's host
##     marches in at the gate of its stronghold and up the main road to the keep, in step, its
##     standards high, the garrison lining the road and cheering, the faction's craft crossing the
##     sky and the guns beyond the walls firing a salute. A herald reads who leads it and what the
##     war has seen (herald_lines()).
##   - The fall: when a stronghold is taken, its banners strain, tear loose and fall burning, and
##     the taker's are hoisted and unfurl, while the taker's hero and the head of their host march
##     in through the emptied streets. The side that lost it sees the same when the computer takes
##     it from them.
##
## Each is a TownScene (whose TownLife does the marching and the banners) under black bars like a
## film's, the camera easing towards the keep. A click, Space, Enter or Escape ends it; each
## also ends by itself (the fall once its banners fly, the triumph a while after the herald's last
## word). With no screen (the headless tests) each ends after a few frames.

signal finished

const SIZE := Vector2(1600, 900)
## The black bars (the top one holds the herald's title, and shades into the picture under his
## words), and the camera's slow push towards where the host halts.
const BAR_H := 78.0
const TOP_H := 92.0
const SHADE_H := 150.0
## The fall keeps the wall towers' banners clear of the top bar: a thinner bar with the title alone,
## its words in the bottom bar, and the town a little lower.
const FALL_TOP_H := 58.0
const FALL_DROP := 30.0
const PUSH := 1.2
const PIVOT := Vector2(800, 640)
## How long the fall lingers once the new banners fly, and the triumph after the herald's last
## word, before each ends by itself.
const FALL_HOLD := 1.8
const TRIUMPH_HOLD := 6.0
## At most this many of the army's stacks march behind the hero.
const MAX_RANKS := 6

## A person always sees these scenes. A script that drives the game (the UI tests, the fuzzers,
## the reports) skips them, so its clicks and frame counts stay as they were, unless it asks
## for them: tests/ui_triumph.gd and tools/dev/film_triumph.gd do.
static var wanted := false

var gs: GameState
var scene: TownScene
var _cam: Control
var _bars: Array = []
var _shade: TextureRect
var _herald: VBoxContainer
var _words: VBoxContainer    # where the lines go: under the title, or in the bottom bar for a fall
var _top_h := TOP_H
var _title: Label
var _lines: Array = []       # RichTextLabels, revealed one after another
var _button: Button
var _t := 0.0
var _cues: Array = []        # [seconds, Callable], played in turn
var _auto_end := -1.0        # the scene ends by itself at this time (-1: it waits for the person)
var _ended := false
var _headless := false


# --- What the scenes show (no screen needed) ------------------------------------------

## True when the scenes play: always in the game itself, and under a script only if it asked.
static func plays() -> bool:
	return wanted or Engine.get_main_loop().get_script() == null


## The faction whose banners a side flies: "neutral" for nobody (a neutral garrison).
static func flag_of(state: GameState, owner: int) -> String:
	if state == null or owner < 0 or owner >= state.data["players"].size():
		return "neutral"
	return String(state.player(owner)["faction"])


## The stronghold a victor's host marches through: the most built-up of its own faction's, else of
## any it holds, the oldest first among equals. {} when it holds none.
static func home_of(state: GameState, player_index: int) -> Dictionary:
	var best := {}
	var best_score := -1
	var own := String(state.player(player_index)["faction"])
	for t: Dictionary in state.towns_of(player_index):
		var score: int = t["buildings"].size() + (100 if String(t["faction"]) == own else 0)
		if score > best_score:
			best = t
			best_score = score
	return best


## The side whose triumph is shown: of the allies who won together (decision 0029), a person
## before a computer, `winner` first among equals, and one that holds a stronghold. Its hero,
## faction, stronghold and banners make one host (play-test T1: they were mixed between allies).
static func lead_of(state: GameState, winner: int) -> int:
	var winners: Array = state.data.get("winners", [winner])
	if not winners.has(winner):
		winners = [winner] + winners
	var best := winner
	var best_key := -1
	for i in winners:
		var key := (4 if not state.towns_of(int(i)).is_empty() else 0) + (2 if not AIPlayer.is_ai(state, int(i)) else 0) + (1 if int(i) == winner else 0)
		if key > best_key:
			best = int(i)
			best_key = key
	return best


## The hero who leads the triumph: the side's highest-level hero still standing (the most
## experienced among equals). null when none stands.
static func champion_of(state: GameState, side: int) -> Variant:
	var best = null
	var best_key := -1.0
	for h: Dictionary in state.heroes_of(side):
		if not h["alive"]:
			continue
		var key := float(h["level"]) * 1.0e7 + float(h["xp"])
		if key > best_key:
			best = h
			best_key = key
	return best


## The host's ranks from the front, as TownLife.parade takes them: the hero alone, then a rank
## for each stack of the hero's army, the strongest last (a machine marches alone in its rank).
## With no hero, the stronghold's garrison marches; with no garrison either, its first troops
## (unless `fill` is false: then the hero marches alone).
static func host_ranks(state: GameState, hero: Variant, town: Dictionary, faction := "", fill := true) -> Array:
	var ranks: Array = []
	var stacks: Array = []
	if hero != null:
		var cid := String(hero["class_id"])
		ranks.append({"id": "hero_" + cid, "cut": Art.hero_cutout_id(hero), "n": 1, "hero": true, "big": false})
		stacks = hero["army"]
	if stacks.is_empty() and not town.is_empty():
		stacks = town["garrison"]
	var units: Array = []
	for st: Dictionary in stacks:
		if int(st.get("count", 0)) > 0 and GameData.units.has(String(st["unit"])) and not units.has(String(st["unit"])):
			units.append(String(st["unit"]))
	if units.is_empty() and fill:
		var f := faction if faction != "" else String(town.get("faction", ""))
		for u in GameData.factions.get(f, {}).get("units", []).slice(0, 3):
			units.append(String(u))
	units.sort_custom(func(a, b): return int(GameData.units[a].get("tier", 1)) < int(GameData.units[b].get("tier", 1)))
	for u: String in units.slice(0, MAX_RANKS):
		var tier := int(GameData.units[u].get("tier", 1))
		var big := tier >= 4 or u in TownLife.NO_WALK
		ranks.append({"id": u, "cut": u, "n": 1 if big else (2 if tier >= 3 else 3), "hero": false, "big": big})
	return ranks


## The herald's words: [the title, then the lines read one after another]. Who leads the host and
## where (`lead`'s hero with its newest epithet, faction and stronghold), what the war has seen (the war record of every
## side that won), and the faction's cry (data/factions.json "triumph").
static func herald_lines(state: GameState, lead: int, hero: Variant, town: Dictionary) -> Array:
	var p: Dictionary = state.player(lead)
	var f := String(p["faction"])
	var fname := String(GameData.factions[f]["name"])
	var winners: Array = state.data.get("winners", [lead])
	if not winners.has(lead):
		winners = [lead]
	var names: Array = winners.map(func(i): return String(state.player(int(i))["name"]))
	var out: Array = ["The Triumph of %s" % GameState._and_list(names)]
	var place := String(town.get("name", "the stronghold"))
	if hero != null:
		# The name with the newest epithet from the hero's deeds (decision 0035), else the
		# advanced title when one is earned.
		var who := Epithets.titled(hero)
		if who == String(hero["name"]):
			var title := String(HeroStats.title(hero).get("name", ""))
			who += (", " + title if title != "" else "")
		out.append("%s, at level %d, leads the host of the %s through the %s." % [who, int(hero["level"]), fname, place])
	else:
		out.append("The host of the %s marches through the %s." % [fname, place])
	var deeds: Array = []
	var side := {}
	for i in winners:
		var own := WarRecord.side(state, int(i))
		for k in own:
			if typeof(own[k]) == TYPE_INT or typeof(own[k]) == TYPE_FLOAT:
				side[k] = int(side.get(k, 0)) + int(own[k])
	for key in [["battles_won", "won %d battle", "won %d battles"], ["foes_slain", "slew %d foe", "slew %d foes"],
			["strongholds_taken", "took %d stronghold", "took %d strongholds"], ["bosses_slain", "slew %d monster lord", "slew %d monster lords"],
			["lairs_purged", "purged %d lair", "purged %d lairs"], ["relics_found", "found %d relic", "found %d relics"]]:
		var n := int(side.get(key[0], 0))
		if n > 0:
			deeds.append(String(key[1] if n == 1 else key[2]) % n)
	var days := int(state.data.get("day", 1))
	var span := "In %d %s of war" % [days, "day" if days == 1 else "days"]
	if deeds.is_empty():
		out.append("%s the %s held the field." % [span, fname])
	else:
		out.append("%s they %s." % [span, GameState._and_list(deeds.slice(0, 4))])
	var cry := String(GameData.factions[f].get("triumph", ""))
	if cry != "":
		out.append(cry)
	return out


# --- Playing them on main's screen -----------------------------------------------------

## The victor's triumph in its stronghold. Returns when it has ended, with the black screen it
## ended on still up (the caller frees it once the next window is up, so the map does not flash
## between them: play-test T2); null when nothing was shown (the victors hold no stronghold).
static func play_triumph(main, state: GameState, winner: int) -> Control:
	if not plays():
		return null
	var lead := lead_of(state, winner)
	var town := home_of(state, lead)
	if town.is_empty():
		return null
	var hero = champion_of(state, lead)
	var tr := Triumph.new()
	tr.gs = state
	tr._open(town, flag_of(state, lead))
	var lines := herald_lines(state, lead, hero, town)
	var march: float = tr.scene.life.parade(host_ranks(state, hero, town, String(state.player(lead)["faction"])), flag_of(state, lead), true, true)
	tr._cue(0.0, tr._herald_title.bind(String(lines[0])))
	var at := 1.6
	var said := 0.0
	for i in range(1, lines.size()):
		var last := i == lines.size() - 1 and lines.size() > 3
		said = maxf(at, march + 0.4) if last else at
		tr._cue(said, tr._reveal.bind(String(lines[i]), last))
		at += 3.2
	var life := tr.scene.life
	tr._cue(1.2, life.flyover)
	tr._cue(2.0, life.salute)
	tr._cue(march * 0.55, life.salute)
	tr._cue(march + 0.3, func():
		life.salute()
		Audio.sfx("battle_horn", -4.0))
	tr._cue_steps(march)
	tr._cue(0.0, tr._push.bind(march + 1.0))
	# It ends by itself a while after the herald's last word, if nobody has ended it before.
	tr._auto_end = maxf(march, said) + TRIUMPH_HOLD
	return await _show(main, tr, true)


## A stronghold taken (a "Stronghold taken" message that says which, decision 0037): its banners
## come down and the taker's go up. `loser_view`: seen by the side that lost it.
static func play_fall(main, state: GameState, e: Dictionary, loser_view := false) -> void:
	if not plays():
		return
	var town = state.town_by_id(int(e["town_id"]))
	if town == null:
		return
	var taker := int(e.get("to", town["owner"]))
	var tr := Triumph.new()
	tr.gs = state
	tr._open(town, flag_of(state, int(e.get("from", -1))), true)
	tr._cue(0.0, tr._herald_title.bind("Stronghold lost" if loser_view else String(e.get("title", "Stronghold taken"))))
	tr._cue(0.6, tr._reveal.bind(String(e.get("text", "")), false))
	var life := tr.scene.life
	var length: float = life.fall(flag_of(state, int(e.get("from", -1))), flag_of(state, taker))
	# The taker's hero and the head of their host come in through the emptied streets.
	var hero = state.hero_at(town["pos"])
	if hero != null and int(hero["owner"]) == taker:
		var ranks := host_ranks(state, hero, {}, String(state.player(taker)["faction"]), false).slice(0, 3)
		life.parade(ranks, flag_of(state, taker), false)
		tr._cue_steps(minf(length, 5.0))
	else:
		life.parade([], flag_of(state, taker), false)
	tr._cue(0.0, tr._push.bind(length + FALL_HOLD, 1.05, Vector2(800, 130)))
	tr._auto_end = length + FALL_HOLD
	await _show(main, tr)


## Puts the scene over everything on main's screen and waits for it to end. With `keep`, the
## scene's black layer stays up and is returned for the caller to free; else null.
static func _show(main, tr: Triumph, keep := false) -> Control:
	main.modal_count += 1
	var center: CenterContainer = main._modal_layer(Color(0, 0, 0, 1), null)
	tr.set_meta("settled", true)   # no settling pop: it is a screen, not a window
	center.add_child(tr)
	await tr.finished
	var layer: Control = center.get_parent() if is_instance_valid(center) else null
	main.modal_count -= 1
	if keep and layer != null and is_instance_valid(layer):
		layer.remove_meta("modal")   # a black screen now, not a window
		return layer
	if layer != null and is_instance_valid(layer):
		layer.queue_free()
	return null


# --- The scene itself ------------------------------------------------------------------

func _open(town: Dictionary, flag: String, fall := false) -> void:
	theme = UIKit.theme()
	custom_minimum_size = SIZE
	size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_headless = DisplayServer.get_name() == "headless"
	_cam = Control.new()
	_cam.size = SIZE
	_cam.clip_contents = true
	_cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cam)
	scene = TownScene.new()
	scene.setup(String(town["faction"]), town["buildings"])
	scene.town_name = String(town["name"])
	scene.set_flag(flag)
	if gs != null:
		scene.set_day(int(gs.data.get("day", 1)))
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.pivot_offset = PIVOT
	if fall:
		scene.position.y = FALL_DROP
		_top_h = FALL_TOP_H
	_cam.add_child(scene)
	# Black bars, as in a film, sliding in; the top one shades into the picture under the words.
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 1)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.size = Vector2(SIZE.x, 0.0)
		bar.position = Vector2(0, 0 if top else SIZE.y)
		add_child(bar)
		_bars.append(bar)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.92))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 8
	gt.height = 64
	_shade = TextureRect.new()
	_shade.texture = gt
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.position = Vector2(0, TOP_H)
	_shade.size = Vector2(SIZE.x, SHADE_H)
	_shade.modulate.a = 0.0
	_shade.visible = not fall
	add_child(_shade)
	# The herald's words, over the top of the picture.
	_herald = UIKit.vbox(4)
	_herald.position = Vector2(140, 14)
	_herald.size = Vector2(SIZE.x - 280, 0)
	_herald.alignment = BoxContainer.ALIGNMENT_BEGIN
	_herald.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_herald)
	_words = _herald
	if fall:
		_herald.position.y = 8
		_words = UIKit.vbox(2)
		_words.position = Vector2(260, SIZE.y - BAR_H + 20)
		_words.size = Vector2(SIZE.x - 520, 0)
		_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_words)
	_button = UIKit.button("Continue", _end)
	UIKit.make_primary(_button)
	_button.position = Vector2(SIZE.x - 230, SIZE.y - BAR_H + 16)
	_button.custom_minimum_size = Vector2(190, 0)
	_button.modulate.a = 0.0
	add_child(_button)


func _ready() -> void:
	Hints.cover(self)   # a hint card waits until the scene is over
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bars[0], "size:y", _top_h, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_shade, "modulate:a", 1.0, 0.9)
	tw.tween_property(_bars[1], "size:y", BAR_H, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bars[1], "position:y", SIZE.y - BAR_H, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_button, "modulate:a", 1.0, 0.6).set_delay(1.0)
	_button.call_deferred("grab_focus")


## The camera eases in by `by` towards `pivot` over `sec` seconds.
func _push(sec: float, by := PUSH, pivot := PIVOT) -> void:
	scene.pivot_offset = pivot
	var tw := create_tween()
	tw.tween_property(scene, "scale", Vector2(by, by), maxf(1.0, sec)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _cue(at: float, what: Callable) -> void:
	_cues.append([at, what])
	_cues.sort_custom(func(a, b): return float(a[0]) < float(b[0]))


## The tramp of the host's feet while it marches.
func _cue_steps(until: float) -> void:
	var at := 0.3
	while at < until:
		_cue(at, func(): Audio.sfx("march", -7.0))
		at += 1.15


func _herald_title(text: String) -> void:
	_title = UIKit.outline(UIKit.title(text, 34 if _top_h >= TOP_H else 30), 7)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	_herald.add_child(_title)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_title, "modulate:a", 1.0, 0.8)


## The herald reads the next line, letter by letter; the last (`cry`) in gold.
func _reveal(text: String, cry: bool) -> void:
	if text == "" or _ended:
		return
	var col := UIKit.hex_color(UIKit.GOLD_HI if cry else UIKit.PARCHMENT)
	var r := UIKit.rich("[center][outline_size=6][outline_color=#000000d0][color=%s]%s[/color][/outline_color][/outline_size][/center]" % [col, text])
	r.add_theme_font_size_override("normal_font_size", 22 if cry else 20)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible_ratio = 0.0
	_words.add_child(r)
	_lines.append(r)
	var tw := create_tween()
	tw.tween_property(r, "visible_ratio", 1.0, clampf(text.length() / 55.0, 0.8, 2.4))


func _process(delta: float) -> void:
	_t += delta
	while not _cues.is_empty() and _t >= float(_cues[0][0]):
		var c: Callable = _cues.pop_front()[1]
		c.call()
	if _auto_end >= 0.0 and _t >= _auto_end:
		_end()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _t > 0.6:
		accept_event()
		_end()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_end()


func _end() -> void:
	if _ended:
		return
	_ended = true
	set_process(false)
	if _headless:
		finished.emit()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(0, 0, 0, 1), 0.45)
	await tw.finished
	finished.emit()
