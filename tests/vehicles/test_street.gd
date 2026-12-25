extends TestCase
## What the street and the player's blows of luck do to the Paver and the Hive Truck: they do not
## hang on a pallet, do not fall to pieces over one barrel of fuel, do not stay in the force field,
## and the Paver does not bury itself. And how often they may hit the player.

var v: Vehicle


func run() -> void:
	yard()
	await _on_a_pallet()
	await _barrels()
	await _the_field()
	await _in_the_current()
	await _on_fire()
	await _beside_a_wall()
	await _under_a_roof()
	await _the_ramp()
	await _hits_in_a_row()
	await _on_its_back()


func _put(kind: StringName, at: Vector3, exo := Vector3.ZERO) -> void:
	if is_instance_valid(v):
		v.queue_free()
	for r in Game.robots():
		r.queue_free()
	for l in get_tree().get_nodes_in_group(&"loose"):
		l.queue_free()
	Game.exo.global_position = exo
	Game.exo.set(&"velocity", Vector3.ZERO)
	Game.exo.set(&"hull", 100.0)
	await ticks(2)
	v = Game.spawn(kind, at, Vector3(exo.x, 0, exo.z)) as Vehicle
	v.idle = true


func _on_a_pallet() -> void:
	for kind: StringName in [&"hive_truck", &"paver"]:
		for what: StringName in [&"bricks", &"pipe"]:
			await _put(kind, Vector3(0, 0, -30), Vector3(60, 0, 200))
			var there := v.global_position
			# Set down on top of it, with its belly on it.
			v.queue_free()
			await ticks(2)
			CityThings.put(what, Transform3D(Basis.IDENTITY, Vector3(0.1, 0, -29.0)), Game.home())
			await ticks(3)
			v = Game.spawn(kind, Vector3(there.x, 0.7, there.z), Vector3(0, 0, 60)) as Vehicle
			v.idle = true
			await ticks(80)
			var from := v.core.global_position
			var n := 0
			v.sent_to = Vector3(0, 0, 40)
			while n < 420 and v.far(from) < 7.0:
				await ticks(1)
				n += 1
			check(v.far(from) >= 7.0, "A %s that sits on a %s gets off it by itself (%.1f m in %.1f s)" % [kind, what, v.far(from), n / 60.0])


func _barrels() -> void:
	for kind: StringName in [&"hive_truck", &"paver"]:
		await _put(kind, Vector3(0, 0, -30))
		await ticks(20)
		var hull0 := v.hull
		var parts0 := v.parts.size()
		var at := v.core.global_position + v.ahead() * 4.5 + Vector3(1.0, -1.0, 0)
		Wreck.blast(at, 5.0, 150.0, 5200.0, Game.exo)
		await ticks(12)
		check(parts0 - v.parts.size() <= 1, "One barrel of fuel going up beside the %s takes one piece off it at most (%d)" % [kind, parts0 - v.parts.size()])
		check(hull0 - v.hull > 25.0 and hull0 - v.hull < 170.0, "It hurts it, and does not kill it (%.0f of %.0f)" % [hull0 - v.hull, hull0])
		await _put(kind, Vector3(0, 0, -30))
		await ticks(20)
		parts0 = v.parts.size()
		at = v.core.global_position + v.ahead() * 3.0 + Vector3.DOWN
		Wreck.blast(at, 5.0, 150.0, 5200.0, v)
		var own := hull0 - v.hull
		await ticks(12)
		check(parts0 == v.parts.size() and own < 70.0, "One that it drove over itself costs it less (%.0f, %d pieces)" % [own, parts0 - v.parts.size()])


func _the_field() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.FIELD
	wall.collision_mask = 0
	wall.add_to_group(&"field")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(80, 20, 4)
	c.shape = s
	wall.add_child(c)
	wall.position = Vector3(0, 10, 10)
	add_child(wall)
	for kind: StringName in [&"hive_truck", &"paver"]:
		await _put(kind, Vector3(0, 0, -24), Vector3(0, 0, 4))
		await ticks(20)
		var shocks := [0]
		v.hurt_taken.connect(func(h: Hit) -> void: if h.kind == Hit.SHOCK: shocks[0] += 1)
		v.idle = false
		v.call(&"begin_ram" if v is HiveTruck else &"begin_charge")
		# It runs him into the field, and itself.
		await ticks(150)
		Game.exo.global_position = Vector3(0, 0, -70)
		await ticks(600)
		check(shocks[0] <= 2, "A %s that ran into the force field backs out of it (it got the current %d times in 12 s)" % [kind, shocks[0]])
	wall.queue_free()


func _in_the_current() -> void:
	for kind: StringName in [&"hive_truck", &"paver"]:
		await _put(kind, Vector3(0, 0, -30), Vector3(60, 0, 200))
		await ticks(20)
		v.sent_to = Vector3(0, 0, 60)
		var held := 0
		for i in 480:
			if i % 95 == 0:
				v.react.zap(40.0, Game.exo)
			await ticks(1)
			held += int(v.stun_left > 0.0)
		check(held > 30 and held < 100, "Current that jumps to a %s again and again dazes it once, and it drives out of it (%.1f of 8 s)" % [kind, held / 60.0])


func _on_fire() -> void:
	await _put(&"hive_truck", Vector3(0, 0, -30), Vector3(0, 0, 60))
	await ticks(20)
	# Water right beside it: nearer than it can turn.
	var j := WaterJet.start(v.core.global_position + Vector3(6.5, -1.3, 0))
	v.idle = false
	v.react.burn(12.0)
	var lost_ := 0
	for i in 600:
		await ticks(1)
		lost_ += int(not v.can_act())
	check(lost_ < 260, "A burning truck that can not reach the water beside it soon fights on (%.1f of 10 s)" % (lost_ / 60.0))
	if is_instance_valid(j):
		j.queue_free()


## The place it wants lies behind it, on the side of the wall: its turning circle leads through the wall.
func _beside_a_wall() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	wall.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2, 6, 90)
	c.shape = s
	wall.add_child(c)
	wall.position = Vector3(-10, 3, 0)
	add_child(wall)
	var there := AABB(Vector3(-14, 0, -48), Vector3(8, 6, 96))
	await _put(&"hive_truck", Vector3.ZERO, Vector3(0, 0, -100))
	await ticks(5)
	Wreck.changed.emit(there)
	await ticks(60)
	v.sent_to = Vector3(-2, 0, 34)
	var nearest := INF
	var n := 0
	while n < 1200 and v.far(v.sent_to) > 6.0:
		await ticks(1)
		n += 1
		for x: float in [-1.75, 1.75]:
			nearest = minf(nearest, (v.core.global_transform * Vector3(x, 0, -5.2)).x + 9.0)
	check(nearest > 0.0, "A truck that turns round beside a wall does not drive its nose into it (%.1f m between them)" % nearest)
	check(n < 1200, "It gets where it wants to go (%.1f s)" % (n / 60.0))
	wall.queue_free()
	await ticks(2)
	Wreck.changed.emit(there)


func _under_a_roof() -> void:
	var roof := StaticBody3D.new()
	roof.collision_layer = Layers.WORLD
	roof.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(90, 1, 90)
	c.shape = s
	roof.add_child(c)
	roof.position = Vector3(0, 5.3, -10)
	add_child(roof)
	await _put(&"paver", Vector3(0, 0, -24), Vector3(0, 0, -4))
	await ticks(50)
	var did: Array[StringName] = []
	v.acted.connect(func(w: StringName) -> void: did.append(w))
	v.idle = false
	await ticks(900)
	check(not did.has(&"lay"), "Under a low ceiling it does not lay a wall that would bring the ceiling down on it")
	check(did.size() > 1, "It does something else there (%s)" % [did])
	roof.queue_free()
	await _put(&"paver", Vector3(12, 0, -8))
	await ticks(30)
	v.call(&"begin_lay")
	await ticks(70)
	var p := v as Paver
	for i in 3:
		var t := CityThings.put(&"brick_block", Transform3D(Basis.IDENTITY, p.part(&"throat").global_position + Vector3.UP * 1.6), Game.home())
		t.mass = 400.0
		await ticks(20)
	check(p.doing != Paver.JAM and p.eaten == 0.0, "What its own work shakes loose above it does not choke it")


func _the_ramp() -> void:
	var low := INF
	for k in 4:
		await _put(&"hive_truck", Vector3(0, 0, -30))
		await ticks(30)
		if k % 2 == 0:
			v.stun(2.4)
		else:
			(v as HiveTruck)._topple(-1.0 if k == 1 else 1.0)
		for i in 130:
			await ticks(1)
			if (v as HiveTruck).door >= 1.0 and i > 30:
				for x: float in [-1.2, 1.2]:
					low = minf(low, (v.part(&"door").global_transform * Vector3(x, 2.35, 0)).y)
	# Everything on it rattles meanwhile, by a hand's breadth.
	check(low > -0.12 and low < 0.4, "Out of step the truck sags, and the edge of its open door lies on the street, not in it (%.2f m)" % low)


## With the real exo: the stand-in brakes in the air and comes down where it went up.
func _on_its_back() -> void:
	v.queue_free()
	await ticks(2)
	# The new one is there before the old one goes: what still burns on the street asks for the player.
	var stand_in := Game.exo
	var exo := (load("res://exo/exo.tscn") as PackedScene).instantiate() as Node3D
	Game.home().add_child(exo)
	Game.exo = exo
	stand_in.queue_free()
	await ticks(5)
	for kind: StringName in [&"hive_truck", &"paver"]:
		await _put(kind, Vector3(0, 0, -26), Vector3(0, 0, 60))
		await ticks(20)
		v.idle = false
		Game.exo.global_position = v.core.global_position + Vector3(1.1, 3.4, 1.2)
		var n := 0
		var off := 0
		while n < 420 and off < 20:
			await ticks(1)
			n += 1
			off = off + 1 if Game.exo.global_position.y < 0.6 else 0
		check(off >= 20 and n > 90, "Nobody stays on the back of a %s: it throws him off (after %.1f s)" % [kind, n / 60.0])


## What the player gets from one of them that he does not run away from.
func _hits_in_a_row() -> void:
	for kind: StringName in [&"hive_truck", &"paver"]:
		await _put(kind, Vector3(0, 0, -26))
		await ticks(20)
		var at: Array[float] = []
		var how: Array[float] = []
		var now := [0.0]
		Game.exo.connect(&"hurt", func(h: Hit) -> void:
			if h.amount > 1.0:
				at.append(now[0])
				how.append(h.amount))
		v.idle = false
		v.call(&"begin_ram" if v is HiveTruck else &"begin_charge")
		for i in 2400:
			await ticks(1)
			now[0] = i / 60.0
			Game.exo.set(&"hull", 100.0)
		var near_ := INF
		for i in range(1, at.size()):
			if how[i] > 14.0 and how[i - 1] > 14.0:
				near_ = minf(near_, at[i] - at[i - 1])
		check(near_ >= 1.5, "Two hard blows of the %s never come within a second and a half of each other (%.1f s)" % [kind, near_])
		var sum := 0.0
		for h in how:
			sum += h
			check(h <= 45.0, "No blow of the %s takes more than 45 of 100 points (%.0f)" % [kind, h]) if h > 45.0 else null
		check(sum > 35.0 and sum < 330.0, "Forty seconds in the open with a %s costs somebody who does nothing %.0f points (%d hits)" % [kind, sum, how.size()])
		for con in Game.exo.get_signal_connection_list(&"hurt"):
			Game.exo.disconnect(&"hurt", con.callable)
