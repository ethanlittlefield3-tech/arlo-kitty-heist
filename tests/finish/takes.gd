class_name FinishTakes
## The moves tests/finish/film.gd can film. Time 0 is the press.

func _stand(f: Node, away := 3.2) -> TestBrute:
	f.exo.position = Vector3(0.3, 0, away)
	var r: TestBrute = f.brute(Vector3.ZERO)
	f.at(-0.3, func() -> void: r.stun(4.0))
	return r

func take_arm(f: Node) -> void:
	var r := _stand(f)
	f.at(-0.25, func() -> void: f.look(FinishCase.middle(r.part(&"arm_r"))))
	f.press(&"plate", 0.0, 0.05)
	f.at(1.0, func() -> void: f.look(Vector3(8, 2, -20)))

## The arm in the fist, hanging low, then held up.
func take_hold(f: Node) -> void:
	take_arm(f)
	f.at(0.9, func() -> void: r_away(f))
	f.press(&"plate", 1.6, 9.0)

func r_away(f: Node) -> void:
	for n in f.yard.get_children():
		if n is TestBrute:
			n.free()

func take_throwarm(f: Node) -> void:
	take_arm(f)
	f.at(0.9, func() -> void:
		r_away(f)
		f.brute(Vector3(8, 0, -14)))
	f.press(&"pile", 1.5, 1.55)

func _car(f: Node) -> TestRipCar:
	f.exo.position = Vector3(3.4, 0, 0.3)
	f.exo.set_meta(&"yaw", PI * 0.5)
	var car := TestRipCar.new()
	car.position = Vector3(0, 0.55, 0)
	f.yard.add_child(car)
	return car

func take_door(f: Node) -> void:
	var car := _car(f)
	f.at(-0.25, func() -> void: f.look(car.global_position + Vector3(0.9, 0.1, 0.2)))
	f.press(&"plate", 0.0, 0.05)
	f.at(1.2, func() -> void: f.look(Vector3(0, 2, -20)))
	f.press(&"plate", 1.6, 2.6)

func _end(f: Node, from: Vector3) -> TestBrute:
	f.exo.position = from
	var r: TestBrute = f.brute(Vector3.ZERO)
	f.at(-0.3, func() -> void: r.hull = 30.0)
	f.at(-0.2, func() -> void: f.look(r.center()))
	f.press(&"pile", 0.0, 0.05)
	return r

func take_through(f: Node) -> void:
	_end(f, Vector3(0.4, 0, 3.8))

func take_heart(f: Node) -> void:
	_end(f, Vector3(0.4, 0, -3.8))

func take_down(f: Node) -> void:
	var r := _end(f, Vector3(0, 9.0, 1.6))
	f.lead = 0.55
	f.at(-0.05, func() -> void: f.look(r.center() + Vector3.UP * 0.6))

## A real car of the city, its driver's door.
func take_cardoor(f: Node) -> void:
	f.exo.position = Vector3(3.6, 0, 0.6)
	f.exo.set_meta(&"yaw", PI * 0.5)
	var car := BigCar.park(&"sedan", Transform3D.IDENTITY, Color(0.75, 0.2, 0.12))
	f.yard.add_child(car)
	f.at(-0.25, func() -> void:
		for d: Dictionary in car.rip_spots():
			if d.id == &"door_r":
				f.look(car.global_transform * d.at))
	f.press(&"plate", 0.0, 0.05)
	f.at(1.2, func() -> void: f.look(Vector3(0, 2, -20)))
	f.press(&"plate", 1.6, 2.6)

## The same door, thrown at a robot down the street.
func take_throwdoor(f: Node) -> void:
	take_cardoor(f)
	f.keys.clear()
	f.press(&"plate", 0.0, 0.05)
	f.at(0.8, func() -> void: f.brute(Vector3(0, 0, -16)))
	f.press(&"pile", 1.5, 1.55)

## Any piece of any car: he stands off its side, takes it, holds it up, throws it.
func _piece(f: Node, kind: StringName, id: StringName, away := 3.4) -> void:
	var car := BigCar.park(kind, Transform3D.IDENTITY, Color(0.13, 0.3, 0.5))
	f.yard.add_child(car)
	for d: Dictionary in car.rip_spots():
		if d.id != id:
			continue
		var flat := Vector3(d.out.x, 0, d.out.z).normalized()
		f.exo.position = Vector3(d.at.x, 0, d.at.z) + flat * away
		f.exo.set_meta(&"yaw", atan2(flat.x, flat.z))
		f.at(-0.25, func() -> void: f.look(car.global_transform * d.at))
	f.press(&"plate", 0.0, 0.05)
	f.at(0.75, func() -> void: f.look(f.exo.eye.eye_now() + Vector3(f.exo.eye.forward().x, 0.0, f.exo.eye.forward().z) * 20.0))
	f.press(&"plate", 1.1, 1.5)

func take_hood(f: Node) -> void:
	_piece(f, &"sedan", &"hood", 2.6)

func take_wheel(f: Node) -> void:
	_piece(f, &"pickup", &"wheel_1", 2.8)

func take_leftdoor(f: Node) -> void:
	_piece(f, &"hatch", &"door_l")

func take_vandoor(f: Node) -> void:
	_piece(f, &"van", &"door_r")

## The Landlord on its knees, its heart open, and he stands on its deck.
func take_landlord(f: Node) -> void:
	var r := load("res://robots/landlord/landlord.tscn").instantiate() as Landlord
	f.lead = 2.6
	f.exo.position = Vector3(3.6, 13.0, 0.9)
	f.yard.add_child(r)
	f.at(-2.5, func() -> void:
		r.kneel()
		r.hull = r.max_hull * 0.12)
	f.at(-0.7, func() -> void:
		f.exo.global_position = r.core.global_transform * Vector3(4.2, 1.15, 0.9)
		f.exo.velocity = Vector3.ZERO)
	f.at(-0.1, func() -> void: f.look(r.heart.global_transform * Vector3(0, 1.0, 0)))
	f.press(&"pile", 0.0, 0.05)

## One of its chimneys, cracked: torn off with both hands and thrown.
func take_chimney(f: Node) -> void:
	var r := load("res://robots/landlord/landlord.tscn").instantiate() as Landlord
	f.lead = 2.6
	f.exo.position = Vector3(3.6, 13.0, 0.9)
	f.yard.add_child(r)
	f.at(-2.5, func() -> void: r.kneel())
	f.at(-0.7, func() -> void:
		var c: RobotPart = r.chimneys[1]
		c.hp = c.max_hp * 0.4
		f.exo.global_position = r.core.global_transform * Vector3(3.4, 1.15, 3.2)
		f.exo.velocity = Vector3.ZERO)
	var foe := f.brute(Vector3(30, 0, 3), -PI * 0.5) as TestBrute
	f.at(-0.1, func() -> void: f.look(r.chimneys[1].global_transform * Vector3(0, 1.6, 0)))
	f.press(&"plate", 0.0, 0.05)
	f.at(1.3, func() -> void: f.look(foe.center()))
	f.press(&"pile", 1.75, 1.8)

## A piece of a road machine that reels: he stands off that side of it, takes the piece, throws it.
func _machine(f: Node, kind: StringName, id: StringName, from: Vector3) -> Robot:
	var r := (load("res://robots/ground/%s.tscn" % kind) as PackedScene).instantiate() as Robot
	f.lead = 1.5
	f.exo.position = from
	f.yard.add_child(r)
	r.call(&"begin_nothing")
	f.at(-0.5, func() -> void: r.stun(4.0))
	f.at(-0.1, func() -> void: f.look(r.part(id).global_transform * (r.part(id).get_node(^"grip") as Node3D).position))
	f.press(&"plate", 0.0, 0.05)
	var foe := f.brute(from + Vector3(from.x, 0, 0).normalized() * 22.0 + Vector3(0, 0, -8)) as TestBrute
	f.at(1.0, func() -> void: f.look(foe.center()))
	f.press(&"plate", 1.1, 1.4)
	return r

func take_paverwing(f: Node) -> void:
	_machine(f, &"paver", &"wing_r", Vector3(4.6, 0, -1.6))

func take_paverhead(f: Node) -> void:
	_machine(f, &"paver", &"head", Vector3(1.2, 4.0, 2.2))

func take_paverstack(f: Node) -> void:
	_machine(f, &"paver", &"stack_r", Vector3(3.8, 0, 3.4))

## The Paver at its end: he leaps up, tears a flap off and rams it down its throat.
func _feed(f: Node, from: Vector3) -> Robot:
	var r := (load("res://robots/ground/paver.tscn") as PackedScene).instantiate() as Robot
	f.lead = 1.5
	f.exo.position = from
	f.yard.add_child(r)
	r.call(&"begin_nothing")
	f.at(-0.5, func() -> void: r.hull = r.max_hull * 0.12)
	f.at(-0.1, func() -> void: f.look(r.part(&"throat").global_position))
	f.press(&"pile", 0.0, 0.05)
	return r

func take_feed(f: Node) -> void:
	_feed(f, Vector3(4.8, 0, -2.0))

func take_feedleft(f: Node) -> void:
	_feed(f, Vector3(-4.8, 0, 0.0))

## The same with a robot's arm in his fist already: that goes down its throat.
func take_feedarm(f: Node) -> void:
	_feed(f, Vector3(4.8, 0, -2.0))
	_arm_in_fist(f)

func _arm_in_fist(f: Node) -> void:
	var b := f.brute(Vector3(14, 0, 9)) as TestBrute
	f.at(-1.1, func() -> void:
		var s := RipSpot.new()
		s.on = b.part(&"arm_r")
		s.out = Vector3.RIGHT
		s.lay_hand(b.center() + Vector3(0, 0.4, 3.0))
		var piece := s.take_out()
		f.exo.moves.take(piece, s.palm_on_piece(), &"torn")
		b.queue_free())

func _truck(f: Node, from: Vector3, open: bool, what: StringName, done_for := true) -> HiveTruck:
	var r := (load("res://robots/ground/hive_truck.tscn") as PackedScene).instantiate() as HiveTruck
	f.lead = 2.2
	f.exo.position = from
	if from.z < 0.0:
		f.exo.set_meta(&"yaw", PI)
	f.yard.add_child(r)
	r.begin_nothing()
	if open:
		f.at(-1.8, func() -> void: r.begin_crash())
	if done_for:
		f.at(-0.5, func() -> void: r.hull = r.max_hull * 0.12)
	else:
		f.at(-0.5, func() -> void: r.stun(4.0))
	f.at(-0.1, func() -> void: f.look(FinishCase.middle(r.part(what))))
	return r

## The Hive Truck's door slammed shut and nailed, from where it lies on the street.
func take_shut(f: Node) -> void:
	_truck(f, Vector3(0.6, 0, 9.6), true, &"nest")
	f.press(&"pile", 0.0, 0.05)

## The same when it is shut already.
func take_shutnow(f: Node) -> void:
	_truck(f, Vector3(-0.8, 0, 9.2), false, &"door")
	f.press(&"pile", 0.0, 0.05)

func take_shutarm(f: Node) -> void:
	take_shut(f)
	_arm_in_fist(f)

## Its engine torn out from the front, and thrown.
func take_engine(f: Node) -> void:
	_truck(f, Vector3(0.6, 0, -9.0), false, &"grille")
	f.press(&"pile", 0.0, 0.05)

func take_enginearm(f: Node) -> void:
	take_engine(f)
	_arm_in_fist(f)

## What comes off it while it only reels: its door, its grille, a wheel.
func take_truckdoor(f: Node) -> void:
	_truck(f, Vector3(0.7, 0, 9.4), true, &"door", false)
	f.press(&"plate", 0.0, 0.05)
	f.at(1.2, func() -> void: f.look(Vector3(0, 3, 40)))

func take_truckgrille(f: Node) -> void:
	_truck(f, Vector3(0.5, 0, -8.2), false, &"grille", false)
	f.press(&"plate", 0.0, 0.05)
	f.at(1.2, func() -> void: f.look(Vector3(0, 3, -40)))

func take_truckwheel(f: Node) -> void:
	_truck(f, Vector3(4.6, 0, 1.2), false, &"wheel_3", false)
	f.press(&"plate", 0.0, 0.05)
	f.at(1.2, func() -> void: f.look(Vector3(40, 3, 0)))
