extends PlayRun
## Breaks the block, building by building, and looks at what that costs: the worst ticks, how
## much is awake, how long until it lies still. --blasts=10 a place.

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	var blasts := int(Game.args.get("blasts", "10"))
	var places := _places()
	numbers.places = places.size()
	await wait(1.0)
	var rest := int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	numbers.awake_at_rest = rest
	result(rest < 40, "The block lies still until somebody touches it", {"awake": rest})
	for i in places.size():
		if i % parts != part:
			continue
		clock.clear()
		var at := places[i]
		var t0 := time
		for b in blasts:
			var a := b * 2.4
			Wreck.blast(at + Vector3(cos(a) * 9.0, 1.5 + float(b % 3), sin(a) * 9.0), 8.0, 420.0, 6000.0, Game.exo)
			await ticks(12)
		var still := -1.0
		while time - t0 < 45.0:
			await ticks(30)
			if Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS) < rest + 12:
				still = time - t0
				break
		var n := clock.numbers()
		n.still_after = snappedf(still, 0.1)
		n.loose = get_tree().get_nodes_in_group(&"loose").size()
		result(still > 0.0, "What fell at %s lies still again" % Vector3i(at), n)

func _places() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in get_tree().get_nodes_in_group(&"building"):
		if b is Node3D:
			out.append((b as Node3D).global_position)
	if out.is_empty():
		out = [Vector3(-48, 0, -44), Vector3(48, 0, -50), Vector3(-52, 0, 46), Vector3(50, 0, 44), Vector3(0, 0, -70)]
	return out
