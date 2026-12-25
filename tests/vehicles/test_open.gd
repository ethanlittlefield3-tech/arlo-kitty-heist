extends ReactCase
## What the player does to throw the Paver and the Hive Truck out of step, and how they show that
## they stand open for one heavy blow.

var p: Paver
var b: HiveTruck
var said: Array[StringName] = []
var lasted := 0.0


func run() -> void:
	await rubble_in_the_throat()
	await a_cable_round_the_roller()
	await its_slam_caught_on_the_plate()
	await a_lost_track()
	await a_door_held_shut()
	await a_jack_kicked_away()
	await a_ram_into_a_wall()
	await on_its_side()


func paver(at: Vector3, looks: Vector3) -> void:
	p = _robot(&"paver", at, looks) as Paver
	p.begin_nothing()
	await ticks(30)


func truck(at: Vector3, looks: Vector3) -> void:
	b = _robot(&"hive_truck", at, looks) as HiveTruck
	b.begin_nothing()
	await ticks(30)


func _robot(kind: StringName, at: Vector3, looks: Vector3) -> Robot:
	var r := (load(Game.ROBOTS[kind]) as PackedScene).instantiate() as Robot
	r.position = at
	y.add_child(r)
	r.look_at(Vector3(looks.x, at.y, looks.z), Vector3.UP)
	for q in r.parts:
		q.snap(r.global_transform * r._rest_of(q))
	said = []
	lasted = 0.0
	r.opened.connect(func(why: StringName, s: float) -> void:
		said.append(why)
		lasted = s)
	return r


## It has just been thrown out of step: does it show, does it stop, is it over in time?
func _shows(r: Vehicle, why: StringName, what: String, over_in := 2.6) -> void:
	check(r.is_open() and said.has(why), "%s (%s)" % [what, r.open_why])
	check(lasted >= 1.2 and lasted <= 2.5, "for long enough to see it and to use it, not longer (%.1f s)" % lasted)
	await ticks(24)
	check(r.alarm > 0.9, "Its lamps flicker")
	var n := await until(func() -> bool: return not r.is_open(), int(over_in * 60.0))
	check(n >= 0, "Then it is over")
	await ticks(30)
	check(r.dead or r.alarm < 0.1 or r.is_open(), "and its lamps are steady again")


func rubble_in_the_throat() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -20), Vector3.ZERO)
	p.begin_jam()
	await ticks(1)
	# It chokes, bursts, and lies there: one thing after the other.
	await _shows(p, &"jam", "A Paver that chokes stands open", 5.0)
	await done()


func a_cable_round_the_roller() -> void:
	await set_up()
	await paver(Vector3(-5, 0.05, -21), Vector3(-5, 0, 20))
	p.set_target(null)
	var car := box(Vector3(13, 1.0, -11), Vector3(4.4, 1.5, 2.0), 1400.0)
	await ticks(20)
	await link(p.part(&"drum").global_position + Vector3(0.6, 0.35, 0.9), car.global_position)
	await until(func() -> bool: return p.is_open(), 400)
	await _shows(p, &"tied", "What its roller winds up and chokes on opens it")
	await done()


func its_slam_caught_on_the_plate() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -9), Vector3.ZERO)
	p.set_target(exo)
	p.begin_wave()
	await until(func() -> bool: return p.t > 0.7, 120)
	# As the plate does it when it catches a blow at the last moment.
	p.opened.connect(func(_why: StringName, _s: float) -> void: pass)
	await until(func() -> bool: return p._slammed or p.lift < 0.2, 60)
	p.open_up(1.6, &"guard")
	var up := 0.0
	for i in 20:
		await ticks(1)
		up = maxf(up, p.lift)
	check(up > 0.3, "Its slam caught on the plate, its roller is thrown up again (%.2f)" % up)
	await _shows(p, &"guard", "and it stands open")
	await done()


func a_lost_track() -> void:
	await set_up()
	await paver(Vector3(0, 0.05, -24), Vector3.ZERO)
	p.set_target(exo)
	p.part(&"track_l").break_off(Vector3.LEFT * 6000.0)
	await ticks(1)
	await _shows(p, &"trip", "A Paver that loses a track stands open")
	p.idle = false
	p._wave_wait = 99.0
	said.clear()
	var from := p.core.global_position
	var way := p.ahead()
	var n := await until(func() -> bool: return said.has(&"trip"), 60 * 9)
	check(n > 60, "It drags itself on, and each time it digs itself in it is open again (%.1f s)" % (n / 60.0))
	check(p.core.global_position.distance_to(from) > 1.5 or absf(p.ahead().signed_angle_to(way, Vector3.UP)) > 0.5, "On one track it still comes round (%.1f m)" % p.core.global_position.distance_to(from))
	await done()


func a_door_held_shut() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -20), Vector3.ZERO)
	box(b.core.global_transform * Vector3(0, -0.05, 5.5), Vector3(1.8, 2.4, 1.0), 900.0)
	await ticks(20)
	check(b.door_held() == &"rubble", "Something heavy lies behind its door (%s)" % b.door_held())
	b.begin_unload()
	await until(func() -> bool: return b.is_open(), 240)
	await _shows(b, &"jam", "A truck that can not open its door stands open", 5.0)
	await done()


func a_jack_kicked_away() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -20), Vector3.ZERO)
	b.begin_unload()
	await until(func() -> bool: return b.jacks > 0.9, 240)
	await ticks(10)
	check(b.weak_points().size() >= 2, "Standing on its jacks they are weak spots")
	Hit.deal(b.part(&"jack_l"), Hit.make(Hit.PILE, 50.0, b.part(&"jack_l").global_position, Vector3.RIGHT, exo, exo))
	check(not b.has(&"jack_l"), "One good kick takes one away")
	var lean := 0.0
	for i in 40:
		await ticks(1)
		lean = maxf(lean, b.core.global_basis.x.y)
	check(lean > 0.05, "The truck comes down on that side (%.2f)" % lean)
	await _shows(b, &"trip", "and stands open")
	check(b.stands_on >= 5 and not b.dead, "Then it goes on without it")
	await done()


func a_ram_into_a_wall() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -34), Vector3(0, 0, 20))
	post(Vector3(0, 4, -8), Vector3(9, 8, 3))
	await ticks(5)
	b.set_target(exo)
	b.begin_ram()
	await until(func() -> bool: return b.is_open(), 300)
	await _shows(b, &"stun", "A truck that rams something stronger than itself stands open")
	await done()


func on_its_side() -> void:
	await set_up()
	await truck(Vector3(0, 0.05, -24), Vector3.ZERO)
	b.core.push(Vector3(1, 0.4, 0) * b.core.mass * 6.0, b.center() + Vector3.UP * 1.3)
	await until(func() -> bool: return b.is_open(), 90)
	check(b.is_open(), "Thrown over it is open while it lies there (%s)" % [said])
	await ticks(20)
	check(b.alarm > 0.9, "and shows it")
	await done()
