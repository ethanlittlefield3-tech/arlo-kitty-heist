extends ExoCase
## The breakable house on the Landlord's back.

var r: Landlord


func standing() -> float:
	return r.house.live.stands_kg / r.house.live.full_kg


func run() -> void:
	await start(Vector3(0, 0, -60))
	r = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	await ticks(5)
	var b := r.house.live
	check(b != null and b.count > 80, "It carries a real house (%d parts)" % b.count)
	var from := r.core.global_position
	await ticks(600)
	check(r.core.global_position.distance_to(from) > 15.0, "It walks with it")
	near(standing(), 1.0, 0.001, "and the house stays whole while it walks")

	# Somebody on its roof.
	var top := func() -> Vector3: return r.tray.global_transform * Vector3(-1.6, LandlordHouse.BASE + LandlordTenement.H * 3 + 0.1, -2.2)
	exo.global_position = top.call()
	exo.velocity = Vector3.ZERO
	await ticks(40)
	var place := r.tray.global_transform.affine_inverse() * exo.global_position
	var far := 0.0
	var at := r.core.global_position
	for i in 420:
		r.aboard_t = 0.0
		await ticks(1)
		far = maxf(far, (r.tray.global_transform.affine_inverse() * exo.global_position - place).length())
	check(exo.on_foot and r.has_aboard(exo), "The exo can stand on its roof")
	check(at.distance_to(r.core.global_position) > 6.0 and far < 1.2, "and rides along up there (%.2f m off)" % far)

	# Broken by hand.
	var before := standing()
	var wall := r.tray.global_transform * Vector3(-1.9, 6.0, -4.4)
	for i in 3:
		Wreck.hit(wall, r.core.global_basis.z, 100.0, 1.4, Hit.PILE, exo)
		await ticks(5)
	check(standing() < before, "Its walls break like any other wall (%.0f%% stands)" % (standing() * 100.0))
	check(standing() > 0.8, "and the rest stays up")

	# Somebody lives there.
	var bed := -1
	for i in b.count:
		if b.kind[i].mesh == CityKit.piece(&"ll_bed").mesh:
			bed = i
	check(bed >= 0 and b.state[bed] == Breakable.WHOLE, "There is a bed in a room of it")
	for i in 6:
		Wreck.hit(r.tray.global_transform * Vector3(-2.2, LandlordHouse.BASE + LandlordTenement.H - 0.15, -2.2), Vector3.DOWN, 160.0, 1.6, Hit.PILE, exo)
		await ticks(5)
	await ticks(60)
	check(b.state[bed] != Breakable.WHOLE, "and it comes down when the floor under it goes")
	# The way up through the open bays, wide enough for an exo.
	var space := r.get_world_3d().direct_space_state
	var free := true
	var q := PhysicsShapeQueryParameters3D.new()
	var body := SphereShape3D.new()
	body.radius = 0.8
	q.shape = body
	q.collision_mask = Layers.WORLD
	for at_bay: Vector3 in [Vector3(-1.9, 1.4, 2.2), Vector3(-1.9, 3.5, 2.2), Vector3(-1.9, 5.0, 2.2), Vector3(1.9, 5.0, -2.2), Vector3(1.9, 7.1, -2.2), Vector3(-1.9, 8.7, 2.2), Vector3(-1.9, 10.7, 2.2)]:
		q.transform = Transform3D(Basis.IDENTITY, r.tray.global_transform * (at_bay + Vector3.UP * LandlordHouse.BASE))
		if not space.intersect_shape(q, 1).is_empty():
			free = false
			print("  in the way at ", at_bay, " ", space.intersect_shape(q, 1)[0].collider)
	check(free, "Nothing stands in the way up through the house")

	# What a support shows while it comes out.
	check(not r._seats[2]._steam.visible and not r._seats[2]._scar.visible, "A support that stands well shows nothing")
	r.supports[2].slid = 0.5
	await ticks(150)
	check(r._seats[2]._steam.visible and r._seats[2]._scar.visible, "One that is half out steams, and the steel it scraped over glows")
	near(r.supports[2].slid, 1.0 / 3.0, 0.01, "Left alone it slides back to its last notch")
	near(r._seats[2]._far, 0.5, 0.01, "and the mark stays where it was dragged to")
	check(r._lamps.all(func(l: OmniLight3D) -> bool: return l.visible), "The lamps under its house light the deck")

	# A corner without its support.
	exo.global_position = r.core.global_position + Vector3(0, 0, 80)
	r.supports[1].yank(exo)
	await ticks(180)
	check(r.house.vacant, "With a support gone there is a vacancy")
	check(standing() > 0.6, "The house leans and still stands (%.0f%%)" % (standing() * 100.0))
	check(r._seats[1]._far >= 1.0, "and its empty seat goes on steaming")

	# The end.
	r.die(Hit.make(Hit.PILE, 9999.0, r.heart.global_position, Vector3.DOWN, exo))
	var fast := 0.0
	var t := 0
	for i in 600:
		await ticks(1)
		t += 1
		for p in r.parts:
			if is_instance_valid(p) and p.loose:
				fast = maxf(fast, p.linear_velocity.length())
		if r._falling < 0.0 and t > 420:
			break
	check(standing() < 0.05, "Its house comes down with it (%.0f%% stands)" % (standing() * 100.0))
	check(fast < 40.0, "and no part of it flies off (%.0f m/s at most)" % fast)
	check(not r._lamps.any(func(l: OmniLight3D) -> bool: return l.visible), "The lamps under it are out")
