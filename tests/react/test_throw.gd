extends ReactCase
## Robots throw what lies about.


func run() -> void:
	await _car()
	await _hooked_away()
	await _stunned()


func _bench(lifts := 2500.0) -> ReactWalker:
	await set_up()
	Game.arena = y
	var r := walker(Vector3(0, 0.1, -34), 9000.0, Vector3(0, 0, 0))
	r.react.lifts = lifts
	r.react.throw_from = 10.0
	r.react._throw_wait = 0.2
	r.set_target(exo)
	return r


func _car() -> void:
	var r := await _bench()
	var c := car(Vector3(9, 0.5, -34))
	var landed := [Vector3.INF]
	r.react.threw.connect(func(_b: RigidBody3D, at: Vector3) -> void: landed[0] = at)
	var up := await until(func() -> bool: return GadgetKit.middle(c).y > r.center().y + 1.5, 500)
	check(up >= 0, "The player is out of its reach: it lifts a car over its head (%.1f s)" % (up / 60.0))
	check(r.react.with == &"throw" and not r.can_act(), "It is busy with that")
	var gone := await until(func() -> bool: return r.react.throws.count > 0, 200)
	check(gone >= 0, "And throws it")
	var near := INF
	for i in 180:
		await ticks(1)
		near = minf(near, GadgetKit.middle(c).distance_to(exo.global_position + Vector3.UP))
	check(near < 3.5, "Right at the player (%.1f m)" % near)
	check(r.hull >= r.max_hull - 1.0, "Without hurting itself")
	await done()


func _hooked_away() -> void:
	var r := await _bench()
	var c := car(Vector3(6, 0.5, -30))
	await until(func() -> bool: return r.react.throws.state == RobotThrow.Is.AIM, 500)
	check(r.react.throws.state == RobotThrow.Is.AIM, "It takes aim")
	belt.haul.begin(Grip.on(c, GadgetKit.middle(c)))
	var free := await until(func() -> bool: return not r.react.throws.busy(), 90)
	check(free > 5 and free < 60, "The hook takes it out of its hands after a short tug (%.1f s)" % (free / 60.0))
	check(r.stun_left > 0.3 and r.react.throws.count == 0, "The robot stumbles after it")
	await ticks(80)
	check(GadgetKit.middle(c).distance_to(exo.global_position) < 16.0, "And the car hangs on the player's line (%.0f m)" % GadgetKit.middle(c).distance_to(exo.global_position))
	await done()


func _stunned() -> void:
	var r := await _bench()
	var c := car(Vector3(6, 0.5, -30))
	await until(func() -> bool: return r.react.throws.state == RobotThrow.Is.AIM, 500)
	r.stun(2.0)
	await ticks(60)
	check(r.react.throws.count == 0 and not r.react.throws.busy(), "Stunned, it lets the car fall")
	check(r.hull < r.max_hull, "On its own head (%.0f)" % (r.max_hull - r.hull))
	check(is_instance_valid(c), "The car is there for the player")
	await done()
