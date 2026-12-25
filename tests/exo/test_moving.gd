extends ExoCase
## Running, jumping, walls, thrust, stepping and climbing.

func run() -> void:
	await start()
	check(exo.on_foot, "it stands on the ground")
	near(exo.global_position.y, 0.0, 0.06, "its feet are at the ground")
	await _bounce()

	want.move = Vector2(0, 1)
	await ticks(40)
	near(flat_speed(), exo.tune.run, 0.4, "running forward reaches running speed within two thirds of a second")
	check(exo.global_position.z < -3.0, "forward is the way it looks")
	want.move = Vector2.ZERO
	await ticks(24)
	check(flat_speed() < 0.3, "letting go of the stick stops it within half a second")

	await start()
	want.jump = true
	var top := 0.0
	for i in 60:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	want.jump = false
	check(top > 2.2 and top < 3.2, "a held jump goes about 2.6 m up (%.2f)" % top)

	await start()
	await tap(&"jump", 4)
	top = 0.0
	for i in 60:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	check(top > 1.2 and top < 2.4, "a short tap jumps lower (%.2f)" % top)

	await start()
	want.jump = true
	await ticks(18)
	want.jump = false
	await ticks(2)
	want.jump = true
	top = 0.0
	for i in 80:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	want.jump = false
	check(top > 4.8, "a double jump clears a storey (%.2f of 4.6 m)" % top)
	check(seen == [&"jump", &"double"], "one jump from the ground and one in the air, no more")
	want.jump = true
	await ticks(2)
	want.jump = false
	await ticks(90)
	check(exo.on_foot, "it comes down again")

	await start(Vector3.ZERO)
	box(Vector3(3.0, 6, -4), Vector3(1, 12, 30))
	box(Vector3(-3.0, 6, -4), Vector3(1, 12, 30))
	want.move = Vector2(1, 0)
	want.jump = true
	await ticks(16)
	want.jump = false
	await ticks(6)
	want.jump = true
	await ticks(2)
	want.jump = false
	check(seen.has(&"wall"), "jump at a wall in the air kicks off it")
	check(exo.velocity.x < -5.0, "a wall kick throws it away from the wall")
	check(exo.velocity.y > 7.0, "a wall kick goes up")
	want.move = Vector2(-1, 0)
	await ticks(22)
	want.jump = true
	await ticks(3)
	want.jump = false
	check(seen.count(&"wall") == 2, "wall kicks chain between two walls")
	check(exo.global_position.y > 4.0, "two kicks climb over 4 m (%.2f)" % exo.global_position.y)

	await start()
	await tap(&"thrust", 2)
	check(flat_speed() > 23.0, "thrust with no stick goes forward at once (%.1f m/s)" % flat_speed())
	near(exo.charges, 2.0, 0.3, "a thrust costs one charge")
	var z := exo.global_position.z
	await ticks(30)
	check(exo.global_position.z < z - 5.0, "half a second later it has gone over 5 m")
	await ticks(200)
	near(exo.charges, 3.0, 0.01, "the charges come back")
	check(flat_speed() < 0.5, "and it stands still again")

	await start()
	exo.eye.pitch = 0.9
	want.jump = true
	await ticks(10)
	want.jump = false
	want.move = Vector2(0, 1)
	await tap(&"thrust", 2)
	check(exo.velocity.y > 14.0, "looking up and thrusting in the air goes up")
	await start()
	want.move = Vector2(1, 0)
	await tap(&"thrust", 2)
	check(exo.velocity.x > 20.0 and absf(exo.velocity.z) < 1.0, "thrust with the stick to the right goes right")

	await start()
	box(Vector3(0, 0.25, -8), Vector3(8, 0.5, 6))
	want.move = Vector2(0, 1)
	var slowest := 99.0
	for i in 70:
		await ticks(1)
		if i > 30:
			slowest = minf(slowest, flat_speed())
		if exo.global_position.z < -7.0:
			break
	check(exo.global_position.y > 0.45, "half a metre of rubble is stepped over without a button")
	check(slowest > 7.0, "and hardly slows it (%.1f m/s)" % slowest)

	await start()
	box(Vector3(0, 3.3, -10), Vector3(10, 6.6, 8))
	want.move = Vector2(0, 1)
	want.jump = true
	await ticks(18)
	want.jump = false
	await ticks(6)
	want.jump = true
	for i in 60:
		await ticks(1)
		if i > 8:
			want.jump = false
	check(exo.global_position.y > 6.5, "a double jump and the arms get it onto a roof 6.6 m up (%.2f)" % exo.global_position.y)
	check(seen.has(&"mantle"), "the arms took it over the edge")

	await start()
	var small: Array[RigidBody3D] = []
	for i in 14:
		small.append(crate(Vector3(randf_range(-1.2, 1.2), 0.3, -3.0 - i * 0.45), 40.0, 0.45))
	await ticks(20)
	want.move = Vector2(0, 1)
	await ticks(70)
	check(exo.global_position.z < -8.0, "small rubble does not stop it (%.1f)" % exo.global_position.z)

	await start()
	var car := crate(Vector3(0, 0.9, -5), 1400.0, 1.8)
	await ticks(20)
	want.move = Vector2(0, 1)
	await tap(&"thrust", 2)
	await ticks(30)
	check(car.global_position.z < -5.6, "running into a car with thrust shoves it (%.2f)" % car.global_position.z)

	await start(Vector3.ZERO)
	exo.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10, 0, 5))
	await ticks(2)
	near(exo.eye.yaw, PI * 0.5, 0.01, "put down turned, it looks that way")
	check(exo.global_basis.is_equal_approx(Basis.IDENTITY), "and its own root stays straight")
	exo.hull = 3.0
	exo.take_hit(Hit.make(Hit.SHOT, 10.0, Vector3.ZERO, Vector3.UP))
	check(not exo.alive, "it dies when the hull is gone")
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
	await ticks(20)
	check(exo.alive and exo.hull == 100.0 and exo.on_foot, "and stands again whole")

	await _put_elsewhere()

## A new place at once: a checkpoint, a scene, a fall out of the world.
func _put_elsewhere() -> void:
	await start()
	exo.eye.yaw = 1.0
	exo.respawn(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(5, 0.1, 0)))
	await ticks(2)
	near(exo.eye.yaw, PI * 0.5, 0.01, "a new place decides where it looks, not where it looked before")

	for how: StringName in [&"respawn", &"by hand"]:
		await start()
		var near_by: Array[RigidBody3D] = []
		for i in 6:
			near_by.append(crate(Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0)) * 0.98 + Vector3.UP * 0.45, 60.0))
		await ticks(20)
		if how == &"respawn":
			exo.respawn(Transform3D(Basis.IDENTITY, Vector3(40, 0.1, 30)))
		else:
			exo.global_position = Vector3(40, 0.1, 30)
		var fastest := 0.0
		var own := 0.0
		for i in 8:
			await ticks(1)
			own = maxf(own, exo.velocity.length())
			for b in near_by:
				fastest = maxf(fastest, b.linear_velocity.length())
		check(fastest < 4.0, "%s somewhere else, what it touched stays where it was (%.0f m/s)" % [how, fastest])
		check(own < 4.0 and exo.global_position.distance_to(Vector3(40, 0, 30)) < 1.0, "and so does the suit (%.0f m/s)" % own)

	await start()
	var top := crate(Vector3(0, 0.3, 0), 3000.0, 3.0)
	top.gravity_scale = 0.0
	exo.global_position = Vector3(0, 1.9, 0)
	await ticks(20)
	check(exo.on_foot, "it stands on a turning block")
	top.angular_velocity = Vector3(0, 0, 1.5)
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(60, 0.1, 0)))
	var most := 0.0
	for i in 8:
		await ticks(1)
		most = maxf(most, exo.global_position.distance_to(Vector3(60, 0, 0)))
	check(most < 1.0, "put elsewhere from a turning block it is not thrown (%.1f m)" % most)

func _bounce() -> void:
	await start()
	exo.global_position.y = 12.0
	exo.air_jumps = 0
	await ticks(30)
	exo.bounce(7.0)
	await ticks(1)
	check(exo.velocity.y > 6.0, "coming down on something that throws it off, the suit goes up again (%.1f m/s)" % exo.velocity.y)
	check(exo.air_jumps == exo.tune.air_jumps, "and may double jump again")
	exo.velocity.y = 15.0
	exo.bounce(7.0)
	check(exo.velocity.y >= 15.0, "it never brakes a suit that already rises faster")
	await start()
	exo.bounce(7.0)
	await ticks(6)
	check(not exo.on_foot and exo.global_position.y > 0.4, "from the ground too (%.1f m up)" % exo.global_position.y)
