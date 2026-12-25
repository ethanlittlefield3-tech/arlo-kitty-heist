extends ExoCase
## When the Landlord stands open (docs/INTERFACES.md, "Openings"): mashing does little, and one
## heavy blow for each opening does a lot.

var r: Landlord
var said: Array[StringName] = []


func jab(p: RobotPart, points: float) -> float:
	var h := Hit.make(Hit.PILE, points, p.global_transform * p.center_of_mass, Vector3.FORWARD, exo, exo)
	var had := r.hull
	p.take_hit(h)
	return had - r.hull


## Closed again, and nothing that keeps it from opening.
func calm() -> void:
	r._start(Landlord.Do.WALK)
	r._brace = 0.0
	r.stun_left = 0.0
	r.open_left = 0.0
	for i in 60:
		r._rest = 9999.0
		await ticks(1)
	r._staggered = -99.0
	r._tripped = -99.0
	r.open_left = 0.0
	r._spent = 0.0           # nothing opens a robot for two seconds after a heavy blow in an opening
	said.clear()


func run() -> void:
	await start(Vector3(0, 0, -40))
	exo.no_harm = true
	r = Game.spawn(&"landlord", Vector3.ZERO)
	r._rest = 9999.0
	r.opened.connect(func(why: StringName, _s: float) -> void: said.append(why))
	await ticks(10)

	check(not r.is_open(), "In step it is closed")
	var small := jab(r.core, 30.0)
	var big := jab(r.core, 100.0)
	check(small < 5.0 and big < 30.0, "and its plates let little through (a punch %.1f, a full ram %.1f)" % [small, big])

	r._start(Landlord.Do.VOLLEY)
	r.act_t = -3.0
	await ticks(40)
	check(r.is_open() and &"heart" in said, "While its heart is open, it is open")
	var first := jab(r.core, 100.0)
	check(first > 200.0, "A full ram goes through its plates then (%.0f)" % first)
	check(not r.is_open(), "One heavy blow for each time it opens")
	var second := jab(r.core, 100.0)
	check(second < 30.0, "the next one meets armour again (%.0f)" % second)
	await ticks(30)
	check(not r.is_open(), "and it stays so while the same heart is open")
	await calm()
	r._start(Landlord.Do.VOLLEY)
	r.act_t = -3.0
	await ticks(40)
	check(r.is_open(), "When its heart opens again there is a new one")
	await calm()

	r.trip(r.legs[0].at, Vector3.FORWARD, 1.0)
	await ticks(30)
	check(r.is_down() and r.is_open(), "On its knees it is open")
	check(jab(r.legs[2].foot, 100.0) > 200.0, "and a full ram counts wherever it lands")
	await ticks(20)
	check(not r.is_open(), "but only one")
	await calm()

	r.open_up(1.6, &"guard")
	check(r.is_open() and r.open_left > 2.2, "A blow of its own caught at the last moment opens it, long enough to walk there (%.1f s)" % r.open_left)
	await calm()

	# The columns its house stands on.
	jab(r.supports[0], 100.0)
	var shut := r.supports[0].slid
	r.open_up(2.0, &"jam")
	jab(r.supports[3], 100.0)
	check(r.supports[3].slid > shut * 2.5, "In an opening a blow moves a support three times as far (%.2f and %.2f)" % [r.supports[3].slid, shut])
	await calm()

	# Fists alone.
	r.open_up(1.4, &"stagger")
	check(r.is_open(), "A round of timed punches opens it")
	r.open_left = 0.0
	r.open_up(1.4, &"stagger")
	check(not r.is_open(), "but not every round: it is as big as a house")
	await calm()

	# A foot on a line.
	r.hobbled(r.legs[1])
	check(r.is_open() and &"tied" in said, "A foot that hits the end of a cable opens it")
	r.open_left = 0.0
	r.hobbled(r.legs[1])
	check(not r.is_open(), "but the same line does not do it again at once")
	await calm()

	var s := LandlordShell.shoot(r, r.core.global_position + Vector3(0, 0, -14), r.core.global_position, 2.0)
	s.caught(exo)
	await ticks(2)
	s.global_position = r.core.global_position + Vector3(0, 0, -14)
	s.thrown(exo, Vector3(0, 0, 45))
	await ticks(40)
	check(&"shell" in said or &"stun" in said, "A shell of its own sent back opens it (%s)" % [said])
