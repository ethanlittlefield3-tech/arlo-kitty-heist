extends GadgetReal
## The gadgets on the city's real buildings.

var b: Breakable


func run() -> void:
	await _line_in_one_storey()
	await _hands_in_a_wall()
	await _fork_in_a_pillar()
	await _car_through_a_pillar()
	await _car_tied_to_a_wall()
	await _fork_in_a_car()
	await all_done()


func _fresh(at: Vector3, id: StringName) -> void:
	await start(at)
	b = house(id)
	await ticks(20)


func _broken(role: int) -> int:
	var n := 0
	for p in b.count:
		n += int(b.role[p] == role and b.state[p] != Breakable.WHOLE)
	return n


## The front of the Exchange: pillars at x = 0, 7, 14, 21, their faces at z = -15.3.
func _line_in_one_storey() -> void:
	await _fresh(Vector3(0, 0, -4), &"exchange")
	look(Vector3(-6.8, 2.0, -15.5))
	await click(&"tether")
	look(Vector3(6.8, 2.0, -15.5))
	await click(&"tether")
	await ticks(90)
	check(belt.tether.links.size() == 1, "A line between two pillars of one storey holds (%d)" % belt.tether.links.size())
	var r := (load("res://tests/gadgets/bench_robot.gd") as GDScript).new() as Robot
	r.position = Vector3(3.5, 0.1, -11.0)
	place.add_child(r)
	await ticks(20)
	r.set(&"walk", Vector3(0, 0, -5.0))
	await ticks(120)
	check((r.get(&"trips") as Array).size() > 0, "and a robot that walks into it falls over it")


func _hands_in_a_wall() -> void:
	await _fresh(Vector3(53.7, 0, -60.5), &"garage")
	var wall := -1
	var best := INF
	for p in b.count:
		if b.role[p] == Breakable.WALL and b.level[p] == 0 and b.box[p].size.x > 4.0:
			var d := b.box[p].get_center().distance_to(Vector3(80, 1, -60))
			if d < best:
				best = d
				wall = p
	var c := b.box[wall].get_center()
	exo.global_position = Vector3(c.x, 0.05, c.z + (6.0 if c.z > -86.0 else -6.0))
	await ticks(10)
	look(c)
	press(&"guard")
	var one := 0
	while belt.palm.held.is_empty() and one < 200:
		await ticks(1)
		one += 1
	check(one < 60, "Held at a real wall, the palm has a piece of it in %d ticks" % one)
	await ticks(110)
	check(belt.palm.held.size() >= 3, "and goes on pulling: %d pieces, %.0f kg" % [belt.palm.held.size(), belt.palm.weight()])
	press(&"guard", false)
	await ticks(20)


func _fork_in_a_pillar() -> void:
	await _fresh(Vector3(0, 0, -4), &"exchange")
	look(Vector3(7.0, 2.2, -16))
	await click(&"resonator")
	await ticks(330)
	check(_broken(Breakable.COLUMN) >= 1, "One fork takes a real pillar down")


func _car_through_a_pillar() -> void:
	await _fresh(Vector3(0, 0, 4), &"exchange")
	var c := car(Vector3(2, 0, -5), 0.2)
	await ticks(10)
	look(c.global_position + Vector3.UP * 0.6)
	press(&"grapple")
	await ticks(60)
	look(Vector3(7, 2.2, -16))
	await ticks(30)
	press(&"grapple", false)
	await ticks(60)
	check(_broken(Breakable.COLUMN) >= 1, "A car thrown at a real pillar breaks it")
	check(exo.hull == exo.tune.hull, "from where it does not hurt the thrower")


func _car_tied_to_a_wall() -> void:
	await _fresh(Vector3(0, 0, -4), &"exchange")
	var c := car(Vector3(6, 0, -8), 0.4)
	await ticks(10)
	look(c.global_position + Vector3.UP * 0.6)
	await click(&"tether")
	look(Vector3(-7, 3.0, -16))
	await click(&"tether")
	await ticks(90)
	check(_broken(Breakable.COLUMN) + _broken(Breakable.WALL) >= 1, "A car tied to a building flies into it and breaks it")


## A car is as loose as a stone: it hums, and goes off where it lands.
func _fork_in_a_car() -> void:
	await start(Vector3(0, 0, 4))
	var c := car(Vector3(1, 0, -7), 0.5)
	await ticks(20)
	var g := Grip.on(c, c.global_position + Vector3.UP)
	check(g.is_rigid() and not g.is_fixed(), "A real car counts as a loose thing")
	look(c.global_position + Vector3.UP * 0.7)
	await click(&"resonator")
	await ticks(20)
	check(belt.resonator.forks.size() == 1 and belt.resonator.forks[0].loose, "and hums when a fork sits on it")
	press(&"grapple")
	await ticks(50)
	check(belt.haul.is_active(), "also on the hook")
	press(&"grapple", false)
	await ticks(5)
