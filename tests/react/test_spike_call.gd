extends GadgetReal
## The palm calls planted rail spikes back, and throws them.


func run() -> void:
	await _back()
	await _thrown()


func _walker(at: Vector3, kg := 8000.0) -> ReactWalker:
	var r := ReactWalker.new()
	r.kg = kg
	r.position = at
	place.add_child(r)
	return r


func _spike(on: Node3D, at: Vector3, way: Vector3) -> RailSpike:
	var s := RailSpike.new()
	s.exo = exo
	s.plant(on, at, way)
	exo.pile.spikes.append(s)
	return s


func _back() -> void:
	await start()
	var far := _walker(Vector3(0, 0.1, -26))
	var near := _walker(Vector3(0.6, 0.1, -13))
	await ticks(20)
	_spike(far.core, far.center() + Vector3(0, 0, 1.2), Vector3.FORWARD)
	look(far.center() + Vector3(0, 0.4, 1.2))
	var was := [far.hull, near.hull]
	press(&"guard")
	var called := await until(func() -> bool: return belt.palm.spikes.flying() > 0, 90)
	check(called > 10, "With nothing else to catch the open palm calls a spike back (%.1f s)" % (called / 60.0))
	await ticks(2)
	check(far.hull < was[0] - 10.0, "It tears out of the robot it stood in")
	var here := await until(func() -> bool: return belt.palm.held.size() > 0, 90)
	check(here >= 0, "And comes to the hand")
	check(near.hull < was[1] - 20.0, "Straight through the robot in its way (%.0f)" % (was[1] - near.hull))
	check(exo.pile.spikes.is_empty(), "It is no longer in the robot")
	await ticks(20)
	check(not belt.palm.held.is_empty(), "It hangs on the ring with the rest")
	await all_done()


func _thrown() -> void:
	await start()
	var r := _walker(Vector3(0, 0.1, -24))
	await ticks(20)
	_spike(r.core, r.center() + Vector3(0, 0, 1.2), Vector3.FORWARD)
	look(r.center() + Vector3(0, 0.2, 1.2))
	press(&"guard")
	await until(func() -> bool: return belt.palm.held.size() > 0, 150)
	await ticks(15)
	var was := r.hull
	look(r.center())
	press(&"guard", false)
	var set_in := await until(func() -> bool: return exo.pile.spikes.size() > 0, 120)
	check(set_in >= 0, "Thrown, it stands in the robot it hits")
	check(r.hull < was - 10.0, "And hurts it (%.0f)" % (was - r.hull))
	check(exo.pile.spikes.size() == 1 and exo.pile.spikes[0].set_in, "There it waits for the hammer")
	await all_done()


func until(yes: Callable, most: int) -> int:
	for i in most:
		if yes.call():
			return i
		await ticks(1)
	return -1
