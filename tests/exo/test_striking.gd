extends ExoCase
## The piledriver, the rail spike, the slam and the Rebound Plate.

func run() -> void:
	await start()
	var d := target(Vector3(0, 1.5, -3.6))
	await tap(&"pile", 3)
	await ticks(12)
	check(d.hits.size() == 1, "a tap is one jab")
	if d.hits.size() > 0:
		near(d.hits[0].amount, 20.0, 1.0, "a jab from standing is 20 points")
	await ticks(20)
	await tap(&"pile", 3)
	await ticks(12)
	check(d.hits.size() == 2, "jabs follow each other within half a second")

	await start()
	d = target(Vector3(0, 1.5, -3.6))
	want.pile = true
	await ticks(75)
	near(exo.pile.level, 1.0, 0.01, "held for a second it is fully cocked")
	want.pile = false
	await ticks(14)
	check(d.hits.size() == 1 and absf(d.hits[0].amount - 140.0) < 8.0, "a full ram is 140 points")
	check(exo.pile.spikes.size() == 1, "a full ram leaves the spike in the target")
	await ticks(70)
	check(d.of(Hit.PILE).size() >= 3, "the spike in a robot goes on hurting it")
	await tap(&"pile", 3)
	await ticks(14)
	var driven := d.of(Hit.SPIKE)
	check(driven.size() == 1, "striking the spike again drives it home")
	if driven.size() == 1:
		check(driven[0].amount > 160.0, "and that is the bigger blow (%.0f)" % driven[0].amount)
	check(exo.pile.spikes.is_empty(), "the spike is used up")

	# The thing a spike stood in is gone, and the spike with it.
	await start()
	d = target(Vector3(0, 1.5, -3.6))
	want.pile = true
	await ticks(75)
	want.pile = false
	await ticks(14)
	check(exo.pile.spikes.size() == 1, "a spike stands in a robot")
	await ticks(30)
	d.free()
	await ticks(3)
	check(exo.pile.spikes.is_empty(), "when the robot is gone, its spike is no longer counted")
	want.move = Vector2(0, 1)
	await ticks(40)
	want.move = Vector2.ZERO
	check(flat_speed() > 8.0, "and the suit still walks (%.1f)" % flat_speed())
	await ticks(30)
	d = target(exo.global_position + Vector3(0, 1.5, -3.6))
	await tap(&"pile", 3)
	await ticks(12)
	check(d.hits.size() == 1, "and the pile still strikes")

	await start()
	d = target(Vector3(0, 1.5, -10.0))
	want.pile = true
	await ticks(75)
	want.pile = false
	await ticks(35)
	check(d.hits.size() >= 1, "a charged ram throws the suit at a target nine metres off")
	if d.hits.size() >= 1:
		check(d.hits[0].amount > 150.0, "and hits harder for the speed (%.0f)" % d.hits[0].amount)

	await start()
	var car := crate(Vector3(0, 0.95, -3.4), 1400.0, 1.8)
	await ticks(10)
	want.pile = true
	await ticks(75)
	want.pile = false
	await ticks(60)
	check(car.global_position.z < -6.0, "a full ram knocks a car down the street (%.1f)" % car.global_position.z)

	await start()
	exo.eye.pitch = -1.4
	want.pile = true
	await ticks(75)
	want.pile = false
	var top := 0.0
	for i in 60:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	check(top > 4.0, "punching the street throws the suit up (%.1f m)" % top)

	await start(Vector3(0, 14, 0))
	exo.global_position.y = 14.0
	d = target(Vector3(3.0, 1.0, 0.0), Vector3(1.5, 2, 1.5))
	var light := crate(Vector3(-3, 0.4, 0), 60.0, 0.8)
	exo.eye.pitch = -1.2
	want.pile = true
	await ticks(20)
	want.pile = false
	await ticks(50)
	check(d.of(Hit.SLAM).size() == 1, "let go in the air, looking down: the slam reaches what stands around (%d)" % d.of(Hit.SLAM).size())
	check(light.global_position.length() > 4.0, "and throws loose things away")

	# the plate
	await start()
	var h := Hit.make(Hit.SHOT, 10.0, Vector3(0, 1.5, -5), Vector3(0, 0, 1), null, null, 200.0)
	near(exo.take_hit(h), 10.0, 0.01, "without the plate a shot gets through")
	near(exo.hull, 90.0, 0.01, "and costs hull")
	want.plate = true
	await ticks(30)
	near(exo.take_hit(h), 0.0, 0.01, "the plate eats what comes from the front")
	near(exo.hull, 90.0, 1.5, "and the hull is spared")
	var back := Hit.make(Hit.SHOT, 10.0, Vector3(0, 1.5, 5), Vector3(0, 0, -1))
	near(exo.take_hit(back), 10.0, 0.01, "a blow in the back gets through")
	for i in 6:
		exo.take_hit(h)
	var kept := exo.plate.level()
	check(kept > 0.5, "it keeps what it eats (%.2f)" % kept)
	d = target(Vector3(0, 1.5, -5.0))
	light = crate(Vector3(1.5, 0.4, -4), 60.0, 0.8)
	var behind := target(Vector3(0, 1.5, 5.0))
	await ticks(3)
	want.plate = false
	await ticks(30)
	check(d.of(Hit.REBOUND).size() == 1, "letting go sends it back out the way it looks (%d)" % d.of(Hit.REBOUND).size())
	check(behind.hits.is_empty(), "and not behind it")
	check(light.global_position.z < -6.0, "loose things fly with the wave (%.1f)" % light.global_position.z)
	near(exo.plate.level(), 0.0, 0.001, "and the plate is empty again")

	await start()
	want.plate = true
	await ticks(3)
	exo.take_hit(h)
	var quick := exo.plate.stored
	await start()
	want.plate = true
	await ticks(30)
	exo.take_hit(h)
	check(quick > exo.plate.stored * 1.5, "raised in the very moment, it keeps double")

	await start(Vector3.ZERO)
	exo.global_position.y = 16.0
	exo.eye.pitch = -1.3
	want.plate = true
	await ticks(80)
	check(exo.plate.level() > 0.25, "it eats a fall when it is held down (%.2f)" % exo.plate.level())
	want.plate = false
	await ticks(3)
	check(exo.velocity.y > 5.0, "and gives it back as a jump (%.1f m/s)" % exo.velocity.y)

	# What it lunges at is taken out of the world, as a chunk that breaks to dust.
	await start(Vector3(20, 0, 20))
	d = target(Vector3(20, 1.5, 10.0))
	want.pile = true
	await ticks(75)
	want.pile = false
	for i in 30:
		if exo.pile.state != PileDriver.State.LUNGE:
			await ticks(1)
	check(exo.pile.state == PileDriver.State.LUNGE, "a full ram leaps at what stands out of reach")
	d.get_parent().remove_child(d)
	await ticks(5)
	check(absf(exo.velocity.x) < 5.0, "when that is gone on the way, the suit is not pulled to the middle of the map (%.0f m/s to the side)" % absf(exo.velocity.x))
	d.free()

	await _spike_in_a_wall()
	await _spike_in_rubble()

## The wall stands on without the part the spike was in.
func _spike_in_a_wall() -> void:
	await start(Vector3(0, 0, -4))
	var house := Breakable.build(CityPlans.get_plan(&"exchange"), place)
	Wreck.prepare()
	await ticks(20)
	var there := Vector3(7.0, 2.2, -16.5)
	var hit := Phys.ray(exo, exo.eye.eye_now(), there, Layers.WORLD)
	var s := RailSpike.new()
	s.exo = exo
	s.plant(hit.collider, hit.position, Vector3(0, 0, -1), hit.shape)
	await ticks(40)
	check(is_instance_valid(s) and s.set_in, "a spike stands in a wall")
	_off(house, there)
	await ticks(40)
	check(not is_instance_valid(s), "that part of the wall falls away: the spike does not stay in the air")
	house.free()
	await ticks(2)

## Rubble that is swept up goes into a drawer, and the next piece that breaks off is the same body.
func _spike_in_rubble() -> void:
	await start(Vector3(0, 0, -4))
	var house := Breakable.build(CityPlans.get_plan(&"exchange"), place)
	Wreck.prepare()
	await ticks(20)
	var d := _off(house, Vector3(7.0, 2.2, -16.5))
	await ticks(5)
	var s := RailSpike.new()
	s.exo = exo
	s.plant(d, d.global_position + Vector3.UP * 0.3, Vector3.DOWN)
	exo.pile.spikes.append(s)
	await ticks(20)
	check(is_instance_valid(s) and s.set_in, "a spike stands in a loose piece of wall")
	Wreck.retire(d)
	await ticks(2)
	check(not is_instance_valid(s) and exo.pile.spikes.is_empty(), "the piece is swept up: the spike falls out of it")
	var next := _off(house, Vector3(-7.0, 2.2, -16.5))
	await ticks(2)
	check(next == d, "the next piece that breaks off is the same body")
	check(next.get_children().filter(func(n: Node) -> bool: return n is RailSpike).is_empty(), "and carries no spike of an older one")
	house.free()
	await ticks(2)

## The piece of the house that stands there comes off it.
func _off(house: Breakable, at: Vector3) -> Debris:
	var hit := Phys.ray(exo, exo.eye.eye_now(), at, Layers.WORLD)
	var body := hit.collider as BreakBody
	return house._let_go(PackedInt32Array([body.el[hit.shape] >> 6]), PackedInt32Array(), Vector3(0, 0, 7), Vector3.ZERO)
