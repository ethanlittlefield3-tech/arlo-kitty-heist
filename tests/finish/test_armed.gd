extends FinishCase
## A robot with a shield in front of it, plates round its heart and bent arms, like the Bulwark: his
## hands and his eye find their way there as well.

var r: TestBrute

func run() -> void:
	await the_shield()
	await between_the_plates()
	await a_bent_arm()
	await round_the_shield()
	await off_its_top()
	await with_a_piece_in_his_fist()

func _stand(at: Vector3, share := 1.0) -> void:
	await start(at, atan2(at.x, at.z))
	r = brute(Vector3.ZERO, PI, true)
	await ticks(8)
	look_at_point(r.center())
	if share < 1.0:
		r.hull = r.max_hull * share
	else:
		r.stun(3.0)
	await ticks(3)

## The nearest his eye comes to the robot while his hands are at it, besides what they hold.
func _at_it(but: Array[StringName] = []) -> float:
	var near := INF
	var n := 0
	while moves.busy() and n < 120:
		n += 1
		for p: Variant in r.parts.duplicate():
			if is_instance_valid(p) and not (p as RobotPart).loose and (p as RobotPart).id not in but:
				near = minf(near, TestGrips.gap(p, exo.eye.eye_now()))
		await ticks(1)
	return near

func the_shield() -> void:
	for sag: float in [0.0, 1.35]:
		var how := "a shield that hangs forward" if sag > 0.0 else "its shield"
		await _stand(Vector3(0.2, 0, 5.4), 0.12)
		r.sag = sag
		await ticks(25)
		r.hull = r.max_hull * 0.12
		var shield := r.part(&"shield")
		var boxes := shield.find_children("*", "CollisionShape3D", false, false)
		var on := [INF, INF]
		var by := [INF]
		var watch := every_picture(func() -> void:
			if moves.state != RipMoves.Is.FINISH:
				return
			for c: CollisionShape3D in boxes:
				var l := (c.get_global_transform_interpolated().affine_inverse() * exo.cam.global_position).abs() - (c.shape as BoxShape3D).size * 0.5
				by[0] = minf(by[0], l.max(Vector3.ZERO).length())
			if not shield.loose:       # the last picture before it comes off counts
				var hand := exo.palm_l.global_position
				on[0] = INF
				on[1] = hand.distance_to(exo.cam.global_position)
				for c: CollisionShape3D in boxes:
					var l := (c.get_global_transform_interpolated().affine_inverse() * hand).abs() - (c.shape as BoxShape3D).size * 0.5
					on[0] = minf(on[0], l.max(Vector3.ZERO).length()))
		await click()
		check(moves.state == RipMoves.Is.FINISH, "A robot at its end is finished from the front, also behind %s" % how)
		var near := await _at_it()
		watch.queue_free()
		check(shield.loose, "He tears %s out of the way" % how)
		check(on[0] < 0.12 and on[1] < 1.5, "his hand closes on its edge (%.2f m off it), at arm's length (%.2f m)" % on)
		check(near > 0.3, "his eye goes through nothing of that robot (%.2f m)" % near)
		check(by[0] > 0.25, "nor through the shield as it flies off (%.2f m)" % by[0])
		check(r.dead, "and ends the robot")
		await ticks(60)
		check(exo.hull >= 99.0, "What falls down there does not hurt him (%.0f)" % exo.hull)

func between_the_plates() -> void:
	await _stand(Vector3(0.2, 0, -4.4), 0.12)
	await click()
	await _at_it()
	check(r.dead and moves.move.title == &"heart_out", "From behind he reaches in between the plates")
	var near_all_let_him_by := (r.parts + [r.core]).all(func(p: Variant) -> bool: return not is_instance_valid(p) or exo in (p as RobotPart).get_collision_exceptions())
	var fast := 0.0
	for i in 45:
		await ticks(1)
		fast = maxf(fast, exo.velocity.length())
	var heart := moves.holding() as RobotPart
	var shine: Variant = null
	if heart != null:
		for m: Node in heart.find_children("*", "GeometryInstance3D", true, false):
			shine = (m as GeometryInstance3D).get_instance_shader_parameter(&"glow")
	check(shine is float and shine > 0.6, "Its heart still glows in his hand (%s)" % [shine])
	check(near_all_let_him_by, "What is left of it lets him by for half a second")
	check(fast < 8.0 and exo.global_position.y < 1.0, "and what is left of it does not throw him about (%.0f m/s, %.1f m up)" % [fast, exo.global_position.y])

func a_bent_arm() -> void:
	await _stand(Vector3(3.4, 0, 0.4))
	look_at_point(middle(r.part(&"arm_l")))
	await ticks(2)
	await guard()
	await until(func() -> bool: return moves.holding() != null, 60)
	var h := moves.held
	var thick := 0.0
	if h != null:
		var sizes := [h.half.x, h.half.y, h.half.z]
		sizes.sort()
		thick = sizes[1]
	check(h != null and thick < 0.3 and h.kind == HeldPiece.Kind.CLUB, "A bent arm comes off straight, for his fist (%.2f m thick)" % (thick * 2.0))

## Its shield hangs forward while it reels: whoever takes its fist from in front steps round it.
func round_the_shield() -> void:
	await _stand(Vector3(1.6, 0, 3.7))
	r.sag = 1.35
	await ticks(25)
	r.stun(3.0)
	exo.global_position = Vector3(1.6, 0, 3.7)
	look_at_point(middle(r.part(&"fist_l")))
	await ticks(1)
	look_at_point(middle(r.part(&"fist_l")))
	await guard()
	var near := INF
	var n := 0
	while moves.busy() and n < 60:
		await ticks(1)
		n += 1
		if moves.busy():
			near = TestGrips.gap(r.part(&"shield"), exo.eye.eye_now()) if moves.state == RipMoves.Is.PULL and moves.t > 0.1 else near
	check(moves.holding() == r.part(&"fist_l") or moves.holding() != null and (moves.holding() as RobotPart).id == &"fist_l", "From in front he gets its fist, past the shield")
	check(near > 0.3, "and steps round the shield for it (%.2f m from it)" % near)

func off_its_top() -> void:
	await _stand(Vector3(0.0, 0, -3.6))
	exo.global_position = Vector3(0.0, 1.2, -2.6)
	exo.velocity = Vector3.ZERO
	exo._leave_floor()
	look_at_point(middle(r.part(&"head")))
	await ticks(1)
	want.plate = true
	await ticks(2)
	want.plate = false
	check(moves.busy(), "He takes its head from behind, in the air")
	var near := await _at_it([&"head"])
	check(moves.holding() != null and near > 0.25, "His eye stays out of its body (%.2f m)" % near)

## Three ways that need his left hand: what was in it goes first.
func with_a_piece_in_his_fist() -> void:
	for at: Vector3 in [Vector3(0.2, 0, 5.4), Vector3(0.2, 0, -4.4), Vector3(0.2, 5.4, 0.6)]:
		await _stand(at, 0.12)
		var b := crate(exo.eye.eye_now() + exo.eye.forward() * 1.2, 120.0, 0.6)
		moves.take(b, Seen.hand(Vector3(0, 0.3, 0), Vector3.FORWARD, Vector3.UP), &"torn")
		if at.y > 1.0:
			exo.global_position = at
			exo.velocity = Vector3(0, -6, 0)
			exo._leave_floor()
			await ticks(1)
		await click()
		var how: StringName = moves.move.title if moves.move else &"nothing"
		var empty := await until(func() -> bool: return moves.held == null, 20)
		await until(func() -> bool: return not moves.busy(), 100)
		check(r.dead and empty >= 0, "With a piece in his fist: %s, and the piece flies in first" % how)
		await ticks(20)
		check(is_instance_valid(b) and not b.freeze and b.linear_velocity.length() < 25.0 and exo.hull >= 99.0, "It glances off and lies about like anything else")
