extends ReactCase
## The Bulwark, and what each gadget, fire, water and the street do to a gate that walks.

var b: Bulwark


func run() -> void:
	await a_fork_shakes_the_shield_out_of_its_hands()
	await a_fork_on_its_back_takes_a_lid_off_its_reactor()
	await it_takes_a_hand_off_the_shield_for_what_sits_on_its_front()
	await the_palm_drags_the_shield_aside()
	await a_cable_ends_its_charge()
	await a_spike_nails_its_foot_to_the_street()
	await nailed_in_a_charge_it_goes_down()
	await a_car_knocks_the_shield_aside()
	await a_barrel_does_not()
	await a_stomp_on_its_head_opens_it()
	await fire_opens_the_lids_over_its_reactor()
	await water_puts_its_reactor_out()
	await water_into_the_open_reactor_bursts()
	await it_shoves_a_car_at_the_player()


func bulwark(at: Vector3, looks := Vector3.ZERO) -> void:
	b = (load("res://robots/ground/bulwark.tscn") as PackedScene).instantiate() as Bulwark
	b.position = at
	y.add_child(b)
	b.look_at(Vector3(looks.x, at.y, looks.z), Vector3.UP)
	for q in b.parts:
		q.snap(b.global_transform * b._rest_of(q))
	b.gait.reset()
	b.begin_nothing()
	await ticks(30)


func shield() -> Vector3:
	return b.part(&"shield").global_transform * b.part(&"shield").center_of_mass


func a_fork_shakes_the_shield_out_of_its_hands() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -12))
	b.set_target(exo)
	look(shield() + Vector3(0.6, 0.5, 0))
	await tap(&"resonator")
	var stuck := await until(func() -> bool: return belt.resonator.forks.any(func(f: Resonator.Fork) -> bool: return f.sits), 60)
	check(stuck >= 0 and belt.resonator.forks[0].grip.body == b.part(&"shield"), "A fork sticks to its shield")
	var n := await until(func() -> bool: return b.aside > 0.0, 290)
	check(n > 80, "It holds on to the ringing shield as long as it can, then its hands give way (%.1f s)" % (n / 60.0))
	check(b.is_open(), "Then it stands open")
	await ticks(20)
	check(absf(b.bearing(shield())) > 0.5, "And the shield is out of the way")
	n = await until(func() -> bool: return b.aside <= 0.0 and b.has(&"shield") and absf(b.bearing(shield())) < 0.7, 400)
	check(n >= 0 and b.has(&"shield"), "It gets the shield back up")
	await done()


func a_fork_on_its_back_takes_a_lid_off_its_reactor() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -10), Vector3(0, 0, -60))
	b.set_target(null)
	check(not b.part(&"reactor").weak, "Its reactor is shut")
	look(b.part(&"lid_r").global_transform * Vector3(-0.3, 0, 0.6))
	await tap(&"resonator")
	var n := await until(func() -> bool: return not b.has(&"lid_l") or not b.has(&"lid_r"), 420)
	check(n >= 0, "A fork on its back shakes a lid off (%.1f s)" % (n / 60.0))
	await ticks(60)
	check(b.part(&"reactor").weak, "From then on its reactor lies open")
	await done()


func it_takes_a_hand_off_the_shield_for_what_sits_on_its_front() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -16))
	b.set_target(exo)
	# From a roof: he sees over the shield.
	post(Vector3(0, 5, 0), Vector3(4, 10, 4))
	exo.global_position = Vector3(0, 10.05, 0)
	await ticks(5)
	look(b.part(&"head").global_position)
	await tap(&"resonator")
	await ticks(20)
	check(belt.resonator.forks.size() == 1 and belt.resonator.forks[0].grip.robot == b and belt.resonator.forks[0].grip.body != b.part(&"shield"), "A fork over the shield, on its head")
	var n := await until(func() -> bool: return b.aside > 0.0, 240)
	check(n >= 0, "To slap it off it takes a hand off the shield, and that swings aside (%.1f s)" % (n / 60.0))
	var off := await until(func() -> bool: return belt.resonator.forks.is_empty(), 120)
	check(off >= 0 and b.has(&"head"), "The fork is off before it does its work")
	await done()


func the_palm_drags_the_shield_aside() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -12))
	b.set_target(exo)
	look(shield())
	Input.action_press(&"palm")
	var n := await until(func() -> bool: return b.aside > 0.0, 150)
	Input.action_release(&"palm")
	check(n > 15 and n < 120, "The open palm drags the shield aside (%.1f s)" % (n / 60.0))
	await done()


func a_cable_ends_its_charge() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -30), Vector3(0, 0, 40))
	b.set_target(null)
	post(Vector3(5, 4, -46), Vector3(3, 8, 3))
	exo.global_position = Vector3(16, 0.05, -26)
	await ticks(3)
	look(Vector3(5, 3, -46))
	await tap(&"tether")
	b.begin_charge()
	await until(func() -> bool: return b.doing == Bulwark.CHARGE, 120)
	await ticks(6)
	var leg := b.part(&"thigh_l")
	look(leg.global_transform * leg.center_of_mass + leg.linear_velocity * 0.05)
	await tap(&"tether")
	var tied := await until(func() -> bool: return belt.tether.links.size() == 1 and belt.tether.links[0].b != null, 20)
	check(tied >= 0 and belt.tether.links[0].b.robot == b, "A cable from a pillar to its leg, while it runs")
	var n := await until(func() -> bool: return b.core.global_basis.y.y < 0.5, 200)
	check(n >= 0, "Tied to something that stands, its charge ends on its face (%.1f s)" % (n / 60.0))
	await ticks(20)
	check(b.is_open(), "And there it lies open")
	await done()


func a_spike_nails_its_foot_to_the_street() -> void:
	var e := await with_the_real_exo()
	await bulwark(Vector3(0, 0.05, -20))
	b.idle = false
	b.calm = true
	b.set_target(e)
	await ticks(90)
	check(b.velocity().length() > 1.0, "It walks")
	spike(e, b.part(&"foot_l"), Vector3.DOWN)
	await ticks(40)
	var at := b.part(&"foot_l").global_position
	var core := b.center()
	await ticks(110)
	check(b.part(&"foot_l").global_position.distance_to(at) < 0.2, "A rail spike nails its foot to the street (%.2f m)" % b.part(&"foot_l").global_position.distance_to(at))
	check(b.center().distance_to(core) < 0.8, "It gets nowhere like that (%.1f m)" % b.center().distance_to(core))
	var n := await until(func() -> bool: return b.react._spikes().is_empty(), 300)
	check(n >= 0, "After some seconds it has torn itself loose (%.1f s)" % ((n + 150) / 60.0))
	core = b.center()
	await ticks(120)
	check(b.center().distance_to(core) > 1.5, "And walks on")
	await no_more()


func nailed_in_a_charge_it_goes_down() -> void:
	var e := await with_the_real_exo()
	await bulwark(Vector3(0, 0.05, -34))
	b.set_target(e)
	b.begin_charge()
	await until(func() -> bool: return b.velocity().length() > 7.0, 200)
	spike(e, b.part(&"shin_r"), Vector3.DOWN)
	var n := await until(func() -> bool: return b.core.global_basis.y.y < 0.5, 120)
	check(n >= 0, "A spike through its leg in the middle of a charge throws it on its face")
	await no_more()


func a_car_knocks_the_shield_aside() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -14))
	b.set_target(exo)
	var c := car(Vector3(0.8, 1.6, -3.0), PI * 0.5)
	c.linear_velocity = (shield() + Vector3(0.8, 0.5, 0) - c.position).normalized() * 23.0
	c.set_meta(&"by", exo)
	var n := await until(func() -> bool: return b.aside > 0.0, 60)
	check(n >= 0, "A car thrown at the shield knocks it aside")
	check(b.is_open(), "One heavy blow goes in then")
	await done()


func a_barrel_does_not() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -14))
	b.set_target(exo)
	var c := box(Vector3(0.8, 1.6, -3.0), Vector3(0.6, 0.9, 0.6), 90.0)
	c.linear_velocity = (shield() - c.position).normalized() * 30.0
	c.set_meta(&"by", exo)
	var n := await until(func() -> bool: return b.aside > 0.0, 60)
	check(n < 0 and b.hull == b.max_hull, "Something light just rings on it")
	await done()


func a_stomp_on_its_head_opens_it() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -14))
	b.set_target(exo)
	var p := b.part(&"head")
	b.react.bumped(exo, p, Vector3.DOWN * 16.0, p.global_position + Vector3.UP * 0.3, Vector3.DOWN)
	await ticks(3)
	check(b.aside > 0.0 and b.is_open(), "Who comes down on its head makes it throw up its shield")
	await done()


func fire_opens_the_lids_over_its_reactor() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -20), Vector3(0, 0, -60))
	b.set_target(null)
	b.react.burn(8.0, exo)
	var bare := 0
	for i in 420:
		await ticks(1)
		bare += int(b.part(&"reactor").weak)
	check(bare > 120, "Burning it has to let the heat out: the lids stand open again and again (%d of 420)" % bare)
	check(b.react.fire > 0.0 or b.react.wet <= 0.0, "It burned the whole time")
	await done()


func water_puts_its_reactor_out() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -30))
	b.set_target(exo)
	b.idle = false
	b._charge_wait = 0.0
	b._shell_wait = 0.0
	b._pause = 0.0
	b.douse()
	var did := {}
	b.acted.connect(func(what: StringName) -> void: did[what] = true)
	var from := b.center()
	await ticks(300)
	check(not did.has(&"wind") and not did.has(&"shell"), "Soaked it neither charges nor shoots for a while %s" % [did.keys()])
	var went := from.distance_to(b.center())
	check(went > 2.0 and went < 11.0, "It only trudges on (%.1f m in 5 s)" % went)
	b._charge_wait = 0.0
	b._shell_wait = 0.0
	var n := await until(func() -> bool: return did.has(&"wind") or did.has(&"shell") or did.has(&"slam"), 480)
	check(n >= 0, "Then its reactor is hot again")
	await done()


func water_into_the_open_reactor_bursts() -> void:
	await set_up()
	await bulwark(Vector3(0, 0.05, -20))
	b.set_target(null)
	b.vent(3.0)
	await ticks(30)
	check(b.part(&"reactor").weak, "Its lids stand open")
	var was := b.hull
	b.douse()
	await ticks(5)
	check(was - b.hull > 60.0 and b.stun_left > 0.5, "Water into the open reactor bursts in there (%.0f)" % (was - b.hull))
	was = b.hull
	b.douse()
	await ticks(5)
	check(b.hull == was, "Once, not with every drop")
	await done()


func it_shoves_a_car_at_the_player() -> void:
	await set_up()
	exo.global_position = Vector3(0, 0.05, 4)
	await bulwark(Vector3(0, 0.05, -20), Vector3(0, 0, 40))
	b.set_target(exo)
	var c := car(Vector3(1.0, 0.45, -12.0), PI * 0.5)
	await ticks(10)
	b.idle = false
	b._slam_wait = 99.0
	b._charge_wait = 99.0
	b._shell_wait = 99.0
	var near := INF
	var fast := 0.0
	for i in 600:
		await ticks(1)
		near = minf(near, c.global_position.distance_to(exo.global_position))
		fast = maxf(fast, c.linear_velocity.length())
	check(fast > 9.0, "A car that stands in its way it shoves at the player (%.0f m/s)" % fast)
	check(near < 5.0, "And it aims with it (%.1f m from him)" % near)
	await done()


# ------------------------------------------------------------ with the real exo, for its spikes

func with_the_real_exo() -> Exo:
	y = yard(false)
	Game.arena = y
	var e: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	e.position = Vector3(0, 0, 20)
	y.add_child(e)
	await ticks(10)
	return e


func spike(e: Exo, p: RobotPart, way: Vector3) -> void:
	var s := RailSpike.new()
	s.exo = e
	s.plant(p, p.global_transform * p.center_of_mass, way)
	e.pile.spikes.append(s)


func no_more() -> void:
	y.queue_free()
	await ticks(2)
