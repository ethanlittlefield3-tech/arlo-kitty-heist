extends FinishCase
## A robot at its end can be finished by hand: short, and another way from every side.

func run() -> void:
	await at_its_end()
	await from_each_side()
	await reward()
	await untouchable()
	await on_the_way_down()
	await not_yet()
	await gone()
	await behind_a_wall()
	await in_view()

## Hurts a robot until it is at its end.
func wear_down(r: Robot, share := 0.15) -> void:
	r.hull = r.max_hull * 0.3
	r.take_hit(Hit.make(Hit.CRUSH, (r.hull - r.max_hull * share) / r.core.armor, r.core.global_position, Vector3.FORWARD))

func at_its_end() -> void:
	await start(Vector3(0, 0, 4.0))
	var r := brute()
	await ticks(8)
	check(moves.offer(&"right").is_empty(), "A robot that is well has nothing to finish")
	wear_down(r)
	await ticks(3)
	check(r.stun_left > 2.0, "Under a fifth of its hull it reels, for longer (%.1f s)" % r.stun_left)
	check(moves.offer(&"right").get("what") == Hands.FINISH, "and the mark says that left click finishes it")
	r.stun_left = 0.0
	r.take_hit(Hit.make(Hit.CRUSH, 4.0, r.core.global_position, Vector3.FORWARD))
	await ticks(3)
	check(r.stun_left == 0.0, "That happens to it once: then it fights on to the end")
	check(moves.offer(&"right").is_empty(), "and left click is a plain blow again")

func from_each_side() -> void:
	var ways := {}
	for side: Array in [["front", Vector3(0, 0, 3.6)], ["behind", Vector3(0, 0, -3.6)], ["above", Vector3(0, 5.2, 0.4)]]:
		await start(side[1])
		var r := brute()
		await ticks(4)
		if side[0] == "above":
			exo.global_position = side[1]
			exo.velocity = Vector3(0, -6, 0)
			exo._leave_floor()
		look_at_point(r.center())
		wear_down(r)
		await ticks(2)
		if side[0] == "above":
			exo.global_position = side[1]
			exo.velocity = Vector3(0, -6, 0)
			await ticks(1)
		var last: Array[Hit] = []
		r.died.connect(func(h: Hit) -> void: last.append(h))
		want.pile = true
		await ticks(2)
		want.pile = false
		check(moves.busy() and exo.pile.state == PileDriver.State.READY, "Left click from %s takes hold of it, and is no jab" % side[0])
		ways[moves.move.title if moves.move else &""] = true
		var took := await until(func() -> bool: return r.dead, 90)
		check(took > 15 and took < 66, "It is over in about three quarters of a second (%.2f s)" % (took / 60.0))
		if last.is_empty() or last[0] == null:
			check(false, "and he gets the credit")
			continue
		check(last[0].by == exo and r.get_meta(&"way", &"") == &"finish", "and he gets the credit, as a way of its own")
		await until(func() -> bool: return not moves.busy(), 30)
		if side[0] == "above":
			check(exo.velocity.y > 7.0, "He jumps off what is left (%.1f m/s up)" % exo.velocity.y)
		if side[0] == "front":
			check(exo.velocity.z > 2.0, "It throws him a step back (%.1f m/s)" % exo.velocity.z)
		await ticks(3)
		check(not moves.busy(), "and his hands are free")
		check(_brightest(place) < 0.05, "What is left of it does not stay lit by the blow (%.1f)" % _brightest(place))
	check(ways.size() == 3, "Three sides, three ways (%s)" % ", ".join(ways.keys()))

func behind_a_wall() -> void:
	await start(Vector3(0, 0, 4.0))
	var r := brute()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(8, 8, 0.4)
	c.shape = s
	wall.add_child(c)
	wall.position = Vector3(0, 0, 2.4)
	place.add_child(wall)
	await ticks(4)
	wear_down(r)
	await ticks(3)
	check(moves.offer(&"right").is_empty(), "A robot behind a wall is not for his hands")
	wall.free()
	await ticks(2)
	check(moves.offer(&"right").get("what") == Hands.FINISH, "The wall is gone: now it is")

## His mouse is on a leash meanwhile: it moves the view, but not away from what his hands do.
func in_view() -> void:
	for mouse: Array in [[0.0, 40.0, 0.25, "He looked past it: his view comes round to what his hands do"],
			[2.6, 0.0, 0.5, "He pulls the mouse away all the while: his hands stay in view"]]:
		await finish_front()
		await click()
		check(moves.state == RipMoves.Is.FINISH, "A finishing move is under way")
		exo.eye.yaw += deg_to_rad(mouse[1])
		var at: Vector3
		while moves.state == RipMoves.Is.FINISH and moves.move.t < 0.5:
			exo.eye._own = 0.0
			exo.eye.yaw += float(mouse[0]) / 60.0
			at = moves.move.now(&"look")
			await ticks(1)
		var off := exo.eye.forward().angle_to(at - exo.eye.eye_now())
		check(off < mouse[2], "%s (%.0f degrees off)" % [mouse[3], rad_to_deg(off)])
		if mouse[0] > 0.0:
			check(off > 0.1, "but the view is still his")

## The highest `flash` that any drawn part still has.
func _brightest(under: Node) -> float:
	var most := 0.0
	for g: GeometryInstance3D in under.find_children("*", "GeometryInstance3D", true, false):
		most = maxf(most, float(g.get_instance_shader_parameter(&"flash") if g.get_instance_shader_parameter(&"flash") != null else 0.0))
	return most

func finish_front() -> TestBrute:
	await start(Vector3(0, 0, 3.6))
	var r := brute()
	await ticks(4)
	look_at_point(r.center())
	wear_down(r)
	await ticks(2)
	return r

func reward() -> void:
	var r := await finish_front()
	exo.hull = 40.0
	exo.charges = 1.0
	await click()
	await until(func() -> bool: return r.dead, 90)
	await ticks(2)
	check(exo.hull >= 70.0, "Going in close pays: 30 points of hull back (%.0f)" % exo.hull)
	check(exo.charges >= 2.0, "and a thrust")

func untouchable() -> void:
	var r := await finish_front()
	await click()
	await ticks(12)
	var had := exo.hull
	exo.take_hit(Hit.make(Hit.BLAST, 80.0, exo.chest(), Vector3.RIGHT, null, null, 5000.0))
	check(moves.busy() and exo.hull == had, "Nobody can hurt him while he is at it")
	await until(func() -> bool: return not moves.busy(), 90)
	check(r.dead and exo.global_position.y > -0.2 and exo.global_position.length() < 9.0, "He stands where he was, on this side of the street")

## A robot he ends high up drops its bombs and its pieces along with him.
func on_the_way_down() -> void:
	await start(Vector3(0, 0, 4.2))
	var r := brute(Vector3(0, 10, 0))
	await ticks(4)
	wear_down(r)
	await ticks(3)
	exo.global_position = Vector3(0, 9.6, 4.2)
	exo.velocity = Vector3.ZERO
	exo._leave_floor()
	look_at_point(r.center())
	await ticks(1)
	await click()
	await until(func() -> bool: return r.dead and not moves.busy(), 90)
	await ticks(33)
	var had := exo.hull
	exo.take_hit(Hit.make(Hit.BLAST, 20.0, exo.chest(), Vector3.RIGHT))
	check(r.dead and not exo.on_foot and exo.hull == had, "After an end in the air nothing hurts him on his way down (%.0f of %.0f)" % [exo.hull, had])
	await until(func() -> bool: return exo.on_foot, 120)
	await ticks(35)
	had = exo.hull
	exo.take_hit(Hit.make(Hit.BLAST, 20.0, exo.chest(), Vector3.RIGHT))
	check(exo.hull < had, "Half a second after he landed he can be hurt again")

func not_yet() -> void:
	await start(Vector3(0, 0, 9.5))
	var r := brute()
	await ticks(4)
	look_at_point(r.center())
	wear_down(r)
	await ticks(2)
	check(moves.offer(&"right").is_empty(), "Too far away: nothing to finish, the ram goes there")

func gone() -> void:
	var r := await finish_front()
	await click()
	await ticks(8)
	r.die(Hit.make(Hit.BLAST, 10.0, r.center(), Vector3.UP))
	await ticks(3)
	check(not moves.busy(), "Somebody else ends it first: he is let go")
	r = await finish_front()
	await click()
	await ticks(8)
	r.free()
	await ticks(3)
	check(not moves.busy(), "Even when it is simply gone")
