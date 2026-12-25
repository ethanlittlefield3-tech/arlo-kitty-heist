extends Node
## Autoload `Wreck` (the destruction thread owns this folder; this is the lead's plain first
## version of the same calls). Breaking things without a collider in hand, and keeping count of
## what lies about.

signal cracked(at: Vector3, body: Node, hp01: float)
signal broke(at: Vector3, role: int, stuff: StringName, size: float, body: Node)
signal strained(building: Node, at: Vector3, ratio: float)
signal let_go(building: Node, at: Vector3, kg: float)
signal landed(at: Vector3, kg: float, speed: float)
signal building_down(building: Node)
signal changed(area: AABB)

const MOST := 260

var bodies: Array[RigidBody3D] = []
var _kept := {}

## An explosion: breaks parts, throws loose things, hurts robots and the exo in reach.
func blast(at: Vector3, radius: float, amount: float, push := 0.0, by: Node = null) -> void:
	var home := Game.home()
	var done: Array[Node] = []
	for n in Phys.around(home, at, radius, Layers.WORLD | Layers.PLAYER | Layers.ROBOTS | Layers.LOOSE | Layers.SHOTS, 96):
		var away := n.global_position - at
		var near := clampf(1.0 - away.length() / (radius * 1.25), 0.15, 1.0)
		var dir := (away.normalized() + Vector3.UP * 0.35).normalized() if away.length() > 0.05 else Vector3.UP
		var r := Phys.receiver(n)
		if r:
			if not done.has(r):
				done.append(r)
				var h := Hit.make(Hit.BLAST, amount * near, at.lerp(n.global_position, 0.5), dir, by, null, push * near)
				h.radius = radius
				Hit.deal(r, h)
		elif Phys.movable(n):
			Phys.push(n, dir * push * near, n.global_position)

## One blow at a point, whatever is there. True when something broke.
func hit(at: Vector3, dir: Vector3, amount: float, radius := 0.0, kind := Hit.SLAM, by: Node = null) -> bool:
	var h := Hit.make(kind, amount, at, dir, by)
	h.radius = radius
	for n in Phys.around(Game.home(), at, maxf(radius, 0.2), Layers.WORLD | Layers.LOOSE, 16):
		Hit.deal(n, h)
	return h.broke

## A big foot or a train: breaks everything inside a box.
func crush(_box: AABB, _xform: Transform3D, _amount: float, _vel: Vector3) -> void:
	pass

func strength_at(_at: Vector3) -> float:
	return 1.0

func weakest_support(_near: Vector3, _radius: float) -> Dictionary:
	return {}

## A burst water tank: a wave that shoves everything and stuns robots.
func burst(_at: Vector3, _dir: Vector3) -> void:
	pass

## While you hold, tether or steer a loose thing it is never cleaned up.
func keep(body: RigidBody3D, on := true) -> void:
	if on:
		_kept[body] = true
	else:
		_kept.erase(body)

## Takes a body in as a loose thing: group, layers, surface and a place in the count. For parts
## that come off a robot, bombs that were cut loose, and so on.
func adopt(b: RigidBody3D, surface: StringName) -> void:
	b.add_to_group(&"loose")
	b.set_meta(&"surface", surface)
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	bodies.append(b)
	b.tree_exiting.connect(func() -> void: bodies.erase(b))
	var i := 0
	while bodies.size() > MOST and i < bodies.size():
		if is_instance_valid(bodies[i]) and bodies[i].sleeping and not _kept.has(bodies[i]):
			bodies[i].queue_free()
			bodies.remove_at(i)
		else:
			i += 1
