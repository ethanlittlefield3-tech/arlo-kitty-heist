extends ChallengeCase
## Strike: every heap stands by itself until it is hit, and a player who aims well clears all five.

const BEHIND := 3                 ## this one takes going through the wall

func run() -> void:
	await open(&"strike")
	for i in ch.HEAPS.size():
		if i > 0:
			ch.at = i
			ch._stack()
		await ticks(150)
		check(ch.heap.size() == 10 and ch.heap.all(func(b: Variant) -> bool: return not ch._down(b)), "Heap %d stands on its place until something hits it" % (i + 1))
		var mid := _middle()
		var eye := ch.start_spot().origin + Vector3.UP * 2.1
		var hit := Phys.ray(self, eye, mid + Vector3.UP * 1.5, Layers.WORLD)
		if i == BEHIND:
			check(not hit.is_empty() and (Yard.WALL - (hit.position as Vector3)).length() < 8.0, "Heap %d stands behind the brick wall and nothing else" % (i + 1))
		else:
			check(hit.is_empty(), "Heap %d can be seen from the start%s" % [i + 1, "" if hit.is_empty() else ": behind " + str(hit.collider)])
		check(Phys.ray(self, eye, ch._point.global_position, Layers.WORLD).is_empty(), "And so can the arrow over it")
	ch.at = 0
	ch._stack()
	await ticks(30)
	var low: float = ch.foot.y
	ch.rewind()
	check(absf(ch.foot.y - low) < 0.05, "Started over, the first heap stands on the ground, not on the old one")
	await ticks(60)
	check(ch.at == 0 and ch.cars.all(func(c: Variant) -> bool: return is_instance_valid(c)), "Started over, the first heap and all the cars are there again")
	_play()
	var won := await over(150.0)
	say_score()
	check(ch.at == ch.HEAPS.size(), "A player who aims well clears all five heaps (%d of 5, %d throws)" % [ch.at, ch.throws])
	check(won, "And that is worth a medal")
	close()

func _middle() -> Vector3:
	return ch.foot + Vector3.UP * 1.9

func _play() -> void:
	await bot.press(&"move_forward", 8)
	var on := -1
	var misses := 0
	while bot.going.call():
		if ch._wait > 0.0 or ch.heap.is_empty():
			await get_tree().physics_frame
			continue
		if ch.at != on:
			on = ch.at
			misses = 0
			print("  %5.1f s  heap %d, %d throws so far" % [ch.clock, on + 1, ch.throws])
		var car: Node3D = null
		for c: Variant in ch.cars:
			if is_instance_valid(c) and (car == null or exo.global_position.distance_to(c.global_position) < exo.global_position.distance_to(car.global_position)):
				car = c
		if car == null or not await bot.hook(car):
			bot.up(&"grapple")
			await bot.wait(10)
			continue
		await bot.wait(10)
		await bot.throw_at(_middle())
		await bot.wait(75)
		misses += 1
		if misses > 6:
			print("  gives up on heap %d" % (on + 1))
			return
