extends GadgetBench
## What a gadget takes when its button is pressed: the same answer for all of them.


func run() -> void:
	await set_up()
	post(Vector3(0, 10, -45), Vector3(80, 20, 1))
	var r := robot(Vector3(0, 0.1, -30))
	await ticks(20)
	var eye: Vector3 = exo.cam.global_position
	# Its body is 2.2 m wide: the edge is 1.1 m off its middle.
	var beside := func(deg: float) -> Vector3: return r.center() + Vector3(1.1 + 30.0 * tan(deg_to_rad(deg)), 0, 0)

	look(beside.call(6.0))
	await ticks(5)
	check(_got(null), "Far beside a robot, the wall behind it is what you get")
	look(beside.call(1.8))
	await ticks(5)
	check(_got(r), "Just beside a robot, the robot is what you get")
	look(beside.call(3.2))
	await ticks(5)
	check(_got(r), "and it stays that one while the view slips a little further")
	look(beside.call(6.0))
	await ticks(5)
	check(_got(null), "until it is well off")
	look(beside.call(3.2))
	await ticks(5)
	check(_got(null), "and coming back takes a real aim again")

	var stone := box(r.center() + Vector3(-9.0, 0.0, 0), Vector3(0.4, 0.4, 0.4), 60.0)
	stone.freeze = true
	await ticks(2)
	look(stone.global_position + Vector3(0.6, 0, 0))
	await ticks(5)
	check(_got(null), "A stone beside the crosshair does not get in the way of the wall")
	look(stone.global_position)
	stone.freeze = false
	await ticks(1)
	check(GadgetKit.aim(exo, 60.0).get("collider") == stone, "but right under the crosshair it is the stone")

	var c := car(Vector3(12, 0.6, -28))
	await ticks(20)
	look(c.global_position + Vector3(0, 1.0, 0))
	await ticks(5)
	check(GadgetKit.aim(exo, 60.0).get("collider") == c, "Just over a car, the car")

	post((eye + r.center()) * 0.5, Vector3(3.0, 6.0, 0.4))
	await ticks(3)
	look(beside.call(1.0))
	await ticks(5)
	check(_got(null), "What stands behind a wall cannot be taken")
	await done()


func _got(r: Robot) -> bool:
	var hit := GadgetKit.aim(exo, 60.0)
	return GadgetKit.robot_of(hit.get("collider")) == r
