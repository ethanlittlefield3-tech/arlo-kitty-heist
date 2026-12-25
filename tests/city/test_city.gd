extends TestCase
## The block stands, answers to its names, and everything in it rests on something.

func run() -> void:
	var city: City = (load("res://city/city.tscn") as PackedScene).instantiate()
	city.still = true
	add_child(city)
	await ticks(2)
	check(Game.city == city, "the city tells the game it is there")
	for n: StringName in City.SPAWNS:
		var t := city.spawn_point(n)
		check(t.origin.length() < 200.0, "%s has a place" % n)
		if String(n).begins_with("ground") or String(n).begins_with("warm") or n == &"boss":
			var hit := Phys.ray(self, t.origin + Vector3.UP * 30.0, t.origin + Vector3.DOWN * 2.0, Layers.WORLD)
			check(not hit.is_empty() and absf(float(hit.position.y)) < 0.5, "%s is open ground with nothing over it" % n)
	for plan in CityPlans.all():
		var bad := 0
		var boxes := 0
		for i in plan.parts.size():
			var p := plan.parts[i]
			boxes += CityKit.piece(p.piece).box_size.size()
			for o in p.on:
				if o < 0 or o >= plan.parts.size() or o == i: bad += 1
			if p.on.is_empty() and p.level > 0:
				bad += 1
				if bad < 6: print("   hangs in the air: ", p.piece, " level ", p.level, " at ", p.xf.origin)
		check(bad == 0, "%s: every part above the ground rests on another part (%d parts, %d boxes)" % [plan.title, plan.parts.size(), boxes])
	# loose things and cars: in place, asleep, and they lie still when something wakes them
	CityThings.place(city); BigThings.cars(CityPlans.cars(), city)
	await ticks(3)
	var loose := get_tree().get_nodes_in_group(&"loose").filter(func(n: Node) -> bool: return city.is_ancestor_of(n))
	var cars := get_tree().get_nodes_in_group(&"car").size()
	check(cars >= 20, "there are at least 20 cars (%d)" % cars)
	check(loose.size() - cars >= 60, "there are at least 60 heavy loose things (%d)" % (loose.size() - cars))
	var was := {}
	for n: RigidBody3D in loose: was[n] = n.global_position; n.sleeping = false
	await ticks(100)
	var moved := 0
	for n: RigidBody3D in loose:
		var d := n.global_position - (was[n] as Vector3)
		if Vector2(d.x, d.z).length() > 0.5 or absf(d.y) > 0.45: moved += 1; print("   moved: ", n.name, " from ", was[n], " by ", d)
	check(moved == 0, "nothing loose was put inside something else: all lie still when woken")
	var close := 0
	for n: Node3D in loose:
		for s: StringName in City.SPAWNS:
			if (was[n] as Vector3).distance_to(City.SPAWNS[s][0]) < 3.2: close += 1; print("   too close to ", s, ": ", n.name)
	check(close == 0, "no loose thing stands on a spawn point")
	# the force field: nothing solid gets out, a touch is remembered, and it opens from the top down
	var f := city.field
	check(get_tree().get_first_node_in_group(&"field") != null, "the field answers to its name")
	for q in [["north", Vector3(60, 14, -100), Vector3(0, 0, -1)], ["east", Vector3(100, 14, 60), Vector3(1, 0, 0)], ["south", Vector3(60, 14, 100), Vector3(0, 0, 1)], ["west", Vector3(-108, 40, 60), Vector3(-1, 0, 0)], ["top", Vector3(20, 80, 60), Vector3(0, 1, 0)], ["sloping top", Vector3(95, 78, 60), Vector3(1, 1, 0)]]:
		var hit := Phys.ray(self, q[1], (q[1] as Vector3) + (q[2] as Vector3).normalized() * 60.0, Layers.FIELD)
		check(not hit.is_empty() and (hit.collider as Node).get_meta(&"surface", &"") == &"field", "the field is solid to the %s" % q[0])
	var ball := RigidBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = SphereShape3D.new(); ball.add_child(cs); ball.mass = 400; ball.collision_layer = Layers.LOOSE; ball.collision_mask = Layers.LOOSE_MASK; ball.continuous_cd = true
	add_child(ball); ball.global_position = Vector3(100, 14, 60); ball.linear_velocity = Vector3(70, 0, 0)
	await ticks(40)
	check(ball.global_position.x < CityLayout.EDGE, "a thrown thing bounces off the field (%.1f m)" % ball.global_position.x)
	for i in 11: f.touch(Vector3(i, 5, CityLayout.EDGE), 1.0)
	check((f.mat.get_shader_parameter(&"touches") as PackedVector4Array).size() == 8, "the field remembers the last eight touches")
	check(CityField.nearest(Vector3(110, 20, 0)).is_equal_approx(Vector3(CityLayout.EDGE, 20, 0)), "the field knows its nearest point")
	f.open(1.0)
	check(Phys.ray(self, Vector3(60, 14, 100), Vector3(60, 14, 160), Layers.FIELD).is_empty(), "once the field is open nothing holds you")
	f.open(0.0)
	check((f.get_node(^"Skin") as VisualInstance3D).sorting_offset < -200.0, "smoke, dust and glass are drawn over the field, which is farther away than any of them")
	check(not Phys.ray(self, Vector3(60, 14, 100), Vector3(60, 14, 160), Layers.FIELD).is_empty(), "and it closes again")
	var rail := CityPlans.rail()
	check(absf(rail.get_point_position(0).x) > CityLayout.EDGE and absf(rail.get_point_position(rail.point_count - 1).x) > CityLayout.EDGE, "the rail goes out past the field at both ends")
