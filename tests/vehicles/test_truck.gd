extends TestCase
## The Hive Truck: it stands on six wheels, rams, swings its tail, lets crawlers out, bursts when
## its door is held shut, and limps when it loses wheels or its engine.

var b: HiveTruck


func run() -> void:
	yard()
	for y: float in [0.0, 2.5]:
		await _put(Vector3(0, y, -40))
		await ticks(130)
		near(b.core.global_position.y, 1.3, 0.08, "Put down %.1f m over the street the truck stands on its wheels as high as it was drawn" % y)
		check(b.stands_on == 6 and b.core.global_basis.y.y > 0.998, "It stands level on six wheels")
		check(not b.flung and b.hull == b.max_hull, "Standing there does not hurt it")
	await _rams()
	await _unloads()
	await _held_shut()
	await _loses_parts()
	await _tips()
	await _fights()


func _put(at: Vector3, exo := Vector3.ZERO) -> void:
	if is_instance_valid(b):
		b.queue_free()
	for r in Game.robots():
		r.queue_free()
	for l in get_tree().get_nodes_in_group(&"loose"):
		l.queue_free()
	Game.exo.global_position = exo
	Game.exo.set(&"velocity", Vector3.ZERO)
	await ticks(2)
	b = Game.spawn(&"hive_truck", at, Vector3(exo.x, 0, exo.z) if at.distance_to(exo) > 1.0 else Vector3.ZERO) as HiveTruck
	b.begin_nothing()
	Game.exo.set(&"hull", 100.0)


func _until(so: Callable, seconds: float) -> void:
	for i in int(seconds * 60.0):
		if so.call():
			return
		await ticks(1)


func _rams() -> void:
	await _put(Vector3(0, 0, -30))
	await ticks(20)
	b.begin_ram()
	var fast := 0.0
	for i in 240:
		await ticks(1)
		fast = maxf(fast, b.pace_now)
		if float(Game.exo.get(&"hull")) < 100.0:
			break
	check(fast > 13.0, "It comes at the player at more than 13 m/s (%.1f)" % fast)
	var cost: float = 100.0 - float(Game.exo.get(&"hull"))
	check(cost > 15.0 and cost < 45.0, "Being rammed costs the player a third of his hull, not all of it (%.0f)" % cost)
	await ticks(20)
	check(b.pace_now > 6.0 and b.stun_left <= 0.0, "The player does not stop it dead (%.1f m/s)" % b.pace_now)


func _unloads() -> void:
	await _put(Vector3(0, 0, -20))
	await ticks(20)
	b.begin_unload()
	await _until(func() -> bool: return b.door >= 1.0, 4.0)
	check(b.door >= 1.0, "Its door falls open")
	check(b.jacks > 0.9, "For that it stands on its jacks")
	check(b.part(&"nest").weak, "The nest in the open door is its weak spot")
	var tip := b.part(&"door").global_transform * Vector3(0, 2.35, 0)
	check(tip.y > -0.1 and tip.y < 0.5, "The door is a ramp to the street (its edge %.2f m up)" % tip.y)
	await _until(func() -> bool: return b.doing == HiveTruck.ROAM, 9.0)
	await ticks(20)
	check(b.door <= 0.02 and not b.part(&"nest").weak, "It shuts the door again and the nest is safe behind it")


func _held_shut() -> void:
	await _put(Vector3(0, 0, -20))
	await ticks(20)
	var lump := RigidBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.8, 2.4, 1.0)
	c.shape = s
	lump.add_child(c)
	lump.mass = 900.0
	Game.home().add_child(lump)
	Wreck.adopt(lump, &"concrete")
	lump.global_position = b.core.global_transform * Vector3(0, -0.05, 5.5)
	await ticks(20)
	check(b.door_held() == &"rubble", "Something heavy behind the door holds it shut (%s)" % b.door_held())
	b.begin_unload()
	await _until(func() -> bool: return b.doing == HiveTruck.JAM, 5.0)
	check(b.doing == HiveTruck.JAM and b.door < 0.1, "What is inside can not get out")
	var dead := [&""]
	b.died.connect(func(_h: Hit) -> void: dead[0] = b.get_meta(&"way", &"?"))
	await _until(func() -> bool: return dead[0] != &"", 6.0)
	check(dead[0] == &"door", "So the truck bursts from inside, and that is its end")
	await ticks(60)
	# Nothing behind it, nothing holds it.
	await _put(Vector3(0, 0, -20))
	await ticks(20)
	check(b.door_held() == &"", "With the street free behind it nothing holds the door")


func _loses_parts() -> void:
	await _put(Vector3(0, 0, -34))
	await ticks(20)
	b.part(&"wheel_0").break_off()
	b.part(&"wheel_2").break_off()
	await ticks(60)
	check(b.stands_on <= 4 and b.core.global_basis.x.y > 0.02, "Without its left wheels it hangs to that side (%.3f)" % b.core.global_basis.x.y)
	check(not b.dead, "It lives on without them")
	b.part(&"grille").break_off()
	check(b.part(&"engine").weak, "Without its grille the engine is a weak spot")
	b.part(&"engine").break_off()
	var at := b.core.global_position
	b.idle = false
	b._ram_wait = 0.0
	b._unload_wait = 1e9
	await ticks(200)
	check(b.core.global_position.distance_to(at) < 4.0, "Without its engine it stays where it is")
	check(b.stalled and not b.dead, "It lets crawlers out where it stands")


func _tips() -> void:
	await _put(Vector3(0, 0, -30))
	await ticks(30)
	b.core.push(Vector3(1, 0.4, 0) * b.core.mass * 6.0, b.center() + Vector3.UP * 1.3)
	var low := 1.0
	for i in 90:
		await ticks(1)
		low = minf(low, b.core.global_basis.y.y)
	await _until(func() -> bool: return b.core.global_basis.y.y > 0.96 and b.stands_on >= 4, 8.0)
	check(low < 0.75, "A hard blow from the side throws it over (%.2f)" % low)
	check(b.dead or b.core.global_basis.y.y > 0.93, "It gets back on its wheels")
	check(b.dead or b.feet_left() >= 5, "Lying on its side does not tear its wheels off (%d left)" % b.feet_left())


func _fights() -> void:
	await _put(Vector3(0, 0, -36))
	b.idle = false
	var said: Array[StringName] = []
	b.acted.connect(func(w: StringName) -> void: said.append(w))
	await ticks(60 * 40)
	print("   ", said)
	var kinds := int(said.has(&"ram")) + int(said.has(&"unload")) + int(said.has(&"swing"))
	check(kinds >= 2 and said.size() >= 5, "Left to itself for forty seconds it keeps attacking, in more than one way")
	check(is_instance_valid(b) and not b.dead and b.core.global_basis.y.y > 0.7, "It does not destroy itself")
