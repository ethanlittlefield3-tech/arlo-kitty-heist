extends GadgetBench


func run() -> void:
	await _together()
	await _hang()
	await _chain()
	await _tear()
	await _trip()
	await _own_feet()
	await _snatched()
	await _limits()
	await _quick()
	await _pulled_tight()
	await _drawn_out()


## Pulled into each other they stay together, but the winch no longer squeezes them with all it has.
func _pulled_tight() -> void:
	await set_up()
	var a := car(Vector3(-8, 0.5, -20), 1.2)
	var b := box(Vector3(6, 1.5, -20), Vector3(3, 3, 3), 5000.0)
	await ticks(20)
	await _link(a.global_position, b.global_position + Vector3.UP)
	await ticks(120)
	var l: Tether.Link = belt.tether.links[0]
	var force := 0.0
	var gap := l.cable.gap()
	for i in 60:
		await ticks(1)
		force = maxf(force, l.cable.tension)
	check(gap < 4.0 and force < 32000.0, "A car pulled against a block is only held there from then on (%.0f kN)" % (force / 1000.0))
	Phys.push(a, Vector3(-1400.0 * 16.0, 1400.0 * 3.0, 0), GadgetKit.middle(a))
	var most := 0.0
	var pull := 0.0
	for i in 40:
		await ticks(1)
		most = maxf(most, l.cable.gap())
		pull = maxf(pull, l.cable.tension)
	await ticks(100)
	check(most > gap + 0.8 and pull > 60000.0 and l.cable.gap() < gap + 1.2, "and pulled back with all it has when a knock parts them (%.1f, %.1f, %.1f m)" % [gap, most, l.cable.gap()])
	await done()
	# Something heavy that hangs in its place is carried, not dropped.
	await set_up()
	post(Vector3(0, 15, -16), Vector3(8, 1, 8))
	var slab := box(Vector3(0, 0.5, -16), Vector3(3, 0.6, 3), 4500.0)
	await ticks(20)
	await _link(slab.global_position + Vector3(0, 0, 1.0), Vector3(0, 14.6, -12.5))
	await ticks(220)
	var low := INF
	for i in 150:
		await ticks(1)
		low = minf(low, slab.global_position.y)
	check(low > 11.0, "4.5 t pulled up under a beam stay up there (%.1f m)" % low)
	await done()


## What cannot follow (stuck behind something) holds the train back only so long: the cable snaps.
func _drawn_out() -> void:
	await set_up()
	post(Vector3(-3, 3, -16), Vector3(1, 6, 8))
	var stuck := box(Vector3(-5, 1.5, -16), Vector3(2, 2, 4), 2000.0)
	stuck.freeze = false
	var train := AnimatableBody3D.new()
	train.collision_layer = Layers.WORLD
	train.sync_to_physics = false
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(4, 3, 3)
	c.shape = s
	train.add_child(c)
	train.position = Vector3(3, 1.6, -16)
	y.add_child(train)
	await ticks(20)
	exo.global_position = Vector3(0, 0, 6)
	await ticks(2)
	look(Vector3(-5, 1.5, -14.0))
	await tap(&"tether")
	await ticks(20)
	look(Vector3(3, 1.6, -14.5))
	await tap(&"tether")
	await ticks(20)
	check(belt.tether.links.size() == 1, "A crate behind a post is tied to something that drives off")
	var far := 0.0
	for i in 400:
		train.global_position.x += 25.0 / 60.0
		await ticks(1)
		if belt.tether.links.is_empty():
			break
		far = maxf(far, belt.tether.links[0].cable.gap())
	check(belt.tether.links.is_empty() and far > 20.0 and far < 70.0, "The cable is drawn out, and snaps before it lies across the whole city (%.0f m)" % far)
	await done()


func _link(a: Vector3, b: Vector3) -> void:
	look(a)
	await tap(&"tether")
	await ticks(30)
	look(b)
	await tap(&"tether")
	await ticks(20)


func _together() -> void:
	await set_up()
	var a := car(Vector3(-9, 0.5, -20))
	var r := robot(Vector3(10, 0.1, -22))
	await ticks(20)
	await _link(a.global_position, r.center())
	check(belt.tether.links.size() == 1, "Press on two things: a cable ties them together")
	var top := 0.0
	var pulled := 10.0
	for i in 110:
		await ticks(1)
		top = maxf(top, a.linear_velocity.length())
		pulled = minf(pulled, r.global_position.x)
	check(a.global_position.distance_to(r.global_position) < 5.5, "And pulls them into each other by itself (%.1f m apart)" % a.global_position.distance_to(r.global_position))
	check(top > 10.0, "Fast enough to hurt (%.1f m/s)" % top)
	check(r.lines == 1, "The robot knows a cable is on it")
	check(pulled < 9.5, "The lighter one comes further, but the robot is pulled too (%.1f m)" % (10.0 - pulled))
	await tap(&"cut")
	await ticks(3)
	check(belt.tether.links.is_empty() and belt.tether.open == null, "The cut button lets every cable go")
	await done()
	await set_up()
	a = car(Vector3(-9, 0.5, -20))
	await ticks(20)
	look(a.global_position)
	await tap(&"tether")
	await ticks(20)
	check(belt.tether.open != null, "After the first press the other end is in your hand")
	look(Vector3(0, 60, 10))
	await tap(&"tether")
	check(belt.tether.open == null, "Press at nothing and it is let go")
	await done()


func _hang() -> void:
	await set_up()
	post(Vector3(0, 15, -20), Vector3(12, 1, 1))
	var c := car(Vector3(7, 0.5, -20))
	await ticks(20)
	await _link(c.global_position + Vector3(0, 0.3, 0), Vector3(0, 15, -20))
	check(belt.tether.links.size() == 1, "A car can be tied to a beam high up")
	if belt.tether.links.size() == 1:
		var l: Tether.Link = belt.tether.links[0]
		await ticks(60)
		await tap(&"reel_out")
		await tap(&"reel_out")
		Phys.push(c, Vector3(4000, 0, 0), GadgetKit.middle(c))
		await ticks(60)
		var rest := l.cable.rest
		var worst := 0.0
		var swing := 0.0
		for i in 240:
			await ticks(1)
			worst = maxf(worst, l.cable.gap() - rest)
			swing = maxf(swing, absf(c.linear_velocity.x))
		check(c.global_position.y > 1.5, "It is pulled up and hangs in the air")
		check(worst < 0.35, "The cable does not stretch like rubber (%.2f m at most)" % worst)
		check(swing > 0.5, "It swings like a pendulum")
	await done()


func _chain() -> void:
	await set_up()
	var cars: Array[RigidBody3D] = []
	for i in 4:
		cars.append(car(Vector3(-15 + i * 9, 0.5, -24), PI * 0.5))
	await ticks(20)
	for i in 3:
		await _link(cars[i].global_position, cars[i + 1].global_position)
	check(belt.tether.links.size() == 3, "Things can be tied in a chain")
	await ticks(120)
	var from := cars[0].global_position
	for i in 90:
		Phys.push(cars[3], Vector3(150000, 0, 0) / 60.0, cars[3].global_position)
		await ticks(1)
	check(cars[0].global_position.x > from.x + 2.0, "Pull one and the whole chain comes along (%.1f m)" % (cars[0].global_position.x - from.x))
	await done()


func _tear() -> void:
	await set_up()
	var w := wall(Vector3(0, 0, -20))
	var c := car(Vector3(12, 0.5, -14))
	c.mass = 6000.0
	await ticks(20)
	await _link(Vector3(1.0, 5.0, -20), c.global_position)
	await ticks(150)
	check(w.parts.size() < 24, "A cable that pulls hard tears a piece out of a wall")
	check(belt.tether.links.size() == 1 and belt.tether.links[0].a.is_rigid(), "And keeps hold of the piece")
	await done()


func _trip() -> void:
	await set_up()
	post(Vector3(-8, 1, -20), Vector3(1, 6, 1))
	post(Vector3(8, 1, -20), Vector3(1, 6, 1))
	await ticks(5)
	await _link(Vector3(-7.6, 0.9, -20), Vector3(7.6, 0.9, -20))
	var r := robot(Vector3(0, 0.05, -28))
	r.walk = Vector3(0, 0, 5)
	await ticks(260)
	check(r.trips.size() == 1, "A robot that walks into a line across the street trips over it once (%d)" % r.trips.size())
	await done()


## Leg to leg: the first step it takes, it lies there, and the cable is gone.
func _own_feet() -> void:
	await set_up()
	var r := robot(Vector3(0, 0, -9))
	await ticks(10)
	await _link(r.part(&"leg-1").global_position, r.part(&"leg1").global_position)
	await ticks(20)
	check(belt.tether.links.size() == 1, "A robot's one leg can be tied to its other (%d)" % belt.tether.links.size())
	check(r.trips.is_empty() and r.parts.size() == 4 and r.velocity().length() < 3.0, "Standing still it stays up and in one piece (%d parts, %.1f m/s)" % [r.parts.size(), r.velocity().length()])
	r.walk = Vector3(3.0, 0, 0)
	await ticks(60)
	check(r.trips.size() == 1, "The first steps it takes it falls over them (%d)" % r.trips.size())
	check(belt.tether.links.is_empty(), "and the cable snaps with the fall")
	await done()


## A cable on a small part of a robot, snatched: the part is held by a servo, and the sums must not
## jerk it to and fro harder every tick.
func _snatched() -> void:
	await set_up()
	var r := robot(Vector3(0, 0, -9))
	var b := box(Vector3(6, 1.2, -9), Vector3(1.6, 1.6, 1.6), 1500.0)
	await ticks(15)
	await _link(r.part(&"head").global_position, b.global_position)
	var fast := 0.0
	var hard := 0.0
	for i in 90:
		if i == 8:
			b.linear_velocity = Vector3(40, 6, 0)
		await ticks(1)
		fast = maxf(fast, r.velocity().length())
		for l in belt.tether.links:
			hard = maxf(hard, l.cable.tension)
	check(hard < 400000.0, "A snatched cable pulls a robot by the head with what the neck can bear (%.0f kN)" % (hard / 1000.0))
	check(fast < 25.0, "and does not shoot it across the street (%.0f m/s)" % fast)
	await done()


func _limits() -> void:
	await set_up()
	var things: Array[RigidBody3D] = []
	for i in 10:
		things.append(box(Vector3(-13.5 + i * 3.0, 0.5, -18), Vector3.ONE, 200.0))
	await ticks(20)
	for i in 9:
		belt.charges = GadgetBelt.CHARGES
		await _link(things[i].global_position, things[i + 1].global_position)
	check(belt.tether.links.size() == Tether.MOST, "At most %d cables: the oldest goes first" % Tether.MOST)
	things[5].queue_free()
	await ticks(5)
	check(belt.tether.links.size() == Tether.MOST - 2, "A cable whose end is gone goes too")
	look(Vector3(0, 60, 10))
	await tap(&"tether")
	check(belt.tether.open == null, "Fired at the sky, nothing happens")
	await done()


## Two presses in a row, the second while the first end is still in the air.
func _quick() -> void:
	await set_up()
	var a := car(Vector3(-14, 0.5, -40))
	var b := car(Vector3(14, 0.5, -42))
	await ticks(20)
	look(a.global_position)
	await tap(&"tether", 1)
	look(b.global_position)
	await tap(&"tether", 1)
	check(belt.tether.ready_in() == 0.0 and belt.tether.pays(), "The tether is ready again at once")
	await ticks(30)
	check(belt.tether.links.size() == 1, "Two quick presses tie two things (%d)" % belt.tether.links.size())
	var ways := {}
	var near := INF
	for i in 120:
		await ticks(1)
		near = minf(near, a.global_position.distance_to(b.global_position))
		ways[a.get_meta(&"way", &"")] = true
	check(near < 6.0, "and pull them together (%.1f m)" % near)
	check(ways.has(&"winch"), "What a tether pulls counts as a way of its own")
	await done()
