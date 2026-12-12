extends Node
## Music, ambience and sound effects (autoload "Audio").
##
## Files (all optional; a missing file is skipped silently, so the game runs with
## any subset, and the dummy audio driver in CI is fine):
##   res://assets/audio/music/<id>.ogg      looping tracks and one-off stings
##   res://assets/audio/ambience/<id>.ogg   beds that loop under the music
##   res://assets/audio/sfx/<id>_<nn>.wav   effect variants 01, 02, ... picked at random (or .ogg)
##   res://assets/audio/sfx/hit_ms.json     ms from file start to the audible hit
## tools/audio/make_audio.py makes all of them.
##
## Faction-aware ids. Playing a "map_<faction>" track sets `faction`. After that:
##   music("battle") plays battle_<faction> if it exists, music("town") plays
##   town_<faction>, sting("victory") plays victory_<faction>, and sfx("recruit"),
##   sfx("march") and sfx("battle_start") prefer <id>_<faction>. Pass the full id
##   to bypass this.
##
## A battle's music follows the fight (BattleMusic, decision 0036): it plays the ids it picks
## with music(id, fade), and hush()/unhush() hold the music silent around a great scene.
##
## Mix: Master (limiter) <- Music (ducks under SFX), Ambience, SFX, UI. Volumes per
## bus plus mute live in user://settings.cfg. M mutes; F10 opens the settings panel
## (settings_panel.gd: sound, screen and pace, hints, keys; open_settings() does the same,
## for a Settings button). The other settings in that file are Prefs'.

signal settings_changed

const SETTINGS := "user://settings.cfg"
const MUSIC_DIR := "res://assets/audio/music/"
const AMB_DIR := "res://assets/audio/ambience/"
const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DB := -4.0
const AMB_DB := -6.0
const DUCK_DB := MUSIC_DB - 14.0   # music level under a sting
const HUSH_DB := -60.0             # music held silent before a great scene
const FADE := 1.2
const RESUME_SEC := 600.0          # resume a track where it stopped if back within this
const MAX_SAME_SFX := 3            # at most this many copies of one effect at once
const SAME_SFX_GAP := 0.035        # and never two copies closer than this (seconds)
const HOVER_GAP := 0.06
const BUSES := ["Music", "Ambience", "SFX", "UI"]
const FACTIONED_SFX := ["recruit", "march", "battle_start"]
## Slider labels and defaults, in panel order.
const CHANNELS := [
	["master", "Master", 0.9],
	["music", "Music", 0.7],
	["ambience", "Ambience", 0.6],
	["sfx", "Effects", 0.8],
	["ui", "Interface", 0.7],
]

var faction := ""
var volumes := {}
var muted := false
## Read-only shortcuts kept for callers written against the first audio pass.
var music_volume: float:
	get:
		return get_volume("music")
var sfx_volume: float:
	get:
		return get_volume("sfx")

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _current_music := ""
var _current_amb := ""
var _resume := {}                  # track id -> [position, Time ticks when left]
var _sfx_pool: Array = []
var _sfx_cache := {}
var _last_played := {}             # sfx id -> Time ticks (ms)
var _hit_ms := {}
var _duck_tween: Tween
var _last_hover := 0
var _settings_layer: CanvasLayer
var _modal_owner: Node
var _fades := {}                   # player -> its running fade tween
const TOAST_TOP := 6.0            # over the middle of the top bar, where the day is written
var _toast: Label
var _toast_box: Control       # the small card the toast's words sit on
var _toast_tween: Tween
var _hushed := false               # the music is held silent (hush) until unhush()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for c in CHANNELS:
		volumes[c[0]] = c[2]
	_setup_buses()
	_music_a = _player("Music")
	_music_b = _player("Music")
	_amb_a = _player("Ambience")
	_amb_b = _player("Ambience")
	_sting = _player("Music")
	for i in 16:
		_sfx_pool.append(_player("SFX"))
	_load_hit_table()
	_load_settings()
	_apply_volumes()
	get_tree().node_added.connect(_on_node_added)


func _setup_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	# Music dips a few dB under battle effects (sidechain from the SFX bus).
	var mi := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mi) == 0:
		var duck := AudioEffectCompressor.new()
		duck.threshold = -22.0
		duck.ratio = 3.0
		duck.attack_us = 8000.0
		duck.release_ms = 450.0
		duck.gain = 0.0
		duck.sidechain = &"SFX"
		AudioServer.add_bus_effect(mi, duck)
	# A limiter on the master keeps a pile-up of explosions from clipping.
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- Music -------------------------------------------------------------------

## Resolves the faction-aware ids described at the top of the file.
func _music_id(id: String) -> String:
	if faction != "" and id in ["battle", "town", "victory"]:
		var f := "%s_%s" % [id, faction]
		if ResourceLoader.exists(MUSIC_DIR + f + ".ogg"):
			return f
	return id


## Cross-fades to a looping track (and its ambience bed) over `fade` seconds. Same id
## again does nothing. A track left less than RESUME_SEC ago resumes where it stopped.
## While the music is hushed the new track starts silent and unhush() brings it in.
func music(id: String, fade := FADE) -> void:
	if id.begins_with("map_"):
		faction = id.substr(4)
	id = _music_id(id)
	if id == _current_music:
		return
	var path := MUSIC_DIR + id + ".ogg"
	if not ResourceLoader.exists(path):
		return
	_remember_position()
	_current_music = id
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	var old := _music_a
	_music_a = _music_b
	_music_b = old
	_cancel_fade(_music_a)
	_music_a.stream = stream
	_music_a.volume_db = -40.0
	_music_a.play(_resume_from(id, stream))
	# A sting still sounding keeps the new track ducked until it ends.
	_kill_duck()
	var sting_left := _sting_left()
	if _hushed:
		_music_a.volume_db = HUSH_DB
		_fade(_music_a, HUSH_DB, 0.01)
	else:
		_fade(_music_a, DUCK_DB if sting_left > 0.0 else MUSIC_DB, fade)
	if _music_b.playing:
		_fade(_music_b, -50.0, fade, true)
	if sting_left > 0.0 and not _hushed:
		_duck_tween = create_tween()
		_duck_tween.tween_interval(maxf(FADE, sting_left - 1.0))
		_duck_tween.tween_property(_music_a, "volume_db", MUSIC_DB, 1.5)
	ambience(_ambience_for(id))


func current_music() -> String:
	return _current_music


func _ambience_for(id: String) -> String:
	if id.begins_with("map_"):
		return "amb_map"
	if id.begins_with("town"):
		return "amb_town"
	if id.begins_with("battle") or id.begins_with("lord_"):
		return "amb_battle"
	return ""


func _remember_position() -> void:
	if _current_music != "" and _music_a.playing:
		_resume[_current_music] = [_music_a.get_playback_position(), _now()]


func _resume_from(id: String, stream: AudioStream) -> float:
	if not _resume.has(id):
		return 0.0
	var r: Array = _resume[id]
	_resume.erase(id)
	if _now() - float(r[1]) > RESUME_SEC:
		return 0.0
	var len := stream.get_length()
	return fmod(float(r[0]), len) if len > 0.0 else 0.0


## Starts a fade on a player, first cancelling any fade still running on it, so a
## player reused within a fade (a quick stronghold visit) is never stopped or
## re-levelled later by the old tween.
func _fade(p: AudioStreamPlayer, to_db: float, sec: float, stop_after := false) -> void:
	_cancel_fade(p)
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, sec)
	if stop_after:
		tw.tween_callback(p.stop)
	_fades[p] = tw


func _cancel_fade(p: AudioStreamPlayer) -> void:
	var running: Variant = _fades.get(p)
	if running is Tween and running.is_valid():
		running.kill()
	_fades.erase(p)


func _kill_duck() -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null


## Seconds the current sting still has to play (0 if none).
func _sting_left() -> float:
	if not _sting.playing or _sting.stream == null:
		return 0.0
	return maxf(0.0, _sting.stream.get_length() - _sting.get_playback_position())


## True when a music file with this id is shipped.
func has_music(id: String) -> bool:
	return ResourceLoader.exists(MUSIC_DIR + id + ".ogg")


## The held breath before a great scene: the music fades to silence over `sec` and the
## ambience bed sinks low, until unhush(). Tracks started meanwhile wait silent.
func hush(sec := 0.4) -> void:
	_hushed = true
	_kill_duck()
	if _music_a.playing:
		_fade(_music_a, HUSH_DB, sec)
	if _current_amb != "" and _amb_a.playing:
		_fade(_amb_a, AMB_DB - 12.0, sec)


## Brings the music (whatever track is current by then) and the ambience back over `sec`:
## short for a track that slams in on a blow, longer for one that swells back.
func unhush(sec := 0.8) -> void:
	if not _hushed:
		return
	_hushed = false
	if _music_a.playing:
		_fade(_music_a, MUSIC_DB, sec)
	if _current_amb != "" and _amb_a.playing:
		_fade(_amb_a, AMB_DB, sec * 1.5)


func hushed() -> bool:
	return _hushed


func stop_music() -> void:
	_kill_duck()
	_hushed = false
	_remember_position()
	_current_music = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			_fade(p, -50.0, FADE, true)
	ambience("")


## Cross-fades the ambience bed ("" fades it out).
func ambience(id: String) -> void:
	if id == _current_amb:
		return
	_current_amb = id
	var old := _amb_a
	_amb_a = _amb_b
	_amb_b = old
	if _amb_b.playing:
		_fade(_amb_b, -50.0, FADE * 1.5, true)
	var path := AMB_DIR + id + ".ogg"
	if id == "" or not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_cancel_fade(_amb_a)
	if _amb_a.stream != stream or not _amb_a.playing:
		_amb_a.stream = stream
		_amb_a.volume_db = -40.0
		_amb_a.play(randf() * maxf(0.0, stream.get_length() - 1.0))
	_fade(_amb_a, AMB_DB, FADE * 1.5)


## A one-off music cue (level-up, victory). Ducks the looping track under it.
func sting(id: String) -> void:
	id = _music_id(id)
	var path := MUSIC_DIR + id + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = false
	_sting.stream = stream
	_sting.volume_db = MUSIC_DB + 2.0
	_sting.play()
	# Nothing to duck when the music was just stopped (handover, victory): its
	# fade-out must not be overridden. music() keeps a new track ducked instead.
	if _current_music == "":
		return
	var len := stream.get_length()
	_kill_duck()
	_cancel_fade(_music_a)
	if _current_amb != "":
		_cancel_fade(_amb_a)
	_duck_tween = create_tween().set_parallel(true)
	_duck_tween.tween_property(_music_a, "volume_db", DUCK_DB, 0.3)
	if _current_amb != "":
		_duck_tween.tween_property(_amb_a, "volume_db", AMB_DB - 10.0, 0.3)
	_duck_tween.chain().tween_interval(maxf(0.5, len - 1.0))
	_duck_tween.chain().tween_property(_music_a, "volume_db", MUSIC_DB, 1.5)
	if _current_amb != "":
		_duck_tween.parallel().tween_property(_amb_a, "volume_db", AMB_DB, 1.5)


# --- Sound effects -----------------------------------------------------------

func _variants(id: String) -> Array:
	if _sfx_cache.has(id):
		return _sfx_cache[id]
	var out: Array = []
	for n in range(1, 10):
		var p := SFX_DIR + "%s_%02d.wav" % [id, n]
		if not ResourceLoader.exists(p):
			p = SFX_DIR + "%s_%02d.ogg" % [id, n]   # small effects (the power sounds, decision 0048)
		if ResourceLoader.exists(p):
			out.append(load(p))
		else:
			break
	_sfx_cache[id] = out
	return out


func _sfx_id(id: String) -> String:
	if faction != "" and id in FACTIONED_SFX and has_sfx("%s_%s" % [id, faction]):
		return "%s_%s" % [id, faction]
	return id


func has_sfx(id: String) -> bool:
	return not _variants(id).is_empty()


## Seconds from the start of an effect to its audible hit (0 if unknown). A scene
## that wants the hit on a given frame starts the sound this much earlier.
func hit_delay(id: String) -> float:
	return float(_hit_ms.get(_sfx_id(id), 0)) / 1000.0


## Plays a sound effect. Returns false if there is no such sound, or it was
## dropped because too many copies are already playing.
func sfx(id: String, volume_db := 0.0, pitch_spread := 0.06) -> bool:
	id = _sfx_id(id)
	var v := _variants(id)
	if v.is_empty():
		return false
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -100000)) < int(SAME_SFX_GAP * 1000.0):
		return false
	var same := 0
	var p: AudioStreamPlayer = null
	for q in _sfx_pool:
		if q.playing and q.get_meta("sfx_id", "") == id:
			same += 1
		elif not q.playing and p == null:
			p = q
	if same >= MAX_SAME_SFX:
		return false
	if p == null:
		p = _sfx_pool[0]
		_sfx_pool.push_back(_sfx_pool.pop_front())
	_last_played[id] = now
	p.set_meta("sfx_id", id)
	p.bus = "UI" if id.begins_with("ui_") else "SFX"
	p.stream = v[randi() % v.size()]
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.volume_db = volume_db
	p.play()
	return true


## The sound for a map object the hero just visited or is about to fight.
func visit(obj: Variant) -> void:
	if not (obj is Dictionary) or not obj.has("type"):
		return
	var type := String(obj["type"])
	var objects: Dictionary = GameData.world.get("objects", {})
	if not objects.has(type):
		return
	var def: Dictionary = objects[type]
	match String(def.get("kind", "")):
		"site":
			sfx("capture")
		"shrine", "blessing", "font", "school":
			sfx("shrine")
		"cache", "camp", "trade", "watchtower":
			sfx("pickup")
		"lair":
			if "genestealer" in type:
				sfx("lair_genestealers")
			elif "necron" in type:
				sfx("lair_necrons")
			else:
				sfx("lair_zombies")


## A cue for a game message, picked by its title (Chaos gifts and Spawn).
func message_cue(title: String) -> void:
	match title:
		"Spawndom!":
			sting("spawn")
		"Gift of the Dark Gods":
			sfx("chaos_gift")


func _load_hit_table() -> void:
	var path := SFX_DIR + "hit_ms.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		_hit_ms = parsed


# --- Automatic hooks ---------------------------------------------------------

## Hover ticks on every button, and stronghold music while a stronghold screen is
## open, without the screens having to call anything.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.mouse_entered.connect(_on_hover.bind(node))
	elif _is_town_window(node):
		_on_town_opened.call_deferred(node)


func _on_hover(b: BaseButton) -> void:
	if b.disabled or not b.is_visible_in_tree():
		return
	var now := Time.get_ticks_msec()
	if now - _last_hover < int(HOVER_GAP * 1000.0):
		return
	_last_hover = now
	sfx("ui_hover", 0.0, 0.1)


func _is_town_window(node: Node) -> bool:
	var s: Variant = node.get_script()
	return s is Script and String(s.resource_path).ends_with("town_window.gd")


func _on_town_opened(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var back := _current_music
	var f := faction
	var t: Variant = node.get("town")
	if t is Dictionary and t.has("faction"):
		f = String(t["faction"])
	sfx("ui_open")
	if ResourceLoader.exists(MUSIC_DIR + "town_" + f + ".ogg"):
		music("town_" + f)
	node.tree_exiting.connect(_on_town_closed.bind(back), CONNECT_ONE_SHOT)


func _on_town_closed(back: String) -> void:
	sfx("ui_close")
	if back != "" and _current_music.begins_with("town"):
		music(back)


# --- Volume ------------------------------------------------------------------

func get_volume(channel: String) -> float:
	return float(volumes.get(channel, 1.0))


func set_volume(channel: String, v: float) -> void:
	volumes[channel] = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()
	settings_changed.emit()


## Kept for older callers: music and effects in one call.
func set_volumes(music_v: float, sfx_v: float) -> void:
	volumes["music"] = clampf(music_v, 0.0, 1.0)
	volumes["sfx"] = clampf(sfx_v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()
	settings_changed.emit()


func set_muted(m: bool) -> void:
	muted = m
	_apply_volumes()
	_save_settings()
	settings_changed.emit()


func toggle_mute() -> void:
	set_muted(not muted)
	_show_toast("Sound off  [M]" if muted else "Sound on")


func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


func _apply_volumes() -> void:
	AudioServer.set_bus_mute(0, muted)
	AudioServer.set_bus_volume_db(0, _db(get_volume("master")))
	for pair in [["Music", "music"], ["Ambience", "ambience"], ["SFX", "sfx"], ["UI", "ui"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, _db(get_volume(pair[1])))


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) != OK:
		return
	for c in CHANNELS:
		volumes[c[0]] = clampf(float(cf.get_value("audio", c[0], c[2])), 0.0, 1.0)
	muted = bool(cf.get_value("audio", "muted", false))


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	for c in CHANNELS:
		cf.set_value("audio", c[0], volumes[c[0]])
	cf.set_value("audio", "muted", muted)
	cf.save(SETTINGS)


# --- Settings panel and keys -------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_M and not k.ctrl_pressed and not k.alt_pressed:
		toggle_mute()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F10:
		open_settings()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F11:
		Prefs.set_fullscreen(not Prefs.fullscreen(), get_window())
		get_viewport().set_input_as_handled()


## Opens (or closes, if open) the sound settings panel over whatever is on screen.
func open_settings() -> void:
	if _settings_layer != null and is_instance_valid(_settings_layer):
		close_settings()
		return
	_settings_layer = CanvasLayer.new()
	_settings_layer.layer = 120
	add_child(_settings_layer)
	# Count as a modal for the main screen, so map shortcuts (E ends the turn) and
	# clicks behind the panel are ignored while it is open.
	_modal_owner = get_tree().current_scene
	if _modal_owner != null and "modal_count" in _modal_owner:
		_modal_owner.modal_count += 1
	else:
		_modal_owner = null
	var panel: Control = load("res://scripts/ui/settings_panel.gd").new()
	_settings_layer.add_child(panel)
	Hints.cover(panel)   # the hint card hides while the panel is open
	sfx("ui_open")


func close_settings() -> void:
	if _settings_layer != null and is_instance_valid(_settings_layer):
		_settings_layer.queue_free()
		sfx("ui_close")
		if _modal_owner != null and is_instance_valid(_modal_owner):
			_modal_owner.modal_count = maxi(0, int(_modal_owner.modal_count) - 1)
	_modal_owner = null
	_settings_layer = null


func settings_open() -> bool:
	return _settings_layer != null and is_instance_valid(_settings_layer)


## A short line in the top right corner that fades away ("Muted", "Saved").
func toast(text: String) -> void:
	_show_toast(text)


func _show_toast(text: String) -> void:
	if _toast == null or not is_instance_valid(_toast):
		var layer := CanvasLayer.new()
		layer.layer = 121
		add_child(layer)
		# On a small card in the game's own letters, over the middle of the top bar (the
		# day's line, the battle's name), where it hides no button, resource or window:
		# bare words in the corner sat over the top bar's buttons and resources and the
		# battle's names (play-test of 12 December, F27).
		var strip := HBoxContainer.new()
		strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		strip.offset_top = TOAST_TOP
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(strip)
		_toast_box = UIKit.card([22, 10, 22, 10])
		_toast_box.theme = UIKit.theme()
		_toast_box.custom_minimum_size = Vector2(400, 0)   # covers the whole day line, not half of it
		_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(_toast_box)
		_toast = UIKit.label("", 17, UIKit.PARCHMENT)
		_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_box.add_child(_toast)
	_toast.text = text
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()   # a new toast stays its full time, not the rest of the last one's
	_toast_box.modulate.a = 1.0
	_toast_tween = _toast_box.create_tween()
	_toast_tween.tween_interval(1.2)
	_toast_tween.tween_property(_toast_box, "modulate:a", 0.0, 0.6)
