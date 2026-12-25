extends TestCase
## Light that goes round corners (look/light_volume.gd): it knows the walls, asks anew where one
## breaks, near the player first, and never does more in one picture than it may.

func run() -> void:
	var file := load("res://look/light/light.glsl") as RDShaderFile
	var good := file != null and file.base_error.is_empty()
	for step in file.get_version_list():
		good = good and file.get_spirv(step).compile_error_compute == ""
	check(good and file.get_version_list().size() == 7, "every step of the light's shader compiles")

	check(LightVolume._blocks(&"concrete", Vector3(4.0, 3.0, 0.2)), "a thin wall keeps light out")
	check(not LightVolume._blocks(&"glass", Vector3(4.0, 3.0, 0.1)), "a window lets it in")
	check(not LightVolume._blocks(&"steel", Vector3(0.1, 0.1, 9.0)), "a rail or a cable throws no darkness")
	var sign_: Array[Array] = []
	for i in 40:
		sign_.append([Vector3(i * 0.05, 3.0, 0.0), Vector3(0.05, 0.3, 0.02), Color.WHITE, 2, 1.0])
	var bunch := LightVolume._bunch(sign_)
	var flux := 0.0
	for e in bunch:
		var s: Vector3 = e[1]
		flux += (e[2] as Color).g * (s.x * s.y + s.y * s.z + s.z * s.x)
	var one := 0.05 * 0.3 + 0.3 * 0.02 + 0.02 * 0.05
	check(bunch.size() <= 2, "the letters of a sign shine as one lamp (%d of 40)" % bunch.size())
	near(flux, LightVolume.SURFACE[2].g * 2.2 * one * 40.0, 0.01, "and give off as much light together")

	var y := yard(false)
	Game.arena = y
	var b := Breakable.build(ToyBuilding.plan(3, 3, 5), y)
	Wreck.prepare()
	var cam := Camera3D.new()
	y.add_child(cam)
	cam.global_position = Vector3(-8.75, 2.0, -20.0)
	cam.make_current()
	var l := LightVolume.new()
	y.add_child(l)
	await ticks(3)
	check(l.settled and l.shown == 0.0, "without a graphics card the game goes on with the plain light")

	var was := [Quality.level, Quality.held, Quality.scale, LightVolume._too_much]
	Quality.level = Quality.LOW
	LightVolume.on_low = false
	check(not l.wanted(), "On the lowest quality the light waits until it has been measured on a real card")
	LightVolume.on_low = true
	Quality.scale = 0.77
	Quality.held = 3
	l._on_level(Quality.LOW)
	l._pace = 10.0
	l._share()
	var few := l._per_frame
	check(l.wanted(), "the lowest quality has the light too")
	Quality.held = 5
	check(not l.wanted(), "and goes without it when the laptop still gets too little power")
	Quality.held = 0
	check(not l.wanted(), "for as long as the game runs")
	Quality.level = Quality.HIGH
	l._share()
	check(l.wanted() and few * 2 < l._per_frame, "a better quality keeps it, and gives it more time after a hit (%d blocks, not %d)" % [l._per_frame, few])
	Quality.level = was[0]; Quality.held = was[1]; Quality.scale = was[2]; LightVolume._too_much = was[3]; LightVolume.on_low = false
	l._pace = 0.0
	l._per_frame = 10

	l._gather()
	l._live = true
	l._sweep_round = LightVolume.TRUST.size()
	for i in b.count:                    # a lamp on every part, numbered like it
		l._lamps_in[0][i] = PackedInt32Array([i])
	var boxes := l._count
	check(boxes > b.count / 2 and l._first[0][b.count] == boxes, "it knows every wall, floor and column (%d boxes)" % boxes)
	var job := l.next_job()
	check(l.quiet and job[0].is_empty() and job[1].is_empty(), "while nothing breaks there is nothing to do")

	# a wall goes
	var from := Vector3(-8.75, 2.0, -14.0)
	var r := Phys.ray(y, from, from + Vector3(0, 0, 4.6), Layers.AIM)
	var h := Hit.make(Hit.PILE, 160.0, r.position, Vector3(0, 0, 1))
	h.shape = r.shape
	Hit.deal(r.collider, h)
	check(not l._torn.is_empty(), "a wall that breaks is noticed at once")
	var far := 0.0
	for q: int in l._torn:
		far = maxf(far, _middle(q).distance_to(r.position))
	check(far < 24.0, "and only the blocks round it are looked at again (%.0f m)" % far)
	job = l.next_job()
	var walls: Array = job[0]
	check(walls.size() == 5 and (walls[2] as PackedFloat32Array).size() % 16 == 0 and walls[3] == boxes, "what is left of it goes to the card with it")
	var cut := -1
	for p: int in b.bits:
		cut = p
	if cut >= 0:
		var o: int = l._cuts[0].get(cut, -1)
		var bits: Breakable.Bits = b.bits[cut]
		var seen := {}
		var list: PackedInt32Array = walls[1]
		for i in range(0, list.size(), 2):
			if list[i] >= o and list[i] < o + b.kind[cut].n:
				seen[list[i] - o] = true
		var still := 0
		for c in b.kind[cut].n:
			still += int(bits.where[c] == b.home_slot)
		check(o >= boxes and seen.size() == still and still < b.kind[cut].n, "only what still hangs there keeps light out (%d of %d pieces)" % [seen.size(), b.kind[cut].n])
	var work: PackedInt32Array = job[1]
	check(work.size() / 4 <= l._per_frame and work.size() > 0, "no more blocks at once than it may (%d)" % (work.size() / 4))
	var first := _middle(work[0] + 30 * (work[1] + 10 * work[2])).distance_to(cam.global_position)
	check(first < 20.0, "the air near the player comes first (%.0f m)" % first)
	var frames := 0
	var slow := 0
	while not l.quiet and frames < 2000:
		var t0 := Time.get_ticks_usec()
		job = l.next_job()
		slow = maxi(slow, Time.get_ticks_usec() - t0)
		check_quietly((job[1] as PackedInt32Array).size() / 4 <= l._per_frame)
		frames += 1
	print("one wall: %d pictures until the light is right again, at most %.2f ms of the processor in one" % [frames, slow / 1000.0])
	check(l.quiet and _kept, "then it comes to rest, and never took more than its share")
	var left := 0
	for q in LightVolume.ALL_BLOCKS:
		left += int(l._waits[q] > 0)
	check(left == 0, "no block is forgotten")

	# a lot goes at once
	Wreck.blast(r.position + Vector3(2, 1, 3), 6.0, 900.0, 10.0)
	await ticks(90)
	frames = 0
	slow = 0
	var out := {}
	l.quiet = false
	while not l.quiet and frames < 6000:
		var t0 := Time.get_ticks_usec()
		job = l.next_job()
		slow = maxi(slow, Time.get_ticks_usec() - t0)
		if not (job[0] as Array).is_empty():
			check_quietly((job[0][0] as PackedInt32Array).size() / 4 <= LightVolume.WALLS_AT_ONCE)
			for id: int in job[0][4]:
				out[id] = true
		check_quietly((job[1] as PackedInt32Array).size() / 4 <= l._per_frame)
		frames += 1
	print("a blast: %d pictures, at most %.2f ms of the processor in one" % [frames, slow / 1000.0])
	check(l.quiet and _kept, "a big hole is spread over many pictures too")
	var right := true
	var gone := 0
	var lost := []
	for i in b.count:
		if l._first[0][i] == l._first[0][i + 1]:        # glass and trim: nothing to put a lamp on
			continue
		if b.state[i] != Breakable.WHOLE:
			lost.append(i)
		if b.state[i] > Breakable.CUT:
			gone += 1
			right = right and out.has(i)
		elif b.state[i] == Breakable.WHOLE:
			right = right and not out.has(i)
	check(gone > 0 and right, "the lamps on what fell went out, the others burn on (%d parts gone)" % gone)

	# a lamp that hangs on nothing (furniture)
	LightVolume._more_lamps.append([Vector3(-8.75, 2.0, -16.0), Vector3(0.2, 0.2, 0.2), Color.WHITE])
	l._more_from = 5000
	LightVolume.lamp_out(0)
	LightVolume.lamp_out(0)
	LightVolume.lamp_out(7)
	check(l._torn.size() == 1, "a lamp that is smashed is noticed at once")
	job = l.next_job()
	check(job[0][4] == PackedInt32Array([5000]) and not (job[1] as PackedInt32Array).is_empty(), "it goes out, once, and the air round it is asked again")
	while not l.quiet:
		l.next_job()

	# starting over: the same block goes up again
	var broken := l._broken.size()
	var moved := l._moved.size()
	b.get_parent().remove_child(b)
	b.free()
	var c := Breakable.build(ToyBuilding.plan(3, 3, 5), y)
	Wreck.prepare()
	l._is = LightVolume._sum()
	l._resting = true
	l.settled = false
	l._again()
	check(l._live and not l.settled and l._torn.size() == broken and l._count == boxes, "after starting over only what broke is put right (%d blocks of 9000)" % broken)
	frames = 0
	var asked := {}
	var back := {}
	while not l.settled and frames < 500:
		job = l.next_job()
		for i in range(0, (job[1] as PackedInt32Array).size(), 4):
			asked[job[1][i] + 30 * (job[1][i + 1] + 10 * job[1][i + 2])] = true
		if not (job[0] as Array).is_empty():
			check_quietly((job[1] as PackedInt32Array).is_empty() or l._torn.is_empty())      # all walls first, then light
			for i in range(0, (job[0][1] as PackedInt32Array).size(), 2):
				back[job[0][1][i]] = true
		frames += 1
	var all := true
	for i: int in lost:
		for q in range(l._first[0][i], l._first[0][i + 1]):
			all = all and back.has(q)
	check(l.settled and _kept and asked.size() == moved, "and only the air round it is asked again, behind the cover (%d of %d blocks in %d pictures)" % [asked.size(), moved, frames])
	check(all and l._dark.is_empty() and l._broken.is_empty() and (l._lamps_in[0] as Dictionary).size() == c.count, "every wall stands and every lamp burns again")

var _kept := true

func check_quietly(ok: bool) -> void:
	_kept = _kept and ok

func _middle(b: int) -> Vector3:
	return (Vector3(b % 30, b / 30 % 10, b / 300) + Vector3.ONE * 0.5) * 8.0 + LightVolume.CORNER
