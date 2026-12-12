class_name ChapterCinematic
extends Control
## The chapter openings (decision 0051, grand idea T1 A): before a campaign chapter's card, a short
## film played by the game from the chapter's painting. Looks only; no rule reads it.
##
## Each opening is a few shots (data/cinematics.json). A shot is the painting under a camera that
## travels and leans: every pixel is shifted by how near it stands (a depth map per painting,
## assets/gen/cinematic/<art>_depth.webp from tools/art/make_cinematic_depth.py), so the figures in
## front slide against the land behind them and the sky hardly moves. Over it: mist that drifts and
## thickens with distance, fire and candle light that breathes, a procession's candles, light
## falling from the sun, ash, snow, embers or dust, lightning in the storm of chapter 6, black bars
## as in a film and a little grain. The words are the chapter's own, from the campaign's data: its
## number and name, its epigraph, then its situation sentence by sentence. A track the game ships
## plays under it from a chosen second.
##
## A click, Space, Enter or Escape ends it; it ends by itself after its last shot. "Short great
## scenes" (Prefs) keeps only the title shot. A script that drives the game (the UI tests, the
## fuzzers, the reports) skips it unless it sets `wanted`; with no screen it ends after a few frames.

signal finished

const DATA_PATH := "res://data/cinematics.json"
const DEPTH_DIR := "res://assets/gen/cinematic/"
## The dissolve between two shots; a shot's words come this long after it begins and are gone
## this long before it ends; how many words a second a caption is held for.
const FADE := 1.2
const TEXT_IN := 1.3
const TEXT_OUT := 1.7
const READ_WPS := 2.6
const CAPTION_GAP := 0.35
## The black bars, as a share of the height, and the camera's least zoom (room for the shift).
const BAR := 0.085
const MIN_ZOOM := 1.06
const MARGIN := 0.012
const OPEN_SEC := 1.0
const CLOSE_SEC := 1.1
const SKIP_SEC := 0.45
const NUMBERS := ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]

## A person always sees the openings. A script that drives the game skips them unless it asks
## (tests/ui_campaign.gd and tools/dev/film_cinematic.gd do).
static var wanted := false
static var _data: Dictionary = {}
static var _shader: Shader
static var _noise: Texture2D
static var _glow: GradientTexture2D

var index := 0
var short_cut := false
var plan: Array = []
var length := 0.0
var _t := 0.0
var _frames := 0
var _ended := false
var _headless := false
var _plates := {}          # shot number -> Plate
var _stage: Control        # the plates, under the motes
var _motes: Drift
var _words: Control        # the words of the shots
var _shown := {}           # "<shot>:<line>" -> the line's node, once it is up
var _bars: Array = []
var _veil: ColorRect       # black over everything: the opening's fade in and out
var _hint: Label
var _music: AudioStreamPlayer
var _hushed_audio := false
var _flash := 0.0
var _next_flash := -1.0
var _rng := RandomNumberGenerator.new()


# --- What an opening shows (no screen needed) -----------------------------------------------

## True when the openings play: always in the game itself, and under a script only if it asked.
static func plays() -> bool:
	return wanted or Engine.get_main_loop().get_script() == null


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			_data = parsed if parsed is Dictionary else {}
	return _data


static func chapter_id(i: int) -> String:
	Campaign.ensure_loaded()
	return String(Campaign.data["chapters"][i]["id"])


## The opening of chapter `i` as data/cinematics.json has it ({} when it has none).
static func spec(i: int) -> Dictionary:
	if i < 0 or i >= Campaign.chapter_count():
		return {}
	return data().get("chapters", {}).get(chapter_id(i), {})


static func has_opening(i: int) -> bool:
	return not spec(i).get("shots", []).is_empty()


## The painting a shot is made from: the chapter's own (screens/ch-<n>-<id>) or a named screen.
static func art_of(i: int, shot: Dictionary) -> String:
	var a := String(shot.get("art", "chapter"))
	return "ch-%d-%s" % [i + 1, chapter_id(i)] if a == "chapter" else a


## How each painting is dressed (light, mist, motes): data/cinematics.json "arts".
static func dress(art: String) -> Dictionary:
	return data().get("arts", {}).get(art, {})


## The chapter's own words, as the opening shows them: "Chapter One" and "Landfall", the epigraph
## and where it comes from, the situation, the world and the campaign's name.
static func words(i: int) -> Dictionary:
	Campaign.ensure_loaded()
	var ch: Dictionary = Campaign.data["chapters"][i]
	var sc: Dictionary = Campaign.texts.get("chapters", {}).get(String(ch["id"]), {})
	return {
		"number": "Chapter %s" % NUMBERS[i % NUMBERS.size()],
		"title": String(ch.get("title", "")),
		"epigraph": String(sc.get("epigraph", "")),
		"source": String(sc.get("epigraph_source", "")),
		"situation": String(sc.get("situation", "")),
		"world": String(Campaign.data.get("world", "")),
		"campaign": "The %s" % String(Campaign.data.get("title", "")),
	}


## A text cut into its sentences.
static func sentences(text: String) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("[^.!?]+[.!?]+[\"”’)]*")
	for m in re.search_all(text):
		var s := m.get_string().strip_edges()
		if s != "":
			out.append(s)
	var rest := re.sub(text, "", true).strip_edges()
	if rest != "":
		out.append(rest)
	return out


static func word_count(text: String) -> int:
	return text.split(" ", false).size()


## How long a caption of these words stays up.
static func read_time(text: String) -> float:
	return maxf(2.6, word_count(text) / READ_WPS + 1.0)


## Sentences shared out in order between `n` shots, about the same number of words in each.
static func share(all: Array, n: int) -> Array:
	var out: Array = []
	for k in n:
		out.append([])
	if n == 0:
		return out
	var total := 0
	for s in all:
		total += word_count(String(s))
	var done := 0
	for s in all:
		var wc := word_count(String(s))
		var k := mini(n - 1, int((done + wc * 0.5) / maxf(1.0, float(total)) * n))
		out[k].append(s)
		done += wc
	return out


## The opening of chapter `i` laid out in time: each shot with its painting ("art"), when it starts
## and how long it lasts (held longer when its words need it: "start", "sec"), and its words
## ("lines": {"kind": title, world, epigraph or caption, "text", "sub", "from", "to"}, in seconds
## from the shot's start). `short` keeps the shots marked "short".
static func make_plan(i: int, short := false) -> Array:
	var shots: Array = spec(i).get("shots", [])
	if short:
		shots = shots.filter(func(s): return bool(s.get("short", false)))
	var w := words(i)
	var told := 0
	for s in shots:
		if String(s.get("text", "")) == "situation":
			told += 1
	var parts := share(sentences(String(w["situation"])), told)
	var out: Array = []
	var t := 0.0
	var part := 0
	for s: Dictionary in shots:
		var shot := s.duplicate(true)
		shot["art"] = art_of(i, s)
		var sec := float(s.get("sec", 8.0))
		var lines: Array = []
		var at := TEXT_IN
		match String(s.get("text", "")):
			"title":
				lines.append({"kind": "title", "text": w["title"], "sub": w["number"], "from": at})
				at += 4.5
			"world":
				lines.append({"kind": "world", "text": w["world"], "sub": w["campaign"], "from": at})
				at += 3.5
			"epigraph":
				if String(w["epigraph"]) != "":
					lines.append({"kind": "epigraph", "text": w["epigraph"], "sub": w["source"], "from": at})
					at += read_time(String(w["epigraph"])) + 1.5
			"situation":
				for line in (parts[part] if part < parts.size() else []):
					var hold := read_time(String(line))
					lines.append({"kind": "caption", "text": line, "sub": "", "from": at, "to": at + hold})
					at += hold + CAPTION_GAP
				part += 1
		sec = maxf(sec, at + TEXT_OUT)
		for line: Dictionary in lines:
			if not line.has("to"):
				line["to"] = sec - TEXT_OUT
		shot["start"] = t
		shot["sec"] = sec
		shot["lines"] = lines
		out.append(shot)
		t += sec - FADE
	return out


static func length_of(p: Array) -> float:
	if p.is_empty():
		return 0.0
	return float(p[-1]["start"]) + float(p[-1]["sec"])


## Where the camera is in a shot `u` (0 to 1) of the way through: {"center", "zoom", "shift",
## "dolly"}. Eased at both ends, but never standing still.
static func camera(shot: Dictionary, u: float) -> Dictionary:
	u = clampf(u, 0.0, 1.0)
	var e := lerpf(u, u * u * (3.0 - 2.0 * u), 0.65)
	var a: Array = shot.get("from", [0.5, 0.5, MIN_ZOOM])
	var b: Array = shot.get("to", a)
	var tr: Array = shot.get("truck", [[0.0, 0.0], [0.0, 0.0]])
	var dl: Array = shot.get("dolly", [0.0, 0.0])
	return {
		"center": Vector2(lerpf(float(a[0]), float(b[0]), e), lerpf(float(a[1]), float(b[1]), e)),
		"zoom": maxf(MIN_ZOOM, lerpf(float(a[2]), float(b[2]), e)),
		"shift": Vector2(lerpf(float(tr[0][0]), float(tr[1][0]), e), lerpf(float(tr[0][1]), float(tr[1][1]), e)),
		"dolly": lerpf(float(dl[0]), float(dl[1]), e),
	}


## The part of the painting the camera sees, in fractions of it, for a screen of aspect `screen`
## (width over height) and a painting of aspect `art`: the view covers the screen, and keeps a
## margin inside the painting for the shift.
static func view_rect(center: Vector2, zoom: float, screen: float, art: float) -> Rect2:
	var vw := 1.0 / zoom
	var vh := vw * art / screen
	if vh > 1.0 / zoom:
		vh = 1.0 / zoom
		vw = vh * screen / art
	var cx := clampf(center.x, minf(0.5, vw * 0.5 + MARGIN), maxf(0.5, 1.0 - vw * 0.5 - MARGIN))
	var cy := clampf(center.y, minf(0.5, vh * 0.5 + MARGIN), maxf(0.5, 1.0 - vh * 0.5 - MARGIN))
	return Rect2(cx - vw * 0.5, cy - vh * 0.5, vw, vh)


# --- Playing it -----------------------------------------------------------------------------

## Plays the opening of chapter `i` over main's screen, if it has one and it plays. Returns once
## it has ended, with the black screen it ended on still up (the caller frees it once the next
## window is over it, so nothing flashes between them); null when nothing was played.
static func play(main, i: int) -> Control:
	if not plays() or not has_opening(i):
		return null
	var c := ChapterCinematic.new()
	c.index = i
	c.short_cut = Prefs.short_scenes()
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.set_meta("modal", true)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	layer.add_child(c)
	main.modal_count += 1
	main.overlay.add_child(layer)
	# The film takes the keys: a button under it (Watch the opening) would otherwise keep the
	# focus and eat Space and Enter, and Tab would walk the page behind the black.
	c.focus_mode = Control.FOCUS_ALL
	c.grab_focus()
	await c.finished
	main.modal_count -= 1
	if is_instance_valid(layer):
		layer.remove_meta("modal")   # a black screen now, not a window
		c.queue_free()
	return layer


## Frees the black screen play() returned, a moment after the next window has faded in over it.
static func lift(layer: Control, after := 0.6) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	if DisplayServer.get_name() == "headless":
		layer.queue_free()
		return
	layer.get_tree().create_timer(after).timeout.connect(func():
		if is_instance_valid(layer):
			layer.queue_free())


## Lets what is under the black screen play() returned come back out of it (watched from the
## campaign page), then frees it.
static func lift_slowly(layer: Control, sec := 0.8) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	if DisplayServer.get_name() == "headless":
		layer.queue_free()
		return
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, sec).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(layer.queue_free)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	theme = UIKit.theme()
	_headless = DisplayServer.get_name() == "headless"
	_rng.seed = 4000 + index
	plan = make_plan(index, short_cut)
	length = length_of(plan)
	var d := dress(String(plan[0]["art"])) if not plan.is_empty() else {}
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_motes = Drift.new()
	_motes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_motes)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0
		bar.anchor_bottom = 0.0 if top else 1.0
		add_child(bar)
		_bars.append(bar)
	_hint = UIKit.caps("Space or Esc to skip", 13, UIKit.DIM)
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -260
	_hint.offset_right = -28
	_hint.offset_top = -40
	_hint.offset_bottom = -14
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.modulate.a = 0.0
	add_child(_hint)
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	if plan.is_empty():
		_end.call_deferred(true)
		return
	_set_motes(d)
	_start_music()
	if Audio.current_music() != "" and not Audio.hushed():
		Audio.hush(0.8)
		_hushed_audio = true
	_step(0.0)


func _start_music() -> void:
	var m: Dictionary = spec(index).get("music", {})
	var path := Audio.MUSIC_DIR + String(m.get("id", "")) + ".ogg"
	if m.is_empty() or not ResourceLoader.exists(path):
		return
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.stream = load(path)
	_music.volume_db = -40.0
	add_child(_music)
	_music.play(float(m.get("from", 0.0)))
	create_tween().tween_property(_music, "volume_db", Audio.MUSIC_DB, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_motes(d: Dictionary) -> void:
	var m: Dictionary = d.get("motes", {})
	var kind := String(m.get("kind", ""))
	if kind == _motes.kind:
		return
	var wind: Array = m.get("wind", [0, 0])
	_motes.setup(kind, int(m.get("count", 0)), Vector2(float(wind[0]), float(wind[1])), _rng.randi())
	var light: Dictionary = d.get("lightning", {})
	_next_flash = _t + _rng.randf_range(1.5, 3.0) if not light.is_empty() else -1.0


func _process(delta: float) -> void:
	if _ended:
		return
	_t += delta
	_frames += 1
	_step(delta)
	if _headless and _frames > 3:
		_end(true)   # no screen: the code ran a few frames, nothing to watch
	elif _t >= length:
		_end(false)


## Puts everything where it is at time _t.
func _step(delta: float) -> void:
	var h := size.y
	for k in 2:
		var bar: ColorRect = _bars[k]
		var bh := h * BAR * clampf(_t / 0.9, 0.0, 1.0)
		if k == 0:
			bar.offset_bottom = bh
		else:
			bar.offset_top = -bh
	_veil.modulate.a = 1.0 - clampf(_t / OPEN_SEC, 0.0, 1.0) if _t < OPEN_SEC + 0.1 else _veil.modulate.a
	_hint.modulate.a = clampf((_t - 1.0) / 0.6, 0.0, 1.0) * clampf((6.0 - _t) / 0.8, 0.0, 1.0) * 0.8
	_lightning(delta)
	var top_shot := -1
	for n in plan.size():
		var shot: Dictionary = plan[n]
		var start := float(shot["start"])
		var sec := float(shot["sec"])
		var live := _t >= start - 0.01 and _t <= start + sec
		if live and not _plates.has(n):
			var fresh := Plate.new()
			fresh.setup(String(shot["art"]), dress(String(shot["art"])), _rng.randi())
			_stage.add_child(fresh)
			_plates[n] = fresh
		elif not live and _plates.has(n):
			_plates[n].queue_free()
			_plates.erase(n)
			continue
		if not live:
			continue
		top_shot = n
		var plate: Plate = _plates[n]
		var u := (_t - start) / sec
		# Each shot dissolves in over the one before it (the first from black).
		plate.modulate.a = 1.0 if n == 0 else clampf((_t - start) / FADE, 0.0, 1.0)
		plate.flash = _flash
		plate.place(camera(shot, u), _t, delta)
		_lines(n, shot)
	if top_shot >= 0:
		var d := dress(String(plan[top_shot]["art"]))
		_set_motes(d)
		_motes.pan = _plates[top_shot].pan if _plates.has(top_shot) else Vector2.ZERO


## The words of shot `n` come and go at their times.
func _lines(n: int, shot: Dictionary) -> void:
	var lines: Array = shot["lines"]
	var local := _t - float(shot["start"])
	for k in lines.size():
		var line: Dictionary = lines[k]
		var key := "%d:%d" % [n, k]
		if local >= float(line["from"]) and local < float(line["to"]) and not _shown.has(key):
			_shown[key] = _show_line(line, String(shot.get("at", "low")))
		elif local >= float(line["to"]) and _shown.has(key) and _shown[key] != null:
			var node: Control = _shown[key]
			_shown[key] = null
			if is_instance_valid(node):
				var tw := node.create_tween()
				tw.tween_property(node, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
				tw.tween_callback(node.queue_free)


## One line of words, placed `at` and fading up.
func _show_line(line: Dictionary, at: String) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.add_child(box)
	box.add_child(_shade(at))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(v)
	var bottom := 1.0 - BAR - 0.05
	match at:
		"left":
			_anchor(v, 0.06, 0.47, 0.5, 0.5, Control.GROW_DIRECTION_BOTH)
		"right":
			_anchor(v, 0.53, 0.94, 0.5, 0.5, Control.GROW_DIRECTION_BOTH)
		"high":
			_anchor(v, 0.12, 0.88, BAR + 0.06, BAR + 0.06, Control.GROW_DIRECTION_END)
		"center":
			_anchor(v, 0.15, 0.85, 0.5, 0.5, Control.GROW_DIRECTION_BOTH)
		_:
			_anchor(v, 0.12, 0.88, bottom, bottom, Control.GROW_DIRECTION_BEGIN)
	var kind := String(line["kind"])
	var align := HORIZONTAL_ALIGNMENT_CENTER
	var parts: Array = []
	match kind:
		"title", "world":
			var sub := UIKit.caps(String(line["sub"]), 22 if kind == "title" else 18, UIKit.GOLD)
			sub.horizontal_alignment = align
			UIKit.outline(sub, 6)
			v.add_child(sub)
			parts.append(sub)
			var rule := _rule()
			v.add_child(rule)
			parts.append(rule)
			var big := UIKit.title(String(line["text"]), 66 if kind == "title" else 58)
			big.horizontal_alignment = align
			big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UIKit.outline(big, 8)
			big.material = WindowArt.sweep_material(640.0, 6.0)
			v.add_child(big)
			parts.append(big)
		"epigraph":
			var q := Label.new()
			q.text = "“%s”" % String(line["text"])
			q.add_theme_font_override("font", _oblique())
			q.add_theme_font_size_override("font_size", 31)
			q.add_theme_color_override("font_color", UIKit.PARCHMENT)
			q.horizontal_alignment = align
			q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UIKit.outline(q, 7)
			v.add_child(q)
			parts.append(q)
			if String(line["sub"]) != "":
				var src := UIKit.caps(String(line["sub"]), 15, UIKit.GOLD)
				src.horizontal_alignment = align
				src.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				UIKit.outline(src, 5)
				v.add_child(src)
				parts.append(src)
		_:
			var c := UIKit.label(String(line["text"]), 25, UIKit.PARCHMENT)
			c.horizontal_alignment = align
			c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UIKit.outline(c, 7)
			v.add_child(c)
			parts.append(c)
	# The words rise into place one after another.
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for k in parts.size():
		var p: Control = parts[k]
		p.modulate.a = 0.0
		var pt := p.create_tween()
		pt.tween_interval(0.25 + 0.45 * k)
		pt.tween_property(p, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return box


static func _anchor(c: Control, left: float, right: float, top: float, bottom: float, grow: Control.GrowDirection) -> void:
	c.anchor_left = left
	c.anchor_right = right
	c.anchor_top = top
	c.anchor_bottom = bottom
	c.offset_left = 0
	c.offset_right = 0
	c.offset_top = 0
	c.offset_bottom = 0
	c.grow_vertical = grow


## A soft dark ground behind words, on the side where they stand.
func _shade(at: String) -> Control:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.36), Color(0, 0, 0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 64
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match at:
		"left":
			gt.fill_from = Vector2(0, 0)
			gt.fill_to = Vector2(1, 0)
			_anchor(r, 0.0, 0.6, 0.0, 1.0, Control.GROW_DIRECTION_BOTH)
		"right":
			gt.fill_from = Vector2(1, 0)
			gt.fill_to = Vector2(0, 0)
			_anchor(r, 0.4, 1.0, 0.0, 1.0, Control.GROW_DIRECTION_BOTH)
		"high":
			gt.fill_from = Vector2(0, 0)
			gt.fill_to = Vector2(0, 1)
			_anchor(r, 0.0, 1.0, 0.0, 0.5, Control.GROW_DIRECTION_BOTH)
		"center":
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			_anchor(r, 0.1, 0.9, 0.15, 0.85, Control.GROW_DIRECTION_BOTH)
		_:
			gt.fill_from = Vector2(0, 1)
			gt.fill_to = Vector2(0, 0)
			_anchor(r, 0.0, 1.0, 0.5, 1.0, Control.GROW_DIRECTION_BOTH)
	return r


## A thin gold line, bright in the middle, between a title's two lines.
func _rule() -> Control:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(UIKit.GOLD, 0.0), Color(UIKit.GOLD_HI, 0.95), Color(UIKit.GOLD, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 2
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = Vector2(420, 2)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The body font leaning, for the epigraph (the game ships no italic face).
static func _oblique() -> Font:
	var f := FontVariation.new()
	f.base_font = UIKit.body_font()
	f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	return f


## Lightning in the storm (chapter 6): now and then the sky flares twice, and thunder follows.
func _lightning(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 4.5)
	if _next_flash < 0.0 or _t < _next_flash:
		return
	var top: Dictionary = plan[0]
	for shot: Dictionary in plan:
		if _t >= float(shot["start"]):
			top = shot
	var light: Dictionary = dress(String(top["art"])).get("lightning", {})
	if light.is_empty():
		_next_flash = -1.0
		return
	var every: Array = light.get("every", [3.0, 6.0])
	_flash = 1.0
	var again := get_tree().create_timer(0.13)
	again.timeout.connect(func(): _flash = maxf(_flash, 0.65))
	var thunder := get_tree().create_timer(_rng.randf_range(0.5, 1.1))
	thunder.timeout.connect(func():
		if not _ended:
			Audio.sfx("explosion", -20.0, 0.2))
	_next_flash = _t + _rng.randf_range(float(every[0]), float(every[1]))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _t > 0.5:
		accept_event()
		_end(true)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		accept_event()
		_end(true)
	elif event is InputEventKey:
		# Holding the focus, the film hears the keys first: no key moves the focus to the page
		# behind it. Others (M, F10, F11) go on to whoever listens for them.
		for nav in ["ui_focus_next", "ui_focus_prev", "ui_up", "ui_down", "ui_left", "ui_right"]:
			if event.is_action(nav):
				accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_end(true)


## Ends the opening: quickly when skipped, else with a slow fade, the music going with it.
func _end(skipped: bool) -> void:
	if _ended:
		return
	_ended = true
	var sec := SKIP_SEC if skipped else CLOSE_SEC
	if _hushed_audio:
		Audio.unhush(1.5)
	if _headless:
		finished.emit()
		return
	if _music != null:
		var mt := create_tween()
		mt.tween_property(_music, "volume_db", -50.0, sec + 0.6)
	var tw := create_tween()
	tw.tween_property(_veil, "modulate:a", 1.0, sec).set_trans(Tween.TRANS_SINE)
	await tw.finished
	finished.emit()


# --- The pieces -----------------------------------------------------------------------------

static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = _SHADER
	return _shader


## A soft drifting noise for the mist (made once).
static func noise() -> Texture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 4
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.noise = n
		_noise = t
	return _noise


static func glow_tex() -> GradientTexture2D:
	if _glow == null:
		_glow = WindowArt.glow_texture(Color.WHITE)
	return _glow


## Every pixel of the painting is taken from where it stood before the camera moved, shifted by how
## near it is (the depth map): found by a few steps back from the screen. Then mist that is
## thicker far away, the painting's grade, the lightning's flare, a vignette and grain.
const _SHADER := """
shader_type canvas_item;
uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec4 view = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 shift = vec2(0.0);
uniform float dolly = 0.0;
uniform float focus = 0.3;
uniform float sat = 1.0;
uniform float contrast = 1.04;
uniform float bright = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 haze_color = vec3(0.5);
uniform float haze = 0.0;
uniform vec2 haze_drift = vec2(0.01, 0.0);
uniform float flash = 0.0;
uniform vec3 flash_color = vec3(0.8, 0.75, 1.0);
uniform float grain = 0.035;
uniform float vignette = 0.55;
uniform float t = 0.0;

float near_at(vec2 p) {
	return texture(depth_tex, clamp(p, vec2(0.001), vec2(0.999))).r;
}

void fragment() {
	vec2 q = view.xy + UV * view.zw;
	vec2 vc = view.xy + view.zw * 0.5;
	vec2 p = q;
	for (int i = 0; i < 5; i++) {
		float d = near_at(p);
		p = q - (d - focus) * (shift + dolly * (p - vc));
	}
	float d = near_at(p);
	vec4 c = texture(TEXTURE, clamp(p, vec2(0.0005), vec2(0.9995)));
	float n1 = texture(noise_tex, p * vec2(1.4, 2.2) + haze_drift * t).r;
	float n2 = texture(noise_tex, p * vec2(2.9, 3.7) - haze_drift * t * 1.6 + vec2(0.37, 0.11)).r;
	float h = haze * pow(1.0 - d, 1.6) * smoothstep(0.3, 0.8, n1 * 0.62 + n2 * 0.38);
	c.rgb = mix(c.rgb, haze_color, clamp(h, 0.0, 0.85));
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(l), c.rgb, sat);
	c.rgb = (c.rgb - 0.5) * contrast + 0.5;
	c.rgb *= bright * tint;
	c.rgb += flash * flash_color * (0.12 + 0.55 * l);
	vec2 v = (UV - 0.5) * vec2(1.0, 0.82);
	c.rgb *= 1.0 - vignette * smoothstep(0.32, 0.78, length(v));
	float g = fract(sin(dot(floor(UV * 900.0) + floor(t * 24.0) * 7.31, vec2(12.9898, 78.233))) * 43758.5453);
	c.rgb += (g - 0.5) * grain;
	COLOR = vec4(c.rgb, COLOR.a);   // COLOR.a carries the plate's fade (its modulate)
}
"""


## One painting under the camera: the painting itself (the shader), and over it its lights.
class Plate:
	extends Control
	var art := ""
	var focus := 0.3
	var flash := 0.0
	var pan := Vector2.ZERO        # how fast the view moves, in screen pixels a second
	var _rect: TextureRect
	var _mat: ShaderMaterial
	var _lights: Lights
	var _depth: Image
	var _aspect := 16.0 / 9.0
	var _view := Rect2(0, 0, 1, 1)
	var _shift := Vector2.ZERO
	var _dolly := 0.0
	var _last_view := Rect2()

	func setup(art_id: String, d: Dictionary, seed_value: int) -> void:
		art = art_id
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex := Art.tex("screens", art)
		_rect = TextureRect.new()
		_rect.texture = tex
		_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_rect)
		if tex != null:
			_aspect = float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		focus = float(d.get("focus", 0.3))
		_mat = ShaderMaterial.new()
		_mat.shader = ChapterCinematic.shader()
		_mat.set_shader_parameter("noise_tex", ChapterCinematic.noise())
		_mat.set_shader_parameter("focus", focus)
		var path := ChapterCinematic.DEPTH_DIR + art + "_depth.webp"
		if ResourceLoader.exists(path):
			var dt: Texture2D = load(path)
			_mat.set_shader_parameter("depth_tex", dt)
			_depth = dt.get_image()
			if _depth != null and _depth.is_empty():
				_depth = null
			if _depth != null and _depth.is_compressed():
				_depth.decompress()
		else:
			# No depth: the painting is flat, at the focus, and only the camera's path moves it.
			var flat := Image.create(2, 2, false, Image.FORMAT_L8)
			flat.fill(Color(focus, focus, focus))
			_mat.set_shader_parameter("depth_tex", ImageTexture.create_from_image(flat))
		var g: Dictionary = d.get("grade", {})
		_mat.set_shader_parameter("sat", float(g.get("sat", 1.0)))
		_mat.set_shader_parameter("contrast", float(g.get("contrast", 1.04)))
		_mat.set_shader_parameter("bright", float(g.get("bright", 1.0)))
		var tint: Array = g.get("tint", [1.0, 1.0, 1.0])
		_mat.set_shader_parameter("tint", Vector3(float(tint[0]), float(tint[1]), float(tint[2])))
		var hz: Dictionary = d.get("haze", {})
		_mat.set_shader_parameter("haze", float(hz.get("amount", 0.0)))
		var hc := Color(String(hz.get("color", "#808080")))
		_mat.set_shader_parameter("haze_color", Vector3(hc.r, hc.g, hc.b))
		var drift: Array = hz.get("drift", [0.01, 0.0])
		_mat.set_shader_parameter("haze_drift", Vector2(float(drift[0]), float(drift[1])))
		var light: Dictionary = d.get("lightning", {})
		var lc := Color(String(light.get("color", "#c8b0ff")))
		_mat.set_shader_parameter("flash_color", Vector3(lc.r, lc.g, lc.b))
		_rect.material = _mat
		_lights = Lights.new()
		_lights.plate = self
		_lights.setup(d, seed_value)
		add_child(_lights)

	## Moves the camera (ChapterCinematic.camera's dictionary) at time `t`.
	func place(cam: Dictionary, t: float, delta: float) -> void:
		var s := size if size.x > 0.0 else Vector2(1600, 900)
		_view = ChapterCinematic.view_rect(cam["center"], float(cam["zoom"]), s.x / s.y, _aspect)
		_shift = cam["shift"]
		_dolly = float(cam["dolly"])
		if delta > 0.0 and _last_view.size.x > 0.0:
			pan = (_last_view.position - _view.position) / _view.size * s / delta
		_last_view = _view
		_mat.set_shader_parameter("view", Vector4(_view.position.x, _view.position.y, _view.size.x, _view.size.y))
		_mat.set_shader_parameter("shift", _shift)
		_mat.set_shader_parameter("dolly", _dolly)
		_mat.set_shader_parameter("t", t)
		_mat.set_shader_parameter("flash", flash)
		_lights.t = t
		_lights.queue_redraw()

	## How near the painting is at `p` (fractions of it), 0 to 1.
	func near_at(p: Vector2) -> float:
		if _depth == null:
			return focus
		var x := clampi(int(p.x * _depth.get_width()), 0, _depth.get_width() - 1)
		var y := clampi(int(p.y * _depth.get_height()), 0, _depth.get_height() - 1)
		return _depth.get_pixel(x, y).r

	## Where a point of the painting (fractions of it), standing `near`, is on the screen now.
	func to_screen(p: Vector2, near := -1.0) -> Vector2:
		var d := near if near >= 0.0 else near_at(p)
		var vc := _view.get_center()
		var q := p + (d - focus) * (_shift + _dolly * (p - vc))
		return (q - _view.position) / _view.size * size

	## How many screen pixels a length of the painting (a fraction of its width) covers now.
	func to_pixels(r: float) -> float:
		return r / _view.size.x * size.x


## A painting's lights, drawn added to it: fires that breathe, candles that flicker, a pulse, a
## procession's candles, and light falling from the sun.
class Lights:
	extends Control
	var plate: Plate
	var t := 0.0
	var _glows: Array = []
	var _twinkles: Array = []
	var _shafts: Array = []

	func setup(d: Dictionary, seed_value: int) -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for g: Dictionary in d.get("glows", []):
			var at: Array = g["at"]
			var p := Vector2(float(at[0]), float(at[1]))
			_glows.append({"p": p, "near": -1.0, "r": float(g.get("r", 0.02)), "color": Color(String(g.get("color", "#ffb060"))),
				"kind": String(g.get("kind", "fire")), "a": float(g.get("a", 0.6)), "ph": rng.randf() * TAU})
		for tw: Dictionary in d.get("twinkles", []):
			var path: Array = tw["path"]
			var n := int(tw.get("n", 20))
			for k in n:
				var u := (k + rng.randf_range(-0.4, 0.4)) / maxf(1.0, float(n - 1))
				var p := _along(path, clampf(u, 0.0, 1.0)) + Vector2(rng.randf_range(-0.004, 0.004), rng.randf_range(-0.004, 0.004))
				_twinkles.append({"p": p, "near": -1.0, "r": float(tw.get("r", 0.004)) * rng.randf_range(0.7, 1.3),
					"color": Color(String(tw.get("color", "#ffc870"))), "ph": rng.randf() * TAU, "sp": rng.randf_range(2.0, 7.0)})
		for s: Dictionary in d.get("shafts", []):
			var at: Array = s["from"]
			_shafts.append({"p": Vector2(float(at[0]), float(at[1])), "dir": deg_to_rad(float(s.get("dir", 90.0))),
				"spread": deg_to_rad(float(s.get("spread", 24.0))), "len": float(s.get("len", 0.8)),
				"color": Color(String(s.get("color", "#ffd8a0"))), "a": float(s.get("a", 0.14))})

	static func _along(path: Array, u: float) -> Vector2:
		var pts: Array = []
		var total := 0.0
		for k in path.size():
			pts.append(Vector2(float(path[k][0]), float(path[k][1])))
			if k > 0:
				total += pts[k].distance_to(pts[k - 1])
		var want := u * total
		for k in range(1, pts.size()):
			var seg: float = pts[k].distance_to(pts[k - 1])
			if want <= seg or k == pts.size() - 1:
				return pts[k - 1].lerp(pts[k], clampf(want / maxf(seg, 0.0001), 0.0, 1.0))
			want -= seg
		return pts[0] if not pts.is_empty() else Vector2.ZERO

	static func _breath(kind: String, t: float, ph: float) -> float:
		match kind:
			"candle":
				return 0.78 + 0.1 * sin(t * 5.3 + ph) + 0.08 * sin(t * 13.1 + ph * 2.0) + 0.04 * sin(t * 23.0 + ph)
			"pulse":
				return 0.62 + 0.38 * (0.5 + 0.5 * sin(t * 1.7 + ph))
			"steady":
				return 0.92 + 0.08 * sin(t * 0.7 + ph)
			_:
				return 0.76 + 0.12 * sin(t * 1.3 + ph) + 0.07 * sin(t * 4.7 + ph) + 0.05 * sin(t * 11.0 + ph * 1.7)

	func _draw() -> void:
		if plate == null:
			return
		var tex := ChapterCinematic.glow_tex()
		for s: Dictionary in _shafts:
			_shaft(s)
		for g: Dictionary in _glows:
			if float(g["near"]) < 0.0:
				g["near"] = plate.near_at(g["p"])
			var at := plate.to_screen(g["p"], float(g["near"]))
			var r := plate.to_pixels(float(g["r"]))
			var f := _breath(String(g["kind"]), t, float(g["ph"]))
			var col: Color = g["color"]
			draw_texture_rect(tex, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, float(g["a"]) * f))
			# A hot core in a fire or a candle.
			if String(g["kind"]) != "steady":
				var core := r * 0.35
				draw_texture_rect(tex, Rect2(at - Vector2(core, core), Vector2(core, core) * 2.0), false, Color(col.lightened(0.4), float(g["a"]) * f * 0.6))
		for w: Dictionary in _twinkles:
			if float(w["near"]) < 0.0:
				w["near"] = plate.near_at(w["p"])
			var at := plate.to_screen(w["p"], float(w["near"]))
			# Only a breath of light over the painted flames, never a dot of its own.
			var r := maxf(2.0, plate.to_pixels(float(w["r"])))
			var f := 0.5 + 0.5 * sin(t * float(w["sp"]) + float(w["ph"]))
			var col: Color = w["color"]
			draw_texture_rect(tex, Rect2(at - Vector2(r, r) * 2.5, Vector2(r, r) * 5.0), false, Color(col, 0.2 * f))

	func _shaft(s: Dictionary) -> void:
		var top := plate.to_screen(s["p"], 0.02)
		var length := float(s["len"]) * size.y * 1.3
		var col: Color = s["color"]
		for k in 5:
			var sway := sin(t * (0.23 + k * 0.07) + k * 1.3) * 0.04
			var ang := float(s["dir"]) + (k - 2) * float(s["spread"]) * 0.22 + sway
			var w := length * tan(float(s["spread"]) * (0.18 + 0.05 * k))
			var foot := top + Vector2(cos(ang), sin(ang)) * length
			var side := Vector2(-sin(ang), cos(ang)) * w
			var a := float(s["a"]) * (0.6 + 0.4 * sin(t * (0.5 + k * 0.13) + k * 1.7)) / (1.0 + k * 0.3)
			var pts := PackedVector2Array([top - side * 0.06, top + side * 0.06, foot + side, foot - side])
			var cols := PackedColorArray([Color(col, a), Color(col, a), Color(col, 0.0), Color(col, 0.0)])
			draw_polygon(pts, cols)


## Ash, snow, embers or dust over the painting, in two depths: far motes small and slow, near ones
## larger, quicker and soft; both drift against the camera's pan, the near ones more.
class Drift:
	extends Control
	var kind := ""
	var pan := Vector2.ZERO
	var _p: Array = []
	var _wind := Vector2.ZERO
	var _rng := RandomNumberGenerator.new()

	func setup(k: String, count: int, wind: Vector2, seed_value: int) -> void:
		kind = k
		_wind = wind
		_rng.seed = seed_value
		_p.clear()
		for i in count:
			_p.append(_spawn(true))

	func _spawn(anywhere: bool) -> Dictionary:
		var s := size if size.x > 0.0 else Vector2(1600, 900)
		var near := _rng.randf() < 0.28
		var depth := _rng.randf_range(0.65, 1.0) if near else _rng.randf_range(0.15, 0.5)
		var v := _wind
		match kind:
			"ash":
				v += Vector2(_rng.randf_range(-10, 16), _rng.randf_range(16, 40))
			"snow":
				v += Vector2(_rng.randf_range(-8, 8), _rng.randf_range(26, 52))
			"embers":
				v += Vector2(_rng.randf_range(-12, 24), -_rng.randf_range(24, 70))
			_:
				v += Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-5, 5))
		v *= 0.45 + depth
		var p := Vector2(_rng.randf() * s.x, _rng.randf() * s.y)
		if not anywhere:
			# Back in from the side the wind blows from.
			if absf(v.x) > absf(v.y) * 1.2:
				p.x = -12.0 if v.x > 0.0 else s.x + 12.0
			else:
				p.y = -12.0 if v.y > 0.0 else s.y + 12.0
		return {"p": p, "v": v, "d": depth, "r": _rng.randf_range(0.8, 2.2) * (0.6 + depth * 1.4),
			"ph": _rng.randf() * TAU, "a": _rng.randf_range(0.35, 0.9)}

	func _process(delta: float) -> void:
		if _p.is_empty():
			return
		var s := size
		for i in _p.size():
			var e: Dictionary = _p[i]
			e["ph"] = float(e["ph"]) + delta * 2.0
			var sway := Vector2(sin(float(e["ph"])) * 10.0, 0.0)
			e["p"] = (e["p"] as Vector2) + (e["v"] + sway + pan * float(e["d"]) * 0.35) * delta
			var p: Vector2 = e["p"]
			if p.y > s.y + 16 or p.y < -16 or p.x > s.x + 16 or p.x < -16:
				_p[i] = _spawn(false)
		queue_redraw()

	func _draw() -> void:
		for e: Dictionary in _p:
			var p: Vector2 = e["p"]
			var r: float = e["r"]
			var a: float = e["a"]
			var d: float = e["d"]
			match kind:
				"embers":
					var fl := 0.55 + 0.45 * sin(float(e["ph"]) * 2.3)
					draw_circle(p, r * 3.4, Color(1.0, 0.42, 0.1, a * fl * 0.14))
					draw_circle(p, r, Color(1.0, 0.78, 0.38, a * fl))
				"snow":
					draw_circle(p, r * 1.8, Color(0.95, 0.95, 1.0, a * 0.12 * d))
					draw_circle(p, r * 0.8, Color(0.96, 0.96, 1.0, a * 0.8))
				"dust":
					var fl := 0.5 + 0.5 * sin(float(e["ph"]) * 0.8)
					draw_circle(p, r * 0.7, Color(1.0, 0.92, 0.75, a * 0.45 * fl))
				_:
					# A flake of ash: soft, a little longer than it is tall.
					draw_circle(p, r * 2.0, Color(0.6, 0.58, 0.56, a * 0.08))
					draw_circle(p - Vector2(r * 0.4, 0), r * 0.75, Color(0.76, 0.74, 0.72, a * 0.55))
					draw_circle(p + Vector2(r * 0.4, 0), r * 0.6, Color(0.76, 0.74, 0.72, a * 0.45))
