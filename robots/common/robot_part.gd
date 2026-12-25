class_name RobotPart
extends RigidBody3D
## One piece of a robot: an armour plate, a limb, a rotor, or the body itself.
##
## While it is attached it is a real rigid body that a servo holds in its place with a
## limited force. So ropes, the puck, the magnet, the wrecking ball and falling rubble all act
## on it as on any other body; the robot feels what was done to it (see `pull`), and a part
## that is pulled harder than it can hold tears off and becomes ordinary debris.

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

# How much it takes. hp 100 is one good piledriver hit.
var hp := 100.0
var max_hp := 100.0
## Share of a hit that reaches the robot's own hull: 0 = a wall of steel, 1 = all of it.
var armor := 0.5
## The glowing spot: hits there count `weak_scale` times.
var weak := false
var weak_scale := 2.0
## Breaks off when its hp is gone.
var breaks := true

# How well it holds on.
var hold_accel := 500.0  ## m/s² the servo may use
var hold_spin := 600.0  ## rad/s²
var tear_force := INF  ## newtons from outside that rip it off, when they last `tear_time`
var tear_time := 0.1
var tear_dist := 1.5  ## metres out of its place that rip it off

# What an impact does to it.
var impact_min := 2500.0  ## N s: softer knocks only call `Robot._part_hit`
var impact_scale := 1.0
## Everything that touches it calls `Robot._part_hit` above this many N s. INF: contacts are off.
var touch_min := 400.0

## Force from outside on this part, newtons, smoothed over a few ticks. This is what a tether,
## the puck, a wrecking ball or a slab lying on it does to it.
var pull := Vector3.ZERO
## The same, as the speed it gained from outside in the last step (sharp: a blow shows here).
var knock := Vector3.ZERO

var _set_v := Vector3.ZERO
var _set_w := Vector3.ZERO
var _goal_com := Vector3.ZERO
var _was_held := false
var _tear := 0.0
var _touched: Dictionary[int, float] = {}
var _hits: Array[Dictionary] = []


func _init() -> void:
	top_level = true
	collision_layer = RobotDefs.LAYER_ROBOT
	collision_mask = RobotDefs.MASK_ROBOT
	gravity_scale = 0.0
	can_sleep = false
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE


## Hurts the robot through this part. `amount` 100 is one good piledriver hit.
func hurt(amount: float, kind := &"impact", at := Vector3.INF, dir := Vector3.ZERO, by: Node = null) -> void:
	if at == Vector3.INF:
		at = global_position
	if loose or robot == null or robot.dead:
		return
	robot._part_hurt(self, amount, kind, at, dir, by)


# --- what the exo, the gadgets and the rubble call on whatever they touch --------------------


## A `Hit`: amount (100 = one good piledriver hit), at, dir, push (N s), kind, by. True: it broke something.
func take_hit(h: Variant) -> bool:
	if h.push > 0.0:
		push(h.dir * h.push, h.at)
	if loose or robot == null or robot.dead:
		return false
	hurt(h.amount, h.kind, h.at, h.dir, h.by)
	return loose or robot == null or robot.dead


## A push in N s at a place in the world. Works the same attached and loose.
func push(impulse: Vector3, point := Vector3.INF) -> void:
	apply_impulse(impulse, Vector3.ZERO if point == Vector3.INF else point - global_position)


## The weight a pull has to move: the whole robot while this part is on it.
func get_push_mass() -> float:
	return mass if loose or robot == null else robot.mass_total


func velocity_at(point: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(point - global_transform * center_of_mass)


## A Resonator is stuck to it: every tick, `power` 0..1.
func shake(point: Vector3, power: float, delta: float) -> void:
	if not loose and robot and not robot.dead:
		robot._shaken(self, point, power, delta)


func trip(point: Vector3, dir: Vector3, power: float) -> void:
	if not loose and robot and not robot.dead:
		robot.trip(point, dir, power)


func stun(seconds: float) -> void:
	if not loose and robot:
		robot.stun(seconds)


func hauled(on: bool) -> void:
	if not loose and robot:
		robot.hauled(on)


func tethered(count: int) -> void:
	if not loose and robot:
		robot._tethered(self, count)


func caught_by_puck(on: bool) -> void:
	if not loose and robot:
		robot.caught_by_puck(on)


## Tears it off. It keeps its speed, falls, and is debris the gadgets can use.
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
	collision_layer = RobotDefs.LAYER_DEBRIS
	collision_mask = RobotDefs.MASK_DEBRIS
	add_to_group(&"loose")
	set_glow(0.0)
	if robot:
		robot._lost(self)
	if impulse != Vector3.ZERO:
		apply_central_impulse(impulse)
		apply_torque_impulse(impulse.cross(Vector3.UP + Vector3(0.3, 0, 0.2)) * 0.4)
	return self


## Puts it in its place at once, with the speed of whatever holds it.
func snap(to: Transform3D, v := Vector3.ZERO) -> void:
	global_transform = to
	goal = to
	linear_velocity = v
	angular_velocity = Vector3.ZERO
	_set_v = v
	_set_w = Vector3.ZERO
	_goal_com = to * center_of_mass
	_was_held = true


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


## Reads what the world did to it in the last step.
func measure(dt: float) -> void:
	knock = linear_velocity - _set_v if _was_held and hold == Hold.SERVO else Vector3.ZERO
	pull = pull.lerp(knock * mass / dt, 0.3)
	if _hits:
		for h in _hits:
			robot._part_hit(self, h.other, h.impulse, h.at, h.kind)
			if loose:
				break
		_hits.clear()


## Moves it so that it is at `goal` when the coming step is over, as far as its servo can.
func follow(dt: float) -> void:
	if hold != Hold.SERVO:
		_was_held = false
		return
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
	_set_w = angular_velocity
	_was_held = true

	_tear = _tear + dt if pull.length() > tear_force or d > tear_dist else maxf(_tear - dt, 0.0)
	if _tear > tear_time:
		robot._part_torn(self)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if loose or robot == null:
		return
	var n := state.get_contact_count()
	if n == 0:
		return
	var now := Time.get_ticks_msec() * 0.001
	for i in n:
		var other := state.get_contact_collider_object(i) as Node3D
		if other == null or (other is RobotPart and other.robot == robot):
			continue
		var normal := state.get_contact_local_normal(i)
		var speed := (state.get_contact_local_velocity_at_position(i) - state.get_contact_collider_velocity_at_position(i)).dot(normal)
		speed = absf(speed)
		if speed < 0.6:
			continue
		var key := other.get_instance_id()
		if now - _touched.get(key, -1.0) < 0.12:
			continue
		var m := robot.mass_total
		if other is RigidBody3D and not other.freeze:
			var mo: float = other.robot.mass_total if other is RobotPart and not other.loose else other.mass
			m = m * mo / (m + mo)
		else:
			m = minf(m, 20000.0)
		var impulse := m * speed
		if impulse < touch_min:
			continue
		_touched[key] = now
		var from_above := normal.y < -0.5 or (state.get_contact_collider_position(i).y > global_position.y + 0.5 and other is RigidBody3D and state.get_contact_collider_velocity_at_position(i).y < -4.0)
		_hits.append({
			other = other,
			impulse = impulse,
			at = state.get_contact_collider_position(i),
			kind = &"crush" if from_above else &"impact",
		})
	if _touched.size() > 24:
		_touched.clear()
