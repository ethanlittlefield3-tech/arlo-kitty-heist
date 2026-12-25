extends TestCase

func _crane(y: Node3D) -> BigCrane:
	return BigThings.make(CityPlans.get_plan(&"crane"), y) as BigCrane

func run() -> void:
	var y := yard()
	var c := _crane(y)
	await ticks(240)
	var low := (c.hung.global_transform * c.hung.center_of_mass).y
	near(c.rope.a_point().distance_to(c.rope.b_point()), c.rope.length, 0.1, "The load hangs on its cable")
	near(c.rope.tension, c.hung.mass * 12.0, c.hung.mass * 2.0, "The cable carries what the load weighs")
	var a0 := c.angle
	for i in 60:
		Phys.push(c.top, Vector3(0, 0, 9000.0 / 60.0) * 3.0, c.rope.a_point())
		await ticks(1)
	check(c.angle < a0, "The arm turns the way it is pulled")

	Phys.push(c.hung, Vector3(0, 0, c.hung.mass * 9.0), c.hung.global_transform * c.hung.center_of_mass)
	var far := 0.0
	for i in 180:
		await ticks(1)
		far = maxf(far, absf((c.rope.b_point() - c.rope.a_point()).z))
	check(far > 8.0 and not c.rope.cut, "A shove makes the load swing (%.0f m)" % far)

	await _winch(y)
	c.motor = false
	var under := c.hung.global_transform * c.hung.center_of_mass
	var bot := Game.spawn(&"no_such_robot", Vector3(under.x, 0, under.z))
	bot.set(&"target", null)
	c.hung.linear_velocity = Vector3.ZERO
	Hit.deal(c.hung, Hit.make(Hit.SPIKE, 260.0, c.rope.b_point() + Vector3.DOWN * 0.8, Vector3.DOWN, y.exo))
	check(c.rope.cut, "Breaking the hook drops the load")
	await ticks(120)
	check((c.hung.global_transform * c.hung.center_of_mass).y < low - 3.0, "The load falls")
	check(not is_instance_valid(bot) or bot.hull < 0.0, "The load crushes the robot under it")
	if is_instance_valid(bot):
		bot.queue_free()

	# The mast.
	var at := c.global_transform * Vector3(0, 9, 1.0)
	for i in 3:
		Hit.deal(c.mast, Hit.make(Hit.PILE, 140.0, at, Vector3(0, 0, -1), y.exo))
	await ticks(3)
	check(is_instance_valid(c.falling), "Three rams break the mast")
	var most := 0
	for i in 720:
		await ticks(1)
		most = maxi(most, get_tree().get_nodes_in_group(&"big").size())
	var lowest := 0.0
	var highest := 0.0
	var furthest := Vector3.ZERO
	for n: BigBody in get_tree().get_nodes_in_group(&"big"):
		if n.standing:
			continue
		var p := n.global_transform * n.center_of_mass
		highest = maxf(highest, p.y)
		lowest = minf(lowest, p.y)
		if (p - c.global_position).length() > furthest.length():
			furthest = p - c.global_position
	check(highest < 12.0, "Twelve seconds later all of it is down (highest %.0f m)" % highest)
	check(lowest > -2.0, "Nothing falls through the street (%.1f)" % lowest)
	check(furthest.x > 20.0 and furthest.z < 0.0, "It falls away from the blow and towards the arm (%s)" % furthest.round())
	check(most > 5 and most < 40, "It breaks into pieces, not into dust (%d)" % most)

	# Its wires have no shape while they hang on it.
	var other := BigThings.make(CityPlans.get_plan(&"crane"), self) as BigCrane
	other.position = Vector3(200, 0, 200)
	await ticks(2)
	var ties: Array[BigPart] = other.top.parts.filter(func(p: BigPart) -> bool: return p.tag == &"ties")
	var wire := other.top._cut(ties[0], Hit.make(Hit.TEAR, 10.0, other.position + Vector3.UP * 60.0, Vector3.DOWN)) if ties else null
	check(wire != null and wire.get_shape_owners().size() > 0, "A wire that comes off has a shape to land on")


## Pulled down harder than its brake holds, the crane pays out cable, loudly, and winds it up again.
func _winch(y: Node3D) -> void:
	var c := BigCrane.from(CityPlans.get_plan(&"crane"))
	c.position += Vector3(200, 0, 0)
	c.motor = false
	y.add_child(c)
	await ticks(60)
	check(c.rope._sound == null, "The winch is quiet while the load hangs still")
	var home := c.rope.length
	for i in 40:
		Phys.push(c.hung, Vector3.DOWN * c.hung.mass * 0.6, c.rope.b_point())
		await ticks(1)
	check(c.rope.length > home + 1.0 and not c.rope.cut, "Pulled hard, cable runs out (%.1f m)" % (c.rope.length - home))
	check(c.rope._sound != null, "And you hear the winch")
	for i in 1500:
		await ticks(1)
		if c.rope.length <= home + 0.01:
			break
	await ticks(30)
	near(c.rope.length, home, 0.05, "It winds the load up again")
	check(c.rope._sound == null, "Then the winch is quiet")
	await ticks(240)
	await _nods(c)
	c.queue_free()
	await ticks(2)


## The arm is not stiff: it nods with what hangs on it.
func _nods(c: BigCrane) -> void:
	check(absf(c._dip) < 0.002, "Left alone the arm keeps still (%.4f)" % c._dip)
	c.rope.snap()
	var up := 0.0
	for i in 60:
		await ticks(1)
		up = minf(up, c._dip)
	check(up < -0.008, "The cable snaps and the arm springs up (%.0f cm at its tip)" % (-up * 4000.0))
	await ticks(600)
	near(c._dip, -BigCrane.NOD, 0.001, "Then it comes to rest, a little higher than before")
