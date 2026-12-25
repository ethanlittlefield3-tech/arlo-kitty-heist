class_name RobotThrow
extends RefCounted
## A robot that can not get at the player throws the city at him: it walks to a car or a slab that
## lies about, heaves it over its head, takes aim and throws. What it holds stays a real thing: it
## can be hooked out of its hands, and it falls on the robot when that is stunned.

enum Is { IDLE, GO, LIFT, AIM }

const LIFT_TIME := 0.8
const AIM_TIME := 0.75
const GIVE_UP := 5.0           ## seconds it walks after something
const FAST := 34.0             ## m/s at most
const LEAD := 0.55             ## how much of the player's way it reckons with

var robot: Robot
var react: RobotReact
var state := Is.IDLE
var body: RigidBody3D
var t := 0.0
## Things thrown so far.
var count := 0

var _half := Vector3.ONE
var _weight := 1.0             # the body's own gravity_scale
var _from := Vector3.ZERO
var _off: Array[Array] = []    # [body, seconds] that still pass through the robot
var _lost := 0.0
var _falls: Variant            # what is coming down on its own head
var _smack := -1.0


func _init(r: Robot, by: RobotReact) -> void:
	robot = r
	react = by


func busy() -> bool:
	return state != Is.IDLE


## Looks for something to throw and goes for it. False: nothing here.
func begin(within: float, most_kg: float) -> bool:
	if busy():
		return false
	var mid := robot.center()
	var best: RigidBody3D = null
	var low := INF
	for n in Phys.around(robot, mid, within, Layers.LOOSE, 64):
		var b := n as RigidBody3D
		if b == null or b.freeze or b.mass < 220.0 or b.mass > most_kg or Wreck.is_kept(b) or b is RobotPart and not (b as RobotPart).loose:
			continue
		var at := GadgetKit.middle(b)
		if at.y > mid.y + 1.0 or at.y < mid.y - react.reach() - 3.5 or GadgetKit.speed(b).length() > 2.5:
			continue
		var far := Vector2(at.x - mid.x, at.z - mid.z).length()
		# Rather a car than a stone, and best of all one that burns.
		var score := far - (6.0 if b.is_in_group(&"car") else 0.0) - (8.0 if Elements.burns(b) else 0.0) - minf(b.mass / 400.0, 4.0)
		if score < low:
			var see := Phys.ray(robot, mid, at, Layers.WORLD)
			if see.is_empty():
				low = score
				best = b
	if best == null:
		return false
	body = best
	_half = GadgetKit.half(body)
	_go(Is.GO)
	return true


## Every tick. Where it wants to walk to, or INF.
func tick(dt: float) -> Vector3:
	for i in range(_off.size() - 1, -1, -1):
		_off[i][1] -= dt
		if _off[i][1] <= 0.0:
			_through(_off[i][0], false)
			_off.remove_at(i)
	if _smack > 0.0:
		_smack -= dt
		if _smack <= 0.0 and is_instance_valid(_falls):
			var kg: float = (_falls as RigidBody3D).mass
			var h := Hit.make(Hit.CRUSH, clampf(kg / 30.0, 12.0, 70.0), robot.core.global_transform * Vector3(0, react.top(), 0), Vector3.DOWN, Game.exo, _falls)
			h.speed = 9.0
			Hit.deal(robot.core, h)
			Fx.thud(h.at, kg, 9.0, robot.core)
	if state == Is.IDLE:
		return Vector3.INF
	t += dt
	if not is_instance_valid(body) or body.freeze:
		body = null
		_go(Is.IDLE)
		return Vector3.INF
	var at := GadgetKit.middle(body)
	match state:
		Is.GO:
			var far := Vector2(at.x - robot.center().x, at.z - robot.center().z).length()
			if Wreck.is_kept(body) or t > GIVE_UP:
				drop()
				return Vector3.INF
			if far < react.reach() + maxf(_half.x, _half.z) + 1.1:
				_take()
				return Vector3.INF
			return at
		Is.LIFT, Is.AIM:
			if _fought_over(dt):
				return Vector3.INF
			_carry(at, dt)
			if state == Is.LIFT and t > LIFT_TIME:
				_go(Is.AIM)
				Fx.play(&"robot_alert", at, 1.0)
				Hud.mark(body, &"danger")
			elif state == Is.AIM and t > AIM_TIME:
				_throw(at)
	return Vector3.INF


## Lets go of it, whatever it was doing. Out cold it falls on its own head, with its arms on top.
func drop() -> void:
	if (state == Is.LIFT or state == Is.AIM) and is_instance_valid(body):
		_let_go(0.0 if robot.stun_left > 0.0 else 0.5)
		if robot.stun_left > 0.0:
			var dv := Vector3.DOWN * 9.0
			GadgetKit.no_crash(body, dv)
			body.apply_central_impulse(dv * body.mass)
			if is_instance_valid(Game.exo):
				body.set_meta(&"by", Game.exo)
			_smack = 0.1
			_falls = body
	_go(Is.IDLE)


func _go(s: Is) -> void:
	state = s
	t = 0.0


func _take() -> void:
	_go(Is.LIFT)
	_lost = 0.0
	Wreck.keep(body, true)
	_weight = body.gravity_scale
	body.gravity_scale = 0.0
	_through(body, true)
	_from = GadgetKit.middle(body)
	Fx.play(&"magpie_grab", _from, 1.4)
	body.set_meta(&"by", robot)


func _through(b: Variant, on: bool) -> void:
	if not is_instance_valid(b):
		return
	for p: Variant in robot.parts:
		if is_instance_valid(p):
			if on:
				(b as RigidBody3D).add_collision_exception_with(p)
				(p as RobotPart).add_collision_exception_with(b)
			elif not (p as RobotPart).loose:
				(b as RigidBody3D).remove_collision_exception_with(p)
				(p as RobotPart).remove_collision_exception_with(b)


## Over its head, a little back while it takes aim.
func _place() -> Vector3:
	var up := react.top() + minf(_half.x, minf(_half.y, _half.z)) + 0.45
	var back := 0.0 if state == Is.LIFT else smoothstep(0.0, AIM_TIME, t) * react.reach() * 0.7
	return robot.core.global_transform * Vector3(0, up, back)


func _carry(at: Vector3, dt: float) -> void:
	var goal := _place()
	if state == Is.LIFT:
		# Up its front first, then over it.
		var k := smoothstep(0.0, 1.0, t / LIFT_TIME)
		goal = _from.lerp(goal, k) + (robot.core.global_basis * Vector3.FORWARD) * sin(k * PI) * 1.2
	var want := robot.velocity() + (goal - at) * 11.0
	var dv := (want.limit_length(16.0) - GadgetKit.speed(body)).limit_length(120.0 * dt)
	GadgetKit.no_crash(body, dv)
	body.apply_central_impulse(dv * body.mass)
	# Flat over its head, the long side across.
	body.apply_torque_impulse(-body.angular_velocity * body.mass * 0.12)


## The player has a line on it, or the puck pulls at it: for a moment both hold on, then it is gone.
func _fought_over(dt: float) -> bool:
	var hooks := 0
	var belt := robot.get_tree().get_first_node_in_group(&"gadget_belt") as GadgetBelt
	if belt and belt.haul and belt.haul.grip and belt.haul.grip.body == body:
		hooks = 1
	if hooks == 0:
		_lost = 0.0
		return false
	_lost += dt
	if _lost < 0.3:
		return false
	_let_go()
	body = null
	_go(Is.IDLE)
	robot.core.push(-robot.core.global_basis.z * robot.mass_total * 1.5, robot.center() + Vector3.UP * react.reach() * 0.5)
	robot.stun(0.9)
	return true


func _let_go(clear := 0.5) -> void:
	Hud.unmark(body)
	body.gravity_scale = _weight
	Wreck.keep(body, false)
	if clear > 0.0:
		_off.append([body, clear])
	else:
		_through(body, false)


func _throw(at: Vector3) -> void:
	var b := body
	var goal := robot.target if is_instance_valid(robot.target) else Game.exo
	_let_go()
	body = null
	_go(Is.IDLE)
	if not is_instance_valid(goal):
		return
	var to := goal.global_position + Vector3.UP * 1.2
	var far := at.distance_to(to)
	var time := clampf(far / 26.0, 0.55, 2.2)
	to += Phys.velocity_at(goal, goal.global_position).limit_length(14.0) * Vector3(1, 0.3, 1) * time * LEAD
	var v := (to - at) / time + Vector3.UP * GadgetKit.gravity() * time * 0.5
	if v.length() > FAST:
		v = v.normalized() * FAST
	v = react.spoil(v.normalized()) * v.length()
	var dv := v - GadgetKit.speed(b)
	GadgetKit.no_crash(b, dv)
	b.apply_central_impulse(dv * b.mass)
	b.apply_torque_impulse(robot.core.global_basis.x * -b.mass * _half.length_squared() * 0.5)
	b.set_meta(&"by", robot)
	count += 1
	robot.core.push(-v.normalized() * b.mass * 3.0)
	Fx.play(&"magnet_throw", at, 1.6, v.normalized())
	react.threw.emit(b, to)
