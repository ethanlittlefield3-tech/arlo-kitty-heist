extends TestCase
## A car that blows up hops, and light things beside a blast are not gone in one picture.

func _kill(c: BigCar) -> void:
	Hit.deal(c, Hit.make(Hit.PILE, 400.0, c.global_position + Vector3(-0.9, 0.7, 0), Vector3.RIGHT))

func run() -> void:
	var y := yard(false)
	await ticks(2)

	# ---- A: the hop
	var rows := [[&"sedan", 0.0, false], [&"sedan", 12.0, true], [&"hatch", 24.0, false], [&"hatch", 36.0, true], [&"bus", 52.0, false], [&"bus", 70.0, true]]
	var cars: Array[BigCar] = []
	for q: Array in rows:
		var c := BigCar.park(q[0], Transform3D(Basis.IDENTITY, Vector3(q[1], 0, -60)))
		y.add_child(c)
		cars.append(c)
	await ticks(90)
	var rest: Array[float] = []
	var high: Array[float] = []
	var vy: Array[float] = []
	var banged: Array[int] = []
	for c in cars:
		rest.append(c.global_position.y)
		high.append(0.0)
		vy.append(-99.0)
		banged.append(-1)
		_kill(c)
	for t in 60 * 5:
		for i in cars.size():
			var c := cars[i]
			# The control cars: their own blast cannot find them.
			if rows[i][2]:
				if c.state == BigCar.BURNING and c.fuse < 0.03:
					c.collision_layer = 0
				elif c.state == BigCar.BURNT:
					c.collision_layer = Layers.LOOSE
		await ticks(1)
		for i in cars.size():
			var c := cars[i]
			if c.state == BigCar.BURNT:
				if banged[i] < 0:
					banged[i] = t
				if t - banged[i] <= 2:
					vy[i] = maxf(vy[i], c.linear_velocity.y)
				high[i] = maxf(high[i], c.global_position.y - rest[i])
	for i in cars.size():
		pass
	check(high[0] > 1.0, "A sedan that blows up hops more than a metre (%.2f m; hidden from its own blast %.2f m)" % [high[0], high[1]])
	check(high[2] > 1.0, "A hatchback that blows up hops more than a metre (%.2f m; hidden from its own blast %.2f m)" % [high[2], high[3]])
	for c in cars:
		c.queue_free()
	await ticks(5)

	# ---- B: light things in a blast
	var barrel := CityThings.put(&"fuel_barrel", Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), y)
	var planks: Array[RigidBody3D] = []
	for k in 6:
		var a := TAU * k / 6.0
		var p := CityThings.put(&"plank", Transform3D(Basis(Vector3.UP, a), Vector3(cos(a), 0.0, sin(a)) * (1.2 + 0.5 * k) + Vector3.UP * 0.06), y)
		planks.append(p)
	var brick := CityThings.put(&"brick_block", Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 1.6)), y)
	await ticks(60)
	Hit.deal(barrel, Hit.make(Hit.PILE, 100.0, barrel.global_position + Vector3.UP * 0.4, Vector3.RIGHT))
	var fast := 0.0
	var each: Array[float] = [0, 0, 0, 0, 0, 0]
	var brick_fast := 0.0
	for t in 90:
		await ticks(1)
		for k in planks.size():
			if is_instance_valid(planks[k]):
				each[k] = maxf(each[k], planks[k].linear_velocity.length())
				fast = maxf(fast, each[k])
		if is_instance_valid(brick):
			brick_fast = maxf(brick_fast, brick.linear_velocity.length())
	check(fast < 60.0, "A plank beside a fuel barrel that blows leaves slower than 60 m/s (%.0f m/s)" % fast)

	# a door and a hood torn off, lying by the car when it goes up
	var c2 := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(40, 0, 40)))
	y.add_child(c2)
	await ticks(60)
	var ids: Array = c2.rip_spots().map(func(d: Dictionary) -> StringName: return d.id)
	var loose: Array[RigidBody3D] = []
	var names: Array[String] = []
	for id: StringName in ids:
		if String(id).begins_with("door") or id == &"hood" or id == &"wheel_0":
			var b := c2.rip_off(id)
			if b:
				loose.append(b)
				names.append("%s %.0f kg" % [id, b.mass])
	await ticks(120)
	_kill(c2)
	var top2: Array[float] = []
	for b in loose:
		top2.append(0.0)
	for t in 60 * 4:
		await ticks(1)
		for k in loose.size():
			if is_instance_valid(loose[k]):
				top2[k] = maxf(top2[k], loose[k].linear_velocity.length())
	var worst := 0.0
	for k in loose.size():
		worst = maxf(worst, top2[k])
	check(worst < 60.0, "What was torn off a car leaves its blast slower than 60 m/s (%.0f m/s)" % worst)
