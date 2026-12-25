extends ReactCase
## The Paver, and what the gadgets, fire, water and current do to it.

var p: Paver


func run() -> void:
	await a_car_on_its_roller_is_reeled_in_and_jams_it()
	await a_bench_on_its_roller_is_ground_up_and_does_not_stop_it()
	await a_paver_tied_to_a_pillar_by_its_roller_runs_into_it()
	await a_burning_paver_leaves_a_trail_of_fire()
	await a_soaked_paver_stands_still_in_its_own_concrete()
	await a_fork_rattles_its_hopper_open()
	await a_stomp_on_a_flap_throws_its_hopper_open()
	await current_throws_its_hopper_open()


func paver(at: Vector3, looks := Vector3.INF) -> void:
	p = (load("res://robots/ground/paver.tscn") as PackedScene).instantiate() as Paver
	p.position = at
	y.add_child(p)
	if looks.is_finite():
		p.look_at(Vector3(looks.x, at.y, looks.z), Vector3.UP)
		for q in p.parts:
			q.snap(p.global_transform * p._rest_of(q))
	p.begin_nothing()
	await ticks(30)


func throat_is_bare() -> bool:
	return p.part(&"throat").weak


## It stands there and looks past the player: his line on the roller is free.
func with_a_line_on_the_roller(thing: Vector3) -> void:
	await link(p.part(&"drum").global_position + Vector3(0.6, 0.35, 0.9), thing)


func a_car_on_its_roller_is_reeled_in_and_jams_it() -> void:
	await set_up()
	await paver(Vector3(-5, 0.05, -21), Vector3(-5, 0, 20))
	p.set_target(null)
	var car := box(Vector3(13, 1.0, -11), Vector3(4.4, 1.5, 2.0), 1400.0)
	await ticks(20)
	await with_a_line_on_the_roller(car.global_position)
	check(not belt.tether.links.is_empty() and (p.react as PaverReact).winder.winds(), "A cable tied to the roller winds up")
	var hull := p.hull
	var n := await until(func() -> bool: return p.stun_left > 1.0, 400)
	check(n >= 0, "What hangs on it is reeled in and jams the roller (%.1f s)" % (n / 60.0))
	check(belt.tether.links.is_empty(), "Then the cable is off")
	await ticks(25)
	check(throat_is_bare(), "Jammed it stands there with its throat open")
	check(p.hull > hull - 160.0, "The jam opens it, it does not kill it (%.0f)" % (hull - p.hull))
	await done()


func a_bench_on_its_roller_is_ground_up_and_does_not_stop_it() -> void:
	await set_up()
	await paver(Vector3(-5, 0.05, -21), Vector3(-5, 0, 20))
	p.set_target(null)
	var bench := box(Vector3(9, 0.6, -13), Vector3(1.6, 0.7, 0.6), 90.0)
	await ticks(20)
	await with_a_line_on_the_roller(bench.global_position)
	var n := await until(func() -> bool: return belt.tether.links.is_empty(), 400)
	check(n >= 0 and p.stun_left <= 0.0, "Something light on the cable is ground up and does not stop it")
	await done()


func a_paver_tied_to_a_pillar_by_its_roller_runs_into_it() -> void:
	await set_up()
	await paver(Vector3(-7, 0.05, -24), Vector3(-7, 0, 20))
	p.set_target(null)
	post(Vector3(-7, 3, -4), Vector3(2, 6, 2))
	await ticks(5)
	var z := p.center().z
	var fast := 0.0
	await with_a_line_on_the_roller(Vector3(-6.1, 1.6, -4))
	for i in 400:
		if p.stun_left > 1.0:
			break
		fast = maxf(fast, p.velocity().z)
		await ticks(1)
	check(p.stun_left > 1.0 and p.center().z > z + 5.0, "Tied to a pillar by its roller it winds itself up to it and crashes (%.1f m)" % (p.center().z - z))
	check(fast > 6.0, "As fast as it can (%.0f m/s)" % fast)
	await done()


func a_burning_paver_leaves_a_trail_of_fire() -> void:
	await set_up()
	await paver(Vector3(-14, 0.05, -14), Vector3(20, 0, -14))
	p.set_target(null)
	p.react.burn(8.0, exo)
	for i in 260:
		p.gas = 5.0
		p.core.linear_velocity.x = maxf(p.core.linear_velocity.x, 4.0)
		await ticks(1)
	check(FirePatch.all.size() >= 5, "A burning Paver leaves a trail of fire (%d)" % FirePatch.all.size())
	var small := walker(FirePatch.all[1].global_position, 300.0)
	await ticks(30)
	check(small.react.fire > 0.0, "What walks through the trail catches fire")
	await done()


func a_soaked_paver_stands_still_in_its_own_concrete() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -22))
	p.set_target(exo)
	p.react.burn(8.0, exo)
	await ticks(10)
	p.douse()
	await ticks(30)
	var at := p.center()
	check(p.doing == Paver.SET and p.react.fire <= 0.0, "Water puts it out and sets the concrete in it")
	await ticks(200)
	check(p.center().distance_to(at) < 0.4, "It stands still in that (%.1f m)" % p.center().distance_to(at))
	await ticks(140)
	check(p.doing != Paver.SET, "After five seconds it breaks out of it")
	await done()


func a_fork_rattles_its_hopper_open() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -13))
	p.set_target(null)
	check(not throat_is_bare(), "Its throat is shut while it only drives")
	look(p.part(&"hull").global_position + Vector3(0, 0.6, 0))
	await tap(&"resonator")
	var bare := 0
	for i in 240:
		await ticks(1)
		bare += int(throat_is_bare())
	check(bare > 40 and bare < 220, "A Resonator rattles its flaps open and shut (%d of 240)" % bare)
	await done()


func a_stomp_on_a_flap_throws_its_hopper_open() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -13))
	p.set_target(null)
	var flap := p.part(&"wing_l")
	p.react.bumped(exo, flap, Vector3.DOWN * 12.0, flap.global_position + Vector3.UP, Vector3.DOWN)
	await ticks(40)
	check(throat_is_bare(), "A stomp on a flap throws the hopper open")
	await done()


func current_throws_its_hopper_open() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -13))
	p.set_target(null)
	Elements.shock(p, 48.0, exo)
	await ticks(30)
	check(throat_is_bare(), "Current throws its hopper open")
	await done()
