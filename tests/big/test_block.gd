extends TestCase
## The big things in the real city: they reach each other and the buildings.

func run() -> void:
	var city := (load("res://city/city.tscn") as PackedScene).instantiate() as Node3D
	add_child(city)
	Game.arena = self
	await ticks(90)
	var crane := get_tree().get_first_node_in_group(&"crane") as BigCrane
	var tower := get_tree().get_first_node_in_group(&"water_tower") as BigTower
	var train := get_tree().get_first_node_in_group(&"train") as BigTrain
	check(crane != null and tower != null and train != null, "The city has a crane, a water tower and a train")
	if crane == null or tower == null or train == null:
		return
	train.auto = false
	var cars := get_tree().get_nodes_in_group(&"car")
	check(cars.size() > 25, "Cars stand about (%d)" % cars.size())
	var awake := cars.filter(func(c: BigCar) -> bool: return not c.sleeping).size()
	check(awake == 0, "All of them sleep (%d awake)" % awake)
	check(cars.all(func(c: BigCar) -> bool: return c.state == BigCar.FINE and c.parts[0].hp == c.parts[0].max_hp), "None is hurt by being parked")

	train.call_now()
	var y0 := 0.0
	for i in 60 * 34:
		await ticks(1)
		if train.broken or not train.running and i > 10:
			break
	check(not train.broken and not train.running, "The train goes through the whole block and out again")

	var hits := [0]
	var on_broke := func(_at: Vector3, _r: int, _s: StringName, _z: float, b: Node) -> void: hits[0] += 0 if b is BigBody else 1
	Wreck.broke.connect(on_broke)
	# The crane onto the unfinished tower beside it.
	Hit.deal(crane.mast, Hit.make(Hit.SPIKE, 400.0, crane.global_transform * Vector3(1.0, 6, 0), Vector3(-1, 0, 0.0)))
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 60 * 12:
		await ticks(1)
		var t := Time.get_ticks_usec()
		worst = maxf(worst, (t - t0) / 1000.0)
		t0 = t
	check(hits[0] > 14, "A falling crane breaks what it falls on (%d parts)" % hits[0])
	print("worst tick while the crane fell: %.0f ms" % worst)
	Wreck.broke.disconnect(on_broke)

	# A piece of the line goes, and the train with it.
	var at := Vector3(44, 9.0, -30)
	for i in 4:
		Wreck.blast(at, 7.0, 900.0)
		await ticks(20)
	await ticks(120)
	check(not train.whole(), "The viaduct can be broken")
	train.call_now()
	for i in 60 * 40:
		await ticks(1)
		if train.wrecks:
			break
	check(train.wrecks.size() >= 5, "The train comes off where the line is gone")
	worst = 0.0
	Hit.deal(tower.body, Hit.make(Hit.SPIKE, 300.0, tower.global_transform * Vector3(-5, 3, -5), Vector3.LEFT))
	for i in 60 * 8:
		await ticks(1)
	check(tower.burst, "The water tower bursts on the square")
	for n: BigBody in get_tree().get_nodes_in_group(&"big"):
		y0 = minf(y0, (n.global_transform * n.center_of_mass).y)
	check(y0 > -3.0, "Nothing fell out of the world (%.1f)" % y0)
