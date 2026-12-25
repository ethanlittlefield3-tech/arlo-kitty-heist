extends "res://tests/controls/city_course.gd"
## A car door in the real city, with the real buttons: tear it off, look at it, throw it at
## something. Then the same with a piece of a wall.
##   bash tests/exo/drive.sh ../../controls/door_course /tmp/out --from=warmup_1 [--dry]

func run() -> void:
	exo = d.exo
	exo.brain = Callable()
	var over := CanvasLayer.new()
	add_child(over)
	mark = AimMark.new()
	mark.book = "user://city_course.cfg"
	over.add_child(mark)
	mark.forget()
	await d.ticks(30)
	var car := nearest(&"car")
	for i in 520:
		# To the left side of it, a step away.
		var door := car.global_transform * Vector3(-2.9, 0.0, 0.0)
		var to := door - exo.global_position
		to.y = 0.0
		if to.length() < 0.7:
			break
		d.look_at_point(door + Vector3.UP * 1.6)
		Input.action_press(&"move_forward", clampf(to.length() / 3.0, 0.3, 1.0))
		await d.ticks(1)
	Input.action_release(&"move_forward")
	await d.ticks(20)
	d.say("car %s, spots %s" % [car.name, car.call(&"rip_spots").map(func(s: Dictionary) -> String: return "%s at %s" % [s.id, s.at])])
	d.look_at_point(car.global_transform * Vector3(-0.9, 0.9, -0.2))
	await d.ticks(24)
	tell("beside a car")
	await d.snap("door")
	Input.action_press(&"guard")
	await d.ticks(5)
	Input.action_release(&"guard")
	await d.ticks(8)
	await d.snap("pull")
	await d.ticks(24)
	tell("tapped")
	d.say("in the fist: %s" % exo.moves.call(&"holding"))
	d.look(rad_to_deg(exo.eye.yaw) + 150.0, 4.0)
	await d.ticks(24)
	tell("turned round with it")
	await d.snap("door_in_fist")
	Input.action_press(&"pile")
	await d.ticks(3)
	Input.action_release(&"pile")
	await d.ticks(12)
	tell("thrown")
	await d.snap("door_thrown")
	d.say("in the fist: %s, pile %d" % [exo.moves.call(&"holding"), exo.pile.state])
	mark.forget()
