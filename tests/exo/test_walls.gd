extends ExoCase
## The suit against real walls, windows and floors: the ones the city is made of.

func run() -> void:
	await _ram_through()
	await _two_in_a_row()
	await _floors()
	await _run_through()
	await _plate_first()

## Walls of the city's kind across the way: `rows` is z -> piece.
func stand(rows: Dictionary, as_role := -1) -> Breakable:
	var pl := ToyBuilding.Plan.new()
	pl.kit = ToyBuilding.kit()
	for z: float in rows:
		var name: StringName = rows[z]
		var role: int = Breakable.GLASS if name == &"pane" else Breakable.WALL
		if as_role >= 0:
			role = as_role
		for x: float in [-5.7, 0.0, 5.7]:
			ToyBuilding._add(pl, name, Vector3(x, 0, z), 0.0, role, 0, PackedInt32Array(), 0)
	return Breakable.build(pl, place)

func ram(hold := 75) -> void:
	want.pile = true
	await ticks(hold)
	want.pile = false

func _ram_through() -> void:
	await start()
	var house := stand({-10.0: &"wall"})
	await ticks(4)
	await ram()
	var slowest := 99.0
	var there := -1
	for i in 60:
		await ticks(1)
		if exo.global_position.z < -8.0 and exo.global_position.z > -12.0:
			slowest = minf(slowest, flat_speed())
		if there < 0 and exo.global_position.z < -12.0:
			there = i
	check(there > 0, "a full ram goes through a concrete wall, body and all (z %.1f)" % exo.global_position.z)
	check(slowest > 8.0, "without stopping in it (%.1f m/s)" % slowest)
	check(house.stands[0] and house.stands[2], "the walls beside it stay up")

	# The same a few times: which way the pieces fly is never the same twice.
	var worst := 99.0
	var blocked := 0
	for n in 5:
		await start()
		stand({-10.0: &"wall"})
		await ticks(4)
		await ram()
		want.move = Vector2(0, 1)
		for i in 60:
			await ticks(1)
			if exo.global_position.z < -8.6 and exo.global_position.z > -13.0:
				worst = minf(worst, flat_speed())
			if exo.global_position.z < -11.5:
				var r := exo.aim(5.0)
				if not r.is_empty():
					blocked += 1
				break
		want.move = Vector2.ZERO
	check(worst > 11.0, "no piece of the wall slows it down on the way (%.1f m/s at worst of five)" % worst)
	check(blocked <= 1, "and the pieces part in front of the eye (%d of 5 times one is in the way)" % blocked)

func _two_in_a_row() -> void:
	await start()
	stand({-10.0: &"wall", -13.5: &"part"})
	await ticks(4)
	await ram()
	want.move = Vector2(0, 1)
	await ticks(75)
	want.move = Vector2.ZERO
	check(exo.global_position.z < -14.5, "one ram takes it through the wall and the one behind it (z %.1f)" % exo.global_position.z)

func _floors() -> void:
	await start()
	var pl := ToyBuilding.Plan.new()
	pl.kit = ToyBuilding.kit()
	var cols := PackedInt32Array()
	for at: Vector3 in [Vector3(-3.25, 0, -3.25), Vector3(3.25, 0, -3.25), Vector3(-3.25, 0, 3.25), Vector3(3.25, 0, 3.25)]:
		cols.append(ToyBuilding._add(pl, &"col", at, 0.0, Breakable.COLUMN, 0, PackedInt32Array(), 0))
	ToyBuilding._add(pl, &"slab", Vector3(0, 4.6, 0), 0.0, Breakable.SLAB, 1, cols, 3)
	Breakable.build(pl, place)
	await ticks(4)
	exo.global_position = Vector3(0, 0.05, 0)
	exo.eye.pitch = 1.35
	await ram()
	var top := 0.0
	for i in 60:
		await ticks(1)
		top = maxf(top, exo.global_position.y)
	check(top > 5.0, "a ram straight up goes through the ceiling (%.1f m)" % top)

	await start()
	Breakable.build(pl, place)
	exo.global_position = Vector3(0, 4.7, 0)
	await ticks(20)
	exo.eye.pitch = -1.4
	await ram()
	await ticks(70)
	check(exo.global_position.y < 1.0, "and straight down through the floor (%.1f m)" % exo.global_position.y)

func _run_through() -> void:
	await start()
	stand({-6.0: &"pane", -10.0: &"part"})
	await ticks(4)
	want.move = Vector2(0, 1)
	var slowest := 99.0
	for i in 90:
		await ticks(1)
		if exo.global_position.z < -5.0:
			slowest = minf(slowest, flat_speed())
	want.move = Vector2.ZERO
	check(exo.global_position.z < -11.0, "at a run it goes through a window and a plaster wall (z %.1f)" % exo.global_position.z)
	check(slowest > 5.0, "and hardly slows down (%.1f m/s)" % slowest)

	await start()
	stand({-8.0: &"wall"})
	await ticks(4)
	want.move = Vector2(0, 1)
	await ticks(70)
	want.move = Vector2.ZERO
	check(exo.global_position.z > -8.0, "a concrete wall stops a run")

	await start()
	var lamp := stand({-6.0: &"mast"}, Breakable.PROP)
	await ticks(4)
	want.move = Vector2(0, 1)
	await ticks(60)
	want.move = Vector2.ZERO
	check(lamp.state[1] == Breakable.GONE or not lamp.stands[1], "a lamp post does not stop a run")
	check(exo.global_position.z < -7.0, "it is run over (z %.1f)" % exo.global_position.z)

	await start()
	stand({-6.0: &"mast"}, Breakable.COLUMN)
	await ticks(4)
	want.move = Vector2(0, 1)
	await ticks(60)
	want.move = Vector2.ZERO
	check(exo.global_position.z > -6.0, "a steel column that carries a house does")

	await start()
	stand({-3.0: &"pane"})
	await ticks(4)
	want.move = Vector2(0, 0.25)
	await ticks(90)
	want.move = Vector2.ZERO
	check(exo.global_position.z > -3.0, "a slow step does not break a window")

func _plate_first() -> void:
	await start()
	stand({-9.0: &"wall"})
	await ticks(4)
	want.plate = true
	await ticks(12)
	want.move = Vector2(0, 1)
	want.thrust = true
	await ticks(60)
	want.thrust = false
	want.move = Vector2.ZERO
	check(exo.global_position.z < -10.0, "plate first and thrusting it goes through concrete (z %.1f)" % exo.global_position.z)
	want.plate = false
