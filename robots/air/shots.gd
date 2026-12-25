class_name AirShots
extends Node3D
## Turret rounds: no bodies, only arrays. Each round is one ray a tick, and all of them are drawn
## with one MultiMesh. There is one of these in the arena; any robot fires with
## `AirShots.fire(from, velocity, amount, by)`.
##
## A round hurts whatever it touches: the exo, another robot, a bomb on a rack, a wall. The
## Rebound Plate eats it. Raised in the last moment it throws it back at the robot that fired it,
## and the rest of that burst after it: at the part the player looks at.

const MOST := 192
const LIFE := 2.2
const MASK := Layers.WORLD | Layers.LOOSE | Layers.ROBOTS | Layers.PLAYER | Layers.SHOTS | Layers.FIELD
## The streak is this long, in metres.
const LONG := 5.0
## What it does to the suit, times this, is what it does to a robot and to the city: a window is
## gone at once, a wall after four.
const AT_ROBOT := 3.0
const AT_CITY := 6.0
## A miss this close to the exo's head is heard.
const NEAR_MISS := 2.2
## The plate has been up for so many seconds at most when the first round lands: then this one and
## all that land in the next `BACK_FOR` ticks go back, faster and harder.
const BACK_IN := 0.32
const BACK_FOR := 30
const BACK_SPEED := 1.25
const BACK_AMOUNT := 1.6
## A part this far off the crosshair is still the one he means.
const BACK_WIDE := deg_to_rad(14.0)
const BACK_TURN := 90.0   ## m/s2 it may still bend its way toward that

static var _here: AirShots

var _at := PackedVector3Array()
var _was := PackedVector3Array()
var _vel := PackedVector3Array()
var _amount := PackedFloat32Array()
var _left := PackedFloat32Array()
var _by := PackedInt64Array()   # who fired it, as an instance id: a robot may be gone before its rounds
var _skip: Array[Array] = []
var _passed := PackedByteArray()
var _his := PackedByteArray()   # 1: the player sent it back
var _mark: Array[RobotPart] = []  # and what at
var _back_until := -1
var _mm := MultiMesh.new()
var _query := PhysicsRayQueryParameters3D.new()

## Rounds in the air, and how many of all fired touched the player (for tests and the score).
var fired := 0
var hit_player := 0
var sent_back := 0


## Fires one round. `by` (a robot) is never hit by it.
static func fire(from: Vector3, velocity: Vector3, amount: float, by: Node = null) -> void:
	here().add(from, velocity, amount, by)


## The one in this arena; it is made the first time.
static func here() -> AirShots:
	var home := Game.home()
	if not is_instance_valid(_here) or _here.get_parent() != home:
		_here = AirShots.new()
		_here.name = &"AirShots"
		home.add_child(_here)
	return _here


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = preload("res://robots/air/shot_streak.tres")
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	var m := MultiMeshInstance3D.new()
	m.multimesh = _mm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-200, -30, -200), Vector3(400, 220, 400))
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	_query.collision_mask = MASK
	_query.collide_with_areas = false


func add(from: Vector3, velocity: Vector3, amount: float, by: Node) -> void:
	if _at.size() >= MOST:
		return
	_at.append(from)
	_was.append(from)
	_vel.append(velocity)
	_amount.append(amount)
	_left.append(LIFE)
	_by.append(by.get_instance_id() if by else 0)
	_passed.append(0)
	_his.append(0)
	_mark.append(null)
	var skip: Array[RID] = []
	if by is Robot:
		for p in (by as Robot).parts:
			skip.append(p.get_rid())
	elif by is CollisionObject3D:
		skip.append((by as CollisionObject3D).get_rid())
	_skip.append(skip)
	fired += 1


func count() -> int:
	return _at.size()


func _physics_process(dt: float) -> void:
	if _at.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var exo := Game.exo
	var ear := exo.global_position + Vector3.UP * 2.0 if is_instance_valid(exo) else Vector3.INF
	var i := _at.size() - 1
	while i >= 0:
		var a := _at[i]
		var v := _vel[i]
		if _mark[i] and is_instance_valid(_mark[i]):
			# Sent back, it finds what he looked at, also when that sinks away meanwhile.
			v = v.move_toward((_mark[i].global_position - a).normalized() * v.length(), BACK_TURN * dt)
			_vel[i] = v
		var b := a + v * dt
		_left[i] -= dt
		_query.from = a
		_query.to = b
		_query.exclude = _skip[i]
		var r := space.intersect_ray(_query)
		if r:
			if not _land(i, r, v):
				_drop(i)
		elif _left[i] <= 0.0:
			_drop(i)
		else:
			_was[i] = a
			_at[i] = b
			if _passed[i] == 0 and ear.is_finite():
				var c := Geometry3D.get_closest_point_to_segment(ear, a, b)
				if c.distance_squared_to(ear) < NEAR_MISS * NEAR_MISS and (b - ear).dot(v) > 0.0:
					_passed[i] = 1
					Fx.play(&"bullet_pass", c, 1.0, v.normalized())
		i -= 1


## True when it flies on.
func _land(i: int, r: Dictionary, v: Vector3) -> bool:
	var by := instance_from_id(_by[i]) as Node if _by[i] != 0 and is_instance_id_valid(_by[i]) else null
	var dir := v.normalized()
	var h := Hit.make(Hit.SHOT, _amount[i], r.position, dir, by, null, _amount[i] * 9.0)
	h.speed = v.length()
	var who := Phys.receiver(r.collider)
	if who and who != Game.exo:
		h.amount *= AT_ROBOT if who is RobotPart or who is Robot else AT_CITY
	if who:
		var got := Hit.deal(who, h)
		if who == Game.exo:
			if got > 0.0:
				hit_player += 1
				return false
			return _goes_back(i, r.position, by as Robot)
	elif Phys.movable(r.collider):
		Phys.push(r.collider, dir * h.push, r.position)
	Fx.play(&"bullet_hit", r.position, 0.6, r.normal)
	return false


func _goes_back(i: int, at: Vector3, who: Robot) -> bool:
	var exo := Game.exo as Exo
	if who == null or who.dead or exo == null or not exo.plate.covers():
		return false
	if exo.plate.up_for <= maxf(BACK_IN, exo.tune.perfect):
		_back_until = Engine.get_physics_frames() + BACK_FOR
	elif Engine.get_physics_frames() > _back_until:
		return false
	var speed := _vel[i].length() * BACK_SPEED
	var mark := _meant(who, exo)
	var to := mark.global_transform * mark.center_of_mass
	to += who.velocity() * (to.distance_to(at) / speed)
	var way := (to - at).normalized()
	_at[i] = at
	_was[i] = at
	_vel[i] = way * speed
	_amount[i] *= BACK_AMOUNT
	_left[i] = LIFE
	_by[i] = exo.get_instance_id()
	_skip[i] = [exo.get_rid()] as Array[RID]
	_passed[i] = 1
	_his[i] = 1
	_mark[i] = mark
	sent_back += 1
	return true


## The part of it nearest to the crosshair, a weak one sooner than another.
func _meant(who: Robot, exo: Exo) -> RobotPart:
	var eye := exo.eye.eye_now()
	var look := exo.eye.forward()
	var best := who.core
	var least := BACK_WIDE
	for p in who.parts:
		if not is_instance_valid(p) or p.loose:
			continue
		var at := p.global_transform * p.center_of_mass
		var off := look.angle_to(at - eye) * (0.6 if p.weak else 1.0)
		if off < least:
			least = off
			best = p
	return best


func _drop(i: int) -> void:
	var last := _at.size() - 1
	if i != last:
		_at[i] = _at[last]
		_was[i] = _was[last]
		_vel[i] = _vel[last]
		_amount[i] = _amount[last]
		_left[i] = _left[last]
		_by[i] = _by[last]
		_skip[i] = _skip[last]
		_passed[i] = _passed[last]
		_his[i] = _his[last]
		_mark[i] = _mark[last]
	_at.resize(last)
	_was.resize(last)
	_vel.resize(last)
	_amount.resize(last)
	_left.resize(last)
	_by.resize(last)
	_skip.resize(last)
	_passed.resize(last)
	_his.resize(last)
	_mark.resize(last)


func _process(_dt: float) -> void:
	var n := _at.size()
	_mm.visible_instance_count = n
	if n == 0:
		return
	var f := Engine.get_physics_interpolation_fraction()
	for i in n:
		var at := _was[i].lerp(_at[i], f)
		var z := -_vel[i].normalized() * LONG
		var x := z.cross(Vector3.UP).normalized()
		if x.length_squared() < 0.5:
			x = Vector3.RIGHT
		_mm.set_instance_transform(i, Transform3D(Basis(x, x.cross(z).normalized(), z), at + z * 0.5))
		_mm.set_instance_custom_data(i, Color(_his[i], 0.0, 0.0, 0.0))
