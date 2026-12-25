class_name SquareHole
extends Node3D
## The hole the Landlord comes out of: the paving of Foundry Square breaks into slabs that bulge,
## are thrown out or ride up on the roof and slide off it. Each is torn out with the ground under it:
## paving on top, a broken bed of concrete, a clod of earth. Where every slab is at a moment follows
## from the time alone, so a skipped scene has the same slabs lying about. Afterwards some of them
## are heavy loose things to throw.

const TOP := 0.12              ## The paving's height.
const BED := 0.34              ## How thick the concrete under it is.
const MID := 0.30              ## A slab turns round a point this far under its paving.
const WIDE := 8.6              ## The hole's radius.
const FALL := 14.0
const LOOSE := 7               ## This many become things to throw.

class Slab:
	var node: MeshInstance3D
	var at := Vector3.ZERO     ## its middle before it breaks
	var r := 0.0
	var size := 1.0
	var go := 1.0              ## when it lets go of the ground
	var rides := false         ## up on the roof first
	var from := Vector3.ZERO
	var v := Vector3.ZERO
	var t := 1.0               ## how long it flies
	var axis := Vector3.RIGHT
	var spin := 0.0
	var tilt := Basis.IDENTITY
	var end := Vector3.ZERO
	var deep := 1.0            ## from its paving to the tip of its clod
	var turned := false        ## it comes to lie on its back
	var loose := false         ## one to throw afterwards
	var hull: PackedVector3Array = []
	var down := false

var slabs: Array[Slab] = []
var _floor: MeshInstance3D
var _bits: MultiMeshInstance3D
var _bit_from: Array[Vector3] = []
var _bit_v: Array[Vector3] = []
var _bit_t: PackedFloat32Array = []
var _bit_turn: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
var _loose := 0
var _roof := Callable()        ## seconds -> how high the roof is over the paving

## `burst`: the second in which the roof comes through.
func make(center: Vector3, burst: float, roof: Callable) -> void:
	position = Vector3(center.x, 0, center.z)
	_roof = roof
	_rng.seed = 7
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_make_floor()
	_make_slabs(burst)
	_make_bits(burst)

## A dark pit painted on the ground: earth at the rim, nothing in the middle.
func _make_floor() -> void:
	var m := CityMesher.new()
	var y := TOP + 0.030
	var n := 40
	var rim: PackedVector2Array = []
	for i in n:
		rim.append(Vector2.from_angle(TAU * i / n) * WIDE * (1.0 + 0.10 * sin(i * 2.4) + _rng.randf_range(-0.07, 0.07)))
	for ring: Array in [[1.06, 0.84, Color(0.55, 0.49, 0.42), Color(0.24, 0.20, 0.17)], [0.84, 0.55, Color(0.24, 0.20, 0.17), Color(0.05, 0.042, 0.036)],
			[0.55, 0.0, Color(0.05, 0.042, 0.036), Color(0.012, 0.011, 0.010)]]:
		for i in n:
			var a := rim[i]
			var b := rim[(i + 1) % n]
			m.mat(&"dirt", ring[2])
			var q := m.vert(_flat(a * ring[0], y), Vector3.UP)
			m.vert(_flat(b * ring[0], y), Vector3.UP)
			m.mat(&"dirt", ring[3])
			m.vert(_flat(a * ring[1], y), Vector3.UP)
			m.vert(_flat(b * ring[1], y), Vector3.UP)
			m.b.i.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
	_floor = MeshInstance3D.new()
	_floor.mesh = m.mesh()
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.visible = false
	add_child(_floor)

static func _flat(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

func _make_slabs(burst: float) -> void:
	var rings: PackedFloat32Array = [0.0, 2.3, 4.5, 6.6, WIDE + 0.3]
	var parts: PackedInt32Array = [5, 8, 11, 14]
	# Every ring's corners are shared by both sides, so the slabs fit until they break.
	var corner := func(ring: int, a: float) -> Vector2:
		var wob := sin(a * 5.0 + ring * 1.7) * 0.30 + sin(a * 11.0 + ring) * 0.16
		return Vector2.from_angle(a) * (rings[ring] + (wob if ring > 0 else 0.0))
	for k in 4:
		for i in parts[k]:
			var a0 := TAU * i / parts[k] + sin(i * 3.1 + k) * 0.12
			var a1 := TAU * (i + 1) / parts[k] + sin(((i + 1) % parts[k]) * 3.1 + k) * 0.12
			var line: PackedVector2Array = []
			if k == 0:
				line.append(Vector2.ZERO)
			else:
				line.append(corner.call(k, a0))
				line.append(corner.call(k, (a0 + a1) * 0.5))
				line.append(corner.call(k, a1))
			line.append(corner.call(k + 1, a1))
			line.append(corner.call(k + 1, (a0 + a1) * 0.5))
			line.append(corner.call(k + 1, a0))
			_slab(line, k, burst)

## The mesh is made where the slab lies in the world, so its paving runs on from the ground's.
func _slab(line: PackedVector2Array, ring: int, burst: float) -> void:
	var s := Slab.new()
	var mid := Vector2.ZERO
	for p in line:
		mid += p
	mid /= line.size()
	var world := Vector2(position.x, position.z)
	var m := CityMesher.new()
	var shade := _rng.randf_range(0.90, 1.06)
	var pts: PackedVector2Array = []
	for p in line:
		var q := p + world
		pts.append(Vector2(q.x, -q.y))
	m.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
	m.mat(&"paving", Color(0.80, 0.82, 0.85) * shade)
	m.plate(pts, TOP + 0.012 - 0.09, TOP + 0.012, false)
	m.pop()
	s.size = maxf(line[0].distance_to(line[line.size() - 1]), 1.0)
	s.deep = clampf(s.size * _rng.randf_range(0.34, 0.50), 0.75, 1.5)
	_clod(m, line, mid, world, s)
	s.node = MeshInstance3D.new()
	s.node.mesh = m.mesh()
	s.node.position = -position
	s.node.set_instance_shader_parameter(&"own_space", 1.0)
	s.node.visible = false
	add_child(s.node)
	s.at = Vector3(mid.x, TOP - MID, mid.y)
	s.r = mid.length()
	var out := s.at
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
	out = out.rotated(Vector3.UP, _rng.randf_range(-0.3, 0.3))
	s.rides = ring == 0 or (ring == 1 and _rng.randf() < 0.6)
	if s.rides:
		# Slides off as the house jerks up for the second and the third time.
		s.go = burst + _rng.randf_range(0.8, 1.9)
		s.from = Vector3(s.at.x * 1.0, 0, s.at.z * 1.0) + out * 2.6
		s.from.y = maxf(float(_roof.call(s.go)), 0.0) + 0.4
		s.v = out * _rng.randf_range(4.2, 6.2) + Vector3.UP * _rng.randf_range(1.5, 3.5)
	else:
		s.go = burst - 0.10 + s.r * 0.035 + _rng.randf_range(-0.05, 0.10)
		s.from = s.at + Vector3.UP * _swell(s.r, s.go, burst)
		s.v = out * _rng.randf_range(2.4, 5.4) * (1.2 if ring < 3 else 0.55) + Vector3.UP * _rng.randf_range(5.5, 9.5) * (1.0 if ring < 3 else 0.55)
	s.axis = out.cross(Vector3.UP).normalized() * -1.0
	s.tilt = Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.05, 0.34)) * Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	s.turned = ring < 3 and _rng.randf() < 0.42
	s.spin = TAU * (0.0 if ring == 3 else (1.0 if _rng.randf() < 0.7 else 2.0)) - (PI if s.turned else 0.0)
	# How far its lowest corner hangs under its middle, once it lies there.
	var lies := Basis(s.axis, s.spin) * s.tilt
	var hangs := 0.0
	for p in s.hull:
		hangs = maxf(hangs, -(lies * (p - position - s.at)).y)
	_fly(s, TOP + hangs * _rng.randf_range(0.6, 0.85))        # most have sunk in a little
	if _loose < LOOSE and ring in [1, 2] and Vector2(s.end.x, s.end.z).length() > WIDE + 1.2:
		_loose += 1
		s.loose = true
		_fly(s, TOP + hangs + 0.02)
	slabs.append(s)

## Where it comes down, and when: with its middle at the height `low`.
func _fly(s: Slab, low: float) -> void:
	s.t = (s.v.y + sqrt(s.v.y * s.v.y + 2.0 * FALL * maxf(s.from.y - low, 0.0))) / FALL
	s.end = s.from + s.v * s.t
	s.end.y = low
	# Nothing ends under the feet or in the pit.
	var flat := Vector2(s.end.x, s.end.z)
	if flat.length() < WIDE + 0.6:
		flat = flat.normalized() * _rng.randf_range(WIDE + 0.4, WIDE + 2.6)
		s.end.x = flat.x
		s.end.z = flat.y
		s.v.x = (s.end.x - s.from.x) / s.t
		s.v.z = (s.end.z - s.from.z) / s.t

## What hangs under the paving: a bed of concrete with a broken edge, and under it earth that gets
## narrower and ends in a blunt, crooked tip.
func _clod(m: CityMesher, line: PackedVector2Array, mid: Vector2, world: Vector2, s: Slab) -> void:
	var deep := s.deep
	var edge: PackedVector2Array = []
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var n := maxi(roundi(a.distance_to(b) / 0.8), 1)
		for k in n:
			edge.append(a.lerp(b, float(k) / n) - mid)
	var lean := Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3))
	var ring := func(depth: float, share: float, rough: float) -> PackedVector3Array:
		var out: PackedVector3Array = []
		for e in edge:
			var q := e * share * (1.0 + _rng.randf_range(-rough, rough)) + lean * depth
			out.append(Vector3(q.x + mid.x + world.x, TOP - depth + _rng.randf_range(-rough, rough) * 0.5, q.y + mid.y + world.y))
		return out
	var rings: Array[PackedVector3Array] = [ring.call(0.07, 0.995, 0.0), ring.call(BED * 0.55, 0.97, 0.05), ring.call(BED, 0.90, 0.07),
			ring.call(lerpf(BED, deep, 0.45), 0.74, 0.12), ring.call(lerpf(BED, deep, 0.85), 0.42, 0.18)]
	var tip := Vector3(mid.x + world.x + lean.x * deep, TOP - deep, mid.y + world.y + lean.y * deep)
	var heart := Vector3(mid.x + world.x, TOP - deep * 0.3, mid.y + world.y)
	for r in rings.size() - 1:
		m.mat(&"rubble" if r < 2 else &"dirt", Color(0.80, 0.76, 0.70) if r < 2 else Color(0.40, 0.38, 0.36) * (1.0 if r == 2 else 0.8))
		for i in edge.size():
			var j := (i + 1) % edge.size()
			_face(m, rings[r][i], rings[r][j], rings[r + 1][i], heart)
			_face(m, rings[r][j], rings[r + 1][j], rings[r + 1][i], heart)
	for i in edge.size():
		_face(m, rings[-1][i], rings[-1][(i + 1) % edge.size()], tip, heart)
	for p in rings[0]:
		s.hull.append(Vector3(p.x, TOP, p.z))
	s.hull.append_array(rings[3])
	s.hull.append(tip)

## A face that looks away from `heart`.
static func _face(m: CityMesher, a: Vector3, b: Vector3, c: Vector3, heart: Vector3) -> void:
	if (b - a).cross(c - a).dot(a - heart) < 0.0:
		m.tri(a, b, c)
	else:
		m.tri(a, c, b)

func _make_bits(burst: float) -> void:
	var m := CityMesher.new()
	m.mat(&"rubble", Color(0.80, 0.75, 0.68))
	m.box(Vector3.ZERO, Vector3(0.62, 0.40, 0.50), 0.10)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m.mesh()
	mm.instance_count = 110
	_bits = MultiMeshInstance3D.new()
	_bits.multimesh = mm
	_bits.custom_aabb = AABB(Vector3(-24, -1, -24), Vector3(48, 30, 48))
	_bits.visible = false
	add_child(_bits)
	for i in mm.instance_count:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.0, WIDE)
		_bit_from.append(Vector3(cos(a) * r, TOP, sin(a) * r))
		_bit_v.append(Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.5, 7.5) + Vector3.UP * _rng.randf_range(4.0, 12.0))
		_bit_t.append(burst + _rng.randf_range(-0.1, 1.9) * (0.4 + 0.6 * _rng.randf()))
		_bit_turn.append(Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-6, 6), _rng.randf_range(0.45, 1.5)))

## How far the paving has bulged at `r` metres from the middle.
static func _swell(r: float, t: float, burst: float) -> float:
	var k := clampf((t - 0.15) / (burst - 0.15), 0.0, 1.0)
	return 1.25 * exp(-r * r / 22.0) * (0.35 * k + 0.65 * k * k * k)

## Everything as it is `t` seconds into the scene. `landed` is called with (place, kg, speed).
func at_time(t: float, burst: float, landed := Callable()) -> void:
	if t < 0.1:
		return
	_floor.visible = t > burst - 0.12
	var grown := smoothstep(burst - 0.12, burst + 0.35, t)
	_floor.scale = Vector3(lerpf(0.35, 1.0, grown), 1, lerpf(0.35, 1.0, grown))
	for s in slabs:
		s.node.visible = true
		var p := s.at
		var b := Basis.IDENTITY
		if t < s.go:
			var h := _swell(s.r, minf(t, burst), burst)
			var out := Vector3(s.at.x, 0, s.at.z).normalized()
			var lift := 0.0
			if s.rides and t > burst - 0.05:
				lift = maxf(float(_roof.call(t)), 0.0)
				p = s.at.lerp(Vector3(s.from.x, s.at.y, s.from.z), smoothstep(burst, s.go, t))
			p.y += h + lift
			p.y += sin(t * 61.0 + s.r * 9.0) * 0.012 * minf(h * 4.0, 1.0)
			b = Basis(out.cross(Vector3.UP).normalized() if out.length() > 0.1 else Vector3.RIGHT, -h * 0.16 * minf(s.r, 3.0))
		elif t < s.go + s.t:
			var f := t - s.go
			var k := f / s.t
			p = s.from + s.v * f + Vector3.DOWN * 0.5 * FALL * f * f
			b = Basis(s.axis, s.spin * k) * Basis.IDENTITY.slerp(s.tilt, smoothstep(0.5, 1.0, k))
		else:
			p = s.end
			b = Basis(s.axis, s.spin) * s.tilt
			if not s.down:
				s.down = true
				if landed.is_valid():
					landed.call(position + s.end, 900.0 * s.size, s.v.length() + FALL * s.t * 0.5)
		var rest := position + s.at
		s.node.transform = Transform3D(b, p - b * rest)
	_bits.visible = t > burst - 0.1
	if not _bits.visible:
		return
	var mm := _bits.multimesh
	for i in mm.instance_count:
		var f := maxf(t - _bit_t[i], 0.0)
		var v := _bit_v[i]
		var stop := v.y * 2.0 / FALL
		var g := minf(f, stop)
		var p := _bit_from[i] + v * g + Vector3.DOWN * 0.5 * FALL * g * g
		var size: float = _bit_turn[i].z * (1.0 if f > 0.0 else 0.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_bit_turn[i].x * g + i, _bit_turn[i].y * g, i * 0.7)).scaled(Vector3.ONE * maxf(size, 0.001)), p))

## The scene is over: some of the slabs are things to throw now.
func finish(burst: float) -> void:
	at_time(99.0, burst)
	for s: Slab in slabs.duplicate():
		if not s.loose:
			continue
		var box := s.node.mesh.get_aabb()
		var mid := box.get_center()
		var r := RigidBody3D.new()
		r.mass = clampf(box.size.x * box.size.z * s.deep * 700.0, 500.0, 2600.0)
		var c := CollisionShape3D.new()
		var x := ConvexPolygonShape3D.new()
		var points: PackedVector3Array = []
		for p in s.hull:
			points.append(p - mid)
		x.points = points
		c.shape = x
		r.add_child(c)
		Game.home().add_child(r)
		r.global_transform = global_transform * s.node.transform * Transform3D(Basis.IDENTITY, mid)
		var look := s.node
		remove_child(look)
		look.transform = Transform3D(Basis.IDENTITY, -mid)
		look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		r.add_child(look)
		r.reset_physics_interpolation()
		Wreck.adopt(r, &"concrete")
		r.set_meta(&"stay", true)
		slabs.erase(s)
