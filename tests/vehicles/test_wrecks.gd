extends TestCase
## What is left of them: the last wrecks and walls lie about for the player to use, older ones are
## cleared away where nobody sees it, so that a long fight stays as fast as a short one.

var cam: Camera3D


func run() -> void:
	yard()
	cam = Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(0, 3, 0)
	cam.make_current()
	await ticks(2)
	await _wrecks()
	await _walls()


## The camera looks along that way.
func _look(way: Vector3) -> void:
	cam.look_at(cam.global_position + way)


func _left(v: Variant) -> int:
	if not is_instance_valid(v):
		return 0
	var n := 0
	for p: Variant in (v as Vehicle).get_children():
		if is_instance_valid(p) and p is RobotPart and not (p as Node).is_queued_for_deletion():
			n += 1
	return n


func _wrecks() -> void:
	_look(Vector3.FORWARD)
	var all: Array = []
	for i in 4:
		var v := Game.spawn(&"paver" if i % 2 == 0 else &"hive_truck", Vector3(-24 + i * 16, 0, -34)) as Vehicle
		v.idle = true
		all.append(v)
	await ticks(20)
	# One loses a piece while it still lives.
	(all[0] as Vehicle).part(&"stack_l").break_off(Vector3.UP * 100.0)
	for v: Vehicle in all:
		v.die()
		await ticks(4)
	await ticks(360)
	var before := all.map(_left)
	await ticks(240)
	check(before.min() > 3 and all.map(_left) == before, "What the player looks at does not vanish (%s, then %s pieces)" % [before, all.map(_left)])
	_look(Vector3.BACK)
	await ticks(1000)
	var after := all.map(_left)
	check(after[0] == 0 and after[1] == 0, "Behind his back the older wrecks are cleared away, every piece of them (%s)" % [after])
	check(not is_instance_valid(all[0]) and not is_instance_valid(all[1]), "And nothing of them goes on counting")
	check(after[2] == before[2] and after[3] == before[3], "The last two stay: he can still throw them (%s)" % [after])
	for v: Variant in all:
		if is_instance_valid(v):
			(v as Node).queue_free()
	await ticks(3)


func _walls() -> void:
	_look(Vector3.FORWARD)
	PaverWalls.warm()
	var walls: Array[PaverWalls] = []
	for k in 3:
		var w := PaverWalls.new()
		add_child(w)
		walls.append(w)
		for i in 24:
			w.place(Transform3D(Basis.IDENTITY, Vector3(-34.5 + i * 3.0, 0, 20 + k * 6)))
		await ticks(3)
	var stand := 0
	var there := 0
	for w in walls:
		for b: Variant in w.slabs:
			there += 1 if is_instance_valid(b) and not (b as Node).is_queued_for_deletion() else 0
			stand += 1 if PaverWalls.standing(b) else 0
	check(stand <= PaverWalls.MOST and stand > 30, "The walls of three Pavers together: %d stand, the oldest went (%d)" % [PaverWalls.MOST, stand])
	check(there == stand, "Behind the player's back they go without a trace")
	check(PaverWalls.standing(walls[2].slabs.back()), "The newest stays")
	# In front of him.
	_look(Vector3.BACK)
	var loose := Wreck.live.size()
	walls[2].place(Transform3D(Basis.IDENTITY, Vector3(0, 0, 40)))
	await ticks(3)
	check(Wreck.live.size() > loose, "When he sees it the oldest crumbles into pieces that he can use")
