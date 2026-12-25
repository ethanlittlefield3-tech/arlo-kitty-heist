extends TestCase
## A roof is no hiding place from the Landlord.


func run() -> void:
	var y := yard()
	await ticks(2)
	var plan := CityPlans.get_plan(&"garage")
	plan.xf = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var b := Breakable.build(plan, self)
	await ticks(5)
	var roof := plan.bounds.end.y
	y.exo.global_position = Vector3(0, roof + 1.0, 0)
	var r: Landlord = Game.spawn(&"landlord", Vector3(0, 0, -(plan.bounds.size.z * 0.5 + 22.0)))
	r._rest = 0.5
	var saw := {}
	r.acted.connect(func(w: StringName) -> void: saw[w] = true)
	var t := 0
	while t < 60 * 40 and b.stands_kg > b.full_kg * 0.93:
		y.exo.global_position = Vector3(0, roof + 1.0, 0)
		await ticks(1)
		t += 1
	check(saw.has(&"volley"), "It fires at somebody on a roof beside it")
	check(b.stands_kg <= b.full_kg * 0.93, "It walks into the house they stand on and breaks it (%.0f s, %.0f%% stands)" % [t / 60.0, b.stands_kg / b.full_kg * 100.0])
	check(r.house.live.stands_kg > r.house.live.full_kg * 0.6, "and its own house mostly lives through that (%.0f%%)" % (r.house.live.stands_kg / r.house.live.full_kg * 100.0))
