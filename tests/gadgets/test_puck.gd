extends GadgetBench


## Holds itself in the air, with so much lift to spare.
class Flier extends Robot:
	const HIGH := 11.0

	func _build() -> void:
		max_hull = 300.0
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 0.7, 2.4)
		add_part(&"core", 900.0, null, Transform3D.IDENTITY, null, [box])

	func _move(dt: float) -> void:
		var v := core.linear_velocity
		var lift := clampf((HIGH - core.global_position.y) * 4.0 - v.y * 4.0, -12.0, 12.0)
		core.linear_velocity += Vector3(-v.x * 2.0, lift, -v.z * 2.0) * dt
		core.angular_velocity *= exp(-6.0 * dt)
		core.angular_velocity += core.global_basis.y.cross(Vector3.UP) * 30.0 * dt


func run() -> void:
	await _lump_and_flip()
	await _on_things()
	await _nothing_flies_by_itself()
	await _weighs_down()
	await _in_the_air()
	await _jump()


func _rubble(mid: Vector3, n: int, spread := 9.0) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for i in n:
		var a := TAU * i / n
		var r := spread * (0.45 + 0.55 * float((i * 7) % n) / n)
		var s := 0.5 + 0.12 * (i % 5)
		out.append(box(mid + Vector3(cos(a) * r, 0.4, sin(a) * r), Vector3(s, s * 0.8, s * 1.2), 150.0 + 60.0 * (i % 5)))
	return out


func _spread(list: Array[RigidBody3D], c: Vector3) -> float:
	var sum := 0.0
	for b in list:
		sum += GadgetKit.middle(b).distance_to(c)
	return sum / list.size()


func _lump_and_flip() -> void:
	await set_up()
	var mid := Vector3(0, 0, -20)
	var list := _rubble(mid, 30)
	await ticks(60)
	var before := _spread(list, mid)
	look(mid)
	await tap(&"puck")
	await ticks(40)
	check(belt.puck.state == GravityPuck.Is.PULL, "The puck sticks where it lands and starts to pull")
	check(belt.puck.at.distance_to(mid) < 1.5, "It lands under the crosshair (%.1f m off)" % belt.puck.at.distance_to(mid))
	await ticks(150)
	var after := _spread(list, belt.puck.at)
	check(after < before * 0.42, "Loose things for 14 metres round become one lump (%.1f m, was %.1f m)" % [after, before])
	check(belt.puck.held > 20, "It holds most of them (%d of 30)" % belt.puck.held)
	var quick := 0.0
	await tap(&"puck")
	for i in 20:
		await ticks(1)
		for b in list:
			quick = maxf(quick, b.linear_velocity.length())
	check(quick > 22.0, "Pressed again it flips, and they fly apart (%.0f m/s)" % quick)
	await ticks(60)
	check(_spread(list, mid) > 9.0, "A second later they are all over the place (%.1f m)" % _spread(list, mid))
	check(list[0].get_meta(&"by", null) == exo, "What they hit is the player's doing")
	await ticks(60)
	check(belt.puck.state == GravityPuck.Is.READY, "The next puck is ready soon")
	await done()


func _on_things() -> void:
	await set_up()
	var r := robot(Vector3(0, 0.1, -22))
	var list := _rubble(Vector3(0, 0, -22), 16, 9.0)
	await ticks(40)
	look(r.center())
	await tap(&"puck")
	await ticks(30)
	check(belt.puck.grip != null and belt.puck.grip.is_robot(), "It sticks to a robot")
	await ticks(120)
	check(_spread(list, r.center()) < 4.2, "The rubble flies onto the robot (%.1f m)" % _spread(list, r.center()))
	await done()
	await set_up()
	var c := car(Vector3(0, 0.5, -14))
	list = _rubble(Vector3(0, 0, -14), 14, 7.0)
	await ticks(20)
	look(c.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(60)
	look(GadgetKit.middle(c))
	await tap(&"puck")
	await ticks(20)
	check(belt.puck.grip != null and belt.puck.grip.body == c, "It lands on what hangs on your own cable")
	Input.action_press(&"pile")
	await ticks(110)
	var near_it := 0
	for b in list:
		near_it += int(GadgetKit.middle(b).distance_to(GadgetKit.middle(c)) < 5.0)
	check(near_it >= 7, "Wind that up and the wrecking ball gathers rubble as it goes (%d of 14)" % near_it)
	look(Vector3(0, 6, -60))
	Input.action_release(&"pile")
	belt.haul.release()
	await ticks(36)
	near_it = 0
	for b in list:
		near_it += int(GadgetKit.middle(b).distance_to(GadgetKit.middle(c)) < 7.0)
	check(c.linear_velocity.length() > 22.0 and near_it >= 6, "Thrown, it flies on with all that round it (%.0f m/s, %d of 14)" % [c.linear_velocity.length(), near_it])
	await done()
	await set_up()
	var w := wall(Vector3(0, 0, -16))
	for i: int in w.hp:
		w.hp[i] = 60.0
	await ticks(10)
	look(Vector3(0, 4, -16))
	await tap(&"puck")
	await ticks(260)
	check(w.parts.size() < 20, "Next to a cracked wall it pulls the wall apart (%d pieces out)" % (24 - w.parts.size()))
	await done()


## The heap presses against what the puck sits on, and the puck pulls it back as hard: together they
## go nowhere. (They once shot a road machine of 21 t a hundred metres through the air.)
func _nothing_flies_by_itself() -> void:
	for what in ["robot", "car"]:
		await set_up()
		var b: Node3D
		if what == "robot":
			var r := robot(Vector3(0, 0.1, -20))
			b = r.core
		else:
			b = car(Vector3(0, 0.5, -20), 0.6)
		_rubble(Vector3(0, 0, -20), 34, 9.0)
		await ticks(40)
		look(GadgetKit.middle(b))
		await tap(&"puck")
		await ticks(40)
		check(belt.puck.grip != null and GadgetKit.heart(belt.puck.grip.body) == b, "The puck sits on the %s" % what)
		var from := GadgetKit.middle(b)
		var far := 0.0
		var fast := 0.0
		for i in 300:
			await ticks(1)
			far = maxf(far, GadgetKit.middle(b).distance_to(from))
			fast = maxf(fast, GadgetKit.speed(b).length())
		check(far < 4.0 and fast < 7.0, "The rubble that flies onto a %s does not carry it off (%.1f m, %.1f m/s)" % [what, far, fast])
		await done()


## The puck carries what it holds, and what it sits on carries the puck.
func _weighs_down() -> void:
	await set_up()
	var f := Flier.new()
	f.position = Vector3(0, Flier.HIGH, -22)
	y.add_child(f)
	_rubble(Vector3(0, 0, -22), 34, 9.0)
	await ticks(90)
	var high := f.core.global_position.y
	check(high > Flier.HIGH - 1.0, "A robot flies there (%.1f m up)" % high)
	look(f.core.global_position)
	await tap(&"puck")
	var low := high
	for i in 330:
		await ticks(1)
		low = minf(low, f.core.global_position.y)
	check(low < 5.0, "The rubble that flies onto it drags it down (to %.1f m)" % low)
	await ticks(200)
	check(f.core.global_position.y > high - 2.0 or f.dead, "Without the puck it flies again (%.1f m)" % f.core.global_position.y)
	await done()


func _in_the_air() -> void:
	await set_up()
	var drones: Array[RigidBody3D] = []
	for i in 6:
		var d := box(Vector3(cos(i * TAU / 6.0) * 8.0, 14.0 + (i % 3), -26 + sin(i * TAU / 6.0) * 8.0), Vector3(0.9, 0.4, 0.9), 90.0)
		d.gravity_scale = 0.0
		d.remove_from_group(&"loose")
		d.add_to_group(&"robots")
		d.collision_layer = Layers.ROBOTS
		drones.append(d)
	await ticks(5)
	look(Vector3(0, 15, -26))
	await tap(&"puck")
	var t := 0
	while belt.puck.at.distance_to(Vector3(0, 15, -26)) > 2.0 and t < 90:
		await ticks(1)
		t += 1
	await tap(&"puck")
	check(belt.puck.state == GravityPuck.Is.PULL and belt.puck.grip == null, "Pressed while it flies, it stays hanging in the air")
	await ticks(120)
	check(_spread(drones, belt.puck.at) < 3.2, "And pulls flying robots into each other (%.1f m)" % _spread(drones, belt.puck.at))
	await ticks(260)
	check(belt.puck.state != GravityPuck.Is.PULL, "After five seconds it lets go by itself")
	await done()


func _jump() -> void:
	await set_up()
	await ticks(20)
	look(exo.global_position + Vector3(0, 0, -1.2))
	await tap(&"puck")
	await ticks(12)
	await tap(&"puck")
	var top := 0.0
	for i in 90:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	check(top > 7.0, "Flipped at your feet, it throws you up (%.1f m)" % top)
	await done()
