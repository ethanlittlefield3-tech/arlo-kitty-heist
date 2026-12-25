class_name CityCloths extends RefCounted
## Everything in the block that throws you back up when you come down on it: awnings over shops,
## market stalls, safety nets on the building site. The throwing is CityNet's; here is how they are made.

const CREAM := Color(0.93, 0.91, 0.85)
const ROPE := Color(1.0, 0.30, 0.05)
const GOODS := [Color(0.95, 0.38, 0.04), Color(0.62, 0.05, 0.03), Color(0.42, 0.52, 0.08), Color(0.85, 0.62, 0.06), Color(0.20, 0.06, 0.16), Color(0.16, 0.34, 0.08)]

## Canvas from `a` (tied, y and z) down to `b` (the free front), `w` wide, in stripes of two colors,
## with a scalloped hem in front. Solid, and springs.
static func _canvas(m: CityMesher, w: float, a: Vector2, b: Vector2, c0: Color, c1: Color, hem := 0.24, back := false) -> void:
	var n := maxi(4, roundi(w / 0.34))
	if n % 2 == 0: n += 1                                # both ends the same color
	var rows := 5; var q := w / n; var nn := Vector3(0, b.y - a.y, a.x - b.x).normalized()
	m.use(&"cloth"); m._layer = 2.0; m._glow = 0.0
	for i in n:
		m._col = c0 if i % 2 == 0 else c1
		var x0 := -w / 2 + i * q
		var base := m.b.v.size()
		for r in rows + 1:
			var t := float(r) / rows; var p := a.lerp(b, t); var loose := 4.0 * t * (1.0 - t) * 0.85 + 0.15 * t
			for k in 2:
				var x := x0 + k * q; var at_end := clampf((w / 2 - absf(x)) / 0.6, 0.15, 1.0)
				m.vert(Vector3(x, p.x, p.y), nn, Vector2(0, loose * at_end))
		for r in rows: var o := base + r * 2; m.b.i.append_array([o, o + 1, o + 3, o, o + 3, o + 2])
		for e in ([b, a] if back else [b]):
			var o := m.b.v.size(); var s := 1.0 if e == b else -1.0; var f := Vector3(0, 0.1, s)
			m.vert(Vector3(x0, e.x, e.y), f, Vector2(0, 0.1)); m.vert(Vector3(x0 + q, e.x, e.y), f, Vector2(0, 0.1))
			for k in 5:
				var u := k / 4.0
				m.vert(Vector3(x0 + q * u, e.x - hem * (0.62 + 0.38 * sin(PI * u)), e.y + s * 0.03), f, Vector2(0, 0.3))
			for t in [[0, 1, 4], [0, 4, 3], [0, 3, 2], [1, 6, 5], [1, 5, 4]]: m.b.i.append_array([o + t[0], o + t[1], o + t[2]])
	var ln := a.distance_to(b); var turn := Basis(Vector3.RIGHT, atan2(a.x - b.x, b.y - a.y)); var c := Vector3(0, (a.x + b.x) / 2, (a.y + b.y) / 2)
	m.solid(c, Vector3(w, 0.08, ln), turn); m.sun(c, Vector3(w, 0.03, ln), turn); m.use(&"solid")

## Where the canvas of a piece lies: hang the CityNet there.
static func _net_xf(a: Vector2, b: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, atan2(a.x - b.x, b.y - a.y)), Vector3(0, (a.x + b.x) / 2 + 0.05, (a.y + b.y) / 2))

static func _hang(p: CityPlan, part: int, at: Transform3D, size: Vector2) -> int:
	p.nodes.append({part = part, node = CityNet.make.bind(size), xf = at})
	return part

# ---- awnings

const AW_A := Vector2(3.42, 0.40)                       # y and z of the edge at the wall, and of the front
const AW_B := Vector2(2.96, 2.55)

static func awning(w: float, tint: Color) -> StringName:
	var id := StringName("cl_awning_%d_%s" % [roundi(w * 10), tint.to_html(false)])
	if CityKit.has(id): return id
	var m := CityMesher.new(); _canvas(m, w, AW_A, AW_B, tint, CREAM); m.mat(&"metal", CityKit.DIM)
	m.bar(Vector3(-w / 2, AW_B.x - 0.02, AW_B.y), Vector3(w / 2, AW_B.x - 0.02, AW_B.y), 0.05).bar(Vector3(-w / 2, AW_A.x - 0.03, AW_A.y), Vector3(w / 2, AW_A.x - 0.03, AW_A.y), 0.08)
	for x in [-w / 2 + 0.06, 0.0, w / 2 - 0.06]: m.bar(Vector3(x, AW_A.x - 0.04, AW_A.y), Vector3(x, AW_B.x - 0.03, AW_B.y), 0.04).bar(Vector3(x, 2.45, 0.36), Vector3(x, lerpf(AW_A.x, AW_B.x, 0.8) - 0.04, lerpf(AW_A.y, AW_B.y, 0.8)), 0.04)
	return CityKit.put(m.piece(id, &"wood", 70.0, 14.0, Vector3i(4, 1, 1)), &"box")

## Over the way into a wall that stands at `at` (its foot, z outwards), carried by `on`.
static func add_awning(p: CityPlan, at: Transform3D, w: float, tint: Color, on: PackedInt32Array, level := 0) -> int:
	return _hang(p, p.add(awning(w, tint), at, CityPart.PROP, level, on), at * _net_xf(AW_A, AW_B), Vector2(w, AW_A.distance_to(AW_B)))

# ---- market stalls

const ST_A := Vector2(2.78, -1.35)
const ST_B := Vector2(2.36, 1.55)
const ST_W := 3.5

## kind 0 fruit, 1 flowers, 2 bread and jars.
static func stall(kind: int, tint: Color) -> StringName:
	var id := StringName("cl_stall_%d_%s" % [kind, tint.to_html(false)])
	if CityKit.has(id): return id
	var m := CityMesher.new().fine(0.06, 0.1); _canvas(m, ST_W, ST_A, ST_B, tint, CREAM, 0.22, true)
	m.mat(&"wood", Color(0.72, 0.68, 0.60))
	for x in [-ST_W / 2 + 0.1, ST_W / 2 - 0.1]:
		m.box(Vector3(x, ST_A.x / 2, ST_A.y + 0.1), Vector3(0.09, ST_A.x, 0.09), 0.0).box(Vector3(x, ST_B.x / 2, ST_B.y - 0.1), Vector3(0.09, ST_B.x, 0.09), 0.0)
		m.bar(Vector3(x, ST_A.x - 0.05, ST_A.y), Vector3(x, ST_B.x - 0.05, ST_B.y), 0.07)
	for q in [ST_A, ST_B]: m.box(Vector3(0, q.x - 0.05, q.y), Vector3(ST_W, 0.07, 0.07), 0.0)
	# the counter: a high shelf behind and a sloping one in front
	m.mat(&"wood", Color(0.62, 0.56, 0.48), 0.0, true).block(Vector3(0, 0.42, -0.15), Vector3(3.1, 0.84, 1.1), 0.0)
	m.mat(&"wood", Color(0.92, 0.80, 0.60)).box(Vector3(0, 0.87, -0.15), Vector3(3.24, 0.06, 1.24), 0.0)
	var r := RandomNumberGenerator.new(); r.seed = 5 + kind
	for i in 5:
		for k in 2:
			var c := Vector3(-1.24 + i * 0.62, 0.98 + 0.16 * (1 - k), -0.46 + k * 0.58)
			m.push(Transform3D(Basis(Vector3.RIGHT, 0.28), c)); m.mat(&"wood", Color(0.94, 0.82, 0.62))
			if kind == 1:                              # buckets of flowers
				m.mat(&"metal", CityKit.COOL).tube(Vector3(0, -0.10, 0), Vector3(0, 0.12, 0), 0.13, 0.19, 8, false)
				for n in 9: var a := n * 2.4; m.mat(&"plaster", Color(0.08, 0.22, 0.05) if n % 3 == 0 else [Color(0.95, 0.60, 0.05), Color(0.80, 0.08, 0.12), Color(0.90, 0.88, 0.84), Color(0.42, 0.12, 0.40)][(i + k) % 4]); _ball(m, Vector3(cos(a) * 0.055 * sqrt(n), 0.18 + 0.10 * r.randf(), sin(a) * 0.055 * sqrt(n)), 0.085)
			else:
				m.box(Vector3(0, -0.02, 0.24), Vector3(0.56, 0.20, 0.03), 0.0).box(Vector3(0, -0.02, -0.24), Vector3(0.56, 0.20, 0.03), 0.0).box(Vector3(-0.27, -0.02, 0), Vector3(0.03, 0.20, 0.46), 0.0).box(Vector3(0.27, -0.02, 0), Vector3(0.03, 0.20, 0.46), 0.0).box(Vector3(0, -0.10, 0), Vector3(0.54, 0.03, 0.46), 0.0)
				var g: Color = GOODS[(i * 2 + k * 3) % GOODS.size()] if kind == 0 else [Color(0.52, 0.27, 0.09), Color(0.66, 0.40, 0.16), Color(0.36, 0.17, 0.06)][(i + k) % 3]
				for n in 12: m.mat(&"plaster", g * r.randf_range(0.8, 1.15)); _ball(m, Vector3(-0.19 + (n % 4) * 0.127 + r.randf_range(-0.01, 0.01), 0.01 + r.randf() * 0.03, -0.15 + (n / 4) * 0.15), 0.082 if kind == 0 else 0.095)
			m.pop()
	m.mat(&"metal", CityKit.DARK).bar(Vector3(0.7, 2.62, 0.2), Vector3(0.7, 2.2, 0.2), 0.02); m.mat(&"plaster", CityKit.LAMP, 3.0).box(Vector3(0.7, 2.13, 0.2), Vector3(0.12, 0.16, 0.12), 0.04)
	return CityKit.put(m.piece(id, &"wood", 260.0, 14.0, Vector3i(3, 3, 2), 150.0), &"box")

## The upper half of a ball, six triangles, round to the light.
static func _ball(m: CityMesher, c: Vector3, r: float) -> void:
	var q := m.vert(c + Vector3.UP * r, Vector3.UP)
	for k in 7: var a := TAU * k / 6.0; var d := Vector3(cos(a), 0.0, sin(a)); m.vert(c + d * r * 0.98 + Vector3.DOWN * r * 0.25, (d + Vector3.UP * 0.25).normalized())
	for k in 6: m.b.i.append_array([q, q + 1 + k, q + 2 + k])

static func add_stall(p: CityPlan, x: float, z: float, turn: float, kind: int, tint: Color) -> int:
	var at := Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0.12, z))
	return _hang(p, p.add(stall(kind, tint), at, CityPart.PROP, 0), at * _net_xf(ST_A, ST_B), Vector2(ST_W, ST_A.distance_to(ST_B)))

# ---- safety nets

## Netting over a surface given by `at(u, v)`, u and v from 0 to 1, that hangs through by `sag`.
static func _netting(m: CityMesher, w: float, d: float, at: Callable, sag: float, nx := 8, nz := 5) -> void:
	m.use(&"net"); m._col = ROPE; m._glow = 0.0; var base := m.b.v.size()
	for j in nz + 1:
		for i in nx + 1:
			var u := float(i) / nx; var v := float(j) / nz; var free := minf(1.0, 16.0 * u * (1.0 - u) * v * (1.0 - v) * 1.3)
			var k := m.vert(at.call(u, v) - Vector3.UP * sag * 16.0 * u * (1.0 - u) * v * (1.0 - v), Vector3.UP, Vector2(0, free)); m.b.uv2[k] = Vector2(u * w, v * d)
	for j in nz:
		for i in nx: var o := base + j * (nx + 1) + i; m.b.i.append_array([o, o + 1, o + nx + 2, o, o + nx + 2, o + nx + 1])
	m.use(&"solid")

const FAN_OUT := 3.2
const FAN_UP := 0.75

## A net that sticks out from the edge of a floor to catch what falls: foot at the edge, +z outwards.
static func fan(w := 6.9) -> StringName:
	var id := StringName("cl_fan_%d" % roundi(w * 10))
	if CityKit.has(id): return id
	var m := CityMesher.new(); var a := Vector3(-w / 2, 0.06, 0.1); var e := Vector3(-w / 2, FAN_UP, FAN_OUT)
	_netting(m, w, FAN_OUT, func(u: float, v: float) -> Vector3: return a.lerp(e, v) + Vector3(u * w, 0, 0), 0.30)
	m.mat(&"metal", CityKit.SAFETY).bar(e, e + Vector3(w, 0, 0), 0.09).bar(a, a + Vector3(w, 0, 0), 0.07)
	for x in [0.05, w * 0.5, w - 0.05]: m.bar(a + Vector3(x, -0.02, 0), e + Vector3(x, 0, 0), 0.08).bar(Vector3(x - w / 2, -1.3, 0.12), a.lerp(e, 0.72) + Vector3(x, -0.03, 0), 0.07)
	var ln := (e - a).length(); var turn := Basis(Vector3.RIGHT, -atan2(FAN_UP - 0.06, FAN_OUT - 0.1)); var c := Vector3(0, (a.y + e.y) / 2 - 0.10, (a.z + e.z) / 2)
	m.solid(c, Vector3(w, 0.08, ln), turn); _shadow(m, Transform3D(turn, c), w, ln)
	return CityKit.put(m.piece(id, &"steel", 150.0, 18.0, Vector3i(4, 1, 1)), &"box")

static func add_fan(f: CityFrame, i: int, l: int, k: int, s: int) -> int:
	var at := f.side_xf(i, l, k, s, 0.02); var turn := Basis(Vector3.RIGHT, -atan2(FAN_UP - 0.06, FAN_OUT - 0.1))
	return _hang(f.p, f.p.add(fan(), at, CityPart.PROP, l, f.under(i, l, k)), at * Transform3D(turn, Vector3(0, FAN_UP / 2, FAN_OUT / 2)), Vector2(6.9, FAN_OUT + 0.1))

## A net across a gap in a floor.
static func over(w: float) -> StringName:
	var id := StringName("cl_over_%d" % roundi(w * 10))
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := w / 2
	_netting(m, w, w, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * w, 0.0, (v - 0.5) * w), 0.55, 8, 8)
	m.mat(&"metal", CityKit.SAFETY)
	for s in [-1.0, 1.0]: m.bar(Vector3(-h, 0, s * h), Vector3(h, 0, s * h), 0.09).bar(Vector3(s * h, 0, -h), Vector3(s * h, 0, h), 0.09)
	m.solid(Vector3(0, -0.32, 0), Vector3(w, 0.10, w)); _shadow(m, Transform3D(Basis.IDENTITY, Vector3(0, -0.3, 0)), w, w)
	return CityKit.put(m.piece(id, &"steel", 160.0, 18.0, Vector3i(3, 1, 3)), &"box")

static func add_over(p: CityPlan, at: Vector3, w: float, on: PackedInt32Array, level: int) -> int:
	return _hang(p, p.add(over(w), Transform3D(Basis.IDENTITY, at), CityPart.PROP, level, on), Transform3D(Basis.IDENTITY, at + Vector3.DOWN * 0.2), Vector2(w, w))

## The sun sees the cords.
static func _shadow(m: CityMesher, at: Transform3D, w: float, d: float) -> void:
	m.push(at * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)); m.sun_bars(Vector3.ZERO, w, d, roundi(w / 0.5), roundi(d / 0.5), 0.05); m.pop()
	if m.hand.is_empty(): m.sun(at.origin, Vector3(w, 0.02, 0.05), at.basis)
