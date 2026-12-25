extends TestCase
## Doors, hoods and wheels come off a car.

func run() -> void:
	var y := yard()
	await ticks(2)
	var x := 0.0
	for kind: StringName in CarLook.KINDS:
		x += 14.0
		var c := BigCar.park(kind, Transform3D(Basis(Vector3.UP, 0.4), Vector3(x, 0, 0)), Color(0.6, 0.2, 0.1))
		y.add_child(c)
		await ticks(3)
		var kg := c.mass
		var same := c._whole.mesh
		var points := MeshCut.points(same)
		CarParts.warm(kind)
		var before := _tris(c._whole.mesh)
		var spots := c.rip_spots()
		check(spots.size() >= 4, "%s: there are things to tear off (%d)" % [kind, spots.size()])
		for id: StringName in {&"pickup": [&"tailgate"], &"truck": [&"rollerdoor"], &"bus": [&"busdoor_front", &"busdoor_middle"]}.get(kind, []):
			check(spots.any(func(s: Dictionary) -> bool: return s.id == id), "%s: the %s is one of them" % [kind, id])
		var worst := 0.0
		var took: Array[float] = []
		var said := ""
		for s in spots:
			var t0 := Time.get_ticks_usec()
			var b := c.rip_off(s.id, y.exo) as BigBody
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			worst = maxf(worst, ms)
			took.append(ms)
			said += " %s %.1f" % [s.id, ms]
			c.settle()
			if b == null:
				check(false, "%s: %s comes off" % [kind, s.id])
				continue
			var at := c.global_transform * (s.at as Vector3)
			var mid := b.global_transform * b.center_of_mass
			var box := b.parts[0].mesh.get_aabb()
			var far := at.distance_to(mid)
			if far > 1.6 or box.size.length() > 3.6 or box.size.length() < 0.5 or not b.has_meta(&"rip_way") or _tris(b.parts[0].mesh) < 60:
				check(false, "%s: %s is whole and in its place (%.1f m, %s)" % [kind, s.id, far, box.size])
		var after: Array = MeshCut.arrays(same)
		var twin := BigCar.park(kind, Transform3D.IDENTITY)
		check(twin._whole.mesh == same and (after[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == points and _tris(same) == before, "%s: the others of its kind stay whole" % kind)
		twin.free()
		if kind == &"sedan":
			await _dents_stay_mine(y)
		# (The middle one: on a busy computer any single one may wait for its turn.)
		took.sort()
		check(took[took.size() / 2] < 3.0, "%s: tearing something off does not hold the game up (%.1f ms)" % [kind, took[took.size() / 2]])
		await ticks(1)
		check(not c.has_node(^"Shade") and c._whole.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s: an open one throws its own shadow" % kind)
		check(c.rip_spots().is_empty(), "%s: nothing comes off twice" % kind)
		check(c.rip_off(spots[0].id) == null, "%s: asking again gives nothing" % kind)
		check(c.mass < kg, "%s: it is lighter now" % kind)
		check(_tris(c._whole.mesh) > before / 3, "%s: the rest is still there" % kind)
		print("%s: worst tear %.1f ms, %d faces, then %d" % [kind, worst, before, _tris(c._whole.mesh)], said)
	await ticks(240)
	for b: BigBody in get_tree().get_nodes_in_group(&"big"):
		if b.global_position.y < -1.0:
			check(false, "%s fell through the street" % b.name)

	# A crumpled car, then a burnt one.
	var d := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(0, 0, 30)))
	y.add_child(d)
	await ticks(2)
	Hit.deal(d, Hit.make(Hit.PILE, 60.0, d.global_position + Vector3(-0.95, 0.7, 0), Vector3.RIGHT, y.exo))
	var door := d.rip_off(&"door_l") as BigBody
	d.settle()
	check(door != null and door.parts[0].mesh.get_aabb().size.x > 0.3, "A dented door keeps its dent")
	Hit.deal(d, Hit.make(Hit.PILE, 300.0, d.global_position + Vector3(0.9, 0.7, 0), Vector3.LEFT, y.exo))
	check(d.rip_spots().is_empty(), "Nobody reaches into a burning car")
	await ticks(200)
	check(d.state == BigCar.BURNT and d.rip_spots().size() == 2, "The burnt one still has a door and a hood")
	check(d.rip_off(&"door_r") != null, "And they still come off")

	# Everything at once, and the car gone before any of it is drawn.
	var e := BigCar.park(&"hatch", Transform3D(Basis.IDENTITY, Vector3(8, 0, 30)))
	y.add_child(e)
	await ticks(2)
	var all: Array[BigBody] = []
	for s in e.rip_spots():
		all.append(e.rip_off(s.id) as BigBody)
	Hit.deal(e, Hit.make(Hit.PILE, 30.0, e.global_position + Vector3(0.9, 0.7, 0), Vector3.LEFT, y.exo))
	e.settle()
	check(all.all(func(b: BigBody) -> bool: return _tris(b.parts[0].mesh) > 60 and b._whole.mesh == b.parts[0].mesh), "Torn to pieces in one moment, every piece gets its own look")
	var f := BigCar.park(&"van", Transform3D(Basis.IDENTITY, Vector3(16, 0, 30)))
	y.add_child(f)
	await ticks(2)
	var last := f.rip_off(&"door_r") as BigBody
	f.free()
	check(last._whole.mesh.get_surface_count() == 1, "A door keeps its look when its car is gone at once")


func _tris(m: Mesh) -> int:
	return (MeshCut.arrays(m)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


## What hides behind a door is kept once for all cars: the dents of one must not get into it.
func _dents_stay_mine(y: Node3D) -> void:
	var c := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(-20, 0, 0)))
	y.add_child(c)
	var look := CarLook.of(&"sedan")
	var had := (CarParts.door_back(&"sedan", look, -1.0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var reads := MeshCut.reads
	for i in 3:
		Hit.deal(c, Hit.make(Hit.PILE, 20.0, c.global_position + Vector3(-0.9, 0.7, 0), Vector3.RIGHT, y.get(&"exo"), null, 3000.0))
		await ticks(8)
	c.rip_off(&"door_l", y.get(&"exo"))
	c.settle()
	check(CarParts.door_back(&"sedan", look, -1.0)[Mesh.ARRAY_VERTEX] == had, "A dented car's door leaves the doors of the others alone")
	check(MeshCut.reads == reads, "Dents and a torn door never wait for the graphics card")
	c.queue_free()
