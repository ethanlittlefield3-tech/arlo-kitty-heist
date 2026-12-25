extends ExoCase
## Thrust: a tap is a dash, holding goes on burning. Three quick ones, then each has a short timer
## of its own, and in free flight none comes back.

func run() -> void:
	await _a_tap()
	await _holding()
	await _steering()
	await _up()
	await _three_and_a_timer()
	await _in_free_flight()
	await _what_gives_one_back()
	await _nothing_left()

func _a_tap() -> void:
	await start()
	exo.global_position.y = 30.0
	await ticks(12)
	exo.charges = 3.0
	await tap(&"thrust", 12)                      # a slow finger: 0.2 s
	check(exo.charges >= 1.99, "a tap, also a slow one, costs one charge (%.2f left)" % exo.charges)
	check(not exo.burning, "and does not go on burning")

func _holding() -> void:
	await start()
	want.thrust = true
	await ticks(30)
	check(exo.burning, "holding thrust goes on burning after the burst")
	var slowest := 99.0
	var ticks_burning := 0
	while exo.burning and ticks_burning < 200:
		ticks_burning += 1
		slowest = minf(slowest, flat_speed())
		await ticks(1)
	check(slowest > 14.5, "and never falls back to running speed meanwhile (%.1f m/s)" % slowest)
	var all := 30 + ticks_burning
	check(all > 60 and all < 110, "a full tank lasts one to two seconds (%.2f s)" % (all / 60.0))
	check(exo.charges < 0.05, "then the tank is empty (%.2f)" % exo.charges)
	await ticks(60)
	check(not exo.burning and exo.bursting <= 0.0, "it does not start again by itself while the button stays down")
	check(exo.charges > 0.5, "and the tank fills again")
	want.thrust = false

	await start()
	want.thrust = true
	await ticks(30)
	want.thrust = false
	await ticks(1)
	check(not exo.burning, "letting go ends it at once")
	check(exo.charges > 1.4, "and it cost only the time it burned (%.2f left)" % exo.charges)

func _steering() -> void:
	await start()
	want.thrust = true
	want.move = Vector2(0, 1)
	await ticks(24)
	want.move = Vector2(1, 0)
	await ticks(24)
	check(exo.velocity.x > 12.0 and absf(exo.velocity.z) < 6.0, "while it burns the stick steers it (%.0f, %.0f)" % [exo.velocity.x, exo.velocity.z])
	want.thrust = false
	want.move = Vector2.ZERO

	await start()
	exo.global_position.y = 40.0
	await ticks(2)
	exo.velocity = Vector3(0, 0, -30)
	want.thrust = true
	await ticks(36)
	want.thrust = false
	check(flat_speed() > 26.0, "burning never makes a fast suit slower (%.0f m/s)" % flat_speed())

func _up() -> void:
	await start()
	exo.eye.pitch = 1.3
	want.thrust = true
	var top := 0.0
	for i in 130:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	want.thrust = false
	check(top > 13.0 and top < 24.0, "looking up and holding it climbs four floors, not a tower (%.1f m)" % top)

## Somebody hammers the button, ten presses a second. How many dashes come of it?
func _hammer(seconds: float) -> int:
	var n := [0]
	var count := func(_d: Vector3, _left: int) -> void: n[0] += 1
	exo.thrusted.connect(count)
	for i in int(seconds * 60.0):
		want.thrust = i % 6 < 3
		await ticks(1)
	want.thrust = false
	exo.thrusted.disconnect(count)
	return n[0]

func _three_and_a_timer() -> void:
	await start()
	want.move = Vector2(0, 1)
	var n := await _hammer(1.1)
	check(n == 3, "on the ground the button gives three quick dashes and then stops (%d)" % n)
	n = await _hammer(5.0)
	check(n >= 3 and n <= 5, "after that one at a time, each a little over a second after the last (%d in five seconds)" % n)
	want.move = Vector2.ZERO
	exo.charges = 0.0
	await ticks(60)
	check(exo.charges < 1.0, "a second is not enough for a new one (%.2f)" % exo.charges)
	await ticks(24)
	check(exo.charges >= 1.0, "a second and a half is (%.2f)" % exo.charges)
	await ticks(200)
	near(exo.charges, 3.0, 0.01, "and all three are there again within five")

func _in_free_flight() -> void:
	await start()
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 260, 0)))
	await ticks(2)
	exo.charges = 3.0
	var n := await _hammer(4.5)
	check(not exo.on_foot, "a long fall")
	check(n == 3, "in the air there are three dashes, however long the flight is (%d)" % n)
	check(exo.charges < 0.01, "and nothing comes back on the way (%.2f)" % exo.charges)
	near(exo.hud_state().thrust_wait, -1.0, 0.001, "the display is told that no timer runs")
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
	await ticks(30)
	check(exo.charges > 0.2, "on the ground the timer starts again (%.2f)" % exo.charges)
	near(exo.hud_state().thrust_wait, (1.0 - exo.charges) * exo.tune.refill, 0.03, "and the display knows how long it takes")

func _what_gives_one_back() -> void:
	await start()
	box(Vector3(0, 30, -30), Vector3(6, 6, 6))
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 20, 0)))
	await ticks(2)
	exo.eye.pitch = 0.27
	want.grapple = true
	await ticks(20)
	check(exo.grapple.holding(), "it hangs on the cable")
	exo.charges = 0.0
	await ticks(60)
	check(exo.charges > 0.4 and exo.charges < 0.9, "hanging on the cable they come back too, a little slower (%.2f after a second)" % exo.charges)
	want.grapple = false

	await start()
	box(Vector3(0, 30, -3.0), Vector3(30, 60, 1))
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 40, -1.9)))
	want.move = Vector2(0, 1)
	await ticks(20)
	exo.charges = 0.0
	await ticks(60)
	check(exo.scrape and exo.charges > 0.4, "and sliding down a wall (%.2f)" % exo.charges)
	want.jump = true
	await ticks(2)
	want.jump = false
	check(seen.has(&"wall") and exo.charges >= 1.4, "a kick off the wall gives one at once (%.2f)" % exo.charges)
	exo.charges = 0.0
	exo.bounce()
	check(exo.charges >= 1.0, "and so does coming down on somebody's head")

func _nothing_left() -> void:
	await start()
	exo.put(Transform3D(Basis.IDENTITY, Vector3(0, 60, 0)))
	await ticks(4)
	exo.charges = 0.9
	exo.velocity = Vector3.ZERO
	var no := [0]
	exo.thrust_refused.connect(func() -> void: no[0] += 1)
	await tap(&"thrust", 2)
	await ticks(20)
	check(flat_speed() < 2.0 and exo.charges == 0.9, "less than a whole one is none")
	check(no[0] == 1, "and the display hears once that the press was for nothing (%d)" % no[0])
