extends TestCase
## Walls, windows, columns: they break where they are hit.

func strike(y: Node3D, from: Vector3, to: Vector3, points: float, kind := Hit.PILE) -> Hit:
	var r := Phys.ray(y, from, to, Layers.AIM)
	if r.is_empty():
		return null
	var h := Hit.make(kind, points, r.position, to - from)
	h.shape = r.shape
	Hit.deal(r.collider, h)
	return h

func run() -> void:
	var y := yard(false)
	Game.arena = y
	var t0 := Time.get_ticks_usec()
	var b := Breakable.build(ToyBuilding.plan(3, 3, 5), y)
	var t1 := Time.get_ticks_usec()
	Wreck.prepare()
	var t2 := Time.get_ticks_usec()
	print("build %.1f ms for %d parts, cutting %.1f ms" % [(t1 - t0) / 1000.0, b.count, (t2 - t1) / 1000.0])
	await ticks(30)
	check(Wreck.live.is_empty(), "a building that nobody touches stands still")
	check(b._strain.is_empty(), "no column carries too much at the start")

	# A window.
	var from := Vector3(-6.5, 2.0, -14.0)
	var r := Phys.ray(y, from, from + Vector3(0, 0, 10), Layers.AIM)
	check(not r.is_empty() and r.collider is BreakBody and (r.collider as BreakBody).part_info(r.shape).role == Breakable.GLASS, "a ray finds the window and knows it is glass")
	var h := strike(y, from, from + Vector3(0, 0, 10), 5.0)
	check(h.broke, "a tap breaks a window")
	await ticks(2)
	check(Phys.ray(y, from, from + Vector3(0, 0, 4.8), Layers.WORLD).is_empty(), "nothing solid is left in a broken window")

	# The wall next to it: a jab, then a ram.
	from = Vector3(-8.75, 2.0, -14.0)
	var to := from + Vector3(0, 0, 4.6)
	h = strike(y, from, to, 20.0)
	check(h != null and not h.broke, "one jab does not break a wall")
	t0 = Time.get_ticks_usec()
	h = strike(y, from, to, 140.0)
	print("one ram: %.2f ms, %d pieces" % [(Time.get_ticks_usec() - t0) / 1000.0, Wreck.live.size()])
	check(h.broke, "a full ram breaks a wall")
	check(Wreck.live.size() >= 1, "and pieces fly")
	await ticks(20)
	check(Phys.ray(y, from, to, Layers.WORLD).is_empty(), "there is a hole where it hit")

	# Three or four jabs do what one ram does.
	from = Vector3(-4.25, 2.0, -14.0)
	to = from + Vector3(0, 0, 4.6)
	var jabs := 0
	while jabs < 12:
		jabs += 1
		h = strike(y, from, to, 20.0)
		if h == null or h.broke:
			break
	print("jabs to break a wall: ", jabs)
	check(jabs >= 3 and jabs <= 6, "a few jabs break a wall too")

	# A cable's pull: 10 points at a time.
	from = Vector3(2.25, 2.0, -14.0)
	to = from + Vector3(0, 0, 4.6)
	var pulls := 0
	while pulls < 300:
		pulls += 1
		h = strike(y, from, to, 1.2, Hit.TEAR)
		if h == null or h.broke:
			break
	print("little pulls to break a wall: ", pulls)
	check(pulls > 20 and pulls < 90, "little pulls add up")

	# A corner column takes three rams or so.
	from = Vector3(9.75, 2.2, -14.0)
	to = from + Vector3(0, 0, 5.0)
	r = Phys.ray(y, from, to, Layers.AIM)
	var col: int = (r.collider as BreakBody).part_info(r.shape).part
	check(b.role[col] == Breakable.COLUMN, "a ray finds the corner column")
	var rams := 0
	while rams < 12 and b.stands[col]:
		rams += 1
		b.strike(r.position, Vector3(0, 0, 1), 140.0, Breakable.reach_of(140.0), r.collider, col)
	print("rams to break a column: ", rams)
	check(rams >= 2 and rams <= 3, "a column takes two or three rams")
	b.queue_free()
	await ticks(3)
	check(Wreck.houses.is_empty() and Wreck.live.is_empty(), "a building that is taken away leaves nothing behind")
