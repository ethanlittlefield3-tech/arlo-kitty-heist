extends GadgetReal
## The tether and the Hive Truck's back door. "Block its door" is what the game tells the player: a
## cable from the door to the truck itself has to hold it shut, also while the truck drives about,
## until what is inside bursts the box.

var b: HiveTruck
var gone: Array[StringName] = []
var said: Array[StringName] = []


func run() -> void:
	await _door_tied_shut()
	await _a_wheel_tied_fast()
	await _a_wall_takes_the_door()
	await _a_wall_before_it_holds_the_door()


## A truck that shows the player its back, a little turned, so that he sees its side too.
func _truck() -> void:
	await start()
	exo.set(&"no_harm", true)
	b = Game.spawn(&"hive_truck", Vector3(0, 0, -16)) as HiveTruck
	b.max_hull = 9000.0
	b.hull = 9000.0
	b.begin_nothing()
	b.set_target(null)
	var there := Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 0.05, -14))
	for p in b.parts:
		p.snap(there * b._rest_of(p))
	gone = []
	said = []
	b.part_broken.connect(func(p: RobotPart) -> void: gone.append(p.id))
	b.opened.connect(func(why: StringName, _s: float) -> void: said.append(why))
	await ticks(40)


func _tie(from: Vector3, to: Vector3) -> void:
	look(from)
	await click(&"tether")
	await ticks(8)
	look(to)
	await click(&"tether")
	for i in 40:
		await ticks(1)
		if not belt.tether.links.is_empty():
			return


func _on(p: RobotPart) -> bool:
	return not belt.tether.on_body(p).is_empty()


## A place on the box, on the side the player sees.
func _box() -> Vector3:
	return b.core.global_transform.orthonormalized() * Vector3(-1.6, 1.4, 1.5)


func _door_tied_shut() -> void:
	await _truck()
	await _tie(b.part(&"door").global_transform * Vector3(0, 1.0, 0.1), _box())
	check(_on(b.part(&"hive")), "(the other end is on the box)")
	check(b.door_held() == &"cable", "Its door is tied to its own box (%s)" % b.door_held())
	# Off it goes, after the player.
	b.idle = false
	b._unload_wait = 4.0
	b._ram_wait = 99.0
	b.set_target(exo)
	var far := 0.0
	var fast := 0.0
	var was := b.center()
	for i in 200:
		await ticks(1)
		fast = maxf(fast, b.core.linear_velocity.length())
		far += b.center().distance_to(was)
		was = b.center()
		if b.doing != HiveTruck.ROAM:
			break
	check(fast > 4.0 and far > 5.0, "It drives as before (%.1f m/s, %.1f m)" % [fast, far])
	check(gone.is_empty() and b.door_held() == &"cable", "and the door stays on, and shut (%s, %s)" % [gone, b.door_held()])
	check(not said.has(&"trip"), "It does not fall over a cable that only holds its door (%s)" % [said])
	for i in 900:
		await ticks(1)
		if b.dead:
			break
	check(b.dead and gone.has(&"door"), "What is inside wants out, and the box bursts")
	await all_done()


func _a_wheel_tied_fast() -> void:
	await _truck()
	await _tie(b.part(&"wheel_4").global_position, _box())
	check(_on(b.part(&"wheel_4")), "A wheel is tied to its own truck")
	var stood := b.core.global_transform
	await ticks(90)
	check(gone.is_empty(), "It stays on (%s)" % [gone])
	check(b.core.global_basis.y.angle_to(stood.basis.y) < 0.03 and b.center().distance_to(stood * b.core.center_of_mass) < 0.6, \
		"and a truck that stands stays where it stands: nobody lifts himself by his own bootstraps")
	b.idle = false
	b._unload_wait = 99.0
	b._ram_wait = 99.0
	b.set_target(exo)
	for i in 240:
		await ticks(1)
		if said.has(&"trip"):
			break
	check(said.has(&"trip"), "It can not turn, and the truck stumbles over it (%s)" % [said])
	check(belt.tether.links.is_empty(), "That costs the cable")
	await all_done()


func _wall(at: Vector3, size: Vector3) -> void:
	var s := StaticBody3D.new()
	s.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var box_ := BoxShape3D.new()
	box_.size = size
	c.shape = box_
	s.add_child(c)
	s.position = at
	place.add_child(s)


func _a_wall_takes_the_door() -> void:
	await _truck()
	_wall(Vector3(12, 5, -4), Vector3(2, 10, 6))
	await ticks(2)
	await _tie(b.part(&"door").global_transform * Vector3(0, 1.9, 0.1), Vector3(11, 3, -4))
	await ticks(90)
	check(gone.has(&"door"), "Tied to a wall the door comes off (%s)" % [gone])
	check(b.has(&"nest") and b.part(&"nest").weak, "and the nest hangs there bare, a weak spot")
	await all_done()


## It is the door that hangs on that cable, not the truck: no reason to be thrown out of step.
func _a_wall_before_it_holds_the_door() -> void:
	await _truck()
	_wall(Vector3(-16, 8, -34), Vector3(8, 16, 2))
	await ticks(2)
	await _tie(b.part(&"door").global_transform * Vector3(0, 1.9, 0.1), Vector3(-15, 9, -33))
	check(b.door_held() == &"cable", "Tied to a wall before the truck (%s)" % b.door_held())
	await ticks(90)
	check(gone.is_empty() and b.door < 0.01, "the door stays on, and shut (%s, %.2f)" % [gone, b.door])
	check(said.is_empty(), "The truck feels nothing of it (%s)" % [said])
	await all_done()
