extends HandsCase
## The Paver's weak spot is its open throat, and what beats it is something thrown down there. A
## person looks at the glow between its flaps and clicks: then it has to go in.

var bot: Paver

func run() -> void:
	await _goes_in()
	await _not_there()
	await _while_it_drives()

func meet(far: float) -> void:
	await start()
	bot = Game.spawn(&"paver", Vector3(0, 0.4, -far)) as Paver
	bot.reparent(place)
	bot.begin_nothing()
	await ticks(20)

func lump(kg := 420.0, size := Vector3(0.9, 0.7, 0.9)) -> RigidBody3D:
	var b := RigidBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.mass = kg
	place.add_child(b)
	Wreck.adopt(b, &"concrete")
	b.global_position = exo.global_position + exo.eye.forward() * 2.5 + Vector3.UP
	return b

func glow() -> Vector3:
	return bot.part(&"throat").global_position + Vector3.UP * 0.7

## Looks at a point for so long, one that moves too.
func look(at: Callable, n: int) -> void:
	for i in n:
		aim_at(at.call())
		await ticks(1)

func eats(n := 110) -> bool:
	for i in n:
		await ticks(1)
		if bot.doing == Paver.JAM or bot.eaten > 0.0 or bot.gutted:
			return true
	return false

func _goes_in() -> void:
	for far: float in [9.0, 16.0, 26.0]:
		await meet(far)
		bot.stun(6.0)
		var b := lump()
		exo.belt.palm.take(b)
		await look(glow, 40)
		check(exo.hands.mark.right == Hands.THROW and exo.hands.mark.into, "%.0f m from its open throat the mark says that it goes in there" % far)
		press(&"pile")
		check(await eats(), "and one click takes it over the roller and down its throat")

func _not_there() -> void:
	await meet(12.0)
	bot.stun(6.0)
	exo.belt.palm.take(lump())
	await look(func() -> Vector3: return bot.part(&"head").global_position, 40)
	check(not exo.hands.mark.into, "Who looks at its head throws at its head")
	bot.queue_free()
	await meet(12.0)
	exo.belt.palm.take(lump())
	await look(glow, 40)
	check(bot.flaps < 0.45 and not exo.hands.mark.into and exo.hands.mark.right == Hands.THROW, "Its hopper shut, it is a throw like any other")
	bot.queue_free()
	await meet(12.0)
	bot.stun(6.0)
	exo.belt.palm.take(lump(900.0, Vector3(3.2, 0.8, 1.6)))
	await look(glow, 40)
	check(not exo.hands.mark.into, "What does not fit in is not promised to")
	press(&"pile")
	await ticks(90)
	check(bot.doing != Paver.JAM and bot.eaten == 0.0, "and it does not go in")

## It drives round him and lays a wall, the hopper open. When the mark says so it goes in, nearly always.
func _while_it_drives() -> void:
	var said := 0
	var went := 0
	for far: float in [10.0, 13.0, 16.0, 19.0]:
		await meet(far)
		bot.idle = false
		bot.begin_lay()
		exo.belt.palm.take(lump())
		await look(glow, 50)
		for i in 60:
			await look(glow, 1)
			if exo.hands.mark.into:
				break
		if not exo.hands.mark.into:
			continue
		said += 1
		press(&"pile")
		went += 1 if await eats() else 0
		bot.queue_free()
	check(said >= 3 and went >= said - 1, "Also while it drives: %d of %d that the mark promised went in" % [went, said])
