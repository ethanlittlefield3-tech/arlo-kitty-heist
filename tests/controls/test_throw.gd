extends YardCase
## One click throws what you hold, and it goes where you look, whatever it leans on.

func run() -> void:
	await _leaning()
	await _behind()

## The hook holds a car against a wall. Thrown at that wall it goes through it: a throw that starts
## with the two touching is still a throw.
func _leaning() -> void:
	var car := await _car_at(Vector3(-2.2, 0, -92.5))
	for i in 60:
		if car.get_colliding_bodies().any(func(b: Node) -> bool: return b is BreakBody):
			break
		exo.global_position.x -= 0.05
		await ticks(6)
	await ticks(30)
	print("  the car hangs at %s, %.1f m/s, the wall is %s" % [GadgetKit.middle(car).snappedf(0.1), car.linear_velocity.length(), "broken" if Lessons.broken(ground.wall) else "whole"])
	check(car.linear_velocity.length() < 1.5 and _past(car) < 0.0 and not Lessons.broken(ground.wall), "Swung there softly a car leans on the wall, and the wall stands")
	await press(&"pile", 3)
	up(&"grapple")
	check(await until(func() -> bool: return Lessons.broken(ground.wall), 1.0), "Thrown at the wall it leans on, it goes through it")
	await ticks(60)
	check(_past(car) > 0.0, "And does not come back at you (%.1f m beyond the wall a second later)" % _past(car))

## The car hangs behind a wall you look at. A click sends it on, away from you: it must not come
## back at you through the wall.
func _behind() -> void:
	var car := await _car_at(Vector3(-5.0, 0, -91.0))
	print("  the car hangs at %s, %.1f m/s, the wall is %s" % [GadgetKit.middle(car).snappedf(0.1), car.linear_velocity.length(), "broken" if Lessons.broken(ground.wall) else "whole"])
	check(_past(car) > 0.5 and not Lessons.broken(ground.wall), "Swung round its end a car hangs behind the wall")
	await press(&"pile", 3)
	up(&"grapple")
	await ticks(6)
	var on := car.linear_velocity.dot(exo.eye.forward())
	check(on > 15.0, "Thrown while you look at the wall, it flies on, away from you (%.0f m/s)" % on)

## Takes the parked car on the hook, stands there and swings it round to the wall, slowly.
func _car_at(at: Vector3) -> RigidBody3D:
	await enter(Vector3(-4.6, 0, -84.0), Yard.LEFT + Vector3(0, 0.8, 0))
	var car := ground.left as RigidBody3D
	down(&"grapple")
	check(await until(func() -> bool: return belt().haul.state == Haul.Is.HOLD, 4.0), "The hook holds a car")
	exo.global_position = Vector3(at.x, Yard.FLOOR + 0.05, at.z)
	exo.reset_physics_interpolation()
	await turn_to(Yard.WALL + Vector3(0, 1.8, 0), 150)
	await ticks(90)
	return car

## Metres beyond the wall, as seen from the exo.
func _past(car: RigidBody3D) -> float:
	return Yard.WALL.x - GadgetKit.middle(car).x
