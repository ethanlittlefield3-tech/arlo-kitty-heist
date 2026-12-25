class_name CityGround extends Node3D
## Streets, pavements and lots. Streets lie at y = 0; pavements are 0.12 m higher, and their curbs
## slope, so nobody trips. Everything here is solid ground: it does not break.

const UP := 0.12
const FAR := 420.0
const ROAD := [&"asphalt", 0.0]

## Pavements: x, z, width, depth, corner radius, surface, tint, what it sounds like.
const PADS := [
	[-132, -132, 77, 66, 5.0, &"paving", Color(0.86, 0.88, 0.90), &"concrete"],        # round the tower
	[-33, -132, 66, 66, 5.0, &"paving", Color(0.90, 0.90, 0.88), &"concrete"],          # the court
	[51.3, -132, 81, 66, 4.0, &"paving", Color(0.84, 0.85, 0.87), &"concrete"],         # round the garage
	[-132, -44, 77, 102, 5.0, &"paving", Color(0.84, 0.85, 0.87), &"concrete"],         # under the viaduct, Lot 9
	[-33, -46.4, 66, 8.4, 2.0, &"paving", Color(0.92, 0.91, 0.88), &"concrete"],        # north side of the station
	[-33, -21.9, 66, 79.9, 5.0, &"paving", Color(0.95, 0.94, 0.91), &"concrete"],       # Foundry Square
	[55, -44, 77, 3.0, 1.2, &"paving", Color(0.84, 0.85, 0.87), &"concrete"],           # north side of Rail Street
	[55, -19, 77, 77, 5.0, &"paving", Color(0.88, 0.89, 0.90), &"concrete"],            # Halden Court
	[-132, 80, 77, 52, 5.0, &"paving", Color(0.84, 0.85, 0.87), &"concrete"],
	[-33, 80, 66, 52, 5.0, &"paving", Color(0.90, 0.90, 0.88), &"concrete"],
	[55, 80, 77, 52, 5.0, &"paving", Color(0.84, 0.85, 0.87), &"concrete"],
]
## Lots laid into the pavements: x, z, width, depth, surface, tint, what it sounds like, edge stones.
const LOTS := [
	[-101.5, 11.5, 48.5, 38.5, &"dirt", Color(1.0, 0.96, 0.90), &"dirt", false],        # Lot 9
	[-118, -34, 60, 36, &"gravel", Color(0.86, 0.84, 0.82), &"dirt", true],             # the yard under the viaduct
	[69.5, -103.5, 41, 35, &"asphalt", Color(1.25, 1.22, 1.2), &"asphalt", false],      # inside the garage
	[-30.5, -117.5, 61, 48.5, &"dirt", Color(0.92, 0.90, 0.88), &"dirt", true],         # the scrap yard (flow/training builds here)
	[-118, -124, 58, 20, &"grass", Color(1.0, 0.98, 0.84), &"dirt", true],
	[-117, -98, 15, 24, &"grass", Color(1.0, 0.98, 0.84), &"dirt", true],
	[86, -13, 31, 29, &"asphalt", Color(0.75, 1.0, 1.05), &"asphalt", true],            # the ball court behind Halden Court
	[86, 21, 30, 31, &"asphalt", Color(1.2, 1.2, 1.2), &"asphalt", true],               # its car park
	[-28, 86, 24, 32, &"grass", Color(1.0, 0.98, 0.84), &"dirt", true],                 # the park
	[5, 86, 24, 32, &"grass", Color(1.0, 0.98, 0.84), &"dirt", true],
	[-106, 85, 40, 33, &"asphalt", Color(1.15, 1.15, 1.15), &"asphalt", true],          # the filling station
]

var _bodies := {}

func _ready() -> void:
	name = &"Ground"
	var road := _body(&"asphalt"); _box(road, Vector3(0, -20, 0), Vector3(FAR * 2, 40, FAR * 2))      # deep: a falling building presses hard
	var sheet := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1500, 1700); sheet.mesh = pm; sheet.name = &"Streets"
	sheet.material_override = road_mat(); sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position.x = 750.0 + CityFar.SHORE                          # the water begins west of here
	add_child(sheet)
	var m := CityMesher.new()
	for p in PADS: _pad(m, Rect2(p[0], p[1], p[2], p[3]), p[4], p[5], p[6], p[7])
	for l in LOTS: _lot(m, Rect2(l[0], l[1], l[2], l[3]), l[4], l[5], l[6], l[7])
	_square(m)
	_court(m)
	var lawns: Array[Rect2] = []
	for l in LOTS:
		if l[4] == &"grass": lawns.append(Rect2(l[0], l[1], l[2], l[3]).grow(-0.25))
	CityGrass.grow(lawns, self)
	var mi := MeshInstance3D.new(); mi.mesh = m.mesh(); mi.name = &"Pavements"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

static func road_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://city/shaders/road.gdshader")
	for p in [["t_alb", "arch_alb.webp"], ["t_nrm", "arch_nrm.webp"], ["t_orm", "arch_orm.webp"], ["t_grime", "grime.png"], ["t_marks", "ground_marks.webp"], ["t_kind", "ground_kind.png"]]:
		m.set_shader_parameter(p[0], load("res://city/textures/" + p[1]))
	return m

func _body(surface: StringName) -> StaticBody3D:
	if not _bodies.has(surface):
		var b := StaticBody3D.new(); b.collision_layer = Layers.WORLD; b.collision_mask = 0; b.set_meta(&"surface", surface); b.name = String(surface).capitalize()
		_bodies[surface] = b; add_child(b)
	return _bodies[surface]

func _box(b: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var o := b.create_shape_owner(b); var s := BoxShape3D.new(); s.size = size
	b.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, at)); b.shape_owner_add_shape(o, s)

## A rectangle with round corners, clockwise from above; `grow` moves the line outwards.
static func outline(r: Rect2, corner: float, grow := 0.0, seg := 6) -> PackedVector2Array:
	var out := PackedVector2Array(); var a := r.grow(grow); var c := maxf(corner + grow, 0.02)
	for q in 4:
		var o: Vector2 = [Vector2(a.end.x - c, a.position.y + c), Vector2(a.end.x - c, a.end.y - c), Vector2(a.position.x + c, a.end.y - c), Vector2(a.position.x + c, a.position.y + c)][q]
		for i in seg + 1:
			var t := -PI / 2 + PI / 2 * (q + float(i) / seg)
			out.append(o + Vector2(cos(t), sin(t)) * c)
	return out

static func _at(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)

func _pad(m: CityMesher, r: Rect2, corner: float, look: StringName, tint: Color, surface: StringName) -> void:
	var foot := outline(r, corner, 0.07); var lip := outline(r, corner); var inn := outline(r, corner, -0.34); var n := lip.size()
	m.mat(&"stone", Color(0.86, 0.88, 0.90))
	for i in n:
		var j := (i + 1) % n
		m.quad(_at(lip[j], UP), _at(lip[i], UP), _at(foot[i], 0.0), _at(foot[j], 0.0))
		m.quad(_at(lip[i], UP), _at(lip[j], UP), _at(inn[j], UP), _at(inn[i], UP))
	m.mat(look, tint)
	var c := m.vert(_at(r.get_center(), UP), Vector3.UP); var base := c + 1
	for i in n: m.vert(_at(inn[i], UP), Vector3.UP)
	for i in n: m.b.i.append_array([c, base + i, base + (i + 1) % n])
	var pts := PackedVector3Array()
	for i in range(0, n, 2): pts.append(_at(foot[i], 0.0)); pts.append(_at(lip[i], UP)); pts.append(_at(foot[i], -0.6))
	var s := ConvexPolygonShape3D.new(); s.points = pts
	var b := _body(surface); b.shape_owner_add_shape(b.create_shape_owner(b), s)

func _lot(m: CityMesher, r: Rect2, look: StringName, tint: Color, surface: StringName, edged: bool) -> void:
	var y := UP + 0.02; var a := r.position; var e := r.end
	m.mat(look, tint).quad(Vector3(a.x, y, a.y), Vector3(e.x, y, a.y), Vector3(e.x, y, e.y), Vector3(a.x, y, e.y))
	_box(_body(surface), Vector3(r.get_center().x, y - 0.25, r.get_center().y), Vector3(r.size.x, 0.5, r.size.y))
	if not edged: return
	m.mat(&"stone", Color(0.80, 0.82, 0.84))
	for q in [[Vector3(r.get_center().x, y, a.y), Vector3(r.size.x + 0.3, 0.12, 0.3)], [Vector3(r.get_center().x, y, e.y), Vector3(r.size.x + 0.3, 0.12, 0.3)], [Vector3(a.x, y, r.get_center().y), Vector3(0.3, 0.12, r.size.y)], [Vector3(e.x, y, r.get_center().y), Vector3(0.3, 0.12, r.size.y)]]:
		m.box(q[0], q[1], 0.03)

func _flat(m: CityMesher, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	m.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1))

func _ring(m: CityMesher, c: Vector2, r0: float, r1: float, y: float, seg := 56) -> void:
	for i in seg:
		var a := Vector2.from_angle(TAU * i / seg); var b := Vector2.from_angle(TAU * (i + 1) / seg)
		m.quad(_at(c + a * r1, y), _at(c + b * r1, y), _at(c + b * r0, y), _at(c + a * r0, y))

## Foundry Square: a grid of dark stone bands and a big wheel in the middle.
func _square(m: CityMesher) -> void:
	var y := UP + 0.006
	m.mat(&"stone", Color(0.46, 0.48, 0.51))
	for i in range(-4, 5): _flat(m, i * 7.0 - 0.3, -15.6, i * 7.0 + 0.3, 57.6, y)
	for i in 11: _flat(m, -32.6, -13.0 + i * 7.0 - 0.3, 32.6, -13.0 + i * 7.0 + 0.3, y + 0.001)
	var c := Vector2(-2, 22)
	m.mat(&"paving", Color(0.80, 0.82, 0.85))
	for i in 56:
		var a := Vector2.from_angle(TAU * i / 56); var b := Vector2.from_angle(TAU * (i + 1) / 56)
		m.tri(_at(c, y + 0.004), _at(c + a * 15.0, y + 0.004), _at(c + b * 15.0, y + 0.004))
	m.mat(&"stone", Color(0.40, 0.42, 0.45)); _ring(m, c, 14.2, 15.0, y + 0.008); _ring(m, c, 6.6, 7.2, y + 0.008); _ring(m, c, 1.6, 2.4, y + 0.008, 32)
	for i in 16:
		var d := Vector2.from_angle(TAU * (i + 0.5) / 16); var s := Vector2(-d.y, d.x) * 0.22
		m.quad(_at(c + d * 14.2 + s, y + 0.007), _at(c + d * 7.2 + s, y + 0.007), _at(c + d * 7.2 - s, y + 0.007), _at(c + d * 14.2 - s, y + 0.007))
		if m.b.n[-1].y < 0.0: push_warning("square: a spoke lies upside down")
	m.mat(&"steel", Color(0.72, 0.52, 0.34)); _ring(m, c, 7.32, 7.5, y + 0.009)

## The ball court behind Halden Court: painted lines.
func _court(m: CityMesher) -> void:
	var y := UP + 0.026; var c := Vector2(101.5, 1.5); var hx := 13.5; var hz := 7.6
	m.mat(&"plaster", Color(0.95, 0.94, 0.90))
	var ln := func(x0: float, z0: float, x1: float, z1: float) -> void: _flat(m, c.x + minf(x0, x1) - 0.04, c.y + minf(z0, z1) - 0.04, c.x + maxf(x0, x1) + 0.04, c.y + maxf(z0, z1) + 0.04, y)
	ln.call(-hx, -hz, hx, -hz); ln.call(-hx, hz, hx, hz); ln.call(-hx, -hz, -hx, hz); ln.call(hx, -hz, hx, hz); ln.call(0, -hz, 0, hz)
	_ring(m, c, 1.76, 1.84, y, 28)
	for s in [-1.0, 1.0]:
		ln.call(s * hx, -2.45, s * (hx - 5.8), -2.45); ln.call(s * hx, 2.45, s * (hx - 5.8), 2.45); ln.call(s * (hx - 5.8), -2.45, s * (hx - 5.8), 2.45)
		_ring(m, c + Vector2(s * (hx - 5.8), 0), 1.76, 1.84, y, 28)
