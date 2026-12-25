extends ExoCase
## A car that spins or flies off madly never takes the suit with it.

const SPIN := 47.0                     ## radians a second: the most the engine lets a body turn
const FLY := 400.0                     ## metres a second: nearly the most it lets one fly

func run() -> void:
	await _under_the_feet()
	await _slips_under()
	await _at_the_edge()
	await _on_the_hook()
	await _hanging_on_it()
	await _two_blows_at_once()

func _car(at: Vector3, kg := 1400.0) -> RigidBody3D:
	var b := crate(at, kg, 1.0)
	((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(1.9, 1.4, 4.4)
	return b

## The most the suit moved in one tick, as metres a second, and the most its speed ever was.
func _worst(n: int, each := func(_i: int) -> void: pass) -> Dictionary:
	var at := exo.global_position
	var out := {moved = 0.0, speed = 0.0, flat = 0.0}
	for i in n:
		each.call(i)
		await ticks(1)
		out.moved = maxf(out.moved, exo.global_position.distance_to(at) * 60.0)
		out.speed = maxf(out.speed, exo.velocity.length())
		out.flat = maxf(out.flat, flat_speed())
		at = exo.global_position
	return out

func _fine(r: Dictionary, most: float) -> bool:
	return r.moved <= most and r.speed <= most

func _under_the_feet() -> void:
	await start()
	var c := _car(Vector3(12, 0.72, 0))
	await ticks(20)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(12, 1.5, -1.6)))
	await ticks(20)
	check(exo.on_foot, "it stands on the car")
	c.angular_velocity = Vector3.UP * SPIN
	var r := await _worst(40, func(i: int) -> void:
		if i < 4:
			c.angular_velocity = Vector3.UP * SPIN)
	check(_fine(r, 30.0), "a car that spins like mad under its feet does not throw it across the city (moved %.0f, speed %.0f m/s)" % [r.moved, r.speed])
	await start()
	c = _car(Vector3(12, 0.72, 0))
	await ticks(20)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(12, 1.5, 0)))
	await ticks(20)
	c.linear_velocity = Vector3(FLY, 0, 0)
	r = await _worst(40)
	check(_fine(r, 30.0), "nor one that shoots away under it (moved %.0f, speed %.0f m/s)" % [r.moved, r.speed])
	# But a thing that goes at a sane speed still carries it.
	await start()
	c = _car(Vector3(12, 0.72, 0), 9000.0)
	await ticks(20)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(12, 1.5, 0)))
	await ticks(20)
	var from := exo.global_position - c.global_position
	for i in 60:
		c.linear_velocity.x = 9.0
		await ticks(1)
	check((exo.global_position - c.global_position).distance_to(from) < 1.2 and exo.global_position.x > 18.0, "a truck that drives on takes it along (%.1f m)" % (exo.global_position.x - 12.0))

## A kite, a wheel, a piece of rubble: for a tick or two it is the floor.
func _slips_under() -> void:
	await start()
	var c := crate(Vector3(12, 0.45, 0), 150.0, 0.9)
	await ticks(20)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(12, 0.95, 0)))
	await ticks(10)
	check(exo.on_foot and exo.global_position.y > 0.8, "it stands on something small")
	c.linear_velocity = Vector3(28, 0, 0)
	var r := await _worst(20)
	check(r.flat < 3.0 and absf(exo.global_position.x - 12.0) < 1.0, "what slips from under the feet in a moment does not take the suit along (%.0f m/s, %.1f m)" % [r.flat, exo.global_position.x - 12.0])

func _at_the_edge() -> void:
	await start()
	var c := _car(Vector3(12, 1.55, -2.4), 9000.0)
	c.freeze = true
	((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(6, 3.0, 2)
	await ticks(5)
	exo.put(Transform3D(Basis.IDENTITY, Vector3(12, 1.2, -0.7)))
	want.move = Vector2(0, 1)
	for i in 40:
		await ticks(1)
		if exo.mantling:
			break
	check(exo.mantling, "it climbs over an edge")
	c.freeze = false
	var r := await _worst(50, func(i: int) -> void:
		if i < 4:
			c.angular_velocity = Vector3.UP * SPIN
			c.linear_velocity = Vector3(FLY, 0, 0))
	check(_fine(r, 30.0), "when that thing whirls away in the middle of it, the suit lets go (moved %.0f, speed %.0f m/s)" % [r.moved, r.speed])

func _on_the_hook() -> void:
	await start()
	var c := _car(Vector3(0, 9, -14), 90000.0)
	c.freeze = true
	c.gravity_scale = 0.0
	((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(6, 6, 6)
	await ticks(5)
	exo.eye.pitch = 0.5
	want.grapple = true
	for i in 60:
		await ticks(1)
		if exo.grapple.holding():
			break
	check(exo.grapple.holding(), "the hook sits in it")
	c.freeze = false
	var r := await _worst(50, func(i: int) -> void:
		if i < 4:
			c.angular_velocity = Vector3.UP * SPIN
			c.linear_velocity = Vector3(0, 0, -FLY))
	check(_fine(r, 60.0) and not exo.grapple.holding(), "a thing that shoots off with the hook in it leaves the hook behind, not the suit in the sky (moved %.0f, speed %.0f m/s)" % [r.moved, r.speed])

func _hanging_on_it() -> void:
	await start()
	var c := _car(Vector3(0, 9, -14), 90000.0)
	c.freeze = true
	c.gravity_scale = 0.0
	((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(6, 6, 6)
	await ticks(5)
	exo.eye.pitch = 0.45
	want.grapple = true
	for i in 200:
		await ticks(1)
		if exo.grapple.hanging:
			break
	check(exo.grapple.hanging, "it hangs on the hook at the thing")
	c.freeze = false
	c.angular_velocity = Vector3.UP * SPIN
	want.jump = true
	var r := await _worst(40)
	check(_fine(r, 60.0), "a leap off a thing that spins is a leap and not a shot (moved %.0f, speed %.0f m/s)" % [r.moved, r.speed])

## Two blasts in one tick, or a slam on top of a dash, after his own move of that tick: whoever reads
## his speed then (a crash, the view, a robot that aims) finds what he really does.
func _two_blows_at_once() -> void:
	await start(Vector3(0, 60, 0))
	exo.kick(Vector3(60, 0, 0))
	exo.kick(Vector3(60, 0, 0))
	check(exo.velocity.length() <= exo.tune.top + 0.01, "two blows in one tick give him his top speed and no more (%.0f m/s)" % exo.velocity.length())
