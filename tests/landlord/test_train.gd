extends TestCase
## The Landlord and the goods train.

func run() -> void:
	var exo: Node3D = yard().exo
	exo.global_position = Vector3(0, 0, -45)
	check(await _lap(false) == 0, "It hears the train, gets off the line and lets it pass")
	var lost := await _lap(true)
	check(lost > 900, "Held on the line, it is hit by the whole train (%d points)" % lost)
	check(lost < 2300, "but a train alone does not end the fight")


## One train over the yard, eleven seconds after the Landlord came to stand on the line.
func _lap(held: bool) -> int:
	var t := BigTrain.new()
	t.line = Curve3D.new()
	t.line.add_point(Vector3(-150, 8.2, 0))
	t.line.add_point(Vector3(150, 8.2, 0))
	t.wait = 6.0
	add_child(t)
	var r: Landlord = Game.spawn(&"landlord", Vector3(0, 0, 2.0))
	r._rest = 9999.0
	var hull := r.hull
	for i in 60 * 18:
		r._rest = 9999.0
		if held and is_instance_valid(r):
			r.stun_left = 1.0
		await ticks(1)
	var lost := roundi(hull - r.hull)
	r.queue_free()
	t.queue_free()
	await ticks(5)
	return lost
