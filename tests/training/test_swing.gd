extends TestCase
## The swing course: every ring hangs free, the way from ring to ring is open, and a pilot that
## knows nothing but the exo's own moves can fly it.

func run() -> void:
	var city: Node3D = (load("res://city/city.tscn") as PackedScene).instantiate()
	Game.arena = self
	add_child(city)
	await ticks(4)
	Bests.file = "user://test_swing.cfg"
	DirAccess.remove_absolute(Bests.file)
	var exo: Exo = (load("res://exo/exo.tscn") as PackedScene).instantiate()
	add_child(exo)
	var ch: Challenge = (load("res://flow/challenges/swing_line.gd") as GDScript).new()
	ch.row = ChallengeList.find(&"swing")
	ch.exo = exo
	add_child(ch)
	exo.respawn(ch.start_spot())
	await ch.set_up()
	await ticks(20)
	check(exo.on_foot and exo.global_position.distance_to(ch.start_spot().origin) < 0.6, "The start is a place to stand")
	check(rad_to_deg(exo.eye.forward().angle_to(ch.rings[0].global_position - exo.eye.eye_now())) < 25.0, "The first ring is in view from there")
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	for i in ch.rings.size():
		ball.radius = ch.rings[i].radius * 0.95
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform = Transform3D(Basis.IDENTITY, ch.rings[i].global_position)
		q.collision_mask = Layers.WORLD | Layers.LOOSE
		var inside := space.intersect_shape(q, 1)
		check(inside.is_empty(), "Ring %d hangs free%s" % [i + 1, "" if inside.is_empty() else ": " + str(inside[0].collider.get_path())])

	# The pilot is no ace, and a hand's width at the start makes another flight: the best of three.
	for go in 3:
		seed(1 + go)
		if go > 0:
			ch.rewind()
			exo.respawn(ch.start_spot().translated(Vector3(0.07, 0, 0.03) * go))
			await ticks(20)
		await _fly(ch, exo)
		if ch.score > 0.0 and ChallengeList.medal(ch.row, ch.score) >= 1:
			break
	check(ch.next == ch.rings.size(), "A pilot can fly it from the first ring to the last")
	check(ch.score > 0.0 and ChallengeList.medal(ch.row, ch.score) >= 1, "And its time is worth a medal")
	check(ch.splits.size() == ch.rings.size() and ch.extra().path.size() > 100, "The seconds at every ring and the way it flew are written down for the ghost")
	exo.brain = Callable()
	check(ch.rewind() and ch.next == 0 and ch.splits.is_empty(), "It starts over without building the block again")
	DirAccess.remove_absolute(Bests.file)

func _fly(ch: Challenge, exo: Exo) -> void:
	var pilot := CoursePilot.new(exo)
	pilot.course(ch.RINGS)
	exo.brain = pilot.think
	ch.clock = 0.0
	ch.score = 0.0
	ch.running = true
	ch.go()
	var had := 0
	while ch.running and ch.clock < 120.0:
		await get_tree().physics_frame
		ch.clock += 1.0 / 60.0
		ch.tick(1.0 / 60.0)
		if ch.next > had:
			had = ch.next
			pilot.passed()
	print("the pilot took %.1f s, %d of %d rings" % [ch.clock, ch.next, ch.rings.size()])
