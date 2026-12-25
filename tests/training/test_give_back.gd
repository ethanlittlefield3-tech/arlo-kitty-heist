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
	print("  %d thrown at it, %d caught, %d sent back, %d signs hit" % [_came, ch.caught, _sent, roundi(ch.score)])
	check(ch.caught >= 10, "A player who holds the guard up catches most barrels (%d)" % ch.caught)
	check(won, "And with a quick eye it is worth a medal (%d signs)" % roundi(ch.score))
	check(absf(ch.clock - 60.0) < 0.1, "It is over after a minute")
	check(ch.rewind() and ch.signs.filter(func(b: Bullseye) -> bool: return b.up).size() == 3, "Started over, three signs stand again")
	close()

var _came := 0
var _sent := 0
var _done := {}                  ## a sign it has thrown at: until when it trusts that throw

## The guard stays up the whole time, and one barrel after the other goes to the nearest sign.
func _play() -> void:
	ch._machine.threw.connect(func(_b: Node3D) -> void: _came += 1)
	await bot.press(&"move_back", 8)
	bot.down(&"guard")
	while bot.going.call():
		if bot.belt().palm.held.is_empty():
			bot.look(ch._machine.global_position + Vector3(0, 1.8, 0))
			await get_tree().physics_frame
			continue
		var best := _nearest()
		if best == null:
			await get_tree().physics_frame
			continue
		if not await bot.turn(best.middle(), 60):
			continue
		await bot.wait(3)
		await bot.press(&"pile", 3)
		_sent += 1
		_done[best] = ch.clock + 1.3
		await bot.wait(6)

func _nearest() -> Bullseye:
	var best: Bullseye = null
	var least := INF
	for b: Bullseye in ch.signs:
		var off := exo.eye.forward().angle_to(b.middle() - exo.eye.eye_now())
		if b.up and off < least and ch.clock > float(_done.get(b, 0.0)):
			least = off
			best = b
	return best
