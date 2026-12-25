extends GadgetReal
## The suit itself against robots: running, thrusting and falling into them, the plate's wave, and
## what the pile does with things that lie on the street.


func run() -> void:
	await _thrust_big()
	await _thrust_small()
	await _walk()
	await _stomp()
	await _he_stands_still()
	await _wave()
	await _barrier()
	await _fire()


func _walker(at: Vector3, kg: float, size := 1.0) -> ReactWalker:
	var r := ReactWalker.new()
	r.kg = kg
	r.wide = Vector3(3.0, 2.4, 2.4) * size
	r.tall = 2.6 * size
	r.position = at
	r.rotation.y = PI
	place.add_child(r)
	return r


## Forward for `run` ticks, one thrust, and `more` ticks on.
func _go(before: int, more: int, thrust := true) -> void:
	want.move = Vector2(0, 1)
	await ticks(before)
	want.thrust = thrust
	await ticks(3)
	want.thrust = false
	await ticks(more)
	want.move = Vector2.ZERO


func _thrust_big() -> void:
	await start()
	var r := _walker(Vector3(0, 0, -7), 4000.0)
	await ticks(20)
	var bumps := [0]
	r.react.run_down.connect(func(_at: Vector3, _s: float, _d: bool) -> void: bumps[0] += 1)
	var was := r.hull
	await _go(15, 60)
	check(bumps[0] == 1, "A thrust into a robot is one blow, however long the suit pushes on (%d)" % bumps[0])
	check(not r.feet_off(), "Four tons stay on their feet")
	check(was - r.hull > 2.0 and was - r.hull < 30.0, "It rings: %.0f points" % (was - r.hull))
	check(r.react.looks_at.is_finite() or r.react._look_left > 0.0, "And it looks at who that was")


func _thrust_small() -> void:
	await start()
	var r := _walker(Vector3(0, 0, -7), 260.0, 0.4)
	await ticks(20)
	var from := r.center()
	await _go(15, 14)
	check(r.feet_off(), "A small one goes off its feet")
	await ticks(50)
	check(r.center().distance_to(from) > 4.0, "And flies (%.1f m)" % r.center().distance_to(from))


func _walk() -> void:
	await start()
	var r := _walker(Vector3(0, 0, -5), 4000.0)
	await ticks(20)
	var was := r.hull
	want.move = Vector2(0, 0.4)
	await ticks(150)
	want.move = Vector2.ZERO
	check(r.hull == was and not r.feet_off(), "Walking into it only leans on it")


func _stomp() -> void:
	await start(Vector3(0, 0, 0))
	var r := _walker(Vector3(0, 0, -12), 4000.0)
	await ticks(20)
	var fell := [0.0]
	r.react.run_down.connect(func(_at: Vector3, s: float, d: bool) -> void: if d: fell[0] = s)
	var was := r.hull
	exo.global_position = Vector3(0, 13, -12)
	exo.velocity = Vector3.ZERO
	exo.reset_physics_interpolation()
	var up := 0.0
	for i in 110:
		await ticks(1)
		if fell[0] > 0.0:
			up = maxf(up, exo.velocity.y)
	check(fell[0] > 8.0, "From high up onto its head is a stomp (%.0f m/s)" % fell[0])
	check(was - r.hull > 15.0, "That hurts it (%.0f)" % (was - r.hull))
	check(r.stun_left > 0.0 or r.react._t - r.react._checked < 2.5, "And makes it reel")
	if exo.has_method(&"bounce"):
		check(up > 4.0, "The suit bounces off (%.1f m/s up)" % up)


func _he_stands_still() -> void:
	await start()
	var r := _walker(Vector3(0, 0, -7), 260.0, 0.4)
	await ticks(20)
	var bumps := [0]
	r.react.run_down.connect(func(_at: Vector3, _s: float, _d: bool) -> void: bumps[0] += 1)
	# What it does to itself when it stumbles over the street afterwards is its own affair.
	r.hurt_taken.connect(func(hit: Hit) -> void: if hit.by == exo: bumps[0] += 1)
	for v: float in [6.0, 14.0, 24.0]:
		r.core.linear_velocity = Vector3(0, 0, v)
		r.react.bumped(exo, r.core, Vector3.ZERO, r.center() + Vector3(0, 0, 0.6), Vector3(0, 0, -1))
		await ticks(50)
	check(bumps[0] == 0, "Who stands still and is run into has checked nobody, however fast it came")
	await all_done()


func _wave() -> void:
	await start()
	exo.no_harm = true
	var r := _walker(Vector3(0, 0, -6), 4000.0)
	await ticks(20)
	var hits := [0]
	var points := [0.0]
	r.hurt_taken.connect(func(h: Hit) -> void:
		if h.kind == Hit.REBOUND:
			hits[0] += 1
			points[0] = h.amount)
	look(r.center())
	press(&"guard")
	await ticks(12)
	exo.take_hit(Hit.make(Hit.SHOT, 90.0, exo.chest() + exo.eye.forward() * 2.0, -exo.eye.forward()))
	await ticks(6)
	press(&"guard", false)
	await ticks(20)
	check(hits[0] == 1, "The plate's wave hits a robot once, not once for each of its parts (%d)" % hits[0])
	check(points[0] > 80.0 and not r.dead, "With all it has (%.0f), and it is still there" % points[0])


func _barrier() -> void:
	await start()
	var b := CityThings.put(&"barrier", Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -3.6)), place)
	var r := _walker(Vector3(0, 0, -13), 1200.0, 0.8)
	await ticks(20)
	var from := b.global_position
	look(GadgetKit.middle(b))
	press(&"pile")
	await ticks(75)
	look(GadgetKit.middle(b))
	press(&"pile", false)
	var flat := 0.0
	var high := 0.0
	for i in 120:
		await ticks(1)
		flat = maxf(flat, Vector2(b.global_position.x - from.x, b.global_position.z - from.z).length())
		high = maxf(high, b.global_position.y)
	check(flat > 5.0, "A full ram sends a road barrier along the street (%.1f m)" % flat)
	check(high < 3.0, "Along it, not up into the air (%.1f m)" % high)
	check(r.hull < r.max_hull, "Into the legs of whoever stands there (%.0f)" % (r.max_hull - r.hull))


func _fire() -> void:
	await start()
	var hull: float = exo.hull
	FirePatch.start(exo.global_position, 2.0)
	await ticks(110)
	var lost: float = hull - exo.hull
	check(lost >= 4.0 and lost <= 20.0, "Burning fuel hurts the player who stands in it, a little at a time (%.0f)" % lost)
	want.move = Vector2(0, 1)
	await ticks(70)
	want.move = Vector2.ZERO
	hull = exo.hull
	await ticks(60)
	check(exo.hull >= hull, "Not any more when he has walked out of it")
