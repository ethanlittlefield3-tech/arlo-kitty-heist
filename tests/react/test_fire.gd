extends ReactCase
## Fire and water: from cars to robots, from robots to robots, from robots to cars.


func run() -> void:
	await _from_a_car()
	await _it_spreads()
	await _water()
	await _flames_are_seen()


func _from_a_car() -> void:
	await set_up()
	Game.arena = y
	var r := walker(Vector3(0, 0.1, -20))
	var c := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(4.6, 0.05, -20)))
	y.add_child(c)
	await ticks(20)
	check(r.react.fire <= 0.0, "A parked car sets nobody on fire")
	c._burn(1.6, exo)
	var on := await until(func() -> bool: return r.react.fire > 0.0, 60)
	check(on >= 0, "A burning car beside a robot sets it on fire")
	var before := r.hull
	await ticks(30)
	check(r.hull < before - 2.0 and r.hull > before - 6.0, "Fire eats its hull (%.0f in half a second)" % (before - r.hull))
	check(r.react.aim_off > 0.1, "And it aims badly while it burns")
	await until(func() -> bool: return c.state == BigCar.BURNT, 120)
	check(r.hull < before - 60.0, "The car blows up beside it (%.0f)" % (before - r.hull))
	var out := await until(func() -> bool: return r.react.fire <= 0.0, 900)
	check(out > 0, "It burns out by itself (%.1f s later)" % (out / 60.0))
	await done()


func _it_spreads() -> void:
	await set_up()
	Game.arena = y
	var a := walker(Vector3(-2.5, 0.1, -20))
	var b := walker(Vector3(3.0, 0.1, -20))
	var c := BigCar.park(&"sedan", Transform3D(Basis.IDENTITY, Vector3(6.4, 0.05, -18)))
	y.add_child(c)
	await ticks(20)
	a.react.burn(6.0, exo)
	var on := await until(func() -> bool: return b.react.fire > 0.0, 60)
	check(on >= 0, "A robot that burns sets the one beside it on fire")
	var car := await until(func() -> bool: return c.state != BigCar.FINE, 400)
	check(car > 30, "And a car it stands beside, after a while (%.1f s)" % (car / 60.0))
	a.hull = 3.0
	a.react.burn(6.0, exo)
	var fell := [null]
	a.died.connect(func(h: Hit) -> void: fell[0] = h)
	await until(func() -> bool: return a.dead, 120)
	check(a.dead and fell[0].by == exo and a.get_meta(&"way") == &"fire", "Who lit it gets the credit")
	await done()


func _water() -> void:
	await set_up()
	var r := walker(Vector3(0, 0.1, -20))
	await ticks(10)
	r.react.burn(6.0)
	await ticks(5)
	r.core.douse()
	check(r.react.fire <= 0.0, "Water puts a robot out")
	r.react.burn(6.0)
	check(r.react.fire <= 0.0 and r.react.wet > 5.0, "A wet one does not catch fire again")
	await done()


func _flames_are_seen() -> void:
	await set_up()
	var r := walker(Vector3(0, 0.1, -20))
	await ticks(10)
	r.react.burn(6.0)
	var on := r.react._flames
	check(on.size() >= 2, "On a robot this big it burns in more than one place (%d)" % on.size())
	var hidden := 0
	var places := {}
	for i in 60:
		for f in on:
			var box: AABB = f[2]
			var l: Vector3 = (f[0].offset - box.get_center()) / (box.size * 0.5)
			if maxf(absf(l.x), maxf(l.y, absf(l.z))) < 0.9:
				hidden += 1
			places[f[0].offset.snappedf(0.2)] = true
		await ticks(1)
	check(hidden == 0, "Every flame comes out of its outside, none stays inside its body")
	check(places.size() > 8, "And always somewhere else (%d places in a second)" % places.size())
	var loops := on.map(func(f: Array) -> Object: return f[0])
	r.react.soak()
	check(r.react._flames.is_empty() and loops.all(func(l: Object) -> bool: return l.over), "Water puts all of them out")
	await done()
