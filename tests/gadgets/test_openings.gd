extends GadgetBench
## A gadget throws a robot out of step: tied up, dazed or jammed it stands open for a moment, and one
## heavy blow then goes through its armour. One gadget, one opening.


func run() -> void:
	await _tied()
	await _two_on_one_cable()
	await _a_light_load()
	await _flipped()
	await _worn_off()
	await _beside_it()
	await _too_soon()
	await _fork()
	await _own_shot()


## Hears every opening of this robot: [why, seconds].
func _hear(r: Robot) -> Array:
	var said: Array = []
	r.opened.connect(func(why: StringName, seconds: float) -> void: said.append([why, seconds]))
	return said


## One gadget made one opening for that reason, long enough to run there and no longer.
func _once(said: Array, why: StringName) -> bool:
	return said.size() == 1 and said[0][0] == why and said[0][1] >= 1.2 and said[0][1] <= 2.5


func _link(a: Vector3, b: Vector3) -> void:
	look(a)
	await tap(&"tether")
	await ticks(8)
	look(b)
	await tap(&"tether")
	for i in 30:
		if not belt.tether.links.is_empty():
			return
		await ticks(1)


## It stands there and lets everything happen to it.
func _dull(at: Vector3) -> Robot:
	var r := robot(at)
	r.react.arms = 0.0
	r.react.patience = 99.0
	r.react.falls = false
	r.max_hull = 9000.0
	r.hull = 9000.0
	return r


func _heavy(r: Robot) -> Hit:
	var h := Hit.make(Hit.PILE, 140.0, r.center(), Vector3.FORWARD, exo, exo)
	h.heavy = true
	Hit.deal(r.core, h)
	return h


func _tied() -> void:
	await set_up()
	var r := _dull(Vector3(-4, 0.1, -16))
	post(Vector3(9, 4, -16), Vector3(1, 8, 8))
	await ticks(20)
	var said := _hear(r)
	await _link(r.center(), Vector3(8.5, 3, -16))
	check(said.is_empty(), "A cable that has only just been tied does nothing yet")
	await ticks(40)
	check(_once(said, &"tied"), "Pulled tight to a wall it opens the robot up (%s)" % [said])
	check(_heavy(r).in_opening and not r.is_open(), "for one heavy blow")
	await ticks(150)
	check(said.size() == 1 and belt.tether.links.size() == 1, "The same cable does not do it again, however long it pulls (%s)" % [said])
	await done()


func _two_on_one_cable() -> void:
	await set_up()
	var a := _dull(Vector3(-7, 0.1, -16))
	var b := _dull(Vector3(7, 0.1, -16))
	await ticks(20)
	var one := _hear(a)
	var two := _hear(b)
	await _link(a.center(), b.center())
	await ticks(20)
	check(_once(one, &"tied") and _once(two, &"tied"), "Two robots on one cable are both open (%s, %s)" % [one, two])
	await done()


func _a_light_load() -> void:
	await set_up()
	var r := _dull(Vector3(-4, 0.1, -16))
	var b := box(Vector3(8, 0.5, -16), Vector3(0.9, 0.9, 0.9), 80.0)
	await ticks(20)
	var said := _hear(r)
	await _link(r.center(), b.global_position)
	await ticks(90)
	check(belt.tether.links.size() == 1 and said.is_empty(), "A crate on a cable does not trouble it (%s)" % [said])
	await done()


## The puck sits on it, pulls for a moment, and is flipped.
func _flipped() -> void:
	await set_up()
	var r := _dull(Vector3(0, 0.1, -14))
	await ticks(20)
	var said := _hear(r)
	look(r.center())
	await tap(&"puck")
	await ticks(80)
	check(belt.puck.grip != null and belt.puck.grip.robot == r and said.is_empty(), "While the puck holds it, it is not open (%s)" % [said])
	await tap(&"puck")
	check(_once(said, &"dazed"), "Let go of by the puck it is dazed (%s)" % [said])
	await done()


func _worn_off() -> void:
	await set_up()
	var r := _dull(Vector3(0, 0.1, -14))
	await ticks(20)
	var said := _hear(r)
	look(r.center())
	await tap(&"puck")
	await ticks(80)
	belt.puck.left = 0.05
	await ticks(8)
	check(belt.puck.state != GravityPuck.Is.PULL and _once(said, &"dazed"), "also when the puck just runs out (%s)" % [said])
	await done()


## What the puck has dragged to it is held as well as what it sits on.
func _beside_it() -> void:
	await set_up()
	var r := _dull(Vector3(3, 0.1, -16))
	post(Vector3(-5, 4, -16), Vector3(1, 8, 8))
	await ticks(20)
	var said := _hear(r)
	look(Vector3(-4.5, 3, -16))
	await tap(&"puck")
	await ticks(120)
	await tap(&"puck")
	check(_once(said, &"dazed"), "A robot that was dragged to the puck is dazed when it lets go (%s)" % [said])
	await done()


## Thrown and flipped at once it is a shove, no more.
func _too_soon() -> void:
	await set_up()
	var r := _dull(Vector3(0, 0.1, -14))
	await ticks(20)
	var said := _hear(r)
	look(r.center())
	await tap(&"puck")
	for i in 60:
		if belt.puck.state == GravityPuck.Is.PULL:
			break
		await ticks(1)
	await tap(&"puck")
	await ticks(5)
	check(belt.puck.state != GravityPuck.Is.PULL and said.is_empty(), "A puck that has not held it does not daze it (%s)" % [said])
	await done()


func _fork() -> void:
	await set_up()
	var r := _dull(Vector3(0, 0.1, -16))
	await ticks(20)
	var said := _hear(r)
	look(r.center())
	await tap(&"resonator")
	await ticks(200)
	check(said.is_empty(), "While the fork still shakes it, it is not open")
	await ticks(150)
	check(belt.resonator.forks.is_empty() and _once(said, &"jam"), "The burst of the fork jams it (%s)" % [said])
	await done()


func _own_shot() -> void:
	await set_up()
	var r := _dull(Vector3(0, 0.1, -20))
	await ticks(20)
	var said := _hear(r)
	var k: RigidBody3D = (load("res://tests/gadgets/bench_rocket.gd") as GDScript).new()
	k.position = Vector3(0, 2.0, -9)
	k.set(&"fly", Vector3(0, 0, 14))
	k.set(&"by", r)
	y.add_child(k)
	look(Vector3(0, 2.0, -20))
	Input.action_press(&"palm")
	await ticks(40)
	check(belt.palm.held.size() == 1, "Its rocket is in your hand")
	look(r.center())
	Input.action_release(&"palm")
	await ticks(50)
	check(not is_instance_valid(k) and _once(said, &"jam"), "Its own rocket thrown back jams it (%s)" % [said])
	await done()
