extends ChallengeCase
## Off the rails: no train before the first move, then one after the other until one comes off.

func run() -> void:
	await open(&"off_rails")
	await ticks(60)
	check(not ch._train.running, "No train comes before the first move")
	await bot.press(&"move_forward", 20)
	await ticks(90)
	check(ch.running and ch._train.running, "It sets out with the first step")
	mode.panel()
	await ticks(10)
	check(not ch._train.running and mode.waiting and ch.clock == 0.0, "Started over before anything broke, the train goes back at once")
	_play()
	var won := await over(110.0)
	say_score()
	check(won, "A player who breaks a pier of the line throws the train off")
	check(ch._train.broken or not ch._train.wrecks.is_empty(), "And the wagons lie about")
	close()

func _play() -> void:
	await bot.press(&"move_forward", 8)
	var line: Breakable = _city.buildings[&"viaduct"]
	while bot.going.call():
		var best := -1
		for i in line.count:
			if line.role[i] in [Breakable.COLUMN, Breakable.CORE] and line.state[i] in [Breakable.WHOLE, Breakable.CUT] and (best < 0 or exo.global_position.distance_to(line.middle[i]) < exo.global_position.distance_to(line.middle[best])):
				best = i
		if best < 0 or not ch._train.whole():
			await get_tree().physics_frame      # the line is open: now it only has to come
			continue
		var at := line.middle[best]
		at.y = 0.1
		await bot.walk(at, 8.0, 300)
		await bot.turn(at + Vector3.UP * 1.8, 60)
		await bot.press(&"pile", 55)
		await bot.wait(30)
		print("  %5.1f s  pier %d state %d, line whole %s, train at %.0f m" % [ch.clock, best, line.state[best], ch._train.whole(), ch._train.at])
