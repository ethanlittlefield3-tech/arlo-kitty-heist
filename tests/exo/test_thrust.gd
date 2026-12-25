extends ExoCase
## Thrust: a tap is a burst, holding goes on burning, and there is always something in it.

func run() -> void:
	await _a_tap()
	await _holding()
	await _steering()
	await _up()
	await _little_left()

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

func _little_left() -> void:
	await start()
	exo.global_position.y = 30.0
	await ticks(12)
	exo.charges = 0.5
	exo.velocity = Vector3.ZERO
	await tap(&"thrust", 2)
	var weak := flat_speed()
	check(weak > 12.0 and weak < 22.0, "half a charge gives a smaller burst at once (%.0f m/s)" % weak)
	check(exo.charges < 0.1, "and uses it up")
	await ticks(30)
	exo.velocity = Vector3.ZERO
	exo.charges = 0.02
	await tap(&"thrust", 2)
	check(flat_speed() < 2.0, "with nothing in the tank there is no burst")
