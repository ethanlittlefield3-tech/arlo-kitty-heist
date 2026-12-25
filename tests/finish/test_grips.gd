class_name TestGrips
extends FinishCase
## The hands are where the work is: on what he tears, on what he holds, on what he ends.

func run() -> void:
	await on_the_arm()
	await in_the_hand()
	await no_jump()
	half_a_turn()
	await end_for_end()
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
	var at := func() -> Vector3: return exo.cam.global_transform.affine_inverse() * (_drawn(piece) * spot)
	# By picture and by the time that one shows: now and then two ticks go into one picture.
	var was: Array[Vector3] = [at.call()]
	var then: Array[int] = [Engine.get_physics_frames()]
	var fast: Array[float] = [0.0]
	var eyes := every_picture(func() -> void:
		var now: Vector3 = at.call()
		var went := maxi(Engine.get_physics_frames() - then[0], 1)
		fast[0] = maxf(fast[0], now.distance_to(was[0]) / went)
		was[0] = now
		then[0] = Engine.get_physics_frames())
	await ticks(40)
	eyes.queue_free()
	var most := fast[0]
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

## With half a turn between how it came off and how it hangs in his fist there are two ways round.
func half_a_turn() -> void:
	var a := Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO)
	var way := OneWay.new()
	var most := 0.0
	var plain := 0.0
	var was: Quaternion
	var was_plain: Quaternion
	for i in 20:
		var b := Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, PI + 0.02 * (1.0 if i % 2 == 0 else -1.0)), Vector3.ONE)
		var now := way.between(a, b, 0.5).basis.get_rotation_quaternion()
		var now_plain := a.interpolate_with(b, 0.5).basis.get_rotation_quaternion()
		if i > 0:
			most = maxf(most, now.angle_to(was))
			plain = maxf(plain, now_plain.angle_to(was_plain))
		was = now
		was_plain = now_plain
	check(plain > 1.0, "Half a turn from how it came off to how it hangs: the plain blend jumps (%.0f degrees)" % rad_to_deg(plain))
	check(most < 0.1, "his hand goes on round the way it began (%.0f degrees)" % rad_to_deg(most))
	var at := way.between(a, Transform3D(Basis(Vector3.UP, 0.9), Vector3.ONE), 1.0)
	check(at.basis.get_rotation_quaternion().angle_to(Quaternion(Vector3.UP, 0.9)) < 0.01 and at.origin.is_equal_approx(Vector3.ONE), "and gets there")

## A piece in his fist is drawn where he has it; before that where the physics has it, between two ticks.
static func _drawn(p: Node3D) -> Transform3D:
	return p.global_transform if p.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF else p.get_global_transform_interpolated()

## Torn off by its middle, a long piece could hang either way up. It stays the way up that he has it.
func end_for_end() -> void:
	await start(Vector3(0, 0, 3.2))
	var turned := 0
	for i in 9:
		for up: float in [1.0, -1.0]:
			var b := crate(Vector3(3, 1.2, 0), 200.0)
			((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.4, 2.0, 0.45)
			var h := HeldPiece.new()
			h.take(b, Seen.grip(Vector3(0, -0.2 + 0.05 * i, 0.22), Vector3(0, up, 0), Vector3(0.3, 0, 1)), exo.cam.global_transform)
			if h.palm.basis.x.y * up < 0.0:
				turned += 1
			h.let_go(Vector3.ZERO, Vector3.ZERO)
			b.free()
	check(turned == 0, "He never turns a piece end for end in his hand (%d of 18 times)" % turned)
	# Taken near its end, with the long rest of it hanging down: that comes up out of his fist.
	var over: Array[Vector3] = []
	for i in 12:
		var b := crate(Vector3(3, 1.2, 0), 200.0)
		((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.4, 2.0, 0.45)
		var h := HeldPiece.new()
		var wrist := Vector3(0.03 * sin(i * 2.0), 0.02 * cos(i * 3.0), 1)
		b.global_transform = exo.cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.2, -0.9, -1.2))
		h.take(b, Seen.grip(Vector3(0, 0.6, 0.22), Vector3(0.02 * sin(i * 5.0), 1, 0), wrist), exo.cam.global_transform)
		h.fresh = 0.7
		over.append(h.want(Vector2.ZERO, 0.0) * h.in_palm() * Vector3(0, -1, 0))
		h.let_go(Vector3.ZERO, Vector3.ZERO)
		b.free()
	var apart := 0.0
	for at in over:
		apart = maxf(apart, at.distance_to(over[0]))
	check(apart < 0.35, "Half way over it is always in the same place (%.2f m apart)" % apart)
	check(over[0].z < -0.6, "and that is in front of him, not in his face (%.1f m ahead)" % -over[0].z)
