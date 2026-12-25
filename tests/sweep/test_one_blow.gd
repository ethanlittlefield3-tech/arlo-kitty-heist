extends FinishCase
## One throw is one blow.

func run() -> void:
	var id := &"door_r"
	await start(Vector3(0, 0, 30))
	var car := BigCar.park(&"sedan", Transform3D.IDENTITY, Color(0.2, 0.3, 0.5))
	place.add_child(car)
	var out := Vector3.RIGHT
	for d: Dictionary in car.rip_spots():
		if d.id == id:
			out = Vector3(d.out.x, 0, d.out.z).normalized()
			exo.global_position = Vector3(d.at.x, 0, d.at.z) + out * (2.8 if String(id).begins_with("wheel") else 3.4 if String(id).begins_with("door") else 2.6)
			await ticks(12)
			look_at_point(car.global_transform * (d.at as Vector3))
	await ticks(3)
	await guard()
	await until(func() -> bool: return moves.holding() != null, 160)
	var piece := moves.holding()
	check(piece != null, "The %s is in the fist" % id)
	if piece == null:
		return
	# A robot behind him, away from the car.
	var foe := Game.spawn(&"no_such_robot", exo.global_position + out * 9.0)
	foe.set(&"target", null)
	foe.set(&"hull", 100000.0)
	var hits: Array[float] = []
	foe.connect(&"hurt_taken", func(h: Hit) -> void:
		hits.append(h.amount))
	await ticks(20)
	look_at_point(foe.global_position + Vector3.UP * 1.8)
	await ticks(20)
	await click()
	await ticks(90)
	check(hits.size() == 1, "One throw of a %s is one hit on the robot (%d hits: %s)" % [id, hits.size(), hits])
	var ways := Ways.new()
	var counted := [0]
	ways.found.connect(func(_id: StringName, _t: String) -> void: counted[0] += 1)
	ways.add(piece.get_meta(&"way", &"") if is_instance_valid(piece) else &"")
	check(counted[0] == 1, "A robot beaten with a thrown %s counts as a way (its way is '%s')" % [id, piece.get_meta(&"way", &"") if is_instance_valid(piece) else &"?"])
	ways.free()
