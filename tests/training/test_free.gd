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
	check(f.toys.all(func(b: Variant) -> bool: return not is_instance_valid(b) or not b is BigCar or b.state == BigCar.FINE), "The cars come down whole: none of them burns")
	var r := f.call_in(&"bulwark")
	await ticks(3)
	check(Game.robots().size() == 1 and r.global_position.distance_to(exo.global_position) > 8.0, "A robot comes in where you look, at a distance")
	f.clear()
	await ticks(3)
	check(Game.robots().is_empty(), "And the block can be cleared of them")
	var big := f.call_in(&"landlord")
	await ticks(20)
	check(f.call_in(&"landlord") == big and Game.robots().size() == 1, "There is one Landlord at a time")
	f._on_pick(&"asleep", true)
	await ticks(20)
	check(float(big.get(&"stun_left")) > 0.0, "Robots stand still while they are asleep")
	f._on_pick(&"asleep", false)
	await ticks(90)
	check(float(big.get(&"stun_left")) <= 0.0, "And wake up when that is switched off")
	f.clear()
	await ticks(3)
	var line := Curve3D.new()
	line.add_point(Vector3(-160, 0, 60))
	line.add_point(Vector3(160, 0, 60))
	var train := BigTrain.new()
	train.line = line
	train.auto = false
	add_child(train)
	await ticks(60)
	check(not train.running, "No train comes by itself here")
	f.drop(&"train")
	for i in 300:
		if train.running:
			break
		await get_tree().physics_frame
	check(train.running, "The train comes when it is called")
	train.queue_free()
	await _panel(f)

	f._on_pick(&"no_harm", true)
	check(exo.no_harm, "Nothing hurts while that is switched on")
	f._on_pick(&"no_harm", false)
	check(not exo.no_harm, "And it does again afterwards")
	f._on_pick(&"thrust", true)
	exo.charges = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(exo.charges >= 3.0, "Endless dashes: they fill up at once")
	f._on_pick(&"thrust", false)
	Game.headless = false             # time only bends where there is a picture
	f._on_pick(&"slow", true)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Engine.time_scale < 0.6, "Slow time slows the whole block down")
	f._on_pick(&"slow", false)
	var since := Time.get_ticks_msec()
	while Engine.time_scale < 1.0 and Time.get_ticks_msec() - since < 2000:
		await get_tree().process_frame
	check(is_equal_approx(Engine.time_scale, 1.0), "And time runs again as soon as it is off")
	Game.headless = true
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

## The real panel: every line on the screen, and what a pick does.
func _panel(f: FreePlay) -> void:
	for every: bool in [false, true]:
		Menu.sandbox(FreePlay.groups(every))
		await get_tree().process_frame
		var low := 0.0
		var right := 0.0
		for i in Menu.page.items.size():
			low = maxf(low, Menu.page._line_y(i) + Menu.page.items[i].high() * 0.5)
			right = maxf(right, Menu.page._line_x(i) + Look.width(Menu.page.items[i].text, 32, true))
		check(low < 1040.0 and right < 1000.0, "With %s the whole list is on the screen (down to %.0f of 1080, %.0f of 1920 wide)" % ["all eight robots" if every else "the robots there are now", low, right])
		var at: int = Menu.page.at
		Menu.page.turn(1)
		check(Menu.page._line_x(Menu.page.at) > Menu.page._line_x(at), "Right goes to the column beside it")
		Menu.page.turn(-1)
		check(is_equal_approx(Menu.page._line_x(Menu.page.at), Menu.page._line_x(at)), "And left goes back")
		Menu.close()
	var go := func() -> void: get_tree().paused = false      # as the game does it
	Menu.resume.connect(go)
	f.panel()
	await get_tree().process_frame
	check(get_tree().paused and Menu.is_open(), "The block holds still while the panel is open")
	_pick("Nothing hurts")
	check(exo.no_harm and Menu.is_open(), "A switch works at once and leaves the panel open")
	_pick("Nothing hurts")
	check(not exo.no_harm, "Picked again it is off")
	var before := f.toys.size()
	_pick("Iron ball")
	await ticks(5)
	check(not get_tree().paused and not Menu.is_open() and f.toys.size() == before + 1, "A thing comes down at once and you play on")
	Menu.resume.disconnect(go)

func _pick(title: String) -> void:
	for i in Menu.page.items.size():
		if Menu.page.items[i].text == title:
			Menu.page.at = i
	Menu.page.press()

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
