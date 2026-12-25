extends FinishCase
## The pieces of the city's real cars: a wheel is low, a hood has no window.

var car: BigCar

func run() -> void:
	await wheel()
	await hood()
	await door()

## He stands off the side where this piece comes out, and looks at it.
func at_the(kind: StringName, id: StringName, away: float) -> void:
	await start(Vector3(0, 0, 30))
	car = BigCar.park(kind, Transform3D.IDENTITY, Color(0.2, 0.3, 0.5))
	place.add_child(car)
	for d: Dictionary in car.rip_spots():
		if d.id == id:
			var flat := Vector3(d.out.x, 0, d.out.z).normalized()
			exo.global_position = Vector3(d.at.x, 0, d.at.z) + flat * away
			await ticks(12)
			look_at_point(car.global_transform * (d.at as Vector3))
	await ticks(3)

func wheel() -> void:
	await at_the(&"pickup", &"wheel_1", 2.8)
	want.plate = true
	await until(func() -> bool: return moves.state == RipMoves.Is.PULL, 40)
	want.plate = false
	await ticks(5)
	var far := 0.0
	var off := 0.0
	var n := 0
	while moves.state == RipMoves.Is.PULL:
		var to: Vector3 = exo.cam.global_transform.affine_inverse() * moves.spot.grip()
		far = maxf(far, to.length())
		off = maxf(off, rad_to_deg(atan2(absf(to.y), -to.z)))
		n += 1
		await ticks(1)
	check(n > 6 and far < 1.45, "A wheel is low: he goes down on a knee for it (%.2f m from the eye at the most)" % far)
	check(off < 30.0, "and sees what his hand does (%.0f degrees under the middle)" % off)
	await ticks(75)
	check(moves.holding() != null and exo.eye.legs.x.y > -0.08, "Then he stands again, with the wheel in his hand")

## The highest place of what he holds in front of him, as the eye sees it (0 is the crosshair).
func top_edge() -> float:
	var b := moves.holding()
	var h := GadgetKit.half(b)
	var mid := GadgetKit.middle(b)
	var high := -INF
	for i in 8:
		var c := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
		var p: Vector3 = exo.cam.global_transform.affine_inverse() * (mid + b.global_basis * c)
		if p.z < -0.1:
			high = maxf(high, p.y / -p.z)
	return high

func hold_up(id: StringName, away: float) -> void:
	await at_the(&"sedan", id, away)
	await guard()
	await until(func() -> bool: return moves.holding() != null, 60)
	look_at_point(exo.eye.eye_now() + exo.facing() * 20.0)
	await ticks(40)

func hood() -> void:
	await hold_up(&"hood", 2.6)
	check(top_edge() < 0.3, "A hood has no window: hanging low it leaves the view free (its edge %.2f over the middle)" % top_edge())
	want.plate = true
	await ticks(30)
	check(top_edge() < 0.02, "and held up he looks over it (%.2f)" % top_edge())
	check(moves.held.covers(-exo.eye.forward(), exo.eye.forward()), "It stops what comes from the front all the same")
	want.plate = false

func door() -> void:
	await hold_up(&"door_r", 3.4)
	want.plate = true
	await ticks(30)
	check(top_edge() > 0.15 and moves.held.window, "A door has one: he looks through it")
	want.plate = false
