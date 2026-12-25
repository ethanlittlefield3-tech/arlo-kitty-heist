extends ExoCase
## The real exo against the Landlord: it rides the deck, climbs with the hook and yanks a
## support out with it.

var r: Landlord


func aim_at(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(d.y)


func run() -> void:
	await start(Vector3(0, 0, -30))
	if exo.grapple.haul == null:
		var belt: Node = (load("res://gadgets/belt.tscn") as PackedScene).instantiate()
		exo.add_child(belt)
		await ticks(2)
		exo.grapple.haul = belt.get(&"haul")
	r = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	await ticks(5)

	# Up to the deck.
	var edge := func() -> Vector3: return r.core.global_transform * Vector3(4.0, 1.0, -6.5)
	aim_at(edge.call())
	want.grapple = true
	var up := 0
	for i in 240:
		await ticks(1)
		aim_at(edge.call())
		if exo.on_foot and exo.global_position.y > 11.0:
			break
		up = i
	want.grapple = false
	check(r.has_aboard(exo), "The hook brings the exo up on its deck (%.1f s)" % (up / 60.0))

	# It rides along.
	exo.global_position = r.core.global_transform * Vector3(0, 1.2, -5.4)
	exo.velocity = Vector3.ZERO
	await ticks(30)
	var far := 0.0
	var gone := 0.0
	var at := r.core.global_position
	var place := r.on_deck(exo)
	for i in 420:
		r.aboard_t = 0.0
		await ticks(1)
		far = maxf(far, (r.on_deck(exo) - place).length())
	gone = at.distance_to(r.core.global_position)
	check(gone > 8.0, "With the player aboard it walks on (%.1f m)" % gone)
	check(far < 1.0, "Who stands on the deck stays there while it walks (%.2f m off)" % far)

	# A support, from the street.
	var s := r.supports[0]
	r.target = null
	r._want = Vector3.ZERO
	await ticks(90)
	exo.global_position = r.core.global_position + r.core.global_basis * Vector3(-20, 0, -34)
	exo.global_position.y = 0.1
	exo.velocity = Vector3.ZERO
	await ticks(10)
	var mid := func() -> Vector3: return s.global_transform * Vector3(0, 2.2, 0)
	aim_at(mid.call())
	want.grapple = true
	var t := 0
	while not s.loose and t < 300:
		await ticks(1)
		if not s.loose:
			aim_at(mid.call())
		t += 1
		if t % 30 == 0 and Game.args.has("v"): print(exo.grapple.state, " ", exo.grapple.haul.state, " on ", exo.grapple.grip.body if exo.grapple.grip else null, " pull ", s.pull.length(), " slid ", s.slid, " ", exo.global_position)
	check(s.loose, "The grapple yanks a support out from the street (%.1f s)" % (t / 60.0))
	check(t > 45, "and that takes a real pull")
	await ticks(60)
	check(exo.grapple.haul.is_active() and exo.grapple.haul.grip.body == s, "Then it hangs on the cable, ready to swing")

	# And thrown back at it, it counts as the player's blow.
	var hull := r.hull
	want.grapple = false
	await ticks(2)
	s.global_position = r.core.global_transform * Vector3(-16, 1.0, 0)
	s.reset_physics_interpolation()
	s.set_meta(&"by", exo)
	await ticks(60)
	hull = r.hull
	s.global_transform = r.core.global_transform.translated_local(Vector3(-13, 0.0, 0))
	s.angular_velocity = Vector3.ZERO
	s.linear_velocity = r.core.linear_velocity + r.core.global_basis * Vector3(38, 1, 0)
	await ticks(50)
	check(r.hull < hull - 60.0, "Thrown back at the deck, its own support hurts it (%.0f)" % (hull - r.hull))
