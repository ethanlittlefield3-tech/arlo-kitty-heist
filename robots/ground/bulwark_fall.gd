class_name BulwarkFall
extends RefCounted
## How the Bulwark goes down and gets up again. Its toes stay where they are and the rest of it
## comes over them like a tree, the shield out to one side. Then it lies on its face, its back and
## the reactor in it in the open; and then it draws its legs in and pushes itself up.
##
## `RobotFeet` says when it is off its feet and when it gets up. This is what that looks like.

enum {STANDS, TIPS, LIES, RISES}

const DOWN := 1.52               ## radians it goes over
const BELLY := 1.02              ## metres its middle lies above the street, on its face
const BACK := 1.68               ## and on its back
const UP_IN := 1.4               ## seconds it needs to get up
const REACH := 2.93              ## metres from hip to ankle, at most
const TOE := 1.1                 ## metres from the ankle to the tip of its foot
const HEEL := 0.76
const FALLS_WITH := 0.85         ## rad/s it starts with

## Down on the street, that hard (m/s).
signal landed(at: Vector3, speed: float)

var b: Bulwark
var state := STANDS
## Seconds in it.
var t := 0.0
## The way it goes over, flat, and whether that is onto its face.
var way := Vector3.FORWARD
var on_face := true
## Radians it has gone over.
var over := 0.0

var _spin := 0.0
var _edge := Vector3.ZERO        # the place on the street it goes over
var _slides := 0.0               # m/s it still has along `way`
var _arm := Vector2.ZERO         # that place from under its middle: along `way`, and down
var _upright := Basis.IDENTITY
var _stuck := 0.0
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _n := 0
var _street := 0.0
var _side := 1.0                 # the hand that keeps the shield
var _ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _knee: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]     # which way it points, in the world
var _sole: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _step_from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _step_to: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _held := Transform3D.IDENTITY     # the shield, on the body
var _laid := Transform3D.IDENTITY     # and in the world, while it gets up
var _hand := {-1.0: Vector3.ZERO, 1.0: Vector3.ZERO}


func _init(robot: Bulwark) -> void:
	b = robot


## True while it lies there or is on its way down or up.
func off() -> bool:
	return state != STANDS


# ------------------------------------------------------------ its body


## Over it goes, that way: onto its face or onto its back, whichever is nearer.
func tip(toward: Vector3, fast := 0.0) -> void:
	var core := b.core
	var ahead := b.ahead()
	on_face = ahead.dot(toward) > -0.25
	way = ahead if on_face else -ahead
	_take_hold()
	var z := b.gait._yaw()
	_upright = Basis(Vector3.UP, z)
	_edge = Vector3(core.global_position.x, _street, core.global_position.z) + way * (TOE - 0.1 if on_face else HEEL + 0.1)
	_arm = Vector2((_edge - core.global_position).dot(way), core.global_position.y - _street)
	over = 0.0
	_spin = FALLS_WITH
	_slides = clampf(fast, 0.0, 14.0)
	_stuck = 0.0
	for i in 2:
		var f := b.gait.feet[i]
		f.up = false
		_step_from[i] = Transform3D(Basis(Vector3.UP, f.yaw), Vector3(f.at.x, _street, f.at.z))
	_go(TIPS)


func _go(to: int) -> void:
	state = to
	t = 0.0


## What it has in its hands and where its feet are, as it stood until now.
func _take_hold() -> void:
	_n = 0
	_find_street()
	if state != STANDS:
		return
	_side = b.aside_way if b.aside > 0.0 else (1.0 if randf() > 0.5 else -1.0)
	_held = b.hold
	var body := _body()
	for i in 2:
		var f := b.gait.feet[i]
		_sole[i] = Basis(Vector3.UP, f.yaw)
		_ankle[i] = body.affine_inverse() * (f.at + Vector3.UP * f.sole)
		_knee[i] = body.basis.orthonormalized() * f.bend
	for s: float in [-1.0, 1.0]:
		_hand[s] = _held * Vector3(0.75 * s, 0, 0)


func _find_street() -> void:
	var at := b.center() + Vector3.UP * 0.5
	var r := Phys.ray(b, at, at + Vector3.DOWN * 14.0, Layers.WORLD)
	_street = (r.position as Vector3).y if not r.is_empty() else at.y - 14.0


## Called instead of what it does on its feet.
func move(dt: float) -> void:
	var core := b.core
	var feet := b.react.feet
	t += dt
	_n += 1
	if _n % 4 == 0 and state != TIPS:
		_find_street()
	if b.is_hauled:
		if state != LIES:
			_take_hold()
			_go(LIES)
	elif state == STANDS:
		_take_hold()               # nothing tripped it: the floor went, or something threw it
		_go(LIES)
	elif feet.state == RobotFeet.RISES and state != RISES:
		_rise()
	elif feet.state != RobotFeet.RISES and state == RISES:
		_take_hold()
		_go(LIES)
	core.gravity_scale = 1.0 if state == LIES else 0.0
	match state:
		TIPS: _tip(dt)
		RISES: _get_up(dt)
		LIES:
			core.angular_velocity = core.angular_velocity.limit_length(6.0) * exp(-1.2 * dt)


func _tip(dt: float) -> void:
	# `RobotFeet` takes a slow start for having landed.
	b.react.feet._calm = 0.0
	var high := maxf(_arm.length(), 1.0)
	_spin += 12.0 / high * sin(over + 0.1) * dt
	over = minf(over + _spin * dt, DOWN)
	_edge += way * _slides * dt
	_slides = move_toward(_slides, 0.0, 6.5 * dt)
	var along := -_arm.x * cos(over) + _arm.y * sin(over)
	var up := _arm.y * cos(over) + _arm.x * sin(over)
	up = maxf(lerpf(up, BELLY if on_face else BACK, smoothstep(0.75, DOWN, over)), BELLY)
	var to := Transform3D(Basis(Vector3.UP.cross(way), over) * _upright, _edge + way * along + Vector3.UP * up)
	_drive(to, dt, 18.0)
	var off_by := (to.origin - b.core.global_position).length()
	if _n % 5 == 0 and over > 0.4:
		_crush_under(170.0)
	_stuck = _stuck + dt if off_by > 1.3 else 0.0
	if over >= DOWN or _stuck > 0.12:
		var speed := _spin * high
		_go(LIES)
		b.core.linear_velocity = way * _slides
		b.core.angular_velocity = Vector3.ZERO
		var at := Vector3(b.core.global_position.x, _street, b.core.global_position.z) + way * 0.8
		_crush_under(260.0)
		landed.emit(at, speed)


## What it comes down on.
func _crush_under(points: float) -> void:
	var face := -1.0 if on_face else 1.0
	var box := AABB(Vector3(-1.7, -0.6, -0.8 + face * 0.9), Vector3(3.4, 3.4, 1.6))
	Wreck.crush(box, b.core.global_transform.orthonormalized(), points, way * 2.0 + Vector3.DOWN * 6.0)


## Drives the body so that it is there when this step is over.
func _drive(to: Transform3D, dt: float, most: float) -> void:
	var core := b.core
	var com := core.center_of_mass
	core.linear_velocity = ((to * com - core.global_transform * com) / dt).limit_length(most)
	var q := (to.basis.get_rotation_quaternion() * core.global_basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = -q
	var a := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	core.angular_velocity = Vector3(q.x, q.y, q.z).normalized() * minf(a / dt, 7.0) if a > 0.0005 else Vector3.ZERO


## Which way it looks once it stands: lying on its face its head points there.
func _heading() -> float:
	var a := b.core.global_basis
	var f := -a.z
	if absf(f.y) > 0.6:
		f = a.y * (1.0 if a.z.y > 0.0 else -1.0)
	f.y = 0.0
	return atan2(-f.x, -f.z)


func _rise() -> void:
	var core := b.core
	_find_street()
	_from = core.global_transform.orthonormalized()
	var yaw := _heading()
	var turn := Basis(Vector3.UP, yaw)
	var lying := clampf(1.0 - _from.basis.y.y, 0.0, 1.0)
	_to = Transform3D(turn, Vector3(_from.origin.x, _street + Bulwark.STAND, _from.origin.z) - turn * Vector3.FORWARD * 0.7 * lying)
	_laid = core.global_transform * _held
	var body := _body()
	for i in 2:
		var f := b.gait.feet[i]
		_step_from[i] = Transform3D(_sole[i], body * _ankle[i])
		var at := _to.origin + turn * f.home
		var r := Phys.ray(b, Vector3(at.x, _street + 1.5, at.z), Vector3(at.x, _street - 1.5, at.z), Layers.WORLD)
		at.y = (r.position as Vector3).y if not r.is_empty() else _street
		_step_to[i] = Transform3D(turn, at + Vector3.UP * f.sole)
	_go(RISES)


func _get_up(dt: float) -> void:
	var k := clampf(t / UP_IN, 0.0, 1.0)
	# First the chest comes up, then the legs push.
	var turn := smoothstep(0.05, 0.9, k)
	var high := 0.35 * smoothstep(0.0, 0.45, k) + 0.65 * smoothstep(0.4, 1.0, k)
	var to := Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(_to.basis.get_rotation_quaternion(), turn)), _from.origin.lerp(_to.origin, smoothstep(0.1, 0.9, k)))
	to.origin.y = lerpf(_from.origin.y, _to.origin.y, high)
	_drive(to, dt, 8.0)


## Up again: its feet stand where the next step begins.
func stood() -> void:
	if state == STANDS:
		return
	_go(STANDS)
	b.gait.reset()
	b._hold_at = _held.origin
	b._hold_turn = _held.basis.get_euler()
	b._aim = 0.0


# ------------------------------------------------------------ its limbs


func _body() -> Transform3D:
	return b.core.goal * (b.motion.body if b.motion else Transform3D.IDENTITY)


## Called in `_pose`, instead of what its legs and hands do when it stands.
func pose(dt: float) -> void:
	if b.motion:
		b.motion.carry = b.motion.carry.lerp(Vector3.ZERO, 0.2)
		b.motion.carry_turn = b.motion.carry_turn.lerp(Vector3.ZERO, 0.2)
		# Not a rag: every limb has its place here, and the kit's own swinging would be on top of it.
		b.motion._rag = -5.0 * dt
	var body := _body()
	for i in 2:
		var f := b.gait.feet[i]
		var at: Transform3D
		match state:
			TIPS: at = _on_the_edge(i)
			RISES: at = _step(i)
			_: at = _hang(i, body, dt)
		_sole[i] = at.basis
		_ankle[i] = body.affine_inverse() * at.origin
		_leg(i, body, at)
	_hands(dt)


## Its feet stand on their toes while the rest goes over, or on their heels.
func _on_the_edge(i: int) -> Transform3D:
	var f := b.gait.feet[i]
	var slid := _edge - _edge.project(Vector3.UP)
	var start := _step_from[i]
	var tip_ := Vector3(0, 0, -TOE if on_face else HEEL)
	var axis := Vector3.UP.cross(way)
	var turn := Basis(axis, over * 0.92)
	var edge := start * tip_
	# The street under it goes along when it slides.
	var gone := way * ((slid - (start * tip_)).dot(way))
	edge += Vector3(gone.x, 0, gone.z)
	return Transform3D(turn * start.basis, edge + turn * (start.basis * (Vector3(0, f.sole, 0) - tip_)))


## In the air or lying there they trail behind it, stretched out. What the street does not let
## hang down lies along it.
func _hang(i: int, body: Transform3D, dt: float) -> Transform3D:
	var f := b.gait.feet[i]
	var turn := body.basis.orthonormalized()
	var low := INF
	for c: Vector3 in [Vector3(0, -f.sole, -TOE), Vector3(0, -f.sole, HEEL), Vector3(0, 0.2, -TOE)]:
		low = minf(low, (turn * c).y)
	var hip := body * f.hip
	var far := REACH * 0.96
	var d := (turn * Vector3(signf(f.hip.x) * 0.07, -1.0, 0.14)).normalized()
	var least := clampf((_street - low - hip.y) / far, -1.0, 0.7)
	if d.y < least:
		var flat := Vector3(d.x, 0, d.z).normalized()
		d = flat * sqrt(1.0 - least * least) + Vector3.UP * least
	var go := body.affine_inverse() * (hip + d * far) - _ankle[i]
	var l := _ankle[i] + (go * (1.0 - exp(-8.0 * dt))).limit_length(9.0 * dt)
	var at := body * l
	at.y = maxf(at.y, _street - low)
	return Transform3D(turn, at)


## One foot after the other is drawn in under it.
func _step(i: int) -> Transform3D:
	var k := clampf(t / UP_IN, 0.0, 1.0)
	var first := i if _side > 0.0 else 1 - i
	var s := smoothstep(0.12 + 0.24 * first, 0.52 + 0.24 * first, k)
	var a := _step_from[i]
	var z := _step_to[i]
	var at := a.origin.lerp(z.origin, s) + Vector3.UP * 0.35 * sin(PI * s)
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(z.basis.get_rotation_quaternion(), smoothstep(0.0, 0.8, s))), at)


func _leg(i: int, body: Transform3D, foot: Transform3D) -> void:
	var f := b.gait.feet[i]
	if f.thigh.loose or f.shin.loose:
		return
	var h := body * f.hip
	var d := foot.origin - h
	var far := clampf(d.length(), 0.9, REACH)
	d = d.normalized()
	var c := clampf((f.l1 * f.l1 + far * far - f.l2 * f.l2) / (2.0 * f.l1 * far), -1.0, 1.0)
	# A knee never jumps to the other side of its leg: it comes round.
	var n := _knee[i] - d * _knee[i].dot(d)
	var fore := body.basis.orthonormalized() * f.bend
	n = (n.normalized() * 9.0 + fore - d * fore.dot(d)).normalized()
	_knee[i] = n
	var knee := h + d * f.l1 * c + n * f.l1 * sqrt(1.0 - c * c)
	var ankle := h + d * far
	f.thigh.goal = Transform3D(Gait._along(knee - h, n), h)
	f.shin.goal = Transform3D(Gait._along(ankle - knee, n), knee)
	if f.foot and not f.foot.loose:
		f.foot.goal = Transform3D(foot.basis, ankle)


## The shield flat on the street beside it, one hand still on it, the other thrown out in front.
func _beside() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _side * 0.33), Vector3(_side * 3.75, 0.35, 0.5))


func _wants_shield() -> Transform3D:
	var up := b.core.global_basis.z.y
	if state == TIPS:
		return _beside() if on_face else Transform3D(Basis.IDENTITY, Vector3(0, 0.1, -1.7))
	if up > 0.55:
		return _beside()
	return Transform3D(Basis.IDENTITY, Vector3(0, 0.1, -1.7))


func _hands(dt: float) -> void:
	var core := b.core
	var there := b.has(&"shield")
	var k := clampf(t / UP_IN, 0.0, 1.0)
	if state == RISES:
		var guard := Transform3D(Basis.IDENTITY, Vector3(0, -0.3, -2.0))
		var now := core.goal.affine_inverse() * _laid
		_held = now.interpolate_with(guard, smoothstep(0.25, 0.95, k))
	else:
		var quick := 5.5 if state == TIPS else 7.0
		_held = _held.interpolate_with(_wants_shield(), 1.0 - exp(-quick * dt))
	if there:
		b.part(&"shield").goal = core.goal * _held
	var spread := absf(_held.origin.x) > 1.2
	for s: float in [-1.0, 1.0]:
		var hand := _held * Vector3(0.75 * s, 0, 0)
		if not there or (spread and s != _side):
			hand = Vector3(s * 1.15, 2.6, -0.55)
		elif spread:
			hand = _held * Vector3(-0.75 * s, 0, 0)         # the edge of it that is nearer
		if state == RISES:
			var push_ := 1.0 - smoothstep(0.45, 0.7, k)
			if s != _side and push_ > 0.0:
				var under := core.goal * Vector3(s * 1.3, 1.3, 0.0) + _to.basis * Vector3(0, 0, -0.5)
				under.y = _street + 0.25
				hand = hand.lerp(core.goal.affine_inverse() * under, push_ * smoothstep(0.0, 0.15, k))
		var go := (hand - (_hand[s] as Vector3)) * (1.0 - exp(-(9.0 if state != RISES else 14.0) * dt))
		_hand[s] += go.limit_length(8.0 * dt)
		b._arm(s, _hand[s])
