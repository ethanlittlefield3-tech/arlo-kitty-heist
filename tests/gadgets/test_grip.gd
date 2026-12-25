extends GadgetBench
## A place something holds on to. Pieces of the city leave the scene while they are still held:
## they break, or go back to the pool. Whoever asks then gets the last place it was, never the
## middle of the map.


## Comes apart the moment it is shaken, as a cracked wall does.
class Shaky extends RigidBody3D:
	func shake(_at: Vector3, _power: float, _delta: float) -> void:
		var p := get_parent()
		if p:
			p.remove_child(self)
			queue_free()


func run() -> void:
	await _gone()
	await _shaken_to_pieces()


func _gone() -> void:
	await set_up()
	var b := box(Vector3(20, 3, -8), Vector3.ONE, 200.0)
	b.freeze = true
	b.rotate_y(0.7)
	await ticks(3)
	var g := Grip.on(b, Vector3(20.5, 3, -8), Vector3.RIGHT)
	var at := g.pos()
	y.remove_child(b)
	check(not g.alive() and not g.same(), "What has left the scene is not held any more")
	check(g.pos().distance_to(at) < 0.01 and g.seen().distance_to(at) < 0.01, "It is remembered where it was last")
	check(g.normal().dot(Vector3.RIGHT) > 0.99 and g.seen_normal().dot(Vector3.RIGHT) > 0.99, "and which way it faced")
	check(Grip.from_hit({"collider": b, "position": at, "normal": Vector3.UP}) == null, "It cannot be taken hold of")
	b.free()
	await done()


func _shaken_to_pieces() -> void:
	await set_up()
	var a := box(Vector3(-4, 1, -12), Vector3(1.5, 2, 1.5), 900.0)
	var b := Shaky.new()
	b.mass = 600.0
	b.collision_layer = Layers.LOOSE
	b.collision_mask = Layers.LOOSE_MASK
	b.add_to_group(&"loose")
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	b.add_child(c)
	y.add_child(b)
	b.global_position = Vector3(5, 0.6, -12)
	await ticks(20)
	look(a.global_position)
	await tap(&"tether")
	look(b.global_position)
	await tap(&"tether")
	await ticks(20)
	check(belt.tether.links.size() == 1, "Two things are tied")
	belt.tether.ring(a, 1.0)
	await ticks(3)
	check(belt.tether.links.is_empty(), "A line whose end is shaken to pieces is gone")
	await done()
