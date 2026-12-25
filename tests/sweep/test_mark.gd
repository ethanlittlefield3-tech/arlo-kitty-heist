extends FinishCase
## The mark offers nothing that a press would not do.

func run() -> void:
	var arm := await with_arm()
	if arm == null:
		check(false, "The arm is in the fist")
		return
	var belt: Object = exo.get(&"belt")
	var palm: Object = belt.get(&"palm") if is_instance_valid(belt) else null
	if palm == null:
		check(false, "The exo has a palm")
		return
	# Something light and loose where he looks, away from the robot.
	exo.eye.yaw += PI * 0.5
	await ticks(3)
	var eye := exo.eye.eye_now()
	var c := crate(eye + exo.eye.forward() * 3.5 - Vector3.UP * 0.6, 60.0, 0.6)
	await ticks(20)
	look_at_point(c.global_position)
	await ticks(8)
	var would: Variant = palm.call(&"would_take")
	want.plate = true
	await ticks(40)
	var held: Array = palm.get(&"held")
	check(not (exo.hands.mark.left == &"take" and held.is_empty()), "The mark does not offer 'take' for a press that takes nothing (mark '%s', taken %d)" % [exo.hands.mark.left, held.size()])
	want.plate = false
	await ticks(5)
	place.queue_free()
	await ticks(2)
