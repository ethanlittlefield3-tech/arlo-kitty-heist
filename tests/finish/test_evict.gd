extends FinishCase
## The Landlord: his hand goes into its heart and comes out with what burns in there.

var r: Landlord

## On its knees, nearly done for, and he stands on its deck, `side` metres beside the heart.
func aboard(side := Vector3(3.6, 0, 0.2)) -> void:
	await start(Vector3(0, 0, 40))
	r = (load("res://robots/landlord/landlord.tscn") as PackedScene).instantiate()
	place.add_child(r)
	r._rest = 9999.0
	await ticks(5)
	r.kneel()
	r.hull = r.max_hull * 0.12
	await until(func() -> bool: return r.core.global_position.y < Landlord.KNELT + 0.3 and r.heart_open > 0.9, 240)
	exo.global_position = r.heart.global_transform * side
	exo.velocity = Vector3.ZERO
	await ticks(4)
	look_at_point(r.heart.global_transform * Vector3(0, 1.4, 0))
	await ticks(3)

func run() -> void:
	await from_where()
	await the_end()

func from_where() -> void:
	await aboard()
	var o := moves.offer(&"right")
	check(o.get("what") == Hands.FINISH and o.get("body") == r, "On its deck, at its open heart, left click ends it")
	check((o.get("at", Vector3.INF) as Vector3).distance_to(r.heart.global_transform * Vector3(0, 1.4, 0)) < 1.3, "The mark is on the heart")
	exo.eye.yaw += PI
	await ticks(3)
	check(moves.offer(&"right").is_empty(), "Not with his back to it")
	exo.global_position = r.legs[0].foot.global_position + Vector3(-3.0, 0.2, -3.0)
	exo.velocity = Vector3.ZERO
	await ticks(6)
	look_at_point(r.heart.global_position)
	await ticks(3)
	check(moves.offer(&"right").is_empty(), "and not from the street, where his arms do not reach")

func the_end() -> void:
	for side: Vector3 in [Vector3(3.6, 0, 0.2), Vector3(0.4, 0, -3.4)]:
		await aboard(side)
		exo.hull = 100.0
		var last: Array[Hit] = []
		r.died.connect(func(h: Hit) -> void: last.append(h))
		await click()
		var took := await until(func() -> bool: return r.dead, 150)
		check(took > 50 and took < 105, "It takes a second and a half, and is the longest of all (%.2f s)" % (took / 60.0))
		check(last.size() == 1 and last[0] != null and last[0].by == exo and r.get_meta(&"way", &"") == &"finish", "He gets the credit, as a way of its own")
		await until(func() -> bool: return not moves.busy(), 30)
		check(moves.holding() != null and float(moves.holding().get_meta(&"rip_blast", 0.0)) >= 300.0, "Its heart is in his left hand, and hot")
		await until(func() -> bool: return r._crushed, 120)
		var p := r.on_deck(exo)
		check(absf(p.x) > 5.4 or absf(p.z) > 6.4 or p.y > 3.0, "He is out from under the house when it comes down (%.1f, %.1f)" % [p.x, p.z])
		await ticks(120)
		check(exo.alive and exo.hull > 60.0, "and whole (%.0f)" % exo.hull)
