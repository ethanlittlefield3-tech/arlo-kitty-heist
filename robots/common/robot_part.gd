class_name RobotPart
extends RigidBody3D
## One piece of a robot: an armour plate, a limb, a rotor, or the body itself.
##
## While it is attached it is a real rigid body that a servo holds in its place with a
## limited force. So ropes, the puck, the magnet, the wrecking ball and falling rubble all act
## on it as on any other body; the robot feels what was done to it (see `pull`), and a part
## that is pulled harder than it can hold tears off and becomes an ordinary loose thing.

## How it is held.
enum Hold {
	SERVO,  ## the common code keeps it at `goal` (set by the robot, or its `rest` on the `holder`)
	FREE,  ## nobody holds it: the robot's own code or a joint does
}

var robot: Robot
var id: StringName
var holder: RobotPart
## Its place on the holder.
var rest := Transform3D.IDENTITY
## Where it has to be when the coming physics step is over (world). Robots that animate set this
## in `_pose()`; otherwise it follows its holder.
var goal := Transform3D.IDENTITY
var hold := Hold.SERVO
## True once it has broken off.
var loose := false

# How much it takes. 100 is one good piledriver hit.
var hp := 100.0
var max_hp := 100.0
## Share of a hit that reaches the robot's own hull: 0 = a wall of steel, 1 = all of it.
var armor := 0.5
## The glowing spot: hits there count `weak_scale` times.
var weak := false:
	set(v):
		weak = v
		if not loose:
			collision_layer = Layers.ROBOTS | (Layers.WEAK if v else 0)
var weak_scale := 2.0
## Breaks off when its hp is gone.
var breaks := true

# How well it holds on.
const FASTEST_OFF := 26.0      ## m/s a part leaves its robot with, at most
var hold_accel := 500.0  ## m/s² the servo may use
var hold_spin := 600.0  ## rad/s²
var tear_force := INF  ## newtons from outside that rip it off, when they last `tear_time`
var tear_time := 0.1
var tear_dist := 1.5  ## metres out of its place that rip it off

# What a crash does to it.
var impact_min := 8.0  ## points: softer crashes only call `Robot._part_hit`
var impact_scale := 1.0
## Everything that touches it calls `Robot._part_hit` above this many N s. INF: contacts are off.
var touch_min := 400.0

## Force from outside on this part, newtons, smoothed over a few ticks. This is what a tether,
## the puck, a wrecking ball or a slab lying on it does to it.
var pull := Vector3.ZERO
## The same, as the speed it gained from outside in the last step (sharp: a blow shows here).
var knock := Vector3.ZERO

var _set_v := Vector3.ZERO
var _seen_v := Vector3.ZERO
var _late := Vector3.ZERO
var _goal_com := Vector3.ZERO
var _was_held := false
var _tear := 0.0
var _touched: Dictionary[int, float] = {}
var _hits: Array[Dictionary] = []


func _init() -> void:
	top_level = true
	collision_layer = Layers.ROBOTS
	collision_mask = Layers.ROBOT_MASK
	gravity_scale = 0.0
	can_sleep = false
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	set_meta(&"surface", &"robot")


# --- what the exo, the gadgets and the rubble call on whatever they touch --------------------


func take_hit(hit: Hit) -> float:
	if loose or robot == null or robot.dead:
		if hit.push > 0.0:
			# The push was meant for a whole robot: what lies about alone flies at 45 m/s at most.
			push(hit.dir * minf(hit.push, mass * 45.0), hit.at)
		return 0.0
	return robot._part_hurt(self, hit)


## A push in N s at a place in the world. Works the same attached and loose.
func push(impulse: Vector3, at := Vector3.INF) -> void:
	sleeping = false
	apply_impulse(impulse, Vector3.ZERO if at == Vector3.INF else at - global_position)
	_sync()


## The weight a pull has to move: the whole robot while this part is on it.
func push_mass() -> float:
	return mass if loose or robot == null else robot.mass_total


func velocity_at(at: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(at - global_transform * center_of_mass)


## How fast its robot's body carries it past that place. Its own servo and the swing of what hangs
## limp are a lot faster than that, and neither is a crash.
func carried_at(at: Vector3) -> Vector3:
	return velocity_at(at) if loose or robot == null else robot.carried_at(at)


## A Resonator is stuck to it: every tick, `power` 0..1.
func shake(at: Vector3, power: float, delta: float) -> void:
	if not loose and robot and not robot.dead:
		robot._shaken(self, at, power, delta)


func trip(at: Vector3, dir: Vector3, power: float) -> void:
	if not loose and robot and not robot.dead:
		robot.trip(at, dir, power)


func stun(seconds: float) -> void:
	if not loose and robot:
		robot.stun(seconds)


func hauled(on: bool) -> void:
	if not loose and robot:
		robot.hauled(on)


func douse() -> void:
	if not loose and robot:
		robot.douse()


func tethered(count: int) -> void:
	if not loose and robot:
		robot._tethered(self, count)


func caught_by_puck(on: bool) -> void:
	if not loose and robot:
		robot.caught_by_puck(on)


# --- for the robot's own code ----------------------------------------------------------------


## Tears it off. It keeps its speed, falls, and is a loose thing the gadgets can use.
func break_off(impulse := Vector3.ZERO) -> RigidBody3D:
	if loose:
		return self
	if robot:
		robot.part_broken.emit(self)
	loose = true
	hold = Hold.FREE
	gravity_scale = 1.0
	can_sleep = true
	linear_damp_mode = DAMP_MODE_COMBINE
	angular_damp_mode = DAMP_MODE_COMBINE
	contact_monitor = false
	set_glow(0.0)
	Wreck.adopt(self, &"robot")
	if robot:
		robot._lost(self)
	if impulse != Vector3.ZERO:
		apply_central_impulse(impulse)
		apply_torque_impulse(impulse.cross(Vector3.UP + Vector3(0.3, 0, 0.2)) * 0.4)
	# The blow that broke it was meant for tons: it tumbles away, it does not leave like a bullet.
	_sync()
	var with := robot.velocity() if robot else Vector3.ZERO
	linear_velocity = with + (linear_velocity - with).limit_length(FASTEST_OFF)
	angular_velocity = angular_velocity.limit_length(12.0)
	return self


## Puts it in its place at once, with the speed of whatever holds it.
func snap(to: Transform3D, v := Vector3.ZERO) -> void:
	global_transform = to
	goal = to
	linear_velocity = v
	angular_velocity = Vector3.ZERO
	_set_v = v
	_goal_com = to * center_of_mass
	_was_held = true
	reset_physics_interpolation()


## 0..1 (more is allowed for a flare) on every mesh of this part.
func set_glow(level: float) -> void:
	_uniform(self, &"glow", level)


func set_scorch(level: float) -> void:
	_uniform(self, &"scorch", level)


func set_flash(level: float) -> void:
	_uniform(self, &"flash", level)


func _uniform(n: Node, what: StringName, value: Variant) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.set_instance_shader_parameter(what, value)
		if not c is RobotPart:
			_uniform(c, what, value)


# --- called by Robot, in this order, each physics tick -------------------------------------


## The node's own copy of its speed is a step old: a knock someone gave it since then only the
## physics server knows. Without this, setting the speed would wipe that knock out.
func _sync() -> void:
	linear_velocity = PhysicsServer3D.body_get_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	angular_velocity = PhysicsServer3D.body_get_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)


## Reads what the world did to it in the last step.
func measure(dt: float) -> void:
	_sync()
	knock = linear_velocity - _set_v + _late if _was_held and hold == Hold.SERVO else Vector3.ZERO
	_late = Vector3.ZERO
	_seen_v = linear_velocity
	pull = pull.lerp(knock * mass / dt, 0.3)
	if _hits:
		for h in _hits:
			if is_instance_valid(h.other):
				robot.touched.emit(self, h.other, h.impulse, h.at, h.speed)
				robot._part_hit(self, h.other, h.impulse, h.at, h.speed)
			if loose:
				break
		_hits.clear()


## Moves it so that it is at `goal` when the coming step is over, as far as its servo can.
func follow(dt: float) -> void:
	if hold != Hold.SERVO:
		_was_held = false
		return
	_late = linear_velocity - _seen_v
	var com := center_of_mass
	var now := global_transform
	var goal_com := goal * com
	if not _was_held:
		_goal_com = goal_com
	var goal_v := (goal_com - _goal_com) / dt
	var err := _goal_com - now * com
	_goal_com = goal_com
	var d := err.length()
	var want := goal_v
	if d > 0.0001:
		want += err / d * minf(d / dt, sqrt(hold_accel * d))
	linear_velocity += (want - linear_velocity).limit_length(hold_accel * dt)

	var q := (goal.basis.get_rotation_quaternion() * now.basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = -q
	var angle := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	var turn := Vector3.ZERO
	if angle > 0.0002:
		turn = Vector3(q.x, q.y, q.z).normalized() * minf(angle / dt, 40.0)
	angular_velocity += (turn - angular_velocity).limit_length(hold_spin * dt)
	_set_v = linear_velocity
	_was_held = true

	_tear = _tear + dt if d > tear_dist or pull.length() > tear_force and not _lies_on_it() else maxf(_tear - dt, 0.0)
	if _tear > tear_time:
		robot._part_torn(self)


## A robot that is down lies on its own wheels and arms with all its weight. What presses a part
## against the robot does not tear it off, only what is left of the pull without that.
func _lies_on_it() -> bool:
	if not robot.is_down():
		return false
	var b := robot.core.global_basis
	var out := (_goal_com - robot.core.global_transform * robot.core.center_of_mass) * b
	var p := pull * b
	for i in 3:
		if p[i] * out[i] < 0.0 and absf(out[i]) > 0.25:
			p[i] = 0.0
	return p.length() < tear_force


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if loose or robot == null:
		return
	var n := state.get_contact_count()
	if n == 0:
		return
	var now := Time.get_ticks_msec() * 0.001 if not Game.headless else Engine.get_physics_frames() / 60.0
	for i in n:
		var other := state.get_contact_collider_object(i) as Node3D
		if other == null or (other is RobotPart and other.robot == robot):
			continue
		var normal := state.get_contact_local_normal(i)
		var speed := absf((state.get_contact_local_velocity_at_position(i) - state.get_contact_collider_velocity_at_position(i)).dot(normal))
		var at := state.get_contact_collider_position(i)
		if robot.flung and hold == Hold.SERVO:
			var theirs: Vector3 = (other as RobotPart).carried_at(at) if other is RobotPart else state.get_contact_collider_velocity_at_position(i)
			speed = minf(speed, absf((robot.carried_at(at) - theirs).dot(normal)))
		if speed < 0.6:
			continue
		var key := other.get_instance_id()
		if now - _touched.get(key, -1.0) < 0.12:
			continue
		var m := robot.mass_total
		var mo := Phys.mass(other)
		if mo < INF:
			m = m * mo / (m + mo)
		if m * speed < touch_min:
			continue
		_touched[key] = now
		_hits.append({
			other = other,
			impulse = m * speed,
			at = at,
			speed = speed,
		})
	if _touched.size() > 24:
		_touched.clear()
