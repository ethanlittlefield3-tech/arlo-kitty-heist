class_name DriveMap
extends Node
## Where a vehicle can drive: one map of the block for all of them. It looks the block over a few
## places a tick, and looks again where a wall fell or a new one stands. What only breaks off under
## a wheel (a lamp, a fence) does not count.

const CELL := 3.0
const HALF := 38               ## Cells from the middle: 114 m.
const RIM := 36                ## Further out nobody drives: at 118 m stands the force field.
const A_TICK := 150            ## Places looked at in one tick.
const LOW := 0.75
const HIGH := 4.4

enum {OPEN, NEAR, SHUT}        ## Nothing there; a wall right beside it; a wall.

var ready_ := false
var state := PackedByteArray()

var _grid := AStarGrid2D.new()
var _n := HALF * 2 + 1
var _next := 0
var _redo: Array[Vector2i] = []
var _shunned := {}             # places somebody got stuck at, and until when they are gone round
var _box := BoxShape3D.new()
var _ask := PhysicsShapeQueryParameters3D.new()


## The one map of this world. Made when somebody first asks for it.
static func of(who: Node) -> DriveMap:
	var m := who.get_tree().get_first_node_in_group(&"drive_map") as DriveMap
	if m == null or m.is_queued_for_deletion():
		m = DriveMap.new()
		m.name = &"DriveMap"
		m.add_to_group(&"drive_map")
		Game.home().add_child(m)
	return m


func _init() -> void:
	state.resize(_n * _n)
	_box.size = Vector3(CELL, HIGH - LOW, CELL)
	_ask.shape = _box
	_ask.collision_mask = Layers.WORLD
	_grid.region = Rect2i(-HALF, -HALF, _n, _n)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


func _ready() -> void:
	Wreck.changed.connect(changed)


func _physics_process(_dt: float) -> void:
	if ready_ and Engine.get_physics_frames() % 60 == 0:
		if Engine.get_physics_frames() % 180 == 0:
			_mind_fuel()
		_forgive()
	if ready_ and _redo.is_empty():
		return
	var world := (get_parent() as Node3D).get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	for k in A_TICK:
		if not ready_:
			if _next >= _n * _n:
				_first_costs()
				return
			var c := Vector2i(_next % _n - HALF, _next / _n - HALF)
			state[_next] = SHUT if _is_shut(space, c) else OPEN
			_next += 1
		else:
			if _redo.is_empty():
				return
			var c: Vector2i = _redo.pop_back()
			var now := SHUT if _is_shut(space, c) else OPEN
			if (state[_i(c)] == SHUT) != (now == SHUT):
				state[_i(c)] = now
				for y in range(c.y - 1, c.y + 2):
					for x in range(c.x - 1, c.x + 2):
						_cost(Vector2i(x, y))


func _is_shut(space: PhysicsDirectSpaceState3D, c: Vector2i) -> bool:
	if maxi(absi(c.x), absi(c.y)) > RIM:
		return true
	_ask.transform.origin = Vector3(c.x * CELL, (LOW + HIGH) * 0.5, c.y * CELL)
	for r in space.intersect_shape(_ask, 4):
		var b := r.collider as BreakBody
		if b == null or b.house == null or int(r.shape) >= b.el.size():
			return true
		var role: int = b.house.role[b.el[r.shape] >> 6]
		if role != Breakable.PROP and role != Breakable.TRIM and role != Breakable.GLASS:
			return true
	return false


func _first_costs() -> void:
	ready_ = true
	for y in range(-HALF, HALF + 1):
		for x in range(-HALF, HALF + 1):
			_cost(Vector2i(x, y))


## A place right beside a wall costs more, and one further off a little: it drives in the middle of
## the street when there is room.
func _cost(c: Vector2i) -> void:
	if not _grid.is_in_boundsv(c):
		return
	var i := _i(c)
	if state[i] == SHUT:
		_grid.set_point_solid(c, true)
		return
	_grid.set_point_solid(c, false)
	var beside := false
	for y in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			if absi(x) > HALF or absi(y) > HALF or state[_i(Vector2i(x, y))] == SHUT:
				beside = true
	state[i] = NEAR if beside else OPEN
	_grid.set_point_weight_scale(c, 25.0 if _shunned.has(c) else 5.0 if beside else 1.0)


func _forgive() -> void:
	var now := Time.get_ticks_msec()
	for c: Vector2i in _shunned.keys():
		if _shunned[c] < now:
			_shunned.erase(c)
			_cost(c)


## No driver goes over a drum of fuel when there is room beside it.
func _mind_fuel() -> void:
	for b in Wreck.others:
		var t := b as CityThing
		if t and t.bang > 0.0 and t.is_inside_tree():
			shun(t.global_position, 4.0)


# ------------------------------------------------------------ to ask


## Something fell, broke or was built there: look again.
func changed(area: AABB) -> void:
	if not ready_ or _redo.size() > 900:
		return
	var a := cell(area.position)
	var b := cell(area.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			_redo.append(Vector2i(x, y))


## Somebody got stuck there on something this map does not know: for a while there is a better way.
func shun(at: Vector3, seconds := 12.0) -> void:
	if not ready_:
		return
	var c := cell(at)
	for y in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			if absi(x) <= HALF and absi(y) <= HALF:
				_shunned[Vector2i(x, y)] = Time.get_ticks_msec() + int(seconds * 1000.0)
				_cost(Vector2i(x, y))


## The way between two places, as points on the street. One point when nobody knows the block yet.
func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not ready_:
		out.append(to)
		return out
	for p in _grid.get_point_path(_free_near(cell(from)), _free_near(cell(to)), true):
		out.append(Vector3(p.x, from.y, p.y))
	return out


func cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / CELL), -HALF, HALF), clampi(roundi(p.z / CELL), -HALF, HALF))


func is_open(p: Vector3) -> bool:
	return not ready_ or state[_i(cell(p))] == OPEN


func is_shut(p: Vector3) -> bool:
	return ready_ and state[_i(cell(p))] == SHUT


## Nothing stands between two places, nor right beside the line.
func clear(a: Vector3, b: Vector3, tight := false) -> bool:
	if not ready_:
		return true
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var n := ceili(d.length() / (CELL * 0.6))
	for i in range(1, n + 1):
		var c := cell(a + d * (float(i) / n))
		var s := state[_i(c)]
		if s == SHUT or (s == NEAR and not tight and i < n) or _shunned.has(c):
			return false
	return true


## The open place nearest to the one asked for.
func _free_near(c: Vector2i) -> Vector2i:
	if state[_i(c)] != SHUT:
		return c
	for r in range(1, 9):
		var best := c
		var near := INF
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) != r or absi(x) > HALF or absi(y) > HALF:
					continue
				if state[_i(Vector2i(x, y))] != SHUT:
					var d := Vector2(x - c.x, y - c.y).length_squared()
					if d < near:
						near = d
						best = Vector2i(x, y)
		if near < INF:
			return best
	return c


func _i(c: Vector2i) -> int:
	return (c.y + HALF) * _n + c.x + HALF
