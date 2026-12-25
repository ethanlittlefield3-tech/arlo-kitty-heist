extends TestCase
## What lies on top of every robot: how heavy it looks, and that it stays only a look.

func run() -> void:
	await a_robot_with_the_kit_goes_exactly_where_one_without_goes()
	await a_foot_that_stands_does_not_slide()
	await a_struck_arm_gives_way_and_comes_back()
	await what_only_hangs_there_swings()
	await a_stunned_robot_sags_and_one_on_the_hook_hangs_like_a_rag()
	await one_that_stands_open_shows_it_from_head_to_foot()
	await a_heavy_blow_through_an_opening_throws_it_back()
	await a_dead_walker_falls_over_before_it_comes_apart()
	await a_dead_flyer_spins_out_of_the_sky()
	await a_machine_on_tracks_holds_itself_on_its_springs()
	await a_flap_turns_about_its_hinge_only()
	await a_dead_machine_on_tracks_is_thrown_up_and_comes_down_on_its_belly()
	await whatever_happens_nothing_flies_off_by_itself()
	await its_own_code_goes_on_moving_what_is_drawn_on_its_body()
	await a_dead_thing_in_the_air_that_nothing_holds_up_drops_like_a_stone()
	await it_costs_next_to_nothing()

var home: Node3D

func strider(at := Vector3.ZERO) -> MotionStrider:
	if home == null:
		home = yard(false)
	var r := MotionStrider.new()
	r.position = at
	home.add_child(r)
	return r

func fresh() -> void:
	if home:
		home.free()
		home = null
	await ticks(1)

func less(a: float, most: float, rule: String) -> void:
	check(a < most, "%s (%.3f)" % [rule, a])

func more(a: float, least: float, rule: String) -> void:
	check(a > least, "%s (%.3f)" % [rule, a])

func a_robot_with_the_kit_goes_exactly_where_one_without_goes() -> void:
	await fresh()
	var a := strider(Vector3(-20, 0, 0))
	var b := strider(Vector3(20, 0, 0))
	b.motion.on = false
	for r: MotionStrider in [a, b]:
		r.walk = Vector3(0, 0, -3)
	await ticks(180)
	for r: MotionStrider in [a, b]:
		r.walk = Vector3.ZERO
	await ticks(90)
	var d := (a.core.global_position + Vector3(20, 0, 0)) - (b.core.global_position - Vector3(20, 0, 0))
	near(d.length(), 0.0, 0.03, "the kit is a look: the robot ends where it would have ended")
	check(a.steps >= 5, "and it got there on its feet (%d steps)" % a.steps)

func a_foot_that_stands_does_not_slide() -> void:
	await fresh()
	var r := strider()
	await ticks(30)
	r.walk = Vector3(1.0, 0, -3)
	var slip := 0.0
	var was := {}
	for i in 240:
		await ticks(1)
		for f in r.gait.feet:
			var at: Vector3 = f.foot.global_position
			if f.up or i < 3:
				was.erase(f)
			elif not was.has(f):
				was[f] = [at, i]
			elif i > was[f][1] + 3:
				slip = maxf(slip, Vector2(at.x - was[f][0].x, at.z - was[f][0].z).length())
	less(slip, 0.12, "a foot that stands stays where it stands")

func a_struck_arm_gives_way_and_comes_back() -> void:
	await fresh()
	var r := strider()
	await ticks(60)
	var arm := r.part(&"arm_r")
	var j := r.motion.joint(&"arm_r")
	arm.take_hit(Hit.make(Hit.PILE, 60.0, arm.global_transform * Vector3(0, -1.0, -0.4), Vector3(0, 0, 1), null, null, 2000.0))
	var most := 0.0
	for i in 40:
		await ticks(1)
		most = maxf(most, j.r.length())
	more(rad_to_deg(most), 6.0, "a struck arm swings away, degrees")
	await ticks(120)
	less(rad_to_deg(j.r.length()), 1.5, "and comes back")

func what_only_hangs_there_swings() -> void:
	await fresh()
	var r := strider()
	var lamp: Node3D = r.core.find_child("swing_lamp", true, false)
	var off := func() -> float: return rad_to_deg((lamp.global_basis * Vector3.DOWN).angle_to(Vector3.DOWN))
	await ticks(60)
	less(off.call(), 4.0, "a lamp under a robot that stands hangs straight down (degrees)")
	r.walk = Vector3(0, 0, -5)
	await ticks(90)
	r.walk = Vector3.ZERO
	var most := 0.0
	for i in 60:
		await ticks(1)
		most = maxf(most, off.call())
	more(most, 6.0, "when the robot stops, its lamp swings on (degrees)")
	r.core.linear_velocity = Vector3(0, 0, -30)
	most = 0.0
	for i in 60:
		await ticks(1)
		most = maxf(most, (lamp.global_basis * Vector3.DOWN).angle_to(r.core.global_basis * r.motion.body.basis * Vector3.DOWN))
	less(rad_to_deg(most), 75.0, "and however hard it is thrown about, it never turns up into the robot (degrees)")

func a_stunned_robot_sags_and_one_on_the_hook_hangs_like_a_rag() -> void:
	await fresh()
	var r := strider()
	await ticks(60)
	var head := r.part(&"head")
	var up: float = head.global_transform.basis.z.y
	r.stun(1.0)
	await ticks(30)
	more(head.global_transform.basis.z.y - up, 0.25, "stunned, its head sinks")
	await ticks(150)
	near(head.global_transform.basis.z.y, up, 0.06, "and comes up again")
	r.hauled(true)
	for i in 90:
		var c := r.core
		c.linear_velocity += ((Vector3(0, 11, 0) - c.global_position) * 14.0 - c.linear_velocity * 4.0) * (1.0 / 60.0)
		c.angular_velocity = Vector3(0, 0, -2.0) if i < 45 else Vector3.ZERO
		await ticks(1)
	var arm := r.part(&"arm_r")
	var down: Vector3 = (arm.global_transform.basis * Vector3.DOWN)
	var tilted: float = rad_to_deg(r.core.global_basis.y.angle_to(Vector3.UP))
	more(tilted, 40.0, "swung on the hook the body turns over, degrees")
	less(rad_to_deg(down.angle_to(Vector3.DOWN)), tilted * 0.75, "and its arm hangs more to the ground than to the body, degrees")

## How far the middles of its arms are from the middle of its body, metres.
func spread(r: Robot) -> float:
	var all := 0.0
	for id: StringName in [&"arm_l", &"arm_r"]:
		var p := r.part(id)
		all += (p.global_transform * p.center_of_mass).distance_to(r.core.global_transform * r.core.center_of_mass)
	return all * 0.5

func one_that_stands_open_shows_it_from_head_to_foot() -> void:
	await fresh()
	var r := strider()
	r.max_hull = 1e6
	r.hull = 1e6
	await ticks(90)
	var was := spread(r)
	var lit := r.glow
	var feet: Array[Vector3] = [r.part(&"foot_l").global_position, r.part(&"foot_r").global_position]
	r.open_up(1.4, &"stagger")
	var most := 0.0
	var back := 0.0
	var shines := [INF, 0.0]
	var slid := 0.0
	for i in 66:
		await ticks(1)
		if i > 8:
			most = maxf(most, spread(r) - was)
			back = maxf(back, r.motion._r.x)
			shines = [minf(shines[0], r.glow), maxf(shines[1], r.glow)]
		slid = maxf(slid, maxf(r.part(&"foot_l").global_position.distance_to(feet[0]), r.part(&"foot_r").global_position.distance_to(feet[1])))
	more(most, 0.12, "thrown out of step its arms fly out and its armour springs off the body (metres)")
	more(back, 0.08, "it rears back (radians)")
	check(shines[0] > lit * 1.5 and shines[1] > shines[0] * 1.6, "its lights flare up in beats (%.1f to %.1f, else %.1f)" % [shines[0], shines[1], lit])
	less(slid, 0.05, "its feet stand where they stood")
	while r.is_open():
		await ticks(1)
	less(r.motion._ajar, 0.25, "its armour is shut when the moment is over, not before and not after")
	await ticks(90)
	near(spread(r) - was, 0.0, 0.03, "and it stands as if nothing had been (metres)")
	near(r.glow, lit, 0.01, "with its lights as they were")

func a_heavy_blow_through_an_opening_throws_it_back() -> void:
	var moved := {}
	for through: bool in [false, true]:
		await fresh()
		var r := strider()
		r.max_hull = 1e6
		r.hull = 1e6
		await ticks(90)
		if through:
			r.open_up(2.0, &"trip")
		await ticks(30)
		var at := r.motion._o
		r.core.take_hit(Hit.make(Hit.PILE, 60.0, r.center() + Vector3(0, 0, -0.6), Vector3(0, 0, 1), null, null, 4000.0))
		if through:
			r._use_opening()
		var most := 0.0
		for i in 30:
			await ticks(1)
			most = maxf(most, (r.motion._o - at).z + r.motion._r.x)
		moved[through] = most
		await ticks(150)
		less(r.motion._o.length() + r.motion._r.length(), 0.05, "it has found its feet again")
	more(moved[true], moved[false] * 1.25, "the same blow throws it further when it stood open (%.2f shut)" % moved[false])

func a_dead_walker_falls_over_before_it_comes_apart() -> void:
	await fresh()
	var r := strider()
	await ticks(40)
	r.core.take_hit(Hit.make(Hit.PILE, 9999.0, r.center() + Vector3(0, 0, -1), Vector3(0, 0, 1), null, null, 4000.0))
	check(r.dead, "it is dead at once: nobody waits for the fall")
	var most := 0.0
	var whole := 0
	for i in 330:
		await ticks(1)
		if not is_instance_valid(r) or r.core.loose:
			break
		whole = i
		most = maxf(most, rad_to_deg(r.core.global_basis.y.angle_to(Vector3.UP)))
	more(most, 45.0, "it tips over, degrees")
	check(whole > 50 and whole < 320, "and comes apart when it lies (%.1f s)" % (whole / 60.0))
	check(r.parts.all(func(p: RobotPart) -> bool: return not is_instance_valid(p) or p.loose), "every piece of it can be used then")

func a_dead_flyer_spins_out_of_the_sky() -> void:
	await fresh()
	home = yard(false)
	var r := MotionFlyer.new()
	r.position = Vector3(0, 14, 0)
	home.add_child(r)
	r.react.walks = false
	await ticks(30)
	r.core.take_hit(Hit.make(Hit.CRUSH, 9999.0, r.center() + Vector3(0, 0, -1), Vector3(0, 0, 1)))
	var turned := 0.0
	var low := INF
	for i in 330:
		await ticks(1)
		if not is_instance_valid(r) or r.core.loose:
			break
		turned += r.core.angular_velocity.length() / 60.0
		low = minf(low, r.core.global_position.y)
	more(turned, TAU, "it goes round at least once on its way down, radians")
	less(low, 2.0, "and breaks up on the ground, not in the air, metres")

func cart() -> MotionCart:
	await fresh()
	home = yard(false)
	var r := MotionCart.new()
	home.add_child(r)
	r.weigh()
	await ticks(40)
	return r

func a_machine_on_tracks_holds_itself_on_its_springs() -> void:
	var r := await cart()
	var m := r.motion as VehicleMotion
	var nose := func() -> float: return rad_to_deg(asin(clampf(-r.core.global_basis.z.y, -1.0, 1.0)))
	less(absf(nose.call()), 0.6, "a machine that stands stands level (degrees)")
	r.drive = 7.0
	await ticks(45)
	more(nose.call(), 1.5, "when it pulls away its nose comes up (degrees)")
	r.drive = -7.0
	await ticks(35)
	less(nose.call(), -1.0, "when it brakes its nose goes down (degrees)")
	r.drive = 0.0
	r.core.linear_velocity = Vector3.ZERO
	for i in 60:
		m.poise(0.16)
		await ticks(1)
	more(nose.call(), 7.0, "asked to rear up it does (degrees)")
	await ticks(90)
	less(absf(nose.call()), 1.0, "and lets itself down when nobody asks any more (degrees)")

func a_flap_turns_about_its_hinge_only() -> void:
	var r := await cart()
	var flap := r.part(&"flap")
	flap.take_hit(Hit.make(Hit.PILE, 40.0, flap.global_transform * Vector3(0, 0.9, -0.7), Vector3(1, 0, 0.6), null, null, 900.0))
	var j := r.motion.joint(&"flap")
	var most := 0.0
	var off := 0.0
	for i in 40:
		await ticks(1)
		most = maxf(most, absf(j.r.z))
		off = maxf(off, Vector2(j.r.x, j.r.y).length())
	more(rad_to_deg(most), 3.0, "a struck flap claps about its hinge (degrees)")
	less(rad_to_deg(off), 0.1, "and turns no other way (degrees)")

func a_dead_machine_on_tracks_is_thrown_up_and_comes_down_on_its_belly() -> void:
	var r := await cart()
	r.open = 1.2
	await ticks(30)
	var flap := r.part(&"flap")
	var tilt := func() -> float: return rad_to_deg((r.core.global_basis.inverse() * flap.global_basis).get_euler().z)
	var was: float = tilt.call()
	r.core.take_hit(Hit.make(Hit.PILE, 9999.0, r.center() + Vector3(0, 0, -1), Vector3(0, 0, 1), null, null, 4000.0))
	check(r.dead, "a machine on tracks is dead at once too")
	var high := 0.0
	var over := 0.0
	var took := 0
	await ticks(2)
	if not flap.loose:
		less(absf(tilt.call() - was), 25.0, "what it held stays where it held it, and sinks from there (degrees)")
	for i in 240:
		await ticks(1)
		if not is_instance_valid(r) or r.motion.fall == null or r.motion.fall.phase == RobotFall.Phase.DONE:
			break
		took = i
		high = maxf(high, r.core.global_position.y - r.tall)
		over = maxf(over, rad_to_deg(r.core.global_basis.y.angle_to(Vector3.UP)))
	more(high, 0.35, "what bursts inside it throws it up (metres)")
	less(high, 1.6, "but not into the sky (metres)")
	less(over, 50.0, "it comes down on its belly, not on its head (degrees)")
	check(took > 30 and took < 150, "and comes apart soon after (%.1f s)" % (took / 60.0))

func its_own_code_goes_on_moving_what_is_drawn_on_its_body() -> void:
	await fresh()
	var r := strider()
	await ticks(30)
	var lid := MeshInstance3D.new()
	r.motion._look.add_child(lid)
	var off := 0.0
	var leaned := 0.0
	for i in 40:
		if i % 10 == 0:
			r.motion.flinch(r.center(), Vector3(1, 0, 0.3), 1.5)
		var at := Vector3(0, 1.0 + 0.02 * i, 0)
		lid.position = at
		await ticks(1)
		off = maxf(off, lid.position.distance_to(at))
		leaned = maxf(leaned, r.motion.body.basis.get_rotation_quaternion().get_angle())
	near(off, 0.0, 0.0001, "a piece its own code moves stays where that code puts it (metres)")
	more(rad_to_deg(leaned), 1.0, "while the body under it gives way to blows (degrees)")
	var arm := r.motion.joint(&"arm_r")
	arm.aims = Vector3(0.3, 0, 0)
	await ticks(60)
	near(arm.r.x, 0.3, 0.06, "a part its kind wants turned gets there on its spring (radians)")
	arm.aims = Vector3.ZERO
	await ticks(90)
	near(arm.r.x, 0.0, 0.04, "and goes home when nobody wants it any more (radians)")

func a_dead_thing_in_the_air_that_nothing_holds_up_drops_like_a_stone() -> void:
	await fresh()
	home = yard(false)
	var r := MotionFlyer.new()
	r.position = Vector3(0, 14, 0)
	home.add_child(r)
	r.react.walks = false
	r.motion.spins = false
	await ticks(30)
	r.core.take_hit(Hit.make(Hit.CRUSH, 9999.0, r.center() + Vector3(0, 0, -1), Vector3(0, 0, 1)))
	var took := 0
	while is_instance_valid(r) and not r.core.loose and took < 330:
		await ticks(1)
		took += 1
	less(took / 60.0, 1.9, "what nothing holds up drops like a stone (seconds from 14 metres)")
	var core := r.core
	var low := core.global_position.y
	var high := 0.0
	for i in 60:
		await ticks(1)
		low = minf(low, core.global_position.y)
		high = maxf(high, core.global_position.y - low)
	less(high, 0.8, "and the heavy middle of it does not bounce (metres)")

func whatever_happens_nothing_flies_off_by_itself() -> void:
	await fresh()
	seed(11)
	var r := strider()
	r.max_hull = 1e9
	r.hull = 1e9
	for p in r.parts:
		p.breaks = false
	await ticks(20)
	var far := 0.0
	var bad := false
	for i in 900:
		match randi() % 30:
			0: r.motion.flinch(r.center() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), 2.0)
			1: r.stun(randf_range(0.1, 0.8))
			2: r.walk = Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
			3: r.motion.heave(r.center(), Vector3(1, 0, 0), 1.0)
			4: r.motion.bump(3.0)
			5: r.motion.kick(&"fist_l", Vector3(0, 0.2, 0.3), Vector3(0.4, 0, 0))
		r.motion.strain(Vector3(9, 0, 4), 0.7 if i % 200 < 60 else 0.0)
		await ticks(1)
		for p in r.parts:
			if p.holder:
				var off := p.global_position.distance_to(p.holder.global_transform * p.rest.origin)
				far = maxf(far, off)
				bad = bad or not is_finite(off)
	check(not bad, "every part has a place")
	less(far, 1.1, "no part strays far from what holds it, metres")

func it_costs_next_to_nothing() -> void:
	await fresh()
	var some: Array[MotionStrider] = []
	for i in 6:
		some.append(strider(Vector3(i * 9 - 24, 0, 0)))
		some[-1].walk = Vector3(0, 0, -2)
	await ticks(60)
	var us := 0
	for i in 60:
		await ticks(1)
		for r in some:
			var a := Time.get_ticks_usec()
			r.motion.apply(1.0 / 60.0)
			us += Time.get_ticks_usec() - a
	var each := us / 60.0 / some.size()
	print("      one robot of %d parts: %.0f microseconds a tick" % [some[0].parts.size(), each])
	less(each, 400.0, "one robot's kit takes well under half a millisecond on this machine, microseconds")
