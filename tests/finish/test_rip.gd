extends FinishCase
## Tearing an arm off a robot by hand, holding it, throwing it.

func run() -> void:
	await a_sound_robot()
	await a_reeling_robot()
	await what_may_come_off()
	await nobody_hurts_him()
	await in_the_air()

func a_sound_robot() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	var arm := r.part(&"arm_r")
	look_at_point(middle(arm))
	await ticks(4)
	check(moves.offer(&"left").is_empty(), "A sound robot keeps its arms: there is nothing to tear")
	await guard(6)
	check(exo.hands.left == Hands.GUARD, "so the left hand guards, as ever")
	await ticks(50)
	check(not arm.loose and moves.holding() == null, "and the arm stays on")

func a_reeling_robot() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	var arm := r.part(&"arm_r")
	look_at_point(middle(arm))
	r.stun(3.0)
	await ticks(4)
	check(moves.offer(&"left").get("what") == Hands.TEAR, "A robot that reels can lose an arm: the mark says so when you look at it")
	want.plate = true
	await ticks(2)
	check(moves.busy(), "The left hand's button takes hold of it")
	var took := await until(func() -> bool: return arm.loose, 60)
	want.plate = false
	check(took > 6 and took < 40, "The arm is off in about half a second (%d ticks)" % took)
	check(moves.holding() == arm, "and in the left hand")
	check(not moves.busy(), "and both hands are free again")
	check(not r.dead and r.has(&"arm_l"), "The robot goes on without it")
	near(arm.mass, 480.0, 1.0, "What hung on the arm came along: the whole arm is in the hand")

func what_may_come_off() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	r.stun(5.0)
	look_at_point(middle(r.part(&"leg_r")))
	await ticks(16)
	check(moves.offer(&"left").get("body") != r.part(&"leg_r"), "A part that is marked `never` stays on")
	r.stun_left = 0.0
	var arm := r.part(&"arm_l")
	look_at_point(middle(arm))
	arm.hp = 40.0
	await ticks(16)
	check(moves.offer(&"left").get("body") == arm, "An arm that is half shot off comes off, though the robot does not reel")
	await start(Vector3(0, 0, 9.0))
	r = brute()
	await ticks(5)
	r.stun(3.0)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(4)
	check(moves.offer(&"left").is_empty(), "Out of reach there is nothing to tear")

func nobody_hurts_him() -> void:
	await start(Vector3(0, 0, 3.2))
	var r := brute()
	await ticks(5)
	r.stun(3.0)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(4)
	want.plate = true
	await until(func() -> bool: return moves.busy(), 10)
	await ticks(8)
	exo.take_hit(Hit.make(Hit.SLAM, 60.0, exo.chest(), Vector3.RIGHT, null, null, 4000.0))
	check(exo.hull == 100.0, "Nobody can hurt him while he tears")
	await ticks(6)
	r.die(Hit.make(Hit.BLAST, 10.0, r.center(), Vector3.UP))
	await ticks(2)
	check(not moves.busy(), "The robot dies in his hands: he is let go at once")
	want.plate = false
	await ticks(4)
	exo.take_hit(Hit.make(Hit.SLAM, 10.0, exo.chest(), Vector3.RIGHT))
	check(exo.hull < 100.0, "and can be hurt again")

func in_the_air() -> void:
	await start(Vector3(0, 0, 3.4))
	var r := brute(Vector3(0, 5.0, 0))
	await ticks(5)
	r.stun(3.0)
	exo.global_position = Vector3(0.4, 5.4, 3.4)
	exo.velocity = Vector3(0, 3.0, -4.0)
	exo._leave_floor()
	exo.air_jumps = 0
	await ticks(1)
	look_at_point(middle(r.part(&"arm_r")))
	await ticks(1)
	want.plate = true
	var took := await until(func() -> bool: return moves.holding() != null, 60)
	want.plate = false
	check(took > 0 and exo.global_position.y > 3.5, "It works in the air: he hangs on to the robot (%.1f m up)" % exo.global_position.y)
	check(exo.air_jumps == exo.tune.air_jumps, "and comes away with a jump in hand")
