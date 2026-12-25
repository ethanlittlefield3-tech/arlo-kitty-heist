class_name LandlordPath
extends RefCounted
## Where the Landlord can walk: a coarse map of the block with the cost of every place. Streets
## are cheap, close to a wall costs more, and through something that stands costs so much that it
## only does it when there is no way round (a thin viaduct it does walk through).

const CELL := 4.0
const HALF := 27               ## cells from the middle: 108 m
const A_TICK := 140            ## places looked at in one tick
const ROWS := 3                ## rows weighed in one tick
const LOW := 2.0
const HIGH := 12.5

var ready := false
var blocked: PackedByteArray
var _grid := AStarGrid2D.new()
var _next := 0
var _shape := BoxShape3D.new()
var _n := HALF * 2 + 1
var _redo: Array[Vector2i] = []
var _rows: Array[Vector3i] = []  ## what still has to be weighed: y, first x, last x, as places in `blocked`
var _row_of := {}                 ## the same, by row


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
	if not _rows.is_empty():
		_weigh_some()
		return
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


## Notes that an area has to be weighed again. The old weights hold until then.
func _weigh(area: Rect2i) -> void:
	area = area.intersection(_grid.region)
	var x0 := area.position.x + HALF
	var x1 := area.end.x + HALF - 1
	for y in range(area.position.y + HALF, area.end.y + HALF):
		if _row_of.has(y):
			var at: int = _row_of[y]
			_rows[at] = Vector3i(y, mini(_rows[at].y, x0), maxi(_rows[at].z, x1))
		else:
			_row_of[y] = _rows.size()
			_rows.append(Vector3i(y, x0, x1))


## A few rows of it. All of it in one tick was a hitch of 30 ms.
func _weigh_some() -> void:
	for k in mini(ROWS, _rows.size()):
		var row: Vector3i = _rows.pop_back()
		_row_of.erase(row.x)
		_weigh_row(row.x, row.y, row.z)
	if _rows.is_empty():
		ready = true


func _weigh_row(y: int, x0: int, x1: int) -> void:
	var b := blocked
	var n := _n
	for x in range(x0, x1 + 1):
		var w := 1.0
		if b[y * n + x]:
			w = 14.0
		else:
			# Its feet stand 7 m from its middle.
			for yy in range(y - 2, y + 3):
				if yy < 0 or yy >= n:
					w = maxf(w, 5.0 if absi(yy - y) < 2 else 2.2)
					continue
				var o := yy * n
				var close := absi(yy - y) < 2
				for xx in range(x - 2, x + 3):
					if xx < 0 or xx >= n or b[o + xx]:
						if close and absi(xx - x) < 2:
							w = 5.0
							break
						w = maxf(w, 2.2)
				if w == 5.0:
					break
		_grid.set_point_weight_scale(Vector2i(x - HALF, y - HALF), w)
