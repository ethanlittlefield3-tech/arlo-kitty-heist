extends TestCase

func _bot(y: Node3D, at: Vector3) -> Node3D:
	var b := Game.spawn(&"no_such_robot", at)
	b.set(&"target", null)
	return b

func _deck(y: Node3D, x0: float, x1: float) -> StaticBody3D:
	var d := StaticBody3D.new()
	d.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(x1 - x0, 0.6, 6)
	c.shape = s
	d.add_child(c)
	d.position = Vector3((x0 + x1) * 0.5, 4.7, 0)
	y.add_child(d)
	return d

func run() -> void:
	_from_afar()
	var y := yard()
	var line := Curve3D.new()
	line.add_point(Vector3(-150, 5, 0))
	line.add_point(Vector3(150, 5, 0))
	var a := _deck(y, -160, 40)
	var b := _deck(y, 40, 160)
	await ticks(5)
	var t := BigThings.train(line, y)
	t.auto = false
	check(not t.running, "No train before its time")
	var bot := _bot(y, Vector3(-60, 5.05, 0))
	var car := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(-100, 5.05, 0)))
	y.add_child(car)
	y.exo.global_position = Vector3(-20, 0.1, 30)
	# Something loose in the middle of the world, where a wagon must never pass.
	await ticks(3)
	var stones: Array[RigidBody3D] = []
	for k in 12:
		var stone := RigidBody3D.new()
		var block := CollisionShape3D.new()
		block.shape = BoxShape3D.new()
		stone.add_child(block)
		stone.mass = 200.0
		stone.collision_layer = Layers.LOOSE
		stone.collision_mask = Layers.LOOSE_MASK
		stone.position = Vector3(-1.4 + 1.4 * (k % 3), 0.5 + 1.0 * (k / 6), -5.0 + 3.0 * (k / 3))
		y.add_child(stone)
		stones.append(stone)
	await ticks(20)
	t.call_now()
	var fastest := 0.0
	var slowest := 0.0
	var after := 0
	for i in 120:
		var t0 := Time.get_ticks_usec()
		await ticks(1)
		slowest = maxf(slowest, (Time.get_ticks_usec() - t0) / 1000.0)
		for q in stones:
			fastest = maxf(fastest, q.linear_velocity.length())
		after += 1 if t.running else 0
		if after > 15:
			break
	print("slowest tick while the train is put together: %.1f ms" % slowest)
	check(fastest < 8.0, "A new train throws nothing in the middle of the city (%.1f m/s)" % fastest)
	for q in stones:
		q.queue_free()
	check(t.running and t.wagons.size() == 6, "A train of six comes when it is called")
	near(t.wagons[1].global_position.distance_to(t.wagons[0].global_position), TrainLook.GAP, 0.05, "The wagons follow each other")
	await ticks(60 * 5)
	check(not is_instance_valid(bot) or bot.dead, "A robot on the rails is hit by the whole train")
	check(car.state != BigCar.FINE, "A car on the rails goes up in flames")
	check(not t.broken, "It does not stop for either")

	# Riding.
	var roof := t.wagons[4]
	y.exo.global_position = roof.global_transform * Vector3(0, 4.2, 0)
	y.exo.velocity = Vector3.ZERO
	await ticks(50)
	var on := roof.global_transform.affine_inverse() * (y.exo.global_position as Vector3)
	check(on.y > 3.0 and absf(on.x) < 1.6 and absf(on.z) < 7.5, "The player can ride on the roof (%s)" % on.round())
	y.exo.global_position = Vector3(0, 0.1, 60)
	await ticks(60 * 14)
	check(not t.running and t.wagons.is_empty(), "It leaves, and is gone")

	# A rail that is gone.
	b.queue_free()
	await ticks(3)
	var under := [_bot(y, Vector3(62, 0, 0)), _bot(y, Vector3(68, 0, 0)), _bot(y, Vector3(74, 0, 0))]
	t.call_now()
	for i in 60 * 14:
		await ticks(1)
		if t.broken:
			break
	check(t.broken, "A missing piece of rail throws it off")
	near(t.at, 190.0, 6.0, "It leaves the line where the rail ends")
	await ticks(60 * 9)
	check(not t.running and t.wrecks.size() == 6, "All its wagons end as wrecks")
	var down := t.wrecks.filter(func(w: BigBody) -> bool: return (w.global_transform * w.center_of_mass).y < 5.0).size()
	check(down >= 3, "They pile up in the street (%d of 6)" % down)
	var hit := under.filter(func(r: Variant) -> bool: return not is_instance_valid(r) or r.dead).size()
	check(hit >= 1, "Robots in the street end under it (%d of 3)" % hit)
	t.call_now()
	await ticks(60)
	check(not t.running, "On broken rails no second train comes")
	a.queue_free()

	# Something too heavy.
	for w in t.wrecks:
		w.queue_free()
	t.queue_free()
	var line2 := Curve3D.new()
	line2.add_point(Vector3(-150, 0.05, -80))
	line2.add_point(Vector3(150, 0.05, -80))
	var t2 := BigThings.train(line2, y)
	t2.auto = false
	var block := RigidBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(3, 3, 3)
	block.add_child(c)
	block.mass = 9000.0
	block.position = Vector3(-60, 1.6, -80)
	y.add_child(block)
	Wreck.adopt(block, &"concrete")
	await ticks(5)
	t2.call_now()
	await ticks(60 * 6)
	check(t2.broken or t2.wrecks.size() > 0, "Nine tonnes on the rails throw it off")
	await ticks(60 * 6)
	var lowest := 0.0
	for w in t2.wrecks:
		lowest = minf(lowest, (w.global_transform * w.center_of_mass).y)
	check(lowest > -1.0, "No wagon falls through the street")

	# The tank wagon, shot at while it runs.
	var last := BigThings.train(CityPlans.rail(), y)
	last.auto = false
	last.call_now()
	await ticks(60)
	var tank: BigBody = last.wagons[last.MAKE_UP.find(&"cistern")]
	var big := tank.part_tagged(&"cistern")
	var h := Hit.make(Hit.SPIKE, 2000.0, tank.global_transform * (big.xf * big.middle()), Vector3.LEFT)
	Hit.deal(tank, h)
	check(tank.cutter.is_null() and big.hp > 1000.0, "A holed tank wagon burns before it goes up")
	check(not last.broken, "The train runs on while it burns")
	await ticks(75)
	check(last.broken, "The bang throws the train off the line")

	# A wagon broken to pieces is freed while the train still counts on it.
	for i in last.wagons.size():
		if is_instance_valid(last.wagons[i]):
			last.wagons[i].queue_free()
			break
	await ticks(60 * 12)
	check(not last.running and last.wagons.is_empty(), "A wagon that is broken to pieces does not hold the others up")
	last.queue_free()
	var line3 := Curve3D.new()
	line3.add_point(Vector3(-60, 40, 120))
	line3.add_point(Vector3(60, 40, 120))
	_deck(y, -70, 70).position += Vector3(0, 35, 120)
	await ticks(3)
	var t3 := BigThings.train(line3, y)
	t3.auto = false
	t3.wait = 1.4
	t3.auto = true
	await ticks(20)
	check(t3.wagons.size() == 6 and not t3.running, "The next train stands ready before its time")
	t3.wagons[2].queue_free()
	await ticks(90)
	check(not t3.running and t3.wait > 10.0, "One of its wagons is gone before it sets off: no train this time")
	t3.wait = 1.0
	await ticks(90)
	check(t3.running and t3.wagons.size() == 6, "And the one after is whole again")


func _from_afar() -> void:
	var m := TrainLook._mesh(&"engine")
	var a := MeshCut.arrays(m)
	for l: PackedInt32Array in m.get_meta(&"simpler", []):
		var glass := 0
		for i in l:
			glass += int(int((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i].x + 0.5) == BigShape.GLASS)
		check(glass > 0 and l.size() < (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 2, "From afar the engine is much lighter and keeps its windows (%d triangles)" % (l.size() / 3))
