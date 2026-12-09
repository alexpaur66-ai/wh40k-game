class_name StageCam
extends Node
## Moves a battlefield's stage as a camera would: a shake that grows with the blow ("trauma")
## and dies away smoothly, leaning along the blow and rolling a little, and a quick zoom
## toward a point (a heavy hit, a kill, a power going off) that eases back. The panels around the
## field are not on the stage, so they stay still.
##
##   var cam := StageCam.new()
##   cam.stage = stage_control
##   add_child(cam)
##   cam.shake(0.6, blow_dir)
##   cam.punch(impact_point, 0.05)

const MAX_OFFSET := 13.0       # pixels at full trauma
const MAX_ROLL := 0.011        # radians at full trauma
const DECAY := 1.7             # trauma lost each second
const FREQ := 26.0             # how fast the shake wanders

var stage: Control
## Speeds the camera up or slows it like the battle (2x speed sets 2).
var time_scale := 1.0
var _trauma := 0.0
var _lean := Vector2.ZERO
var _punches: Array = []       # {"at", "amount", "t", "dur"}
var _pivot := Vector2.ZERO
var _noise := FastNoiseLite.new()
var _t := 0.0


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()


## Adds a shake of `amount` (0..1; 1 is the heaviest blow). `dir` leans it along the blow.
func shake(amount: float, dir := Vector2.ZERO) -> void:
	_trauma = clampf(maxf(_trauma, amount) + amount * 0.25, 0.0, 1.0)
	if dir != Vector2.ZERO:
		_lean = dir.normalized()


## A quick zoom of `amount` (0.04 is 4 %) toward `at`, in and back out over `dur` seconds.
func punch(at: Vector2, amount := 0.04, dur := 0.4) -> void:
	if _punches.is_empty():
		_pivot = at
	_punches.append({"at": at, "amount": amount, "t": 0.0, "dur": dur})
	if _punches.size() > 4:
		_punches.pop_front()


## Puts the stage back at once.
func reset() -> void:
	_trauma = 0.0
	_punches.clear()
	if stage != null:
		stage.position = Vector2.ZERO
		stage.rotation = 0.0
		stage.scale = Vector2.ONE


func busy() -> bool:
	return _trauma > 0.0 or not _punches.is_empty()


func _process(delta: float) -> void:
	if stage == null or not busy():
		return
	var dt := delta * time_scale
	_t += dt
	_trauma = maxf(0.0, _trauma - DECAY * dt)
	var s := _trauma * _trauma
	var off := Vector2(_noise.get_noise_2d(_t * FREQ, 0.0), _noise.get_noise_2d(_t * FREQ, 50.0)) * MAX_OFFSET * s
	off += _lean * MAX_OFFSET * 0.5 * s
	var roll := _noise.get_noise_2d(_t * FREQ, 100.0) * MAX_ROLL * s
	var zoom := 0.0
	for p in _punches:
		p["t"] += dt
		var k: float = clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
		# in fast, out slowly
		var z := (1.0 - pow(1.0 - k / 0.18, 2.0)) if k < 0.18 else (1.0 - (k - 0.18) / 0.82) * (1.0 - (k - 0.18) / 0.82)
		zoom += float(p["amount"]) * z
		_pivot = _pivot.lerp(p["at"], minf(1.0, dt * 10.0))
	_punches = _punches.filter(func(p): return p["t"] < p["dur"])
	stage.pivot_offset = _pivot
	stage.scale = Vector2.ONE * (1.0 + minf(zoom, 0.12))
	stage.rotation = roll
	stage.position = off
	if not busy():
		reset()
