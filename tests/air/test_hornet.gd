extends AirCase
## The Hornet: what it does by itself, and every way to bring it down.

var h: Hornet
var yard_here: Node3D


func run() -> void:
	seed(11)
	yard_here = field()
	await it_fights()
	await it_shoots_fairly()
	await rotors()
	await pulled_about()
	await ridden()
	await without_its_gun()
	await friends()
	await battery()
	await rockets()
	await out_of_step()
	await flies_well()
	await against_the_exo()


## A new Hornet in an empty yard. `calm`: it only hovers.
func fresh(at := Vector3(0, 14, -24), calm := false) -> void:
	if is_instance_valid(h):
		h.queue_free()
	for b in get_tree().get_nodes_in_group(&"loose") + get_tree().get_nodes_in_group(&"catchable"):
		b.queue_free()
	Game.exo.global_position = Vector3.ZERO
	Game.exo.velocity = Vector3.ZERO
	await ticks(2)
	h = put(&"hornet", at)
	h.calm = calm
	await ticks(3)


## A place level with a rotor, on its own side of the robot.
func outside(p: RobotPart, far: float) -> Vector3:
	var out := p.global_position - h.core.global_position
	out.y = 0.0
	return p.global_position + out.normalized() * far + Vector3.DOWN


## Where to throw from `from` to meet `p`, with its way and the drop worked in.
func meet(p: RobotPart, from: Vector3, speed: float) -> Vector3:
	var t := from.distance_to(p.global_position) / speed
	return p.global_position + h.core.linear_velocity * t + Vector3.UP * 6.0 * t * t


func alive() -> bool:
	return is_instance_valid(h) and not h.dead


func it_fights() -> void:
	await fresh()
	var aimed := await until(func() -> bool: return h.doing == Hornet.Do.AIM, 8.0)
	check(aimed, "It aims at a player it can see within 8 seconds")
	var began := h.shots_fired
	await ticks(42)
	check(h.shots_fired == began, "It shows its laser for at least 0.7 seconds before it shoots")
	await until(func() -> bool: return h.doing == Hornet.Do.COOL, 4.0)
	near(h.shots_fired - began, Hornet.ROUNDS, 0.5, "A burst is 6 rounds")
	await ticks(40)
	check(h.weak_points().size() == 5, "While the gun cools its battery is open: five weak spots")
	await until(func() -> bool: return h.doing != Hornet.Do.COOL, 4.0)
	await ticks(30)
	check(h.weak_points().size() == 4, "Else only its four rotors are weak")
	await until(func() -> bool: return h.rockets_fired >= 2, 40.0)
	check(h.rockets_fired >= 2, "Every third attack is two rockets")


func it_shoots_fairly() -> void:
	await fresh()
	var s := AirShots.here()
	s.hit_player = 0
	await until(func() -> bool: return h.doing == Hornet.Do.COOL, 14.0)
	await ticks(40)
	check(s.hit_player >= 4, "A player who stands still is hit by most of a burst (%d of 6)" % s.hit_player)

	await fresh()
	h._attacks = 0
	s.hit_player = 0
	var bursts := 0
	var was := h.doing
	for i in 60 * 24:
		var exo := Game.exo
		var out := h.core.global_position - exo.global_position
		out.y = 0.0
		var side := out.normalized().cross(Vector3.UP)
		# Runs to and fro across its line of fire.
		exo.velocity = side * 9.0 * (1.0 if int(i / 150.0) % 2 == 0 else -1.0)
		await ticks(1)
		if h.doing == Hornet.Do.COOL and was == Hornet.Do.BURST:
			bursts += 1
		was = h.doing
		if bursts == 2:
			break
	await ticks(30)
	check(bursts == 2 and s.hit_player <= 4, "A player who runs sideways at 9 m/s is mostly missed (%d of %d)" % [s.hit_player, bursts * Hornet.ROUNDS])

	await fresh()
	Game.exo.set_physics_process(false)
	Game.exo.global_position = Vector3(0, 46, 0)
	h._high = 12.0
	var fired := h.shots_fired
	for i in 60 * 10:
		# The player hangs over it, wherever it goes.
		Game.exo.global_position = Vector3(h.core.global_position.x * 0.5, h.core.global_position.y + 9.0, h.core.global_position.z * 0.5)
		await ticks(1)
	check(h.shots_fired == fired, "It never shoots at a player above it")
	Game.exo.set_physics_process(true)


func rotors() -> void:
	await fresh(Vector3(0, 14, -24), true)
	var pod := h.part(&"PodFR")
	h._dodge_wait = 9.0
	var from := outside(pod, 9.0)
	throw(300.0, from, meet(pod, from, 18.0), 18.0)
	await until(func() -> bool: return not h.has(&"PodFR"), 1.5)
	check(not h.has(&"PodFR"), "300 kg of rubble at 18 m/s in a rotor breaks it off")
	check(alive() and h.hull > 90.0, "One lost rotor does not kill it (hull %d of 260)" % h.hull)
	var low := 99.0
	var spin := 0.0
	for i in 60 * 6:
		await ticks(1)
		if not alive():
			break
		low = minf(low, h.core.global_position.y)
		spin = maxf(spin, absf(h.core.angular_velocity.y))
	check(alive() and low > 2.0, "With three rotors it limps on for 6 seconds and more (lowest %.1f m)" % low)
	check(spin > 1.0 and spin < 6.0, "With three rotors it spins (%.1f rad/s)" % spin)
	if alive() and h.has(&"PodBL"):
		h.part(&"PodBL").break_off(Vector3.UP * 100.0)
	await until(func() -> bool: return not alive(), 9.0)
	check(not alive(), "With two rotors gone it comes down and is done for")

	await fresh(Vector3(0, 14, -24), true)
	h._dodge_wait = 9.0
	pod = h.part(&"PodBL")
	from = outside(pod, 8.0)
	throw(110.0, from, meet(pod, from, 13.0), 13.0)
	var jammed := await until(func() -> bool: return h.rotors_running() == 3, 1.5)
	check(jammed and h.has(&"PodBL"), "A smaller lump of rubble only jams a rotor")
	var sank: Array[float] = [99.0]
	await until(func() -> bool:
		sank[0] = minf(sank[0], h.core.global_position.y if alive() else 0.0)
		return not alive() or h.rotors_running() == 4, 5.0)
	check(alive() and h.rotors_running() == 4 and sank[0] > 2.0, "A jammed rotor runs again after 3 seconds, and it is still in the air (lowest %.1f m)" % sank[0])

	await fresh(Vector3(0, 14, -24), true)
	h._dodge_wait = 0.0
	h._look_out = 0.0
	var x := h.core.global_position
	var rock := throw(300.0, x + Vector3(0, 0, 13.0), x + Vector3.UP * 3.0, 16.0)
	var closest := 99.0
	for i in 70:
		await ticks(1)
		if is_instance_valid(rock):
			closest = minf(closest, rock.global_position.distance_to(h.core.global_position))
	check(closest > 2.6 and h.hull > 255.0, "It dodges a rock it sees coming (missed by %.1f m)" % closest)


func pulled_about() -> void:
	await fresh(Vector3(22, 14, -46), true)
	var hurt_at := h.hull
	for i in 60 * 5:
		if not alive():
			break
		h.hauled(true)
		var p := h.core.global_transform * Hornet.POD_AT[1]
		Phys.pull(h.core, (Vector3(60, 12, -46) - p).normalized() * 6000.0, p, 1.0 / 60.0)
		await ticks(1)
		if h.hull < hurt_at - 15.0:
			break
	check(not alive() or h.hull < hurt_at - 15.0, "Pulled by an arm with 6 kN it is dragged into a wall and hurt (hull %d)" % (h.hull if alive() else 0.0))

	await fresh(Vector3(0, 12, -24), true)
	var post := Vector3(0, 0, -24)
	var most := 0.0
	for i in 60 * 9:
		if not alive():
			break
		var at := h.core.global_transform * Vector3(1.4, 0.2, -1.0)
		var off := at - post
		if off.length() > 16.0:
			Phys.pull(h.core, -off.normalized() * minf((off.length() - 16.0) * 30000.0, 45000.0), at, 1.0 / 60.0)
		h.calm = false
		h._rest = 9.0
		h._spot = Vector3(45, 20, 0)
		h._spot_age = 0.0
		most = maxf(most, off.length())
		await ticks(1)
	check(alive() and most > 15.0 and most < 18.5, "Tied to a heavy block with 16 m of cable it cannot leave (got %.1f m away)" % most)


	await fresh(Vector3(0, 11, -24), true)
	h.calm = false
	h._rest = 99.0
	var block := throw(5000.0, Vector3(0, 1, -24), Vector3(0, 0, -24), 0.1)
	await ticks(40)
	var pod := h.part(&"PodFL")
	var cable := Cable.new()
	yard_here.add_child(cable)
	cable.link(Grip.on(block, block.global_position), Grip.on(pod, pod.global_position), 14.0)
	pod.tethered(1)
	await until(func() -> bool: return not h.has(&"PodFL"), 12.0)
	check(not h.has(&"PodFL"), "Tied to it by a rotor, it pulls until it has torn off its own rotor")
	cable.queue_free()


func ridden() -> void:
	await fresh(Vector3(0, 14, -24), true)
	Game.exo.set_physics_process(false)
	var shook := false
	var lean := 0.0
	for i in 60 * 4:
		Game.exo.global_position = h.core.global_transform * Vector3(0.0, 0.75, 0.2)
		await ticks(1)
		if not alive():
			break
		if h.doing == Hornet.Do.SHAKE:
			shook = true
			lean = maxf(lean, rad_to_deg(h.core.global_basis.y.angle_to(Vector3.UP)))
		if i == 60:
			check(h.doing != Hornet.Do.SHAKE, "It bears a rider for a second")
	check(shook and lean > 25.0, "A player who stays on its back is shaken off with a hard roll (%d degrees)" % lean)
	Game.exo.collision_layer = 0
	await ticks(2)
	Game.exo.global_position = Vector3.ZERO
	Game.exo.set_physics_process(true)
	await ticks(120)
	Game.exo.collision_layer = Layers.PLAYER
	check(alive() and h.core.global_basis.y.y > 0.8, "After that it flies level again")


func without_its_gun() -> void:
	await fresh()
	h.part(&"Turret").break_off(Vector3.DOWN * 50.0)
	await ticks(5)
	var fired := h.shots_fired
	await until(func() -> bool: return h.rockets_fired >= 2, 12.0)
	check(alive() and h.shots_fired == fired and h.rockets_fired >= 2, "Without its turret it fires no rounds, only rockets")


func friends() -> void:
	await fresh(Vector3(0, 14, -24), true)
	var other: Hornet = put(&"hornet", Vector3(12, 14, -24))
	other.calm = true
	await ticks(3)
	for i in 6:
		AirShots.fire(h.core.global_position, (other.core.global_position - h.core.global_position).normalized() * 75.0, 4.0, h)
	await ticks(30)
	check(other.hull < 259.0 and h.hull > 259.9, "Its rounds hurt another robot in the way, never itself (hull %.0f)" % other.hull)
	other.queue_free()


func battery() -> void:
	await fresh()
	Hit.deal(h.part(&"Battery"), Hit.make(Hit.PILE, 20.0, h.core.global_position + Vector3.UP, Vector3.DOWN, Game.exo))
	check(h.hull > 250.0, "A jab on the shut hatch hardly counts (hull %d)" % h.hull)
	await until(func() -> bool: return h.doing == Hornet.Do.COOL and h._open > 0.9, 16.0)
	Hit.deal(h.part(&"Battery"), Hit.make(Hit.SPIKE, 260.0, h.core.global_position + Vector3.UP, Vector3.DOWN, Game.exo))
	check(alive() and absf(h.hull - 145.0) < 12.0, "A spike in the open battery takes 42 percent of it (hull %d of 260)" % h.hull)
	Hit.deal(h.part(&"Battery"), Hit.make(Hit.SPIKE, 260.0, h.core.global_position + Vector3.UP, Vector3.DOWN, Game.exo))
	check(alive(), "And a second one at once does not end it")
	await ticks(200)


func rockets() -> void:
	await fresh(Vector3(0, 14, -24), true)
	var r := AirRocket.launch(h.core.global_position + Vector3(0, -1.0, 8.0), Vector3.BACK, Game.exo, h, Vector3.ZERO)
	await ticks(25)
	check(is_instance_valid(r) and r.is_in_group(&"catchable"), "Its rockets can be caught")
	r.caught(Game.exo)
	await ticks(60 * 2)
	check(is_instance_valid(r), "A caught rocket does not go off in the hand")
	r.global_position = h.core.global_position + Vector3(0, -3.0, 11.0)
	var was := h.hull
	h._dodge_wait = 9.0
	r.thrown(Game.exo, (h.core.global_position - r.global_position).normalized() * 30.0)
	await until(func() -> bool: return not is_instance_valid(r) or r.is_queued_for_deletion(), 3.0)
	await ticks(5)
	check(not alive() or h.hull < was - 25.0, "A rocket thrown back at it hurts it (hull %d to %d)" % [was, h.hull if alive() else 0.0])

	await fresh(Vector3(0, 14, -24), true)
	Game.exo.hull = 100.0
	AirRocket.launch(Vector3(0, 8, -16), Vector3.BACK, Game.exo, h)
	await ticks(60 * 4)
	check(Game.exo.hull < 95.0 and Game.exo.hull > 60.0, "A rocket hurts a player who stands still (hull %d)" % Game.exo.hull)

	await fresh(Vector3(46, 14, 26), true)
	Game.exo.global_position = Vector3(46, 0, 72)
	await ticks(150)
	h._begin(Hornet.Do.ROCKETS)
	await ticks(130)
	check(h.rockets_fired == 0 and h.hull > 259.0, "It does not fire a rocket into a wall right in front of it")


func ram(p: RobotPart, points := 140.0) -> Hit:
	var b := Hit.make(Hit.PILE, points, p.global_position, Vector3.FORWARD, Game.exo, Game.exo)
	Hit.deal(p, b)
	return b


func out_of_step() -> void:
	# A rotor that jams.
	await fresh()
	await until(func() -> bool: return h.doing == Hornet.Do.AIM, 8.0)
	var high := h.core.global_position.y
	ram(h.core, 20.0)
	near(260.0 - h.hull, 20.0 * 0.35 * 0.5, 0.1, "In step a quick punch on its body does next to nothing")
	check(not h.is_open() and h.doing == Hornet.Do.AIM, "And does not bother it")
	h._jam_rotor(1, 3.0, h.part(&"PodFR").global_position)
	check(h.is_open() and h.open_why == &"jam" and h.doing == Hornet.Do.CIRCLE, "A jammed rotor throws it out of step: it stands open and stops aiming")
	var least := 1.0
	var most := 0.0
	for i in 100:
		await ticks(1)
		least = minf(least, h._open)
		most = maxf(most, h._open)
	check(high - h.core.global_position.y > 3.0 and h.core.global_position.y > 1.5, "It sinks into reach of somebody who jumps (from %.1f m to %.1f m)" % [high, h.core.global_position.y])
	check(most > 0.35 and least < 0.2, "And everybody can see it: the hatch claps over its battery")
	var blow := ram(h.core)
	check(blow.in_opening and absf(h.hull - 260.0 * 0.6) < 5.0, "A full ram in that moment takes 40 percent of it, armour or not (hull %d of 260)" % h.hull)
	check(not h.is_open(), "One blow for one opening")
	await ticks(160)                 # in step again: the next opening counts anew
	h.open_up(2.0, &"tied")
	blow = ram(h.part(&"PodBL"))
	check(blow.in_opening and alive() and h.rotors_left() == 3, "At a rotor it takes that off, and it still flies (hull %d)" % h.hull)
	ram(h.core)
	check(alive(), "Whatever else he does to it in that moment")
	await until(func() -> bool: return not h.is_open(), 4.0)
	await ticks(75)
	h.open_up(2.0, &"jam")
	ram(h.core)
	check(h.dead, "The third one ends it")

	# Its own rocket.
	await fresh(Vector3(0, 14, -24), true)
	var r := AirRocket.launch(h.core.global_position + Vector3(0, -3.0, 11.0), Vector3.BACK, Game.exo, h, Vector3.ZERO)
	h._dodge_wait = 9.0
	await ticks(4)
	r.take_hit(Hit.make(Hit.PILE, 20.0, r.global_position, (h.core.global_position - r.global_position).normalized(), Game.exo, Game.exo))
	await until(func() -> bool: return h.is_open(), 3.0)
	check(h.is_open() and h.open_why == &"guard" and h.open_left > 1.5, "Its own rocket, struck back at it, opens it")

	# A cable that holds.
	await fresh()
	h._rest = 99.0
	var block := throw(5000.0, Vector3(0, 1, -24), Vector3(0, 0, -24), 0.1)
	await ticks(40)
	var cable := Cable.new()
	yard_here.add_child(cable)
	var pod := h.part(&"Turret")
	cable.link(Grip.on(block, block.global_position), Grip.on(pod, pod.global_position), 12.0)
	pod.tethered(1)
	await until(func() -> bool: return h.is_open(), 8.0)
	check(h.is_open() and h.open_why == &"tied", "On a cable it throws itself against it, and is open when that brings it up short")
	cable.queue_free()

	# Out of the player's hands.
	await fresh(Vector3(0, 14, -24), true)
	h.hauled(true)
	await ticks(30)
	h.hauled(false)
	await ticks(10)
	check(not h.is_open(), "Let go by the grapple it finds its balance, and that is no new opening")
	await ticks(130)
	h.open_up(1.0, &"jam")
	check(not h.may_attack(), "While it is open it does not start an attack")
	await ticks(90)
	check(not h.is_open() and h.may_attack(), "Then it has it back")
	h.attack_over()


func flies_well() -> void:
	await fresh()
	var low := 99.0
	var far := 0.0
	var up := 1.0
	var spots: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, 50), Vector3(48, 0, 0), Vector3(-10, 0, -60)]
	for i in 60 * 40:
		if i % 600 == 0:
			Game.exo.global_position = spots[(i / 600) % 4]
			Game.exo.hull = 100.0
		await ticks(1)
		if not alive():
			break
		low = minf(low, h.core.global_position.y)
		far = maxf(far, maxf(absf(h.core.global_position.x), absf(h.core.global_position.z)))
		up = minf(up, h.core.global_basis.y.y)
	check(alive() and h.hull > 255.0, "In 40 seconds round the block it touches no building (hull %d)" % (h.hull if alive() else 0.0))
	check(low > 3.0, "It never sinks below 3 m by itself (lowest %.1f)" % low)
	check(far < 118.0, "It stays inside the arena (farthest %.0f m)" % far)
	check(up > 0.45, "It never tips over by itself (%.2f)" % up)

	# What it costs: a tick of its own script.
	var costs := PackedInt32Array()
	for i in 300:
		var a := Time.get_ticks_usec()
		h._physics_process(1.0 / 60.0)
		costs.append(Time.get_ticks_usec() - a)
		await ticks(1)
	costs.sort()
	check(costs[150] < 350, "Its script takes under 0.35 ms a tick (%.3f ms)" % (costs[150] / 1000.0))


# --- the real exo, played by script ---------------------------------------------------------


var exo: Exo
var plate := false
var grapple := false


func look_at_it(p: Node3D = null) -> void:
	var to := (p if p else h.core).global_position - exo.eye.eye_now()
	exo.eye.yaw = atan2(-to.x, -to.z)
	exo.eye.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func against_the_exo() -> void:
	h.queue_free()
	yard_here.queue_free()
	await ticks(3)
	yard_here = yard(false)
	exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	yard_here.add_child(exo)
	exo.brain = func(i: ExoInput, _dt: float) -> void:
		i.plate = plate
		i.grapple = grapple

	h = put(&"hornet", Vector3(0, 13, -24))
	plate = true
	var eaten: Array[float] = [0.0]
	exo.plate_ate.connect(func(amount: float, _at: Vector3, _perfect: bool) -> void: eaten[0] += amount)
	for i in 60 * 14:
		look_at_it()
		await ticks(1)
		if h.doing == Hornet.Do.COOL and h.since > 0.6:
			break
	check(eaten[0] > 10.0 and exo.hull > 99.0, "The Rebound Plate eats its burst (%d points, hull %d)" % [eaten[0], exo.hull])
	plate = false
	h.queue_free()
	await ticks(30)

	# At the last moment, looking at a rotor.
	var shots := AirShots.here()
	h = put(&"hornet", Vector3(0, 9, -17))
	h._attacks = 0
	shots.sent_back = 0
	var before := 0.0
	var mine: RobotPart
	for i in 60 * 14:
		mine = h.part(&"PodFR") if h.has(&"PodFR") else h.core
		look_at_it(mine)
		if not plate and shots.count() > 0 and shots._at[0].distance_to(exo.chest()) < 12.0:
			before = mine.hp
			plate = true
		await ticks(1)
		if plate and shots.count() == 0:
			break
	await ticks(20)
	plate = false
	check(shots.sent_back >= 2, "Up at the last moment, the plate sends the rest of the burst back (%d rounds)" % shots.sent_back)
	var after := h.part(&"PodFR").hp if h.has(&"PodFR") else 0.0
	check(after < before - 20.0, "at the rotor he looks at (%d points of it, then %d)" % [before, after])
	h.queue_free()
	await ticks(30)

	# With his hands.
	exo.global_position = Vector3.ZERO
	h = put(&"hornet", Vector3(1.9, 2.6, -4.6))
	h.calm = true
	await ticks(12)
	var pod := h.part(&"PodFL")
	check(not RipSpot.can_come_off(pod), "In step it keeps its rotors")
	h.open_up(3.0, &"guard")
	look_at_it(pod)
	await ticks(3)
	look_at_it(pod)
	plate = true
	var took := 0
	while took < 90 and exo.moves.holding() == null:
		await ticks(1)
		took += 1
	plate = false
	check(exo.moves.holding() == pod and not h.has(&"PodFL"), "Open and close enough, he tears a rotor off it with his hand (after %.1f s)" % (took / 60.0))
	check(alive() and h.is_open(), "And it staggers off on three")
	exo.moves.reset()
	h.queue_free()
	await ticks(10)
	exo.global_position = Vector3.ZERO
	exo.velocity = Vector3.ZERO

	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	wall.set_meta(&"surface", &"concrete")
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4, 30, 20)
	c.shape = b
	wall.add_child(c)
	yard_here.add_child(wall)
	wall.global_position = Vector3(8.5, 15, 0)
	# On his hook, in step: it can not be swung, it takes him for a ride.
	h = put(&"hornet", Vector3(0, 12, -20))
	h.calm = true
	await ticks(20)
	check(h.swings_for() == 0.0, "In step it is no wrecking ball: the hook only holds")
	h.hooked(h.core, exo, &"grapple")
	await ticks(2)
	check(h.doing == Hornet.Do.TOW, "With him on the cable it flies off")
	var was := h.core.global_position
	var fast := 0.0
	var tilt := 0.0
	var rode := 0
	while h.doing == Hornet.Do.TOW and rode < 400:
		await ticks(1)
		rode += 1
		fast = maxf(fast, h.core.linear_velocity.length())
		tilt = maxf(tilt, rad_to_deg(h.core.global_basis.y.angle_to(Vector3.UP)))
	check(h.core.global_position.distance_to(was) > 20.0 and fast > 11.0, "Up and away (%d m, %.0f m/s)" % [h.core.global_position.distance_to(was), fast])
	check(rode < 60 * 4 and tilt > 40.0 and exo.velocity.length() > 3.0, "After %.1f s it rolls over and throws him off (%d degrees)" % [rode / 60.0, tilt])
	h.unhooked(h.core, exo, &"grapple")
	h.queue_free()
	await ticks(10)
	exo.global_position = Vector3.ZERO
	exo.velocity = Vector3.ZERO

	h = put(&"hornet", Vector3(0, 12, -20))
	h.calm = true
	await ticks(20)
	h.open_up(2.5, &"jam")
	check(h.swings_for() > 2.0 and h.swings_for() < 3.0, "Open, it can be swung for %.1f s" % h.swings_for())
	for i in 80:
		look_at_it()
		grapple = i > 3
		await ticks(1)
	check(h.is_hauled and h.core.global_position.distance_to(exo.global_position) < 15.0, "Then the grapple pulls it out of the sky")
	check(h.shots_fired > 0, "On the hook its gun goes off at nothing (%d rounds)" % h.shots_fired)
	exo.eye.yaw = -PI / 2.0
	exo.eye.pitch = 0.25
	await ticks(60)
	check(alive() and h.hull < 200.0 and h.rotors_left() == 3, "Swung into a wall it loses a rotor and a third of its hull (%d of 260)" % (h.hull if alive() else 0.0))
	grapple = false
	await until(func() -> bool: return not h.is_hauled, 2.0)
	await ticks(5)
	check(alive() and not h.is_hauled and not h.is_open(), "Let go it rights itself: being swung is no new opening")
	await ticks(130)
	h.open_up(2.0, &"jam")
	check(alive() and h.hull > 140.0 and h.rotors_left() == 3, "Thrown at the wall and fallen on the street it is still in the fight (hull %d, %d rotors)" % [h.hull, h.rotors_left()])
	check(h.is_open() and h.swings_for() == 0.0, "And for a while no opening lets it be swung again")
