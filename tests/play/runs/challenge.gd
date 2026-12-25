extends PlayRun
## Every challenge from its first move to its card. A ring line is flown by hand from ring to ring:
## it has to count every ring, give a medal, start again at once, and never have a ring in a wall.

func mode() -> StringName:
	return StringName("challenge/" + str(Game.args.get("id", ChallengeList.ROWS[0].id)))

func play() -> void:
	bot.on = false
	var main: Object = get_tree().current_scene
	while main.game == null or main.game.ch == null or not main.game.waiting:
		await ticks(1)
	var ch: Node = main.game.ch
	if ch.get(&"rings") == null:
		note("no way to play this challenge here yet", Vector3.ZERO, str(mode()))
		return
	var walls: Array[String] = []
	var space := Game.exo.get_world_3d().direct_space_state
	for i in ch.rings.size():
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 1.0
		q.shape = ball
		q.transform.origin = ch.rings[i].global_position
		q.collision_mask = Layers.WORLD | Layers.FIELD
		var hit := space.intersect_shape(q, 1)
		if not hit.is_empty():
			walls.append("%d in %s" % [i + 1, path_of(hit[0].collider)])
	result(walls.is_empty(), "Every ring can be flown through", {"in a wall": walls})
	for lap in 2:
		await _fly(ch, 28.0 if lap == 0 else 45.0)
		result(ch.next == ch.rings.size() and not ch.running, "Every ring counts, lap %d" % (lap + 1), {"rings": ch.next, "of": ch.rings.size(), "clock": snappedf(ch.clock, 0.1), "medal": main.game.medal, "best": main.game.new_best})
		for i in 900:
			await get_tree().process_frame
			if Menu.is_open():
				break
		var card: String = "none" if not Menu.is_open() else str((Menu.page.get_script() as Script).get_global_name())
		result(card == "MenuEnd", "The card comes, lap %d" % (lap + 1), {"menu": card})
		if lap == 0:
			Menu.again()
			for i in 1200:
				await get_tree().process_frame
				main = get_tree().current_scene
				if main and main.get(&"game") and main.game.ch and main.game.waiting:
					break
			ch = main.game.ch

func _fly(ch: Object, speed: float) -> void:
	var e := Game.exo
	for g: Node3D in ch.rings:
		var way := -g.global_basis.z
		for goal: Vector3 in [g.global_position - way * 2.0, g.global_position + way * 2.0]:
			goal.y -= 1.44
			for i in 600:
				var to := goal - e.global_position
				if to.length() < 1.0:
					break
				e.global_position += to.limit_length(speed / 60.0)
				e.set(&"velocity", to.normalized() * 4.0)
				await ticks(1)
