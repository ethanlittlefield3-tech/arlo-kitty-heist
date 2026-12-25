extends PlayRun
## Puts the exo down all over the block and runs it four ways from each place. A place it cannot
## get out of, a fall out of the world or a hole in the ground is a note. --step=20 metres,
## --high: also the roofs and floors.

const RUN := 2.6

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	var places: Array[Vector3] = []
	var step := float(Game.args.get("step", "20"))
	var x := -115.0
	while x <= 115.0:
		var z := -115.0
		while z <= 115.0:
			for y in _levels(x, z):
				places.append(Vector3(x, y + 0.06, z))
			z += step
		x += step
	numbers.places = places.size()
	var stuck := 0
	var tried := 0
	var holes := 0
	for i in places.size():
		if i % parts != part:
			continue
		if time > seconds:
			numbers.ran_out_of_time_at = i
			break
		put(places[i])
		await ticks(12)
		var from := Game.exo.global_position
		if from.y < -1.0:
			holes += 1
			note("there is no ground here", places[i])
			continue
		if not fits(from + Vector3.UP * 0.05):
			continue
		tried += 1
		var far := 0.0
		for d in 4:
			Game.exo.eye.yaw = d * TAU / 4.0 + i * 0.7
			bot.stick(Vector2(0, 1))
			for s in 3:
				await wait(RUN / 3.0)
				bot.press(&"jump", 0.3)
				far = maxf(far, Game.exo.global_position.distance_to(from))
			if far > 9.0:
				break
		bot.rest()
		if far < 3.0:
			stuck += 1
			note("the exo cannot get away from here on foot (four ways, with jumps)", from, "%.1f m" % far)
	result(stuck == 0 and holes == 0, "Nowhere on the block traps the exo", {"tried": tried, "stuck": stuck, "holes": holes})

## The heights one can stand at over a point: the street, and with --high every floor and roof.
func _levels(x: float, z: float) -> Array[float]:
	var out: Array[float] = []
	var from := 140.0
	for i in 14:
		var y := ground(x, z, from)
		if y == -INF:
			break
		if fits(Vector3(x, y + 0.08, z)):
			out.append(y)
		from = y - 0.7
	if not Game.args.has("high") and out.size() > 1:
		return [out[-1]]
	return out
