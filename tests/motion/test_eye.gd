extends ExoCase
## The eye in the helmet: heavy, but never so much that it makes anybody sick, and never in the
## way of the aim.

func run() -> void:
	await a_landing_gives_way_fast_and_comes_up_slowly()
	await no_knock_ever_moves_the_eye_far()
	await with_shake_at_nothing_the_eye_holds_still()
	await nothing_but_the_player_and_a_soft_hand_turns_the_aim()
	await a_fallen_suit_goes_down_on_its_knees_and_gets_up_again()
	await a_wall_stops_the_eye_and_a_loose_piece_does_not()

func frame() -> void:
	await get_tree().process_frame

## Where the eye is against an eye with no life in it: metres, and the turn in radians.
func off() -> Array:
	var k := Engine.get_physics_interpolation_fraction()
	var plain := Transform3D(exo.eye.basis_now(), exo.feet_was.lerp(exo.feet_now, k) + Vector3.UP * exo.tune.eye)
	var d := plain.affine_inverse() * exo.cam.global_transform
	return [d.origin, d.basis.get_euler()]

func with_feel(much: float) -> void:
	exo.eye.set(&"_feel", much)

func a_landing_gives_way_fast_and_comes_up_slowly() -> void:
	await start()
	with_feel(1.0)
	for speed: float in [8.0, 16.0, 35.0]:
		await ticks(120)
		var rest: float = off()[0].y
		exo.eye.land(speed)
		var deep := 0.0
		var when := 0
		var back := 0
		var nod := 0.0
		for i in 90:
			await frame()
			var o := off()
			var dip: float = rest - o[0].y
			nod = minf(nod, o[1].x)
			if dip > deep:
				deep = dip
				when = i + 1
			if dip > deep * 0.2:
				back = i + 1
		print("      %2d m/s: %.0f cm down in %.2f s, up again after %.2f s, nod %.1f degrees" % [speed, deep * 100.0, when / 60.0, back / 60.0, -rad_to_deg(nod)])
		if speed == 16.0:
			near(deep, 0.14, 0.04, "a drop from a first floor bends the knees")
		if speed == 35.0:
			near(deep, 0.38, 0.06, "a long fall bends them a lot")
		check(when <= 7 and back > when * 3, "fast down, slowly up again")

func no_knock_ever_moves_the_eye_far() -> void:
	await start()
	with_feel(1.0)
	seed(7)
	var far := 0.0
	var turned := Vector3.ZERO
	for i in 900:
		match randi() % 14:
			0: exo.eye.land(randf_range(5.0, 45.0))
			1: exo.eye.knock(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), 1.2)
			2: exo.eye.burst(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized())
			3: exo.eye.mantle(2.0)
		await frame()
		var o := off()
		far = maxf(far, (o[0] as Vector3).length())
		turned = turned.max((o[1] as Vector3).abs())
	print("      at most %.2f m, nod %.1f, turn %.1f, roll %.1f degrees" % [far, rad_to_deg(turned.x), rad_to_deg(turned.y), rad_to_deg(turned.z)])
	check(far < 0.95, "blows, landings and bursts all at once leave the eye inside the suit (%.2f m)" % far)
	check(rad_to_deg(turned.x) < 9.5 and rad_to_deg(turned.y) < 6.5 and rad_to_deg(turned.z) < 6.8, "and never turn it more than a few degrees")

func with_shake_at_nothing_the_eye_holds_still() -> void:
	await start()
	with_feel(0.0)
	await ticks(60)
	var far := 0.0
	var turned := 0.0
	for i in 120:
		if i % 20 == 0:
			exo.eye.land(20.0)
			exo.eye.knock(Vector3(1, 0, 0.5), 1.0)
			exo.eye.burst(Vector3(0, 0, -1))
		await frame()
		var o := off()
		far = maxf(far, (o[0] as Vector3).length())
		turned = maxf(turned, (o[1] as Vector3).length())
	near(far, 0.0, 0.002, "with shake at 0 no blow moves the eye")
	near(turned, 0.0, 0.002, "or turns it")

func nothing_but_the_player_and_a_soft_hand_turns_the_aim() -> void:
	await start()
	with_feel(1.0)
	await ticks(30)
	var was := Vector2(exo.eye.yaw, exo.eye.pitch)
	for i in 60:
		if i % 15 == 0:
			exo.eye.land(20.0)
			exo.eye.knock(Vector3(1, 0, 0.5), 1.0)
		await frame()
	near(was.distance_to(Vector2(exo.eye.yaw, exo.eye.pitch)), 0.0, 0.0001, "a blow never touches the aim")
	var way := Vector3(1, 0.2, 0.0).normalized()          # a quarter turn to the right
	var fastest := 0.0
	var last := exo.eye.forward()
	for i in 90:
		exo.eye.steer(way, 1.0)
		await frame()
		fastest = maxf(fastest, last.angle_to(exo.eye.forward()) * 60.0)
		last = exo.eye.forward()
	check(fastest < 2.1, "a soft hand turns the view at most 2 radians a second (%.2f)" % fastest)
	near(rad_to_deg(exo.eye.forward().angle_to(way)), 0.0, 3.0, "and gets it there")
	for i in 12:
		await frame()
	last = exo.eye.forward()
	for i in 20:
		await frame()
	near(rad_to_deg(last.angle_to(exo.eye.forward())), 0.0, 0.01, "it lets go when nobody asks any more")
	exo.eye.set(&"_own", 0.0)
	last = exo.eye.forward()
	for i in 12:
		exo.eye.steer(Vector3(-1, 0, 0), 1.0)
		await frame()
	near(rad_to_deg(last.angle_to(exo.eye.forward())), 0.0, 0.01, "the player's own hand wins")

func a_fallen_suit_goes_down_on_its_knees_and_gets_up_again() -> void:
	await start()
	with_feel(1.0)
	exo.take_hit(Hit.make(Hit.CRUSH, 9999.0, exo.chest(), Vector3.BACK))
	await ticks(80)
	near(off()[0].y, -1.05, 0.12, "down on its knees")
	exo.respawn(Transform3D(Basis.IDENTITY, exo.global_position))
	await frame()
	await frame()
	check(off()[0].y > -0.6, "a new start does not begin on the ground (%.2f)" % off()[0].y)
	await ticks(90)
	near(off()[0].y, 0.0, 0.03, "and it stands")

func a_wall_stops_the_eye_and_a_loose_piece_does_not() -> void:
	await start()
	with_feel(1.0)
	await ticks(60)
	var bit := RigidBody3D.new()
	bit.freeze = true
	bit.collision_layer = Layers.LOOSE
	bit.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(0.6, 0.12, 0.6)
	bit.add_child(cs)
	add_child(bit)
	exo.add_collision_exception_with(bit)
	var worst := 0.0
	for i in 20:
		# It passes between the chest and the eye, from left to right.
		bit.global_position = exo.global_position + Vector3(lerpf(-0.8, 0.8, i / 19.0), 1.8, 0.0)
		await ticks(1)
		await frame()
		worst = maxf(worst, (off()[0] as Vector3).length())
	check(worst < 0.03, "a loose piece that flies past the chin leaves the view alone (%.3f m)" % worst)
	bit.free()
	box(Vector3(0, 2, -1.15) + exo.global_position * Vector3(1, 0, 1), Vector3(6, 4, 1))
	await ticks(2)
	var near_ := INF
	for i in 40:
		exo.eye.place.v = Vector3(0, 0, -14.0)
		await frame()
		near_ = minf(near_, exo.cam.global_position.z - (exo.global_position.z - 0.65))
	check(near_ > 0.08, "however hard the head is thrown forward, it never goes into the wall in front (%.2f m left)" % near_)
