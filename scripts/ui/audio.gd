extends Node
## Music and sound effects (autoload "Audio").
##
## Files: res://assets/audio/music/<id>.ogg and res://assets/audio/sfx/<id>_<nn>.wav
## (nn = 01, 02, ... variants picked at random with a little pitch change). Missing
## files are skipped silently, so the game runs with any subset of sounds.
## Volumes live on the Music and SFX buses and are saved in user://settings.cfg.

const SETTINGS := "user://settings.cfg"
const MUSIC_DB := -4.0
const FADE := 1.2

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music := ""
var _sfx_pool: Array = []
var _sfx_cache := {}
var _sting: AudioStreamPlayer
var music_volume := 0.7
var sfx_volume := 0.8
var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	_music_a = _player("Music")
	_music_b = _player("Music")
	_sting = _player("Music")
	for i in 10:
		_sfx_pool.append(_player("SFX"))
	_load_settings()
	_apply_volumes()


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# --- Music -------------------------------------------------------------------

## Cross-fades to a looping track. Same id again does nothing.
func music(id: String) -> void:
	if id == _current_music:
		return
	var path := "res://assets/audio/music/%s.ogg" % id
	if not ResourceLoader.exists(path):
		return
	_current_music = id
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	var old := _music_a
	_music_a = _music_b
	_music_b = old
	_music_a.stream = stream
	_music_a.volume_db = -40.0
	_music_a.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_music_a, "volume_db", MUSIC_DB, FADE)
	if _music_b.playing:
		tw.tween_property(_music_b, "volume_db", -50.0, FADE)
		tw.chain().tween_callback(_music_b.stop)


func stop_music() -> void:
	_current_music = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -50.0, FADE)
			tw.tween_callback(p.stop)


## A short one-off music cue (level-up, victory). Ducks the looping track under it.
func sting(id: String) -> void:
	var path := "res://assets/audio/music/%s.ogg" % id
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = false
	_sting.stream = stream
	_sting.volume_db = MUSIC_DB + 2.0
	_sting.play()
	var len := stream.get_length()
	var tw := create_tween()
	tw.tween_property(_music_a, "volume_db", MUSIC_DB - 14.0, 0.3)
	tw.tween_interval(maxf(0.5, len - 1.0))
	tw.tween_property(_music_a, "volume_db", MUSIC_DB, 1.5)


# --- Sound effects -----------------------------------------------------------

func _variants(id: String) -> Array:
	if _sfx_cache.has(id):
		return _sfx_cache[id]
	var out: Array = []
	for n in range(1, 7):
		var p := "res://assets/audio/sfx/%s_%02d.wav" % [id, n]
		if ResourceLoader.exists(p):
			out.append(load(p))
		else:
			break
	_sfx_cache[id] = out
	return out


func has_sfx(id: String) -> bool:
	return not _variants(id).is_empty()


## Plays a sound effect. Returns false if there is no such sound.
func sfx(id: String, volume_db := 0.0, pitch_spread := 0.06) -> bool:
	var v := _variants(id)
	if v.is_empty():
		return false
	var p: AudioStreamPlayer = null
	for q in _sfx_pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = _sfx_pool[0]
		_sfx_pool.push_back(_sfx_pool.pop_front())
	p.stream = v[randi() % v.size()]
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.volume_db = volume_db
	p.play()
	return true


# --- Volume ------------------------------------------------------------------

func set_volumes(music_v: float, sfx_v: float) -> void:
	music_volume = clampf(music_v, 0.0, 1.0)
	sfx_volume = clampf(sfx_v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func toggle_mute() -> void:
	muted = not muted
	_apply_volumes()
	_save_settings()


func _apply_volumes() -> void:
	AudioServer.set_bus_mute(0, muted)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sfx_volume, 0.0001)))


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		music_volume = float(cf.get_value("audio", "music", music_volume))
		sfx_volume = float(cf.get_value("audio", "sfx", sfx_volume))
		muted = bool(cf.get_value("audio", "muted", false))


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("audio", "muted", muted)
	cf.save(SETTINGS)
