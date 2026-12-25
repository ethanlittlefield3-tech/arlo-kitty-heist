class_name Phys
## The same questions and pushes for a wall, a car, a robot or the exo, so a tool never has to
## know what it holds.

## The first node from `n` upwards that can take a hit, or null.
static func receiver(n: Object) -> Node:
	var at := n as Node
	while at:
		if at.has_method(&"take_hit"):
			return at
		at = at.get_parent()
	return null

## The robot, breakable thing or body that `n` belongs to (for telling two targets apart).
static func owner_of(n: Object) -> Node:
	var r := receiver(n)
	return r if r else n as Node

## The robot that `n` is a part of. null for anything else, also for a part that was torn off.
static func robot_of(n: Variant) -> Node3D:
	if not is_instance_valid(n) or not n is Node or n.get(&"loose") == true or n.get(&"for_itself") == true:
		return null
	var at := n as Node
	while at:
		if at.is_in_group(&"robots"):
			return at as Node3D
		at = at.get_parent()
	return null

## True when a push can move it: a loose body, or anything with its own `push`.
static func movable(b: Object) -> bool:
	if not is_instance_valid(b):
		return false
	if b.has_method(&"push"):
		return mass(b) < INF
	return b is RigidBody3D and not (b as RigidBody3D).freeze

## Kilograms; INF for what never moves.
static func mass(b: Object) -> float:
	if not is_instance_valid(b):
		return INF
	if b.has_method(&"push_mass"):
		return b.call(&"push_mass")
	if b is RigidBody3D and not (b as RigidBody3D).freeze:
		return (b as RigidBody3D).mass
	return INF

static func velocity_at(b: Object, point: Vector3) -> Vector3:
	if not is_instance_valid(b):
		return Vector3.ZERO
	if b.has_method(&"velocity_at"):
		return b.call(&"velocity_at", point)
	if b is RigidBody3D:
		var r := b as RigidBody3D
		return r.linear_velocity + r.angular_velocity.cross(point - r.to_global(r.center_of_mass))
	if b is CharacterBody3D:
		return (b as CharacterBody3D).velocity
	return Vector3.ZERO

## One knock, in kg m/s, at a point in the world.
static func push(b: Object, impulse: Vector3, point: Vector3) -> void:
	if not is_instance_valid(b):
		return
	if b.has_method(&"push"):
		b.call(&"push", impulse, point)
	elif b is RigidBody3D and not (b as RigidBody3D).freeze:
		var r := b as RigidBody3D
		r.sleeping = false
		r.apply_impulse(impulse, point - r.global_position)
		Wreck.pushed(r, impulse / r.mass)

## A steady pull, in newtons, for this physics tick. Call it from `_physics_process`.
static func pull(b: Object, force: Vector3, point: Vector3, dt: float) -> void:
	push(b, force * dt, point)

## What it is made of, from the meta "surface" on it or on a parent: concrete, brick, metal, glass,
## plaster, wood, asphalt, dirt, water, robot, field.
static func surface(b: Object) -> StringName:
	var at := b as Node
	while at:
		if at.has_meta(&"surface"):
			return at.get_meta(&"surface")
		if at.is_in_group(&"robots"):
			return &"robot"
		at = at.get_parent()
	return &"concrete"

static func ray(from_node: Node3D, a: Vector3, b: Vector3, mask := Layers.AIM, exclude: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
	q.collide_with_areas = (mask & (Layers.WEAK | Layers.ZONES)) != 0
	return from_node.get_world_3d().direct_space_state.intersect_ray(q)

## Every body or area within `radius`, each once.
static func around(from_node: Node3D, centre: Vector3, radius: float, mask: int, most := 48, exclude: Array[RID] = []) -> Array[Node3D]:
	var s := SphereShape3D.new()
	s.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, centre)
	q.collision_mask = mask
	q.collide_with_areas = (mask & (Layers.WEAK | Layers.ZONES)) != 0
	var out: Array[Node3D] = []
	var seen: Array[RID] = exclude.duplicate()
	var space := from_node.get_world_3d().direct_space_state
	# The server counts shapes, not bodies: one house of 140 walls fills the answer by itself. So
	# whoever has answered is left out, and it is asked again until the answer is not full.
	for turn in 8:
		q.exclude = seen
		var got := space.intersect_shape(q, most)
		for r in got:
			var n := r.collider as Node3D
			if n and not out.has(n):
				out.append(n)
			if not seen.has(r.rid):
				seen.append(r.rid)
		if got.size() < most or out.size() >= most:
			break
	return out
