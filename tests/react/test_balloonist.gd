extends ReactCase
## The Balloonist, and what water, current and the player's own weight do to it.

var b: Balloonist


func run() -> void:
	await the_bag_catches_who_drops_on_it()
	await water_puts_its_burner_out()
	await current_opens_its_clamps()
	await a_run_into_the_cab_shakes_bombs_off()


func balloonist(at := Vector3(0, 20, -20)) -> void:
	await set_up()
	b = await flyer(&"balloonist", at) as Balloonist
	b._t_attack = 99.0
	await ticks(60)


func the_bag_catches_who_drops_on_it() -> void:
	await balloonist()
	var hull := b.hull
	var was := b.velocity().y
	var at := b.bag.global_position + Vector3.UP * 2.9
	exo.global_position = at
	b.react.bumped(exo, b.bag, Vector3.DOWN * 16.0, at, Vector3.DOWN)
	await ticks(3)
	check(b.velocity().y < was - 1.0, "The bag dips under whoever drops on it (%.1f m/s)" % (b.velocity().y - was))
	check(b.hull > hull - 0.5 and b.holes.is_empty(), "And neither of them is hurt")
	await done()


func water_puts_its_burner_out() -> void:
	await balloonist()
	var was := b.center().y
	b.react.soak()
	await ticks(320)
	check(was - b.center().y > 4.0, "Water puts its burner out, and it comes down (%.1f m in 5 s)" % (was - b.center().y))
	check(b.bomb_count() == 4 and not b.dead, "With all its bombs still on the rack")
	var low := b.center().y
	await ticks(60 * 8)
	check(b.center().y > low - 1.5 and b.gas > Balloonist.NOMINAL * 0.9, "Then it has lit it again (%.2f of the gas)" % (b.gas / Balloonist.NOMINAL))
	await done()


func current_opens_its_clamps() -> void:
	await balloonist(Vector3(0, 26, -30))
	Elements.shock(b, 40.0, exo)
	await ticks(3)
	check(b.bomb_count() == 2, "Current opens two of its clamps, and the bombs fall (%d left)" % b.bomb_count())
	await ticks(90)
	Elements.shock(b, 40.0, exo)
	await ticks(3)
	check(b.bomb_count() == 0 or b.dead, "The next one opens the other two")
	await done()


func a_run_into_the_cab_shakes_bombs_off() -> void:
	await balloonist()
	var at := b.core.global_position + Vector3(0, 0, 1.3)
	b.react.bumped(exo, b.core, Vector3(0, 0, -11.0), at, Vector3(0, 0, -1))
	await ticks(2)
	check(b.bomb_count() == 4, "A light knock on the cab leaves all bombs on the rack")
	await ticks(50)
	b.react.bumped(exo, b.core, Vector3(0, 0, -19.0), b.core.global_position + Vector3(0, 0, 1.3), Vector3(0, 0, -1))
	await ticks(2)
	await ticks(10)
	check(b.bomb_count() < 4, "Somebody who comes flying into it at full thrust shakes some loose (%d left)" % b.bomb_count())
	await done()
