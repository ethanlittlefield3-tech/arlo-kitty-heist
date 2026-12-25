extends GadgetReal
## Every gadget on the biggest robot there is: the Landlord, on its real legs.

var r: Landlord


func run() -> void:
	await _legs_tied()
	await _line_across()
	await _fork_on_a_column()
	await _puck_on_the_deck()
	await all_done()


## The exo in the street before it, the boss walking at it.
func _boss(at := Vector3(0, 0, -34)) -> void:
	await start(Vector3(0, 0, 0))
	exo.set(&"no_harm", true)
	r = Game.spawn(&"landlord", at) as Landlord
	r._rest = 9999.0             # it only walks: what is asked here is what the gadgets do to it
	r.set_target(exo)
	await ticks(30)


func _part(called: StringName) -> Vector3:
	var p := r.part(called)
	return p.global_transform * p.center_of_mass


## The cable round its legs.
func _legs_tied() -> void:
	await _boss()
	look(_part(&"shin_0"))
	await click(&"tether")
	await ticks(4)
	look(_part(&"shin_1"))
	await click(&"tether")
	var t := 0
	while belt.tether.links.is_empty() and t < 40:
		await ticks(1)
		t += 1
	check(belt.tether.links.size() == 1, "A cable goes from one of its legs to another")
	t = 0
	while r.act != Landlord.Do.KNEEL and t < 600:
		exo.global_position = Vector3(0, 0.05, 6)
		await ticks(1)
		t += 1
	check(r.act == Landlord.Do.KNEEL, "and it goes down on its knees over it (%.1f s)" % (t / 60.0))
	await ticks(60)
	check(belt.tether.links.is_empty(), "The cable does not outlast the fall: next time it has to be tied again")


## A line between two pillars, right where it wants to walk.
func _line_across() -> void:
	await _boss(Vector3(0, 0, -40))
	for x: float in [-14.0, 14.0]:
		var s := StaticBody3D.new()
		s.collision_layer = Layers.WORLD
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.6, 14.0, 1.6)
		c.shape = b
		s.add_child(c)
		s.position = Vector3(x, 7.0, -22.0)
		place.add_child(s)
	await ticks(5)
	for x: float in [-14.0, 14.0]:
		look(Vector3(x, 3.6, -22.0))
		await click(&"tether")
		await ticks(4)
	await ticks(20)
	check(belt.tether.links.size() == 1, "A line is tight across its way")
	var t := 0
	while r.act != Landlord.Do.KNEEL and t < 900:
		await ticks(1)
		t += 1
	check(r.act == Landlord.Do.KNEEL, "It walks into it and goes down (%.1f s)" % (t / 60.0))


## A fork on one of the columns under its house.
func _fork_on_a_column() -> void:
	await _boss()
	var s := r.supports[0]
	var out := [false]
	r.support_out.connect(func(_w: int, _l: int) -> void: out[0] = true)
	r.set_target(null)
	r._want = Vector3.ZERO
	# From down here the deck hides them, but not from the end of the street.
	exo.global_position = (r.core.global_position + r.core.global_basis * Vector3(-14, 0, -38)) * Vector3(1, 0, 1)
	await ticks(10)
	look(s.global_transform * s.center_of_mass)
	await click(&"resonator")
	var t := 0
	while not out[0] and t < 420:
		await ticks(1)
		t += 1
	check(out[0], "A fork works a column of its house loose (%.1f s, %.2f of the way)" % [t / 60.0, s.slid if is_instance_valid(s) else 1.0])


## A puck on its deck pulls at all four of them.
func _puck_on_the_deck() -> void:
	await _boss()
	r.set_target(null)
	r._want = Vector3.ZERO
	var had := r.supports.size()
	await ticks(20)
	look(_part(&"heart"))
	await click(&"puck")
	var most := 0.0
	for i in 420:
		await ticks(1)
		for s in r.supports:
			if is_instance_valid(s):
				most = maxf(most, s.slid)
	check(is_instance_valid(r) and not r.dead, "A puck does not kill the boss")
	check(most > 0.3, "but it works at its columns (%.2f of the way, %d of %d left)" % [most, r.supports.filter(func(s: Variant) -> bool: return is_instance_valid(s) and not s.loose).size(), had])
