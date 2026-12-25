extends ReactCase
## Openings: a robot that is busy with a gadget, with fire or with the player on its head cannot
## guard itself, and one heavy blow goes through.

var r: ReactWalker


func run() -> void:
	await nothing_on_it()
	await a_cable()
	await a_fork(1.0, "on it")
	await a_fork(-1.0, "on its back, and turns after it")
	await fire()
	await his_own_weight()


func fresh(kg := 5000.0) -> void:
	await set_up()
	r = walker(Vector3(0, 0.1, -16), kg)
	await ticks(20)


func nothing_on_it() -> void:
	await fresh()
	var open := false
	for i in 120:
		open = open or r.is_open()
		await ticks(1)
	check(not open, "A robot with nothing on it stays closed")
	await done()


func a_cable() -> void:
	await fresh()
	post(Vector3(12, 5, -16), Vector3(3, 10, 3))
	await ticks(3)
	await link(r.center() + Vector3(0, 0, 1.0), Vector3(10.4, 4, -15.0))
	r.react.heaves = 99
	var on := await until(func() -> bool: return r.is_open(), 240)
	check(on >= 0 and r.open_why == &"tied", "The first pull of a cable throws it out of step (after %.1f s)" % (on / 60.0))
	r._use_opening()
	var again := await until(func() -> bool: return r.is_open(), 480)
	check(again > 60 * 2.5, "One heavy blow uses that up, and the next one takes a while (%.1f s)" % (again / 60.0))
	check(r.is_open() and r.open_why == &"tied" and r.react.with == &"cable", "It comes while it gathers itself against the cable")
	await done()


func a_fork(faces: float, where: String) -> void:
	await fresh()
	r.core.global_basis = Basis(Vector3.UP, PI if faces > 0.0 else 0.0)
	r.core.reset_physics_interpolation()
	await ticks(3)
	look(r.center() + Vector3(0, 0.3, 1.0))
	await tap(&"resonator")
	var on := await until(func() -> bool: return r.is_open(), 300)
	check(on >= 0 and r.open_why == &"jam", "While it reaches for a fork %s, it stands open (after %.1f s)" % [where, on / 60.0])
	await done()


func fire() -> void:
	await fresh()
	r.react.burn(5.0, exo)
	check(r.is_open() and r.open_why == &"blind", "In the moment it catches fire it sees nothing else")
	await ticks(100)
	check(not r.is_open(), "Then it has its wits back, burning or not")
	await done()


func his_own_weight() -> void:
	await fresh()
	r.react.bumped(exo, r.core, Vector3(0, 0, -16.0), r.center() + Vector3(0, 0, 1.2), Vector3(0, 0, -1))
	check(not r.is_open(), "Five tons do not care who runs into them")
	await ticks(60)
	r.react.bumped(exo, r.core, Vector3.DOWN * 16.0, r.center() + Vector3(0, 1.2, 0), Vector3.DOWN)
	check(r.is_open(), "Both feet on its head are another matter (%s)" % r.open_why)
	await done()
	await fresh(1200.0)
	r.react.bumped(exo, r.core, Vector3(0, 0, -16.0), r.center() + Vector3(0, 0, 1.2), Vector3(0, 0, -1))
	check(r.is_open(), "A ton stands open when he runs into it at full thrust")
	await done()
