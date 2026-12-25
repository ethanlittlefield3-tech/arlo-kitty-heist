extends PlayRun
## Respawns the exo again and again while it stands on or runs into something loose: neither the
## thing nor the exo may fly off. (Jolt takes a far move of a touching body for a very fast one.)

const TRIES := 60
const THING_MAX := 40.0
const EXO_MAX := 30.0

func play() -> void:
	bot.on = false
	var e := Game.exo
	var bad := 0
	var tried := 0
	var worst_thing := 0.0
	var worst_exo := 0.0
	var places := street()
	for i in TRIES:
		var thing := _pick()
		if thing == null:
			break
		var mid := thing.to_global(thing.center_of_mass)
		var top := Phys.ray(e, mid + Vector3.UP * 6.0, mid, Layers.LOOSE)
		if not top:
			continue
		put(top.position + Vector3(rng.randf_range(-0.4, 0.4), 0.5, rng.randf_range(-0.4, 0.4)), rng.randf() * TAU)
		await ticks(20)
		bot.stick(Vector2(0, 1))
		await ticks(rng.randi_range(3, 14))
		bot.rest()
		var from := e.global_position
		put(places[rng.randi() % places.size()] + Vector3.UP * 0.1)
		var thing_speed := 0.0
		var exo_speed := 0.0
		for k in 10:
			await ticks(1)
			exo_speed = maxf(exo_speed, e.velocity.length())
			if is_instance_valid(thing):
				thing_speed = maxf(thing_speed, thing.linear_velocity.length())
		tried += 1
		worst_thing = maxf(worst_thing, thing_speed)
		worst_exo = maxf(worst_exo, exo_speed)
		if thing_speed > THING_MAX or exo_speed > EXO_MAX:
			bad += 1
			note("a respawn off a loose thing throws it, or the exo", from, "thing %.0f m/s, exo %.0f m/s" % [thing_speed, exo_speed])
	result(tried > 20 and bad == 0, "A respawn off a loose thing throws neither it nor the exo", \
			{"tried": tried, "bad": bad, "thing_max": snappedf(worst_thing, 1.0), "exo_max": snappedf(worst_exo, 1.0)})

func _pick() -> RigidBody3D:
	var all: Array[RigidBody3D] = []
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and b.mass > 400.0 and b.global_position.y < 4.0 and b.global_position.length() < 130.0:
			all.append(b)
	return all[rng.randi() % all.size()] if all.size() > 0 else null
