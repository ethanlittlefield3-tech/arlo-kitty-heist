extends ExoCase
## Every move leads into the next, and a press that comes a little early still counts.

func run() -> void:
	await _early_presses()
	await _into_the_wall()
	await _hook_and_ram()
	await _through_a_wall()
	await _slam_and_catch()
	await _guard()

func _early_presses() -> void:
	await start()
	var d := target(Vector3(0, 1.5, -3.6))
	await tap(&"pile", 2)
	await ticks(7)
	check(exo.pile.state == PileDriver.State.BACK, "the arm is on its way back after a jab")
	await tap(&"pile", 2)
	await ticks(22)
	check(d.hits.size() == 2, "a click while the arm comes back is the next jab, not lost (%d)" % d.hits.size())
	await ticks(30)
	check(d.hits.size() == 2, "and it is only one")

	await start()
	exo.global_position.y = 20.0
	want.move = Vector2(0, 1)
	await ticks(3)
	await tap(&"thrust", 2)
	await ticks(4)
	var had := exo.charges
	await tap(&"thrust", 2)
	await ticks(14)
	check(exo.charges < had - 0.5, "a second thrust pressed during the first one follows it")

	await start()
	exo.global_position.y = 30.0
	exo.charges = 0.19
	await ticks(1)
	await tap(&"thrust", 2)
	check(exo.bursting <= 0.0, "with too little in the tank nothing happens yet")
	await ticks(12)
	check(flat_speed() > 11.0, "but it goes off as soon as there is enough (%.0f)" % flat_speed())

	await start()
	var post := box(Vector3(0, 20, -24), Vector3(4, 40, 4))
	await ticks(2)
	exo.eye.yaw = 0.35
	want.grapple = true
	await ticks(4)
	exo.eye.yaw = 0.0
	exo.eye.pitch = 0.3
	await ticks(16)
	check(exo.grapple.holding() and exo.grapple.holds(post), "a hook fired a moment before the target is under the crosshair still bites")
	want.grapple = false

	await start()
	# The belt on the exo's back would take the press itself.
	if exo.belt:
		exo.belt.process_mode = Node.PROCESS_MODE_DISABLED
	Input.action_press(&"puck")
	await ticks(2)
	Input.action_release(&"puck")
	await ticks(6)
	check(exo.early(&"puck"), "a gadget's button is remembered for a moment")
	check(not exo.early(&"puck"), "and only once")

func _into_the_wall() -> void:
	await start()
	box(Vector3(0, 10, -8), Vector3(12, 20, 2))
	await ticks(2)
	exo.global_position = Vector3(0, 6, -1.0)
	await ticks(12)
	exo.global_position = Vector3(0, 6, -4.4)
	exo.velocity = Vector3(0, 2, -11)
	want.move = Vector2(0, 1)
	seen.clear()
	await tap(&"jump", 2)
	await ticks(12)
	check(seen.has(&"wall") and not seen.has(&"double"), "jump pressed just before the wall is a wall kick (%s)" % str(seen))
	check(exo.air_jumps == exo.tune.air_jumps, "and the double jump is still there")
	await start()
	exo.global_position.y = 12.0
	await ticks(12)
	seen.clear()
	await tap(&"jump", 2)
	check(seen.size() == 1 and seen[0] == &"double", "with no wall coming the double jump is there at once")

func _hook_and_ram() -> void:
	await start()
	var d := target(Vector3(0, 6, -30), Vector3(5, 10, 5))
	await ticks(2)
	exo.eye.pitch = 0.13
	want.grapple = true
	await ticks(12)
	want.pile = true
	var n := 0
	while exo.global_position.z > -19.0 and n < 120:
		await ticks(1)
		n += 1
	want.pile = false
	n = 0
	while d.of(Hit.PILE).is_empty() and n < 60:
		await ticks(1)
		n += 1
	check(d.of(Hit.PILE).size() > 0 and d.of(Hit.PILE)[0].amount > 170.0,
		"hook, charge on the way, ram: the speed goes into the blow (%.0f)" % (d.of(Hit.PILE)[0].amount if d.of(Hit.PILE).size() > 0 else 0.0))
	check(exo.grapple.holding(), "the hook still holds on to it")
	await ticks(34)
	check(exo.global_position.distance_to(d.global_position) < 8.0, "so the suit stays at the robot")
	await tap(&"pile", 2)
	await ticks(16)
	check(d.of(Hit.SPIKE).size() == 1, "and the next click drives the spike home")
	want.grapple = false

	# The hook in one thing, the ram at another: the cable lets go.
	await start()
	box(Vector3(12, 30, -20), Vector3(4, 4, 4))
	d = target(Vector3(0, 9, -13), Vector3(3, 4, 3))
	await ticks(2)
	exo.global_position = Vector3(0, 8, 0)
	look_at_point(Vector3(12, 29, -18))
	want.grapple = true
	await ticks(14)
	check(exo.grapple.holding(), "hooked to a roof")
	look_at_point(Vector3(0, 9, -13))
	want.pile = true
	await ticks(26)
	look_at_point(d.global_position)
	want.pile = false
	n = 0
	while d.hits.is_empty() and n < 60:
		await ticks(1)
		look_at_point(d.global_position)
		n += 1
	check(d.hits.size() > 0, "from the cable straight into a ram at something else")
	want.grapple = false

func _through_a_wall() -> void:
	await start()
	var w := Paper.new()
	w.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(8, 6, 0.4)
	c.shape = s
	w.add_child(c)
	w.position = Vector3(0, 3, -10)
	place.add_child(w)
	await ticks(2)
	want.pile = true
	await ticks(75)
	exo.air_jumps = 0
	exo.charges = 1.0
	want.pile = false
	await ticks(32)
	check(w.broken, "a full ram breaks the wall")
	check(exo.global_position.z < -10.5, "and the suit goes through it (%.1f)" % exo.global_position.z)
	check(exo.velocity.z < -9.0, "without losing its speed (%.0f)" % -exo.velocity.z)
	check(exo.air_jumps > 0 and exo.charges >= 1.9, "with a jump and a thrust in hand for the other side")

func _slam_and_catch() -> void:
	await start()
	var light := crate(Vector3(2.6, 0.5, -2.0), 300.0, 0.9)
	var heavy := crate(Vector3(-3.4, 0.8, -2.0), 1500.0, 1.5)
	await ticks(5)
	exo.global_position.y = 9.0
	exo.eye.pitch = -1.3
	want.pile = true
	await ticks(18)
	exo.global_position.y = 12.0
	exo.velocity.y = 0.0
	await ticks(2)
	want.pile = false
	var up_l := 0.0
	var up_h := 0.0
	for i in 70:
		await ticks(1)
		up_l = maxf(up_l, light.global_position.y)
		up_h = maxf(up_h, heavy.global_position.y)
	check(up_l > 2.2, "a slam throws loose things up to where a hand can catch them (%.1f m)" % up_l)
	check(up_h > 1.6, "a car too, a little (%.1f m)" % up_h)
	check(Vector2(light.global_position.x, light.global_position.z).length() < 9.0, "and not down the street")

func _guard() -> void:
	# The pile works from behind the plate.
	await start()
	var d := target(Vector3(0, 1.5, -3.6))
	want.plate = true
	await ticks(10)
	want.pile = true
	await ticks(75)
	check(exo.plate.up and exo.pile.level >= 1.0, "the pile charges behind the plate")
	check(exo.plate.covers(), "and the plate still covers")
	want.pile = false
	await ticks(4)
	check(not exo.plate.covers(), "the plate swings aside for the blow")
	await ticks(14)
	check(d.hits.size() == 1 and d.hits[0].amount > 120.0, "and the ram lands")
	await ticks(45)
	check(exo.plate.covers(), "then it covers again, the button was never let go")
	want.plate = false
	await ticks(10)

	# A blow caught in the very moment: the next click is a full ram.
	await start()
	d = target(Vector3(0, 1.5, -3.6))
	want.plate = true
	await ticks(4)
	exo.take_hit(Hit.make(Hit.PILE, 30.0, Vector3(0, 1.5, -2), Vector3(0, 0, 1)))
	want.plate = false
	await ticks(14)
	d.hits.clear()
	await tap(&"pile", 2)
	await ticks(14)
	check(d.of(Hit.PILE).size() > 0 and d.of(Hit.PILE)[0].amount > 130.0, "a blow caught in the very moment loads the pile: the next click is a full ram")
	await ticks(60)
	d.hits.clear()
	await tap(&"pile", 2)
	await ticks(14)
	check(d.of(Hit.PILE).size() + d.of(Hit.SPIKE).size() > 0, "and it is one blow long")

	# What the plate has kept goes out with the fist, or with the burst, never twice.
	await start()
	d = target(Vector3(0, 1.5, -3.6))
	want.plate = true
	await ticks(30)
	exo.take_hit(Hit.make(Hit.SHOT, 70.0, Vector3(0, 1.5, -2), Vector3(0, 0, 1)))
	check(exo.plate.level() > 0.6, "the plate keeps what it caught (%.2f)" % exo.plate.level())
	await tap(&"pile", 2)
	await ticks(12)
	check(d.of(Hit.PILE).size() == 1 and d.of(Hit.PILE)[0].amount > 90.0, "a jab with a full plate hits like a ram")
	check(exo.plate.level() == 0.0, "and the plate is empty then")
	await ticks(10)
	want.plate = false
	await ticks(12)
	check(d.of(Hit.REBOUND).is_empty(), "so there is no burst left")

	await start()
	want.plate = true
	await ticks(30)
	exo.take_hit(Hit.make(Hit.SHOT, 70.0, Vector3(0, 1.5, -2), Vector3(0, 0, 1)))
	await tap(&"pile", 2)
	await ticks(12)
	check(exo.plate.level() > 0.6, "a blow into thin air keeps it")
	want.plate = false
	await ticks(12)

	# What hangs on the hook stays there behind the plate, and the burst does not scatter it.
	await start()
	var car := crate(Vector3(0, 0.9, -14.0), 1400.0, 1.8)
	await ticks(8)
	look_at_point(car.global_position)
	want.grapple = true
	await ticks(60)
	want.plate = true
	await ticks(20)
	check(exo.plate.up and exo.belt.haul.is_active(), "the plate goes up with a car on the hook, and the car stays")
	exo.take_hit(Hit.make(Hit.PILE, 60.0, Vector3(0, 1.5, -2), Vector3(0, 0, 1)))
	want.plate = false
	await ticks(12)
	check(exo.belt.haul.is_active() and car.global_position.distance_to(exo.chest()) < 10.0, "the burst leaves alone what the hook holds")
	check(exo.plate.gave > 0.2, "and says how much it gave (%.2f)" % exo.plate.gave)
	want.grapple = false
	await ticks(20)
	check(exo.plate.gave == 0.0, "for a moment only")

func look_at_point(p: Vector3) -> void:
	var d := (p - exo.eye.eye_now()).normalized()
	exo.eye.yaw = atan2(-d.x, -d.z)
	exo.eye.pitch = asin(clampf(d.y, -1.0, 1.0))

## A wall that breaks at 100 points and is gone then.
class Paper extends StaticBody3D:
	var broken := false

	func take_hit(h: Hit) -> float:
		if h.amount >= 100.0 and not broken:
			broken = true
			h.broke = true
			collision_layer = 0
		return h.amount
