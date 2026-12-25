class_name AirCable
extends MeshInstance3D
## A steel cable that does not stretch, between two bodies or a body and a fixed place. It only
## pulls. When the corner of a building is in the way it bends round it, so a chain can snag on
## a pole and whip about it. `heat` 0..1 makes it a glowing wire.
##
##   var c := AirCable.link(kite_a, kite_b, 6.0, Vector3(0, 0, 0.9), Vector3(0, 0, -0.9))
##   c.cut()
##
## All cables are solved together, late in the tick, by one hidden node (`Solver`): a few rounds
## of impulses over plain arrays, then one push for each body. So it does not matter who pulls on
## which end: another cable, a hook, the puck or a falling floor.
##
## A body with the meta `rope_mass` counts as that heavy here: something strong moves it (the
## grapple), and what hangs on it has to come along.

signal snapped(cable: AirCable)

const MOST_BENDS := 2
const SIDES := 6
const RINGS := 26

var a: RigidBody3D
## Null when that end is fixed: then `b_at` is a place in the world.
var b: RigidBody3D
var a_at := Vector3.ZERO  ## where it is tied, in the body's own space
var b_at := Vector3.ZERO
var length := 6.0
## Newtons, smoothed over about a tenth of a second.
var tension := 0.0
## Pulled harder than this (smoothed) it snaps.
var snap_force := INF
## False: goes straight through walls (cheaper: no rays).
var wraps := true
var heat := 0.0
## 0..1: it hums (a Resonator). Dies away by itself.
var ring := 0.0
var thick := 0.03
## Places in the world it is bent round, from a to b.
var bends := PackedVector3Array()
## Bodies it lies against rather than bends round.
var ignore: Array[RID] = []

var _ia := -1
var _ib := -1
var _na := Vector3.ZERO
var _nb := Vector3.ZERO
var _ta := Vector3.ZERO  # r x n
var _tb := Vector3.ZERO
var _wa := Vector3.ZERO  # inverse inertia * (r x n)
var _wb := Vector3.ZERO
var _k := 0.0
var _bias := 0.0
var _j := 0.0  # impulse of this tick (0 or less)
var _live := false
var _drawn_heat := -1.0
var _drawn_ring := 0.0
var _cut := false
var _clear := {}  # the last place each stretch had nothing in its way
var _floor := -1.0e6  # what lies under its middle: it does not hang through the street
var _drawn_floor := -1.0e6

static var _tube: ArrayMesh
static var _paint: ShaderMaterial
static var _solver: Solver


static func link(from: RigidBody3D, to: RigidBody3D, long: float, from_at := Vector3.ZERO, to_at := Vector3.ZERO) -> AirCable:
	var c := AirCable.new()
	c.a = from
	c.b = to
	c.length = long
	c.a_at = from_at
	c.b_at = to_at
	from.get_parent().add_child(c)
	return c


## Lets go for good.
func cut() -> void:
	if _cut:
		return
	_cut = true
	if is_instance_valid(_solver):
		_solver.drop(self)
	queue_free()


func snap_now() -> void:
	if not _cut:
		snapped.emit(self)
		cut()


func end_a() -> Vector3:
	return a.global_transform * a_at if is_instance_valid(a) else a_at


func end_b() -> Vector3:
	return b.global_transform * b_at if is_instance_valid(b) else b_at


## The whole way it runs: end a, the bends, end b.
func path() -> PackedVector3Array:
	var p := PackedVector3Array([end_a()])
	p.append_array(bends)
	p.append(end_b())
	return p


## How long the way between the ends is now, round the corners.
func span() -> float:
	var p := path()
	var d := 0.0
	for i in p.size() - 1:
		d += p[i].distance_to(p[i + 1])
	return d


## Closest approach to the line piece `c`-`d`: {distance, at (on the cable), dir (along it)}.
func closest(c: Vector3, d: Vector3) -> Dictionary:
	var best := {distance = INF, at = Vector3.ZERO, dir = Vector3.FORWARD}
	var p := path()
	var sag := _sag()
	for i in p.size() - 1:
		var q := Geometry3D.get_closest_points_between_segments(p[i], p[i + 1], c, d)
		var len := p[i].distance_to(p[i + 1])
		if len > 0.01 and sag > 0.05:
			var s := p[i].distance_to(q[0]) / len
			q[0].y = maxf(q[0].y - sag * 4.0 * s * (1.0 - s), minf(_floor, q[0].y))
			q[1] = Geometry3D.get_closest_point_to_segment(q[0], c, d)
		var away := q[0].distance_to(q[1])
		if away < best.distance:
			best = {distance = away, at = q[0], dir = (p[i + 1] - p[i]).normalized()}
	return best


func _sag() -> float:
	var d := span()
	var spare := maxf(length - d, 0.0)
	return minf(sqrt(0.375 * maxf(d, 0.2) * spare), spare * 0.55)


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	mesh = _get_tube()
	material_override = _get_paint()
	global_transform = Transform3D.IDENTITY
	set_instance_shader_parameter(&"thick", thick)
	if not is_instance_valid(_solver):
		_solver = Solver.new()
		_solver.name = &"AirCables"
		get_tree().root.add_child.call_deferred(_solver)
	_solver.add(self)


func _exit_tree() -> void:
	if is_instance_valid(_solver):
		_solver.drop(self)


## Drawn between the bodies as they are drawn, not as they are simulated.
func _process(dt: float) -> void:
	if not is_instance_valid(a) or (b != null and not is_instance_valid(b)):
		return
	var pa := a.get_global_transform_interpolated() * a_at if a.is_inside_tree() else end_a()
	var pb := b_at
	if b:
		pb = b.get_global_transform_interpolated() * b_at if b.is_inside_tree() else end_b()
	var p1 := pb
	var p2 := pb
	var n := bends.size()
	if n > 0:
		p1 = bends[0]
	if n > 1:
		p2 = bends[1]
	var d0 := pa.distance_to(p1)
	var d1 := p1.distance_to(p2)
	var d2 := p2.distance_to(pb)
	var all := maxf(d0 + d1 + d2, 0.05)
	var spare := maxf(length - all, 0.0)
	var sag := minf(sqrt(0.375 * all * spare), spare * 0.55)
	var mid := (pa + pb) * 0.5
	global_position = mid
	custom_aabb = AABB(Vector3.ONE * -(length * 0.6 + 1.0), Vector3.ONE * (length * 1.2 + 2.0))
	set_instance_shader_parameter(&"p0", pa)
	set_instance_shader_parameter(&"p1", p1)
	set_instance_shader_parameter(&"p2", p2)
	set_instance_shader_parameter(&"p3", pb)
	set_instance_shader_parameter(&"bend", Vector4(d0 / all, (d0 + d1) / all, all, sag))
	if absf(heat - _drawn_heat) > 0.004:
		_drawn_heat = heat
		set_instance_shader_parameter(&"heat", heat)
	ring = maxf(ring - dt * 1.4, 0.0)
	if absf(ring - _drawn_ring) > 0.01 or (ring == 0.0 and _drawn_ring > 0.0):
		_drawn_ring = ring
		set_instance_shader_parameter(&"ring", ring)
	if absf(_floor - _drawn_floor) > 0.02:
		_drawn_floor = _floor
		set_instance_shader_parameter(&"low", _floor + thick)


static func _get_paint() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = load("res://robots/air/air_cable.gdshader")
	return _paint


## One straight tube along z from 0 to 1, bent by the shader.
static func _get_tube() -> ArrayMesh:
	if _tube:
		return _tube
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in RINGS:
		for s in SIDES:
			var w := TAU * s / SIDES
			var out := Vector3(cos(w), sin(w), 0.0)
			v.append(out + Vector3(0, 0, float(r) / (RINGS - 1)))
			n.append(out)
	for r in RINGS - 1:
		for s in SIDES:
			var i := r * SIDES + s
			var j := r * SIDES + (s + 1) % SIDES
			idx.append_array([i, j, i + SIDES, j, j + SIDES, i + SIDES])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	_tube = ArrayMesh.new()
	_tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _tube


## The ground under its middle, if it hangs low enough to touch it.
func _look_down(space: PhysicsDirectSpaceState3D) -> void:
	_floor = -1.0e6
	var sag := _sag()
	if sag < 0.1 or not bends.is_empty():
		return
	var pa := end_a()
	var pb := end_b()
	var top := (pa + pb) * 0.5
	top.y = maxf(pa.y, pb.y) + 0.2
	var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (0.4 + absf(pa.y - pb.y) * 0.5 + sag + 0.4), Layers.WORLD)
	var hit := space.intersect_ray(q)
	if hit:
		_floor = hit.position.y


## Looks for a corner in the way, and for corners it no longer lies on. One or two rays.
func _look_for_corners(space: PhysicsDirectSpaceState3D, turn: int) -> void:
	var p := path()
	# A bend it can be pulled straight from is no bend.
	if bends.size() > 0:
		var i := turn % bends.size()
		if not _ray(space, p[i], p[i + 2]):
			bends.remove_at(i)
			return
	if bends.size() >= MOST_BENDS:
		return
	var k := turn % (p.size() - 1)
	var from := p[k]
	var to := p[k + 1]
	var one := _ray(space, from, to)
	if one.is_empty():
		_clear[k] = [from, to]
		return
	var two := _ray(space, to, from)
	if two.is_empty():
		return
	var n1: Vector3 = one.normal
	var n2: Vector3 = two.normal
	if n1.dot(n2) > 0.92:
		return  # it only dips into one flat wall or the street
	var at: Vector3
	if n1.dot(n2) < -0.92:
		at = _side_of(space, from, to, one, two, k)
	else:
		at = _corner(from, to, one, two)
	if not at.is_finite():
		return
	# Far off its line: that is a wall which came down across it, not one it was pulled against.
	if span() + from.distance_to(at) + at.distance_to(to) - from.distance_to(to) > length * 1.25:
		return
	bends.insert(k, at)
	_clear.clear()


## Where the two walls it went through meet, at the place nearest to the cable.
static func _corner(from: Vector3, to: Vector3, one: Dictionary, two: Dictionary) -> Vector3:
	var n1: Vector3 = one.normal
	var n2: Vector3 = two.normal
	var edge := n1.cross(n2)
	var d1 := n1.dot(one.position)
	var d2 := n2.dot(two.position)
	var on := (n2.cross(edge) * d1 + edge.cross(n1) * d2) / edge.length_squared()
	edge = edge.normalized()
	var q := Geometry3D.get_closest_points_between_segments(from, to, on - edge * 400.0, on + edge * 400.0)
	return q[1] + (n1 + n2).normalized() * 0.09


## A pole or a thin wall: round the side it came from.
func _side_of(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, one: Dictionary, two: Dictionary, k: int) -> Vector3:
	if not _clear.has(k):
		return Vector3.INF
	var mid: Vector3 = (one.position + two.position) * 0.5
	var was := Geometry3D.get_closest_point_to_segment(mid, _clear[k][0], _clear[k][1])
	var way := (to - from).normalized()
	var side := was - mid
	side -= way * side.dot(way)
	if side.length() < 0.02:
		return Vector3.INF
	side = side.normalized()
	var q := PhysicsRayQueryParameters3D.create(mid + side * 6.0, mid, Layers.WORLD, ignore)
	var hit := space.intersect_ray(q)
	return hit.position + side * 0.09 if hit else Vector3.INF


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var way := to - from
	var len := way.length()
	if len < 0.5:
		return {}
	way /= len
	var q := PhysicsRayQueryParameters3D.create(from + way * 0.12, to - way * 0.12, Layers.WORLD, ignore)
	q.hit_from_inside = false
	return space.intersect_ray(q)


## Solves every cable in the world, once a tick, after everybody has pushed.
class Solver extends Node:
	const ROUNDS := 8
	const SOFT := 0.35  ## share of the error put right each tick
	const CATCH_UP := 9.0  ## m/s at most, for putting it right

	var cables: Array[AirCable] = []
	## Microseconds the last tick took, for the speed test.
	var cost := 0.0

	var _bodies: Array[RigidBody3D] = []
	var _state: Array[PhysicsDirectBodyState3D] = []
	var _v := PackedVector3Array()
	var _w := PackedVector3Array()
	var _m := PackedFloat32Array()  # one over its mass
	var _s := PackedFloat32Array()  # share of a push that reaches it
	var _jv := PackedVector3Array()
	var _jw := PackedVector3Array()
	var _dirty := true
	var _tick := 0

	func _init() -> void:
		process_physics_priority = 900

	func add(c: AirCable) -> void:
		if not cables.has(c):
			cables.append(c)
		_dirty = true

	func drop(c: AirCable) -> void:
		cables.erase(c)
		_dirty = true

	func _index(body: RigidBody3D) -> int:
		if body == null:
			return -1
		var i := _bodies.find(body)
		if i < 0:
			i = _bodies.size()
			_bodies.append(body)
			_state.append(PhysicsServer3D.body_get_direct_state(body.get_rid()))
		return i

	func _gather() -> void:
		_dirty = false
		_bodies.clear()
		_state.clear()
		for i in range(cables.size() - 1, -1, -1):
			var c := cables[i]
			if not is_instance_valid(c.a) or (c._ib != -1 and not is_instance_valid(c.b)):
				cables.remove_at(i)
				c.cut()
				_dirty = false
				continue
		for c in cables:
			c._ia = _index(c.a)
			c._ib = _index(c.b)
		var n := _bodies.size()
		_v.resize(n)
		_w.resize(n)
		_m.resize(n)
		_s.resize(n)
		_jv.resize(n)
		_jw.resize(n)

	func _physics_process(dt: float) -> void:
		if cables.is_empty():
			return
		var t0 := Time.get_ticks_usec()
		_tick += 1
		for body in _bodies:
			if not is_instance_valid(body) or not body.is_inside_tree():
				_dirty = true
				break
		if _dirty:
			_gather()
		var n := _bodies.size()
		for i in n:
			var body := _bodies[i]
			var st := _state[i]
			if st == null:
				st = PhysicsServer3D.body_get_direct_state(body.get_rid())
				_state[i] = st
			_jv[i] = Vector3.ZERO
			_jw[i] = Vector3.ZERO
			if body.freeze or st == null:
				_m[i] = 0.0
				_v[i] = Vector3.ZERO
				_w[i] = Vector3.ZERO
				continue
			_v[i] = st.linear_velocity
			_w[i] = st.angular_velocity
			# A piece a servo holds is as heavy as the robot it belongs to.
			var p := body as RobotPart
			_s[i] = 1.0
			if p and not p.loose and p.hold == RobotPart.Hold.SERVO and p.robot:
				_m[i] = 1.0 / p.robot.mass_total
			elif body.has_meta(&"rope_mass"):
				_m[i] = 1.0 / float(body.get_meta(&"rope_mass"))
				_s[i] = _m[i] * body.mass
			else:
				_m[i] = 1.0 / body.mass
		var live: Array[AirCable] = []
		var space := get_viewport().find_world_3d().direct_space_state
		var k := 0
		for c in cables:
			k += 1
			if c.wraps and (_tick + k) % 3 == 0:
				c._look_for_corners(space, (_tick + k) / 3)
			if (_tick + k * 2) % 12 == 0:
				c._look_down(space)
			_prepare(c, dt)
			if c._live:
				live.append(c)
			else:
				c._j = 0.0
		for r in ROUNDS:
			for c in live:
				var ia := c._ia
				var ib := c._ib
				var rate := c._na.dot(_v[ia]) + c._ta.dot(_w[ia]) + c._bias
				if ib >= 0:
					rate += c._nb.dot(_v[ib]) + c._tb.dot(_w[ib])
				var was := c._j
				c._j = minf(was - rate * c._k, 0.0)
				var d := c._j - was
				if d == 0.0:
					continue
				_v[ia] += c._na * (d * _m[ia])
				_w[ia] += c._wa * d
				if ib >= 0:
					_v[ib] += c._nb * (d * _m[ib])
					_w[ib] += c._wb * d
		for c in cables:
			var f := -c._j / dt
			c.tension += (f - c.tension) * 0.15
			if c._j < 0.0:
				_jv[c._ia] += c._na * c._j
				_jw[c._ia] += c._ta * c._j
				if c._ib >= 0:
					_jv[c._ib] += c._nb * c._j
					_jw[c._ib] += c._tb * c._j
		for i in n:
			if _m[i] > 0.0 and _jv[i].length_squared() > 0.01:
				var body := _bodies[i]
				if body.sleeping:
					body.sleeping = false
				body.apply_central_impulse(_jv[i] * _s[i])
				if _jw[i].length_squared() > 0.0001:
					body.apply_torque_impulse(_jw[i] * _s[i])
		for c: AirCable in cables.duplicate():
			if c.tension > c.snap_force:
				c.snap_now()
		cost = Time.get_ticks_usec() - t0

	## Directions, lever arms and the speed that would put the length right.
	func _prepare(c: AirCable, dt: float) -> void:
		var ia := c._ia
		var ib := c._ib
		var sa := _state[ia]
		var xa := sa.transform if sa else c.a.global_transform
		var pa := xa * c.a_at
		var pb := c.b_at
		var sb: PhysicsDirectBodyState3D = null
		var xb := Transform3D.IDENTITY
		if ib >= 0:
			sb = _state[ib]
			xb = sb.transform if sb else c.b.global_transform
			pb = xb * c.b_at
		var way := 0.0
		var nb := c.bends.size()
		var to_a := pa - (pb if nb == 0 else c.bends[0])
		var to_b := pb - (pa if nb == 0 else c.bends[nb - 1])
		var la := to_a.length()
		var lb := to_b.length()
		way = la if nb == 0 else la + lb
		if nb == 2:
			way += c.bends[0].distance_to(c.bends[1])
		var over := way - c.length
		c._live = false
		# Slack, and still slack after this tick at any speed a robot has.
		if over < -1.2 or la < 0.02 or lb < 0.02:
			return
		c._na = to_a / la
		c._nb = to_b / lb
		var k := _m[ia]
		if _m[ia] > 0.0:
			c._ta = (pa - xa * c.a.center_of_mass).cross(c._na)
			c._wa = sa.inverse_inertia_tensor * c._ta * _s[ia] if sa else Vector3.ZERO
			k += c._ta.dot(c._wa)
		else:
			c._ta = Vector3.ZERO
			c._wa = Vector3.ZERO
		if ib >= 0 and _m[ib] > 0.0:
			c._tb = (pb - xb * c.b.center_of_mass).cross(c._nb)
			c._wb = sb.inverse_inertia_tensor * c._tb * _s[ib] if sb else Vector3.ZERO
			k += _m[ib] + c._tb.dot(c._wb)
		else:
			c._tb = Vector3.ZERO
			c._wb = Vector3.ZERO
		if k <= 0.0:
			return
		c._k = 1.0 / k
		c._bias = over / dt if over < 0.0 else minf(over * SOFT / dt, CATCH_UP)
		# Ends that go round each other part by going straight on: that is known beforehand.
		var va := _v[ia]
		var vb := _v[ib] if ib >= 0 else Vector3.ZERO
		if nb == 0:
			va -= vb
			c._bias += (va.length_squared() - pow(va.dot(c._na), 2.0)) / la * dt * 0.5
		else:
			c._bias += ((va.length_squared() - pow(va.dot(c._na), 2.0)) / la + (vb.length_squared() - pow(vb.dot(c._nb), 2.0)) / lb) * dt * 0.5
		c._live = true
		# Start from most of what it took last time: the chain settles in fewer rounds.
		c._j *= 0.85
		if c._j < 0.0:
			_v[ia] += c._na * (c._j * _m[ia])
			_w[ia] += c._wa * c._j
			if ib >= 0:
				_v[ib] += c._nb * (c._j * _m[ib])
				_w[ib] += c._wb * c._j
