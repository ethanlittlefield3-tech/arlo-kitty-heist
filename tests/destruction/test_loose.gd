extends TestCase
## Loose pieces: they fly, come to rest, wake again when anything touches them, and hurt what they hit.

func strike(y: Node3D, from: Vector3, to: Vector3, points: float, kind := Hit.SLAM) -> Hit:
	var r := Phys.ray(y, from, to, Layers.WORLD)
	if r.is_empty():
		return null
	var h := Hit.make(kind, points, r.position, (to - from).normalized())
	h.shape = r.shape
	Hit.deal(r.collider, h)
	return h

## A chunk of the wall as a loose piece, lying still.
func piece(y: Node3D) -> Debris:
	strike(y, Vector3(-8.75, 2.0, -14.0), Vector3(-8.75, 2.0, -9.4), 140.0)
	await ticks(240)
	var best: Debris = null
	for d in Wreck.live:
		if d.mass < 900.0 and (best == null or d.mass > best.mass):
			best = d
	return best

## Where the picture shows it.
func seen_at(d: Debris) -> Vector3:
	var t := Wreck._table
	var i := d.slot * 12
	var mid := -d.rest_inv.origin
	return Vector3(t[i] * mid.x + t[i + 1] * mid.y + t[i + 2] * mid.z + t[i + 3],
			t[i + 4] * mid.x + t[i + 5] * mid.y + t[i + 6] * mid.z + t[i + 7],
			t[i + 8] * mid.x + t[i + 9] * mid.y + t[i + 10] * mid.z + t[i + 11])

func run() -> void:
	var y := yard(false)
	Game.arena = y
	Breakable.build(ToyBuilding.plan(3, 3, 3), y)
	Wreck.prepare()
	await ticks(10)

	var d := await piece(y)
	check(d != null and d.sleeping, "a piece that flew off comes to rest")
	check(Wreck.moving.is_empty(), "and costs nothing any more")

	# Any script may wake it: the picture has to follow.
	var was := d.global_position
	d.sleeping = false
	d.apply_central_impulse(Vector3(0, 6, -5) * d.mass)
	await ticks(12)
	if d.global_position.distance_to(was) <= 0.25:
		print("it moved %.2f m: %.0f kg, speed %.1f, asleep %s, frozen %s, touches %d, quiet %.1f" % [d.global_position.distance_to(was), d.kg, d.linear_velocity.length(), d.sleeping, d.freeze, d.get_contact_count(), d.quiet])
	check(d.global_position.distance_to(was) > 0.25, "a push moves it")
	await get_tree().process_frame
	check(d.in_moving and seen_at(d).distance_to(d.global_position) < 0.6, "and it moves in the picture too")
	await ticks(240)
	check(d.house != null and d.sleeping and not d.in_moving, "then it rests again")

	# A blast throws it: out on the street, where no wall is in its way. (A blast can also break it.)
	d.global_transform = Transform3D(d.global_basis, Vector3(25.0, d.far + 0.1, -25.0))
	d.reset_physics_interpolation()
	Wreck.rouse(d)
	await ticks(150)
	check(d.sleeping, "put down on the street it lies still")
	was = d.global_position
	Wreck.blast(was + Vector3(0.6, -0.2, 0.6), 4.0, 5.0, 4000.0)
	await ticks(20)
	check(d.house == null or d.global_position.distance_to(was) > 0.4, "a blast throws it")
	await ticks(200)

	# A heavy ball that is thrown at a wall goes through, and keeps most of its speed.
	var ball := RigidBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = SphereShape3D.new()
	(s.shape as SphereShape3D).radius = 0.6
	ball.add_child(s)
	ball.mass = 3500.0
	y.add_child(ball)
	ball.global_position = Vector3(8.35, 2.2, -16.0)
	Wreck.adopt(ball, &"metal")
	ball.max_contacts_reported = 8
	await ticks(1)
	ball.linear_velocity = Vector3(0, 1.0, 22.0)
	var n := Wreck.live.size()
	await ticks(50)
	print("ball: z %.1f, speed %.1f, %d new pieces" % [ball.global_position.z, ball.linear_velocity.length(), Wreck.live.size() - n])
	check(ball.global_position.z > -8.0, "a ball of 3.5 tons at 22 m/s goes through a wall")
	check(Wreck.live.size() > n, "and knocks pieces out of it")
