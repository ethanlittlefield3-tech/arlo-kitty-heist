extends ChallengeCase
## Bring it down: it counts what falls, and nothing before that.

func run() -> void:
	await open(&"bring_down")
	check(absf(ch._stood - ch._standing()) < 100.0, "The block stands by itself")
	_play()
	var won := await over(75.0)
	say_score()
	check(ch.clock >= 60.0, "It is a minute, and what is falling may fall (%d suits lost on the way)" % mode.deaths)
	check(won, "A player who rams columns gets a medal (%d t)" % roundi(ch.score))
	close()

## Goes from column to column of Halden House with the pile driver.
func _play() -> void:
	await bot.press(&"move_forward", 8)
	var house: Breakable = _city.buildings[&"halden"]
	var gone := {}
	while bot.going.call():
		if not exo.alive:
			await get_tree().physics_frame
			continue
		var best := -1
		var d := INF
		for i in house.count:
			if house.state[i] == Breakable.WHOLE and house.role[i] == Breakable.COLUMN and house.level[i] == 0 and not gone.has(i):
				var far := exo.global_position.distance_to(house.middle[i])
				if far < d:
					d = far
					best = i
		if best < 0:
			print("  no column left at %.1f s, %d t" % [ch.clock, roundi(ch.score)])
			house = _city.buildings[&"garage" if house.plan.id == &"halden" else &"exchange"]
			gone.clear()
			await get_tree().physics_frame
			continue
		gone[best] = true
		var at: Vector3 = house.middle[best]
		at.y = exo.global_position.y
		await bot.walk(at, 7.5, 360)
		await bot.turn(at + Vector3.UP * 1.6, 60)
		await bot.press(&"pile", 52)
		await bot.wait(25)
		print("  %5.1f s  column %d, %d t" % [ch.clock, best, roundi(ch.score)])
