extends ExoCase
## The hook where the exo moves: reel, swing, hang, leap, over the edge.

func aim_at(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(d.y)

func run() -> void:
	await start()
	aim_at(Vector3(0, 30, -30))
	await tap(&"grapple", 10)
	check(exo.grapple.state != ExoGrapple.State.HELD, "the hook finds nothing in the empty sky")
	await ticks(30)
	check(not exo.grapple.out(), "and comes back")

	await start()
	box(Vector3(0, 20, -45), Vector3(20, 40, 10))
	aim_at(Vector3(0, 30, -40))
	await ticks(2)
	check(exo.grapple.can, "a wall in range under the crosshair can be hooked")
	want.grapple = true
	await ticks(19)
	check(exo.grapple.holding(), "the hook bites within a third of a second at 49 m")
	await ticks(50)
	check(exo.velocity.length() > 18.0, "looking at the hook reels it in, fast (%.1f m/s)" % exo.velocity.length())
	await ticks(100)
	check(exo.grapple.hanging, "held, it ends up hanging at the hook")
	check(exo.velocity.length() < 1.0, "and hangs still (%.2f m/s)" % exo.velocity.length())
	check(exo.global_position.y > 25.0, "up there (%.1f m)" % exo.global_position.y)
	want.jump = true
	await ticks(2)
	want.jump = false
	want.grapple = false
	check(exo.velocity.z > 4.0 and exo.velocity.y > 7.0, "jump throws it off the wall again")

	await start(Vector3(0, 0, 0))
	box(Vector3(0, 32, -26), Vector3(30, 2, 3))
	exo.global_position = Vector3(0, 16, 0)
	exo.velocity = Vector3(0, 0, -8)
	aim_at(Vector3(0, 31, -26))
	want.grapple = true
	await ticks(14)
	check(exo.grapple.holding(), "a beam overhead can be hooked in flight")
	exo.eye.pitch = -0.1
	want.move = Vector2(0, 1)
	var fastest := 0.0
	var lowest := 99.0
	var rose := false
	for i in 120:
		await ticks(1)
		fastest = maxf(fastest, exo.velocity.length())
		lowest = minf(lowest, exo.global_position.y)
		if exo.global_position.z < -26.0 and exo.velocity.y > 3.0:
			rose = true
			break
	check(rose, "looking past the hook it swings under it and up the other side")
	check(fastest > 17.0, "a swing gathers speed (%.1f m/s)" % fastest)
	check(lowest > 1.5, "and stays clear of the street (%.1f m)" % lowest)
	var before := exo.velocity.length()
	want.grapple = false
	await ticks(2)
	check(exo.velocity.length() > before - 1.0 and exo.velocity.y > 3.0, "letting go keeps the speed")
	check(exo.air_jumps == exo.tune.air_jumps, "and gives the air jump back")

	await start()
	box(Vector3(0, 6, -22), Vector3(20, 12, 10))
	aim_at(Vector3(0, 11.6, -17))
	want.grapple = true
	for i in 150:
		await ticks(1)
		if exo.on_foot and exo.global_position.y > 11.0:
			break
	check(exo.global_position.y > 11.8, "hooked just under a roof edge it goes over the edge (%.1f m)" % exo.global_position.y)
	want.grapple = false

	await start()
	var cart := AnimatableBody3D.new()
	cart.sync_to_physics = false
	cart.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(4, 4, 4)
	c.shape = s
	cart.add_child(c)
	cart.position = Vector3(0, 9, -20)
	place.add_child(cart)
	aim_at(Vector3(0, 9, -18))
	want.grapple = true
	await ticks(12)
	for i in 130:
		cart.position.x += 6.0 / 60.0
		await ticks(1)
	check(absf(exo.global_position.x - cart.position.x) < 4.0, "a hook in something that moves takes the exo along (%.1f of %.1f)" % [exo.global_position.x, cart.position.x])

	# The force field is a wall you see through.
	await start()
	box(Vector3(0, 10, -20), Vector3(60, 40, 1), Layers.FIELD)
	box(Vector3(0, 20, -45), Vector3(20, 40, 10))
	aim_at(Vector3(0, 12, -40))
	await ticks(2)
	check(not exo.grapple.can, "nothing beyond the force field can be hooked")
	want.grapple = true
	await ticks(30)
	check(not exo.grapple.holding(), "and a shot at it comes back")
