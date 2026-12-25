extends TestCase
## The base every robot stands on: parts that hold, feel and tear.

class Box extends Robot:
	var t := 0.0
	func _build() -> void:
		var s := BoxShape3D.new()
		s.size = Vector3(2, 2, 2)
		var c := add_part(&"core", 3000.0, null, Transform3D.IDENTITY, null, [s])
		c.armor = 0.5
		var a := BoxShape3D.new()
		a.size = Vector3(0.5, 2, 0.5)
		var arm := add_part(&"arm", 300.0, c, Transform3D(Basis.IDENTITY, Vector3(1.6, 0, 0)), null, [a])
		arm.tear_force = 60000.0
		var eye := add_part(&"eye", 50.0, c, Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), null, [a])
		eye.weak = true
		eye.breaks = false
	func _move(dt: float) -> void:
		t += dt
		if flung:
			core.gravity_scale = 1.0
			return
		var want := Vector3(3 if t > 0.5 else 0, (4.0 - core.global_position.y) * 6.0, 0)
		core.linear_velocity += (want - core.linear_velocity).limit_length(30 * dt)
		core.angular_velocity *= 0.9


func run() -> void:
	yard()
	var r := Box.new()
	r.position = Vector3(20, 4, 0)
	add_child(r)
	r.motion.on = false                 # what lies on top of the pose is tested in tests/motion
	await ticks(60)
	var arm := r.part(&"arm")
	var off := func() -> float: return (arm.global_position - r.core.global_transform * Vector3(1.6, 0, 0)).length()
	near(off.call(), 0.0, 0.01, "A part stays in its place while the robot walks")
	near(r.global_position.distance_to(r.core.global_position), 0.0, 0.06, "The robot's node goes where its body goes")
	for i in 60:
		Phys.pull(arm, Vector3(0, 0, 20000), arm.global_position, 1.0 / 60.0)
		await ticks(1)
	near(arm.pull.z, 20000.0, 500.0, "A steady pull on a part is felt at its true strength")
	check(not arm.loose and r.velocity().z > 0.05, "A pull a part can hold drags the whole robot")
	var hull := r.hull
	near(Hit.deal(r.core, Hit.make(Hit.PILE, 100.0, r.core.global_position, Vector3.FORWARD)), 50.0, 0.1, "Armour lets only its share of a hit through")
	near(Hit.deal(r.part(&"eye"), Hit.make(Hit.PILE, 20.0, r.core.global_position, Vector3.FORWARD)), 40.0, 0.1, "The glowing spot takes double")
	near(hull - r.hull, 90.0, 0.2, "Both hits came off the hull")
	for i in 60:
		if arm.loose:
			break
		Phys.pull(arm, Vector3(0, 0, 120000), arm.global_position, 1.0 / 60.0)
		await ticks(1)
	check(arm.loose and arm.is_in_group(&"loose"), "A part pulled too hard tears off and is a loose thing")
	var gone := [false]
	r.died.connect(func(_h: Hit) -> void: gone[0] = true)
	Hit.deal(r.part(&"eye"), Hit.make(Hit.PILE, 500.0, r.core.global_position, Vector3.FORWARD))
	r.motion.on = true
	check(gone[0] and r.dead, "A robot with no hull left is dead at once")
	for i in 330:
		if not is_instance_valid(r) or r.core.loose:
			break
		await ticks(1)
	check(not is_instance_valid(r) or r.core.loose, "It falls over and comes apart")
	await ticks(120)
	check(r.core.global_position.y < 2.0, "What is left of it lies on the ground")

	var a := Box.new()
	a.position = Vector3(-20, 12, 0)
	add_child(a)
	await ticks(5)
	a.hauled(true)
	var before := a.hull
	await ticks(120)
	check(a.hull < before, "A robot that is swung and dropped hurts itself")

	# A blow meant for tons, on something that weighs as much as a child.
	var b := Box.new()
	b.position = Vector3(-20, 4, 30)
	add_child(b)
	b.motion.on = false
	var fan_box := BoxShape3D.new()
	fan_box.size = Vector3(0.5, 0.3, 0.5)
	var fan := b.add_part(&"fan", 14.0, b.core, Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.6)), null, [fan_box])
	fan.hp = 60.0
	fan.snap(b.core.global_transform * fan.rest)
	await ticks(20)
	var blow := Hit.make(Hit.PILE, 20.0, fan.global_position, Vector3.BACK, null, null, 4500.0)
	Hit.deal(fan, blow)
	check(not fan.loose and fan.linear_velocity.length() < 20.0, "A light part that a blow leaves on does not shoot off its place (%.0f m/s)" % fan.linear_velocity.length())
	check(b.core.linear_velocity.z > 4500.0 / b.mass_total * 0.6, "The robot behind it takes the rest of the push (%.1f m/s)" % b.core.linear_velocity.z)
	await ticks(20)
	blow = Hit.make(Hit.PILE, 140.0, fan.global_position, Vector3.BACK, null, null, 4500.0)
	Hit.deal(fan, blow)
	check(fan.loose and blow.broke, "A hard blow breaks it off")
	await ticks(1)
	var fast := (fan.linear_velocity - b.core.linear_velocity).length()
	check(fast > 4.0 and fast < 30.0, "And it tumbles away, it does not leave like a bullet (%.0f m/s)" % fast)
