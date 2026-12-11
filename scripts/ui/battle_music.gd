class_name BattleMusic
extends RefCounted
## Battle music that follows the fight (decision 0036). A battle opens on its faction's muster
## (a calmer stretch of the music), the clash takes over at the first blow, and the last stand
## comes in once either side is down to LAST_AT of its strength. A monster lord brings its own
## theme from its entrance until it falls. Before a great scene the music is held silent
## (hush) and comes back on the blow (release), in whatever state the fight is in by then.
##
## The tracks are cut from music the game already ships by tools/audio/cut_battle_music.py
## (tools/audio/battle_cuts.json): battle_<faction>_muster, battle_<faction> (the clash, as
## before), battle_<faction>_last and lord_<unit id>. A missing file falls back to the faction's
## battle track, then to the plain one, so a build without the cuts plays as it used to.
##
##   var m := BattleMusic.new()
##   m.start()                     # muster
##   m.blooded()                   # the first blow: clash
##   m.strength(0.8, 0.25)         # each side's share of its strength left: last stand
##   m.lord_enters("hive_tyrant") ... m.lord_falls()
##   m.hush() ... m.release(0.15)
##   m.stop()                      # the battle is over: the end screens take the music

## A side down to this share of its strength (by hit points) brings in the last stand.
const LAST_AT := 0.3
## Fades between states, seconds.
const STATE_FADE := 2.2
const LORD_FADE := 0.4

var faction := ""
var state := ""          # "", "muster", "clash", "last"
var lord := ""           # unit id of the living monster lord whose theme plays
var driving := false
var _hushed := false
var _blooded := false
var _last := false


## Which music id plays in `st` for `fac` with `lord_id` alive: the most fitting one shipped.
## `has` is a Callable(id) -> bool telling which ids exist (Audio.has_music in the game).
static func track_for(st: String, fac: String, lord_id: String, has: Callable) -> String:
	var want: Array = []
	if lord_id != "":
		want.append("lord_" + lord_id)
	if st == "muster" or st == "last":
		if fac != "":
			want.append("battle_%s_%s" % [fac, st])
		want.append("battle_" + st)
	if fac != "":
		want.append("battle_" + fac)
	want.append("battle")
	for id in want:
		if has.call(id):
			return String(id)
	return "battle"


## The state the fight is in, from what has happened: no blow yet is the muster, a side at
## LAST_AT of its strength or below is the last stand, anything else the clash.
static func state_for(blooded: bool, left: Array) -> String:
	if not blooded:
		return "muster"
	for f in left:
		if float(f) <= LAST_AT:
			return "last"
	return "clash"


func _init() -> void:
	faction = Audio.faction


## The battle opens: the muster plays (the battle's own track if this faction has none cut).
func start() -> void:
	driving = true
	_blooded = false
	_last = false
	state = "muster"
	_play(STATE_FADE * 0.6)


## The first blow has landed: the clash.
func blooded() -> void:
	if _blooded:
		return
	_blooded = true
	_restate()


## Each side's share of its strength still standing (0..1). Once the last stand has come it
## stays, even if a power raises the fallen: the music does not climb back down.
func strength(attacker: float, defender: float) -> void:
	if not _blooded and (attacker < 0.999 or defender < 0.999):
		_blooded = true
	if state_for(_blooded, [attacker, defender]) == "last":
		_last = true
	_restate()


func lord_enters(unit_id: String) -> void:
	lord = unit_id
	_play(LORD_FADE)


func lord_falls() -> void:
	if lord == "":
		return
	lord = ""
	_play(STATE_FADE * 0.5)


## Silence before a great scene: the music fades out and waits.
func hush(sec := 0.4) -> void:
	if not driving:
		return
	_hushed = true
	Audio.hush(sec)


## The music returns over `sec` (short: it slams back in on a blow), in the state the fight
## is in now.
func release(sec := 0.8) -> void:
	if not _hushed:
		return
	_hushed = false
	_play(0.05)
	Audio.unhush(sec)


## The battle is over: stop steering the music (the victory and defeat stings take it).
func stop() -> void:
	if _hushed:
		Audio.unhush(0.3)
	_hushed = false
	driving = false


func current_id() -> String:
	return track_for(state, faction, lord, Audio.has_music)


func _restate() -> void:
	var st := "last" if _last else ("clash" if _blooded else "muster")
	if st == state:
		return
	state = st
	_play(STATE_FADE)


func _play(fade: float) -> void:
	if not driving:
		return
	Audio.music(current_id(), fade)
