class_name SuitSounds
extends Node
## What the suit sounds like by itself: the wind when it flies, the servos as it swings round, the
## alarm when little hull is left, the pile that slides home. Everything it does (steps, hook,
## plate, blows) calls its own sound where it happens.

const WIND_FROM := 11.0          ## metres a second: a run is quiet
const WIND_FULL := 50.0
const TURN_FROM := 0.8           ## radians a second: aiming is quiet
const TURN_FULL := 7.0
const LOW := 0.28                ## hull, 0 to 1, where the alarm starts
const LOW_OFF := 0.4             ## and where it stops again
const HOME := 0.2                ## seconds before the pile is ready: that is when it slides home

var exo: Exo
var wind := 0.0
var servo := 0.0

var _loops := {}
var _yaw := 0.0
var _pitch := 0.0
var _low := false
var _home := false

func _ready() -> void:
	exo.repaired.connect(func() -> void: Fx.play(&"repair", exo.chest()))
	exo.respawned.connect(_again)

func _again() -> void:
	_yaw = exo.eye.yaw
	_pitch = exo.eye.pitch
	Fx.play(&"respawn", exo.chest())

func tick(dt: float) -> void:
	var on := exo.alive
	var fast := clampf(inverse_lerp(WIND_FROM, WIND_FULL, exo.velocity.length()), 0.0, 1.0) if on else 0.0
	wind = lerpf(wind, fast, 1.0 - exp(-(9.0 if fast > wind else 4.0) * dt))
	_run(&"wind", wind, exo.eye)

	var turn := Vector2(wrapf(exo.eye.yaw - _yaw, -PI, PI), exo.eye.pitch - _pitch).length() / dt
	_yaw = exo.eye.yaw
	_pitch = exo.eye.pitch
	var work := clampf(inverse_lerp(TURN_FROM, TURN_FULL, turn), 0.0, 1.0) if on else 0.0
	servo = lerpf(servo, work, 1.0 - exp(-(16.0 if work > servo else 8.0) * dt))
	_run(&"servo", servo, exo.hand_r)

	var left := exo.hull / exo.tune.hull
	_low = on and left < (LOW_OFF if _low else LOW)
	_run(&"hull_low", 1.0 if _low else 0.0, exo.eye)

	var pile := exo.pile
	if pile.state != PileDriver.State.BACK or not pile.ram:
		_home = false
	elif not _home and pile.back_time - pile.t <= HOME:
		_home = true
		Fx.play(&"driver_reload", exo.hand_r.global_position)

## Starts it when it is to be heard, stops it when it is not.
func _run(cue: StringName, level: float, on: Node3D) -> void:
	var l: Object = _loops.get(cue)
	if level < 0.015:
		if l != null:
			l.call(&"stop")
			_loops.erase(cue)
		return
	if l == null:
		l = Fx.loop(cue, on)
		_loops[cue] = l
	l.set(&"level", level)
