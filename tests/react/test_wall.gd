extends ReactCase
## A robot and what stands in its way: heavy ones go through, light ones do not.


func run() -> void:
	y = yard(false)
	Game.arena = y
	# Three bays wide and deep, two storeys; its front stands at z = -10 or so.
	var house := Breakable.build(ToyBuilding.plan(3, 3, 2, Transform3D(Basis.IDENTITY, Vector3(0, 0, -30))), y)
	Wreck.prepare()
	var small := Breakable.build(ToyBuilding.plan(1, 1, 1, Transform3D(Basis.IDENTITY, Vector3(40, 0, -30)), &"toy_small"), y)
	Wreck.prepare()
	await ticks(20)
	print("house %s, small %s" % [house.bounds if &"bounds" in house else "", small.bounds if &"bounds" in small else ""])
	var heavy := walker(Vector3(0, 0.1, 0), 12000.0, Vector3(0, 0, -100))
	var light := walker(Vector3(40, 0.1, -8), 900.0, Vector3(40, 0, -100))
	light.react.smash = 0.0
	light.react.top_speed = 6.0
	heavy.walk = Vector3(0, 0, -6)
	light.walk = Vector3(0, 0, -6)
	var ran := [0, 0]
	heavy.react.ran_into.connect(func(_a: Vector3, _d: Vector3, through: bool) -> void: ran[0 if through else 1] += 1)
	var t := 0
	for i in 480:
		await ticks(1)
		t = i
		if heavy.global_position.z < -46.0:
			break
	print("heavy z %.1f after %.1f s, broke %d times, bounced %d, loose %d" % [heavy.global_position.z, t / 60.0, ran[0], ran[1], Wreck.live.size()])
	check(ran[0] > 0, "A heavy robot breaks a wall by walking into it")
	check(heavy.global_position.z < -26.0, "And comes through to the other side of it (z %.1f)" % heavy.global_position.z)
	check(light.global_position.z > -30.0, "A light one is stopped by the same wall (z %.1f)" % light.global_position.z)
	y.queue_free()
	await ticks(2)
