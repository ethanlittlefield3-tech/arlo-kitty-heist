extends TestCase
## A push is not a crash: a piece of rubble that is thrown does not burst on the spot.

class Late extends Node:
	var job: Callable
	func _init() -> void:
		process_physics_priority = 60
	func _physics_process(_dt: float) -> void:
		if job.is_valid():
			job.call()
			job = Callable()

func slab(y: Node3D, id: StringName, at: Vector3, kg: float) -> Debris:
	var conc := ToyBuilding.mat(&"conc", Color(0.72, 0.69, 0.64))
	ToyBuilding.kit()
	ToyBuilding.boxes(id, [[Vector3(0, 0.15, 0), Vector3(2.4, 0.3, 2.4)]], &"concrete", conc, kg, 100.0, Vector3i(3, 1, 3))
	var pl := ToyBuilding.Plan.new()
	pl.id = id
	pl.xf = Transform3D(Basis.IDENTITY, at)
	pl.kit = ToyBuilding.kit()
	ToyBuilding._add(pl, id, Vector3.ZERO, 0.0, Breakable.WALL, 0, PackedInt32Array(), 0)
	var b := Breakable.build(pl, y)
	Wreck.prepare()
	return b._let_go(PackedInt32Array([0]), PackedInt32Array(), Vector3.ZERO, Vector3.ZERO)

func run() -> void:
	var y := yard(false)
	Game.arena = y
	var late := Late.new()
	y.add_child(late)
	for when: String in ["early", "late"]:
		var broke := 0
		for round in 5:
			var d := slab(y, StringName("push_%s%d" % [when, round]), Vector3(round * 6.0, 0, -8 if when == "early" else -20), 1200.0)
			await ticks(60)
			d.sleeping = false                # it lies there awake, known to Wreck (a neighbour just touched it)
			Wreck.rouse(d)
			await ticks(2)
			var h := d.house
			var push := func() -> void: Phys.push(d, Vector3(0, 6.0 * d.mass, 0), d.global_position)
			if when == "early":
				push.call()
			else:
				late.job = push
			await ticks(4)
			var whole := is_instance_valid(d) and d.house != null and h.state[0] == Breakable.LOOSE
			if not whole:
				broke += 1
		check(broke == 0, "A piece pushed with Phys.push (%s Wreck's tick) is not taken for a crash (%d of 5 broke up)" % ["before" if when == "early" else "after", broke])
	y.queue_free()
	await ticks(3)
