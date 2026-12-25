class_name DropIn
extends Node
## A throw that is meant for a hole goes down that hole. A robot that has one says where it is, with
## `mouth(on, thing) -> {at, wide}`: `at` is where it has to come down, `wide` how many metres round
## that the eye may be, `on` the part under the crosshair, `thing` what is going to fly; {} while it
## is shut, or something else is meant. Then nobody has to know how high to aim: it goes up over the
## edge in an arc, the flattest one that is free, and comes down inside.
##
## `aim` answers with the speed, and hangs one of these under the thing: on its way it still turns a
## little after a robot that drives on. It never brings back one that was knocked out of its way.

const COMES: Array[float] = [0.25, 0.6, 1.1, 1.9]   ## how steeply it comes down, tried in this order
const FAST := 40.0             ## m/s, the most it gets
const FARTHEST := 36.0         ## metres: from farther off it is thrown like anything else
const LONGEST := 1.9           ## seconds: no arc flies longer than that
const EDGE := 2.0              ## metres round the hole in which the way there need not be free
const STEER := 26.0            ## m/s², the most it is turned on its way
const LOST := 9.0              ## m/s off its way: something has hit it, and it goes where it goes

var _who: Node3D
var _left := 0.0
var _g := 12.0
var _first := true


## The hole that is looked at: {at, wide}, or {}. `hit` is what `GadgetKit.pick` found.
static func hole(exo: Node3D, hit: Dictionary, thing: Node3D) -> Dictionary:
	if hit.is_empty() or not is_instance_valid(thing) or not thing is RigidBody3D or GadgetKit.robot_of(thing):
		return {}
	var who := GadgetKit.robot_of(hit.collider)
	if who == null or not who.has_method(&"mouth"):
		return {}
	var m: Dictionary = who.call(&"mouth", hit.collider, thing)
	if m.is_empty():
		return {}
	var xf := GadgetKit.eye(exo)
	var to: Vector3 = m.at - xf.origin
	var along := -to.dot(xf.basis.z)
	if along <= 0.0 or along > FARTHEST or (to + xf.basis.z * along).length() > float(m.wide):
		return {}
	m.who = who
	return m


## The speed with which `thing` goes from `from` down the hole that is looked at, or INF: no hole.
static func aim(exo: Node3D, hit: Dictionary, from: Vector3, thing: Node3D, g: float, skip: Array[RID] = []) -> Vector3:
	var m := hole(exo, hit, thing)
	if m.is_empty() or g < 1.0:
		return Vector3.INF
	var goes: Vector3 = m.who.call(&"velocity")
	var fat := clampf(GadgetKit.radius(thing) * 0.8, 0.25, 0.7)
	var best := Vector3.INF
	var time := 0.0
	for steep in COMES:
		var goal: Vector3 = m.at
		var t := 0.0
		for i in 3:                                  # it has moved on by then
			t = _time(goal - from, steep, g)
			goal = m.at + goes * t
		if t > LONGEST:
			break
		var v := (goal - from) / t + Vector3.UP * g * t * 0.5
		if best == Vector3.INF:
			best = v
			time = t
		if _free(exo, from, v, t, g, fat, goal, skip):
			best = v
			time = t
			break
	if best == Vector3.INF:
		return best
	var on := DropIn.new()
	on._who = m.who
	on._left = time
	on._g = g
	thing.add_child(on)
	return best


## How long it flies when it comes down that steeply (metres down for one along).
static func _time(way: Vector3, steep: float, g: float) -> float:
	var x := Vector2(way.x, way.z).length()
	return maxf(sqrt(2.0 * maxf(way.y + steep * x, 0.0) / g), maxf(way.length() / FAST, 0.05))


## Is there nothing in the way, up to the edge of the hole?
static func _free(exo: Node3D, from: Vector3, v: Vector3, t: float, g: float, fat: float, goal: Vector3, skip: Array[RID]) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = fat
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = Layers.WORLD | Layers.ROBOTS
	q.exclude = skip
	var space := exo.get_world_3d().direct_space_state
	var at := from
	for i in 8:
		var s := t * (i + 1) / 8.0
		var next := from + v * s + Vector3.DOWN * g * s * s * 0.5
		if next.distance_to(goal) < EDGE:
			next = goal + (next - goal).normalized() * EDGE
			s = INF
		q.transform = Transform3D(Basis.IDENTITY, at)
		q.motion = next - at
		if i > 0 and space.cast_motion(q)[0] < 1.0:
			return false
		if s == INF:
			return true
		at = next
	return true


func _physics_process(dt: float) -> void:
	if _first:                                       # its speed is only just being given to it
		_first = false
		return
	_left -= dt
	var thing := get_parent() as RigidBody3D
	if _left < 0.04 or thing == null or thing.freeze or not is_instance_valid(_who):
		queue_free()
		return
	var m: Dictionary = _who.call(&"mouth", null, thing)
	if m.is_empty():
		queue_free()
		return
	var goal: Vector3 = m.at + (_who.call(&"velocity") as Vector3) * _left
	var off := (goal - GadgetKit.middle(thing)) / _left + Vector3.UP * _g * _left * 0.5 - thing.linear_velocity
	if off.length() > LOST:
		queue_free()
		return
	var dv := off.limit_length(STEER * dt)
	thing.linear_velocity += dv
	Wreck.pushed(thing, dv)
