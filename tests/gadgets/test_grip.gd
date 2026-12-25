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


## A wall that counts how often it is torn at.
class Torn extends StaticBody3D:
	var points := 0.0
	func take_hit(h: Hit) -> float:
		points += h.amount
		return h.amount


func run() -> void:
	await _gone()
	await _freed()
	await _shaken_to_pieces()
	await _on_a_spike()
	await _how_big()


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


## Others look through the cables too (the mains, the robots' heads), at any moment of a tick, also
## when what a cable hung on was freed in that very tick.
func _freed() -> void:
	await set_up()
	var b := box(Vector3(3, 1, -8), Vector3.ONE, 200.0)
	var r := robot(Vector3(-4, 0.1, -14))
	await ticks(3)
	for g: Grip in [Grip.on(b, Vector3(3.5, 1, -8), Vector3.RIGHT), Grip.on(r.part(&"leg1"), r.part(&"leg1").global_position, Vector3.RIGHT)]:
		if g.body == b:
			b.free()
		else:
			r.free()
		var told := [g.alive(), g.same(), g.is_rigid(), g.is_robot(), g.is_haulable(), g.comes_out()]
		check(not told.has(true) and g.is_fixed() and g.mass() == INF and g.robot == null, "Something freed answers every question: it is gone and nothing moves it")
		g.vel()
		g.pos()
		g.normal()
		g.push(Vector3.UP)
		g.strain(Vector3.UP * 90000.0, 0.5)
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


## A rail spike goes deep: a cable on it tears far less at the wall than the claws of a clamp do.
func _on_a_spike() -> void:
	await set_up()
	var both: Array[float] = []
	for firm: float in [1.0, Grip.SPIKED]:
		var w := Torn.new()
		y.add_child(w)
		w.global_position = Vector3(0, 2, -10)
		var g := Grip.on(w, Vector3(0, 2, -9.5), Vector3.BACK)
		g.firm = firm
		for i in 120:
			g.strain(Vector3(0, 0, 95000.0), 1.0 / 60.0)
		both.append(w.points)
		w.queue_free()
	check(both[0] > 100.0 and both[1] < both[0] * 0.5, "On a rail spike a cable tears less than half as much at the wall (%.0f and %.0f points in 2 s)" % both)
	await done()


## A part of a robot counts as the whole of it for as long as it is on it. Off, it is a thing of its
## own size, also when somebody has asked before.
func _how_big() -> void:
	await set_up()
	var r := robot(Vector3(-4, 0.1, -14))
	await ticks(3)
	var leg := r.part(&"leg1")
	var whole := GadgetKit.radius(leg)
	near(GadgetKit.radius(r.core), whole, 0.01, "Every part of a robot is as big as the robot (%.1f m)" % whole)
	leg.break_off()
	near(GadgetKit.radius(leg), Vector3(0.3, 0.75, 0.4).length(), 0.02, "A leg that came off is as big as a leg")
	near(GadgetKit.radius(r.core), whole, 0.01, "and the robot is still the robot")
	var drum := box(Vector3(4, 1, -8), Vector3.ONE, 200.0)
	var c := CylinderShape3D.new()
	c.radius = 0.5
	c.height = 3.0
	(drum.get_child(0) as CollisionShape3D).shape = c
	near(GadgetKit.half(drum).distance_to(Vector3(0.5, 1.5, 0.5)), 0.0, 0.01, "A roller is as thick as it is high (%s)" % GadgetKit.half(drum))
	near(GadgetKit.radius(drum), sqrt(2.5), 0.01, "and reaches as far as its rim")
	var ball := box(Vector3(8, 1, -8), Vector3.ONE, 200.0)
	var s := SphereShape3D.new()
	s.radius = 0.7
	(ball.get_child(0) as CollisionShape3D).shape = s
	near(GadgetKit.half(ball).x, 0.7, 0.01, "A ball is as big as a ball")
	near(GadgetKit.radius(ball), 0.7, 0.02, "all round")
	await done()
