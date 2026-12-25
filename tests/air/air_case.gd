class_name AirCase
extends TestCase
## What the tests of the air robots share: a yard with houses in it, somebody to throw things, and
## something that pulls.

## Four towers with wide streets, four big blocks, and low houses with roofs to sit on: the middle
## and the size of each.
const TOWERS: Array[Array] = [[Vector3(46, 20, 46), Vector3(26, 40, 26)], [Vector3(-46, 20, 46), Vector3(26, 40, 26)],
	[Vector3(46, 20, -46), Vector3(26, 40, 26)], [Vector3(-46, 20, -46), Vector3(26, 40, 26)]]
const BLOCKS: Array[Array] = [[Vector3(45, 20, 45), Vector3(40, 40, 40)], [Vector3(-45, 20, 45), Vector3(40, 40, 40)],
	[Vector3(45, 20, -45), Vector3(40, 40, 40)], [Vector3(-45, 20, -45), Vector3(40, 40, 40)]]
const ROOFS: Array[Array] = [[Vector3(0, 9, -40), Vector3(24, 18, 14)], [Vector3(0, 7, 40), Vector3(24, 14, 14)],
	[Vector3(-40, 11, 0), Vector3(14, 22, 24)], [Vector3(40, 6, 0), Vector3(14, 12, 24)],
	[Vector3(-34, 8, -34), Vector3(14, 16, 14)], [Vector3(34, 13, 34), Vector3(14, 26, 14)]]

var world: Node3D


## A yard with the stand-in player and these houses. They can not break.
func field(houses := TOWERS) -> Node3D:
	world = yard()
	for h in houses:
		var b := StaticBody3D.new()
		b.collision_layer = Layers.WORLD
		b.collision_mask = 0
		b.set_meta(&"surface", &"concrete")
		_box(b, h[1])
		b.position = h[0]
		world.add_child(b)
	return world


func put(kind: StringName, at: Vector3) -> Robot:
	return Game.spawn(kind, at) as Robot


## Something pulls at a part, as a cable would.
func pull(part: RigidBody3D, toward: Vector3, newtons: float, seconds: float) -> void:
	for i in int(seconds * 60.0):
		if not is_instance_valid(part):
			return
		Phys.pull(part, (toward - part.global_position).normalized() * newtons, part.global_position, 1.0 / 60.0)
		await get_tree().physics_frame


## A block of concrete, thrown.
func throw(kg: float, from: Vector3, at: Vector3, speed: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = kg
	_box(b, Vector3.ONE * pow(kg / 2000.0, 1.0 / 3.0))
	Game.home().add_child(b)
	b.global_position = from
	b.linear_velocity = (at - from).normalized() * speed
	Wreck.adopt(b, &"concrete")
	b.reset_physics_interpolation()
	return b


## True as soon as it is so, false when that takes longer.
func until(so: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


func _box(on: Node3D, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	on.add_child(c)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	on.add_child(m)
