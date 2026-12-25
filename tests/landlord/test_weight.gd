extends TestCase
## How heavy the Landlord looks, and that nobody is thrown off its back by it.

var exo: Node3D


func fresh(at := Vector3(0, 0, -60)) -> Landlord:
	for n in get_children():
		n.queue_free()
	await ticks(2)
	exo = yard().exo
	exo.global_position = at
	var r: Landlord = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	await ticks(60)
	return r


func pitch(r: Landlord) -> float:
	return rad_to_deg(r.core.global_basis.get_euler(EULER_ORDER_YXZ).x)


func run() -> void:
	# Walking, with somebody on it.
	var r: Landlord = await fresh()
	for i in 90:
		r.aboard_t = 1.0
		await ticks(1)
	var level := r.core.global_position.y
	var low := INF
	var high := -INF
	var lean := 0.0
	var fast := 0.0
	var was := Vector3.INF
	for i in 420:
		r.aboard_t = 1.0
		await ticks(1)
		var c := r.core.global_transform
		low = minf(low, c.origin.y)
		high = maxf(high, c.origin.y)
		lean = maxf(lean, rad_to_deg(c.basis.y.angle_to(Vector3.UP)))
		for x: float in [-5.5, 5.5]:
			var edge := (c.basis * Vector3(x, 1.1, -6.5)).y + c.origin.y
			if x > 0.0:
				if was.is_finite():
					fast = maxf(fast, absf(edge - was.y) * 60.0)
				was = Vector3(0, edge, 0)
	check(level - r.core.global_position.z > 12.0, "It walks")
	check(high - low < 0.5, "With somebody on it, its deck stays within a quarter of a metre up or down while it walks (%.2f m in all)" % (high - low))
	check(lean < 4.0, "and within four degrees of level (%.1f)" % lean)
	check(fast < 1.5, "and its edge goes up and down at no more than 1.5 m/s (%.2f)" % fast)

	# The slam.
	r = await fresh()
	level = r.core.global_position.y
	r._start(Landlord.Do.SLAM)
	var ducked := 0.0
	var reared := 0.0
	var t := 0
	while r.legs[0].state != LandlordLeg.Is.HELD and t < 120:
		await ticks(1)
		t += 1
		ducked = maxf(ducked, level - r.core.global_position.y)
	check(ducked > 0.6, "Before it rears up it ducks (%.2f m)" % ducked)
	while r._done < 2 and t < 200:
		await ticks(1)
		t += 1
		reared = maxf(reared, pitch(r))
	check(reared > 12.0, "It rears up on its hind legs (%.0f degrees)" % reared)
	check(t > 75 and t < 95, "There is time to see it coming (%.2f s)" % (t / 60.0))
	check(absf(pitch(r)) < 4.0, "Its feet and its weight come down in the same moment (%.1f degrees left)" % pitch(r))
	var deep := 0.0
	for i in 60:
		await ticks(1)
		deep = maxf(deep, level - r.core.global_position.y)
	check(deep > 0.5, "and its knees give under it (%.2f m)" % deep)

	# The knees.
	r = await fresh()
	r.trip(r.legs[1].shin.global_position, Vector3.FORWARD, 1.0)
	var bottom := {}
	var first := -1
	for i in 150:
		await ticks(1)
		for k in 4:
			if not bottom.has(k) and r.weight._down[k] >= LandlordMotion.DROP:
				bottom[k] = i
				if first < 0:
					first = k
	check(first == 1, "The knee a cable caught gives first")
	check(bottom.size() == 4 and bottom.values().max() - bottom.values().min() >= 12, "and the others one after the other")
	await ticks(60)
	near(r.core.global_position.y, Landlord.KNELT, 0.5, "Then it lies on its belly")

	# A column.
	r = await fresh()
	r.set_target(null)
	r._want = Vector3.ZERO
	t = 0
	while t < 60:
		await ticks(1)
		t = t + 1 if r._steady() else 0
	level = r.core.global_position.y
	var feet := [r.legs[2].at, r.legs[1].at]
	r.supports[2].slid = 1.0
	var roll := 0.0
	# From where that corner is now: it breathes while it stands.
	var corner := (r.core.global_basis * Vector3(-5.5, 0, 6.5)).y
	deep = 0.0
	for i in 60:
		await ticks(1)
		# The left hind corner: its height against the middle of the deck.
		roll = maxf(roll, corner - (r.core.global_basis * Vector3(-5.5, 0, 6.5)).y)
		deep = maxf(deep, level - r.core.global_position.y)
	check(roll > 0.35, "When a column goes, the deck lurches to that corner (%.2f m)" % roll)
	check(deep > 0.5, "and its knees give (%.2f m)" % deep)
	check(r.legs[2].at.distance_to(feet[0]) > 0.8, "and the foot there takes a step to catch it (%.1f m)" % r.legs[2].at.distance_to(feet[0]))
	await ticks(240)
	check(absf(r.core.global_position.y - level) < 0.4, "Then it stands again")
