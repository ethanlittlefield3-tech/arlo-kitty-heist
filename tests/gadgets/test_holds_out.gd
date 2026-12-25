extends GadgetBench
## A robot that is in step is no wrecking ball: the hook only holds on to it. Thrown out of step it
## swings, and only for a while. The robot says for how long (Robot.swings_for). The tether's winch
## does not whirl it about either: it is on a leash, and what is lighter comes to it.


func run() -> void:
	await _asks_first()
	await _tears_loose()
	await _wound_up()
	await _thrown_in_time()
	await _beaten_on_the_cable()
	await _feels_the_pull()
	await _on_a_leash()
	await _at_the_end_of_it()
	await _what_is_loose_comes()


func _hooked(swings: float) -> Variant:
	await set_up()
	var r: Variant = robot(Vector3(0, 0.1, -18))
	r.swings = swings
	await ticks(20)
	look(r.center())
	return r


func _make_it_weigh(r: Robot, kg: float) -> void:
	for p: RobotPart in r.parts:
		p.mass *= kg / r.mass_total
	r.mass_total = kg


func _asks_first() -> void:
	var r: Variant = await _hooked(0.0)
	var g := Grip.from_hit(exo.aim())
	check(g.is_robot() and not g.is_haulable(), "A robot in step cannot be swung")
	r.swings = 2.0
	check(g.is_haulable(), "Out of step it can")
	r.swings = INF
	check(g.is_haulable(), "A light one or a wreck always can")
	await done()


## Counts from the moment it hangs in front of him: from far off he gets as long as from close by.
func _tears_loose() -> void:
	var r: Variant = await _hooked(1.5)
	var lost := [0]
	belt.haul.dropped.connect(func() -> void: lost[0] += 1)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	while belt.haul.state == Haul.Is.YANK:
		await ticks(1)
	await ticks(78)
	check(belt.haul.is_active() and r.limp, "Out of step for 1.5 s it still hangs on the cable after 1.3")
	check(belt.haul.cable != null and belt.haul.cable.shake > 0.15, "and you see that it will not hold much longer")
	await ticks(18)
	check(not belt.haul.is_active() and not r.limp, "After 1.6 it has torn itself loose")
	check(lost[0] == 1, "and the hook comes back empty")
	var away: Vector3 = (r.center() - exo.global_position)
	check(GadgetKit.speed(r.core).dot(away.normalized()) > 3.0, "It goes away from him (%.1f m/s)" % GadgetKit.speed(r.core).dot(away.normalized()))
	await done()


func _wound_up() -> void:
	var r: Variant = await _hooked(1.5)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	while belt.haul.state == Haul.Is.YANK:
		await ticks(1)
	Input.action_press(&"pile")
	await ticks(60)
	check(belt.haul.state == Haul.Is.SPIN, "It can be wound up like anything else")
	await ticks(36)
	check(not belt.haul.is_active() and not r.limp, "but it tears itself loose out of the circle too")
	await done()


func _thrown_in_time() -> void:
	var r: Variant = await _hooked(1.5)
	var flew := [0.0]
	belt.haul.threw.connect(func(_b: Node3D, v: float) -> void: flew[0] = v)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	while belt.haul.state == Haul.Is.YANK:
		await ticks(1)
	Input.action_press(&"pile")
	await ticks(84)
	Input.action_release(&"pile")
	belt.haul.release()
	await ticks(100)
	check(flew[0] > 20.0, "Let go in time, it is thrown, also when its round ends a moment later (%.0f m/s)" % flew[0])
	await done()


func _beaten_on_the_cable() -> void:
	var r: Variant = await _hooked(1.0)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	while belt.haul.state == Haul.Is.YANK:
		await ticks(1)
	await ticks(20)
	r.swings = INF
	await ticks(120)
	check(belt.haul.is_active(), "Beaten while it hangs there it is a wreck on a cable, for as long as you like")
	await done()


## In step it feels him on its cable, as a pull at that place: it leans and dips, and stays its own
## master. By its weight, and a heavy one next to nothing.
func _feels_the_pull() -> void:
	for kg: float in [250.0, 720.0, 21000.0]:
		await set_up()
		var r: Variant = robot(Vector3(0, 30.0, -8))
		r.set_physics_process(false)
		_make_it_weigh(r, kg)
		await ticks(2)
		var g := Grip.on(r.core, r.core.global_position)
		var was: float = r.core.linear_velocity.y
		g.strain(Vector3.DOWN * 27000.0, 0.1, exo)
		await ticks(1)
		var got: float = (was - r.core.linear_velocity.y) / 0.1
		if kg < 1000.0:
			check(got > 2.0 and got < 5.6, "%.0f kg feel it: %.1f m/s2" % [kg, got])
		else:
			check(got < 0.6, "%.0f kg hardly do: %.1f m/s2" % [kg, got])
		await done()


## Ties two things together with the real buttons.
func _tie(a: Vector3, b: Vector3) -> void:
	look(a)
	await tap(&"tether")
	await ticks(4)
	look(b)
	await tap(&"tether")
	await ticks(20)


func _on_a_leash() -> void:
	var fast := []
	for swings: float in [INF, 0.0]:
		var r: Variant = await _hooked(swings)
		_make_it_weigh(r, 720.0)
		post(Vector3(16, 5, -18), Vector3(2, 10, 10))
		await _tie(r.center(), Vector3(15, 3, -18))
		check(belt.tether.links.size() == 1, "It is tied to a tower")
		var top := 0.0
		var from: Vector3 = r.center()
		for i in 60:
			await ticks(1)
			top = maxf(top, GadgetKit.speed(r.core).length())
		fast.append(top)
		if swings == 0.0:
			check(r.is_open(), "Tied, it stands open")
			check(r.center().x > from.x + 2.0, "and the winch gets it in (%.1f m in a second)" % (r.center().x - from.x))
			var near_ := INF
			for i in 60:
				await ticks(1)
				near_ = minf(near_, 15.0 - r.center().x)
			check(near_ > 4.0 and near_ < 9.0, "as far as a short leash, never into the wall (%.1f m from it)" % near_)
			r.walk = Vector3(-12, 0, 0)
			await ticks(30)
			check(15.0 - r.center().x < 9.0, "It does not get away from there (%.1f m)" % (15.0 - r.center().x))
		await done()
	check(fast[0] > 14.0, "A light one is thrown at the tower (%.0f m/s)" % fast[0])
	check(fast[1] < 8.0, "One that holds out is pulled in slowly (%.0f m/s)" % fast[1])


## One that came by itself never felt the winch. It feels the leash, as soon as it is at the end of it.
func _at_the_end_of_it() -> void:
	var r: Variant = await _hooked(0.0)
	_make_it_weigh(r, 720.0)
	r.react._bared = INF         # only what the cable does here, not what it does about the cable
	post(Vector3(16, 5, -18), Vector3(2, 10, 10))
	look(r.center())
	await tap(&"tether")
	await ticks(4)
	look(Vector3(15, 3, -18))
	await tap(&"tether")
	while belt.tether.links.is_empty():
		await ticks(1)
	var l: Tether.Link = belt.tether.links[0]
	l.cable.reel_speed = 0.0
	l.cable.rest = l.cable.gap() + 2.0
	await ticks(30)
	l.tight.clear()
	r.open_left = 0.0            # as if the winch had never got hold of it
	r.walk = Vector3(-9, 0, 0)
	while l.cable.tension < 5000.0 and r.center().x > -8.0:
		await ticks(1)
	check(not r.is_open(), "On a loose cable it flies as it likes")
	await ticks(9)
	check(r.is_open(), "One jerk at the end of the leash throws it out of step")
	await done()


func _what_is_loose_comes() -> void:
	var r: Variant = await _hooked(0.0)
	_make_it_weigh(r, 720.0)
	var c := car(Vector3(14, 0.5, -18))
	await ticks(5)
	var from: Vector3 = r.center()
	var top := [0.0]
	await _tie(r.center(), GadgetKit.middle(c))
	for i in 40:
		await ticks(1)
		top[0] = maxf(top[0], GadgetKit.speed(c).length())
	check(top[0] > 12.0, "Tied to a car, the car flies at it (%.0f m/s)" % top[0])
	check(r.center().distance_to(from) < 4.0, "and it stays where it is (%.1f m)" % r.center().distance_to(from))
	await done()
