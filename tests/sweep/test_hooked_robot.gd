extends GadgetReal
## A robot that comes off the hook knows it, whatever part of it hung there.

func run() -> void:
	await _head_comes_off_on_the_hook()
	await _hooks_by_kind()
	await _dead_exo_and_its_load()
	await all_done()


func _robot(at: Vector3) -> Robot:
	var r := (load("res://tests/gadgets/bench_robot.gd") as GDScript).new() as Robot
	r.position = at
	place.add_child(r)
	return r


func _exceptions(r: Robot) -> int:
	var n := 0
	for p: RobotPart in r.parts:
		if is_instance_valid(p) and exo in p.get_collision_exceptions():
			n += 1
	return n


func _head_comes_off_on_the_hook() -> void:
	await start()
	var r := _robot(Vector3(0, 0.1, -14.0))
	await ticks(30)
	var head := r.part(&"head")
	look(head.global_position)
	press(&"grapple")
	var n := 0
	while not belt.haul.is_active() and n < 120:
		await ticks(1)
		n += 1
	await ticks(10)
	check(belt.haul.is_active() and r.is_hauled, "The robot hangs on the hook by its head and knows it")
	var hooked: RobotPart = belt.haul.grip.body as RobotPart
	hooked.break_off(Vector3.ZERO)
	await ticks(10)
	press(&"grapple", false)
	await ticks(90)
	check(not r.is_hauled, "A robot that is off the hook is told so")
	check(_exceptions(r) == 0, "A robot that is off the hook is solid for the exo again (%d parts are not)" % _exceptions(r))
	place.queue_free()
	place = null
	await ticks(3)


func _hooks_by_kind() -> void:
	await start()
	var r := _robot(Vector3(0, 0.1, -14.0))
	await ticks(10)
	var leg := r.part(&"leg1")
	r.hooked(leg, exo, &"tether")
	r.hooked(leg, exo, &"palm")
	r.unhooked(leg, exo, &"palm")
	check(r.is_hooked(leg), "The tether is still on the leg when the palm lets go of it")
	r.unhooked(leg, exo, &"tether")
	r.hooked(leg, exo, &"tether")
	r.hooked(leg, exo, &"tether")
	r.unhooked(leg, exo, &"tether")
	check(r.is_hooked(leg), "One of two tethers cut, the other is still on the leg")
	place.queue_free()
	place = null
	await ticks(3)


func _dead_exo_and_its_load() -> void:
	await start()
	var c := car(Vector3(0, 0.0, -14.0), 0.3)
	await ticks(20)
	look(c.global_position + Vector3.UP * 0.7)
	press(&"grapple")
	var n := 0
	while belt.haul.state != Haul.Is.HOLD and n < 240:
		await ticks(1)
		n += 1
	await ticks(20)
	look(Vector3(40, 6, -40))
	await ticks(5)
	var seen := []
	exo.grapple_let_go.connect(func(kind: StringName) -> void: seen.append(kind))
	exo.grapple.let_go(&"dead")
	var fast := 0.0
	for i in 12:
		await ticks(1)
		fast = maxf(fast, c.linear_velocity.length())
	check(fast < 16.0, "A dead exo drops what hangs on its hook, it does not throw it (%.0f m/s)" % fast)
	check(seen.size() == 1, "Letting go is said once (%d times)" % seen.size())
	press(&"grapple", false)
	await ticks(5)
