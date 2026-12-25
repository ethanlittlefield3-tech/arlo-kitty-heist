extends TestCase
## The city's real buildings, live.

func run() -> void:
	var y := yard(false)
	Game.arena = y
	var t0 := Time.get_ticks_msec()
	var plans := CityPlans.all()
	var t1 := Time.get_ticks_msec()
	print("plans %d ms" % (t1 - t0))
	var parts := 0
	var houses: Array[Breakable] = []
	for plan in plans:
		var t := Time.get_ticks_usec()
		var b := Breakable.build(plan, y)
		houses.append(b)
		parts += b.count
		var roles := {}
		var loose := 0
		for i in b.count:
			roles[b.role[i]] = int(roles.get(b.role[i], 0)) + 1
		print("  %s: %d parts, %d kinds, %.1f ms, %.0f t, levels %s, roles %s" % [plan.id, b.count, b._mm.size(), (Time.get_ticks_usec() - t) / 1000.0, b.full_kg / 1000.0, b._levels, roles])
	var t2 := Time.get_ticks_msec()
	Wreck.prepare()
	var t3 := Time.get_ticks_msec()
	print("build %d ms, cutting %d ms, %d parts, %d kinds" % [t2 - t1, t3 - t2, parts, Wreck._pieces.size()])
	var most := 0
	var chunky := 0
	for k: WreckPiece in Wreck._pieces.values():
		most = maxi(most, k.n)
		if k.n > 1: chunky += 1
	print("kinds that break up: %d, most chunks in one: %d" % [chunky, most])
	await ticks(120)
	for b in houses:
		print("  %s: strained %d, doubt %d, loose %d" % [b.name, b._strain.size(), b._doubt.size(), Wreck.live.filter(func(d: Debris) -> bool: return d.house == b).size()])
	check(Wreck.live.is_empty(), "the city stands still when nobody touches it")
