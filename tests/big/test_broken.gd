extends TestCase
## Every big thing is broken to pieces, and its pieces are taken away, while it still moves. What is
## asked here is that nothing reads a body that is gone: not one error, whatever comes first.

const FREE := 1               ## a body of it is freed
const BREAK := 2              ## one of its parts is broken off
const RIP := 3                ## a part of a car is torn off

var caught := PlayCatch.new()
var y: Node3D
var rng := RandomNumberGenerator.new()


func run() -> void:
	OS.add_logger(caught)
	y = yard()
	await ticks(2)
	for i in 4:
		rng.seed = 100 + i
		await _cranes(i)
	_said("crane")
	for i in 4:
		rng.seed = 200 + i
		await _towers(i)
	_said("water tower")
	rng.seed = 300
	await _cars()
	_said("car")
	for i in 4:
		rng.seed = 400 + i
		await _trains(i)
	_said("train")
	OS.remove_logger(caught)


func _said(what: String) -> void:
	var bad := caught.list().filter(func(d: Dictionary) -> bool: return d.kind != "warning")
	for d: Dictionary in bad:
		print("  %d x %s\n      %s" % [d.count, d.text, d.where])
	check(bad.is_empty(), "%s: broken and taken away while it moves, without one error (%d kinds)" % [what, bad.size()])
	caught.found.clear()


## Somebody who is gone himself by the time his blow is counted.
func _by() -> Node3D:
	var n := Node3D.new()
	y.add_child(n)
	n.queue_free()
	return n


func _break(b: BigBody, p: BigPart) -> void:
	var at := b.global_transform * (p.xf * p.middle())
	var h := Hit.make(Hit.PILE, 9000.0, at, Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5), rng.randf_range(-1, 1)).normalized(), _by(), null, 4000.0)
	Hit.deal(b, h)


## Breaks some part of some of them, or takes one away, every few ticks, until nothing is left.
func _havoc(all: Callable, blows: int, gap: int, takes: float) -> void:
	for i in blows:
		var some: Array = (all.call() as Array).filter(func(b: Variant) -> bool: return is_instance_valid(b) and not (b as Node).is_queued_for_deletion())
		if some.is_empty():
			return
		var b: BigBody = some[rng.randi() % some.size()]
		if rng.randf() < takes:
			b.queue_free()
		elif b is BigCar and rng.randf() < 0.5 and not (b as BigCar).rip_spots().is_empty():
			(b as BigCar).rip_off((b as BigCar).rip_spots().pick_random().id, _by())
		elif not b.parts.is_empty():
			_break(b, b.parts[rng.randi() % b.parts.size()])
		await ticks(rng.randi_range(1, gap))


func _bigs() -> Array:
	return get_tree().get_nodes_in_group(&"big").filter(func(b: Node) -> bool: return b is BigBody)


func _clear() -> void:
	for b: Node in _bigs():
		b.queue_free()
	await ticks(3)


func _cranes(i: int) -> void:
	var c := BigThings.make(CityPlans.get_plan(&"crane"), y) as BigCrane
	await ticks(20)
	Phys.push(c.hung, Vector3(0, 0, c.hung.mass * 9.0), c.rope.b_point())
	match i:
		0:
			c.hung.queue_free()          # the load, on its cable
			await ticks(5)
			c.top.queue_free()           # the arm, as it turns
			await ticks(5)
			_break(c.mast, c._mast_part(2))
			await ticks(30)
		1:
			for p in c.top.parts.duplicate():
				if p.tag == &"counterweight" and is_instance_valid(c.top):
					_break(c.top, p)
			c.mast.queue_free()          # it is about to tip over a mast that is gone
			await ticks(150)
		2:
			_break(c.mast, c._mast_part(3))
			await ticks(20)
			if is_instance_valid(c.falling):
				c.falling.queue_free()   # as it falls
			await ticks(70)
	await _havoc(_bigs, 40, 8, 0.25)
	await ticks(90)
	c.queue_free()
	await _clear()


func _towers(i: int) -> void:
	var t := BigThings.make(CityPlans.get_plan(&"water_tower"), y) as BigTower
	await ticks(5)
	t.leak(t.tank.world(Vector3.ZERO))
	if i < 3:
		_break(t.body, t.body.part_tagged(&"leg"))
		await ticks([1, 40, 110][i])
	if i == 1 and is_instance_valid(t.body):
		t.body.queue_free()
	elif is_instance_valid(t.body):
		_break(t.body, t.tank)
	await ticks(3)
	await _havoc(_bigs, 30, 8, 0.25)
	await ticks(90)
	t.queue_free()
	await _clear()


func _cars() -> void:
	for round_ in 3:
		var cars: Array[BigCar] = []
		for k in CarLook.KINDS.size():
			var c := BigCar.park(CarLook.KINDS[k], Transform3D(Basis(Vector3.UP, 0.3 * k), Vector3(k * 7.0 - 20.0, 0.3, 0)))
			y.add_child(c)
			cars.append(c)
		await ticks(2)
		await _havoc(_bigs, 60, 5, 0.12)
		await ticks(200)                 # the fires end in a bang
		await _clear()


func _trains(i: int) -> void:
	var line := Curve3D.new()
	line.add_point(Vector3(-90, 30, 0))
	line.add_point(Vector3(90, 30, 0))
	var deck := StaticBody3D.new()
	deck.collision_layer = Layers.WORLD
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(180, 1, 24)
	s.shape = b
	deck.add_child(s)
	deck.position = Vector3(0, 29.5, 0)
	y.add_child(deck)
	await ticks(2)
	var t := BigThings.train(line, y)
	t.call_now()
	await ticks(60)
	check(t.running, "Train %d runs" % i)
	match i:
		0: t.wagons[0].queue_free()      # its engine, on the way
		1:
			t._derail()
			await ticks(10)
			t.wagons[0].queue_free()
			t.wagons[1].queue_free()
		2:
			_break(t.wagons[3], t.wagons[3].part_tagged(&"cistern"))
			await ticks(20)
			t.wagons[3].queue_free()     # while it burns
	await _havoc(_bigs, 50, 8, 0.2)
	await ticks(200)
	t.queue_free()
	deck.queue_free()
	await _clear()
