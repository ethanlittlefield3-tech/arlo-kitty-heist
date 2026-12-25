extends HandsCase
## Free play: what the panel offers, where it comes down, and what the bent rules do.

func run() -> void:
	await start()
	FreePlay.bent = {}
	var f := FreePlay.new()
	f.exo = exo
	add_child(f)
	f.start(&"")
	await ticks(5)
	var ids := {}
	for g in FreePlay.groups():
		for it: Dictionary in g.items:
			check(not ids.has(it.id), "%s is on the panel once" % it.title)
			ids[it.id] = true
			check(str(it.title).split(" ").size() <= 3, "%s is three words at most" % it.title)
	aim_at(Vector3(0, 0, -22))
	await ticks(3)
	for what: StringName in [&"cars", &"barrels", &"ball", &"container", &"wall"]:
		var before := f.toys.size()
		f.drop(what)
		await ticks(120)
		var near := INF
		var far := 0.0
		for i in range(before, f.toys.size()):
			var b: Variant = f.toys[i]
			if is_instance_valid(b) and b is RigidBody3D:
				var d := exo.global_position.distance_to((b as Node3D).global_position)
				near = minf(near, d)
				far = maxf(far, d)
		check(f.toys.size() > before and (what == &"wall" or (near > 5.0 and far < 60.0)), "%s come down in front of you, not on you (%.0f to %.0f m)" % [FreePlay.TOYS[what], near, far])
	var r := f.call_in(&"landlord") if false else f.call_in(&"bulwark")
	await ticks(3)
	check(Game.robots().size() == 1 and r.global_position.distance_to(exo.global_position) > 8.0, "A robot comes in where you look, at a distance")
	f.clear()
	await ticks(3)
	check(Game.robots().is_empty(), "And the block can be cleared of them")

	f._on_pick(&"no_harm", true)
	check(exo.no_harm, "Nothing hurts while that is switched on")
	f._on_pick(&"no_harm", false)
	check(not exo.no_harm, "And it does again afterwards")
	f._on_pick(&"thrust", true)
	exo.charges = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(exo.charges >= 3.0, "Endless thrust fills up at once")
	f._on_pick(&"thrust", false)
	var g0: float = PhysicsServer3D.area_get_param(exo.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	var up := await _jump()
	f._on_pick(&"light", true)
	var light := await _jump()
	check(light > up * 1.6, "In light gravity a jump goes much higher (%.1f m, before %.1f m)" % [light, up])
	f._on_pick(&"light", false)
	check(is_equal_approx(PhysicsServer3D.area_get_param(exo.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY), g0), "And everything weighs the same again when it is off")
	f._on_pick(&"light", true)
	f.queue_free()
	await ticks(2)
	check(is_equal_approx(PhysicsServer3D.area_get_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY), g0), "Leaving free play gives the world its weight back")
	FreePlay.bent = {}

func _jump() -> float:
	await until_still()
	var from := exo.global_position.y
	var top := from
	down(&"jump")
	for i in 150:
		await get_tree().physics_frame
		top = maxf(top, exo.global_position.y)
	up(&"jump")
	await ticks(4)                    # a button has to be seen let go before it counts again
	return top - from

func until_still() -> void:
	for i in 240:
		if exo.on_foot:
			return
		await get_tree().physics_frame
