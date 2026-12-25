extends ReactCase
## A robot stands on its feet until something takes it off them.


func run() -> void:
	await a_robot_whose_floor_goes_falls_lies_and_gets_up_again()
	await a_car_that_is_thrown_into_it_takes_a_robot_off_its_feet()
	await what_is_too_heavy_only_staggers()
	await walking_into_a_wall_does_not_throw_it_over()
	await a_curb_a_small_hole_and_a_low_step_do_not_make_it_fall()
	await a_badly_hurt_robot_limps()


func a_robot_whose_floor_goes_falls_lies_and_gets_up_again() -> void:
	await set_up()
	var deck := post(Vector3(0, 6.0, -24), Vector3(8, 0.5, 8))
	var r := walker(Vector3(0, 6.3, -24), 4000.0)
	await ticks(90)
	check(absf(r.center().y - 6.25 - r.tall) < 0.6 and not r.flung, "A robot stands on a deck as it does on the street (%.1f m)" % r.center().y)
	deck.queue_free()
	var took := await until(func() -> bool: return r.flung, 30)
	check(took >= 0, "When the floor goes it falls")
	var before := r.hull
	took = await until(func() -> bool: return r.react.feet.state == RobotFeet.LIES, 200)
	check(took >= 0 and r.center().y < 4.0, "It lies where it lands")
	check(r.hull < before, "The landing hurts it (%.0f points)" % (before - r.hull))
	check(not r.can_act(), "It can do nothing while it is down")
	took = await until(func() -> bool: return r.react.feet.state == RobotFeet.STANDS and not r.flung, 400)
	check(took >= 0, "It gets up again (after %d ticks)" % took)
	check(r.core.global_basis.y.y > 0.9 and absf(r.center().y - r.tall) < 0.8, "It stands straight again after that")
	await done()


func a_car_that_is_thrown_into_it_takes_a_robot_off_its_feet() -> void:
	await set_up()
	var r := walker(Vector3(0, 0, -24), 3000.0)
	await ticks(60)
	var c := car(Vector3(0, 2.0, -12), 0.0)
	c.linear_velocity = Vector3(0, 1.5, -26)
	var took := await until(func() -> bool: return r.flung, 60)
	check(took >= 0, "A car thrown into a robot takes it off its feet")
	took = await until(func() -> bool: return r.dead or (r.react.feet.state == RobotFeet.STANDS and not r.flung), 500)
	check(took >= 0, "It gets up from that, or it is dead (dead: %s)" % r.dead)
	await done()


func what_is_too_heavy_only_staggers() -> void:
	await set_up()
	var r := walker(Vector3(0, 0, -24), 14000.0)
	await ticks(60)
	var c := car(Vector3(0, 2.0, -12), 0.0)
	c.linear_velocity = Vector3(0, 1.5, -20)
	await ticks(60)
	check(not r.flung, "A robot ten times as heavy as the car stays on its feet")
	await done()


func walking_into_a_wall_does_not_throw_it_over() -> void:
	await set_up()
	post(Vector3(0, 3, -34), Vector3(12, 6, 1))
	var r := walker(Vector3(0, 0, -20), 3000.0)
	r.react.smash = 0.0
	await ticks(30)
	r.walk = Vector3(0, 0, -9)
	await ticks(150)
	check(not r.flung and r.react.feet.state == RobotFeet.STANDS, "Walking into a wall does not throw it over")
	await done()


func a_curb_a_small_hole_and_a_low_step_do_not_make_it_fall() -> void:
	await set_up()
	post(Vector3(-3, 0.35, -24), Vector3(6, 0.7, 8))
	var r := walker(Vector3(-4, 0.75, -24), 3000.0)
	await ticks(60)
	r.walk = Vector3(3, 0, 0)
	var fell := false
	for i in 200:
		fell = fell or r.flung
		await ticks(1)
	check(not fell, "A step of 70 cm does not make it fall")
	check(r.center().x > 3.0, "It walks on after a step")
	await done()


func a_badly_hurt_robot_limps() -> void:
	await set_up()
	var r := walker(Vector3(0, 0, -60), 3000.0)
	await ticks(30)
	r.walk = Vector3(0, 0, 6)
	await ticks(60)
	var well := r.velocity().length()
	r.hull = r.max_hull * 0.12
	await ticks(60)
	var sum := 0.0
	for i in 60:
		sum += r.velocity().length()
		await ticks(1)
	check(sum / 60.0 < well * 0.92, "A badly hurt robot limps (%.1f m/s well, %.1f hurt)" % [well, sum / 60.0])
	await done()
