extends ExoCase
## What the suit stands on carries it, as long as it moves like something to stand on.

func run() -> void:
	await _wing_whips_away()
	await _crate_is_blown_away()
	await _riding()

## A plate of `kg` under the boots, which stand on it.
func _on(kg: float, size := Vector3(3.0, 0.3, 3.0), layer := Layers.LOOSE) -> RigidBody3D:
	await start()
	var b := RigidBody3D.new()
	b.mass = kg
	b.gravity_scale = 0.0
	b.collision_layer = layer
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = Vector3(0, 0.2, 0)
	place.add_child(b)
	exo.global_position = Vector3(0, 0.4, 0)
	await ticks(20)
	return b

## The fastest and the farthest the suit goes in the next `n` ticks.
func _watch(n: int) -> Vector2:
	var from := exo.global_position
	var out := Vector2.ZERO
	for i in n:
		await ticks(1)
		out = Vector2(maxf(out.x, exo.velocity.length()), maxf(out.y, exo.global_position.distance_to(from)))
	return out

func _wing_whips_away() -> void:
	var wing := await _on(14.0, Vector3(3.0, 0.3, 3.0), Layers.ROBOTS)
	check(exo.on_foot and exo.global_position.y > 0.3, "it stands on a robot's wing")
	wing.linear_velocity = Vector3(90.0, 40.0, 60.0)
	var got := await _watch(30)
	check(got.x < 8.0 and got.y < 1.5, "a wing that whips away under the boots leaves them where they are (%.0f m/s, %.1f m)" % [got.x, got.y])

func _crate_is_blown_away() -> void:
	var crate_ := await _on(200.0)
	check(exo.on_foot and exo.global_position.y > 0.3, "it stands on a crate")
	crate_.linear_velocity = Vector3(45.0, 12.0, 0.0)
	var got := await _watch(30)
	check(got.x < 8.0 and got.y < 1.5, "and so does a crate that a blast throws (%.0f m/s, %.1f m)" % [got.x, got.y])

func _riding() -> void:
	for pair: Array in [[1500.0, 25.0, "a car"], [60.0, 6.0, "a balloon's cloth"]]:
		var b := await _on(pair[0], Vector3(8.0, 0.3, 8.0), Layers.ROBOTS)
		for i in 30:
			b.linear_velocity = Vector3(pair[1] * (i + 1) / 30.0, 0.0, 0.0)
			await ticks(1)
		var from := exo.global_position
		await ticks(30)
		var went := exo.global_position.x - from.x
		near(went, pair[1] * 0.5, pair[1] * 0.08, "%s that goes %.0f m/s takes along who stands on it" % [pair[2], pair[1]])
		want.jump = true
		await ticks(2)
		want.jump = false
		await ticks(8)
		check(exo.velocity.x > pair[1] * 0.7, "and a jump off it keeps its speed (%.1f m/s)" % exo.velocity.x)
