extends HandsCase
## What the guard is worth: hold it up, look at who hits you, and it stops the blow.

func run() -> void:
	await start()
	var front := target(Vector3(0, 1.6, -12.0))
	var back := target(Vector3(0, 1.6, 12.0))
	exo.eye.pitch = 0.0
	down(&"guard")
	await ticks(30)
	check(exo.plate.up, "The guard is up")
	check(_lost(Vector3.BACK, front) == 0.0, "It stops a blow from the front")
	check(_lost(Vector3.FORWARD, back) > 0.0, "A blow in the back goes past it")
	for lean: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT]:
		check(_lost((Vector3.UP + lean * 0.35).normalized(), front) == 0.0, "It stops what a robot in front of you sends up out of the street, whichever way that leans")
	check(_lost(Vector3.DOWN, front) == 0.0, "And what it brings down on your head")
	check(_lost(Vector3.UP, back) > 0.0, "The same from a robot behind you goes past it")
	check(_lost(Vector3.UP, null) > 0.0, "And so does what nobody dealt")
	check(_lost(Vector3.FORWARD, front) > 0.0, "What a robot in front of you blows up behind you still hits you in the back")
	up(&"guard")
	await ticks(30)
	check(_lost(Vector3.UP, front) > 0.0, "With the guard down it hits")

## What the hull loses by a blow that travels this way.
func _lost(dir: Vector3, by: Node) -> float:
	exo.hull = exo.tune.hull
	exo.plate.stored = 0.0
	Hit.deal(exo, Hit.make(Hit.SLAM, 16.0, exo.global_position, dir, by, null, 0.0))
	return exo.tune.hull - exo.hull
