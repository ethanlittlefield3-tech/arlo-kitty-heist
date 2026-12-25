extends GadgetReal
## The Landlord's keg in the open palm: thrown back it lands where he looks, let go it still bursts.

func run() -> void:
	await _thrown_back()
	await _let_fall()
	await all_done()


func _catch() -> LandlordShell:
	var gun := Node3D.new()
	place.add_child(gun)
	gun.position = Vector3(0, 14, -26)
	var s := LandlordShell.shoot(gun, gun.position, exo.global_position + Vector3(0, 0.5, -2.5), 2.4)
	press(&"guard")
	var n := 0
	while is_instance_valid(s) and not belt.palm.has(s) and n < 400:
		look(s.global_position)
		await ticks(1)
		n += 1
	return s


func _wall(z: float) -> void:
	var w := StaticBody3D.new()
	w.collision_layer = Layers.WORLD
	w.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(30, 30, 1)
	c.shape = b
	w.add_child(c)
	w.position = Vector3(0, 15, z - 0.5)
	place.add_child(w)


func _thrown_back() -> void:
	await start()
	_wall(-45.0)
	await ticks(5)
	var s := await _catch()
	var has := is_instance_valid(s) and belt.palm.has(s)
	check(has, "The real palm catches the real keg")
	if not has:
		return
	var goal := Vector3(0, 10, -45)
	for i in 40:
		look(goal)
		await ticks(1)
	press(&"guard", false)
	var last := s.global_position
	var fast := 0.0
	var n := 0
	while is_instance_valid(s) and n < 200:
		look(goal)
		last = s.global_position
		fast = maxf(fast, s.linear_velocity.length())
		await ticks(1)
		n += 1
	check(last.z < -40.0, "The keg reaches the wall the crosshair is on (%.1f)" % last.z)
	check(absf(last.y - goal.y) < 1.0, "A keg thrown back lands where the crosshair is (%.1f m too low)" % (goal.y - last.y))
	place.queue_free()
	place = null
	await ticks(3)


func _let_fall() -> void:
	await start()
	await ticks(5)
	var s := await _catch()
	var has := is_instance_valid(s) and belt.palm.has(s)
	check(has, "The real palm catches the real keg again")
	if not has:
		return
	await ticks(30)
	# A cutscene takes the controls (scenes.control(false) sets input_on false): the belt lets all fall.
	exo.input_on = false
	await ticks(10)
	exo.input_on = true
	press(&"guard", false)
	var n := 0
	while is_instance_valid(s) and n < 60 * 14:
		await ticks(1)
		n += 1
	var there := is_instance_valid(s)
	check(not there, "A keg the palm let fall bursts (its fuse is 9 s; it lay there for 14 s)")
	if there:
		s.queue_free()
