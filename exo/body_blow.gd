class_name BodyBlow
extends Node
## 450 kg at speed against a city that breaks. A window, a plaster wall, a fence or a lamp does not
## stop a run. A wall does, unless the pile or the plate goes first: then the suit goes through,
## body and all, and through the next one behind it while the ram lasts.

## How fast it takes to go straight through, by what it is made of.
const GIVES := {&"glass": 4.5, &"plaster": 6.5, &"wood": 6.5, &"steel": 7.0, &"metal": 7.0, &"dirt": 6.5}
const SOFT := 30.0                   ## points that take plaster, fences, benches, lamps
const HARD_FROM := 13.5              ## plate first, this fast, and concrete gives too

var exo: Exo
var ramming := 0.0                   ## seconds the pile's ram still carries on in the body
var ram_points := 0.0
var _thud := 0.0

func tick(dt: float) -> void:
	ramming -= dt
	_thud -= dt

## The pile has broken something: the body goes after it.
func follow(way: Vector3, points: float) -> void:
	ramming = 0.35
	ram_points = points
	_open(way, lerpf(1.5, 3.0, clampf(absf(way.y) * 1.5 - 0.5, 0.0, 1.0)), points, way * 14.0)

## After every step: what stood in the way at that speed?
func after_step(before: Vector3) -> void:
	if before.length() < 4.0:
		return
	for i in exo.get_slide_collision_count():
		var c := exo.get_slide_collision(i)
		var thing := c.get_collider()
		var n := c.get_normal()
		var into := -before.dot(n)
		if into < 4.0 or n.y > 0.6 or thing == null or thing is RigidBody3D or not thing.has_method(&"part_info"):
			continue
		var points := _points(thing, c.get_collider_shape_index(), into)
		var gone := _open(before.normalized(), 0.5, points, before) if points > 0.0 else 0
		if gone > 0:
			exo.velocity = before * clampf(1.0 - 0.02 * gone, 0.72, 0.96)
			exo.through = maxf(exo.through, 0.22)
			exo.eye.push(Vector3(0, 0, 0.5), Vector3(-0.2, 0.0, 0.25 * (1.0 if randf() < 0.5 else -1.0)))
			Fx.hit(c.get_position(), n, clampf(into / 14.0, 0.4, 1.8), thing)
			if into > 12.0:
				Game.hitstop(0.03)
			return
		if into > 13.0 and _thud <= 0.0:
			_thud = 0.5
			Fx.hit(c.get_position(), n, 0.8, thing)
			exo.eye.push(Vector3(0, 0, 0.9), Vector3(-0.5, 0.0, 0.0))

func _points(thing: Object, shape: int, into: float) -> float:
	if ramming > 0.0:
		return ram_points * 0.8
	var part: Dictionary = thing.call(&"part_info", shape)
	var stuff: StringName = part.get("stuff", &"concrete")
	var role: int = part.get("role", -1)
	var most := 0.0
	if exo.plate.covers() and into >= HARD_FROM:
		most = into * 6.2
	elif into >= HARD_FROM:
		most = 40.0                                  # it cracks: the next one goes through
	# Lamps, fences and railings are steel too, but what holds up a house stays.
	var holds: bool = role in [Breakable.COLUMN, Breakable.BEAM, Breakable.CORE] or float(part.get("carries", 0.0)) > 0.0
	var soft: bool = GIVES.has(stuff) and into >= float(GIVES[stuff]) and not holds
	return maxf(most, SOFT if soft else 0.0)

## Breaks what lies in the shape of the suit, `far` metres along the way.
func _open(way: Vector3, far: float, points: float, vel: Vector3) -> int:
	if absf(way.y) < 0.45:
		way = Vector3(way.x, 0.0, way.z).normalized()       # through the wall, not into the floor before it
	var flat := Vector3(way.x, 0.0, way.z)
	var yaw := atan2(-flat.x, -flat.z) if flat.length() > 0.1 else exo.eye.yaw
	var at := Transform3D(Basis(Vector3.UP, yaw), exo.global_position)
	var along := at.basis.inverse() * way * far
	var r := exo.tune.radius + 0.14
	var body := AABB(Vector3(-r, 0.14, -r), Vector3(r * 2.0, exo.tune.height, r * 2.0))
	return Wreck.crush(body.merge(AABB(body.position + along, body.size)), at, points, vel)
