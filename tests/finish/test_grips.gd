class_name TestGrips
extends FinishCase
## The hands are where the work is: on what he tears, on what he holds, on what he ends.

func run() -> void:
	await on_the_arm()
	await in_the_hand()
	await no_jump()
	await on_the_robot()

## How far a place is from the outside of a robot's part (0 inside it).
static func gap(p: RobotPart, at: Vector3) -> float:
	var l := p.global_transform.affine_inverse() * at - p.center_of_mass
	var h := GadgetKit.half(p)
	return (l.abs() - h).max(Vector3.ZERO).length()

func on_the_arm() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	r.stun(3.0)
	await ticks(2)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 40)
	want.plate = false
	await ticks(2)
	var worst := 0.0
	var brace := 0.0
	var n := 0
	while moves.state == RipMoves.Is.PULL:
		worst = maxf(worst, exo.palm_l.global_position.distance_to(moves.spot.grip()))
		if n > 3:
			brace = maxf(brace, gap(r.core, exo.hand_r.global_position))
		n += 1
		await ticks(1)
	check(n > 5 and worst < 0.2, "While he tears, his left hand is on it (%.2f m off at the most)" % worst)
	check(brace < 0.3, "and the pile is set against the robot's body (%.2f m)" % brace)

func in_the_hand() -> void:
	var arm := await with_arm()
	await ticks(30)
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		i.take(want)
		i.turn = Vector2(0.09, 0.01)
	var worst := 0.0
	for i in 24:
		await ticks(1)
		worst = maxf(worst, (arm.global_transform * moves.held.hold_at).distance_to(exo.palm_l.global_position))
	check(worst < 0.16, "What he holds is in his hand, however fast he turns (%.2f m)" % worst)

func no_jump() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	r.stun(3.0)
	await ticks(2)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 40)
	want.plate = false
	var piece := r.part(&"arm_r")
	# One fixed place on it: its middle moves by itself when the fist becomes one piece with the arm.
	var spot := piece.center_of_mass
	var at := func() -> Vector3: return exo.cam.global_transform.affine_inverse() * (piece.global_transform * spot)
	var was: Vector3 = at.call()
	var most := 0.0
	for i in 40:
		await ticks(1)
		var now: Vector3 = at.call()
		most = maxf(most, now.distance_to(was))
		was = now
	check(most < 0.3, "It never jumps on its way into his hand (%.2f m in one tick at the most)" % most)

func on_the_robot() -> void:
	for side: Vector3 in [Vector3(0, 0, 3.6), Vector3(0, 0, -3.6)]:
		await start(side)
		var r := brute()
		await ticks(4)
		look_at_point(r.center())
		r.hull = r.max_hull * 0.12
		await ticks(3)
		await click()
		await until(func() -> bool: return moves.state == RipMoves.Is.FINISH and moves.move.t > 0.2, 60)
		var near := INF
		for p in r.parts:
			near = minf(near, gap(p, exo.palm_l.global_position))
		check(near < 0.25, "Finishing from %s: the left hand has it (%.2f m)" % ["the front" if side.z > 0 else "behind", near])
		await until(func() -> bool: return not moves.busy(), 90)
