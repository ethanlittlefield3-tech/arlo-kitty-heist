extends TestCase
## The water tower's wave pushes a robot as a whole and tears none of its parts off like bullets.

func run() -> void:
	var y := yard()
	await ticks(5)
	var at := Vector3(8.0, 2.6, 0)
	var bot := Game.spawn(&"paver", at, at + Vector3(10, 0, 0))
	bot.set(&"target", null)
	await ticks(150)
	var parts: Array = (bot.get(&"parts") as Array).duplicate()
	Flood.start(Vector3(0, 1, 0), Vector3(3, 0, 0), 1.0, null)
	var best := 0.0
	var which := &""
	for i in 240:
		await ticks(1)
		for p: Variant in parts:
			if is_instance_valid(p) and (p as RobotPart).linear_velocity.length() > best:
				best = (p as RobotPart).linear_velocity.length()
				which = (p as RobotPart).id
	check(best < 60.0, "The wave of the water tower sends no part of a Paver off like a bullet (its %s at %.0f m/s)" % [which, best])
