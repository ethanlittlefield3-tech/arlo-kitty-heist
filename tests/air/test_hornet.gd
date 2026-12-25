extends AirCase
## The Hornet: what it does by itself, and every way to bring it down.

func run() -> void:
	field()
	var h: Hornet = put(&"hornet", Vector3(0, 14, -22))
	await ticks(2)
	for k in 12:
		await ticks(30)
		print("%5.1f do=%d at=%s v=%4.1f up=%.2f sight=%s hull=%.0f push=%s shots=%d rockets=%d hits=%d" % [k * 0.5, h.doing, h.core.global_position.snappedf(0.1), h.core.linear_velocity.length(), h.core.global_basis.y.y, h.sight, h.hull, str(h._push.map(func(x: float) -> int: return int(x))), h.shots_fired, h.rockets_fired, AirShots.here().hit_player])
	check(is_instance_valid(h) and not h.dead, "The Hornet flies")
