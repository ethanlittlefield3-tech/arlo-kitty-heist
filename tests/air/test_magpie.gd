extends AirCase
## The Magpie steals rubble and drops it on you, and it is greedy enough to die of it.

const DT := 1.0 / 60.0

var ground: Node3D
var exo: Node3D
var m: Magpie


func run() -> void:
	seed(7)
	if Game.args.has("rule"):
		await call(str(Game.args.rule))    # --rule=_greed: just that one
		return
	await _steals_and_drops()
	await _misses_a_runner()
	await _greed()
	await _holds_on()
	await _real_cable()
	await _bomb()
	await _shiny_first()
	await _out_of_the_hand()
	await _bait()
	await _into_a_wall()
	await _real_rubble()
	await _wing()
	await _one_fork()
	await _pulled_down()
	await _weight()
	await _dies_with_cargo()
	await _what_it_leaves()
	await _worth()
	await _open_for()
	await _one_crash()
	await _perches()
	await _rakes()
	await _keeps_clear()
	await _cost()


# --- help ----------------------------------------------------------------------------------


## A fresh square with a player in it, and a Magpie.
func _start(at := Vector3(0, 15, -20)) -> void:
	if is_instance_valid(ground):
		ground.queue_free()
		await ticks(3)
	ground = field(ROOFS)
	exo = Game.exo
	await ticks(2)
	m = put(&"magpie", at) as Magpie
	await ticks(1)


## A loose block lying on the ground.
func _block(kg: float, at: Vector3) -> RigidBody3D:
	var b := throw(kg, at + Vector3.UP * pow(kg / 2000.0, 1.0 / 3.0) * 0.6, at, 0.0)
	return b


## The exo's belt with the real gadgets, on the stand-in player.
func _belt() -> GadgetBelt:
	var b: GadgetBelt = (load("res://gadgets/belt.tscn") as PackedScene).instantiate()
	exo.add_child(b)
	return b


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _carrying(seconds := 30.0) -> bool:
	return await until(func() -> bool: return m.mind == Magpie.Mind.CARRY, seconds)


# --- rules ---------------------------------------------------------------------------------


func _steals_and_drops() -> void:
	var took := 0
	var high := 0.0
	var worst := 0.0
	var warned := 99.0
	for place: Vector3 in [Vector3(14, 0, 9), Vector3(-10, 0, 14), Vector3(16, 0, -14)]:
		await _start()
		var b := _block(200.0, place)
		if not await until(func() -> bool: return m.cargo == b, 30.0):
			continue
		took += 1
		await until(func() -> bool: return m.mind == Magpie.Mind.BOMB, 30.0)
		var shown := 0.0
		while m.cargo == b and shown < 5.0:
			shown += DT
			await ticks(1)
		warned = minf(warned, shown)
		high = maxf(high, b.global_position.y)
		await until(func() -> bool: return b.global_position.y < 2.4, 5.0)
		worst = maxf(worst, _flat(b.global_position, exo.global_position))
	check(took == 3, "It finds a block of 200 kg wherever it lies and takes it in its claws (%d of 3)" % took)
	check(high > 9.0, "It carries it high up (%.1f m)" % high)
	check(warned > 0.8 and warned < 3.0, "The red ring shows at least 0.8 s before it lets go (%.2f s)" % warned)
	check(took > 0 and worst < 2.0, "The block comes down within 2 m of a player who stands still (%.2f m)" % worst)


func _misses_a_runner() -> void:
	var closest := 99.0
	var drops := 0
	for round in 3:
		await _start()
		var b := _block(200.0, Vector3(9 - round * 9, 0, 9))
		var way := Vector3(1, 0, 0) if round != 1 else Vector3(0, 0, 1)
		var turned := false
		var fell := false
		for i in 60 * 45:
			# Up and down the square at 9 m/s, and the other way as soon as the ring is there.
			if m.mind == Magpie.Mind.BOMB and not turned:
				turned = true
				way = -way
			elif not turned and (exo.global_position * way).dot(Vector3.ONE) > 13.0:
				way = -way
			exo.velocity = way * 9.0 + Vector3.UP * exo.velocity.y
			await ticks(1)
			if turned and m.cargo == null:
				if b.global_position.y < 2.6:
					fell = true
					break
		if fell:
			drops += 1
			closest = minf(closest, _flat(b.global_position, exo.global_position))
	check(drops == 3, "It also bombs a player who runs (%d of 3)" % drops)
	check(closest > 1.6, "A player at 9 m/s who turns round when the ring shows is missed (by %.1f m)" % closest)


## A line that only pulls, from the cargo to a block of 5 tonnes.
func _greed() -> void:
	await _start()
	var b := _block(200.0, Vector3(8, 0, 16))
	var anchor := _block(5000.0, Vector3(14, 0, 16))
	await until(func() -> bool: return m.cargo == b, 30.0)
	var taut := 0.0
	var tore := false
	var high := 0.0
	var hull := m.hull
	var stunned := 0.0
	for i in 60 * 14:
		var line := anchor.global_position - b.global_position
		var over := line.length() - 7.0
		if over > 0.0 and not tore:
			taut += DT
			var f := line.normalized() * minf(over * 30000.0, 30000.0)
			Phys.pull(b, f, b.global_position, DT)
			Phys.pull(anchor, -f, anchor.global_position, DT)
		if m.cargo == null and not tore:
			tore = true
			stunned = m.stun_left
			high = m.global_position.y
		await ticks(1)
		if tore and m.global_position.y < 2.0:
			break
	check(tore and taut < 4.5, "Tied to 5 tonnes, its cargo is torn out of its claws (%.1f s of pulling)" % taut)
	check(hull - m.hull > 55.0 and stunned > 2.0, "That costs it 60 points and 2.5 s of its wits (%.0f points, %.1f s)" % [hull - m.hull, stunned])
	check(m.global_position.y < 2.5, "And it falls out of the sky (from %.1f m to %.1f m)" % [high, m.global_position.y])


## A pull it can bear it bears as long as its greed lasts.
func _holds_on() -> void:
	await _start()
	var b := _block(200.0, Vector3(8, 0, 16))
	await _carrying()
	exo.global_position = Vector3(0, 0, 70)
	await ticks(30)
	var held := 0.0
	while m.cargo == b and held < 6.0:
		Phys.pull(b, Vector3(0.3, -1.0, 0.0).normalized() * 3500.0, b.global_position, DT)
		held += DT
		await ticks(1)
	check(held > 2.2 and held < 3.6 and m.stun_left > 2.0,
		"A pull of 3.5 kN it bears for 2.5 s, out of greed; then it is torn out all the same (%.1f s)" % held)


## The same with the exo's own cable.
func _real_cable() -> void:
	await _start()
	var b := _block(200.0, Vector3(8, 0, 16))
	var anchor := _block(5000.0, Vector3(14, 0, 16))
	await ticks(30)
	var c := Cable.new()
	ground.add_child(c)
	c.link(Grip.on(b, b.global_position), Grip.on(anchor, anchor.global_position), 8.0)
	await until(func() -> bool: return m.cargo == b, 30.0)
	var tore := await until(func() -> bool: return m.cargo == null, 20.0)
	check(tore and m.stun_left > 2.0, "A tether from the cargo to something heavy does the same")


func _bomb() -> void:
	await _start()
	var b := _block(150.0, Vector3(10, 0, 10))
	await _carrying()
	var hull := m.hull
	Wreck.blast(b.global_position, 5.0, 130.0)
	await ticks(2)
	check(hull - m.hull > 120.0 and not m.dead, "A blast in its claws nearly kills it (%.0f of %.0f points)" % [hull - m.hull, m.max_hull])
	check(m.cargo == null and m.stun_left > 1.0, "And it lets go and falls stunned")


## A bomb of the Balloonist, as far as the bird can tell.
class Shiny extends RigidBody3D:
	var in_hands := 0
	func caught(_by: Node) -> void:
		in_hands += 1
	func let_go(v: Vector3, _by: Node = null, _armed_in := 0.0) -> void:
		in_hands -= 1
		linear_velocity = v


func _shiny_first() -> void:
	await _start()
	_block(220.0, Vector3(9, 0, 9))
	var b := Shiny.new()
	b.mass = 90.0
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.5
	c.shape = s
	b.add_child(c)
	b.add_to_group(&"catchable")
	ground.add_child(b)
	b.global_position = Vector3(-16, 0.6, 14)
	Wreck.adopt(b, &"metal")
	var got := await until(func() -> bool: return m.cargo != null, 12.0)
	check(got and m.cargo == b and b.in_hands == 1, "A bomb comes before any rubble, and it is told that it is held")
	await until(func() -> bool: return m.cargo == null, 30.0)
	check(b.in_hands == 0 and b.linear_velocity.y < -6.0, "It is armed again when it falls")


func _out_of_the_hand() -> void:
	await _start()
	var belt := _belt()
	var b := _block(150.0, Vector3(2, 0, -3))
	_block(220.0, Vector3(14, 0, 12))
	await ticks(5)
	belt.palm.take(b)
	await ticks(40)
	var held := belt.palm.has(b)
	await until(func() -> bool: return m.cargo != null, 30.0)
	check(held and m.cargo == b and not belt.palm.has(b), "What the player holds in the magnet palm it takes first, right out of the hand")


func _bait() -> void:
	for flips: bool in [true, false]:
		await _start()
		var belt := _belt()
		await ticks(5)
		exo.cam.look_at(Vector3(12, 5, 8))
		belt.puck.press()
		await ticks(14)
		belt.puck.press()    # it hangs in the air there
		var hull := m.hull
		var came := await until(func() -> bool: return belt.puck.state == GravityPuck.Is.PULL and m._in_puck, 5.0)
		if flips:
			check(came, "The player's gravity puck tempts it into the puck's own pull")
			await until(func() -> bool: return m.global_position.distance_to(belt.puck.at) < 6.0, 2.0)
			belt.puck.press()
			await ticks(60)
			check(hull - m.hull > 10.0 and m.is_open(), "Flipped at that moment, the puck hurts it (%.0f points), and a second later it still stands open" % (hull - m.hull))
		else:
			var took := await until(func() -> bool: return m.mind == Magpie.Mind.GLOAT and belt.puck.state != GravityPuck.Is.PULL, 4.0)
			check(came and took, "Left alone, the bird steals the puck")


func _into_a_wall() -> void:
	await _start(Vector3(0, 12, -12))
	var belt := _belt()
	await ticks(30)
	var on := Grip.on(m.core, m.core.global_position)
	check(not on.is_haulable(), "In step it can not be swung: the hook only holds")
	m.open_up(2.0, &"trip")
	check(on.is_haulable(), "Thrown out of step it can be")
	belt.haul.begin(on)
	await ticks(100)
	var far := m.global_position.distance_to(exo.global_position + Vector3.UP * 2.35)
	var bird := m
	var hull := m.hull
	belt.haul.drop()
	GadgetKit.shove(m.core, (Vector3(0, 9, -33) - m.global_position).normalized() * 42.0)
	await ticks(90)
	var lost: float = hull - bird.hull if is_instance_valid(bird) else hull
	check(far < belt.haul.length + 2.5, "Then the grapple yanks it down and swings it (%.1f m from the exo)" % far)
	check(not is_instance_valid(bird) or bird.dead or lost > 40.0 or bird.wings < 2,
		"Thrown into a wall it is hurt badly (%.0f points, %d wings left)" % [lost, bird.wings if is_instance_valid(bird) else 0])


## What it steals in the game: a piece of a house, from the pool.
func _real_rubble() -> void:
	await _start()
	exo.global_position = Vector3(0, 0, -24)
	Breakable.build(ToyBuilding.plan(3, 3, 3), ground)
	Wreck.prepare()
	await ticks(10)
	for x: float in [-8.75, -4.25, 2.25]:
		var from := Vector3(x, 2.0, -14.0)
		var r := Phys.ray(ground, from, from + Vector3(0, 0, 8), Layers.AIM)
		if r:
			var h := Hit.make(Hit.PILE, 160.0, r.position, Vector3(0, 0.1, -1))
			h.shape = r.shape
			Hit.deal(r.collider, h)
	await until(func() -> bool: return m.cargo is Debris, 40.0)
	var got := m.cargo is Debris
	var kg := m.cargo.mass if got else 0.0
	check(got and kg <= Magpie.MOST, "It steals real pieces of a house (%.0f kg)" % kg)
	if got:
		await ticks(50)
		Wreck.retire(m.cargo as Debris)
		await ticks(2)
		check(m.cargo == null and not m.dead, "When the piece crumbles in its claws it just flies on")


func _wing() -> void:
	await _start(Vector3(0, 15, -14))
	await ticks(30)
	var w := m.part(&"wing_l")
	Hit.deal(w, Hit.make(Hit.PILE, 100.0, w.global_position, Vector3.DOWN, exo))
	await ticks(2)
	Hit.deal(w, Hit.make(Hit.PILE, 100.0, w.global_position, Vector3.DOWN, exo))
	await ticks(2)
	check(not w.loose and not m.dead and m.hull > m.max_hull * 0.45, "A hit of 100 on a shoulder cracks the wing, and one right after it does no more (%.0f left)" % m.hull)
	await until(func() -> bool: return m._stood > 1.1, 8.0)
	Hit.deal(w, Hit.make(Hit.PILE, 100.0, w.global_position, Vector3.DOWN, exo))
	await ticks(2)
	check(w.loose and not m.has(&"wing_l") and not m.dead, "When it has caught itself, the next one takes the wing off")
	var down := await until(func() -> bool: return m.mind == Magpie.Mind.HOP, 12.0)
	check(down and not m.dead and m.hull <= m.max_hull / 3.0 + 0.1, "It comes down on the wing it has left, alive with a third of its hull (%.0f)" % m.hull)
	await until(func() -> bool: return _flat(m.global_position, exo.global_position) < 3.4, 25.0)
	var pecks := func() -> Array: return exo.hits.filter(func(h: Hit) -> bool: return h.via == m and is_equal_approx(h.amount, 8.0))
	await until(func() -> bool: return pecks.call().size() > 0, 12.0)
	check(pecks.call().size() > 0, "On the ground it hops after the player and pecks for 8")
	var other := m.part(&"wing_r")
	var bird := m
	for i in 2:
		if is_instance_valid(bird) and not bird.dead:
			await until(func() -> bool: return m._stood > 1.1, 8.0)
			Hit.deal(other, Hit.make(Hit.PILE, 100.0, other.global_position, Vector3.DOWN, exo))
			await ticks(3)
	check(not is_instance_valid(bird) or bird.dead, "With both wings gone it is dead")


## Five seconds of a resonator on its body, and on a wing: one press of a button.
func _one_fork() -> void:
	for id: StringName in [&"body", &"wing_l"]:
		await _start(Vector3(0, 20, -10))
		await ticks(90)
		for i in 300:
			if is_instance_valid(m) and not m.dead:
				m.shake(m.part(id).global_position, 1.0, DT)
			await ticks(1)
		check(is_instance_valid(m) and not m.dead and m.hull01() > 0.6 and m.wings == 2, "One fork on its %s is not the end of it, and takes no wing off (%.2f of its hull left, %d wings)" % [id, m.hull01() if is_instance_valid(m) else 0.0, m.wings if is_instance_valid(m) else 0])


func _pulled_down() -> void:
	await _start(Vector3(0, 15, -14))
	await ticks(60)
	var from := m.global_position.y
	await pull(m.core, Vector3(0, 0, -4), 5000.0, 4.0)
	check(from > 10.0 and m.global_position.y < 5.0, "A steady pull of 5 kN brings it down (from %.1f m to %.1f m)" % [from, m.global_position.y])


func _weight() -> void:
	var speeds: Array[float] = []
	for kg: float in [130.0, 1200.0]:
		await _start(Vector3(-24, 15, -20))
		exo.global_position = Vector3(22, 0, 20)
		var b := _block(kg, Vector3(-20, 0, -14))
		var got := await until(func() -> bool: return m.cargo == b, 30.0)
		await until(func() -> bool: return m.mind == Magpie.Mind.CARRY, 8.0)
		var a := m.global_position
		var t := 0.0
		while got and m.mind == Magpie.Mind.CARRY and t < 20.0:
			t += DT
			await ticks(1)
		speeds.append(_flat(a, m.global_position) / maxf(t, 0.1) if got else 0.0)
	check(speeds[1] > 2.0 and speeds[1] < speeds[0] * 0.75, "A car makes it slower than a barrel (%.1f and %.1f m/s)" % [speeds[1], speeds[0]])


func _dies_with_cargo() -> void:
	await _start()
	var b := _block(200.0, Vector3(10, 0, 10))
	await _carrying()
	var bird := m
	m.hull = m.max_hull * 0.3
	m.hull_floor = -INF
	Hit.deal(m.core, Hit.make(Hit.SPIKE, 900.0, m.global_position, Vector3.DOWN, exo))
	await ticks(2)
	check(bird.dead and bird.cargo == null, "It lets go of the cargo when it dies")
	await ticks(150)
	check(b.global_position.y < 1.5, "And the cargo falls (it lies at %.1f m)" % b.global_position.y)


func _what_it_leaves() -> void:
	await _start()
	var heavy := _block(2000.0, Vector3(8, 0, 10))
	var tank := _block(420.0, Vector3(4, 0, -12))
	tank.set_script(_tank())
	_block(15.0, Vector3(-8, 0, 10))
	var stuck := _block(200.0, Vector3(10, 0, -8))
	stuck.freeze = true
	var robot: Node3D = (load("res://core/standins/dummy_robot.gd") as GDScript).new()
	robot.set(&"mass", 300.0)
	ground.add_child(robot)
	robot.global_position = Vector3(-10, 0, -8)
	var took: Array = []
	m.grabbed.connect(func(b: RigidBody3D) -> void: took.append(b))
	await ticks(60 * 25)
	check(took.is_empty(), "It takes no robot, nothing over 1,500 kg, nothing small, nothing that is fixed and nothing that would blow up")
	check(is_instance_valid(robot) and is_instance_valid(heavy) and is_instance_valid(tank), "And they are still there")


func _tank() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends RigidBody3D\nvar bang := 1.0\n"
	s.reload()
	return s


## Whatever it finds is worth stealing, and nothing it drops ends the player at one blow.
func _worth() -> void:
	var said := ""
	var fair := true
	for kg: float in [130.0, 480.0, 900.0, 1150.0]:
		await _start()
		var b := _block(kg, Vector3(6, 0, 12))
		if not await _carrying():
			fair = false
			continue
		await until(func() -> bool: return m.cargo == null, 25.0)
		var fast := 0.0
		for i in 240:
			await ticks(1)
			fast = maxf(fast, b.linear_velocity.length())
			if b.global_position.y < Magpie.HEAD + 0.8:
				break
		var points := Hit.crush_points(kg, fast)
		said += "%d kg %.0f, " % [kg, points]
		fair = fair and points > 12.0 and points < 46.0
	check(fair, "What it drops on a head is worth 12 to 46 points, a barrel as well as a car (%s)" % said.trim_suffix(", "))


## Its two openings: hit with its claws full, and hit where it sits.
func _open_for() -> void:
	await _start()
	_block(200.0, Vector3(8, 0, 16))
	await _carrying()
	Hit.deal(m.core, Hit.make(Hit.PILE, 24.0, m.global_position, Vector3.UP, exo, exo))
	check(m.is_open() and m.cargo == null, "Hit while it carries, it lets go and stands open")
	var hull := m.hull
	Hit.deal(m.core, Hit.make(Hit.PILE, 120.0, m.global_position, Vector3.UP, exo, exo))
	check(not m.dead and hull - m.hull > 90.0 and m.hull > m.max_hull * 0.49,
		"One heavy blow then costs it nearly half, never more (%.0f of %.0f)" % [hull - m.hull, m.max_hull])
	check(not m.is_open(), "And the opening is used")


## Swung on the hook and thrown at a wall: that hurts, but it takes more than one throw.
func _one_crash() -> void:
	await _start()
	m.flung = true
	m.hauled(true)
	var hull := m.hull
	for id: StringName in [&"body", &"wing_l", &"wing_r"]:
		Hit.deal(m.part(id), Hit.make(Hit.CRUSH, 300.0, m.part(id).global_position, Vector3.UP))
	check(not m.dead and m.wings == 2 and m.hull > hull * 0.49, "One crash cracks its wings, but takes none (hull %.0f of %.0f)" % [m.hull, hull])
	m.hauled(false)
	m.flung = false
	await ticks(10)
	await until(func() -> bool: return m._stood > 1.1, 12.0)
	m.hull = m.max_hull
	m.hauled(true)
	for id: StringName in [&"body", &"wing_l", &"wing_r"]:
		if m.part(id):
			Hit.deal(m.part(id), Hit.make(Hit.CRUSH, 300.0, m.part(id).global_position, Vector3.UP))
	check(not m.dead and m.wings == 1, "The next one takes one of them, not both (%d left, hull %.0f)" % [m.wings, m.hull])


func _perches() -> void:
	await _start()
	var sat := await until(func() -> bool: return m.mind == Magpie.Mind.PERCH and m.since > 0.5, 60.0)
	var at := m.global_position
	var far := 0.0
	var feet := Phys.ray(m, at, at + Vector3.DOWN * 2.0, Layers.WORLD)
	var t := 0.0
	while m.mind == Magpie.Mind.PERCH and t < 3.0:
		far = maxf(far, m.global_position.distance_to(at))
		t += DT
		await ticks(1)
	check(sat and not feet.is_empty() and at.y > 7.0, "With nothing to do it sits down on the edge of a roof (at %.1f m)" % at.y)
	check(t > 2.0 and far < 0.15, "It sits there without sliding (%.2f m in %.1f s)" % [far, t])

	await _start()
	for k in 3:
		_block(200.0, Vector3(8 - k * 8, 0, 12))
	var raids := [0]
	m.let_go.connect(func(_b: Variant) -> void: raids[0] += 1)
	var rests := await until(func() -> bool: return m.mind == Magpie.Mind.PERCH and m.since > 0.3, 90.0)
	check(rests and raids[0] in [1, 2], "It never makes more than two raids without sitting down for a while (%d)" % raids[0])

	# The player comes flying at it: held in the air in front of it, with the speed of a leap.
	var front := m.global_position - m.global_basis.z * Vector3(1, 0, 1) * 9.0 + Vector3.DOWN * 1.3
	var left := 0.0
	while m.mind == Magpie.Mind.PERCH and left < 3.0:
		exo.global_position = front
		exo.velocity = (m.global_position - front).normalized() * 12.0
		left += DT
		await ticks(1)
	check(left > 0.4 and left < 0.9, "It takes it half a second to see somebody flying at its perch, then it is off (%.2f s)" % left)


func _rakes() -> void:
	await _start()
	exo.hits.clear()
	var call_at := -1.0
	var hit_at := -1.0
	for i in 60 * 30:
		if m.mind == Magpie.Mind.REAR_UP and m.since >= 100.0 and hit_at < 0.0 and (call_at < 0.0 or m.since < 100.02):
			call_at = i * DT
		if not exo.hits.is_empty():
			hit_at = i * DT
			break
		await ticks(1)
	check(hit_at > 0.0 and is_equal_approx(exo.hits[0].amount, 18.0), "With nothing to steal it dives at the player with its claws, for 18")
	check(call_at >= 0.0 and hit_at - call_at > 0.8, "It screams at least 0.8 s before it hits (%.2f s)" % (hit_at - call_at))
	var wall := Plated.new()
	ground.add_child(wall)
	exo.queue_free()
	m.set_target(wall)
	var stopped := await until(func() -> bool: return wall.blocked > 0 and m.stun_left > 0.5, 40.0)
	check(stopped, "The Rebound Plate stops it in the air and stuns it")


## A player behind a Rebound Plate: nothing gets through.
class Plated extends "res://core/standins/dummy_exo.gd":
	var blocked := 0
	func take_hit(_hit: Hit) -> float:
		blocked += 1
		return 0.0


func _keeps_clear() -> void:
	await _start()
	for at: Vector3 in [Vector3(16, 0, 18), Vector3(-18, 0, 16), Vector3(22, 0, -20), Vector3(-14, 0, -22)]:
		_block(160.0, at)
	var bumps := 0
	var worst := ""
	for i in 60 * 40:
		await ticks(1)
		if m.dead:
			break
		if m.mind == Magpie.Mind.PERCH or m.mind == Magpie.Mind.TO_PERCH or m.global_position.y < 2.5:
			continue
		var near := Phys.around(m, m.global_position, 0.75, Layers.WORLD, 4)
		if not near.is_empty():
			bumps += 1
			worst = "%s at %s" % [Magpie.Mind.keys()[m.mind], m.global_position.snapped(Vector3.ONE * 0.1)]
	check(bumps == 0 and not m.dead, "It stays clear of the buildings for 40 s (%d ticks against one %s)" % [bumps, worst])


func _cost() -> void:
	await _start()
	for at: Vector3 in [Vector3(16, 0, 18), Vector3(-18, 0, 16), Vector3(12, 0, -12)]:
		_block(200.0, at)
	m.set_physics_process(false)
	var sum := 0
	var most := 0
	var n := 60 * 25
	for i in n:
		await ticks(1)
		var t := Time.get_ticks_usec()
		m._physics_process(DT)
		t = Time.get_ticks_usec() - t
		sum += t
		most = maxi(most, t)
	var each := sum / float(n) / 1000.0
	check(each < 0.35, "Its code costs under 0.35 ms a tick (%.3f ms, at most %.2f ms)" % [each, most / 1000.0])
