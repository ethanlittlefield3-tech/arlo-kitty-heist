extends TestCase
## The Paver: it stands on its tracks, walls the player in, slams, charges, chokes, and comes apart.

var p: Paver


func run() -> void:
	yard()
	var top := 0.0
	for y: float in [0.0, 2.5]:
		await _put(Vector3(0, y, -40))
		for i in 110:
			await ticks(1)
			if i > 60:
				top = maxf(top, p.core.global_position.y)
		near(p.core.global_position.y, 1.9, 0.12, "Put down %.1f m over the street the Paver stands on its tracks as high as it was drawn" % y)
		check(p.stands_on == 6 and p.core.global_basis.y.y > 0.995 and top < 2.2, "It stands level on both tracks, without a jump")
		check(not p.flung and p.stun_left <= 0.0 and p.hull == p.max_hull, "Standing there does not hurt it")
	await _lays()
	await _slams()
	await _charges()
	await _chokes()
	await _eats_furniture()
	await _fights()


func _put(at: Vector3) -> void:
	if is_instance_valid(p):
		p.queue_free()
	for w in Game.home().get_children():
		if w is PaverWalls:
			w.queue_free()
	await ticks(2)
	p = Game.spawn(&"paver", at, Vector3.ZERO) as Paver
	p.begin_nothing()


## Waits until something is so, or that many seconds are up.
func _until(so: Callable, seconds: float) -> void:
	for i in int(seconds * 60.0):
		if so.call():
			return
		await ticks(1)


func _lays() -> void:
	await _put(Vector3(12, 0, -8))
	await ticks(30)
	p.begin_lay()
	await _until(func() -> bool: return p.doing != Paver.LAY, 11.0)
	var n := p.walls.slabs.size() if is_instance_valid(p.walls) else 0
	check(n >= 8, "It drives round the player and leaves a wall behind it (%d slabs)" % n)
	var gaps := 0
	for i in range(1, n):
		if p.walls.slabs[i].global_position.distance_to(p.walls.slabs[i - 1].global_position) > PaverWalls.LONG * 1.25:
			gaps += 1
	check(gaps <= 1, "The wall has no holes (%d)" % gaps)
	check(p.core.global_basis.y.y > 0.99 and p.hull == p.max_hull, "It does not trip over its own wall")


func _slams() -> void:
	var exo := Game.exo as Node3D
	exo.global_position = Vector3(0, 0, 0)
	await _put(Vector3(0, 0, -12.5))
	await ticks(30)
	var hits: Array[Hit] = []
	var hull0: float = exo.get(&"hull") if &"hull" in exo else 0.0
	if exo.has_signal(&"hurt"):
		exo.connect(&"hurt", func(h: Hit) -> void: hits.append(h))
	p.begin_wave()
	var high := 0.0
	for i in 170:
		await ticks(1)
		high = maxf(high, exo.global_position.y)
	check(high > 1.5, "Its slam throws the player up (%.1f m)" % high)
	if &"hull" in exo:
		var cost: float = hull0 - float(exo.get(&"hull"))
		check(cost > 5.0 and cost < 45.0, "One slam costs the player something, not everything (%.0f)" % cost)
	exo.global_position = Vector3.ZERO


func _charges() -> void:
	Game.exo.global_position = Vector3(0, 0, 30)
	await _put(Vector3(0, 0, -20))
	await ticks(30)
	p._wall_node()
	for x: float in [-2.6, 0.0, 2.6]:
		p.walls.place(Transform3D(Basis.IDENTITY, Vector3(x, 0, 2)))
	await ticks(4)
	p.begin_charge()
	await _until(func() -> bool: return p.stun_left > 0.5, 6.0)
	check(p.stun_left > 2.0, "Charging into its own wall it knocks itself out")
	check(p.walls.slabs.filter(p.walls.standing).size() < 3, "The wall it ran into is broken")
	check(p.hull < p.max_hull, "That costs it hull")
	await ticks(20)
	check(p.part(&"throat").weak, "Knocked out it lies there with its throat open")
	Game.exo.global_position = Vector3.ZERO


func _chokes() -> void:
	await _put(Vector3(0, 0, -24))
	await ticks(30)
	p.stun(4.0)
	await ticks(25)
	_lump(p.part(&"throat").global_position + Vector3.UP * 2.6)
	await _until(func() -> bool: return p.doing == Paver.JAM, 3.0)
	check(p.doing == Paver.JAM, "Rubble in its throat makes it choke")
	await _until(func() -> bool: return p.gutted, 4.0)
	check(p.gutted and p.hull < p.max_hull * 0.6, "Then its hopper bursts from inside (hull %.0f)" % p.hull)
	check(not p.has(&"wing_l") and not p.has(&"wing_r"), "The flaps fly off")
	await _put(Vector3(0, 0, -24))
	await ticks(30)
	p.part(&"wing_l").break_off(Vector3(-900, 900, 0))
	p.part(&"wing_r").break_off(Vector3(900, 900, 0))
	await _until(func() -> bool: return p.flaps < 0.05 and p.doing == Paver.PROWL, 8.0)
	check(p.flaps < 0.05, "(It holds shut what flaps it had)")
	_lump(p.part(&"throat").global_position + Vector3.UP * 1.6)
	await _until(func() -> bool: return p.doing == Paver.JAM, 3.0)
	check(p.doing == Paver.JAM and not p.gutted, "With its flaps torn off its throat is never shut: it chokes even while it only drives about")


## The rooms keep their furniture in a pool, and count on getting it back.
class Rooms extends CityInside:
	var back: Array[InsideThing] = []
	func crumble(t: InsideThing, _dir: Vector3, _power: float, _by: Node) -> void:
		t.gone = true
		back.append(t)
		t.get_parent().remove_child.call_deferred(t)


func _eats_furniture() -> void:
	await _put(Vector3(0, 0, -24))
	await ticks(30)
	p.gape(6.0)
	await ticks(25)
	var rooms := Rooms.new()
	var desk := InsideThing.new()
	desk.inside = rooms
	desk.kind = InsideKind.new()
	desk.mass = 300.0
	desk.collision_layer = Layers.LOOSE
	desk.collision_mask = Layers.LOOSE_MASK
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.2, 0.6, 0.7)
	c.shape = b
	desk.add_child(c)
	Game.home().add_child(desk)
	desk.global_position = p.part(&"throat").global_position + Vector3.UP * 2.0
	await _until(func() -> bool: return p.doing == Paver.JAM, 3.0)
	check(p.doing == Paver.JAM, "A desk thrown into its throat makes it choke too")
	await ticks(3)
	check(is_instance_valid(desk) and rooms.back == [desk], "and the rooms get it back, it is not just gone")
	if is_instance_valid(desk):
		desk.free()
	rooms.free()


## 420 kg of concrete that falls from there.
func _lump(at: Vector3) -> void:
	var lump := RigidBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.9, 0.6, 0.9)
	c.shape = b
	lump.add_child(c)
	lump.mass = 420.0
	Game.home().add_child(lump)
	Wreck.adopt(lump, &"concrete")
	lump.global_position = at


func _fights() -> void:
	await _put(Vector3(0, 0, -30))
	p.idle = false
	var said: Array[StringName] = []
	p.acted.connect(func(w: StringName) -> void: said.append(w))
	await ticks(60 * 40)
	print("   ", said)
	var kinds := int(said.has(&"lay")) + int(said.has(&"wave")) + int(said.has(&"charge"))
	check(kinds >= 2 and said.size() >= 5, "Left to itself for forty seconds it keeps attacking, in more than one way")
	check(is_instance_valid(p) and not p.dead and p.core.global_basis.y.y > 0.7, "It does not destroy itself")
