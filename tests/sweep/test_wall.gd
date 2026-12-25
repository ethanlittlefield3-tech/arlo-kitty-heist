extends FinishCase
## No arm is torn off through a wall.

func run() -> void:
	await start(Vector3(0.9, 0, 4.0))
	var r := brute()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	wall.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(10, 8, 0.5)
	c.shape = s
	wall.add_child(c)
	wall.position = Vector3(0, 4, 2.2)
	place.add_child(wall)
	await ticks(6)
	r.stun(3.0)
	await ticks(2)
	var arm := r.part(&"arm_r")
	var at := middle(arm)
	look_at_point(at)
	await ticks(4)
	var eye := exo.eye.eye_now()
	var ray := exo.ray(eye, at)
	var o: Dictionary = moves.offer(&"left")
	check(o.get("what") != Hands.TEAR, "A wall between them: the mark does not offer to tear its arm off (offer %s)" % o.get("what", &"-"))
	await guard()
	var took := await until(func() -> bool: return moves.holding() != null, 60)
	check(took < 0, "And guard does not tear it off through the wall (in the fist after %d ticks: %s; exo at %s, the wall is at z 1.95 to 2.45, the robot at z 0)" % [took, moves.holding().name if moves.holding() else &"nothing", str(exo.global_position.snappedf(0.1))])
	place.queue_free()
	await ticks(2)
