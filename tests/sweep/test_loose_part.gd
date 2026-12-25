extends TestCase
## A torn-off part that is struck flies, it is not shot out of the block.

func run() -> void:
	var y: Variant = yard()
	var exo: Node3D = y.exo
	var p: Paver = Game.spawn(&"paver", Vector3(0, 0, 0))
	await ticks(20)
	var n := 0
	for id: StringName in [&"stack_l", &"head", &"wing_l", &"stack_r"]:
		var part: RobotPart = p.part(id)
		part.break_off()
		await ticks(1)
		part.global_position = Vector3(30.0 + 8.0 * n, 1.0, 30.0)
		part.linear_velocity = Vector3.ZERO
		part.angular_velocity = Vector3.ZERO
		n += 1
		await ticks(90)
		var from := part.global_position
		var slam := id == &"stack_r"
		var h: Hit
		if slam:
			h = Hit.make(Hit.SLAM, 180.0, from + Vector3.UP * 0.1, Vector3.DOWN, exo, exo, 9000.0, 1.2)
		else:
			h = Hit.make(Hit.SPIKE, 100.0, from, Vector3(1.0, 0.15, 0.0), exo, exo)
			h.push = 14000.0
		var r: Object = Phys.receiver(part)
		check(r == part, "A torn-off %s still answers a blow itself" % id)
		r.call(&"take_hit", h)
		await ticks(1)
		var v := part.linear_velocity
		await ticks(60)
		var where := part.global_position if is_instance_valid(part) else Vector3.INF
		var what := "a ground slam landing on it (9000 N s down)" if slam else "a rail spike driven home in it (14000 N s)"
		check(v.length() < 60.0, "A torn-off %s (%d kg) is not shot away by %s (%.0f m/s)" % [id, int(part.mass), what, v.length()])
