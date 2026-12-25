extends GadgetReal
## Every gadget on the road machine: the Paver, on its real tracks.

var p: Paver


func run() -> void:
	await _fork_on_the_mould()
	await _held_by_a_wall()
	await _flap_torn_off()
	await _its_own_roller()
	await all_done()


## The exo in the street before it. It keeps still unless a test says otherwise: what is asked here
## is what the gadgets do to it.
func _machine(at := Vector3(0, 0, -20)) -> void:
	await start()
	exo.set(&"no_harm", true)
	p = Game.spawn(&"paver", at) as Paver
	p.begin_nothing()
	p.set_target(null)
	await ticks(40)


func _wall(at: Vector3, size: Vector3) -> void:
	var s := StaticBody3D.new()
	s.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	s.add_child(c)
	s.position = at
	place.add_child(s)


func _mid(id: StringName) -> Vector3:
	var q := p.part(id)
	return q.global_transform * q.center_of_mass


## The part that casts its walls takes three good blows: one fork shakes it off.
func _fork_on_the_mould() -> void:
	await _machine()
	exo.global_position = p.core.global_transform * Vector3(6, -1.9, 9)
	await ticks(8)
	look(_mid(&"mould"))
	await click(&"resonator")
	var t := 0
	while p.has(&"mould") and t < 400:
		await ticks(1)
		t += 1
	check(not p.has(&"mould"), "One fork shakes off what casts its walls (%.1f s)" % (t / 60.0))
	await ticks(90)
	check(belt.resonator.forks.is_empty(), "And it is gone soon after")


## Tied to a wall it charges at you and does not arrive.
func _held_by_a_wall() -> void:
	await _machine(Vector3(0, 0, -34))
	_wall(Vector3(-9, 5, -46), Vector3(2, 10, 2))
	exo.global_position = Vector3(14, 0.1, -34)
	await ticks(5)
	look(_mid(&"mould"))
	await click(&"tether")
	await ticks(5)
	look(Vector3(-8.5, 5, -45))
	await click(&"tether")
	await ticks(20)
	check(belt.tether.links.size() == 1, "A cable goes from the Paver to a wall")
	exo.global_position = Vector3(0, 0.1, 6)
	p.set_target(exo)
	p.begin_charge()
	await ticks(150)
	check(p.core.global_position.z < -28.0, "It charges and gets nowhere (%.0f m off after 2.5 s)" % p.core.global_position.distance_to(exo.global_position))


## One end on a flap of its hopper, the other on a post: the flap comes off, its throat is bare.
func _flap_torn_off() -> void:
	await _machine(Vector3(0, 0, -16))
	_wall(Vector3(9, 4, -15), Vector3(1, 8, 1))
	exo.global_position = Vector3(9, 8.1, -15)
	await ticks(20)
	var had := p.parts.size()
	look(_mid(&"wing_r"))
	await click(&"tether")
	await ticks(5)
	look(Vector3(9, 6.0, -14.5))
	await click(&"tether")
	await ticks(60)
	check(p.parts.size() < had and not (p.has(&"wing_l") and p.has(&"wing_r")), "A tether tears a flap off its hopper")
	check(p.part(&"throat").weak, "so its throat lies bare")


## Its own roller, whirled and thrown back at it, from the side, where its armour is thinner.
func _its_own_roller() -> void:
	await _machine(Vector3(0, 0, -26))
	var d := p.part(&"drum")
	d.break_off(Vector3(0, 0, 4000))
	await ticks(60)
	exo.global_position = p.core.global_transform * Vector3(22, -1.9, -7)
	await ticks(5)
	look(GadgetKit.middle(d))
	press(&"grapple")
	await ticks(70)
	check(belt.haul.is_active(), "The roller that came off hangs on the hook")
	press(&"pile")
	await ticks(150)
	look(_mid(&"track_r") + Vector3.UP * 0.3)
	await ticks(5)
	var was := p.hull
	press(&"grapple", false)
	press(&"pile", false)
	await ticks(120)
	check(p.hull < was - 10.0, "Thrown back it hurts the Paver (%.0f of its hull)" % (was - p.hull))
