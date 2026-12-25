extends FinishCase
## The door of a car comes off the same way, whether the car likes it or not.

func run() -> void:
	await start(Vector3(4.0, 0, 0))
	var car := TestRipCar.new()
	car.position = Vector3(0, 0.55, 0)
	place.add_child(car)
	await ticks(10)
	look_at_point(car.global_position + Vector3(0.9, 0.1, 0.2))
	await ticks(4)
	var o := moves.offer(&"left")
	check(o.get("what") == Hands.TEAR and o.get("body") == car, "Looking at the door of a car offers to tear it off")
	check(o.get("held") != true, "but a raised guard does not take it in passing")
	want.plate = true
	await until(func() -> bool: return moves.busy(), 10)
	await ticks(14)
	check(car.doors.size() == 1, "It comes away hinge by hinge")
	await until(func() -> bool: return moves.holding() != null, 40)
	exo.eye.yaw = -PI * 0.5
	exo.eye.pitch = 0.2
	want.plate = false
	var door := moves.holding()
	check(door != null and is_equal_approx(door.mass, 90.0), "and is in the fist")
	check(moves.held != null and moves.held.kind == HeldPiece.Kind.PLATE, "held like a shield, by its edge")
	if door == null:
		return
	await ticks(16)
	check(moves.holding() == null, "Guard let go: it flies")
	var turn := door.angular_velocity.length()
	check(turn > 6.0, "spinning like a disc (%.0f rad/s)" % turn)
	await ticks(20)
	exo.global_position = Vector3(-4.0, 0, 0)
	await ticks(4)
	look_at_point(car.global_position + Vector3(-0.9, 0.1, 0.2))
	await ticks(4)
	check(moves.offer(&"left").get("body") == car, "The other side has a door too")
	await guard()
	await until(func() -> bool: return moves.holding() != null, 60)
	await click()
	await ticks(30)
	look_at_point(car.global_position + Vector3(-0.9, 0.1, 0.2))
	await ticks(16)
	check(moves.offer(&"left").is_empty(), "and then no more")
	# He goes down in the middle of it.
	await start(Vector3(4.0, 0, 0))
	car = TestRipCar.new()
	car.position = Vector3(0, 0.55, 0)
	place.add_child(car)
	await ticks(10)
	look_at_point(car.global_position + Vector3(0.9, 0.1, 0.2))
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 30)
	await ticks(4)
	exo.respawn(Transform3D(Basis.IDENTITY, Vector3(9, 0, 9)))
	want.plate = false
	await ticks(3)
	var loose := get_tree().get_nodes_in_group(&"loose").filter(func(n: Node) -> bool: return n is RigidBody3D and is_equal_approx(n.mass, 90.0) and n.get_parent() != null)
	check(not moves.busy() and loose.any(func(b: RigidBody3D) -> bool: return not b.freeze and b.collision_layer == Layers.LOOSE), "Pulled away in the middle of it: the door just falls")
