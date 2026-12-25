extends ReactCase
## The Hornet, and what fire, water, current, a fork, a cable and the player's own weight do to it.

var h: Hornet


func run() -> void:
	await water_chokes_its_rotors()
	await current_sets_its_gun_off()
	await fire_gets_into_its_rockets()
	await the_wind_blows_a_fire_out()
	await it_goes_through_water_to_put_itself_out()
	await fire_on_the_street_lifts_it()
	await a_fork_opens_its_hatch_until_it_rolls()
	await a_cable_gives_after_three_pulls()
	await feet_on_its_back()
	await the_open_palm_has_it_down()


func hornet(at := Vector3(0, 14, -24), calm := true) -> void:
	await set_up()
	h = await flyer(&"hornet", at) as Hornet
	h.calm = calm


func water_chokes_its_rotors() -> void:
	await hornet()
	var was := h.center().y
	var hull := h.hull
	h.react.soak()
	await ticks(3)
	check(h.rotors_running() == 0, "Water stops all four rotors of a Hornet")
	var y_ := await heights(h, 100)
	check(was - y_.x > 2.5 and was - y_.x < 7.5, "It drops like a stone (%.1f m)" % (was - y_.x))
	await ticks(120)
	check(h.rotors_running() == 4 and absf(h.velocity().y) < 2.5 and h.hull > hull - 1.0, "And catches itself before it hurts")
	h.react.soak()
	await ticks(3)
	check(h.rotors_running() == 4, "A wet Hornet does not choke again on the next drop of water")
	await done()


func current_sets_its_gun_off() -> void:
	await hornet()
	var shots := h.shots_fired
	Elements.shock(h, 60.0, exo)
	await ticks(75)
	check(h.shots_fired - shots >= 4, "Current sets a Hornet's gun off, at nothing in particular (%d rounds)" % (h.shots_fired - shots))
	check(h.center().y < 13.0, "And brings it down, where somebody without a hook can get at it (%.1f m up)" % h.center().y)
	await done()


func fire_gets_into_its_rockets() -> void:
	await hornet()
	var hull := h.hull
	h.react.burn(6.0, exo)
	await until(func() -> bool: return hull - h.hull > 40.0, 240)
	check(hull - h.hull > 40.0 and not h.dead, "A Hornet that burns for two seconds has its rockets go off in their tubes (%.0f points)" % (hull - h.hull))
	await ticks(5)
	check(h.rotors_running() < 4, "That stops a rotor for a moment")
	await done()


func the_wind_blows_a_fire_out() -> void:
	await hornet()
	h.react.burn(6.0, exo)
	var fast := 0.0
	var n := 0
	while h.react.fire > 0.0 and n < 420 and not h.dead:
		fast = maxf(fast, h.velocity().length())
		n += 1
		await ticks(1)
	check(fast > 9.0, "A burning Hornet flies as fast as it can (%.0f m/s)" % fast)
	check(n > 60 and n < 320, "And the wind puts the fire out sooner than it would have gone out (%.1f s of 6)" % (n / 60.0))
	await done()


func it_goes_through_water_to_put_itself_out() -> void:
	await hornet(Vector3(0, 9, -24))
	var jet := WaterJet.start(Vector3(14, 0.05, -34))
	await ticks(30)
	h.react.burn(6.0, exo)
	var near := INF
	for i in 300:
		near = minf(near, Vector2(h.center().x - 14.0, h.center().z + 34.0).length())
		if h.react.wet > 0.0:
			break
		await ticks(1)
	check(h.react.wet > 0.0 and h.react.fire <= 0.0, "It flies through the water of a broken hydrant to put itself out (%.1f m from it)" % near)
	jet.queue_free()
	await done()


func fire_on_the_street_lifts_it() -> void:
	await hornet(Vector3(0, 8, -24))
	var was := h.center().y
	var f := FirePatch.start(Vector3(0, 0.1, -24), 2.4, 9.0, exo)
	await ticks(150)
	check(h.center().y > was + 0.8, "The warm air over burning fuel carries it up (%.1f m)" % (h.center().y - was))
	check(h.react.fire <= 0.0, "So high up it does not catch fire")
	h.global_position.y = 2.6
	for p in h.parts:
		p.global_position.y -= h.core.global_position.y - 2.6 if p != h.core else 0.0
	h.core.global_position.y = 2.6
	h.core.linear_velocity = Vector3.ZERO
	var on := await until(func() -> bool: return h.react.fire > 0.0, 30)
	check(on >= 0, "Drawn down into the flames it does")
	f.queue_free()
	await done()


func a_fork_opens_its_hatch_until_it_rolls() -> void:
	await hornet(Vector3(0, 13, -17))
	h.calm = false
	h._rest = 99.0
	look(h.part(&"Battery").global_position + Vector3(0, -0.3, 0.9))
	await tap(&"resonator")
	var sat := await until(func() -> bool: return belt.resonator.forks.any(func(f: Resonator.Fork) -> bool: return f.sits and f.grip.robot == h), 60)
	check(sat >= 0, "A fork sits on the Hornet")
	var on: Node3D = (h.react as HornetReact)._part_of_fork()
	if on == h.core or on == h.part(&"Battery"):
		var open := await until(func() -> bool: return h.part(&"Battery").weak, 120)
		check(open >= 0, "It shakes the hatch over the battery open (%.1f s)" % (open / 60.0))
		var rolls := await until(func() -> bool: return h.doing == Hornet.Do.SHAKE, 240)
		check(rolls >= 0, "Then the Hornet has had enough and rolls")
		var off := await until(func() -> bool: return belt.resonator.forks.is_empty(), 150)
		check(off >= 0 and off < 130, "And throws the fork off (%.1f s)" % (off / 60.0))
	else:
		check(false, "The fork sits on its body (%s)" % on)
	await done()


func a_cable_gives_after_three_pulls() -> void:
	await hornet(Vector3(0, 10, -16))
	h.calm = false
	h._rest = 999.0
	post(Vector3(14, 6, -16), Vector3(2, 12, 2))
	await ticks(3)
	await link(h.core.global_position + Vector3(0.0, -0.1, 0.6), Vector3(13.2, 6, -15.2))
	check(belt.tether.links.size() == 1, "A Hornet is tied to a pillar")
	var in_ := await until(func() -> bool: return absf(h.center().x - 13.0) < 9.0, 240)
	check(in_ >= 0 and not h.dead, "The cable gets it in, on a short leash by the pillar (%.1f s)" % (in_ / 60.0))
	var l := belt.tether.links[0]
	var worn := await until(func() -> bool:
		h._rest = 9.0
		return l.wear > 0.3, 60 * 25)
	check(worn >= 0 and belt.tether.links.has(l), "It throws itself against the cable, and that frays (%.1f s)" % (worn / 60.0))
	l.wear = 0.7
	var held := await until(func() -> bool:
		h._rest = 9.0
		return not belt.tether.links.has(l) or h.dead, 60 * 25)
	check(held >= 0 and not h.dead, "Until it tears, and the Hornet is free")
	await done()


func feet_on_its_back() -> void:
	await hornet(Vector3(0, 13, -24))
	var back := h.core.global_position + Vector3(0, 0.6, 0.2)
	var was := h.velocity().y
	h.react.bumped(exo, h.core, Vector3.DOWN * 14.0, back, Vector3.DOWN)
	await ticks(2)
	check(h.velocity().y < was - 2.0, "Whoever drops onto a Hornet pushes it down (%.1f m/s)" % h.velocity().y)
	var open := await until(func() -> bool: return h.part(&"Battery").weak, 60)
	check(open >= 0 and open < 30, "And its hatch springs open under his feet (%.1f s)" % (open / 60.0))
	check((h.react as HornetReact)._carries_him(h.core) and not (h.react as HornetReact)._carries_him(h.part(&"PodFL")), "Its back carries him, a rotor does not")
	check(h.hull > h.max_hull * 0.85, "His feet alone hurt it little (%.0f of %.0f)" % [h.hull, h.max_hull])
	await done()


func the_open_palm_has_it_down() -> void:
	await hornet(Vector3(0, 10, -14))
	await ticks(20)
	var far := h.center().distance_to(exo.global_position)
	look(h.center())
	Input.action_press(&"palm")
	for i in 150:
		look(h.center())
		await ticks(1)
	var now := h.center().distance_to(exo.global_position)
	check(far - now > 3.0, "The open palm draws a Hornet down out of the sky (from %.0f to %.0f m)" % [far, now])
	Input.action_release(&"palm")
	await done()
