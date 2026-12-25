extends ReactCase
## The Magpie, and what makes it let go of its loot.

var m: Magpie


func run() -> void:
	await a_fright_opens_its_claws(&"fire")
	await a_fright_opens_its_claws(&"current")
	await a_fright_opens_its_claws(&"water")
	await a_fright_opens_its_claws(&"somebody who runs into it")
	await soaked_it_sits_down_to_dry()
	await it_pecks_a_fork_off()


func magpie(at := Vector3(0, 13, -20)) -> void:
	await set_up()
	m = await flyer(&"magpie", at) as Magpie


## It carries something.
func laden() -> RigidBody3D:
	var c := box(m.core.global_position + Vector3(0, -1.6, 0), Vector3(0.6, 0.6, 0.6), 160.0)
	await ticks(1)
	m.loot = c
	m._grab(c)
	m.go(Magpie.Mind.CARRY)
	await ticks(20)
	return c


func a_fright_opens_its_claws(what: StringName) -> void:
	await magpie()
	var c := await laden()
	check(m.cargo == c, "A Magpie carries a block")
	match what:
		&"fire": m.react.burn(4.0, exo)
		&"current": Elements.shock(m, 40.0, exo)
		&"water": m.react.soak()
		_: m.react.bumped(exo, m.core, Vector3(0, 0, -15.0), m.core.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await ticks(2)
	check(m.cargo == null, "It drops it: %s" % what)
	await done()


func soaked_it_sits_down_to_dry() -> void:
	await magpie()
	post(Vector3(24, 5, -20), Vector3(12, 10, 12))
	post(Vector3(-24, 5, -20), Vector3(12, 10, 12))
	post(Vector3(0, 5, -44), Vector3(12, 10, 12))
	await ticks(3)
	m.go(Magpie.Mind.SEEK)
	m._raids = 0
	m.react.soak()
	await ticks(20)
	check(m.react.pace < 0.7, "Soaked it flies slowly (%.2f)" % m.react.pace)
	var goes := await until(func() -> bool: return m.mind == Magpie.Mind.TO_PERCH or m.mind == Magpie.Mind.PERCH, 240)
	check(goes >= 0, "And goes to sit on a roof (%.1f s)" % (goes / 60.0))
	await done()


func it_pecks_a_fork_off() -> void:
	await magpie(Vector3(0, 11, -14))
	var sat := -1
	for i in 6:
		look(m.core.global_position + m.velocity() * 0.12)
		await tap(&"resonator")
		sat = await until(func() -> bool: return belt.resonator.forks.any(func(f: Resonator.Fork) -> bool: return f.sits and f.grip.robot == m), 30)
		if sat >= 0:
			break
		await ticks(250)
	check(sat >= 0, "A fork sits on the bird")
	var off := await until(func() -> bool: return not belt.resonator.forks.any(func(f: Resonator.Fork) -> bool: return f.sits and f.grip.robot == m), 400)
	check(off >= 0 and off < 280 or m.dead, "It pecks at it until it is off (%.1f s)" % (off / 60.0))
	await done()
