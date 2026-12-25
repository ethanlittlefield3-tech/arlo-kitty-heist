extends FinishCase
## What he sees while he pulls: cables that snap one after the other, a robot that struggles, a big
## flap that is bent open by its edge.

func run() -> void:
	await cables()
	await it_struggles()
	await not_his_after_all()
	await a_flap()
	await a_wheel_of_a_car()

func _cords() -> RipCords:
	var all := get_tree().get_nodes_in_group(&"rip_cords").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return all[0] if all.size() > 0 else null

## Stands before a robot that reels, his hand on that part, until the pull begins.
func _pulling(r: Robot, id: StringName) -> RobotPart:
	r.stun(4.0)
	await ticks(3)
	var p := r.part(id)
	look_at_point(middle(p))
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 40)
	want.plate = false
	return p

func cables() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	var arm := await _pulling(r, &"arm_r")
	await ticks(2)
	var c := _cords()
	check(c != null and c.whole() >= 3, "While he pulls, cables hold on between the arm and the robot")
	if c == null:
		return
	var off := 0.0
	for one in c.cords:
		off = maxf(off, TestGrips.gap(arm, one.to.call()))
		off = maxf(off, TestGrips.gap(r.core, one.from.call()))
	check(off < 0.25, "They hang on both of them (%.2f m off at the most)" % off)
	var steps := {}
	while moves.state == RipMoves.Is.PULL:
		steps[c.whole()] = true
		await ticks(1)
	check(steps.size() >= 3, "They snap one after the other (%d steps)" % steps.size())
	check(not is_instance_valid(c) or c.whole() == 0, "and none holds any more once the arm is his")
	await get_tree().create_timer(0.7).timeout
	await ticks(40)
	check(_cords() == null, "The ends whip back and are gone")

func it_struggles() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	r.stun(4.0)
	await ticks(40)
	var away := func() -> float: return -(r.core.global_basis * (r.motion.body * r.core.center_of_mass - r.core.center_of_mass)).z
	var before: float = away.call()
	await _pulling(r, &"arm_r")
	await until(func() -> bool: return moves.state != RipMoves.Is.PULL, 60)
	var now: float = away.call()
	check(now - before > 0.03, "The robot throws its weight away from the hand that pulls (%.2f m)" % (now - before))

## He is torn away from it halfway: the arm goes back to its place and works again.
func not_his_after_all() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	var arm := await _pulling(r, &"arm_r")
	await ticks(9)
	var far := (arm.global_transform * arm.center_of_mass).distance_to(r.core.global_transform * arm.rest * arm.center_of_mass)
	check(far > 0.12, "Halfway the arm is out of its joint (%.2f m)" % far)
	moves.reset()
	await ticks(30)
	far = (arm.global_transform * arm.center_of_mass).distance_to(arm.goal * arm.center_of_mass)
	check(not arm.loose and arm.hold == RobotPart.Hold.SERVO and far < 0.05, "Let go of before it is off, the arm goes back to its place")

func a_flap() -> void:
	await start(Vector3(4.6, 0, -1.6), PI * 0.5)
	var r := Game.spawn(&"paver", Vector3.ZERO, Vector3(0, 0, -30)) as Paver
	r.begin_nothing()
	await ticks(10)
	# It reels: its hopper falls open.
	r.stun(6.0)
	await ticks(50)
	var flap := await _pulling(r, &"wing_r")
	check(moves.state == RipMoves.Is.PULL, "The flap of a Paver's hopper is in reach from the street")
	if moves.state != RipMoves.Is.PULL:
		return
	await ticks(1)
	var h := HeldPiece.half_of(flap)
	var hand := flap.global_transform.affine_inverse() * exo.palm_l.global_position - flap.center_of_mass
	check(absf(hand.y - h.y) < 0.2, "He has it by its free edge, not by its middle (%.2f of %.2f m up)" % [hand.y, h.y])
	var to := exo.palm_l.global_position - exo.eye.eye_now()
	check(exo.eye.forward().angle_to(to) < 0.75, "and sees his hand there (%.0f degrees off)" % rad_to_deg(exo.eye.forward().angle_to(to)))
	var was := flap.global_basis.get_rotation_quaternion()
	var bent := 0.0
	while moves.state == RipMoves.Is.PULL:
		if not flap.loose:
			bent = flap.global_basis.get_rotation_quaternion().angle_to(was)
		await ticks(1)
	check(bent > 0.3, "It bends down towards him before it lets go (%.0f degrees)" % rad_to_deg(bent))
	check(moves.holding() == flap, "and then it is his")

func a_wheel_of_a_car() -> void:
	await start(Vector3(3.0, 0, 0))
	var car := BigCar.park(&"sedan", Transform3D.IDENTITY, Color.RED)
	place.add_child(car)
	await ticks(10)
	for d: Dictionary in car.rip_spots():
		if d.id == &"wheel_1":
			look_at_point(car.global_transform * d.at)
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 40)
	want.plate = false
	await ticks(2)
	var c := _cords()
	check(c != null and c.whole() >= 1, "A car's wheel hangs on by its cables too")
	await until(func() -> bool: return moves.state == RipMoves.Is.FREE, 60)
	check(moves.holding() != null, "and comes off")
