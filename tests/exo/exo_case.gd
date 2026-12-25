class_name ExoCase
extends TestCase
## A yard with the real exo in it, driven by script, and things to climb, kick and strike.

var place: Node3D
var exo: Exo
var want := ExoInput.new()
var seen: Array[StringName] = []

func start(at := Vector3.ZERO, yaw := 0.0) -> void:
	if place != null:
		place.free()
		await get_tree().physics_frame
	place = yard(false)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	exo.position = at
	place.add_child(exo)
	exo.eye.yaw = yaw
	want.clear()
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		i.move = want.move
		i.jump = want.jump
		i.thrust = want.thrust
		i.grapple = want.grapple
		i.pile = want.pile
		i.plate = want.plate
		i.turn = want.turn
	seen.clear()
	exo.jumped.connect(func(k: StringName) -> void: seen.append(k))
	await ticks(20)

func box(at: Vector3, size: Vector3, layer := Layers.WORLD) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	place.add_child(b)
	return b

func crate(at: Vector3, kg: float, size := 0.8) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = kg
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	b.add_to_group(&"loose")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3.ONE * size
	c.shape = s
	b.add_child(c)
	b.position = at
	place.add_child(b)
	return b

func target(at: Vector3, size := Vector3(2, 3, 2)) -> Dummy:
	var d := Dummy.new()
	d.collision_layer = Layers.ROBOTS
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	d.add_child(c)
	d.position = at
	d.add_to_group(&"robots")
	place.add_child(d)
	return d

## Presses a button for some ticks.
func tap(what: StringName, n := 2) -> void:
	want.set(what, true)
	await ticks(n)
	want.set(what, false)

func flat_speed() -> float:
	return Vector2(exo.velocity.x, exo.velocity.z).length()

class Dummy extends StaticBody3D:
	var hits: Array[Hit] = []
	var dead := false

	func take_hit(h: Hit) -> float:
		hits.append(h)
		return h.amount

	func total() -> float:
		var t := 0.0
		for h in hits:
			t += h.amount
		return t

	func of(kind: StringName) -> Array[Hit]:
		return hits.filter(func(h: Hit) -> bool: return h.kind == kind)
