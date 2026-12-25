extends GadgetBench


func run() -> void:
	await _together()
	await _hang()
	await _chain()
	await _tear()
	await _trip()
	await _limits()
	await _quick()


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


func _limits() -> void:
	await set_up()
	var things: Array[RigidBody3D] = []
	for i in 10:
		things.append(box(Vector3(-13.5 + i * 3.0, 0.5, -18), Vector3.ONE, 200.0))
	await ticks(20)
	for i in 9:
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
	check(belt.tether.ready01() == 1.0, "The tether is ready again at once")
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
