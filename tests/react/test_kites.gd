extends ReactCase
## The Kites, and what runs along their cable: fire, water, current.

var k: Kites


func run() -> void:
	await fire_climbs_along_the_cable()
	await fire_stops_where_the_cable_is_cut()
	await water_keeps_the_cable_cold()
	await they_take_the_fire_along_from_the_street()


func kites(at := Vector3(0, 12, -22)) -> void:
	await set_up()
	k = await flyer(&"kites", at) as Kites
	k.peaceful = true
	await ticks(60)


func react() -> KitesReact:
	return k.react as KitesReact


func fire_climbs_along_the_cable() -> void:
	await kites()
	var hull := 0.0
	for q in k.living():
		hull += q.hp
	react().light(k.kites[6])
	check(react()._lit.size() == 1, "One kite burns")
	await ticks(60)
	check(react()._lit.has(k.kites[5]) and not react()._lit.has(k.kites[3]), "A second later the next one does, and not yet the fourth")
	var seen := {}
	for i in 420:
		for q: Variant in react()._lit:
			seen[q] = true
		await ticks(1)
	check(seen.size() == 7, "The fire runs along the cable through all seven (%d)" % seen.size())
	check(react()._lit.is_empty() and react().fire <= 0.0, "And goes out behind itself")
	var left := 0.0
	for q in k.living():
		left += q.hp
	check(hull - left > 50.0 and hull - left < 140.0, "It costs the whole swarm about a third (%.0f of %.0f)" % [hull - left, hull])
	await done()


func fire_stops_where_the_cable_is_cut() -> void:
	await kites()
	k.cables[3].cut()
	k.cables[3] = null
	react().light(k.kites[6])
	var seen := {}
	for i in 360:
		for q: Variant in react()._lit:
			seen[q] = true
		await ticks(1)
	check(seen.size() == 3, "Where the cable is cut the fire stops (%d burnt)" % seen.size())
	await done()


func water_keeps_the_cable_cold() -> void:
	await kites()
	react().light(k.kites[2])
	await ticks(5)
	react().soak()
	await ticks(2)
	check(react()._lit.is_empty() and react().fire <= 0.0, "Water puts out what burns on them")
	k._heat_to = 1.0
	var hot := 0.0
	for i in 300:
		k._heat_to = 1.0
		await ticks(1)
		hot = maxf(hot, k._heat)
	check(hot < 0.1, "A wet cable does not get hot (%.2f)" % hot)
	for i in 300:
		k._heat_to = 1.0
		await ticks(1)
	check(k._heat > 0.8, "A dry one does again (%.2f)" % k._heat)
	await done()


func they_take_the_fire_along_from_the_street() -> void:
	await kites()
	var f := FirePatch.start(Vector3(30, 0.1, -22), 2.4, 20.0, exo)
	await ticks(30)
	check(react()._lit.is_empty(), "High up a fire on the street does not get at them")
	var q := k.living()[3]
	q.global_position = Vector3(30, 1.2, -22)
	q.linear_velocity = Vector3.ZERO
	var on := await until(func() -> bool: return react()._lit.has(q), 12)
	check(on >= 0, "A kite that goes through burning fuel takes the fire along")
	f.queue_free()
	await done()
