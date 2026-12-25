extends FinishCase
## The heart he pulls out of a robot's back is still hot: thrown, it bursts.

func run() -> void:
	await at_robots()
	await at_the_street()

## A robot ended from behind, and its heart in his left hand.
func with_heart() -> RigidBody3D:
	await start(Vector3(0, 0, -3.6))
	var r := brute()
	await ticks(4)
	look_at_point(r.center())
	r.hull = r.max_hull * 0.12
	await ticks(3)
	await click()
	await until(func() -> bool: return r.dead and not moves.busy(), 90)
	await until(func() -> bool: return exo.on_foot, 60)
	await ticks(10)
	return moves.holding()

func at_robots() -> void:
	var heart := await with_heart()
	check(heart != null and heart.has_meta(&"rip_blast"), "Finished from behind, its heart is in his hand")
	if heart == null:
		return
	var one := brute(Vector3(0, 0, -18))
	var two := brute(Vector3(3.4, 0, -18))
	await ticks(6)
	var points := {one: 0.0, two: 0.0}
	var from := {}
	for r: TestBrute in [one, two]:
		r.hurt_taken.connect(func(h: Hit) -> void:
			if h.kind == Hit.BLAST:
				points[r] += h.amount
				from[h.by] = true)
	look_at_point(one.center())
	await ticks(3)
	exo.hull = 100.0
	await click()
	await until(func() -> bool: return points[one] > 0.0, 60)
	await ticks(2)
	check(points[one] > 100.0 and points[two] > 40.0, "Thrown at a robot it bursts, and the one beside it gets its share (%.0f and %.0f points)" % [points[one], points[two]])
	check(from.keys() == [exo], "He gets the credit")
	check(exo.hull == 100.0, "He is far enough away himself")
	await ticks(3)
	check(not is_instance_valid(heart) or not heart.is_inside_tree(), "and it is gone")

func at_the_street() -> void:
	var heart := await with_heart()
	if heart == null:
		check(false, "There is a heart to throw")
		return
	var seen: Array[Vector3] = []
	Wreck.blasted.connect(func(at: Vector3, _r: float, _a: float, _p: float, _by: Node) -> void: seen.append(at))
	look_at_point(Vector3(0, 0, -16))
	await ticks(3)
	await click()
	await until(func() -> bool: return not seen.is_empty(), 90)
	check(not seen.is_empty() and seen[0].distance_to(Vector3(0, 0, -16)) < 2.0, "It bursts on the street too, where he threw it (%s)" % [seen])
