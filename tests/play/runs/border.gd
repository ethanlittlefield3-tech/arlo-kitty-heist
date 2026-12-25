extends PlayRun
## Tries to get out of the block: at every few metres of the border on foot, with thrust, with the
## hook and from the air, in the corners and against the roof; then throws loose things at it
## (none over 9 tonnes: a piece of the crane is so long that it would start inside the wall).

const OUT_BY := 1.5
var edge := 118.0
var top := 96.0

func play() -> void:
	bot.on = false
	Game.exo.set(&"no_harm", true)
	var places: Array[Dictionary] = []
	for q in 4:
		var side := Basis(Vector3.UP, PI / 2.0 * q)
		for x in range(-112, 113, 16):
			for y: float in [0.0, 30.0, 88.0]:
				places.append({at = side * Vector3(x, y, -edge + 7.0), way = side * Vector3(0, 0, -1), y = y})
		places.append({at = side * Vector3(edge - 6.0, 0, -edge + 6.0), way = side * Vector3(1, 0, -1).normalized(), y = 0.0})
		places.append({at = side * Vector3(edge - 14.0, top - 16.0, -edge + 14.0), way = side * Vector3(1, 1, -1).normalized(), y = 80.0})
	var out := 0
	var tried := 0
	for i in places.size():
		if i % parts != part:
			continue
		for how: String in ["run", "thrust", "hook"]:
			var p: Dictionary = places[i]
			var at: Vector3 = p.at
			if p.y == 0.0:
				var y := ground(at.x, at.z, 60.0)
				if y == -INF:
					note("there is no ground at the border", at)
					continue
				at.y = y + 0.1
			if not fits(at + Vector3.UP * 0.05):
				continue
			tried += 1
			if not await _push(at, p.way, how):
				out += 1
	result(out == 0 and tried > 20, "Nobody leaves the block", {"tried": tried, "got_out": out})
	await _throw()

func _push(at: Vector3, way: Vector3, how: String) -> bool:
	put(at, atan2(-way.x, -way.z))
	var e := Game.exo
	e.eye.pitch = asin(clampf(way.y, -1.0, 1.0))
	await ticks(4)
	bot.stick(Vector2(0, 1))
	if how == "hook":
		bot.press(&"grapple", 0.8)
	var far := 0.0
	for k in 72:
		if how == "thrust" and k % 14 == 0:
			bot.press(&"thrust")
		if k % 24 == 12:
			bot.press(&"jump", 0.2)
		await ticks(1)
		far = maxf(far, _past(e.global_position))
	bot.rest()
	if far > OUT_BY:
		note("the exo gets out through the border", at, "%s, %.1f m past it" % [how, far])
		return false
	return true

## Metres past the border, below 0 inside.
func _past(p: Vector3) -> float:
	return maxf(maxf(absf(p.x), absf(p.z)) - edge, p.y - top)

func _throw() -> void:
	var out := 0
	var tried := 0
	for speed: float in [15.0, 40.0, 80.0, 150.0]:
		for b: Variant in get_tree().get_nodes_in_group(&"loose"):
			if not is_instance_valid(b) or not b is RigidBody3D or b.mass < 300.0 or b.mass > 9000.0 or tried > 12 * (1 + [15.0, 40.0, 80.0, 150.0].find(speed)):
				continue
			if _size(b).length() > 20.0:           # it would start inside the field
				continue
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(tried % 4) / 4.0)
			var side := way.cross(Vector3.UP)
			b.global_transform = Transform3D(b.global_basis, way * (edge - 25.0) + Vector3.UP * 25.0 + side * (tried % 7 - 3) * 14.0)
			b.sleeping = false
			await ticks(1)
			b.linear_velocity = way * speed
			var far := -INF
			for k in 90:
				await ticks(1)
				if not is_instance_valid(b):
					break
				far = maxf(far, _past(b.to_global(b.center_of_mass)))
				if far > 4.0:
					break
			tried += 1
			if far > 4.0:
				out += 1
				note("a thrown thing leaves the block", way * edge, "%s of %.0f kg at %.0f m/s, %s m" % [path_of(b), b.mass, speed, _size(b).snappedf(0.1)])
	result(out == 0 and tried > 10, "Nothing thrown leaves the block", {"tried": tried, "got_out": out})

## How big its shapes are together, in its own axes.
func _size(b: RigidBody3D) -> Vector3:
	var box := AABB()
	for o in b.get_shape_owners():                 # many bodies here have shapes and no shape nodes
		for i in b.shape_owner_get_shape_count(o):
			var one: AABB = b.shape_owner_get_transform(o) * b.shape_owner_get_shape(o, i).get_debug_mesh().get_aabb()
			box = one if box.size == Vector3.ZERO else box.merge(one)
	return box.size
