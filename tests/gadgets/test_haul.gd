extends GadgetBench


func run() -> void:
	await _yank_and_hold()
	await _wind_and_throw()
	await _heavy_and_robot()
	await _its_own_leg()
	await _straight_throw()
	await _down_the_street()
	await _last_piece()


## Nothing stands near under the crosshair, only the street goes on: what is thrown flies along it,
## through the crosshair, and not in a high arc over all that is on the way.
func _down_the_street() -> void:
	for kg: float in [1400.0, 6000.0]:
		await set_up()
		var c := box(Vector3(0, 1.0, -9), Vector3(2.0, 1.2, 4.0), kg)
		await ticks(10)
		look(c.global_position)
		belt.haul.begin(Grip.from_hit(exo.aim()))
		await ticks(70)
		var eye: Vector3 = exo.cam.global_position
		look(eye + Vector3(0, 0, -50))
		await ticks(50)
		belt.haul.release()
		var off := 0.0
		for i in 200:
			await ticks(1)
			var p := GadgetKit.middle(c)
			if p.z > -44.0:
				off = maxf(off, absf(p.y - eye.y))
		check(off < 3.4, "%.1f t thrown level down a street stay near the crosshair for 44 m (at most %.1f m off)" % [kg / 1000.0, off])
		await done()
	# A wall that he points at is meant, also far off.
	await set_up()
	var c := box(Vector3(0, 1.0, -9), Vector3(2.0, 1.2, 4.0), 6000.0)
	post(Vector3(0, 15, -62), Vector3(60, 30, 1))
	await ticks(10)
	look(c.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(70)
	var spot := Vector3(3, 9, -61.5)
	look(spot)
	await ticks(50)
	belt.haul.release()
	var near_ := INF
	for i in 200:
		await ticks(1)
		near_ = minf(near_, GadgetKit.middle(c).distance_to(spot))
	check(near_ < 3.4, "6 t land where you look on a wall 60 m off (%.1f m from it)" % near_)
	await done()


## A wall with one piece left: pulled out, the wall itself is gone.
class LastPiece extends StaticBody3D:
	func rip(at: Vector3, _toward: Vector3) -> RigidBody3D:
		var c := RigidBody3D.new()
		c.mass = 300.0
		get_parent().add_child(c)
		c.global_position = at
		get_parent().remove_child(self)
		queue_free()
		return c


func _last_piece() -> void:
	await set_up()
	var w := LastPiece.new()
	y.add_child(w)
	w.global_transform = Transform3D(Basis(Vector3.UP, 1.2), Vector3(0, 2, -8))
	var out := Vector3(1, 0, 0)
	var g := Grip.on(w, Vector3(0, 2, -8), out)
	var piece := g.rip(Vector3(0, 0, 1))
	check(piece != null and piece.normal().dot(out) > 0.99, "The last piece of a wall is held where the hook bit it")
	await done()


func _yank_and_hold() -> void:
	await set_up()
	var c := car(Vector3(4, 0.5, -34))
	await ticks(20)
	look(c.global_position)
	var g := Grip.from_hit(exo.aim())
	check(g != null and g.is_haulable(), "A car can be swung on the cable")
	belt.haul.begin(g)
	var touched := false
	var t := 0
	while belt.haul.state == Haul.Is.YANK and t < 300:
		await ticks(1)
		t += 1
		touched = touched or GadgetKit.middle(c).distance_to(exo.global_position + Vector3.UP * 1.2) < 2.0
	check(t < 150, "A car 34 m away is at the end of the cable within 2.5 seconds (%.2f s)" % (t / 60.0))
	check(not touched, "It stops in front of the exo, not in its face")
	await ticks(60)
	var hang: float = GadgetKit.middle(c).distance_to(belt.haul.global_position)
	near(hang, belt.haul.length, 1.2, "It hangs at the length of the cable")
	check(belt.haul.cable.sag < 0.2, "Its weight pulls the cable straight (%.2f m of bow)" % belt.haul.cable.sag)
	check(c.global_position.y - 0.4 > 0.05, "It is carried clear of the street")
	check(not Grip.on(post(Vector3(0, 2, 30), Vector3.ONE), Vector3(0, 2, 30)).is_haulable(), "A wall cannot be swung")
	# Turn right round.
	look(Vector3(0, 2, 40))
	var close := INF
	for i in 80:
		await ticks(1)
		close = minf(close, GadgetKit.middle(c).distance_to(belt.haul.global_position))
	var to: Vector3 = (GadgetKit.middle(c) - belt.haul.global_position).normalized()
	check(to.dot(Vector3(0, 0, 1)) > 0.85, "It follows when you turn round")
	check(close > 2.6, "It goes round the exo, never through it (closest %.1f m)" % close)
	belt.haul.release()
	await ticks(2)
	check(not belt.haul.is_active(), "Letting go lets go")
	await done()


func _wind_and_throw() -> void:
	await set_up()
	var c := car(Vector3(0, 0.5, -16))
	var target := box(Vector3(14, 2.0, -44), Vector3(4, 4, 4), 3000.0)
	target.freeze = true
	await ticks(10)
	look(c.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(70)
	look(Vector3(0, 2.2, -40))
	Input.action_press(&"pile")
	var top := 0.0
	var laps := 0.0
	var was: Vector3 = (GadgetKit.middle(c) - belt.haul.global_position)
	for i in 170:
		await ticks(1)
		var now: Vector3 = (GadgetKit.middle(c) - belt.haul.global_position)
		laps += absf(Vector2(was.x, was.z).angle_to(Vector2(now.x, now.z)))
		was = now
		top = maxf(top, belt.haul.speed)
	check(top > 24.0, "Held down, the pile button winds a car up past 24 m/s (%.1f)" % top)
	check(laps > TAU * 1.5, "It goes round and round (%.1f turns in 2.8 s)" % (laps / TAU))
	near(was.length(), belt.haul.length, 1.5, "The cable holds it on its circle")
	look(target.global_position)
	var got := [false, 0.0]
	belt.haul.threw.connect(func(_b: Node3D, v: float) -> void: got[1] = v)
	belt.haul.release()
	Input.action_release(&"pile")
	var near_miss := INF
	for i in 200:
		await ticks(1)
		near_miss = minf(near_miss, GadgetKit.middle(c).distance_to(target.global_position))
	check(got[1] > 30.0, "Let go, it flies (%.0f m/s)" % got[1])
	check(near_miss < 4.6, "It hits what you look at, 46 m away (came within %.1f m of its middle)" % near_miss)
	check(c.get_meta(&"by", null) == exo, "What it breaks is the player's doing")
	await done()


func _heavy_and_robot() -> void:
	await set_up()
	var slab := box(Vector3(0, 0.4, -22), Vector3(6, 0.5, 5), 6200.0)
	await ticks(10)
	look(slab.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(200)
	check(belt.haul.is_active() and slab.global_position.y > 0.6, "A 6 ton slab can be lifted off the ground")
	look(Vector3(0, 3, -40))
	Input.action_press(&"pile")
	await ticks(240)
	check(belt.haul.speed > 15.0, "And wound up, slower than a car (%.1f m/s)" % belt.haul.speed)
	Input.action_release(&"pile")
	belt.haul.release()
	await ticks(120)
	var r := robot(Vector3(-8, 0.1, -24))
	r.walk = Vector3(0, 0, 3)
	await ticks(20)
	look(r.center())
	var g := Grip.from_hit(exo.aim())
	check(g != null and g.is_haulable() and g.is_robot(), "A robot of 3 tons can be hooked and swung")
	belt.haul.begin(g)
	check(r.limp, "It is told that it hangs on the cable")
	await ticks(140)
	check(r.center().distance_to(exo.global_position) < 14.0, "It is pulled in like anything else")
	belt.haul.release()
	await ticks(3)
	check(not r.limp, "And told when it is let go")
	r.queue_free()
	await ticks(2)
	var c := car(Vector3(0, 0.5, -14))
	await ticks(5)
	look(c.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(30)
	c.queue_free()
	await ticks(5)
	check(not belt.haul.is_active(), "When the thing on the cable is gone, the cable lets go by itself")
	await done()


## A part that came off falls through the robot it came from, so that it gets clear. On the hook it is
## a thing like any other: a robot can be beaten with its own leg.
func _its_own_leg() -> void:
	await set_up()
	var r: Variant = robot(Vector3(0, 0.1, -22))
	await ticks(20)
	var leg: RobotPart = r.part(&"leg1")
	leg.break_off(Vector3(1500, 1200, 1800))
	await ticks(70)
	check(r.hits.is_empty(), "A leg that comes off does not hurt the robot it falls from")
	look(GadgetKit.middle(leg))
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(50)
	Input.action_press(&"pile")
	await ticks(70)
	look(r.center())
	await ticks(40)
	r.hits.clear()
	Input.action_release(&"pile")
	belt.haul.release()
	await ticks(70)
	var got: Array = r.hits.filter(func(h: Hit) -> bool: return h.kind == Hit.CRUSH)
	check(not got.is_empty(), "Thrown back at it, it hits (%.0f points)" % (got[0].amount if not got.is_empty() else 0.0))
	await done()


func _straight_throw() -> void:
	await set_up()
	var c := car(Vector3(2, 0.5, -20))
	await ticks(10)
	look(c.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(90)
	check(belt.haul.state == Haul.Is.HOLD, "A car that was only pulled in hangs in front of you")
	look(Vector3(0, 3, -45))
	await ticks(30)
	belt.haul.release()
	await ticks(1)
	var off := c.linear_velocity.length()
	check(off > 30.0, "Let go without winding it up, it still flies (%.0f m/s)" % off)
	var far := 0.0
	for i in 120:
		await ticks(1)
		far = maxf(far, -c.global_position.z)
	check(far > 38.0, "And gets to what you look at, 45 m away (%.0f m)" % far)
	var d := car(Vector3(2, 0.5, -20))
	await ticks(10)
	look(d.global_position)
	belt.haul.begin(Grip.from_hit(exo.aim()))
	await ticks(60)
	belt.haul.drop()
	await ticks(2)
	check(not belt.haul.is_active() and d.linear_velocity.length() < 12.0, "Dropped, it just falls")
	await done()
