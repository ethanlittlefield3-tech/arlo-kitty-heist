extends ExoCase
## What the suit sounds like by itself: wind, servos, the alarm, the pile that is ready again.

func run() -> void:
	Fx.set_script(load("res://tests/exo/ear.gd"))
	await _wind()
	await _servos()
	await _alarm()
	await _words()

func _loud(cue: StringName) -> float:
	return maxf(0.0, Fx.call(&"level", cue))

func _wind() -> void:
	await start()
	await ticks(20)
	check(_loud(&"wind") < 0.02, "a suit that stands still hears no wind")
	want.move = Vector2(0, 1)
	await ticks(60)
	check(_loud(&"wind") < 0.15, "and next to none at a run (%.2f)" % _loud(&"wind"))
	want.move = Vector2.ZERO
	exo.global_position.y = 200.0
	await ticks(2)
	exo.velocity = Vector3(0, 0, -25)
	await ticks(20)
	var some := _loud(&"wind")
	exo.velocity = Vector3(0, 0, -48)
	await ticks(20)
	check(some > 0.2 and _loud(&"wind") > some + 0.2, "the faster it flies the louder the wind (%.2f, then %.2f)" % [some, _loud(&"wind")])
	exo.no_harm = false
	exo.take_hit(Hit.make(Hit.BLAST, 99999.0, exo.global_position, Vector3.UP))
	await ticks(90)
	check(_loud(&"wind") < 0.05, "and it is over with the suit")

func _servos() -> void:
	await start()
	await ticks(20)
	check(_loud(&"servo") < 0.02, "the servos are quiet while nothing moves")
	for i in 14:
		want.turn = Vector2(0.09, 0.0)
		await ticks(1)
	var turning := _loud(&"servo")
	want.turn = Vector2.ZERO
	check(turning > 0.3, "they whine as the suit swings round (%.2f)" % turning)
	await ticks(40)
	check(_loud(&"servo") < 0.05, "and stop with it (%.2f)" % _loud(&"servo"))
	for i in 14:
		want.turn = Vector2(0.004, 0.0)
		await ticks(1)
	want.turn = Vector2.ZERO
	check(_loud(&"servo") < 0.12, "careful aiming makes no noise (%.2f)" % _loud(&"servo"))

func _alarm() -> void:
	await start()
	exo.hull = exo.tune.hull * 0.6
	await ticks(10)
	check(int(Fx.call(&"running", &"hull_low")) == 0, "no alarm with more than half the hull left")
	exo.hull = exo.tune.hull * 0.2
	await ticks(10)
	check(int(Fx.call(&"running", &"hull_low")) == 1, "one alarm runs when little hull is left")
	exo.hull = exo.tune.hull * 0.32
	await ticks(10)
	check(int(Fx.call(&"running", &"hull_low")) == 1, "it does not go on and off at the border")
	exo.hull = exo.tune.hull * 0.5
	await ticks(10)
	check(int(Fx.call(&"running", &"hull_low")) == 0, "and stops when the hull is back")

func _words() -> void:
	await start()
	var cues: Array = Fx.get(&"cues")
	cues.clear()
	want.pile = true
	await ticks(80)
	want.pile = false
	await ticks(6)
	check(not cues.has(&"driver_reload"), "nothing says ready while the blow is still under way")
	await ticks(60)
	check(cues.count(&"driver_reload") == 1, "after a charged blow the pile says once that it is ready again")
	cues.clear()
	await tap(&"pile", 2)
	await ticks(40)
	check(cues.count(&"driver_reload") == 0, "a jab is over too quickly for that")
	exo.hull = exo.tune.hull - 1.0
	exo._since_hurt = 99.0
	cues.clear()
	await ticks(30)
	check(cues.count(&"repair") == 1, "a hull that is whole again says so once")
	cues.clear()
	exo.respawn(exo.global_transform)
	await ticks(4)
	check(cues.count(&"respawn") == 1, "and so does a suit that is switched on again")
