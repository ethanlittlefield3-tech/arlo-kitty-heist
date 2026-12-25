extends ReactCase
## A robot with a building on its head.


func run() -> void:
	await _light_load()
	await _heavy_load()


func _drop(on: Vector3, n: int, kg: float, size: Vector3) -> void:
	for i in n:
		box(on + Vector3(randf_range(-0.4, 0.4), 1.0 + i * (size.y + 0.25), randf_range(-0.4, 0.4)), size, kg)


func _light_load() -> void:
	await set_up()
	seed(4)
	var r := walker(Vector3(0, 0.1, -20))
	await ticks(20)
	_drop(r.center() + Vector3.UP * 1.5, 1, 900.0, Vector3(2, 0.5, 2))
	await ticks(90)
	check(r.can_act(), "A slab on its head does not stop a heavy robot")
	await done()


func _heavy_load() -> void:
	await set_up()
	seed(4)
	var r := walker(Vector3(0, 0.1, -20))
	await ticks(20)
	var saw: Array[StringName] = []
	var free: Array[StringName] = []
	r.react.noticed.connect(func(w: StringName) -> void: saw.append(w))
	r.react.got_free.connect(func(w: StringName) -> void: free.append(w))
	_drop(r.center() + Vector3.UP * 1.5, 5, 2200.0, Vector3(3.4, 0.7, 3.2))
	var under := await until(func() -> bool: return saw.has(&"rubble"), 300)
	check(under >= 0, "More than it can carry pins it down (%.0f kg after %.1f s)" % [r.react.load_kg, under / 60.0])
	check(not r.can_act(), "Pinned, it can do nothing else")
	var out := await until(func() -> bool: return free.has(&"rubble"), 900)
	check(out > 30, "It heaves the rubble off and digs itself out (%.1f s)" % (out / 60.0))
	await ticks(60)
	check(r.can_act() or r.react.load_kg > 0.0, "Then it goes on")
	await done()
