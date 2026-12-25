extends GadgetReal
## Tether, puck and fork share three charges. Each comes back by itself, one after the other, as the
## dashes do: so it pays to pick the right one, and not to press all three.


func run() -> void:
	await _three()
	await _come_back()
	await _what_costs()
	await _let_go()
	await _early()
	await _a_robot_down()
	await _shown()


## The hook, the hand and the plate have their own limits.
func _three() -> void:
	await start()
	_post(Vector3(0, 4, -20), Vector3(24, 8, 1))
	await ticks(5)
	check(belt.charges == GadgetBelt.CHARGES, "You start with all three charges")
	var no: Array[StringName] = []
	belt.refused.connect(func(what: StringName) -> void: no.append(what))
	for i in 5:
		look(Vector3(-8 + i * 4, 3, -20))
		await click(&"resonator")
	check(belt.resonator.forks.size() == 3, "Three gadgets go off as fast as you press (%d forks)" % belt.resonator.forks.size())
	check(no == [&"resonator", &"resonator"], "Then a press only clicks (%s)" % [no])
	look(Vector3(0, 3, -20))
	await click(&"puck")
	await click(&"tether")
	check(belt.puck.state == GravityPuck.Is.READY and belt.tether.open == null, "whichever gadget it is: they share the charges")
	var c := car(Vector3(4, 0.1, -9))
	await ticks(15)
	look(GadgetKit.middle(c))
	press(&"grapple")
	await ticks(60)
	check(belt.haul.is_active(), "The hook costs nothing")
	press(&"grapple", false)
	await all_done()


func _come_back() -> void:
	await start()
	belt.charges = 0.0
	await ticks(int(GadgetBelt.REFILL * 60.0) - 6)
	check(belt.charges < 1.0, "A charge takes its time")
	await ticks(12)
	check(int(belt.charges) == 1, "and is back after %.1f s" % GadgetBelt.REFILL)
	await ticks(int(GadgetBelt.REFILL * 60.0))
	check(int(belt.charges) == 2, "The next one comes after it, not with it")
	await ticks(int(GadgetBelt.REFILL * 60.0) + 30)
	check(belt.charges == GadgetBelt.CHARGES, "until all are there, and no more")


## You pay for what you fire, once.
func _what_costs() -> void:
	await start()
	var a := car(Vector3(-4, 0.1, -12), 0.6)
	var b := car(Vector3(4, 0.1, -12), 2.1)
	await ticks(20)
	look(GadgetKit.middle(a))
	await click(&"tether")
	look(GadgetKit.middle(b))
	await click(&"tether")
	await ticks(12)
	check(belt.tether.links.size() == 1 and _spent() == 1, "A tether costs one charge, not one for each end (%d)" % _spent())
	belt.charges = GadgetBelt.CHARGES
	look(Vector3(0, 9, -20))
	await click(&"puck")
	await ticks(10)
	await click(&"puck")
	check(belt.puck.state == GravityPuck.Is.PULL and _spent() == 1, "Letting the puck hang in the air costs nothing more")
	await ticks(20)
	belt.charges = 0.0
	await click(&"puck")
	check(belt.puck.state == GravityPuck.Is.REST, "and it flips without a charge")
	belt.charges = 1.0
	look(GadgetKit.middle(a))
	await click(&"tether")
	look(GadgetKit.middle(b))
	await click(&"tether")
	await ticks(12)
	check(belt.tether.links.size() == 2, "The second end never has to wait for a charge")
	await all_done()


func _let_go() -> void:
	await start()
	var a := car(Vector3(0, 0.1, -12), 0.6)
	await ticks(20)
	look(GadgetKit.middle(a))
	await click(&"tether")
	check(_spent() == 1 and belt.tether.open != null, "One end sits on the car")
	look(Vector3(0, 60, -20))
	await click(&"tether")
	check(belt.tether.open == null and _spent() == 0, "Let go of the other end, and the charge is yours again")
	await click(&"tether")
	await click(&"resonator")
	check(_spent() == 0, "What finds nothing to hold on to costs nothing")
	await all_done()


## The same patience as everywhere: a press a moment too soon still counts.
func _early() -> void:
	await start()
	_post(Vector3(0, 4, -20), Vector3(24, 8, 1))
	await ticks(5)
	look(Vector3(0, 3, -20))
	belt.charges = 1.0 - 0.12 / GadgetBelt.REFILL
	await click(&"resonator")
	check(belt.resonator.forks.is_empty(), "A press a moment before the charge is back")
	await ticks(12)
	check(belt.resonator.forks.size() == 1, "still fires")
	await all_done()


func _a_robot_down() -> void:
	await start()
	var p := Game.spawn(&"paver", Vector3(0, 0, -30)) as Robot
	await ticks(20)
	belt.charges = 1.0
	p.take_hit(Hit.make(Hit.CRUSH, 99999.0, p.global_position, Vector3.FORWARD, exo))
	await ticks(2)
	check(p.dead and int(belt.charges) == 2, "A robot brought down gives one back at once")
	await all_done()


func _shown() -> void:
	await start()
	var by := func() -> Dictionary:
		var out := {}
		for g: Dictionary in belt.hud_state():
			out[g.id] = g
		return out
	var s: Dictionary = by.call()
	check(s.get(&"charges", {left = 0, most = 0, ready = 0.0}).left == 3 and s.get(&"charges", {left = 0, most = 0, ready = 0.0}).most == 3, "The display is told how many charges there are")
	check(s[&"tether"].ready == 1.0 and s[&"tether"].left > 0 and s[&"puck"].ready == 1.0 and s[&"resonator"].left == 3, "and that all three gadgets are ready")
	belt.charges = 0.5
	s = by.call()
	check(is_equal_approx(s.get(&"charges", {left = 0, most = 0, ready = 0.0}).ready, 0.5) and s.get(&"charges", {left = 0, most = 0, ready = 0.0}).left == 0, "how far the next one has come")
	for id: StringName in [&"tether", &"puck", &"resonator"]:
		check(is_equal_approx(s[id].ready, 0.5) and s[id].left == 0, "and that the %s waits for it" % id)
	await all_done()


func _spent() -> int:
	return GadgetBelt.CHARGES - int(belt.charges)


func _post(at: Vector3, size: Vector3) -> void:
	var s := StaticBody3D.new()
	s.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	s.add_child(c)
	s.position = at
	place.add_child(s)
