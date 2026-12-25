extends TestCase
## What dead robots leave lying about. Every wreck costs the card as much as a small house, and
## nobody ever took one away: after ten minutes the game was half as fast.

var y: Node3D
var cam: Camera3D

func run() -> void:
	y = yard(false)
	Game.arena = y
	cam = Camera3D.new()
	cam.fov = 80.0
	cam.position = Vector3(0, 2, 0)          # it looks along -z
	y.add_child(cam)
	cam.make_current()
	Wreck.quality = 1
	await few_stay()
	await the_oldest_goes()
	await not_before_your_eyes()
	await what_somebody_holds()
	await the_robot_goes_too()
	await by_quality()
	y.queue_free()
	await ticks(2)
	check(Wreck.litter.many() == 0, "With the scene goes all that lay in it")

## A piece of a robot with `n` drawings, on the ground.
func piece(at: Vector3, n := 4) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = 200.0
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	b.add_child(c)
	for i in n:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		b.add_child(m)
	b.position = at + Vector3.UP * 0.5
	y.add_child(b)
	Wreck.adopt(b, &"robot")
	return b

## Behind the camera, side by side.
func behind(n: int, z := 12.0) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for i in n:
		out.append(piece(Vector3((i % 30 - 15) * 1.6, 0, z + i / 30 * 1.6)))
	return out

func there(all: Array) -> int:
	return all.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not (b as Node).is_queued_for_deletion()).size()

func clear(all: Array) -> void:
	for b: Variant in all:
		if is_instance_valid(b):
			(b as Node).queue_free()
	await ticks(2)

func few_stay() -> void:
	var all := behind(Wreck.litter.most / 4)
	await ticks(900)
	check(there(all) == all.size(), "As much as there is room for stays where it lies (%d of %d pieces)" % [there(all), all.size()])
	await clear(all)

func the_oldest_goes() -> void:
	var n: int = Wreck.litter.most / 4
	var old := behind(20)
	await ticks(120)
	var young := behind(n, 20.0)
	await ticks(900)
	check(there(young) == n, "With more than that the old ones go (of %d young ones %d are there)" % [n, there(young)])
	check(there(old) == 0, "all that there is no room for (%d of 20 old ones are left)" % there(old))
	await clear(old + young)

func not_before_your_eyes() -> void:
	var n: int = Wreck.litter.most / 4
	var seen: Array[RigidBody3D] = []
	for i in 10:
		seen.append(piece(Vector3(i * 1.6 - 8.0, 0, -12)))
	await ticks(120)
	var rest := behind(n)
	await ticks(900)
	check(there(seen) == 10, "What lies before your eyes stays, however old (%d of 10)" % there(seen))
	check(there(rest) == n - 10, "Something behind your back goes for it (%d of %d are left)" % [there(rest), n])
	# Far too many, all of them in view.
	for i in 2 * n:
		seen.append(piece(Vector3((i % 30 - 15) * 1.6, 0, -40.0 - i / 30 * 1.6)))
	await ticks(1500)
	check(Wreck.litter.many() <= Wreck.litter.most * Wreck.litter.CROWD, "Far too many go in view as well (%d drawings, %d at most)" % [Wreck.litter.many(), Wreck.litter.most * Wreck.litter.CROWD])
	check(there(seen.slice(0, 10)) == 10, "but not the ones at your feet")
	await clear(seen + rest)

func what_somebody_holds() -> void:
	var n: int = Wreck.litter.most / 4
	var held := behind(6)
	for i in 3:
		Wreck.keep(held[i])
	held[3].set_meta(&"stay", true)
	await ticks(60)
	var fast := held[4]
	var rest := behind(n + 6, 20.0)
	for i in 300:
		if is_instance_valid(fast):
			fast.linear_velocity = Vector3(sin(i * 0.1) * 5.0, 0, 0)
			fast.sleeping = false
		await ticks(1)
	check(there(held.slice(0, 4)) == 4, "What somebody holds stays, and what a scene needs (%d of 4)" % there(held.slice(0, 4)))
	check(there([fast]) == 1, "and what still moves")
	check(there([held[5]]) == 0, "but not the one beside them")
	for i in 3:
		Wreck.keep(held[i], false)
	await clear(held + rest)

## Two of each kind, one after the other falls, and there is no room for any of it.
func the_robot_goes_too() -> void:
	var had: int = Wreck.litter.most
	Wreck.litter.most = 0
	cam.position.z = -300.0                # and nobody looks
	for kind: StringName in Game.ROBOTS:
		if kind == &"landlord":            # its fall is a scene, and its wreck stays
			continue
		var two: Array[Robot] = []
		var parts := []
		for i in 2:
			var r := Game.spawn(kind, Vector3(i * 16.0 - 8.0, 6, 20)) as Robot
			if r:
				two.append(r)
		await ticks(20)
		for r in two:
			parts.append_array(r.parts)
			r.die()
			await ticks(150)
		for i in 3600:
			if there(two) == 0:
				break
			for p: Variant in parts:           # on this bare floor a wheel would roll for ever
				if is_instance_valid(p) and (p as RobotPart).loose:
					(p as RobotPart).linear_damp = 0.3
					(p as RobotPart).angular_damp = 8.0
			await ticks(1)
		var left := parts.filter(func(p: Variant) -> bool: return is_instance_valid(p)).map(func(p: RobotPart) -> String:
			return "%s: loose %s, %.1f m/s, at %.0v, kept %s" % [p.id, p.loose, p.linear_velocity.length(), p.global_position, Wreck.is_kept(p)])
		check(left.is_empty(), "%s: a whole wreck of %d pieces goes, one by one %s" % [kind, parts.size(), left])
		check(there(two) == 0, "%s: and with its last piece the robot itself" % kind)
	Wreck.litter.most = had
	cam.position.z = 0.0

func by_quality() -> void:
	var was: int = Wreck.litter.most
	Wreck.quality = 0
	var low: int = Wreck.litter.most
	Wreck.quality = 2
	check(low < was and was < int(Wreck.litter.most), "The weaker the picture, the fewer (%d, %d, %d)" % [low, was, Wreck.litter.most])
	Wreck.quality = 1
