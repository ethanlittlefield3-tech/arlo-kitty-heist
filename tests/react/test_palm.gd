extends ReactCase
## The open palm against robots that are too heavy to come along.


func run() -> void:
	await _drags_its_aim()
	await _out_of_its_hands()


func _drags_its_aim() -> void:
	await set_up()
	var r := walker(Vector3(0, 0.1, -13), 6000.0, Vector3.ZERO)
	await ticks(30)
	look(r.center())
	check(r.react.aim_off < 0.01, "It aims straight")
	Input.action_press(&"palm")
	var on := await until(func() -> bool: return belt.palm.tug != null, 60)
	check(on >= 0, "The open palm takes hold of a robot of six tons")
	await ticks(10)
	check(r.react.aim_off > 0.15 and r.react.pace < 0.9, "It does not come, but its aim goes wide and it gets on slowly (%.2f, %.2f)" % [r.react.aim_off, r.react.pace])
	check(belt.palm.held.is_empty() and r.center().distance_to(Vector3(0, 0, -13)) < 6.0, "Nobody is lifted")
	look(Vector3(30, 2, 0))
	await until(func() -> bool: return belt.palm.tug == null, 60)
	check(belt.palm.tug == null, "Looking away lets it go")
	await ticks(50)
	check(r.react.aim_off < 0.01, "And it aims straight again")
	look(r.center())
	await until(func() -> bool: return belt.palm.tug != null, 60)
	Input.action_release(&"palm")
	await ticks(3)
	check(belt.palm.tug == null and not r.is_hooked(), "So does a hand that closes")
	await done()


func _out_of_its_hands() -> void:
	await set_up()
	Game.arena = y
	var r := walker(Vector3(0, 0.1, -17), 9000.0, Vector3.ZERO)
	r.react.lifts = 2500.0
	r.react.throw_from = 8.0
	r.react._throw_wait = 0.2
	r.set_target(exo)
	var c := box(Vector3(5, 0.6, -15), Vector3(1.4, 1.0, 1.4), 1100.0)
	var up := await until(func() -> bool: return r.react.throws.state == RobotThrow.Is.AIM, 500)
	check(up >= 0, "It has a block of concrete over its head")
	look(GadgetKit.middle(c))
	Input.action_press(&"palm")
	var got := await until(func() -> bool: return belt.palm.has(c), 60)
	check(got >= 0, "The open palm takes it out of its hands (%.1f s)" % (got / 60.0))
	await ticks(40)
	check(r.react.throws.count == 0 and not r.react.throws.busy(), "It stands there with nothing")
	check(belt.palm.has(c) and GadgetKit.middle(c).distance_to(exo.global_position) < 8.0, "And the player has it (%.1f m)" % GadgetKit.middle(c).distance_to(exo.global_position))
	Input.action_release(&"palm")
	await done()
