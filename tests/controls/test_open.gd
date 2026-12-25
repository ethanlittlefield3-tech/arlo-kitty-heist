extends HandsCase
## A robot that stands open for a heavy blow is seen at a glance: big at the crosshair when the pile
## gets there, small at the robot when it does not.

class Box extends Robot:
	func _init() -> void:
		super()
		max_hull = 5000.0

	func _build() -> void:
		var s := BoxShape3D.new()
		s.size = Vector3(2, 2, 2)
		add_part(&"core", 3000.0, null, Transform3D.IDENTITY, null, [s]).armor = 0.3
		core.freeze = true

var mark: AimMark

func run() -> void:
	await _in_reach()
	await _elsewhere()
	await _the_blow()
	await _third()
	mark.forget()
	mark.free()

func begin() -> void:
	await start()
	if is_instance_valid(mark):
		mark.free()
	mark = AimMark.new()
	mark.book = "user://test_hands.cfg"
	add_child(mark)
	mark.forget()
	exo.eye.pitch = 0.0

func robot(at: Vector3) -> Box:
	var r := Box.new()
	r.position = at
	place.add_child(r)
	r.motion.on = false
	Game.robot_spawned.emit(r)
	return r

func _in_reach() -> void:
	await begin()
	var r := robot(Vector3(0, 1.6, -9))
	await ticks(20)
	check(mark.open.count() == 0 and mark.open.big() == 0.0 and mark.shows(&"ram") > 0.9, "a robot that is in step: the wedge, and no more")
	r.open_up(1.6, &"trip")
	await ticks(12)
	check(mark.open.big() > 0.9, "it is thrown out of step where a ram gets there: the sign opens round the crosshair")
	check(mark.shows(&"bring") == 0.0 and mark.shows(&"go") == 0.0, "and the hook's sign makes way for it")
	near(mark.open.left(), r.open_left, 0.03, "it is as wide as there is time left")
	check(mark.button_for() == &"open", "who has never done it sees which button to hold")
	var was := mark.open.left()
	await ticks(30)
	near(was - mark.open.left(), 0.5, 0.05, "it closes in by the clock")
	await ticks(75)
	check(mark.open.count() == 0 and mark.open.big() == 0.0, "the time is up: it is gone")
	r.flung = true
	await ticks(15)
	check(mark.open.big() > 0.9, "a robot that lies there stands open too")
	await ticks(60)
	check(mark.open.left() == OpenMark.MOST, "and the sign stays wide until it gets up")
	r.flung = false
	r.open_left = 0.0
	await ticks(30)
	check(mark.open.count() == 0, "it got up: gone")

func _elsewhere() -> void:
	await begin()
	var r := robot(Vector3(0, 1.6, -30))
	var side := robot(Vector3(19, 1.6, 6))
	await ticks(20)
	r.open_up(2.0, &"stun")
	await ticks(12)
	check(mark.open.count() == 1 and mark.open.big() == 0.0, "30 m away no ram gets there: a small sign, on the robot")
	exo.global_position.z = -20.0
	await ticks(12)
	check(mark.open.big() > 0.9, "close enough, it opens up")
	exo.global_position = Vector3.ZERO
	await ticks(130)
	side.open_up(2.0, &"jam")
	await ticks(12)
	check(mark.open.count() == 1 and mark.open.big() == 0.0, "a robot at the side opens: a small sign at that edge")
	var at: Vector2 = mark.open._open[0].at
	check(at.x > mark.size.x * 0.75, "on the side where it stands (%.0f of %.0f)" % [at.x, mark.size.x])
	aim_at(side.center())
	await ticks(14)
	check(mark.open.big() == 0.0, "turned to it, but 20 m off: still the small one")
	side.queue_free()
	await ticks(25)
	check(mark.open.count() == 0, "a robot that is taken away takes its sign along")

func _the_blow() -> void:
	await begin()
	var r := robot(Vector3(0, 1.6, -3.6))
	await ticks(20)
	for i in 3:
		r.open_up(2.4, &"trip")
		await ticks(8)
		check(mark.button_for() == &"open", "blow %d: the button still stands beside it" % (i + 1))
		down(&"pile")
		await ticks(62)
		up(&"pile")
		await ticks(12)
		check(not r.is_open() and mark.open.big() == 0.0, "the ram went in and used the opening")
		await ticks(115)          # nothing opens it again for two seconds
	check(mark.knows(&"open"), "after three of them the button is known")
	r.open_up(1.0, &"trip")
	await ticks(10)
	check(mark.open.big() > 0.9 and mark.button_for() != &"open", "the sign stays, without the button")

## The pile tells when the third of three punches is due.
func _third() -> void:
	if exo.pile.get(&"beat_in") == null:
		return
	await begin()
	robot(Vector3(0, 1.6, -3.2))
	await ticks(20)
	check(mark.third() == Vector2.ZERO, "no punches, no beat")
	var back := 0.0
	var now := 0.0
	for i in 2:
		await press(&"pile", 2)
		await ticks(12)
	for i in 60:
		await ticks(1)
		back = maxf(back, mark.third().x)
		now = maxf(now, mark.third().y)
		if exo.pile.get(&"beat_left") > 0.0:
			await ticks(2)
			check(mark.third().y > 0.5 and mark.third().x < 0.4, "the moment is there: the wedge is back at the point, orange")
			break
	check(back > 0.8, "two quick punches: the wedge draws back for the third")
	await ticks(60)
	check(mark.third() == Vector2.ZERO, "nobody struck: all is as before")
