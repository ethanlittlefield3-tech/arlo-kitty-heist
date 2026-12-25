extends TestCase
## The ways to bring the Landlord down.

var exo: Node3D


func fresh(at := Vector3(0, 0, -200)) -> Landlord:
	for n in get_children():
		n.queue_free()
	await ticks(2)
	exo = yard().exo
	exo.global_position = at
	var r: Landlord = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	await ticks(5)
	return r


func run() -> void:
	# The supports.
	var r: Landlord = await fresh()
	var s := r.supports[0]
	check(Phys.mass(s) < 6500.0, "A support answers for its own weight, so the grapple can yank it")
	check(Phys.mass(r.core) > 50000.0, "The rest of it is far too heavy to swing")
	var t := 0
	while not s.loose and t < 400:
		Phys.pull(s, r.core.global_basis * s.way * 150000.0, s.global_transform * s.center_of_mass, 1.0 / 60.0)
		await ticks(1)
		t += 1
	check(s.loose and s.is_in_group(&"loose"), "A support pulled hard slides out and is a loose thing")
	check(t > 120 and t < 240, "That takes two to four seconds (%.1f s)" % (t / 60.0))
	check(s.by == exo, "and it counts as the player's work")
	check(r.supports_left() == 3 and not r.dead, "It stands with three")
	var s3 := r.supports[3]
	for i in 200:
		Phys.pull(s3, r.core.global_basis * s3.way * 150000.0, s3.global_transform * s3.center_of_mass, 1.0 / 60.0)
		await ticks(1)
		if i == 120:
			near(r.heart_open, 1.0, 0.01, "Then its heart is open")
	check(not s3.loose, "while it holds the others tight, and the same pull does not bring the next one (%.2f)" % s3.slid)
	s3.slid = 0.0
	var was := r.hull
	Hit.deal(r.core, Hit.make(Hit.CRUSH, 300.0, r.core.global_position, Vector3.DOWN, null, s))
	await ticks(1)
	check(was - r.hull < 40.0, "Its own support lying about on its deck does little to it (%.0f)" % (was - r.hull))
	await ticks(420)
	check(r._tilt.length() > 0.05, "Its house leans to the corner that is gone (%.2f)" % r._tilt.length())
	var s1 := r.supports[1]
	var weak := Hit.make(Hit.PILE, 12.0, s1.global_position, Vector3.FORWARD, exo, exo)
	Hit.deal(s1, weak)
	check(s1.slid < 0.02, "Quick punches hardly move a support (%.3f)" % s1.slid)
	for i in 8:
		Hit.deal(s1, Hit.make(Hit.PILE, 160.0, s1.global_position, Vector3.FORWARD, exo, exo))
		await ticks(3)
	check(s1.loose, "The piledriver knocks one out")
	check(r.is_wild(), "With two gone it gets wild")
	await ticks(60)
	near(r.heart_open, 1.0, 0.01, "and its heart stays open")
	await ticks(420)
	var s2 := r.supports[2]
	Hit.deal(s2, Hit.make(Hit.SPIKE, 260.0, s2.global_position, Vector3.FORWARD, exo))
	Hit.deal(s2, Hit.make(Hit.PILE, 60.0, s2.global_position, Vector3.FORWARD, exo))
	await ticks(3)
	check(s2.loose and r.act == Landlord.Do.STRAIN, "With one left it only holds on")
	var gone := [null]
	r.died.connect(func(h: Hit) -> void: gone[0] = h)
	for i in 560:
		await ticks(1)
		if r.dead:
			break
	check(r.dead and gone[0] != null, "The last one gives way by itself")
	check(r.get_meta(&"way", &"") == &"supports" and gone[0].by_player(), "and that counts as pulling out its supports")
	for i in 400:
		await ticks(1)
		if r._falling < 0.0:
			break
	check(r.core.loose, "It ends up in the street")
	await ticks(120)
	check(r.core.global_position.y < 3.5 and r.core.global_position.y > 0.5, "on its belly (%.1f m)" % r.core.global_position.y)

	# The legs.
	r = await fresh()
	r.trip(r.legs[0].shin.global_position, Vector3.FORWARD, 0.9)
	await ticks(150)
	check(r.act == Landlord.Do.KNEEL and r.core.global_position.y < 6.5, "A taut cable brings it to its knees (%.1f m)" % r.core.global_position.y)
	check(r.heart_open > 0.9, "Its heart is open while it kneels")
	var h0 := r.hull
	Hit.deal(r.heart, Hit.make(Hit.PILE, 140.0, r.heart.global_position, Vector3.DOWN, exo))
	near(h0 - r.hull, 252.0, 1.0, "The open heart takes nearly double")
	await ticks(420)
	check(r.act != Landlord.Do.KNEEL and r.core.global_position.y > 9.0, "Then it gets up again")
	r.trip(r.legs[0].shin.global_position, Vector3.FORWARD, 0.9)
	check(r.act != Landlord.Do.KNEEL, "It can't be tripped again right away")
	h0 = r.hull
	Hit.deal(r.heart, Hit.make(Hit.PILE, 140.0, r.heart.global_position, Vector3.DOWN, exo))
	await ticks(60)
	for i in 2:
		var l := r.legs[i]
		for k in 5:
			Hit.deal(l.shin, Hit.make(Hit.PILE, 120.0, l.knee_at(), Vector3.FORWARD, exo))
			await ticks(2)
		check(l.broken, "Five hard rams break a knee")
	await ticks(120)
	check(r.act == Landlord.Do.KNEEL, "Two broken knees put it down")

	# Heavy things.
	r = await fresh()
	h0 = r.hull
	var blow := Hit.make(Hit.BLAST, 190.0, r.core.global_position, Vector3.DOWN, exo)
	blow.radius = 5.0
	for p in r.parts.duplicate():
		p.take_hit(blow)
	check(h0 - r.hull < 330.0 and h0 - r.hull > 60.0, "A blast that reaches every part counts once (%.0f)" % (h0 - r.hull))
	r.take_hit(Hit.make(Hit.CRUSH, 90000.0, r.core.global_position, Vector3.DOWN, exo))
	check(r.dead, "Enough weight kills it")
	await ticks(300)
	check(r.core.loose, "and it falls")
