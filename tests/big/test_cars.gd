extends TestCase

func run() -> void:
	_from_afar()
	var y := yard()
	Fx.play(&"none", Vector3.ZERO)
	await ticks(2)

	var c := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(12, 0, 0)))
	y.add_child(c)
	await ticks(90)
	check(c.sleeping, "A parked car sleeps and costs nothing")
	near(c.global_position.y, 0.0, 0.3, "A parked car stands on the street")
	var own := c._whole.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(own != c.has_node(^"Shade"), "A car throws one shadow: its own or its boxes'")
	var before: Mesh = c._whole.mesh

	Hit.deal(c, Hit.make(Hit.PILE, 20.0, c.global_position + Vector3(-0.9, 0.7, 0), Vector3.RIGHT, y.exo, null, 3000.0))
	await ticks(20)
	c.settle()
	check(c._whole.mesh != before, "A blow leaves a dent")
	check(c.global_position.x > 12.05, "A blow shoves the car")
	check(c.state == BigCar.FINE, "One jab does not burn a car")

	Hit.deal(c, Hit.make(Hit.PILE, 140.0, c.global_position + Vector3(-0.9, 0.7, 0), Vector3.RIGHT, y.exo))
	check(c.state == BigCar.BURNING, "A full ram sets a car on fire")
	var bot := Game.spawn(&"no_such_robot", c.global_position + Vector3(4, 0, 0))
	bot.set(&"target", null)
	await ticks(170)
	check(c.state == BigCar.BURNT, "A burning car blows up within three seconds")
	check(bot.hull < 100.0, "The blast hurts the robot beside it (%.0f left of 150)" % bot.hull)
	bot.queue_free()
	c.queue_free()

	# Thrown at a robot.
	var t := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -40)))
	y.add_child(t)
	var foe := Game.spawn(&"no_such_robot", Vector3(18, 0, -40))
	foe.set(&"target", null)
	var hits: Array[Hit] = []
	foe.connect(&"hurt_taken", func(h: Hit) -> void: hits.append(h))
	await ticks(5)
	t.set_meta(&"by", y.exo)
	t.sleeping = false
	t.linear_velocity = Vector3(22, 2, 0)
	await ticks(60)
	check(hits.size() > 0 and hits[0].kind == Hit.CRUSH, "A thrown car hurts the robot it hits")
	if hits:
		check(hits[0].amount > 30.0 and hits[0].amount < 220.0, "The harder it is thrown the more it hurts (%.0f points at %.0f m/s)" % [hits[0].amount, hits[0].speed])
		check(hits[0].by_player(), "The player gets the credit for a car they threw")
	check(t.parts[0].hp < 100.0 or t.state != BigCar.FINE, "The thrown car is damaged too")

	# Walking into one does not hurt anybody.
	var p := BigCar.park(&"hatch", Transform3D(Basis.IDENTITY, Vector3(0, 0, 30)))
	y.add_child(p)
	y.exo.global_position = Vector3(-4, 0.1, 30)
	var hull: float = y.exo.hull
	await ticks(5)
	y.exo.velocity = Vector3(12, 0, 0)
	await ticks(40)
	check(y.exo.hull == hull, "Running into a parked car does not hurt the player")

	# One after the other.
	var row: Array[BigCar] = []
	for i in 4:
		var q := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(60 + i * 3.0, 0, 30)))
		y.add_child(q)
		row.append(q)
	await ticks(10)
	Hit.deal(row[0], Hit.make(Hit.PILE, 250.0, row[0].global_position + Vector3.UP * 0.5, Vector3.RIGHT))
	await ticks(400)
	check(row.all(func(q: BigCar) -> bool: return q.state == BigCar.BURNT), "Cars close together go up one after the other")

	# Falling on a roof.
	var under := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(-40, 0, 30)))
	y.add_child(under)
	var over := BigCar.park(&"van", Transform3D(Basis.IDENTITY, Vector3(-40, 14, 30)))
	y.add_child(over)
	over.sleeping = false
	await ticks(100)
	check(under.parts[0].hp < 40.0, "A van dropped on a car crushes it (%.0f left)" % under.parts[0].hp)
	await _rolled(y)
	await _scrapes(y)
	await _dusted(y)


## Under a roller a car becomes a plate that can be picked up and thrown.
func _rolled(y: Node3D) -> void:
	for kind: StringName in [&"sedan", &"bus"]:
		var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, 0.7), Vector3(40, 0, 40)))
		y.add_child(c)
		await ticks(5)
		var t0 := Time.get_ticks_usec()
		c.flatten(c.global_transform * Vector3(0, 1, -3), c.global_basis.z, y.get(&"exo"))
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		for i in 60:
			c.flatten(c.global_transform * Vector3(0, 1, 0), c.global_basis.z, y.get(&"exo"))
			Hit.deal(c, Hit.make(Hit.CRUSH, 60.0, c.global_position + Vector3.UP, Vector3.DOWN))
			await ticks(1)
		check(c._flat == 1.0 and c.state == BigCar.FINE, "%s: a roller presses it flat, and it does not blow up (%.1f ms)" % [kind, ms])
		var r := Phys.ray(y, c.global_position + Vector3.UP * 5.0, c.global_position + Vector3.DOWN, Layers.LOOSE)
		check(r.get("collider") == c and r.position.y < 0.6, "%s: what lies there is low (%.2f m)" % [kind, r.get("position", Vector3.INF).y])
		check(c.rip_spots().is_empty(), "%s: there is nothing left to tear off" % kind)
		c._burn(0.1, null)
		await ticks(20)
		check(c.state == BigCar.FINE, "%s: nor anything left to burn, also where the street is on fire" % kind)
		Phys.push(c, Vector3(0, 9, 12) * c.mass, c.global_transform * c.center_of_mass)
		await ticks(20)
		check(c.global_position.y > 1.0, "%s: it still flies when it is thrown" % kind)
		await ticks(200)
		check(c.global_position.y > -0.5 and c.global_position.y < 3.0, "%s: and it lands again (%.1f)" % [kind, c.global_position.y])
		c.queue_free()
		await ticks(2)


## Steel on the street scrapes and throws sparks as long as it slides; tyres don't.
func _scrapes(y: Node3D) -> void:
	var roof := BigCar.park(&"sedan", Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 1.6, 60)))
	var tyres := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(6, 0.05, 60)))
	y.add_child(roof)
	y.add_child(tyres)
	await ticks(2)
	roof.let_go(Vector3(0, 0, 14))
	tyres.let_go(Vector3(0, 0, 14))
	var heard := 0
	var wrong := 0
	var most := 0
	for i in 60:
		await ticks(1)
		heard += int(roof._scrape != null)
		wrong += int(tyres._scrape != null)
		most = maxi(most, BigBody._scrapes)
	check(heard > 15 and wrong == 0, "A car on its roof scrapes over the street, one on its wheels does not (%d and %d ticks of 60)" % [heard, wrong])
	for i in 360:
		if roof._scrape:
			await ticks(1)
	check(roof._scrape == null, "It is quiet when it lies still")
	roof.let_go(Vector3(0, 0, 14))
	await ticks(20)
	roof.free()
	tyres.free()
	check(BigBody._scrapes == 0, "And when it is gone")


## What comes down next to a car leaves its dust on it.
func _dusted(y: Node3D) -> void:
	var near := BigCar.park(&"hatch", Transform3D(Basis.IDENTITY, Vector3(6, 0, 90)))
	var far := BigCar.park(&"hatch", Transform3D(Basis.IDENTITY, Vector3(80, 0, 90)))
	y.add_child(near)
	y.add_child(far)
	await ticks(2)
	Wreck.landed.emit(Vector3(0, 0, 90), 200.0, 9.0)
	check(near._dust == 0.0, "A brick that falls raises no dust")
	await ticks(1)
	Wreck.landed.emit(Vector3(0, 0, 90), 90000.0, 9.0)
	await ticks(130)
	var lies: float = near._whole.get_instance_shader_parameter(&"dusty")
	check(lies > 0.5 and far._dust == 0.0, "A house that comes down greys the car next to it, not the one down the street (%.2f)" % lies)
	var door := near.rip_off(&"door_l") as BigBody
	check(door._whole.get_instance_shader_parameter(&"dusty") == lies, "A door torn off it is as grey")
	near.free()
	far.free()


## The simpler shapes that the engine takes for a car far away.
func _from_afar() -> void:
	for kind in CarLook.KINDS:
		var m := BigCar.with_wheels(kind, CarLook.of(kind)) as ArrayMesh
		var a := MeshCut.arrays(m)
		var points := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var all := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var lists: Array = m.get_meta(&"simpler", [])
		check(lists.size() == 2, "%s: it has a shape for 40 m and one for 90 m" % kind)
		if lists.size() != 2:
			continue
		var share: Array[float] = []
		var sound := true
		var glass := 0
		for l: PackedInt32Array in lists:
			share.append(float(l.size()) / all)
			var used := {}
			var box := AABB()
			for i in l:
				if i < 0 or i >= points:
					sound = false
					continue
				glass += int(int((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i].x + 0.5) == BigShape.GLASS)
				var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
				box = AABB(p, Vector3.ZERO) if used.is_empty() else box.expand(p)
				used[i] = true
			sound = sound and l.size() % 3 == 0 and box.size.distance_to(m.get_aabb().size) < 0.3
		check(share[0] < 0.42 and share[1] < 0.36 and share[1] < share[0], "%s: they are much lighter (%.0f and %.0f %%)" % [kind, share[0] * 100.0, share[1] * 100.0])
		check(sound, "%s: and as large as the car" % kind)
		check(glass == 0, "%s: its windows are not drawn twice" % kind)
