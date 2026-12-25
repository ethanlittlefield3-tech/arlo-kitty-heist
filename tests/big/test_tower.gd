extends TestCase

func run() -> void:
	var y := yard()
	var t := BigThings.make(CityPlans.get_plan(&"water_tower"), y) as BigTower
	await ticks(30)
	check(t.body.standing and t.body.parts.size() == 18, "The water tower stands")
	var leg := t.global_transform * Vector3(5, 3, 5)
	var bot := Game.spawn(&"no_such_robot", t.global_position + Vector3(15, 0, 15))
	bot.set(&"target", null)
	Hit.deal(t.body, Hit.make(Hit.PILE, 140.0, leg, Vector3.RIGHT, y.exo))
	check(t.body.standing, "One full ram does not break a leg")
	Hit.deal(t.body, Hit.make(Hit.PILE, 140.0, leg, Vector3.RIGHT, y.exo))
	await ticks(5)
	check(t.fallen and not t.body.standing, "The second ram breaks the leg and the tower goes")
	var ends := 0
	for i in 600:
		await ticks(1)
		if t.burst:
			ends = i
			break
	check(t.burst, "The tank bursts where it lands (after %.1f s)" % (ends / 60.0))
	var at := t.tank.world(t._mid) - t.global_position
	check(at.x > 6.0 and at.z > 6.0, "It falls to the side of the leg that is gone (%.0f, %.0f)" % [at.x, at.z])
	await ticks(60)
	check(not is_instance_valid(bot) or bot.dead, "What stands there is crushed")

	# Water.
	var car := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(-60, 0, 0)))
	y.add_child(car)
	var wall := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(1, 6, 14)
	wall.add_child(c)
	wall.position = Vector3(-76, 3, 0)
	y.add_child(wall)
	var dry := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(-82, 0, 0)))
	y.add_child(dry)
	await ticks(60)
	var dry_x := dry.global_position.x
	Hit.deal(car, Hit.make(Hit.PILE, 105.0, car.global_position + Vector3(0, 1, 0), Vector3.DOWN))
	check(car.state == BigCar.BURNING, "(a car burns)")
	var x0 := car.global_position.x
	Flood.start(Vector3(-68, 1, 0), Vector3(3, 0, 0), 1.0, y.exo)
	await ticks(100)
	check(car.state == BigCar.FINE, "Water puts a burning car out")
	check(car.global_position.x > x0 + 1.5, "The wave carries a car along (%.1f m)" % (car.global_position.x - x0))
	check(absf(dry.global_position.x - dry_x) < 0.1, "Behind a wall it stays dry")
