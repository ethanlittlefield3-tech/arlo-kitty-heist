extends PlayRun
## Stands loose things in the middle of the plaza and lets a train set off: nothing may fly.

func play() -> void:
	bot.on = false
	var train := Game.city.find_child("Train", true, false) if is_instance_valid(Game.city) else null
	if train == null or not train.has_method(&"call_now"):
		result(false, "There is a train")
		return
	put(Vector3(60, 0.2, -60))
	var things: Array[RigidBody3D] = []
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and b.mass < 3000.0 and b.global_position.y < 4.0 and things.size() < 12:
			var i := things.size()
			b.global_transform = Transform3D(b.global_basis, Vector3((i % 4 - 1.5) * 3.0, 1.5 + (i / 4) * 2.5, (i / 4 - 1) * 5.0))
			b.linear_velocity = Vector3.ZERO
			b.sleeping = false
			things.append(b)
	await ticks(120)
	train.call(&"call_now")
	var fastest := {}
	for k in 20:
		await ticks(1)
		for i in things.size():
			if is_instance_valid(things[i]):
				fastest[i] = maxf(fastest.get(i, 0.0), things[i].linear_velocity.length())
	var thrown := fastest.values().filter(func(v: float) -> bool: return v > 20.0).size()
	result(things.size() > 5 and thrown == 0, "A train that sets off throws nothing in the plaza", {"things": things.size(), "thrown": thrown, "fastest": snappedf(fastest.values().max(), 1.0)})
