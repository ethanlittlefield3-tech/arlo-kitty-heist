extends TestCase
## Openings: mashing at closed armour does little, one heavy blow at the right moment does a lot.

class Box extends Robot:
	func _build() -> void:
		var s := BoxShape3D.new()
		s.size = Vector3(2, 2, 2)
		add_part(&"core", 3000.0, null, Transform3D.IDENTITY, null, [s]).armor = 0.3
		var a := BoxShape3D.new()
		a.size = Vector3(0.5, 0.5, 0.5)
		var eye := add_part(&"eye", 50.0, core, Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), null, [a])
		eye.weak = true
		eye.breaks = false
	func _init() -> void:
		super()
		max_hull = 5000.0

var r: Box

func run() -> void:
	yard()
	r = Box.new()
	r.position = Vector3(0, 1.1, -12)
	add_child(r)
	r.motion.on = false
	await ticks(20)
	var said: Array[StringName] = []
	var over: Array[bool] = []
	r.opened.connect(func(why: StringName, _s: float) -> void: said.append(why))
	r.closed_up.connect(func(used: bool) -> void: over.append(used))

	check(not r.is_open(), "A robot that is in step is closed")
	near(_punch(20.0), 3.0, 0.1, "A quick punch on closed armour does next to nothing")
	near(_punch(20.0, &"eye"), 20.0, 0.1, "On the glowing spot it does what a punch does")
	near(_punch(140.0), 42.0, 0.1, "A full ram on closed armour does its share")
	check(not r.is_open(), "A ram does not open it for the next ram")
	near(Hit.deal(r.core, _bump()), 6.0, 0.1, "Running into it does half of what its armour lets through")

	r.open_up(1.0, &"jam")
	check(r.is_open() and said == [&"jam"], "Whatever throws it out of step opens it, and says why")
	near(_punch(20.0), 20.0, 0.1, "A quick punch in an opening finds no armour")
	near(Hit.deal(r.core, _bump()), 12.0, 0.1, "Running into it then does its share")
	check(r.is_open(), "and does not use it up")
	var h := _hit(140.0)
	near(Hit.deal(r.core, h), 140.0 * Robot.OPEN_HEAVY, 0.5, "A full ram in an opening goes through armour and does a lot more")
	check(h.in_opening, "and the blow knows it")
	check(not r.is_open() and over == [true], "One opening is good for one heavy blow")
	near(_punch(140.0), 42.0, 0.1, "The next one meets armour again")
	r.stun(1.0)
	check(not r.is_open(), "After a heavy blow it is on its guard for a moment: what opens it otherwise does not")
	r.open_up(0.5, &"guard")
	check(r.is_open(), "but its own blow, caught on the plate, does")
	r.open_left = 0.0
	r.stun_left = 0.0
	await ticks(160)
	over.assign([true])

	r.stun(1.0)
	check(r.is_open() and r.open_why == &"stun", "A stun opens it")
	await ticks(70)
	check(not r.is_open() and over == [true, false], "and when it has its wits back it is closed")
	r.trip(r.global_position, Vector3.FORWARD, 0.5)
	check(r.is_open() and r.open_why == &"trip", "A cable that trips it opens it")
	r.open_left = 0.0
	Hit.deal(r.core, Hit.make(Hit.CRUSH, 90.0, r.core.global_position, Vector3.FORWARD, Game.exo, null, 0.0, 0.9))
	check(r.is_open(), "So does a car that staggers it")
	r.open_left = 0.0
	await ticks(100)
	r.flung = true
	await ticks(2)
	check(r.is_open() and said.back() == &"down", "While it lies there it is open")
	_punch(140.0)
	await ticks(2)
	check(not r.is_open(), "also for one heavy blow only")
	r.flung = false
	await ticks(100)
	r.flung = true
	await ticks(2)
	check(r.is_open(), "Thrown down again it is open again")
	r.flung = false
	r.open_left = 0.0
	await ticks(100)

	r._on_guard = 0.0
	r.open_up(1.0, &"jam")
	_punch(140.0)
	r.flung = true
	await ticks(4)
	check(not r.is_open(), "The big blow that throws it over is no new opening")
	r.flung = false
	await ticks(100)
	r.flung = true
	await ticks(2)
	check(r.is_open(), "What throws it over later is one")
	r.flung = false
	r.open_left = 0.0
	await ticks(2)

	r._on_guard = 0.0
	r.open_up(1.0, &"jam")
	var spike := _hit(260.0)
	spike.kind = Hit.SPIKE
	check(Hit.deal(r.core, spike) > 600.0, "A spike driven into an opening counts like a ram")
	r.open_left = 0.0
	spike = _hit(260.0)
	spike.kind = Hit.SPIKE
	spike.stun = 1.6
	Hit.deal(r.core, spike)
	check(not r.is_open(), "A spike driven home does not open it for the next ram")
	r._on_guard = 0.0
	r.open_up(1.0, &"jam")
	var car := Hit.make(Hit.CRUSH, 90.0, r.core.global_position, Vector3.FORWARD, Game.exo, r)
	near(Hit.deal(r.core, car), 27.0, 0.1, "Things thrown at it do what they always do")
	check(r.is_open(), "and leave the opening for the pile")

func _hit(amount: float) -> Hit:
	return Hit.make(Hit.PILE, amount, r.core.global_position, Vector3.FORWARD, Game.exo, Game.exo)

func _punch(amount: float, on := &"core") -> float:
	return Hit.deal(r.part(on), _hit(amount))

## The suit's own body at a dash.
func _bump() -> Hit:
	return Hit.make(Hit.SLAM, 40.0, r.core.global_position, Vector3.FORWARD, Game.exo, Game.exo)
