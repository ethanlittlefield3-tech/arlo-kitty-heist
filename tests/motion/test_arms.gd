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
	await every_gadget_leaves_the_hand_in_its_own_way()
	await a_caught_blow_loads_the_hammer_by_itself()
	await after_two_quick_punches_the_arm_counts_to_the_moment_for_the_third()
	await the_third_in_its_moment_is_big_and_a_mashed_one_is_a_slap()
	await in_an_opening_the_arm_stays_buried_and_then_tears_out()
	await a_wall_in_front_of_the_chest_pushes_the_arms_back()
	await a_suit_that_has_taken_too_much_shows_it_and_a_whole_one_does_not()
	await nobody_who_has_nothing_to_do_stands_quite_still()
	await whatever_happens_at_once_the_arms_stay_arms()
	await the_arms_cost_next_to_nothing()

func less(a: float, most: float, rule: String) -> void:
	check(a < most, "%s (%.3f)" % [rule, a])

func more(a: float, least: float, rule: String) -> void:
	check(a > least, "%s (%.3f)" % [rule, a])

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

func every_gadget_leaves_the_hand_in_its_own_way() -> void:
	await start()
	await ticks(60)
	var home := wrist(exo.arms.l)
	var ways: Array[PackedVector3Array] = []
	for what: StringName in [&"tether", &"puck", &"resonator", &"throw", &"stay", &"flip"]:
		exo.pose_l(what)
		await ticks(2)
		var p := exo.cam.to_local(exo.palm_l.global_position)
		var edge := tan(deg_to_rad(exo.cam.fov * 0.5))
		check(p.z < -0.4 and p.y > p.z * edge and absf(p.x) < -p.z * edge * 1.7, "%s: the hand is in the picture as it lets go %s" % [what, p])
		var way := PackedVector3Array()
		for i in 12:
			await ticks(1)
			way.append(wrist(exo.arms.l))
			way.append(exo.arms.l.fore.position)
		ways.append(way)
		await ticks(105)
		near(wrist(exo.arms.l).distance_to(home), 0.0, 0.03, "%s: and the arm comes home" % what)
	for i in 4:
		for k in i:
			var apart := 0.0
			for n in ways[i].size():
				apart = maxf(apart, ways[i][n].distance_to(ways[k][n]))
			more(apart, 0.09, "throw %d looks unlike throw %d" % [i, k])

func a_caught_blow_loads_the_hammer_by_itself() -> void:
	await start()
	await ticks(40)
	var a := exo.arms.right
	var rest := a.ram.position.z
	exo.pile.gift = exo.tune.gift
	await ticks(20)
	more(a.ram.position.z - rest, 0.08, "the hammer has flown back")
	for i in 3:
		more(a.gauges[i].emission_energy_multiplier, 1.0, "lamp %d is lit" % (i + 1))
	exo.pile.gift = 0.0
	await ticks(60)
	near(a.ram.position.z, rest, 0.01, "home again when the chance is gone")
	less(a.gauges[2].emission_energy_multiplier, 0.2, "and the lamps are out")

## Two quick punches at something heavy, both of them landed.
func one_two() -> void:
	await tap(&"pile", 3)
	await ticks(13)
	await tap(&"pile", 3)
	await ticks(2)

func lamps() -> int:
	return exo.arms.right._count

func after_two_quick_punches_the_arm_counts_to_the_moment_for_the_third() -> void:
	await start()
	box(Vector3(0, 2, -3.2), Vector3(6, 4, 1))
	await ticks(40)
	var home := wrist(exo.arms.r)
	await one_two()
	var said := PackedInt32Array()
	var high := -INF
	var click := -1
	for i in 70:
		await frames(1)
		if said.is_empty() or said[-1] != lamps():
			said.append(lamps())
		if lamps() == 3 and click < 0:
			click = i
			check(exo.pile.now(), "the third lamp says now, and not before")
		if exo.pile.now():
			high = maxf(high, wrist(exo.arms.r).y)
	check(said == PackedInt32Array([0, 1, 2, 3, 0]), "its lamps count one, two, now, and go out when the moment is over (%s)" % str(said))
	more(high - home.y, 0.15, "the arm is drawn back high while the moment lasts, metres over where it rests")
	await ticks(60)
	near(wrist(exo.arms.r).distance_to(home), 0.0, 0.03, "nothing came of it, and it is back at rest")

func the_third_in_its_moment_is_big_and_a_mashed_one_is_a_slap() -> void:
	var out := {}
	for how: String in ["timed", "mashed"]:
		await start()
		box(Vector3(0, 2, -3.2), Vector3(6, 4, 1))
		await ticks(40)
		await one_two()
		if how == "mashed":
			await ticks(11)
		else:
			for i in 60:
				if exo.pile.now():
					break
				await ticks(1)
			await ticks(4)
		var from := exo.hand_r.position
		var most := 0.0
		var left_ := INF
		want.pile = true
		for i in 30:
			await frames(1)
			if i == 2:
				want.pile = false
			most = maxf(most, -exo.hand_r.position.z)
			left_ = minf(left_, exo.arms.r.at.x.x)
		out[how] = [most, left_, from.y]
		check(exo.pile.timed == (how == "timed"), "the third was " + how)
	more(out.timed[0], out.mashed[0] + 0.3, "the one in its moment goes a lot further out than the slap (%.2f m)" % out.mashed[0])
	less(out.timed[1], 0.1, "and right across the picture")
	more(out.mashed[1], 0.15, "the slap stays on its own side")

func in_an_opening_the_arm_stays_buried_and_then_tears_out() -> void:
	await start()
	await ticks(30)
	var a := exo.arms.right
	var h := Hit.make(Hit.PILE, 100.0, exo.eye.eye_now() + exo.eye.forward() * 2.5, exo.eye.forward(), exo, exo)
	var after := {}
	for deep: bool in [false, true]:
		h.in_opening = deep
		exo.pile.ram = true
		exo.pile.state = PileDriver.State.STRIKE
		a.fire(1.0, 1.0)
		await frames(3)
		exo.pile.back_time = 0.6
		exo.pile._go(PileDriver.State.BACK)
		a._on_hit(h)
		var n := 0
		var back := 0.0
		for i in 50:
			await frames(1)
			n += 1 if a._out > 0.7 else 0
			back = maxf(back, exo.arms.r.turn.x.x)
		after[deep] = [n, back]
		await ticks(60)
	more(after[true][0], after[false][0] + 3, "frames the pile stays in what stood open, against %d in closed armour" % after[false][0])
	more(after[true][1], 0.3, "and then the arm comes out with a jerk, radians")

func a_wall_in_front_of_the_chest_pushes_the_arms_back() -> void:
	await start()
	await ticks(60)
	var home := wrist(exo.arms.r)
	var wall := box(exo.global_position + Vector3(0, 3, -1.4), Vector3(8, 6, 1))
	await ticks(60)
	more(wrist(exo.arms.r).z - home.z, 0.07, "the right arm is drawn in")
	wall.free()
	await ticks(60)
	near(wrist(exo.arms.r).distance_to(home), 0.0, 0.03, "and out again when the wall has gone")

func a_suit_that_has_taken_too_much_shows_it_and_a_whole_one_does_not() -> void:
	await start()
	await ticks(60)
	var most := [0.0, 0.0]
	for hurt in 2:
		exo.hull = exo.tune.hull * (0.12 if hurt == 1 else 1.0)
		exo.arms._glitch_in = 0.3
		var was_r := wrist(exo.arms.r)
		var was_l := wrist(exo.arms.l)
		for i in 90:
			exo.set(&"_since_hurt", -99.0)
			await ticks(1)
			most[hurt] = maxf(most[hurt], maxf(wrist(exo.arms.r).distance_to(was_r), wrist(exo.arms.l).distance_to(was_l)))
	less(most[0], 0.012, "a whole suit holds its arms still")
	more(most[1], 0.03, "a broken one drops an arm now and then")

func nobody_who_has_nothing_to_do_stands_quite_still() -> void:
	await start()
	await ticks(40)
	for what in 4:
		exo.arms._did = what
		exo.arms.quiet = 60.0
		var was_r := wrist(exo.arms.r)
		var was_l := wrist(exo.arms.l)
		var most := 0.0
		for i in 50:
			await ticks(1)
			most = maxf(most, maxf(wrist(exo.arms.r).distance_to(was_r), wrist(exo.arms.l).distance_to(was_l)))
		check(exo.arms._doing == what, "it does thing %d" % what)
		more(most, 0.03, "and one can see it")
		want.move = Vector2(0, 1)
		await ticks(8)
		check(exo.arms._doing == -1, "but any step ends it")
		want.move = Vector2.ZERO
		await ticks(50)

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
			exo.pose_l([&"throw", &"tether", &"puck", &"resonator"][(i / 90) % 4])
			exo.pile.gift = 1.0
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
