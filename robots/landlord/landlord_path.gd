class_name LandlordPath
extends RefCounted
## Where the Landlord can walk: a coarse map of the block with the cost of every place. Streets
## are cheap, close to a wall costs more, and through something that stands costs so much that it
## only does it when there is no way round (a thin viaduct it does walk through).

const CELL := 4.0
const HALF := 27               ## cells from the middle: 108 m
const A_TICK := 140            ## places looked at in one tick
const LOW := 2.0
const HIGH := 12.5

var ready := false
var blocked: PackedByteArray
var _grid := AStarGrid2D.new()
var _next := 0
var _shape := BoxShape3D.new()
var _n := HALF * 2 + 1
var _redo: Array[Vector2i] = []


func _init() -> void:
	blocked.resize(_n * _n)
	_shape.size = Vector3(CELL, HIGH - LOW, CELL)
	_grid.region = Rect2i(-HALF, -HALF, _n, _n)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


## Looks at a few places more. Call every tick; cheap once the map is done.
func look(world: World3D) -> void:
	if ready and _redo.is_empty():
		return
	var space := world.direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.collision_mask = Layers.WORLD
	var n := A_TICK
	while n > 0:
		n -= 1
		var c: Vector2i
		if not ready:
			if _next >= _n * _n:
				ready = true
				_weigh(_grid.region)
				return
			c = Vector2i(_next % _n - HALF, _next / _n - HALF)
			_next += 1
		else:
			if _redo.is_empty():
				return
			c = _redo.pop_back()
		q.transform = Transform3D(Basis.IDENTITY, Vector3(c.x * CELL, (LOW + HIGH) * 0.5, c.y * CELL))
		var is_blocked := int(not space.intersect_shape(q, 1).is_empty())
		var i := _i(c)
		if blocked[i] != is_blocked:
			blocked[i] = is_blocked
			if ready:
				_weigh(Rect2i(c - Vector2i(3, 3), Vector2i(7, 7)))


## Something fell or broke there: look again.
func changed(area: AABB) -> void:
	if not ready or _redo.size() > 600:
		return
	var a := cell(area.position)
	var b := cell(area.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			_redo.append(Vector2i(x, y))


func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not ready:
		out.append(to)
		return out
	for p in _grid.get_point_path(cell(from), cell(to), true):
		out.append(Vector3(p.x, 0.0, p.y))
	return out


func cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / CELL), -HALF, HALF), clampi(roundi(p.z / CELL), -HALF, HALF))


func is_open(p: Vector3) -> bool:
	return blocked[_i(cell(p))] == 0


func _i(c: Vector2i) -> int:
	return (c.y + HALF) * _n + c.x + HALF


func _weigh(area: Rect2i) -> void:
	area = area.intersection(_grid.region)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var w := 1.0
			if blocked[_i(Vector2i(x, y))]:
				w = 14.0
			else:
				# Its feet stand 7 m from its middle.
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var c := Vector2i(x + dx, y + dy)
						if not _grid.region.has_point(c) or blocked[_i(c)]:
							w = maxf(w, 5.0 if maxi(absi(dx), absi(dy)) < 2 else 2.2)
			_grid.set_point_weight_scale(Vector2i(x, y), w)
