extends ReactCase
## Current: along cables, between wet robots, out of the force field.


func run() -> void:
	await _along_a_cable()
	await _between_wet_ones()
	await _the_field()


func _along_a_cable() -> void:
	await set_up()
	Game.arena = y
	var a := walker(Vector3(-7, 0.1, -20))
	var b := walker(Vector3(7, 0.1, -20))
	var far := walker(Vector3(24, 0.1, -20))
	await ticks(20)
	await link(a.center(), b.center())
	check(belt.tether.links.size() == 1, "Two robots on one cable")
	var was := [a.hull, b.hull, far.hull]
	var n := Elements.shock(a, 60.0, exo)
	check(n == 2 and a.hull < was[0] and b.hull < was[1], "Current in one goes along the cable into the other")
	check(is_equal_approx(far.hull, was[2]), "One that is not tied to them and dry gets nothing")
	check(a.stun_left > 0.3 and b.stun_left > 0.3, "Both are stunned by it")
	check(was[1] - b.hull < was[0] - a.hull, "Each step takes some of it away")
	await done()


func _between_wet_ones() -> void:
	await set_up()
	Game.arena = y
	var all: Array[ReactWalker] = []
	for i in 3:
		all.append(walker(Vector3(-9 + i * 9, 0.1, -20)))
	await ticks(20)
	check(Elements.shock(all[0], 60.0) == 1, "Dry, it stays in the one it hits")
	for r in all:
		r.douse()
	check(Elements.shock(all[0], 60.0) == 3, "Wet, it jumps from one to the next")
	await done()


func _the_field() -> void:
	await set_up()
	Game.arena = y
	var f := post(Vector3(0, 10, -34), Vector3(60, 20, 1))
	f.collision_layer = Layers.FIELD
	f.add_to_group(&"field")
	var r := walker(Vector3(0, 0.1, -20))
	await ticks(20)
	var before := r.hull
	r.hauled(true)
	r.core.push(Vector3(0, 0.3, -1) * r.mass_total * 12.0)
	var hit := await until(func() -> bool: return r.hull < before - 20.0, 180)
	check(hit >= 0, "A robot thrown into the force field gets the current (%.0f points)" % (before - r.hull))
	await done()
