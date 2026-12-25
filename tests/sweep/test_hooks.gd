extends ReactCase
## A robot knows every cable on it, also when one of them goes; and it throws parked cars.

func run() -> void:
	await one_hook_less()
	await a_real_car()


func one_hook_less() -> void:
	await set_up()
	Game.arena = y
	var r := walker(Vector3(0, 0.1, -12))
	await ticks(5)
	var freed: Array[StringName] = []
	r.react.got_free.connect(func(what: StringName) -> void: freed.append(what))
	# What gadgets/tether.gd:271 and gadgets/haul.gd:72 say when they take hold of the same part.
	GadgetKit.tell(r.core, exo, &"tether", true)
	GadgetKit.tell(r.core, exo, &"grapple", true)
	await ticks(3)
	check(r.react._held_by().has(&"cable"), "A cable and the hook on its body: it knows of the cable")
	# gadgets/haul.gd:405: the hook lets go. The cable is still on.
	GadgetKit.tell(r.core, exo, &"grapple", false)
	await ticks(3)
	check(r.react._held_by().has(&"cable"), "The hook lets go and the cable stays: it still knows of the cable")
	# Two cables on the same part, one of them goes (gadgets/tether.gd:462).
	freed.clear()
	GadgetKit.tell(r.core, exo, &"tether", true)
	GadgetKit.tell(r.core, exo, &"tether", true)
	await ticks(3)
	GadgetKit.tell(r.core, exo, &"tether", false)
	await ticks(3)
	check(r.react._held_by().has(&"cable"), "One of two cables on a part goes: it still knows of the other")
	await done()


func a_real_car() -> void:
	for kind: String in ["box", "real", "real, its meta `stay` taken off"]:
		var real := kind != "box"
		await set_up()
		Game.arena = y
		var r := walker(Vector3(0, 0.1, -34), 9000.0, Vector3(0, 0, 0))
		r.react.lifts = 2500.0
		r.react.throw_from = 10.0
		r.react._throw_wait = 0.2
		r.set_target(exo)
		var c: RigidBody3D
		if real:
			c = BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(9, 0.0, -34)))
			y.add_child(c)
			if kind != "real":
				c.remove_meta(&"stay")
		else:
			c = car(Vector3(9, 0.5, -34))
		await ticks(5)
		var began := await until(func() -> bool: return r.react.throws.busy(), 400)
		var thrown := await until(func() -> bool: return r.react.throws.count > 0, 400) if began >= 0 else -1
		if kind == "real":
			check(began >= 0 and thrown >= 0, "It takes the parked car and throws it (began %d, thrown %d)" % [began, thrown])
		elif real:
			check(began >= 0 and thrown >= 0, "The same car without the meta `stay`: it takes it and throws it (began %d, thrown %d)" % [began, thrown])
		else:
			check(began >= 0 and thrown >= 0, "It takes the test's box car and throws it (began %d, thrown %d)" % [began, thrown])
		await done()
