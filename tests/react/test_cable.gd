extends ReactCase
## What a robot does about a cable on its body.


func run() -> void:
	await _anchored()
	await _carried()
	await _small_one()


func _anchored() -> void:
	await set_up()
	post(Vector3(-12, 4, -20), Vector3(2, 8, 2))
	var r := walker(Vector3(4, 0.1, -20), 8000.0, Vector3(0, 0, 0))
	r.walk = Vector3(0, 0, 0)
	await ticks(20)
	var saw: Array[StringName] = []
	r.react.noticed.connect(func(w: StringName) -> void: saw.append(w))
	var free: Array[StringName] = []
	r.react.got_free.connect(func(w: StringName) -> void: free.append(w))
	var pulls := [0]
	r.react.heaved.connect(func(_w: StringName, _a: Vector3, _d: Vector3, _p: float) -> void: pulls[0] += 1)
	await link(Vector3(-12, 5, -19), r.center())
	check(belt.tether.links.size() == 1, "A cable ties the robot to a pillar")
	await ticks(10)
	check(saw.has(&"cable"), "The robot sees the cable")
	check(r.react.looks_at.is_finite(), "And looks at it")
	var held := await until(func() -> bool: return r.react.busy, 180)
	check(held >= 0, "Then it stops everything else to fight it (after %.1f s)" % (held / 60.0))
	var was := r.thoughts
	await ticks(20)
	check(r.thoughts == was, "While it fights a cable it does not think of the player")
	var took := await until(func() -> bool: return belt.tether.links.is_empty(), 600)
	check(took > 60, "It tears the cable in the end (%.1f s later)" % (took / 60.0))
	check(pulls[0] == r.react.heaves, "One heave at a time (%d)" % pulls[0])
	await ticks(60)
	check(free.has(&"cable"), "And it is free")
	check(not r.react.busy and r.can_act(), "Free, it goes on with what it wanted")
	await done()


func _carried() -> void:
	await set_up()
	var c := car(Vector3(-10, 0.5, -22))
	var r := walker(Vector3(6, 0.1, -20), 8000.0, Vector3(0, 0, 0))
	await ticks(20)
	await link(c.global_position, r.center())
	var close := await until(func() -> bool: return GadgetKit.middle(c).distance_to(r.center()) < 5.0, 240)
	check(close >= 0, "A car on a cable flies at the robot")
	var off := await until(func() -> bool: return GadgetKit.middle(c).distance_to(r.center()) > 6.0, 400)
	check(off >= 0, "It throws the car off again (%.1f s)" % (off / 60.0))
	await done()


func _small_one() -> void:
	await set_up()
	var big := walker(Vector3(-5, 0.1, -20), 9000.0)
	var small := walker(Vector3(9, 0.1, -20), 2000.0)
	big.react.heaves = 9
	await ticks(20)
	await link(big.center(), small.center())
	var fell := await until(func() -> bool: return small.trips > 0, 400)
	check(fell >= 0, "Two robots on one cable: the heavy one pulls the light one off its feet (%.1f s)" % (fell / 60.0))
	await done()
