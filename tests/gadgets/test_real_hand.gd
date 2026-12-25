extends GadgetReal
## The left hand of the real exo: the plate and the palm behind one button.


func run() -> void:
	await _catch_behind_plate()
	await _charge_goes_into_the_throw()
	await _hook_to_hand()
	await _rocket()
	await _a_little_early()
	await _flick()
	await _through_the_lump()
	await _out_of_the_air()
	await _cable_on_a_spike()
	await _gone_on_its_way()
	await _gone_in_the_hand()
	await all_done()


func _row(n: int, z: float) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for i in n:
		out.append(crate(Vector3((i - n * 0.5) * 1.5, 0.5, z), 160.0, 0.8))
	return out


func _catch_behind_plate() -> void:
	await start()
	var list := _row(4, -10.0)
	await ticks(20)
	look(Vector3(0, 0.6, -10))
	press(&"guard")
	await ticks(70)
	check(exo.plate.up, "Guard held: the plate is up")
	check(belt.palm.held.size() == 4, "and what lies in front is in the hand (%d)" % belt.palm.held.size())
	check(exo.velocity.length() < 0.6, "The pieces do not push the exo about (%.1f m/s)" % exo.velocity.length())
	check(exo.hull == exo.tune.hull, "nor hurt it")
	exo.eye.pitch = 0.0
	want.move = Vector2(0, 1)
	await ticks(60)
	check(exo.velocity.length() > 4.0, "It walks behind them (%.1f m/s)" % exo.velocity.length())
	want.move = Vector2.ZERO
	await ticks(20)
	check(belt.palm.held.size() == 4, "and keeps them all while it walks (%d)" % belt.palm.held.size())
	await click(&"pile")
	await ticks(4)
	check(belt.palm.held.size() == 3, "The pile button throws one (%d left)" % belt.palm.held.size())
	check(exo.pile.state == PileDriver.State.READY, "and does not strike")
	press(&"guard", false)
	var quick := 0.0
	for i in 20:
		await ticks(1)
		for b in list:
			quick = maxf(quick, b.linear_velocity.length())
	check(belt.palm.held.is_empty() and quick > 30.0, "Guard let go: the rest flies (%.0f m/s)" % quick)


func _charge_goes_into_the_throw() -> void:
	await start()
	var b := crate(Vector3(0, 0.5, -9.0), 200.0, 0.8)
	b.set_script(load("res://tests/gadgets/bench_hurt.gd"))
	await ticks(20)
	look(b.global_position)
	press(&"guard")
	await ticks(50)
	check(belt.palm.has(b), "A crate is in the hand")
	exo.eye.pitch = 0.05
	exo.take_hit(Hit.make(Hit.SLAM, 80.0, exo.chest() + Vector3(0, 0, -1), Vector3.BACK, null, null, 200.0))
	await ticks(10)
	check(exo.plate.level() > 0.3, "A blow from the front is stored in the plate (%.2f)" % exo.plate.level())
	check(belt.palm.has(b), "and knocks nothing out of the hand")
	press(&"guard", false)
	var quick := 0.0
	for i in 20:
		await ticks(1)
		quick = maxf(quick, b.linear_velocity.length())
	check(quick > 58.0, "The throw takes the charge along (%.0f m/s)" % quick)
	check(b.get(&"hurt") == 0.0, "The wave does not smash what the hand throws (%.0f points)" % b.get(&"hurt"))


func _hook_to_hand() -> void:
	await start()
	var c := car(Vector3(0, 0.0, -14.0), 0.3)
	await ticks(20)
	look(c.global_position + Vector3.UP * 0.7)
	press(&"grapple")
	await ticks(70)
	check(belt.haul.is_active(), "A real car hangs on the hook")
	press(&"guard")
	await ticks(20)
	check(belt.haul.is_active() and not belt.palm.has(c), "Guard up: it stays on the hook")
	var was := c.global_position.distance_to(exo.chest())
	var far := 0.0
	press(&"grapple", false)
	for i in 40:
		await ticks(1)
		far = maxf(far, c.global_position.distance_to(exo.chest()))
	check(not belt.haul.is_active() and belt.palm.has(c), "The hook let go behind the plate: the car goes into the hand")
	check(far < was + 0.8, "without flying off first (from %.1f to %.1f m)" % [was, far])
	check(c.state == BigCar.FINE, "and is still whole")
	press(&"guard", false)
	await ticks(30)
	check(c.linear_velocity.length() > 15.0 or c.global_position.z < exo.global_position.z - 12.0, "and is thrown from there")


func _rocket() -> void:
	await start()
	var r := (load("res://tests/gadgets/bench_rocket.gd") as GDScript).new() as Node3D
	r.position = Vector3(1.0, 2.0, -26.0)
	place.add_child(r)
	press(&"guard")
	await ticks(2)
	r.set(&"fly", (exo.chest() - r.global_position).normalized() * 34.0)
	var got := false
	for i in 90:
		await ticks(1)
		got = got or (is_instance_valid(r) and belt.palm.has(r))
	check(got, "A rocket that flies at the plate is caught by the hand behind it")
	check(exo.hull == exo.tune.hull, "and hurts nobody")
	press(&"guard", false)
	await ticks(5)


func _a_little_early() -> void:
	await start()
	look(Vector3(0, 0, -14))
	await click(&"puck")
	await ticks(40)
	check(belt.puck.state == GravityPuck.Is.PULL, "The puck pulls")
	await click(&"puck")
	check(belt.puck.state == GravityPuck.Is.REST, "and has burst")
	while belt.puck.ready_in() > 0.12:
		await ticks(1)
	await click(&"puck")
	check(belt.puck.state == GravityPuck.Is.REST, "A press a moment before it is back")
	await ticks(12)
	check(belt.puck.state == GravityPuck.Is.FLY or belt.puck.state == GravityPuck.Is.PULL, "still throws it")


## The view snaps round and the button goes down before the next picture is drawn.
func _flick() -> void:
	await start()
	var c := car(Vector3(-9, 0.1, -8), 0.5)
	var d := car(Vector3(9, 0.1, -8), 1.9)
	await ticks(20)
	look(c.global_position + Vector3.UP * 0.8)
	await ticks(6)
	await get_tree().create_timer(0.0).timeout      # after the picture's work, as a real mouse comes in
	look(d.global_position + Vector3.UP * 0.8)
	press(&"tether")
	await ticks(3)
	press(&"tether", false)
	var first: Grip = null
	if belt.tether.open:
		first = belt.tether.open.a if belt.tether.open.a else belt.tether.open.dart_a.to
	check(first != null and first.body == d, "Pressed in the middle of a flick, it goes where you look now, not where you looked a picture ago")
	await all_done()


## The puck has gathered a heap, the plate has eaten a blow: let go behind the heap, all of it flies.
func _through_the_lump() -> void:
	await start()
	var list: Array[RigidBody3D] = []
	for i in 8:
		var a := TAU * i / 8.0
		list.append(crate(Vector3(cos(a) * 4.0, 0.4, -9.0 + sin(a) * 4.0), 120.0, 0.7))
		Wreck.adopt(list[i], &"concrete")              # what strikes, hurts, as rubble does
	var r := (load("res://tests/gadgets/bench_robot.gd") as GDScript).new() as Robot
	r.position = Vector3(3.0, 0.1, -27.0)
	place.add_child(r)
	await ticks(20)
	look(Vector3(0, 0.2, -9.0))
	await click(&"puck")
	await ticks(75)
	var had := belt.puck.held
	check(had >= 6, "The puck has a heap (%d of 8)" % had)
	exo.plate.stored = exo.tune.plate_full * 0.7
	look(GadgetKit.middle(r))
	# Short: the plate only, the palm behind it has no time to take the heap apart.
	press(&"guard")
	await ticks(5)
	press(&"guard", false)
	var eye := exo.eye.eye_now()
	var way := (GadgetKit.middle(r) - eye).normalized()
	var hull := r.hull
	await ticks(6)
	var good := 0
	var slow := INF
	for b in list:
		var v := b.linear_velocity
		if v.normalized().angle_to(way) < 0.3 and v.length() > 20.0:
			good += 1
			slow = minf(slow, v.length())
	check(good >= 6, "The wave takes the whole heap along to where you look (%d of 8, the slowest %.0f m/s)" % [good, slow])
	check(belt.puck.state == GravityPuck.Is.REST, "and the puck is spent")
	await ticks(50)
	check(not is_instance_valid(r) or r.dead or r.hull < hull - 30.0, "It goes into the robot behind (%.0f of %.0f points left)" % [r.hull if is_instance_valid(r) else 0.0, hull])


## A slam throws up what lies around, and the open palm takes it out of the air, also far to the sides
## (half of the ring lies behind the exo).
func _out_of_the_air() -> void:
	await start(Vector3(0, 14, 0))
	exo.global_position.y = 14.0
	for i in 10:
		var a := TAU * i / 10.0
		var d := 2.5 + 1.8 * (i % 3)
		crate(Vector3(cos(a) * d, 0.4, sin(a) * d), 60.0 + 30.0 * (i % 4), 0.7)
	exo.eye.pitch = -1.2
	press(&"pile")
	await ticks(20)
	press(&"pile", false)
	var t := 0
	while not exo.on_foot and t < 120:
		await ticks(1)
		t += 1
	exo.eye.pitch = 0.0
	await ticks(4)
	press(&"guard")
	await ticks(36)
	check(belt.palm.held.size() >= 4, "Slam, then guard: what flew up hangs on the hand (%d of 10)" % belt.palm.held.size())
	press(&"guard", false)
	await ticks(20)


## A rail spike that stands in a wall is the place for a cable: looked at, the clamp goes to its head.
func _cable_on_a_spike() -> void:
	await start()
	var w := StaticBody3D.new()
	w.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6, 6, 1)
	c.shape = b
	w.add_child(c)
	w.position = Vector3(0, 3, -14)
	place.add_child(w)
	var s := RailSpike.new()
	s.exo = exo
	s.plant(w, Vector3(1.0, 3.0, -13.5), Vector3(0.3, 0, -1).normalized(), 0)
	exo.pile.spikes.append(s)
	await ticks(5)
	look(s.head() + Vector3(0.12, 0.1, 0))
	await click(&"tether")
	await ticks(12)
	var g: Grip = belt.tether.open.a if belt.tether.open else null
	check(g != null and g.pos().distance_to(s.head()) < 0.1 and g.firm > 1.0, "A tether goes to the head of a rail spike and holds better there (%.2f m from it)" % (g.pos().distance_to(s.head()) if g else 99.0))
	look(Vector3(-2.0, 3.0, -13.5))
	await click(&"tether")
	await ticks(12)
	check(belt.tether.links.size() == 1 and belt.tether.links[0].b.firm == 1.0, "Beside it the wall itself is taken")
	belt.tether.cut_all()


## Between two rounds everything that lies about is cleared away, a thrown spike too while it flies.
func _gone_on_its_way() -> void:
	await start()
	var w := StaticBody3D.new()
	w.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6, 6, 1)
	c.shape = b
	w.add_child(c)
	w.position = Vector3(0, 3, -14)
	place.add_child(w)
	var s := RailSpike.new()
	s.exo = exo
	s.plant(w, Vector3(0.0, 3.0, -13.5), Vector3.FORWARD, 0)
	exo.pile.spikes.append(s)
	await ticks(5)
	look(s.head())
	press(&"guard")
	var t := 0
	while belt.palm.held.is_empty() and t < 150:
		await ticks(1)
		t += 1
	look(Vector3(0, 30, -14))
	await ticks(30)
	press(&"guard", false)
	await ticks(4)
	check(belt.palm.spikes._out.size() == 1, "A spike flies from the hand")
	if not belt.palm.spikes._out.is_empty():
		belt.palm.spikes._out[0].free()
	await ticks(5)
	check(belt.palm.spikes._out.is_empty(), "Cleared away on its way it is forgotten")
	await all_done()


## What the hand holds may be gone in the very step in which it is thrown.
func _gone_in_the_hand() -> void:
	await start()
	var list := _row(2, -8.0)
	await ticks(20)
	look(Vector3(0, 0.6, -8))
	press(&"guard")
	await ticks(60)
	check(belt.palm.held.size() == 2, "Two crates hang on the hand")
	for x in list:
		place.remove_child(x)
	check(not belt.palm.throw_one(), "What is no longer there is not thrown")
	for x in list:
		x.free()
	press(&"guard", false)
	await ticks(5)
