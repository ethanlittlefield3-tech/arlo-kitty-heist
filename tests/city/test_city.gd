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
	CityThings.place(city); city._cars()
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
