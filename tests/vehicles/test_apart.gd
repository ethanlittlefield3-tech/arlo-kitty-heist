extends TestCase
## The Paver and the Hive Truck come apart: what flies, and what is left of them still fights.

var v: Vehicle


func run() -> void:
	yard()
	Game.exo.global_position = Vector3(0, 0, 40)
	await _last_blow()
	await _no_tracks()
	await _one_track()


func _put(kind: StringName, at: Vector3) -> void:
	if is_instance_valid(v):
		v.queue_free()
	await ticks(2)
	v = Game.spawn(kind, at, Vector3.ZERO) as Vehicle
	v.idle = true
	await ticks(40)


## The driver hits a small part with all it has, and that ends it.
func _last_blow() -> void:
	for a: Array in [[&"paver", &"throat"], [&"paver", &"head"], [&"hive_truck", &"nest"], [&"hive_truck", &"eye"]]:
		await _put(a[0], Vector3(0, 0, -20))
		var p := v.part(a[1])
		var all := v.parts.duplicate()
		var way := Vector3(0.2, 0.75, -0.6).normalized()
		Hit.deal(p, Hit.make(Hit.PILE, 90000.0, p.global_position, way, Game.exo, null, 26000.0))
		check(v.dead, "One blow of that size ends the %s" % v.hud_name)
		var from := v.core.global_position
		var fast := 0.0
		var far := 0.0
		for i in 90:
			await ticks(1)
			for q: Variant in all:
				if is_instance_valid(q):
					far = maxf(far, (q as RigidBody3D).global_position.distance_to(from))
					if (q as RobotPart).loose:
						fast = maxf(fast, (q as RigidBody3D).linear_velocity.length())
		check(fast < 25.0 and far < 18.0, "Nothing of it flies off like a shot when that blow lands on its %s (%.0f m/s, %.0f m far)" % [a[1], fast, far])


func _no_tracks() -> void:
	Game.exo.global_position = Vector3(0, 0, -8)
	await _put(&"paver", Vector3(0, 0, -20))
	var p := v as Paver
	for id: StringName in [&"track_l", &"track_r"]:
		p.part(id).break_off(Vector3.UP * 4000.0)
	await ticks(90)
	check(not p.dead and p.part(&"throat").weak, "A Paver without tracks lies there with its throat open")
	p.idle = false
	p._wave_wait = 0.0
	var slams := [0]
	p.acted.connect(func(w: StringName) -> void: slams[0] += int(w == &"wave"))
	for i in 60 * 14:
		await ticks(1)
		if slams[0] > 0:
			break
	check(slams[0] > 0, "Who stands before it is still slammed")
	Game.exo.global_position = Vector3(0, 0, 40)


func _one_track() -> void:
	Game.exo.global_position = Vector3(0, 0, 12)
	await _put(&"paver", Vector3(0, 0, -24))
	var p := v as Paver
	p.part(&"track_l").break_off(Vector3.LEFT * 6000.0)
	p.idle = false
	await ticks(60)
	var from := p.core.global_position
	var far := 0.0
	var turned := 0.0
	var was := p.ahead()
	for i in 60 * 10:
		await ticks(1)
		far = maxf(far, p.core.global_position.distance_to(from))
		turned = maxf(turned, absf(was.signed_angle_to(p.ahead(), Vector3.UP)))
	check(p.dead or far > 2.0 or turned > 0.6, "On one track it still drags itself round (%.1f m, %.0f degrees)" % [far, rad_to_deg(turned)])
