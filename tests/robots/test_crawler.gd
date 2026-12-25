extends GadgetBench
## Crawlers: small biters that come in numbers. They go up walls, leap one or two at a time, break
## at one jab, and are there to be thrown.

var c: Crawler
var hits: Array[Hit] = []


func run() -> void:
	await set_up()
	Game.exo.connect(&"hurt", func(h: Hit) -> void: hits.append(h))
	await _runs()
	await _bites()
	await _takes_turns()
	await _breaks()
	await _climbs()
	await _drops()
	await _is_thrown()
	await _is_costly_to_ignore()
	await done()


func _clear(exo_at := Vector3.ZERO) -> void:
	for r in get_tree().get_nodes_in_group(&"robots"):
		r.queue_free()
	await ticks(2)
	Game.exo.global_position = exo_at
	Game.exo.velocity = Vector3.ZERO
	Game.exo.set(&"hull", 100.0)
	hits.clear()


func _put(at: Vector3, exo_at := Vector3.ZERO) -> void:
	await _clear(exo_at)
	c = Game.spawn(&"crawler", at) as Crawler
	await ticks(20)


func _until(so: Callable, seconds: float) -> float:
	for i in int(seconds * 60.0):
		if so.call():
			return i / 60.0
		await ticks(1)
	return -1.0


func _runs() -> void:
	await _put(Vector3(0, 0, -40))
	check(c is Crawler and c.parts.size() == 1 and not c.dead, "It is one body")
	near(c.core.global_position.y, Crawler.RIDE, 0.12, "It runs with its belly off the street")
	var from := c.center()
	await ticks(120)
	var went := from.distance_to(c.center()) / 2.0
	check(went > 6.0 and went < 10.0, "It runs at the player faster than anybody walks (%.1f m/s)" % went)
	check(c.core.global_basis.y.y > 0.9 and -c.core.global_basis.z.dot(c.core.linear_velocity.normalized()) > 0.8, "It runs jaws first")
	c._wait = 60.0
	await ticks(240)
	var far := Vector2(c.center().x, c.center().z).length()
	check(far > 3.0 and far < 9.0, "While it waits for its turn it runs round the player (%.1f m off)" % far)


func _bites() -> void:
	await _put(Vector3(0, 0, -14))
	var log := {}
	c.winds.connect(func() -> void: log.wind = Engine.get_physics_frames())
	c.leaps.connect(func(_at: Vector3) -> void: log.leap = Engine.get_physics_frames())
	c.bites.connect(func(_got: float) -> void: log.bite = Engine.get_physics_frames())
	var took := await _until(func() -> bool: return log.has("bite"), 8.0)
	check(took > 0.0, "It gets to the player and bites (after %.1f s)" % took)
	if took < 0.0:
		return
	check(log.leap - log.wind >= 24, "It squats first, long enough to see it coming (%.2f s)" % ((log.leap - log.wind) / 60.0))
	await ticks(20)
	check(hits.size() == 1, "One leap is one bite (%d)" % hits.size())
	near(100.0 - Game.exo.hull, 10.0, 2.0, "A bite is a light hit")
	var on := await _until(func() -> bool: return c.doing == Crawler.RUN, 3.0)
	check(on > 0.4, "Then it has to find its feet: a moment to hit it (%.2f s)" % on)
	hits.clear()
	await ticks(600)
	check(hits.size() >= 2 and hits.size() <= 5, "It goes on: another bite every few seconds (%d in ten seconds)" % hits.size())


func _takes_turns() -> void:
	await _clear()
	for i in 5:
		Game.spawn(&"crawler", Vector3(-6 + i * 3, 0, -16))
	var most := 0
	for i in 480:
		await ticks(1)
		var n := 0
		for r in get_tree().get_nodes_in_group(&"crawlers"):
			n += 1 if r.doing == Crawler.WIND or r.doing == Crawler.LEAP else 0
		most = maxi(most, n)
	check(most >= 1 and most <= 2, "Five of them: never more than two come at once (%d)" % most)
	var close := INF
	var all := get_tree().get_nodes_in_group(&"crawlers")
	for a in all:
		for b in all:
			if a != b:
				close = minf(close, a.center().distance_to(b.center()))
	check(close > 0.4, "They do not run inside each other (%.2f m)" % close)


func _breaks() -> void:
	await _put(Vector3(0, 0, -20))
	Hit.deal(c.core, Hit.make(Hit.PILE, 20.0, c.center(), Vector3.FORWARD, Game.exo, Game.exo, 600.0))
	check(c.dead, "One jab of the piledriver breaks it")
	await ticks(60)
	var left := c.parts.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	check(left.size() == 1 and left[0].loose and left[0].collision_layer & Layers.LOOSE, "What is left of it lies there to be picked up")
	await ticks(30)
	check(is_instance_valid(c.core) == false or c.core.global_position.y < 1.0, "It lies on the street")


func _climbs() -> void:
	var wall := post(Vector3(0, 5, -12), Vector3(26, 10, 5))
	await _put(Vector3(0, 0, -24), Vector3(0, 10.0, -12))
	var up := await _until(func() -> bool: return c.center().y > 10.1, 6.0)
	check(up > 0.0, "A player on a roof ten metres up is not safe from it: it climbs the wall (%.1f s)" % up)
	var bitten := await _until(func() -> bool: return not hits.is_empty(), 8.0)
	check(bitten > 0.0, "And bites him up there")
	await _put(Vector3(0, 0, -24), Vector3(0, 0, 4))
	var over := await _until(func() -> bool: return c.center().z > -8.0 and c.center().y < 2.0, 14.0)
	check(over > 0.0, "It goes over what stands in its way and down on the other side (%.1f s)" % over)
	# The wall goes away under it.
	await _put(Vector3(0, 0, -24), Vector3(0, 10.0, -12))
	await _until(func() -> bool: return c.center().y > 5.0, 6.0)
	wall.queue_free()
	Game.exo.global_position = Vector3(0, 0, 8)
	var down := await _until(func() -> bool: return c.center().y < 0.8, 4.0)
	check(down > 0.0, "When the wall goes, it falls with it")


func _drops() -> void:
	await _clear(Vector3(0, 0, 20))
	c = Game.spawn(&"crawler", Vector3(0, 12, -10)) as Crawler
	c.push((Vector3.BACK * 5.5 + Vector3.UP * 2.6) * c.mass_total)
	var on := await _until(func() -> bool: return c.doing == Crawler.RUN and c.holds and c.center().y < 1.0, 6.0)
	check(on > 0.0 and not c.dead and c.hull == c.max_hull, "It jumps down twelve metres and runs on (%.1f s)" % on)
	c.stun(1.0)
	await ticks(30)
	check(c.core.linear_velocity.length() < 2.5 and c.doing == Crawler.FALLS, "Stunned it lies there")
	var again := await _until(func() -> bool: return c.doing == Crawler.RUN, 3.0)
	check(again > 0.0, "And gets up again")


func _is_thrown() -> void:
	# The palm takes it off the street, and throws it at a friend.
	await _put(Vector3(0, 0, -9))
	c._wait = 60.0
	await ticks(2)
	look(c.center())
	Input.action_press(&"palm")
	var held := await _until(func() -> bool:
		if belt.palm.held.is_empty():
			look(c.center())
		return c.is_hauled, 2.0)
	check(held >= 0.0, "The Magnet Palm picks it up")
	await ticks(40)
	hits.clear()
	check(c.doing == Crawler.FALLS and c.center().distance_to(Game.exo.global_position) < 8.0, "It hangs there and kicks, and does not bite")
	var other := Game.spawn(&"crawler", Vector3(0, 0, -20)) as Crawler
	other.stun(5.0)
	await ticks(20)
	look(other.center())
	await ticks(4)
	Input.action_release(&"palm")
	await ticks(1)
	if belt.palm.held.size() > 0:
		belt.palm.throw_one()
	var broke := await _until(func() -> bool: return c.dead, 3.0)
	check(broke >= 0.0, "Thrown at something it breaks")
	check(other.dead, "And so does the friend it hits")
	# Into the player's plate.
	await _put(Vector3(0, 0, -12))
	c.core.linear_velocity = Vector3(0, 0, 0)
	c._bit = false
	c.global_position = c.global_position
	var shut := Hit.make(Hit.REBOUND, 45.0, c.center(), Vector3.FORWARD, Game.exo, Game.exo, 3500.0)
	Hit.deal(c.core, shut)
	check(c.dead, "The plate's shockwave breaks it")


func _is_costly_to_ignore() -> void:
	await _clear()
	for i in 5:
		Game.spawn(&"crawler", Vector3(-6 + i * 3, 0, -16))
	var t := await _until(func() -> bool:
		Game.exo.velocity = Vector3.ZERO
		Game.exo.global_position = Vector3.ZERO
		return Game.exo.hull <= 0.0, 60.0)
	check(t > 9.0 and t < 35.0, "Whoever stands still among five of them is down in %.0f s" % t)
