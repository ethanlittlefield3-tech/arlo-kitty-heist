extends ReactCase
## Robots and other robots.


func run() -> void:
	await _grudge()
	await _stumble()


func _grudge() -> void:
	await set_up()
	Game.arena = y
	var a := walker(Vector3(-8, 0.1, -20))
	var b := walker(Vector3(8, 0.1, -20))
	await ticks(10)
	a.set_target(exo)
	Hit.deal(a.core, Hit.make(Hit.SHOT, 6.0, a.center(), Vector3.LEFT, b))
	await ticks(2)
	check(a.target == exo, "One stray shot is forgiven")
	for i in 5:
		Hit.deal(a.core, Hit.make(Hit.SHOT, 8.0, a.center(), Vector3.LEFT, b))
	await ticks(2)
	check(a.target == b, "Shot at by another robot, it turns on that one")
	await until(func() -> bool: return a.target == exo, 600)
	check(a.target == exo, "After a while it remembers the player")
	for i in 5:
		Hit.deal(a.core, Hit.make(Hit.SHOT, 8.0, a.center(), Vector3.LEFT, b))
	await ticks(2)
	b.die()
	await ticks(3)
	check(a.target == exo, "When the other one is gone it goes back to the player at once")
	await done()


func _stumble() -> void:
	await set_up()
	Game.arena = y
	var low := walker(Vector3(0, 0.1, -20), 6000.0)
	low.tall = 1.3
	await ticks(60)
	low.stun(30.0)
	var r := walker(Vector3(-14, 0.1, -20), 8000.0)
	r.react.smash = 0.0
	await ticks(10)
	r.walk = Vector3(6, 0, 0)
	var fell := await until(func() -> bool: return r.trips > 0, 300)
	check(fell >= 0, "A robot that runs into a fallen one falls over it")
	await done()
