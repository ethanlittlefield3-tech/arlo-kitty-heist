extends FinishCase
## What was torn off is in the left fist: a shield, and a thing to throw.

func run() -> void:
	await in_the_fist()
	await thrown()
	await on_the_run()
	await shield()
	await let_go()
	await dropped()

func in_the_fist() -> void:
	var arm := await with_arm()
	check(arm != null and arm.freeze and arm.collision_layer == 0, "The piece in the fist gets in nobody's way")
	want.move = Vector2(0, -1)
	await ticks(60)
	want.move = Vector2.ZERO
	var near_: float = (arm.global_transform * moves.held.hold_at).distance_to(exo.eye.eye_now())
	check(near_ < 1.6, "It goes where he goes (%.1f m from the eye)" % near_)
	check(exo.hands.left == &"" and not exo.plate.up, "A short press is enough to keep it")

func thrown() -> void:
	var arm := await with_arm()
	var foe := brute(Vector3(0, 0, -16))
	await ticks(10)
	# The first robot is in the way: take it out.
	for n in place.get_children():
		if n is TestBrute and n != foe:
			n.free()
	look_at_point(foe.center())
	await ticks(2)
	want.pile = true
	await until(func() -> bool: return moves.holding() == null, 30)
	want.pile = false
	check(moves.holding() == null and not arm.freeze, "Left click throws it")
	check(arm.linear_velocity.length() > 40.0, "fast (%.0f m/s)" % arm.linear_velocity.length())
	check(exo.pile.state == PileDriver.State.READY, "and the pile does not strike with the same click")
	var hits: Array[Hit] = []
	foe.hurt_taken.connect(func(h: Hit) -> void: hits.append(h))
	await ticks(60)
	check(not hits.is_empty() and foe.hull < 300.0, "It flies where he looks and hurts what it meets (%.0f left)" % foe.hull)
	if hits.is_empty():
		return
	check(hits[0].by == exo, "and he gets the credit")
	check(hits.filter(func(h: Hit) -> bool: return h.via == arm).size() == 1, "One throw is one blow")
	check(hits[0].via != null and hits[0].via.get_meta(&"way", &"") == &"arm", "It counts as its own way to win")

## Neither his own run nor the robot's spoils his aim.
func on_the_run() -> void:
	for he: bool in [true, false]:
		var who := "He runs to the side" if he else "The robot runs to the side"
		var arm := await with_arm()
		exo.global_position = Vector3(0, 0, 40)
		await ticks(20)
		var r := brute(Vector3(4, 0, 8))
		await ticks(5)
		var hits: Array[Hit] = []
		r.hurt_taken.connect(func(h: Hit) -> void: hits.append(h))
		exo.brain = func(i: ExoInput, dt: float) -> void:
			i.take(want)
			look_at_point(r.center())
			if not he:
				r._at.x -= 14.0 * dt
		if he:
			exo.velocity = Vector3(18, 3, 0)
			exo._leave_floor()
		else:
			await ticks(40)
		var fast := exo.velocity.length() if he else r.core.linear_velocity.length()
		await click()
		await until(func() -> bool: return not hits.is_empty(), 90)
		check(fast > 12.0 and not hits.is_empty() and hits[0].via == arm, "%s (%.0f m/s): what he throws still hits it" % [who, fast])

func shield() -> void:
	var arm := await with_arm()
	exo.hull = 100.0
	want.plate = true
	await ticks(14)
	var f := exo.eye.forward()
	exo.take_hit(Hit.make(Hit.SHOT, 30.0, exo.chest() + f, -f))
	check(exo.hull == 100.0, "Guard held: it stops what comes from the front")
	check(not exo.plate.up, "in place of the plate")
	exo.take_hit(Hit.make(Hit.SHOT, 30.0, exo.chest() - f, f))
	check(exo.hull < 100.0, "not what comes from behind")
	exo.hull = 100.0
	var ate := 0
	while moves.holding() == arm and ate < 40:
		exo.take_hit(Hit.make(Hit.SHOT, 20.0, exo.chest() + f, -f))
		ate += 1
		await ticks(1)
	check(ate > 3 and ate < 20, "until it is used up and breaks (%d more)" % ate)
	await ticks(3)
	check(exo.plate.up, "then the plate is there again, with the same button")
	want.plate = false

func let_go() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	r.stun(3.0)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.holding() != null, 60)
	var arm := moves.holding()
	await ticks(20)
	check(moves.holding() == arm, "Guard still held after tearing: he keeps it")
	exo.eye.yaw = PI
	exo.eye.pitch = 0.1
	want.plate = false
	await ticks(12)
	check(moves.holding() == null and arm.linear_velocity.z > 30.0, "Letting go gives it back: it flies (%.0f m/s)" % arm.linear_velocity.z)

func dropped() -> void:
	var arm := await with_arm()
	exo.hull = 5.0
	exo.take_hit(Hit.make(Hit.BLAST, 500.0, exo.chest() - exo.eye.forward(), exo.eye.forward()))
	await ticks(2)
	check(not exo.alive and moves.holding() == null, "He goes down: it drops out of his hand")
	check(not arm.freeze and arm.collision_layer == Layers.LOOSE, "and lies in the street like anything else")
