extends ExoCase
## Not a test: measures how the exo answers and prints the numbers.
##   tools/godot/godot --headless --path . --fixed-fps 60 res://tests/exo/feel.tscn

func _ready() -> void:
	await run()
	get_tree().quit()

func say(what: String, value: String) -> void:
	print("FEEL  %-52s %s" % [what, value])

func until(f: Callable, most := 600) -> int:
	for i in most:
		await ticks(1)
		if f.call():
			return i + 1
	return -1

func secs(n: int) -> String:
	return "%.3f s (%d ticks)" % [n / 60.0, n]

func run() -> void:
	var run_speed: float = 9.5

	await start()
	run_speed = exo.tune.run
	want.move = Vector2(0, 1)
	say("key to 90% of run speed", secs(await until(func() -> bool: return flat_speed() >= run_speed * 0.9)))
	await ticks(60)
	want.move = Vector2.ZERO
	var from := exo.global_position
	say("let go to standing still", secs(await until(func() -> bool: return flat_speed() < 0.3)))
	say("  metres it takes", "%.2f" % exo.global_position.distance_to(from))
	want.move = Vector2(0, 1)
	await ticks(60)
	want.move = Vector2(0, -1)
	say("forward to 90% of the way back", secs(await until(func() -> bool: return exo.velocity.z >= run_speed * 0.9)))
	want.move = Vector2(1, 0)
	await ticks(60)
	want.move = Vector2(0, 1)
	say("strafe right to 90% forward", secs(await until(func() -> bool: return -exo.velocity.z >= run_speed * 0.9)))

	await start()
	var eye_was := exo.eye.eye_now()
	var cam_was := exo.cam.global_position
	want.move = Vector2(0, 1)
	var moved := -1
	var drawn := -1
	for i in 12:
		await get_tree().process_frame
		if moved < 0 and exo.eye.eye_now().distance_to(eye_was) > 0.001:
			moved = i
		if drawn < 0 and absf(exo.cam.global_position.z - cam_was.z) > 0.004:
			drawn = i
	say("frames from key to the suit moving / to the picture", "%d / %d" % [moved, drawn])

	await start()
	want.jump = true
	var top := 0.0
	var t_top := 0
	var t := 0
	while true:
		await ticks(1)
		t += 1
		if exo.global_position.y > top:
			top = exo.global_position.y
			t_top = t
		if t > 10 and exo.on_foot or t > 300:
			break
	want.jump = false
	say("jump, button held: height / up / whole", "%.2f m / %.2f s / %.2f s" % [top, t_top / 60.0, t / 60.0])
	await start()
	await tap(&"jump", 2)
	top = 0.0
	t = 0
	while true:
		await ticks(1)
		t += 1
		top = maxf(top, exo.global_position.y)
		if t > 10 and exo.on_foot or t > 300:
			break
	say("jump, a tap: height / whole", "%.2f m / %.2f s" % [top, t / 60.0])
	await start()
	want.jump = true
	await ticks(16)
	want.jump = false
	await ticks(2)
	want.jump = true
	top = 0.0
	t = 0
	while true:
		await ticks(1)
		t += 1
		top = maxf(top, exo.global_position.y)
		if t > 10 and exo.on_foot or t > 400:
			break
	want.jump = false
	say("double jump: height / whole", "%.2f m / %.2f s" % [top, t / 60.0])

	await start()
	want.move = Vector2(0, 1)
	await ticks(60)
	from = exo.global_position
	await tap(&"thrust", 2)
	var fast := 0.0
	var t90 := -1
	for i in 60:
		await ticks(1)
		fast = maxf(fast, flat_speed())
		if t90 < 0 and flat_speed() > 20.0:
			t90 = i
		if i == 27:
			say("thrust from a run: metres in half a second", "%.1f" % exo.global_position.distance_to(from))
	say("  top speed / back at a run after", "%.1f m/s / %.2f s" % [fast, 0.0])
	await start()
	want.move = Vector2(0, 1)
	await ticks(60)
	await tap(&"thrust", 2)
	await ticks(9)
	say("thrust: back to within 10% of a run after", secs(await until(func() -> bool: return flat_speed() < run_speed * 1.1)))

	# The grapple: time to a wall 35 m off and 15 m up, and what a swing keeps.
	await start()
	box(Vector3(0, 15, -38), Vector3(12, 30, 4))
	await ticks(2)
	look_to(Vector3(0, 15, -36))
	want.grapple = true
	say("grapple: button to bite, 38 m off", secs(await until(func() -> bool: return exo.grapple.holding())))
	say("  bite to arrived", secs(await until(func() -> bool: return exo.grapple.hanging)))
	want.grapple = false

	await start()
	box(Vector3(0, 41, -14), Vector3(4, 2, 4))
	await ticks(2)
	exo.global_position = Vector3(0, 26, 8)
	exo.velocity = Vector3(0, 0, -14)
	await ticks(1)
	look_to(Vector3(0, 40, -14))
	want.grapple = true
	await until(func() -> bool: return exo.grapple.holding(), 60)
	exo.eye.pitch = -0.35
	exo.eye.yaw = 0.0
	var energy := energy_now()
	await ticks(14)
	energy = energy_now()
	var low := 0.0
	var worst := energy
	var last := 0.0
	for i in 200:
		await ticks(1)
		low = maxf(low, exo.velocity.length())
		last = energy_now()
		if exo.velocity.z > 0.0 or exo.velocity.y > 0.0 and exo.velocity.length() < 3.0:
			say("  one swing took", secs(i))
			break
	say("swing: top speed / energy kept over one swing", "%.1f m/s / %.0f%%" % [low, 100.0 * last / energy])
	want.grapple = false

	await start()
	var d := target(Vector3(0, 1.5, -3.6))
	want.pile = true
	await ticks(2)
	want.pile = false
	say("jab: button to blow", secs(2 + await until(func() -> bool: return d.hits.size() > 0)))
	var n := 0
	for i in 10:
		await tap(&"pile", 2)
		await ticks(4)
	say("jabs in the next second, button mashed", str(d.hits.size() - 1))
	await start()
	d = target(Vector3(0, 1.5, -3.6))
	want.pile = true
	say("ram: button to fully cocked", secs(await until(func() -> bool: return exo.pile.level >= 1.0)))
	want.pile = false
	say("  let go to blow", secs(await until(func() -> bool: return d.hits.size() > 0)))
	say("  and ready again after", secs(await until(func() -> bool: return exo.pile.state == PileDriver.State.READY)))
	await start()
	want.plate = true
	say("plate: button to up", secs(await until(func() -> bool: return exo.plate.open >= 1.0)))
	want.plate = false

	# Mouse to picture: the eye is turned in the frame the mouse moved in.
	await start()
	exo.brain = Callable()
	exo.input_on = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var b := exo.cam.global_basis
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(120, 0)
	e.relative = Vector2(120, 0)
	exo.eye._unhandled_input(e)
	var frames := 0
	while exo.cam.global_basis.z.angle_to(b.z) < 0.05 and frames < 10:
		await get_tree().process_frame
		frames += 1
	say("frames from mouse to the turned picture", str(frames))

func look_to(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))

func energy_now() -> float:
	return 0.5 * exo.velocity.length_squared() + exo.tune.gravity * exo.global_position.y
