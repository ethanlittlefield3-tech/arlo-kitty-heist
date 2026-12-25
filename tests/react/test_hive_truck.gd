extends ReactCase
## The Hive Truck, and what the gadgets, fire, water and current do to it.

var h: HiveTruck


func run() -> void:
	await a_truck_tied_to_a_pillar_by_a_wheel_loses_it()
	await a_car_on_its_wheel_throws_it_round()
	await a_cable_on_its_door_holds_it_shut_or_tears_it_off()
	await a_spike_through_a_wheel_blocks_it()
	await thrown_on_its_side_it_gets_up_again()
	await a_soaked_truck_slides()
	await a_fork_on_the_box_shakes_them_all_out()
	await a_burning_truck_drives_to_water()
	await current_jumps_from_the_truck_to_its_brood()


func truck(at: Vector3, looks := Vector3.INF) -> void:
	h = (load("res://robots/ground/hive_truck.tscn") as PackedScene).instantiate() as HiveTruck
	h.position = at
	y.add_child(h)
	if looks.is_finite():
		h.look_at(Vector3(looks.x, at.y, looks.z), Vector3.UP)
		for q in h.parts:
			q.snap(h.global_transform * h._rest_of(q))
	h.begin_nothing()
	await ticks(40)


## Counts what it lets out.
func count_out() -> Array:
	var n := [0, 0.0]
	h.set_meta(&"count", n)
	return n


func a_truck_tied_to_a_pillar_by_a_wheel_loses_it() -> void:
	await set_up()
	await truck(Vector3(-4, 0.05, -20), Vector3(-30, 0, -20))
	h.set_target(null)
	post(Vector3(9, 3, -14), Vector3(2, 6, 2))
	await ticks(5)
	# Its left side is the one the player sees.
	var w := h.part(&"wheel_0")
	var from := h.center()
	await link(w.global_position + Vector3(0, 0, 0.3), Vector3(8.6, 1.4, -13))
	check((h.react as HiveTruckReact).winder.winds(), "A cable tied to a wheel winds up on it")
	var n := await until(func() -> bool: return not h.has(&"wheel_0"), 500)
	check(n >= 0, "Tied to a pillar by a wheel the truck loses the wheel (%.1f s)" % (n / 60.0))
	check(h.stun_left > 0.5, "That stops it for a moment")
	check(h.center().distance_to(from) > 2.0, "It was dragged there first (%.1f m)" % h.center().distance_to(from))
	await done()


func a_car_on_its_wheel_throws_it_round() -> void:
	await set_up()
	await truck(Vector3(-4, 0.05, -20), Vector3(-30, 0, -20))
	h.set_target(null)
	var car := box(Vector3(12, 1.0, -14), Vector3(4.4, 1.5, 2.0), 1400.0)
	await ticks(10)
	var yaw := h.core.global_rotation.y
	await link(h.part(&"wheel_0").global_position + Vector3(0, 0, 0.3), car.global_position)
	var n := await until(func() -> bool: return h.stun_left > 0.3, 500)
	check(n >= 0, "A car that is wound up on a wheel stuns the truck (%.1f s)" % (n / 60.0))
	await ticks(50)
	var off := absf(wrapf(h.core.global_rotation.y - yaw, -PI, PI))
	check(off > deg_to_rad(15.0), "And throws it round (%.0f degrees)" % rad_to_deg(off))
	check(h.has(&"wheel_0"), "The wheel stays on")
	await done()


func a_cable_on_its_door_holds_it_shut_or_tears_it_off() -> void:
	await set_up()
	await truck(Vector3(2, 0.05, -16), Vector3(2, 0, -60))
	var latch := h.part(&"door").global_position + Vector3(-0.6, 1.2, 0.2)
	var on_it := h.part(&"door").to_local(latch)
	post(Vector3(-7, 3, -27), Vector3(2, 6, 2))
	post(Vector3(-9, 3, -6), Vector3(2, 6, 2))
	await ticks(5)
	await link(latch, Vector3(-6.6, 1.4, -26))
	check(h.door_held() == &"cable", "A cable from its door to something before it holds the door shut (%s)" % h.door_held())
	var heaves := [0]
	h.react.heaved.connect(func(_w: StringName, _a: Vector3, _d: Vector3, _p: float) -> void: heaves[0] += 1)
	await ticks(60)
	check(heaves[0] == 0 and not h.react.busy, "The truck does not fight that cable: those inside do")
	check(h.has(&"door"), "And the door stays on")
	belt.tether.cut_all()
	await ticks(10)
	# The first cable has dragged the truck round a little.
	await link(h.part(&"door").to_global(on_it), Vector3(-8.4, 1.4, -5))
	await ticks(30)
	check(not h.has(&"door"), "A cable to something behind it tears the door off")
	await ticks(5)
	check(h.part(&"nest").weak, "And there hangs the nest")
	await done()


func thrown_on_its_side_it_gets_up_again() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -20), Vector3(0, 0, -60))
	var fast := [0.0]
	h.hurt_taken.connect(func(hit: Hit) -> void: fast[0] = maxf(fast[0], hit.speed))
	h.core.push(Vector3(1, 0.4, 0) * h.core.mass * 6.0, h.center() + Vector3.UP * 1.3)
	await ticks(40)
	check(h.core.global_basis.y.y < 0.75, "A hard blow throws it over (%.2f)" % h.core.global_basis.y.y)
	var n := await until(func() -> bool: return h.core.global_basis.y.y > 0.9 and not h.react.feet.off(), 420)
	check(n >= 0, "It gets up again by itself (%.1f s)" % (n / 60.0))
	check(fast[0] < 12.0, "It crashes as fast as its body falls, not as fast as what swings on it (%.1f m/s)" % fast[0])
	check(h.hull > h.max_hull * 0.8, "Falling over costs it a little, not most of its hull (%d of %d)" % [h.hull, h.max_hull])
	var wheels := 0
	for i in 6:
		wheels += int(h.has(StringName("wheel_%d" % i)))
	check(wheels == 6, "It can lie on its own wheels without losing them (%d left)" % wheels)
	await done()


func a_spike_through_a_wheel_blocks_it() -> void:
	y = yard(false)
	Game.arena = y
	caught = PlayCatch.new()
	OS.add_logger(caught)
	var e: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	e.position = Vector3(0, 0, 20)
	y.add_child(e)
	await truck(Vector3(-4, 0.05, -20), Vector3(-30, 0, -20))
	var w := h.part(&"wheel_0")
	var s := RailSpike.new()
	s.exo = e
	s.plant(w, w.global_position + Vector3(0, 0, 0.3), Vector3.FORWARD)
	e.pile.spikes.append(s)
	await ticks(10)
	var stuck := 0
	for f in h.feet:
		stuck += int(f.stuck > 0.0)
	check(stuck == 1, "A rail spike through a wheel blocks that wheel (%d)" % stuck)
	var n := await until(func() -> bool: return h.react._spikes().is_empty(), 500)
	check(n > 180, "Until it has torn the spike out (%.1f s)" % ((n + 10) / 60.0))
	await done()


func a_soaked_truck_slides() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -20))
	check(h._slick <= 0.0, "On a dry street its tyres hold")
	h.douse()
	await ticks(2)
	check(h._slick > 2.0, "Soaked it slides")
	await done()


func a_fork_on_the_box_shakes_them_all_out() -> void:
	await set_up()
	await truck(Vector3(-4, 0.05, -14), Vector3(-30, 0, -14))
	h.set_target(null)
	check(h.brood > 0 and h.door < 0.01, "They sit inside and the door is shut")
	look(h.part(&"hive").global_position + Vector3(0, 1.4, 1.6))
	await tap(&"resonator")
	var n := await until(func() -> bool: return h.brood <= 0, 240)
	check(n >= 0, "A Resonator on the box shakes all of them out (%.1f s)" % (n / 60.0))
	await done()


func a_burning_truck_drives_to_water() -> void:
	await set_up()
	await truck(Vector3(-16, 0.05, -20), Vector3(20, 0, -20))
	h.set_target(null)
	var j := WaterJet.start(Vector3(4, 0, -20))
	h.react.burn(8.0, exo)
	var n := await until(func() -> bool: return h.react.wet > 0.0, 500)
	check(n >= 0 and h.react.fire <= 0.0, "A burning truck drives into the water and is put out (%.1f s)" % (n / 60.0))
	j.queue_free()
	await done()


func current_jumps_from_the_truck_to_its_brood() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -20))
	var near := walker(Vector3(6, 0, -18), 300.0)
	var far := walker(Vector3(26, 0, -18), 300.0)
	h._out.append(near)
	h._out.append(far)
	await ticks(10)
	var was := near.hull
	Elements.shock(h, 40.0, exo)
	await ticks(3)
	check(near.hull < was, "Current that gets the truck jumps on to its crawlers near by")
	check(far.hull >= far.max_hull, "Not to those that are far away")
	await done()
