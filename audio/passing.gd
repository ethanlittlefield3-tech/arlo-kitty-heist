class_name SfxPassing
extends Node
## What flies past your head is heard going by: a slab, a car, a robot that was thrown. Ten times a second it
## looks at the loose things round the ear, and what will pass close and fast in a moment gets its whoosh now,
## so that it is loudest when the thing is nearest. Nobody has to call anything.

const EVERY := 0.1
const REACH := 16.0               ## metres it looks
const CLOSE := 6.5                ## metres: what passes farther off is not heard
const FAST := 13.0                ## m/s
const LEAST := 45.0               ## kilograms
const PEAK := 0.22                ## seconds from the start of the sound to its loudest moment (studio/breaking.py: fly)
const AGAIN := 1.1                ## seconds until the same thing may be heard once more

var _next := 0.0
var _now := 0.0
var _heard := {}                  # instance id -> when


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _physics_process(dt: float) -> void:
	_now += dt
	_next -= dt
	if _next > 0.0:
		return
	_next = EVERY
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(Game.exo) or not Game.exo.is_inside_tree():
		return
	if _heard.size() > 60:
		_heard.clear()
	var ear := cam.global_position
	var mine := Phys.velocity_at(Game.exo, ear)
	for n in Phys.around(cam, ear, REACH, Layers.LOOSE, 24):
		var b := n as RigidBody3D
		if b == null or b.sleeping or b.freeze or b.mass < LEAST or b.linear_velocity.length_squared() < FAST * FAST:
			continue
		var soon := passes(b.global_position - ear, b.linear_velocity - mine)
		if soon < 0.0 or _now - float(_heard.get(b.get_instance_id(), -9.0)) < AGAIN:
			continue
		_heard[b.get_instance_id()] = _now
		Sfx.cue(&"fly_by", b, clampf(sqrt(b.mass / 500.0) * b.linear_velocity.length() / 26.0, 0.25, 4.0))


## Seconds until it is nearest, when that is close enough and just far enough away for the sound to begin; else -1.
static func passes(from_ear: Vector3, v: Vector3) -> float:
	var speed := v.length_squared()
	if speed < 4.0:
		return -1.0
	var t := -from_ear.dot(v) / speed
	if t < 0.06 or t > PEAK + EVERY or (from_ear + v * t).length() > CLOSE:
		return -1.0
	return t
