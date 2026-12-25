extends ExoCase
## The gadgets on the exo: the grapple as a wrecking ball, and who may use which arm when.

func run() -> void:
	await start()
	check(exo.belt != null, "the exo carries the gadget belt")
	if exo.belt == null:
		return
	var h := exo.hud_state()
	check(h.has("gadgets") and h.gadgets.size() > 0, "the display hears what the gadgets are doing")
	check(h.has("aim") and h.aim.has("what"), "and what the crosshair is on")

	# What held fast when the hook bit, and gives way after that, comes to him (a robot thrown out
	# of step does the same).
	var post := crate(Vector3(0, 0.6, -16.0), 400.0, 1.2)
	post.freeze = true
	await ticks(4)
	aim_at(post.global_position)
	want.grapple = true
	await ticks(12)
	check(exo.grapple.holding(), "the hook in something fast pulls the exo to it")
	post.freeze = false
	await ticks(3)
	check(exo.grapple.hauling() and not exo.grapple.holding(), "the moment it gives way it hangs on the hook instead")
	want.grapple = false
	await ticks(30)
	check(exo.grapple.state == ExoGrapple.State.READY, "let go, the hook comes home")
	post.free()
	exo.put(Transform3D.IDENTITY)
	exo.velocity = Vector3.ZERO
	await ticks(20)

	# A car yanked in, held, and thrown.
	var car := crate(Vector3(0, 0.9, -18.0), 1400.0, 1.8)
	await ticks(10)
	aim_at(car.global_position)
	want.grapple = true
	await ticks(14)
	check(exo.grapple.state == ExoGrapple.State.HAULING, "the hook in a car hauls the car, not the exo")
	await ticks(80)
	var gap := car.global_position.distance_to(exo.chest())
	check(gap < 10.0 and car.global_position.y > 0.95, "the car hangs in front of the exo (%.1f m off, %.1f m up)" % [gap, car.global_position.y])
	check(exo.velocity.length() < 3.0, "and does not drag it along the street (%.1f)" % exo.velocity.length())
	check(exo.grapple.taut > 0.0 or exo.belt.haul.tension > 0.0, "the arm feels the weight")

	# The pile button winds it up instead of striking.
	want.pile = true
	Input.action_press(&"pile")
	await ticks(70)
	check(exo.pile.state == PileDriver.State.READY, "with something on the cable the pile stays put")
	check(exo.belt.haul.speed > 15.0, "and the thing goes round instead (%.0f m/s)" % exo.belt.haul.speed)
	check(exo.velocity.length() > 0.2, "the exo leans into the weight that goes round it (%.2f)" % exo.velocity.length())
	want.pile = false
	Input.action_release(&"pile")
	await ticks(20)
	exo.eye.pitch = 0.0
	want.grapple = false
	await ticks(40)
	check(car.global_position.z < exo.global_position.z - 14.0 or car.linear_velocity.length() > 12.0, "let go, it flies where the exo looks (%.0f m)" % (exo.global_position.z - car.global_position.z))
	check(exo.grapple.state == ExoGrapple.State.READY, "and the hook is back in the arm")
	await tap(&"pile", 3)
	check(exo.pile.state != PileDriver.State.READY, "and the pile strikes again")

	# Wind it up, let the hook go first: the thing finishes its round, and the pile stays quiet.
	await start()
	var car2 := crate(Vector3(0, 0.9, -15.0), 1400.0, 1.8)
	await ticks(10)
	aim_at(car2.global_position)
	want.grapple = true
	await ticks(60)
	exo.eye.pitch = 0.0
	want.pile = true
	Input.action_press(&"pile")
	await ticks(80)
	want.grapple = false
	var far := 0.0
	for i in 170:
		await ticks(1)
		far = maxf(far, exo.global_position.z - car2.global_position.z)
	check(far > 25.0, "wound up and let go, a car flies down the street (%.0f m)" % far)
	check(exo.pile.state == PileDriver.State.READY, "the pile does not start by itself while the button is still held")
	want.pile = false
	Input.action_release(&"pile")
	await ticks(4)
	await tap(&"pile", 3)
	check(exo.pile.state != PileDriver.State.READY, "a new press strikes")

	# Something it held is gone.
	await start()
	var box2 := crate(Vector3(0, 0.6, -14.0), 700.0, 1.2)
	await ticks(10)
	aim_at(box2.global_position)
	want.grapple = true
	await ticks(40)
	check(exo.belt.haul.is_active(), "a crate hangs on the cable")
	box2.free()
	await ticks(20)
	check(not exo.belt.haul.is_active() and exo.grapple.state != ExoGrapple.State.HAULING, "when it breaks away the hook comes home")
	want.grapple = false
	await ticks(20)

	# A wall feels a hard catch.
	await start()
	var w := StrainWall.new()
	w.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(6, 4, 2)
	c.shape = s
	w.add_child(c)
	w.position = Vector3(0, 34, -5)
	place.add_child(w)
	await ticks(4)
	exo.global_position = Vector3(0, 22, 0)
	exo.velocity = Vector3.ZERO
	await ticks(1)
	aim_at(w.global_position + Vector3(0, -2.0, 0))
	want.grapple = true
	await ticks(16)
	check(exo.grapple.holding(), "a wall holds the hook, and the exo hangs on it")
	exo.eye.pitch = -1.0
	await ticks(20)
	exo.velocity = Vector3(0, -34, 0)
	await ticks(30)
	check(w.pulls > 0, "a wall that stops a long fall feels it (%d)" % w.pulls)
	check(w.by_exo, "and knows who pulls")
	check(exo.global_position.y > 8.0, "the cable holds (%.0f m up)" % exo.global_position.y)
	want.grapple = false
	await ticks(5)

	# A cracked wall gives way: what came out hangs on the hook.
	await start()
	var bad := (load("res://tests/gadgets/bench_wall.gd") as GDScript).new() as Node3D
	bad.position = Vector3(0, 0, -15)
	place.add_child(bad)
	bad.call(&"build", 5, 3)
	await ticks(4)
	aim_at(Vector3(0, 3.0, -14.8))
	want.grapple = true
	await ticks(20)
	check(exo.grapple.holding(), "a sound wall holds the hook")
	want.grapple = false
	await ticks(60)
	await start()
	bad = (load("res://tests/gadgets/bench_wall.gd") as GDScript).new() as Node3D
	bad.position = Vector3(0, 0, -15)
	place.add_child(bad)
	bad.call(&"build", 5, 3)
	await ticks(4)
	for i: int in bad.hp:
		bad.hp[i] = 40.0
	aim_at(Vector3(0, 3.0, -14.8))
	want.grapple = true
	await ticks(20)
	check(exo.grapple.state == ExoGrapple.State.HAULING, "standing, the exo pulls a cracked part out of a wall and has it on the cable")
	await ticks(40)
	exo.eye.pitch = 0.05
	want.grapple = false
	await ticks(10)
	want.grapple = false

func aim_at(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))

class StrainWall extends StaticBody3D:
	var pulls := 0
	var by_exo := false

	func take_hit(h: Hit) -> float:
		if h.kind == Hit.TEAR:
			pulls += 1
			by_exo = by_exo or h.by is Exo
		return h.amount
