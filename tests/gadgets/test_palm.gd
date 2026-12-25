extends GadgetBench


func run() -> void:
	await _catch_and_throw()
	await _shield()
	await _rockets()
	await _wall_and_drone()
	await _limits()
	await _busy_hand()
	await _tells()
	await _club()


func _pieces(mid: Vector3, n: int) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for i in n:
		out.append(box(mid + Vector3((i - n * 0.5) * 1.6, 0.4, (i % 3) * 1.2), Vector3(1.1, 0.35, 0.8), 180.0 + 40.0 * (i % 3)))
	return out


func _catch_and_throw() -> void:
	await set_up()
	var list := _pieces(Vector3(0, 0, -12), 5)
	await ticks(30)
	look(Vector3(0, 0.6, -12))
	Input.action_press(&"palm")
	var first := 0
	while belt.palm.held.is_empty() and first < 60:
		await ticks(1)
		first += 1
	check(first < 8, "The palm takes hold of something at once (%d ticks)" % first)
	await ticks(70)
	check(belt.palm.held.size() == 5, "It takes all five pieces (%d)" % belt.palm.held.size())
	var near_ := true
	for b in list:
		near_ = near_ and GadgetKit.middle(b).distance_to(exo.cam.global_position) < 5.5
	check(near_, "They hang in front of you")
	look(Vector3(0, 4, -40))
	await ticks(40)
	var free_ := Phys.ray(exo, exo.cam.global_position, exo.cam.global_position - exo.cam.global_basis.z * 6.0, Layers.LOOSE)
	check(free_.is_empty(), "And leave the crosshair free")
	var target := post(Vector3(0, 3, -40), Vector3(6, 6, 1))
	await ticks(2)
	# Which way each one leaves the hand: none may aim at the one that was thrown before it.
	var worst := [0.0]
	belt.palm.threw.connect(func(b: Node3D) -> void:
		var to := Vector3(0, 4, -39.5) - GadgetKit.middle(b)
		var v := GadgetKit.speed(b)
		worst[0] = maxf(worst[0], absf(rad_to_deg(Vector2(v.x, v.z).angle_to(Vector2(to.x, to.z))))))
	Input.action_release(&"palm")
	var touched := {}
	var quick := 0.0
	for i in 100:
		await ticks(1)
		for b in list:
			quick = maxf(quick, b.linear_velocity.length())
			if b.global_position.distance_to(target.global_position) < 4.5:
				touched[b] = true
	check(quick > 40.0, "Let go, they fly (%.0f m/s)" % quick)
	check(worst[0] < 2.0, "each of them straight at what you look at (worst %.1f degrees off)" % worst[0])
	check(touched.size() >= 4, "To where you look (%d of 5 hit, one may be knocked off its way)" % touched.size())
	check(list[0].get_meta(&"by", null) == exo, "What they hit is the player's doing")
	await done()


func _shield() -> void:
	await set_up()
	var c := car(Vector3(1, 0.5, -11), 0.4)
	await ticks(20)
	look(c.global_position)
	Input.action_press(&"palm")
	await ticks(110)
	check(belt.palm.has(c), "A car can be held")
	look(Vector3(0, 2.0, -40))
	await ticks(80)
	var gap := GadgetKit.middle(c).distance_to(exo.cam.global_position)
	check(gap > 2.0 and gap < 6.0, "Right in front of you (%.1f m)" % gap)
	var thin: Vector3 = c.global_basis.y
	check(absf(thin.dot(exo.cam.global_basis.z)) > 0.8, "On its side, like a shield (%.2f)" % absf(thin.dot(exo.cam.global_basis.z)))
	var see := Phys.ray(exo, exo.cam.global_position, exo.cam.global_position - exo.cam.global_basis.z * 8.0, Layers.LOOSE)
	check(see.is_empty(), "You look over it")
	var belly := Phys.ray(exo, Vector3(0, 1.2, -20), exo.global_position + Vector3.UP * 1.2, Layers.LOOSE | Layers.PLAYER)
	check(not belly.is_empty() and belly.collider == c, "A shot at your body hits the car")
	# Walking with it.
	exo.velocity = Vector3(8, 0, 0)
	for i in 40:
		exo.velocity.x = 8.0
		await ticks(1)
	check(GadgetKit.middle(c).distance_to(exo.cam.global_position) < 6.5, "It comes along when you run")
	Input.action_release(&"palm")
	await ticks(3)
	check(c.linear_velocity.length() > 25.0, "And is thrown like the rest (%.0f m/s)" % c.linear_velocity.length())
	await done()


func _rockets() -> void:
	await set_up()
	var r := robot(Vector3(0, 0.1, -30))
	var rockets: Array[RigidBody3D] = []
	Input.action_press(&"palm")
	look(Vector3(0, 3, -30))
	for i in 3:
		var k: RigidBody3D = (load("res://tests/gadgets/bench_rocket.gd") as GDScript).new()
		k.position = Vector3(-3 + i * 3, 4, -28)
		y.add_child(k)
		k.fly = (exo.global_position + Vector3.UP * 1.6 - k.position).normalized() * 32.0
		rockets.append(k)
	await ticks(70)
	check(belt.palm.held.size() == 3, "Rockets on their way to you are caught (%d of 3)" % belt.palm.held.size())
	check(exo.hits.is_empty(), "None of them gets through")
	Input.action_release(&"palm")
	await ticks(90)
	check(r.hits.size() == 3, "And thrown back at who shot them (%d of 3 hit)" % r.hits.size())
	check(not r.hits.is_empty() and r.hits[0].by == exo, "They count as yours")
	await done()


func _wall_and_drone() -> void:
	await set_up()
	var w := wall(Vector3(0, 0, -6))
	for i: int in w.hp:
		w.hp[i] = 60.0
	await ticks(10)
	look(Vector3(0, 3, -6))
	Input.action_press(&"palm")
	await ticks(120)
	check(belt.palm.held.size() >= 1, "With nothing loose in sight it pulls a piece out of the wall you look at (%d)" % belt.palm.held.size())
	Input.action_release(&"palm")
	await ticks(10)
	await done()
	await set_up()
	var d := box(Vector3(2, 6, -14), Vector3(0.9, 0.4, 0.9), 110.0)
	d.gravity_scale = 0.0
	d.remove_from_group(&"loose")
	d.add_to_group(&"robots")
	d.collision_layer = Layers.ROBOTS
	await ticks(5)
	look(d.global_position)
	Input.action_press(&"palm")
	await ticks(60)
	check(belt.palm.has(d), "A small drone is caught in the air")
	var big := robot(Vector3(0, 0.1, -10))
	look(big.center())
	await ticks(60)
	check(not belt.palm.has(big.core), "A robot of 3 tons is not")
	Input.action_release(&"palm")
	await ticks(40)
	check(big.hits.size() > 0 or d.global_position.distance_to(big.center()) < 6.0, "The drone is thrown into the robot")
	await done()


func _limits() -> void:
	await set_up()
	var list: Array[RigidBody3D] = []
	for i in 12:
		list.append(box(Vector3(-4 + (i % 6) * 1.6, 0.4 + (i / 6) * 0.9, -10), Vector3(0.7, 0.5, 0.7), 260.0))
	await ticks(30)
	look(Vector3(0, 1, -10))
	Input.action_press(&"palm")
	await ticks(90)
	check(belt.palm.held.size() == MagnetPalm.MOST, "It holds six pieces at most (%d)" % belt.palm.held.size())
	check(belt.palm.weight() <= MagnetPalm.LOAD, "And not more than it can carry (%.0f kg)" % belt.palm.weight())
	Input.action_press(&"pile")
	await ticks(2)
	Input.action_release(&"pile")
	check(belt.hand_full() and belt.palm.held.size() == MagnetPalm.MOST - 1, "The pile button throws one of them, the rest stay (%d)" % belt.palm.held.size())
	exo.input_on = false
	await ticks(3)
	check(belt.palm.held.is_empty() and not belt.palm.on, "When the exo is down it drops everything")
	exo.input_on = true
	Input.action_release(&"palm")
	await ticks(60)
	var free_ := true
	for b in list:
		free_ = free_ and not b.get_collision_exceptions().has(exo)
	check(free_, "What was dropped is solid again")
	await _gone_friend()
	var arm := box(Vector3(0, 1.5, -3), Vector3(0.5, 0.5, 2.2), 600.0)
	belt.palm.take(arm)
	await ticks(40)
	check(belt.palm.has(arm), "Something put into the hand from outside stays there, button or not")
	look(Vector3(0, 3, -40))
	await tap(&"pile")
	check(not belt.palm.has(arm) and arm.linear_velocity.length() > 30.0, "Until the pile button throws it (%.0f m/s)" % arm.linear_velocity.length())
	await done()


## Pieces that flew together let go of each other later; one of them may be gone by then.
func _gone_friend() -> void:
	var two: Array[RigidBody3D] = [box(Vector3(-1, 0.4, -7), Vector3(0.6, 0.5, 0.6), 200.0), box(Vector3(1, 0.4, -7), Vector3(0.6, 0.5, 0.6), 200.0)]
	await ticks(20)
	belt.palm.take(two[0])
	belt.palm.take(two[1])
	await ticks(20)
	belt.palm.drop()
	two[0].queue_free()
	await ticks(60)
	check(not two[1].get_collision_exceptions().has(exo), "A dropped piece is solid again, also when the one it flew with is gone")
	two[1].queue_free()


## The same hand tears doors and arms off (robots/finish): one press never does both.
func _busy_hand() -> void:
	await set_up()
	_pieces(Vector3(0, 0, -12), 3)
	await ticks(20)
	look(Vector3(0, 0.6, -12))
	exo.set(&"busy_l", &"rip")
	Input.action_press(&"palm")
	await ticks(30)
	check(belt.palm.held.is_empty() and not belt.palm.on, "While the hand tears something off, the palm stays shut")
	Input.action_release(&"palm")
	exo.set(&"busy_l", &"")
	await ticks(2)
	Input.action_press(&"palm")
	await ticks(30)
	check(belt.palm.held.size() == 3, "And opens again after that (%d)" % belt.palm.held.size())
	Input.action_release(&"palm")
	await done()


## For the mark at the crosshair.
func _tells() -> void:
	await set_up()
	var list := _pieces(Vector3(0, 0, -10), 1)
	await ticks(20)
	look(list[0].global_position)
	await ticks(4)
	check(belt.palm.would_take() == list[0] and belt.palm.held.is_empty(), "Shut, the palm tells what it would take")
	look(Vector3(30, 5, 0))
	await ticks(4)
	check(belt.palm.would_take() == null, "and that there is nothing")
	await done()


## The arm of a robot is held like a club.
func _club() -> void:
	await set_up()
	var arm := box(Vector3(0, 0.4, -4), Vector3(0.45, 0.45, 2.4), 260.0)
	await ticks(20)
	look(Vector3(0, 2.2, -30))
	belt.palm.take(arm)
	await ticks(60)
	var cam: Camera3D = exo.cam
	var at := cam.global_transform.affine_inverse() * GadgetKit.middle(arm)
	var up := absf(arm.global_basis.z.normalized().dot(cam.global_basis.y))
	check(up > 0.8, "Something long is held upright (%.2f)" % up)
	check(at.x < -0.6 and at.z < -1.2 and at.z > -4.0, "at the left, out of the middle (%s)" % at.snappedf(0.1))
	await tap(&"pile")
	await ticks(10)
	check(arm.linear_velocity.length() > 35.0, "and thrown like everything else (%.0f m/s)" % arm.linear_velocity.length())
	await done()
