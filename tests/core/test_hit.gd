extends TestCase

func run() -> void:
	var y := yard()
	await ticks(2)
	var bot := Game.spawn(&"no_such_robot", Vector3(0, 0, -20))
	await ticks(30)
	check(Phys.receiver(bot.get_child(0)) == bot, "A hit on any part of a robot finds the robot")
	var got := Hit.deal(bot, Hit.make(Hit.PILE, 20.0, bot.global_position, Vector3.FORWARD, y.exo))
	near(got, 20.0, 0.01, "A jab of 20 points takes 20 points")
	near(Hit.crush_points(1400.0, 20.0), 93.3, 0.5, "A car at 20 m/s is worth about 93 points")
	var gone := [false]
	bot.connect(&"died", func(h: Hit) -> void: gone[0] = h.by_player())
	Hit.deal(bot, Hit.make(Hit.PILE, 900.0, bot.global_position, Vector3.FORWARD, y.exo))
	check(gone[0], "A robot that dies says who did it")
	Wreck.blast(y.exo.global_position + Vector3(2, 0.5, 0), 6.0, 30.0, 2000.0)
	check(y.exo.hull < 100.0, "A blast beside the player hurts")
	var b := RigidBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	b.add_child(c)
	b.mass = 200.0
	b.position = Vector3(20, 0.5, 0)
	y.add_child(b)
	Wreck.adopt(b, &"concrete")
	await ticks(2)
	Phys.push(b, Vector3(1000, 0, 0), b.global_position)
	await ticks(1)
	near(Phys.velocity_at(b, b.global_position).x, 5.0, 0.6, "A push of 1,000 N s moves 200 kg at 5 m/s")
