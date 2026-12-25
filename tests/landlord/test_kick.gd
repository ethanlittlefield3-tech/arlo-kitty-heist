extends TestCase
## The Landlord plays football with parked cars.

func run() -> void:
	var exo: Node3D = yard().exo
	exo.global_position = Vector3(2, 0, -34)
	var r: Landlord = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	await ticks(5)
	check(r._to_kick() == null, "With no car in reach there is nothing to kick")
	var car := BigCar.park(&"sedan", Transform3D(Basis(Vector3.UP, 0.6), Vector3(-5.5, 0.05, -8.5)))
	add_child(car)
	await ticks(30)
	check(r._to_kick() == car, "It sees a car beside its foot")
	r._start(Landlord.Do.KICK)
	var from := car.global_position
	await ticks(50)
	check(car.global_position.distance_to(from) < 1.0, "It draws its foot back first: time to get away")
	var fast := 0.0
	var near := INF
	for i in 200:
		await ticks(1)
		if r.act == Landlord.Do.WALK:
			r._rest = 9999.0
		if is_instance_valid(car):
			fast = maxf(fast, car.linear_velocity.length())
			near = minf(near, car.global_position.distance_to(exo.global_position))
	check(fast > 14.0 and fast < 32.0, "and boots it hard (%.0f m/s)" % fast)
	check(near < 4.5, "at the player (%.1f m)" % near)
	var took := 0.0
	for h: Hit in exo.hits:
		took += h.amount
	check(took < 75.0, "It does not kill a fresh suit in one go (%.0f)" % took)
	check(r.act == Landlord.Do.WALK and r.legs.all(func(l: LandlordLeg) -> bool: return l.state != LandlordLeg.Is.HELD), "Then it walks on, on all four")
	check(exo.hits.all(func(h: Hit) -> bool: return h.by == r or h.by == null), "What the car does is the Landlord's doing")
