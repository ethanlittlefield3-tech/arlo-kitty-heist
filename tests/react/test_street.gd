extends ReactCase
## What the street has in it: water and current.

var house: Breakable
var mains: Mains


## A few things of the street, alone in the yard: [kind, x, z].
func street(some: Array) -> void:
	var plan := CityPlan.new()
	plan.id = &"street"
	for s: Array in some:
		var piece: StringName = CityStreet.lamp() if s[0] == &"lamp" else CityStreet.small(s[0])
		plan.add(piece, Transform3D(Basis.IDENTITY, Vector3(s[1], 0, s[2])), CityPart.PROP, 0, PackedInt32Array(), 1, Color.WHITE)
	plan.measure()
	house = Breakable.build(plan, y)
	mains = Mains.new()
	y.add_child(mains)
	await ticks(3)


## Knocks one of them over.
func knock(i: int, dir := Vector3.RIGHT) -> void:
	var h := Hit.make(Hit.PILE, 60.0, house.middle[i], dir, exo, null, 900.0)
	house.take_hit(h, house.storeys[0])
	await ticks(8)


func jet() -> WaterJet:
	return WaterJet.all[-1] if not WaterJet.all.is_empty() else null


func run() -> void:
	await a_hydrant_that_is_knocked_off_lets_its_water_out()
	await the_water_throws_a_light_robot_into_the_air_and_only_wets_a_heavy_one()
	await the_water_carries_the_exo_up()
	await a_burning_robot_runs_to_a_hydrant_knocks_it_over_and_is_put_out()
	await a_robot_tied_to_a_power_box_that_tears_it_off_gets_the_current()
	await a_torn_off_power_box_shocks_the_first_robot_it_is_thrown_into()
	await the_stump_of_a_power_box_shocks_every_robot_that_stands_in_the_same_water()
	await a_robot_that_runs_a_street_lamp_over_gets_a_small_shock()
	await fuel_burns_on_where_a_car_went_up_and_sets_a_robot_alight()
	await burning_fuel_hurts_the_player_who_stays_in_it()
	await burning_fuel_sets_a_car_alight()
	await water_puts_burning_fuel_out()
	await fuel_burns_on_the_street_and_not_in_the_air()


func a_hydrant_that_is_knocked_off_lets_its_water_out() -> void:
	await set_up()
	await street([[&"hydrant", 6.0, -12.0]])
	check(mains.points.size() == 1 and jet() == null, "A hydrant that stands lets no water out")
	await knock(0)
	var j := jet()
	check(j != null and j.global_position.distance_to(Vector3(6, 0, -12)) < 0.5, "A hydrant that is knocked off lets its water out where it stood")
	await ticks(60)
	check(j.high() > 7.0, "The water stands two storeys high (%.1f m)" % j.high())
	await done()


func the_water_throws_a_light_robot_into_the_air_and_only_wets_a_heavy_one() -> void:
	await set_up()
	await street([[&"hydrant", 6.0, -14.0], [&"hydrant", -8.0, -14.0]])
	var small := walker(Vector3(6, 0, -14.6), 300.0)
	var big := walker(Vector3(-8, 0, -15.4), 6000.0)
	await ticks(30)
	await knock(0)
	await knock(1)
	var top := 0.0
	var low := small.center().y
	for i in 120:
		top = maxf(top, small.center().y)
		await ticks(1)
	check(top > low + 2.0, "The water throws a small robot into the air (%.1f m)" % (top - low))
	check(big.center().y < 4.0 and not big.flung, "The water does not move a heavy robot")
	check(small.react.wet > 0.0 and big.react.wet > 0.0, "A robot in the water is wet")
	await done()


func the_water_carries_the_exo_up() -> void:
	await set_up()
	await street([[&"hydrant", 0.0, -6.0]])
	await knock(0)
	var body := box(Vector3(0, 0.8, -6), Vector3(1.0, 1.0, 1.0), 300.0)
	var top := 0.0
	for i in 150:
		top = maxf(top, body.global_position.y)
		await ticks(1)
	check(top > 4.0, "A crate rides up on the water (%.1f m)" % top)
	await done()


func a_burning_robot_runs_to_a_hydrant_knocks_it_over_and_is_put_out() -> void:
	await set_up()
	await street([[&"hydrant", 10.0, -26.0]])
	var r := walker(Vector3(-4, 0, -26), 6000.0, Vector3(-4, 0, -40))
	await ticks(30)
	r.react.burn(20.0, exo)
	check(r.react.fire > 0.0, "A robot can be set on fire")
	var took := await until(func() -> bool: return jet() != null, 500)
	check(took >= 0, "A burning robot runs to a hydrant and knocks it over (after %d ticks)" % took)
	took = await until(func() -> bool: return r.react.fire <= 0.0, 200)
	check(took >= 0 and r.react.wet > 0.0 and not r.dead, "The water puts it out")
	await done()


func a_robot_tied_to_a_power_box_that_tears_it_off_gets_the_current() -> void:
	await set_up()
	await street([[&"cabinet", 6.0, -14.0]])
	var r := walker(Vector3(-3, 0, -14), 6000.0, Vector3(-3, 0, 0))
	await ticks(20)
	await link(r.core.global_position + Vector3.RIGHT * 1.4, Vector3(6, 0.8, -13.75))
	check(belt.tether.links.size() == 1, "A cable holds on to a power box")
	var before := r.hull
	var took := await until(func() -> bool: return mains.points.is_empty(), 600)
	check(took >= 0, "A robot that is tied to a power box pulls it off its foot (after %d ticks)" % took)
	await ticks(4)
	check(r.hull < before - 25.0 and r.stun_left > 0.3, "It gets the current through the cable (%.0f points)" % (before - r.hull))
	await done()


func a_torn_off_power_box_shocks_the_first_robot_it_is_thrown_into() -> void:
	await set_up()
	await street([[&"cabinet", 0.0, -12.0]])
	await knock(0, Vector3.FORWARD)
	var d: Debris = mains._live[0].body if not mains._live.is_empty() else null
	check(d != null, "A power box that was torn off still has current in it")
	if d:
		var r := walker(Vector3(0, 0, -34), 6000.0)
		await ticks(20)
		d.global_position = Vector3(0, 3.0, -28)
		d.reset_physics_interpolation()
		d.linear_velocity = Vector3(0, 1, -18)
		var before := r.hull
		await ticks(40)
		check(r.stun_left > 0.2 and r.hull < before - 25.0, "It shocks the first robot it hits (%.0f points)" % (before - r.hull))
		check(Mains.touch(d) == 0.0, "After one shock it is empty")
	await done()


func the_stump_of_a_power_box_shocks_every_robot_that_stands_in_the_same_water() -> void:
	await set_up()
	await street([[&"cabinet", 4.0, -20.0], [&"hydrant", 0.0, -20.0]])
	var wet := walker(Vector3(-3.4, 0, -20), 6000.0)
	var dry := walker(Vector3(-16, 0, -20), 6000.0)
	await ticks(20)
	await knock(1)
	await ticks(420)
	check(jet().pool() > 5.0, "The water leaves a pool")
	var a := wet.hull
	var b := dry.hull
	await knock(0)
	await ticks(20)
	check(wet.hull < a - 15.0, "The stump of a power box shocks who stands in the same pool (%.0f points)" % (a - wet.hull))
	check(dry.hull == b, "Who stands outside the pool gets nothing")
	await done()


func a_robot_that_runs_a_street_lamp_over_gets_a_small_shock() -> void:
	await set_up()
	await street([[&"lamp", 0.0, -20.0]])
	var r := walker(Vector3(-9, 0, -20), 6000.0)
	await ticks(20)
	r.walk = Vector3(6, 0, 0)
	var before := r.hull
	var took := await until(func() -> bool: return mains.points.is_empty(), 300)
	check(took >= 0, "A robot runs a street lamp over (after %d ticks)" % took)
	await ticks(4)
	check(r.hull < before - 10.0 and r.hull > before - 60.0, "The lamp gives it a small shock (%.0f points)" % (before - r.hull))
	await done()


func fuel_burns_on_where_a_car_went_up_and_sets_a_robot_alight() -> void:
	await set_up()
	await street([])
	check(FirePatch.all.is_empty(), "Nothing burns on the street before")
	Wreck.blast(Vector3(8, 0.8, -14), 6.0, 180.0, 8000.0, exo)
	await ticks(30)
	check(FirePatch.all.size() == 1, "Where a car went up its fuel burns on")
	var r := walker(Vector3(8, 0, -14), 1200.0)
	await ticks(30)
	check(r.react.fire > 0.0, "A robot that walks into it burns")
	Wreck.blast(Vector3(-8, 0.8, -14), 3.0, 42.0, 2000.0, exo)
	await ticks(5)
	check(FirePatch.all.size() == 1, "A shell has no fuel in it")
	await ticks(600)
	check(FirePatch.all.is_empty(), "After a while it burns out")
	await done()


func burning_fuel_hurts_the_player_who_stays_in_it() -> void:
	var c := GadgetReal.new()
	add_child(c)
	await c.set_up()
	var e := c.exo
	await ticks(20)
	var hull: float = e.hull
	FirePatch.start(e.global_position, 2.0)
	await ticks(100)
	var lost: float = hull - e.hull
	check(lost >= 4.0 and lost <= 20.0, "Burning fuel hurts the player who stands in it, a little at a time (%.0f)" % lost)
	await c.done()
	c.queue_free()


func burning_fuel_sets_a_car_alight() -> void:
	await set_up()
	await street([])
	var car := BigCar.make(BigCar.SEDAN, Transform3D(Basis.IDENTITY, Vector3(6, 0.1, -14)), y) if BigCar.has_method(&"make") else null
	if car == null:
		await done()
		return
	await ticks(20)
	FirePatch.start(car.global_position, 2.0)
	var n := await until(func() -> bool: return car.state != BigCar.FINE, 300)
	check(n > 60, "A car that stands in burning fuel burns after a while (%.1f s)" % (n / 60.0))
	await done()


func water_puts_burning_fuel_out() -> void:
	await set_up()
	await street([[&"hydrant", 6.0, -14.0]])
	FirePatch.start(Vector3(8, 0.2, -14), 1.6)
	await ticks(20)
	check(FirePatch.all.size() == 1, "It burns")
	await knock(0)
	await ticks(120)
	check(FirePatch.all.is_empty(), "Water puts burning fuel out")
	check(FirePatch.start(Vector3(6.5, 0.2, -13)) == null, "In a pool nothing catches fire")
	await done()


func fuel_burns_on_the_street_and_not_in_the_air() -> void:
	await set_up()
	await street([])
	check(FirePatch.start(Vector3(8, 9.0, -14)) == null, "What blows up high in the air leaves nothing burning there")
	for i in 20:
		FirePatch.start(Vector3(-30 + i * 3.0, 0.2, -20), 1.4)
	await ticks(3)
	check(FirePatch.all.size() <= FirePatch.MOST, "There are never more than %d fires" % FirePatch.MOST)
	await done()
