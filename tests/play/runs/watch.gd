extends PlayRun
## Films the bot through the exo's own eye, a picture every --every=1.0 seconds of play.
## Needs a window. --kinds=bulwark --plans=ram,car

func play() -> void:
	if Game.args.has("plans"):
		bot.plans = names_in("plans")
	Game.exo.set(&"no_harm", true)
	for k in names_in("kinds"):
		Game.spawn(k, spot_for(k))
	bot.on = true
	var every := float(Game.args.get("every", "1.0"))
	var i := 0
	while time < seconds:
		await wait(every)
		await shot("watch-%d-%03d" % [int(rng.seed), i])
		numbers["%03d" % i] = "%s, %d draws" % [bot.plan, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]
		i += 1
