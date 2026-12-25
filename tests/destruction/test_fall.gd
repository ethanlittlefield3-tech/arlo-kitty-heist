extends TestCase
## Floors come down when their columns go, and a building goes over to the side it lost.

var y: Node3D
var b: Breakable
var tallest := 0

func column(x: int, l: int, z: int) -> Vector3:
	return Vector3(-9.75 + x * 6.5, l * 4.6 + 2.0, -9.75 + z * 6.5)

func knock_out(x: int, l: int, z: int) -> void:
	for p in b.count:
		if b.role[p] == Breakable.COLUMN and b.box[p].has_point(column(x, l, z)):
			b.strike(column(x, l, z), Vector3(0, 0, 1), 400.0, 1.6, b.storey_of[l], p)

func roof() -> float:
	var top := 0.0
	for p in b.count:
		if b.role[p] == Breakable.SLAB and b.state[p] <= Breakable.CUT:
			top = maxf(top, b.box[p].end.y)
	return top

func standing(role: int, l: int) -> int:
	var n := 0
	for p in b.count:
		if b.role[p] == role and b.level[p] == l and b.state[p] <= Breakable.CUT and b.stands[p]:
			n += 1
	return n

func watch(n: int) -> Dictionary:
	var worst := 0.0
	var sum := 0.0
	var most := 0
	for i in n:
		var t := Time.get_ticks_usec()
		await get_tree().physics_frame
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		sum += ms
		most = maxi(most, Wreck._awake)
	return {"worst": worst, "mean": sum / n, "awake": most}

func run() -> void:
	y = yard(false)
	Game.arena = y
	b = Breakable.build(ToyBuilding.plan(3, 3, 6), y)
	Wreck.prepare()
	await ticks(10)

	# One inside column on the top storey: only the roof over it can suffer.
	knock_out(1, 5, 1)
	await ticks(60)
	print("one top column out: top %.1f, loose %d" % [roof(), Wreck.live.size()])
	check(standing(Breakable.SLAB, 6) == 9, "one column gone: the floors over it hang on to the other three")
	knock_out(0, 5, 1)
	await ticks(90)
	print("two top columns out: %d roof slabs stand, loose %d" % [standing(Breakable.SLAB, 6), Wreck.live.size()])
	check(standing(Breakable.SLAB, 6) < 9, "two columns gone: that piece of floor comes down")
	check(standing(Breakable.SLAB, 5) == 9, "and the rest stays up")

	# The whole front row on the ground floor.
	var fell := [0.0]
	Wreck.let_go.connect(func(_h: Node, _at: Vector3, kg: float) -> void: fell[0] = maxf(fell[0], kg))
	for x in 4:
		knock_out(x, 0, 0)
	var t := 0
	var went := -1
	while t < 60 * 14:
		t += 1
		await get_tree().physics_frame
		if fell[0] > 100000.0:
			went = t
			break
	print("front row out: big piece of %.0f t after %.1f s" % [fell[0] / 1000.0, went / 60.0])
	check(went >= 12 and went < 60 * 12, "a building that lost one side holds for a moment, then goes")
	var big: Debris = null
	for d in Wreck.live:
		if big == null or d.mass > big.mass:
			big = d
	var lean := 0.0
	var tilt := 0.0
	var start := big.global_position if big else Vector3.ZERO
	var slowest := 0.0
	for i in 60 * 6:
		var u := Time.get_ticks_usec()
		await get_tree().physics_frame
		slowest = maxf(slowest, (Time.get_ticks_usec() - u) / 1000.0)
		if is_instance_valid(big) and big.house:
			lean = minf(lean, big.global_position.z - start.z)
			tilt = maxf(tilt, rad_to_deg(big.global_basis.y.angle_to(Vector3.UP)))
		if i % 30 == 0:
			print("  t %.1f loose %d awake %d big %s z %.1f y %.1f tilt %.0f v %.1f slowest tick %.1f ms" % [i / 60.0, Wreck.live.size(), Wreck._awake, big.count() if is_instance_valid(big) and big.house else -1, big.global_position.z if is_instance_valid(big) and big.is_inside_tree() else 0.0, big.global_position.y if is_instance_valid(big) and big.is_inside_tree() else 0.0, tilt, big.linear_velocity.length() if is_instance_valid(big) else 0.0, slowest])
			slowest = 0.0
	check(tilt > 12.0, "it goes over to the side that is gone")
	# The two rows behind it: now nothing is left to stand on.
	for x in 4:
		for z in range(1, 4):
			knock_out(x, 0, z)
	for i in 60 * 8:
		await get_tree().physics_frame
	check(b.down, "with every ground floor column gone the building is down")
	check(Wreck.live.size() <= Wreck.MOST, "never more loose pieces than allowed")
	var top := 0.0
	for d in Wreck.live:
		top = maxf(top, d.global_position.y)
	print("highest loose thing after 6 s: %.1f" % top)
