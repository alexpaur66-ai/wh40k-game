class_name Prefs
extends RefCounted
## The player's settings on this PC (decision 0032), kept in user://settings.cfg beside the
## sound settings the Audio autoload keeps there: full screen or a window, how fast
## battles and marches play, hints and autosaves on or off, and which hints each player
## has seen, and whether the battle's great scenes play short (decision 0036). The settings panel
## (settings_panel.gd) changes them; apply() puts them to work.

const SECTION := "game"
## The speeds a battle can play at (the battlefield's Speed button cycles them too).
const BATTLE_SPEEDS := [1.0, 2.0, 4.0]
## How fast heroes march on the map, as a share of the usual pace.
const MARCH_SPEEDS := [1.0, 1.6, 2.5]
const MARCH_NAMES := ["Steady", "Brisk", "Forced march"]
const DEFAULTS := {
	"fullscreen": false,
	"battle_speed": 1.0,
	"march_speed": 1.0,
	"hints": true,
	"autosave": true,
	"hints_seen": {},
	"short_scenes": false,
	"host_style": "ranks",
}

## The settings file. Tests point it elsewhere.
static var path := "user://settings.cfg"
static var _cf: ConfigFile = null


static func _file() -> ConfigFile:
	if _cf == null:
		_cf = ConfigFile.new()
		_cf.load(path)
	return _cf


static func value(key: String) -> Variant:
	return _file().get_value(SECTION, key, DEFAULTS.get(key))


## Changes one setting and writes the file at once. The file is read again first, so the
## sound settings the Audio autoload wrote meanwhile are kept.
static func set_value(key: String, v: Variant) -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value(SECTION, key, v)
	cf.save(path)
	_cf = cf


static func fullscreen() -> bool:
	return bool(value("fullscreen"))


static func battle_speed() -> float:
	var v := float(value("battle_speed"))
	return v if BATTLE_SPEEDS.has(v) else 1.0


static func march_speed() -> float:
	return clampf(float(value("march_speed")), 0.5, 4.0)


static func hints_on() -> bool:
	return bool(value("hints"))


static func autosave_on() -> bool:
	return bool(value("autosave"))


## The great powers, a monster lord's entrance and a hero's fall play as a short cut (SetPieces),
## and the muster shot at twice the pace (tactical_scene._muster, decision 0035).
static func short_scenes() -> bool:
	return bool(value("short_scenes"))


## How a host of troops stands on the battlefield (FigureRig.HOST_STYLES, decision 0058).
static func host_style() -> String:
	var v := String(value("host_style"))
	return v if FigureRig.HOST_STYLES.has(v) else "ranks"


## Puts the settings to work: the window's mode, the battle and march speeds, how hosts stand.
static func apply(win: Window) -> void:
	TacticalScene.remembered_speed = battle_speed()
	FigureRig.host_style = host_style()
	MapView.march_scale = march_speed()
	if win == null or DisplayServer.get_name() == "headless":
		return
	var want := Window.MODE_FULLSCREEN if fullscreen() else Window.MODE_WINDOWED
	if win.mode != want and not (want == Window.MODE_FULLSCREEN and win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN):
		win.mode = want


static func set_fullscreen(on: bool, win: Window) -> void:
	set_value("fullscreen", on)
	apply(win)


# --- Hints ---------------------------------------------------------------------------

## The hints already shown to the player called `who` (a player's name, so each person
## at the PC sees each hint once, whatever game they play).
static func hints_seen(who: String) -> Array:
	var all: Dictionary = value("hints_seen")
	return all.get(who.strip_edges().to_lower(), [])


static func mark_hint_seen(who: String, hint_id: String) -> void:
	var all: Dictionary = (value("hints_seen") as Dictionary).duplicate(true)
	var key := who.strip_edges().to_lower()
	var seen: Array = all.get(key, [])
	if not seen.has(hint_id):
		seen.append(hint_id)
	all[key] = seen
	set_value("hints_seen", all)


## Every player sees every hint again.
static func reset_hints() -> void:
	set_value("hints_seen", {})
