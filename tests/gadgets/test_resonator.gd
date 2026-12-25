extends GadgetBench


func run() -> void:
	await _wall()
	await _robot()
	await _big_part()
	await _through_the_body()
	await _round_armour()
	await _hum()
	await _along_a_cable()
	await _with_the_puck()
	await _forks()


func _wall() -> void:
	await set_up()
	var w := wall(Vector3(0, 0, -18))
	await ticks(5)
	look(Vector3(1, 3, -18))
	await tap(&"resonator")
	await ticks(15)
	check(belt.resonator.forks.size() == 1 and belt.resonator.forks[0].sits, "The fork sticks to what you look at")
	var t := 0
	while w.parts.size() == 24 and t < 400:
		await ticks(1)
		t += 1
	check(t < 260, "It shakes a sound piece of wall until it falls out (%.1f s)" % (t / 60.0))
	await ticks(200)
	check(belt.resonator.forks.is_empty(), "And is gone when that is done")
	await done()


func _robot() -> void:
	await set_up()
	var r := robot(Vector3(0, 0.1, -20))
	r.max_hull = 900.0
	r.hull = 900.0
	await ticks(20)
	look(r.center())
	await tap(&"resonator")
	await ticks(330)
	check(r.shaken > 3.0, "On a robot it shakes the part it sits on, armour or not (%.1f s of it)" % r.shaken)
	var stunned: bool = r.hits.any(func(h: Hit) -> bool: return h.kind == Hit.SHAKE and h.stun > 0.8 and h.by == exo)
	check(stunned, "Then it bursts and stuns the robot")
	await done()


## A robot that stands there and keeps its hands off the fork.
func _still(at: Vector3) -> Robot:
	var r := robot(at)
	r.react.arms = 0.0
	r.max_hull = 900.0
	r.hull = 900.0
	return r


## A track, a mould, a shield: three good blows' worth of steel.
func _big_part() -> void:
	await set_up()
	var r := _still(Vector3(0, 0.1, -20))
	var leg := r.part(&"leg1")
	leg.max_hp = 300.0
	leg.hp = 300.0
	await ticks(20)
	look(leg.global_transform * leg.center_of_mass)
	await tap(&"resonator")
	var t := 0
	while not leg.loose and t < 330:
		await ticks(1)
		t += 1
	check(leg.loose, "One fork shakes off a part that takes three good blows (%.1f s, %.0f left)" % [t / 60.0, leg.hp])
	t = 0
	while not belt.resonator.forks.is_empty() and t < 200:
		await ticks(1)
		t += 1
	check(t < 90, "On the part that came off it hums on for a moment, then it bursts (%.1f s)" % (t / 60.0))
	await done()


## The body itself cannot come off: what hangs on it next to the fork does.
func _through_the_body() -> void:
	await set_up()
	var r := _still(Vector3(0, 0.1, -20))
	await ticks(20)
	look(r.core.global_position + Vector3(0.6, -0.55, 0))
	await tap(&"resonator")
	await ticks(12)
	var on: Node3D = belt.resonator.forks[0].grip.body if not belt.resonator.forks.is_empty() else null
	check(on == r.core, "A fork sits on the body of a robot")
	var t := 0
	while r.has(&"leg1") and t < 330:
		await ticks(1)
		t += 1
	check(not r.has(&"leg1"), "The shaking goes through it: the leg next to the fork falls off (%.1f s)" % (t / 60.0))
	check(r.has(&"leg-1"), "The one on the other side does not")
	await done()


## The burst is a wave: it goes round armour that stops a fist.
func _round_armour() -> void:
	await set_up()
	var r := _still(Vector3(0, 0.1, -20))
	r.core.armor = 0.3
	for p in r.parts:
		p.hp = 5000.0
		p.max_hp = 5000.0
	await ticks(20)
	look(r.core.global_position)
	await tap(&"resonator")
	await ticks(340)
	check(belt.resonator.forks.is_empty() and r.hull < 870.0, "The burst goes round its armour (%.0f of 900 left)" % r.hull)
	await done()


func _hum() -> void:
	await set_up()
	var slab := box(Vector3(0, 0.3, -10), Vector3(1.6, 0.4, 1.2), 500.0)
	var r := robot(Vector3(0, 0.1, -32))
	await ticks(20)
	look(slab.global_position)
	await tap(&"resonator")
	await ticks(12)
	Input.action_press(&"palm")
	await ticks(35)
	check(belt.palm.has(slab), "A slab that hums can be taken with the palm")
	look(r.center())
	await ticks(12)
	Input.action_release(&"palm")
	var t := 0
	while not belt.resonator.forks.is_empty() and t < 90:
		await ticks(1)
		t += 1
	check(t < 60, "Thrown, it bursts on what it meets (%.2f s)" % (t / 60.0))
	var got: Array = r.hits.filter(func(h: Hit) -> bool: return h.kind == Hit.SHAKE)
	check(got.size() == 1 and got[0].amount > 25.0, "And hurts the robot (%.0f points)" % (got[0].amount if not got.is_empty() else 0.0))
	await done()
	await set_up()
	var lone := box(Vector3(0, 0.3, -12), Vector3(1.6, 0.4, 1.2), 500.0)
	var near_ := box(Vector3(2.2, 0.3, -12), Vector3(0.6, 0.6, 0.6), 160.0)
	await ticks(20)
	look(lone.global_position)
	await tap(&"resonator")
	var top := 0.0
	for i in 210:
		await ticks(1)
		top = maxf(top, near_.linear_velocity.length())
	check(belt.resonator.forks.is_empty() and top > 4.0, "Left alone it bursts by itself and throws things about (%.0f m/s)" % top)
	await done()


func _along_a_cable() -> void:
	await set_up()
	var w := wall(Vector3(-9, 0, -20))
	var w2 := wall(Vector3(9, 0, -20))
	await ticks(5)
	look(Vector3(-9, 3, -20))
	await tap(&"tether")
	await ticks(25)
	look(Vector3(9, 3, -20))
	await tap(&"tether")
	await ticks(25)
	check(belt.tether.links.size() == 1, "Two walls are tied together")
	look(Vector3(-9.8, 3.3, -20))
	await tap(&"resonator")
	await ticks(300)
	check(w.parts.size() < 24 and w2.parts.size() < 24, "The shaking runs along the cable: both walls break (%d and %d pieces out)" % [24 - w.parts.size(), 24 - w2.parts.size()])
	await done()


func _with_the_puck() -> void:
	await set_up()
	var list: Array[RigidBody3D] = []
	for i in 10:
		list.append(box(Vector3(cos(i * 0.63) * 5.0, 0.4, -18 + sin(i * 0.63) * 5.0), Vector3(0.8, 0.6, 0.8), 260.0))
	var slab := box(Vector3(0, 0.3, -18), Vector3(1.6, 0.4, 1.6), 600.0)
	await ticks(20)
	look(slab.global_position)
	await tap(&"resonator")
	await ticks(20)
	look(slab.global_position + Vector3(0.4, 0, 0))
	await tap(&"puck")
	await ticks(60)
	check(belt.puck.state == GravityPuck.Is.PULL, "A puck pulls on the slab that hums")
	var quick := 0.0
	for i in 200:
		await ticks(1)
		if belt.puck.state == GravityPuck.Is.REST and quick == 0.0:
			await ticks(1)
			for b in list:
				quick = maxf(quick, b.linear_velocity.length())
	check(quick > 15.0, "When the slab bursts the puck flips by itself (%.0f m/s)" % quick)
	await done()


func _forks() -> void:
	await set_up()
	post(Vector3(0, 4, -20), Vector3(20, 8, 1))
	await ticks(5)
	for i in 4:
		look(Vector3(-6 + i * 4, 3, -20))
		await tap(&"resonator")
	check(belt.resonator.forks.size() == Resonator.MOST, "Three of them can be out at once (%d)" % belt.resonator.forks.size())
	check(belt.resonator.left == 0, "Then the belt is empty")
	await ticks(260)
	check(belt.resonator.left >= 1, "One comes back every four seconds")
	await done()
