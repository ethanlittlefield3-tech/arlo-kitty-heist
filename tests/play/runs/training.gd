extends PlayRun
## The scrap yard: a player who does nothing is not held there, one who breaks everything finds it
## put up again, and leaving in the middle of a lesson breaks nothing.

func mode() -> StringName:
	return &"training"

func play() -> void:
	bot.on = false
	var main: Object = get_tree().current_scene
	for i in 200:
		await ticks(1)
		if main.game and is_instance_valid(main.game.get(&"lessons")):
			break
	var game: Object = main.game
	var t := time
	while time - t < 150.0 and is_instance_valid(game.lessons):
		await ticks(20)
	result(not is_instance_valid(game.lessons), "The lessons let go of a player who does nothing", {"secs": snappedf(time - t, 0.1)})
	# Everything in the yard is used up, by hand and by the bot.
	put(Yard.WALL + Vector3(0, 0.2, 9.0))
	bot.on = true
	await wait(minf(seconds, 60.0))
	bot.on = false
	bot.rest()
	for at: Vector3 in [Yard.WALL, Yard.PINS, Yard.HEAP, Yard.LEFT, Yard.RIGHT]:
		Wreck.blast(at + Vector3.UP, 5.0, 900.0, 9000.0, Game.exo)
		await ticks(10)
	await ticks(60)
	var used: Array[StringName] = []
	for s: StringName in game._stations():
		if game._stations()[s].call():
			used.append(s)
	put(Vector3(0, 0.2, 0))
	await wait(16.0)
	var still: Array[StringName] = []
	for s: StringName in game._stations():
		if game._stations()[s].call():
			still.append(s)
	result(used.size() > 2 and still.is_empty(), "What was broken in the yard stands there again", {"used": used, "still broken": still})
	# The key for it in the middle of a fresh lesson.
	Menu.emit_signal(&"restart")
	for i in 900:
		await get_tree().process_frame
		main = get_tree().current_scene
		if main and main.get(&"game") and is_instance_valid(main.game.get(&"lessons")):
			break
	await wait(3.0)
	main.game.panel()
	await wait(1.5)
	result(not is_instance_valid(main.game.lessons) and Game.exo.get(&"no_harm") == false, "The lessons can be skipped", {"no_harm": Game.exo.get(&"no_harm")})
