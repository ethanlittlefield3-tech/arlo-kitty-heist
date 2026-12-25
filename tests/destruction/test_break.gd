extends TestCase
## Breaking a plain building.

func run() -> void:
	var y := yard(false)
	Game.arena = y
	var t0 := Time.get_ticks_usec()
	var b := Breakable.build(ToyBuilding.plan(3, 3, 5), y)
	var t1 := Time.get_ticks_usec()
	Wreck.prepare()
	var t2 := Time.get_ticks_usec()
	print("build %.1f ms for %d parts, cutting %.1f ms" % [(t1 - t0) / 1000.0, b.count, (t2 - t1) / 1000.0])
	for k: WreckPiece in Wreck._pieces.values():
		print("  %s: %d chunks, mesh %s" % [k.id, k.n, k.chunk_mesh.surface_get_array_len(0) if k.chunk_mesh else 0])
	await ticks(30)
	check(Wreck.live.is_empty(), "a building that nobody touches stands still")
	check(b._strain.is_empty(), "no column carries too much at the start")
	# A jab, then a ram on an outside wall.
	var from := Vector3(-6.5, 2.0, -14.0)
	var r := Phys.ray(y, from, from + Vector3(0, 0, 10), Layers.AIM)
	check(not r.is_empty() and r.collider is BreakBody, "a ray finds the wall")
	if r.is_empty():
		return
	print("hit ", r.position, " shape ", r.shape, " ", (r.collider as BreakBody).part_info(r.shape))
	var h := Hit.make(Hit.PILE, 20.0, r.position, Vector3(0, 0, 1))
	h.shape = r.shape
	Hit.deal(r.collider, h)
	check(not h.broke, "one jab does not break a wall")
	h = Hit.make(Hit.PILE, 140.0, r.position, Vector3(0, 0, 1))
	h.shape = r.shape
	t0 = Time.get_ticks_usec()
	Hit.deal(r.collider, h)
	print("one ram: %.2f ms, %d pieces" % [(Time.get_ticks_usec() - t0) / 1000.0, Wreck.live.size()])
	check(h.broke, "a full ram breaks a wall")
	check(Wreck.live.size() >= 2, "and pieces fly")
	await ticks(20)
	r = Phys.ray(y, from, from + Vector3(0, 0, 4.5), Layers.WORLD)
	check(r.is_empty(), "there is a hole where it hit")
