extends YardCase
## Every station of the scrap yard, played with the real buttons.

func run() -> void:
	await _stands()
	await _wall()
	await _car()
	await _thrower()
	await _cars()
	await _heap()
	await _crane()

## Nothing may fall over, creep or go off before anybody has touched it.
func _stands() -> void:
	await enter(Vector3(12, 0, -90), Vector3(-11, 2, -93.5))
	await ticks(240)
	var off := 0
	for n in ground._things.get_children():
		var t := n as RigidBody3D
		if t and t.has_meta(&"stood") and t.global_position.distance_to(t.get_meta(&"stood")) > 0.25:
			off += 1
			print("  moved: ", t.name, " ", t.get_meta(&"stood"), " -> ", t.global_position)
	check(off == 0, "Everything in the yard stands still until somebody touches it (%d moved)" % off)
	check(ground.crane.has_car() and ground.car.global_position.y > 3.0, "The car hangs on the crane's magnet")
	check(not ground.fallen(ground.pins) and not ground.fallen(ground.heap), "The barrels and the heap stand")
	check(not ground.moved(ground.left, Yard.LEFT) and not ground.moved(ground.right, Yard.RIGHT), "Both cars stand where they were parked")
	check(not Lessons.broken(ground.wall) and not Lessons.broken(ground.office), "The wall and the office are whole")

func _wall() -> void:
	await enter(Vector3(-2, 0, -93.5), Vector3(-11, 1.6, -93.5))
	down(&"pile")
	await ticks(50)
	up(&"pile")
	check(await until(func() -> bool: return Lessons.broken(ground.wall), 1.5), "One ram from nine metres breaks the wall")

## The car from the crane, right across the yard, into the barrels. From here it swings past the
## end of the wall.
func _car() -> void:
	await enter(Vector3(-3, 0, -82), Vector3(24, 5, -103))
	aim_at(ground.car.global_position + Vector3.UP * 0.6)
	await ticks(3)
	var got := [false]
	belt().hauling.connect(func(b: Node3D) -> void: got[0] = b == ground.car)
	down(&"grapple")
	check(await until(func() -> bool: return got[0], 1.5), "The hook takes the car on the magnet, right across the yard")
	await ticks(10)
	check(not ground.crane.has_car(), "And the magnet lets go of it")
	await until(func() -> bool: return belt().haul.state != Haul.Is.YANK, 3.0)
	await turn_to(Yard.PINS + Vector3(0, 1.4, 0), 70)
	await ticks(20)
	aim_at(Yard.PINS + Vector3(0, 1.4, 0))
	await press(&"pile", 3)
	up(&"grapple")
	check(await until(func() -> bool: return ground.fallen(ground.pins), 4.0), "Thrown at the barrels it knocks them over")
	# Seven of them, and now and then one rolls away whole.
	check(await until(func() -> bool: return ground.pins.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.kind == &"yard_fuel").size() <= 2, 2.0), "And the fuel between them goes up")

func _thrower() -> void:
	await enter(Vector3(-4, 0, -99), Yard.THROWER + Vector3(0, 1.7, 0))
	var m := ground.thrower
	var caught := [0]
	belt().palm_caught.connect(func(_b: Node3D) -> void: caught[0] += 1)
	exo.plate_ate.connect(func(_a: float, _at: Vector3, _p: bool) -> void: caught[0] += 1)
	m.awake = true
	down(&"guard")
	check(await until(func() -> bool: return caught[0] > 0, 7.0), "The guard catches a barrel from the machine")
	await ticks(45)
	aim_at(m.global_position + Vector3(0, 1.7, 0))
	up(&"guard")
	check(await until(func() -> bool: return m.hp <= 0.0, 3.0), "Given back, it breaks the machine")

func _cars() -> void:
	await enter(Vector3(6.5, 0, -85), Yard.LEFT + Vector3(0, 0.8, 0))
	await press(&"tether")
	await ticks(20)
	aim_at(ground.right.global_position + Vector3(0, 0.8, 0))
	await ticks(3)
	await press(&"tether")
	check(await until(func() -> bool: return Lessons.broken(ground.office), 5.0), "Two cars tied together go through the office between them")
	await ticks(90)
	var gap := ground.left.global_position.distance_to(ground.right.global_position) if is_instance_valid(ground.left) and is_instance_valid(ground.right) else 0.0
	check(gap < 14.0, "And meet (%.1f m apart)" % gap)

func _heap() -> void:
	await enter(Vector3(7.5, 0, -92), Yard.HEAP + Vector3(0, 1.0, 0))
	await press(&"puck")
	check(await until(func() -> bool: return ground.fallen(ground.heap), 4.0), "The puck pulls the heap together")
	await ticks(60)
	var before := 0.0
	for t in ground.heap:
		before += t.global_position.distance_to(Yard.HEAP) if is_instance_valid(t) else 0.0
	await press(&"puck")
	await ticks(45)
	var after := 0.0
	for t in ground.heap:
		after += t.global_position.distance_to(Yard.HEAP) if is_instance_valid(t) else 0.0
	check(after > before * 1.4, "Pressed again it blows the heap apart (%.0f, then %.0f m)" % [before, after])

func _crane() -> void:
	await enter(Vector3(12, 0, -76), Vector3(24, 3, -73.5))
	aim_at(ground.crane.leg_near(exo.global_position))
	await press(&"resonator")
	var t0 := Engine.get_physics_frames()
	check(await until(func() -> bool: return ground.crane.fallen, 9.0), "The resonator breaks the crane's leg (%.1f s)" % ((Engine.get_physics_frames() - t0) / 60.0))
	await ticks(260)
	check(end_of_span() < 3.0, "And that end of its span lies on the ground (%.1f m up)" % end_of_span())

## How far over the ground the lowest end of the crane's girder is.
func end_of_span() -> float:
	var least := INF
	for b: Variant in get_tree().get_nodes_in_group(&"big"):
		if b is BigBody:
			for p in (b as BigBody).parts:
				if p.tag == &"girder":
					for s: float in [-0.5, 0.5]:
						least = minf(least, ((b as BigBody).global_transform * (p.xf * Vector3(0, 0, s * (YardParts.HALF * 2.0 + 5.0) / 3.0))).y)
	return least
