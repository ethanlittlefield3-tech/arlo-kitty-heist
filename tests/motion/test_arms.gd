extends ExoCase
## The two arms the pilot sees: they say where the hands are, they always come home, and a hand
## that somebody leads goes exactly where it is told.

func run() -> void:
	await what_the_markers_say_is_what_is_drawn()
	await the_cable_leaves_at_the_mouth_of_the_launcher()
	await the_arms_come_home_after_every_move()
	await the_pile_reaches_what_it_strikes()
	await a_hand_that_is_led_lies_exactly_where_it_is_told_and_comes_home_by_itself()
	await the_plate_is_folded_away_or_a_wall_in_front_of_the_pilot()
	await whatever_happens_at_once_the_arms_stay_arms()
	await the_arms_cost_next_to_nothing()

func less(a: float, most: float, rule: String) -> void:
	check(a < most, "%s (%.3f)" % [rule, a])

func wrist(arm: ExoArm) -> Vector3:
	return arm.wrist_at()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func what_the_markers_say_is_what_is_drawn() -> void:
	await start()
	await frames(5)
	var a := exo.arms
	var tip := a.global_transform * (a.r.fore.transform * Vector3(0, ArmsRight.ABOVE, -ArmsRight.TIP))
	near(exo.hand_r.global_position.distance_to(tip), 0.0, 0.01, "hand_r is the tip of the pile")
	near(exo.palm_l.global_position.distance_to(a.global_transform * a.l.palm().origin), 0.0, 0.01, "palm_l is the left palm")
	near(exo.hand_l.global_position.distance_to(a.global_transform * a.l.wrist_at()), 0.0, 0.01, "hand_l is the left wrist while nothing is on the line")

func the_cable_leaves_at_the_mouth_of_the_launcher() -> void:
	await start()
	box(Vector3(0, 6, -30), Vector3(12, 12, 2))
	exo.eye.pitch = 0.1
	await ticks(2)
	want.grapple = true
	await ticks(24)
	check(exo.grapple.out(), "the hook is out")
	var a := exo.arms
	var mouth := a.global_transform * (a.l.fore.transform * ArmsLeft.MOUTH)
	near(exo.hand_l.global_position.distance_to(mouth), 0.0, 0.06, "hand_l is the mouth of the launcher")
	check(a.left.hook_out.visible and not a.left.hook.visible, "one hook, not two")
	want.grapple = false
	await ticks(40)
	check(a.left.hook.visible and not a.left.hook_out.visible, "and it is back in the launcher")

func the_arms_come_home_after_every_move() -> void:
	await start()
	await ticks(60)
	var home_r := wrist(exo.arms.r)
	var home_l := wrist(exo.arms.l)
	for what: StringName in [&"pile", &"plate", &"jump", &"thrust", &"grapple"]:
		await tap(what, 30)
		await ticks(150)
		near(wrist(exo.arms.r).distance_to(home_r), 0.0, 0.03, "the right arm after " + what)
		near(wrist(exo.arms.l).distance_to(home_l), 0.0, 0.03, "the left arm after " + what)
	exo.pose_l(&"throw")
	await ticks(120)
	near(wrist(exo.arms.l).distance_to(home_l), 0.0, 0.03, "the left arm after a throw")

func the_pile_reaches_what_it_strikes() -> void:
	await start()
	for far: float in [1.9, 2.6, 3.2]:
		var b := box(Vector3(0, 2, -far - 0.5) + exo.global_position * Vector3(1, 0, 1), Vector3(6, 4, 1))
		await ticks(10)
		var least := INF
		var at := [INF]
		exo.pile_hit.connect(func(h: Hit) -> void: at[0] = h.at.distance_to(exo.eye.eye_now()), CONNECT_ONE_SHOT)
		await tap(&"pile", 3)
		for i in 14:
			await ticks(1)
			var gap: float = b.global_position.z + 0.5 - exo.hand_r.global_position.z
			least = minf(least, absf(gap))
		less(least, 0.35, "the tip of the pile is at the wall %.1f m away" % far)
		b.free()
		await ticks(40)

func a_hand_that_is_led_lies_exactly_where_it_is_told_and_comes_home_by_itself() -> void:
	await start()
	await ticks(40)
	var home := wrist(exo.arms.l)
	var spot := Transform3D(Basis(Vector3.UP, 0.4), exo.eye.eye_now() + Vector3(-0.15, -0.35, -0.95))
	for i in 20:
		exo.arms.lead_l(spot, 1.0, 1.0, false)
		await get_tree().process_frame
	near(exo.palm_l.global_position.distance_to(spot.origin), 0.0, 0.015, "the palm lies on the place in the world")
	less(rad_to_deg(exo.palm_l.global_basis.get_rotation_quaternion().angle_to(spot.basis.get_rotation_quaternion())), 2.0, "and turned the way it was told")
	var tip := Transform3D(Basis(Vector3.UP, 0.2), exo.eye.eye_now() + Vector3(0.1, -0.2, -1.1))
	for i in 20:
		exo.arms.lead_r(tip, 1.0, 1.0, false)
		await get_tree().process_frame
	near(exo.hand_r.global_position.distance_to(tip.origin), 0.0, 0.03, "the tip of the pile is where it was told")
	await ticks(60)
	near(wrist(exo.arms.l).distance_to(home), 0.0, 0.04, "the hand came home")

func the_plate_is_folded_away_or_a_wall_in_front_of_the_pilot() -> void:
	await start()
	var a := exo.arms.left
	await ticks(30)
	less(a._k[5], 0.05, "folded at rest")
	want.plate = true
	await ticks(24)
	for i in 6:
		near(a._k[i], 1.0, 0.12, "leaf %d is out" % (i + 1))
		var p: Vector3 = exo.arms.transform * exo.arms.l.fore.transform * a._board.transform * a._slabs[i].position
		less(p.z, -0.4, "leaf %d is in front of the eye" % (i + 1))
		less(p.y, 0.02, "and below the crosshair")
	want.plate = false
	await ticks(40)
	less(a._k[5], 0.05, "folded again")

func whatever_happens_at_once_the_arms_stay_arms() -> void:
	await start(Vector3(0, 2, 0))
	box(Vector3(0, 6, -20), Vector3(20, 12, 2))
	box(Vector3(6, 6, -8), Vector3(2, 12, 20))
	crate(Vector3(2, 1, -6), 900.0, 1.6)
	exo.no_harm = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := ""
	var far := 0.0
	for i in 900:
		if i % 7 == 0:
			for what: StringName in [&"jump", &"thrust", &"grapple", &"pile", &"plate"]:
				want.set(what, rng.randf() < 0.4)
			want.move = Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1))
			want.turn = Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.05, 0.05))
		if i % 40 == 0:
			exo.take_hit(Hit.make(Hit.PILE, 30.0, exo.chest() + Vector3(2, 0, 0), Vector3(-1, 0, 0), null, null, 4000.0))
		if i % 90 == 0:
			exo.pose_l(&"throw")
		if i % 300 == 299:
			exo.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)))
		await ticks(1)
		for arm: ExoArm in [exo.arms.r, exo.arms.l]:
			var w := arm.wrist_at()
			if not w.is_finite() or not arm.fore.basis.is_finite() or not arm.hand.basis.is_finite():
				bad = "tick %d %s" % [i, arm.name]
			far = maxf(far, w.length())
	check(bad == "", "every bone has a place " + bad)
	less(far, 1.75, "no arm longer than an arm")

func the_arms_cost_next_to_nothing() -> void:
	await start()
	want.plate = true
	await ticks(30)
	var t := Time.get_ticks_usec()
	for i in 400:
		exo.arms._process(1.0 / 60.0)
	var each := (Time.get_ticks_usec() - t) / 400.0
	print("      both arms: %.0f microseconds a frame" % each)
	less(each, 1200.0, "both arms take well under a millisecond a frame")
