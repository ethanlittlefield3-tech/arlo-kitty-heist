extends PlayRun
## Free play with everything at once: the bot plays while robots keep coming. Finds errors,
## falls through the ground, places one gets stuck in, and what a long fight costs.
## --kinds=bulwark,hornet   --most=4 robots at once   --plans=ram,car   --harm (the exo can die)

func play() -> void:
	var some := kinds()
	some.erase(&"landlord")
	if Game.args.has("kinds"):
		some = names_in("kinds")
	if Game.args.has("plans"):
		bot.plans = names_in("plans")
	var most := int(Game.args.get("most", "4"))
	Game.exo.set(&"no_harm", not Game.args.has("harm"))
	var died := [0]
	Game.robot_died.connect(func(_r: Node3D, _h: Hit) -> void: died[0] += 1)
	bot.on = true
	var came := 0
	var next := 0.0
	while time < seconds:
		if time > next and Game.robots().size() < most and not some.is_empty():
			var k := some[came % some.size()]
			Game.spawn(k, spot_for(k))
			came += 1
			next = time + 4.0
		await ticks(15)
	numbers.robots_came = came
	numbers.robots_beaten = died[0]
	numbers.plans = bot.used
