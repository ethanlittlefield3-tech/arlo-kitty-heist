extends ChallengeCase
## Give it back: the signs can be seen and hit from the start, and a player with a quick eye gets a medal.

func run() -> void:
	await open(&"give_back")
	for i in ch.signs.size():
		var b: Bullseye = ch.signs[i]
		var hit := Phys.ray(self, ch.start_spot().origin + Vector3.UP * 2.1, b.middle(), Layers.WORLD | Layers.LOOSE)
		check(hit.is_empty() or hit.collider == b, "Sign %d can be hit from the start%s" % [i + 1, "" if hit.is_empty() or hit.collider == b else ": behind " + str(hit.collider)])
	check(ch.signs.filter(func(b: Bullseye) -> bool: return b.up).size() == 3, "Three signs stand at a time")
	_play()
	var won := await over(75.0)
	say_score()
	check(ch.caught >= 10, "A player who holds the guard up catches most barrels (%d)" % ch.caught)
	check(won, "And with a quick eye it is worth a medal (%d signs)" % roundi(ch.score))
	check(absf(ch.clock - 60.0) < 0.1, "It is over after a minute")
	check(ch.rewind() and ch.signs.filter(func(b: Bullseye) -> bool: return b.up).size() == 3, "Started over, three signs stand again")
	close()

func _play() -> void:
	await bot.press(&"move_back", 8)
	while bot.going.call():
		bot.down(&"guard")
		for i in 260:
			if not bot.going.call() or not bot.belt().palm.held.is_empty():
				break
			bot.look(ch._machine.global_position + Vector3(0, 1.8, 0))
			await get_tree().physics_frame
		var best: Bullseye = null
		for b: Bullseye in ch.signs:
			if b.up and (best == null or b.middle().distance_to(exo.global_position) < best.middle().distance_to(exo.global_position)):
				best = b
		if best and await bot.turn(best.middle(), 60):
			await bot.wait(4)
		bot.up(&"guard")
		await bot.wait(8)
