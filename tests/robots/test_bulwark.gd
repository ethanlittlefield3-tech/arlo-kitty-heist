extends GadgetBench
## The Bulwark: a walking gate. From the front nothing gets through; something has to throw it out of
## step, or somebody has to get behind it.

var b: Bulwark
var hits: Array[Hit] = []


func run() -> void:
	await set_up()
	Game.exo.connect(&"hurt", func(h: Hit) -> void:
		hits.append(h)
		Game.exo.set(&"hull", 100.0))
	await _stands()
	await _walks()
	await _armor()
	await _opens()
	await _slams()
	await _shoves()
	await _charges()
	await _falls()
	await _shoots()
	await _crushed()
	await _is_its_own_fault()
	await _goes_by_weight()
	await _minds_its_back()
	await _loses_its_shield()
	await done()


## A new one on the street, doing nothing by itself.
func _put(at: Vector3, exo_at := Vector3.ZERO) -> void:
	if is_instance_valid(b):
		b.queue_free()
	for r in get_tree().get_nodes_in_group(&"robots"):
		r.queue_free()
	await ticks(2)
	Game.exo.global_position = exo_at
	Game.exo.velocity = Vector3.ZERO
	hits.clear()
	b = Game.spawn(&"bulwark", at) as Bulwark
	b.begin_nothing()
	await ticks(45)


func _until(so: Callable, seconds: float) -> float:
	for i in int(seconds * 60.0):
		if so.call():
			return i / 60.0
		await ticks(1)
	return -1.0


func _ram(on: RobotPart, amount := 140.0) -> float:
	var h := Hit.make(Hit.PILE, amount, on.global_transform * on.center_of_mass, (b.center() - Game.exo.global_position).normalized(), Game.exo, Game.exo, 2000.0)
	h.heavy = amount > 45.0
	return Hit.deal(on, h)


func _stands() -> void:
	await _put(Vector3(0, 0, -30))
	await ticks(60)
	near(b.core.global_position.y, Bulwark.STAND, 0.12, "It stands on its feet as high as it was made")
	check(b.core.global_basis.y.y > 0.995 and b.stun_left <= 0.0 and b.hull == b.max_hull, "It stands upright and nothing hurts it")
	var low := INF
	for id: StringName in [&"foot_l", &"foot_r"]:
		low = minf(low, b.part(id).global_position.y - 0.37)
	near(low, 0.0, 0.08, "Its feet are on the street")
	for s: String in ["l", "r"]:
		var hand := b.part(StringName("forearm_" + s)).global_transform * Vector3(0, -1.6, 0)
		var grip := b.part(&"shield").global_transform * Vector3(-0.75 if s == "l" else 0.75, 0, 0)
		check(hand.distance_to(grip) < 0.35, "Its %s hand holds the shield (%.2f m off)" % ["left" if s == "l" else "right", hand.distance_to(grip)])


func _walks() -> void:
	await _put(Vector3(0, 0, -30), Vector3(0, 0, 14))
	b.idle = false
	b.calm = true
	await _until(func() -> bool: return b.far(Vector3.ZERO) < 21.0, 6.0)
	check(b.far(Vector3(0, 0, 14)) < 40.0, "It comes for the player")
	var fast := b.velocity().length()
	check(fast > 2.0 and fast < 5.0, "Walking, not running (%.1f m/s)" % fast)
	Game.exo.global_position = b.global_position + Vector3(14, 0, 0)
	await ticks(150)
	check(absf(b.bearing(Game.exo.global_position)) < 0.25, "It turns its shield to where the player is")
	Game.exo.global_position = b.core.global_transform * Vector3(0, -3, 7)
	await ticks(30)
	check(absf(b.bearing(Game.exo.global_position)) > 1.2, "It turns slowly: who gets behind it has time")


func _armor() -> void:
	await _put(Vector3(0, 0, -8))
	var was := b.hull
	_ram(b.part(&"shield"))
	await ticks(5)
	check(b.hull == was and b.stun_left <= 0.0, "A full ram on its shield does nothing")
	var paid := _ram(b.part(&"reactor"))
	check(paid >= 130.0, "The reactor in its back takes a ram in full or more (%.0f)" % paid)
	await _put(Vector3(0, 0, -8))
	b.vent(3.0)
	await ticks(40)
	check(b.part(&"reactor").weak, "When it lets off steam the lids over the reactor open")
	paid = _ram(b.part(&"reactor"))
	check(paid >= 270.0, "Then a ram in there counts double (%.0f)" % paid)


func _opens() -> void:
	await _put(Vector3(0, 0, -8))
	var shield := b.part(&"shield")
	look(shield.global_transform * shield.center_of_mass)
	Input.action_press(&"palm")
	var took := await _until(func() -> bool: return b.is_open(), 2.0)
	Input.action_release(&"palm")
	check(took >= 0.15 and took < 1.2, "Dragging at its shield pulls it aside (after %.1f s)" % took)
	await ticks(20)
	check(absf(b.bearing(shield.global_transform * shield.center_of_mass)) > 0.5, "Then the shield is out of the way")
	var was := b.hull
	_ram(b.core)
	check(was - b.hull > 280.0, "And one full ram goes right into it (%.0f)" % (was - b.hull))
	check(not b.is_open(), "One heavy blow for one opening")
	b.idle = false
	b.calm = true
	await ticks(200)
	b.idle = true
	check(b.aside <= 0.0 and absf(b.bearing(shield.global_transform * shield.center_of_mass) - b.bearing(exo.global_position)) < 0.25, "It brings the shield back up between the player and itself")
	look(shield.global_transform * shield.center_of_mass)
	Input.action_press(&"palm")
	took = await _until(func() -> bool: return b.is_open(), 1.0)
	Input.action_release(&"palm")
	check(took < 0.0, "It holds on tighter for a while after that")
	await _put(Vector3(0, 0, -5))
	b.open_up(1.6, &"guard")
	await ticks(20)
	check(absf(b.bearing(b.part(&"shield").global_position)) > 0.5, "A blow of its own caught at the last moment throws the shield aside too")
	await _put(Vector3(0, 0, -6))
	var wave := Hit.make(Hit.REBOUND, 150.0, b.part(&"shield").global_position, Vector3.FORWARD, Game.exo, Game.exo, 9000.0)
	wave.radius = 1.0
	Hit.deal(b.part(&"shield"), wave)
	await ticks(3)
	check(b.is_open(), "A strong shockwave against the shield does it as well")


func _slams() -> void:
	await _put(Vector3(0, 0, -7))
	b.begin_slam()
	var took := await _until(func() -> bool: return not hits.is_empty(), 3.0)
	check(took >= 0.7, "Its slam is seen coming (%.2f s)" % took)
	check(hits.size() == 1 and hits[0].amount >= 30.0 and hits[0].amount <= 45.0, "One slam is one heavy blow (%s)" % [hits.map(func(h: Hit) -> float: return snappedf(h.amount, 0.1))])
	check(Game.exo.velocity.y > 3.0 or Game.exo.global_position.y > 0.5, "It throws the player up")
	await _until(func() -> bool: return b.doing == Bulwark.WALK, 4.0)
	await _put(Vector3(0, 0, -7))
	b.begin_slam()
	for i in 110:
		if i > 35:
			Game.exo.global_position.y = 2.6
			Game.exo.velocity.y = 0.0
		await ticks(1)
	check(hits.is_empty(), "Who is in the air when it comes down is not hurt by the wave")


func _shoves() -> void:
	await _put(Vector3(0, 0, -4.6))
	b.begin_bash()
	var took := await _until(func() -> bool: return not hits.is_empty(), 2.0)
	check(took >= 0.35 and hits[0].amount >= 14.0 and hits[0].amount <= 22.0, "Close up it shoves with the shield: an ordinary blow")
	await ticks(20)
	check(Game.exo.global_position.z > 1.5, "The shove throws the player back (%.1f m)" % Game.exo.global_position.z)


func _charges() -> void:
	await _put(Vector3(0, 0, -26))
	b.begin_charge()
	var fast := 0.0
	var began := -1.0
	for i in 260:
		await ticks(1)
		var v := Vector2(b.velocity().x, b.velocity().z).length()
		fast = maxf(fast, v)
		if v > 5.0 and began < 0.0:
			began = i / 60.0
		if not hits.is_empty():
			break
	check(began >= 0.7, "It gathers itself before it charges (%.2f s)" % began)
	check(fast > 9.0, "Then it comes like a truck (%.1f m/s)" % fast)
	check(hits.size() == 1 and hits[0].amount >= 35.0 and hits[0].amount <= 45.0, "Being run over is one heavy blow (%s)" % [hits.map(func(h: Hit) -> float: return snappedf(h.amount, 0.1))])
	await _until(func() -> bool: return b.doing == Bulwark.WALK, 4.0)
	check(b.core.global_basis.y.y > 0.9 and b.hull == b.max_hull, "It stops on its feet")
	# A block that does not break.
	await _put(Vector3(0, 0, -20), Vector3(0, 0, 12))
	var post := StaticBody3D.new()
	post.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(5, 9, 5)
	c.shape = s
	post.add_child(c)
	post.position = Vector3(0, 4.5, 0)
	y.add_child(post)
	await ticks(2)
	b.begin_charge()
	var hit := await _until(func() -> bool: return b.stun_left > 0.5, 5.0)
	check(hit > 0.0 and b.is_open(), "Lured into something solid it knocks itself silly and stands open")
	check(b.stun_left > 1.4, "Long enough to get to it (%.1f s)" % b.stun_left)
	post.queue_free()
	# Its own way through a house.
	await _put(Vector3(40, 0, -6), Vector3(40, 0, -48))
	var house := Breakable.build(ToyBuilding.plan(3, 3, 2, Transform3D(Basis.IDENTITY, Vector3(40, 0, -30))), y)
	Wreck.prepare()
	await ticks(20)
	b.begin_charge()
	var slowest := INF
	for i in 330:
		await ticks(1)
		if b.global_position.z < -16.0 and b.global_position.z > -36.0:
			slowest = minf(slowest, b.velocity().length())
	check(b.global_position.z < -36.0 and slowest > 4.0, "Its charge goes straight through a house (z %.1f, never slower than %.1f m/s)" % [b.global_position.z, slowest])
	check(not b.dead and b.max_hull - b.hull < 120.0, "What it brings down on itself on the way does not break it (%.0f)" % (b.max_hull - b.hull))
	house.queue_free()
	await _put(Vector3(40, 0, -6), Vector3(40, 0, -48))
	house = Breakable.build(ToyBuilding.plan(3, 3, 2, Transform3D(Basis.IDENTITY, Vector3(40, 0, -30))), y)
	Wreck.prepare()
	await ticks(20)
	b.idle = false
	b.calm = true
	var side := 0.0
	for i in 60 * 16:
		await ticks(1)
		side = maxf(side, absf(b.global_position.x - 40.0))
	check(side > 7.0 and b.far(exo.global_position) < 24.0, "At a walk it goes round it (%.1f m to the side)" % side)
	house.queue_free()
	await ticks(2)


func _falls() -> void:
	await _put(Vector3(0, 0, -14))
	b.trip(Vector3(0, 0.6, -11), Vector3.FORWARD, 0.9)
	var over := await _until(func() -> bool: return b.core.global_basis.y.y < 0.35, 2.5)
	check(over > 0.0, "A cable round its legs brings it down")
	check(b.is_open(), "Lying there it is open")
	await ticks(30)
	check(b.core.global_basis.z.y > 0.6, "It falls on its face, with the reactor on top")
	check(b.part(&"reactor").weak, "And the lids over it fly open")
	check(b.max_hull - b.hull < 120.0, "The fall alone does not break it (%.0f)" % (b.max_hull - b.hull))
	var up := await _until(func() -> bool: return b.core.global_basis.y.y > 0.95 and not b.is_down(), 8.0)
	check(up > 0.0, "It gets up again (%.1f s later)" % up)
	await ticks(60)
	near(b.core.global_position.y, Bulwark.STAND, 0.25, "And stands as before")
	await _put(Vector3(0, 0, -14))
	_ram(b.part(&"shin_l"))
	_ram(b.part(&"shin_l"))
	over = await _until(func() -> bool: return b.core.global_basis.y.y < 0.5, 2.5)
	check(over > 0.0, "Two rams in the back of its knee do the same")


func _shoots() -> void:
	await _put(Vector3(0, 0, -40))
	b.begin_shell()
	var shell: Node3D = null
	for i in 180:
		await ticks(1)
		for n in get_tree().get_nodes_in_group(&"catchable"):
			shell = n
		if shell:
			break
	check(shell != null, "From afar it lobs a shell, and that can be caught")
	var took := await _until(func() -> bool: return not hits.is_empty(), 6.0)
	check(took >= 0.7, "It is in the air long enough to get away (%.1f s)" % took)
	check(hits.size() == 1 and hits[0].amount <= 45.0, "It costs who stands there no more than one heavy blow")


func _crushed() -> void:
	await _put(Vector3(0, 0, -14))
	var slab := RigidBody3D.new()
	slab.mass = 3500.0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(3, 1, 3)
	c.shape = s
	slab.add_child(c)
	slab.position = Vector3(0, 16, -14)
	y.add_child(slab)
	Wreck.adopt(slab, &"concrete")
	await ticks(150)
	check(b.max_hull - b.hull > 90.0, "A slab of concrete on its head hurts, shield or not (%.0f)" % (b.max_hull - b.hull))
	slab.queue_free()


## It runs through a house, and the house comes down on it. Nobody else did anything.
func _is_its_own_fault() -> void:
	await _put(Vector3(0, 0, -20))
	b._on_ran_into(b.center(), Vector3.FORWARD, true)
	await ticks(5 * 60)
	for i in 6:
		b.core.take_hit(Hit.make(Hit.CRUSH, 500.0, b.center() + Vector3.UP * 2.0, Vector3.DOWN))
	check(not b.dead and b.hull01() < 0.6, "A house it ran down itself hurts it badly, but never finishes it (%.2f left)" % b.hull01())
	var left := b.hull01()
	check(left >= 0.2, "Enough of it is left for the player (%.2f)" % left)
	b.core.take_hit(Hit.make(Hit.CRUSH, 500.0, b.center() + Vector3.UP * 2.0, Vector3.DOWN, Game.exo))
	check(b.dead, "What the player drops on it then does finish it")
	await _put(Vector3(0, 0, -20))
	for i in 4:
		b.core.take_hit(Hit.make(Hit.CRUSH, 500.0, b.center() + Vector3.UP * 2.0, Vector3.DOWN))
	check(b.dead, "And so does a house that somebody else brought down")


## What is thrown at it counts by its weight. What it meets because a heavy blow threw it there does not
## count twice: that blow was the harm.
func _goes_by_weight() -> void:
	await _put(Vector3(0, 0, -20))
	var arm := _cost_of(260.0)
	var car := _cost_of(1700.0)
	check(car > arm * 1.8, "Thrown just as hard, a car hurts it twice as much as its own arm does (%.0f and %.0f)" % [car, arm])
	b.open_up(1.0, &"jam")
	b.core.take_hit(Hit.make(Hit.PILE, 60.0, b.center(), Vector3.FORWARD, Game.exo, Game.exo))
	var was := b.hull
	b._spent = 0.0
	b.open_up(1.0, &"jam")
	b.core.take_hit(Hit.make(Hit.PILE, 190.0, b.center(), Vector3.FORWARD, Game.exo, Game.exo))
	check(was - b.hull > 250.0 and was - b.hull < 301.0, "The best blow there is takes a third of it, no more: three openings at least (%.0f)" % (was - b.hull))
	var wall := _cost_of(1700.0)
	check(wall < car * 0.6, "Right after a heavy blow in an opening the rest counts once: one opening is not the whole fight (%.0f)" % wall)


func _cost_of(kg: float) -> float:
	var thing := RigidBody3D.new()
	thing.mass = kg
	thing.position = Vector3(40, 1, 0)
	y.add_child(thing)
	var was := b.hull
	b.core.take_hit(Hit.make(Hit.CRUSH, 50.0, b.center() + Vector3.UP * 2.0, Vector3.DOWN, Game.exo, thing))
	thing.queue_free()
	return was - b.hull


## Nobody stands on its back and hammers at the reactor for as long as he likes.
func _minds_its_back() -> void:
	await _put(Vector3(0, 0, -12), Vector3(0, 0, -15.4))
	b.idle = false
	b._pause = 99.0
	var said := {}
	b.hisses.connect(func() -> void: said.hiss = Engine.get_physics_frames())
	for i in 300:
		Game.exo.global_position = b.core.global_transform * Vector3(0, -2.2, 3.0)
		Game.exo.velocity = Vector3.ZERO
		await ticks(1)
		if not hits.is_empty():
			said.blown = Engine.get_physics_frames()
			break
	check(said.has("blown") and hits[0].amount <= 15.0 and hits[0].push > 4000.0, "Who stays at its back is blown off by its steam: that costs little, but it throws him off")
	if said.has("blown") and said.has("hiss"):
		check(said.blown - said.hiss >= 40, "It hisses before that, long enough to let go (%.2f s)" % ((said.blown - said.hiss) / 60.0))
	await ticks(30)
	check(not b.part(&"reactor").weak, "Then the lids are shut for a while")
	hits.clear()
	b.stun(2.0)
	for i in 110:
		Game.exo.global_position = b.core.global_transform * Vector3(0, -2.2, 3.0)
		await ticks(1)
	check(hits.is_empty(), "Out of its wits it lets him hammer away")


func _loses_its_shield() -> void:
	await _put(Vector3(0, 0, -5))
	b.part(&"shield").break_off(Vector3.UP * 900.0)
	await ticks(30)
	check(not b.has(&"shield") and not b.dead, "Without its shield it goes on")
	b.begin_bash()
	await _until(func() -> bool: return not hits.is_empty(), 2.0)
	check(hits.size() >= 1, "It hits with its fists then")
	var was := b.hull
	_ram(b.core)
	check(was - b.hull > 60.0, "And its front is no wall any more")
	b.die(Hit.make(Hit.PILE, 100.0, b.center(), Vector3.FORWARD, Game.exo))
	check(b.dead, "At the end it dies")
	await _until(func() -> bool: return not is_instance_valid(b) or b.core.loose, 7.0)
	check(not is_instance_valid(b) or b.core.loose, "It goes down and comes apart")
