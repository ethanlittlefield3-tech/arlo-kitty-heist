class_name RobotPuppet
extends RefCounted
## Holds a robot's strings for the second a finishing move takes: its own code rests, its parts keep
## the pose they were caught in, and the move bends them from there. They stay real bodies.

const WHEELS: Array[String] = ["track", "wheel"]

var robot: Robot
## How the core stands off from where it was caught, in its own space.
var lean := Transform3D.IDENTITY

var _start := Transform3D.IDENTITY
var _rest: Dictionary[RobotPart, Transform3D] = {}
var _bend: Dictionary[RobotPart, Transform3D] = {}
var _stands: Dictionary[RobotPart, Transform3D] = {}    ## what it stands on -> its place on the core
var _drift := Vector3.ZERO
var _falls := 1.0


func take(r: Robot) -> void:
	robot = r
	_start = Transform3D(r.core.global_basis.orthonormalized(), r.core.global_position)
	_drift = r.core.linear_velocity
	for p in r.parts:
		if p.holder != null:
			_rest[p] = p.holder.global_transform.affine_inverse() * p.global_transform
			if p in _stands or WHEELS.any(func(w: String) -> bool: return String(p.id).contains(w)):
				_stands[p] = _start.affine_inverse() * p.global_transform
	r.set_physics_process(false)
	_falls = r.core.gravity_scale
	r.core.gravity_scale = 0.0


## Bends a part away from how it was held, in its own space. Unknown and lost parts are no matter.
func bend(part: RobotPart, by: Transform3D) -> void:
	if part != null and is_instance_valid(part):
		_bend[part] = by


## Holds a part in a place on its holder, however it was caught.
func pose(part: RobotPart, on_holder: Transform3D) -> void:
	bend(part, (_rest.get(part, part.rest) as Transform3D).affine_inverse() * on_holder)


## This part stays where it stands, however the body leans. Tracks and wheels do anyway. To be said
## before the strings are taken up.
func stands(part: RobotPart) -> void:
	if part != null:
		_stands[part] = Transform3D.IDENTITY


## Where the core stands now, by the strings (its body follows a step later).
func core() -> Transform3D:
	return _start * lean


## In place of the robot's own tick.
func step(dt: float) -> void:
	if not is_instance_valid(robot) or robot.dead:
		return
	# What speed it had when it was caught runs out quickly.
	_start.origin += _drift * dt
	_drift = _drift.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * dt))
	for p in robot.parts:
		p._sync()
	var c := robot.core
	c.goal = core()
	_drive(c, dt)
	for p in robot.parts:
		if p.holder != null and p.hold == RobotPart.Hold.SERVO:
			p.goal = _start * _stands[p] if p in _stands else p.holder.goal * _rest.get(p, p.rest) * _bend.get(p, Transform3D.IDENTITY)
			_drive(p, dt)
	robot.global_transform = Transform3D(c.global_basis.orthonormalized(), c.global_position)


## Gives a part the speed that brings it to its goal in the coming step.
func _drive(p: RobotPart, dt: float) -> void:
	p.sleeping = false
	var now := p.global_transform
	var com := p.center_of_mass
	p.linear_velocity = ((p.goal * com - now * com) / dt).limit_length(30.0)
	var q := (p.goal.basis.get_rotation_quaternion() * now.basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = -q
	var angle := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	p.angular_velocity = Vector3(q.x, q.y, q.z).normalized() * minf(angle / dt, 30.0) if angle > 0.0002 else Vector3.ZERO


## Its own code goes on where the hands let go.
func give_back() -> void:
	if not is_instance_valid(robot) or robot.is_physics_processing():
		return
	robot.set_physics_process(true)
	if is_instance_valid(robot.core):
		robot.core.gravity_scale = _falls
