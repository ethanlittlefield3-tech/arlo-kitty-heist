extends TestCase
## What the Landlord does to the player.

func run() -> void:
	var exo: Node3D = yard().exo
	exo.global_position = Vector3(4, 0, -14)
	var r: Landlord = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	var car := RigidBody3D.new()
	car.mass = 1400.0
	car.collision_layer = Layers.LOOSE
	car.collision_mask = Layers.LOOSE_MASK
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(1.8, 1.4, 4.2)
	car.add_child(box)
	add_child(car)
	car.global_position = Vector3(-15, 0.72, -14)
	await ticks(5)
	r._start(Landlord.Do.SLAM)
	var top := 0.0
	for i in 200:
		await ticks(1)
		top = maxf(top, car.global_position.y)
	check(top > 1.0 and top < 4.0, "It makes a car in the street hop, not fly (%.1f m)" % (top - 0.7))
	car.queue_free()
	check(exo.hits.size() >= 1, "The wave of a slam reaches a player in the street")
	check(exo.global_position.y > -0.1, "and does not push them under it")
	await ticks(120)
	exo.hits.clear()
	exo.global_position = Vector3(0, 9, -20)
	r._start(Landlord.Do.SLAM)
	for i in 150:
		exo.velocity = Vector3.ZERO
		exo.global_position = Vector3(0, 9, -20)
		await ticks(1)
	check(exo.hits.is_empty(), "A player in the air is not reached by it")
	exo.global_position = r.core.global_position + Vector3(6, -10.5, -8)
	exo.velocity = Vector3.ZERO
	await ticks(60)
	exo.hits.clear()
	r._start(Landlord.Do.STOMP)
	for i in 160:
		await ticks(1)
	check(exo.hits.size() >= 1, "A foot comes down on a player who stands still")
	check(exo.global_position.y > -0.1, "and the player is thrown clear, not into the ground (%.2f)" % exo.global_position.y)
	exo.global_position = Vector3(0, 0, -50)
	exo.hits.clear()
	r._start(Landlord.Do.VOLLEY)
	await ticks(100)
	var shells := get_tree().get_nodes_in_group(&"catchable")
	check(shells.size() >= 1, "Its chimneys throw shells the Magnet Palm can catch")
	await ticks(60)
	check(r.heart_open > 0.9, "Its heart is open while they do")
	var hull := r.hull
	shells = get_tree().get_nodes_in_group(&"catchable")
	if shells:
		var s: LandlordShell = shells[0]
		s.caught(exo)
		await ticks(5)
		s.global_position = r.core.global_position + Vector3(0, 0, -14)
		s.thrown(exo, Vector3(0, 0, 45))
		await ticks(40)
		check(r.hull < hull - 50.0, "One thrown back hurts it (%.0f)" % (hull - r.hull))
	for i in 300:
		r._rest = 9999.0
		await ticks(1)
	check(get_tree().get_nodes_in_group(&"catchable").is_empty(), "Every shell bursts")
	# On its back.
	exo.global_position = r.core.global_transform * Vector3(0, 1.3, -5.6)
	exo.velocity = Vector3.ZERO
	await ticks(30)
	check(r.has_aboard(exo), "It knows who stands on its deck")
	r._start(Landlord.Do.SHAKE)
	await ticks(110)
	check(exo.velocity.length() > 3.0 or not r.has_aboard(exo), "It shakes off who does not hold on")
	# The last thing here: the robot goes while a shell of its own is on the way.
	var late := LandlordShell.shoot(r, exo.global_position + Vector3(30, 12, 0), exo.global_position + Vector3(30, 0, 0), 1.2)
	await ticks(2)
	r.queue_free()
	await ticks(150)
	check(not is_instance_valid(late), "A shell still bursts when the Landlord is gone")
