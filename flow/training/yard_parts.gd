class_name YardParts
extends RefCounted
## The shapes of the scrap yard, each made once: the crane that spans it, its sign and its magnet,
## pressed cars, tyres, the brick wall with the target, fences and lamps.

const STEEL := Color(0.15, 0.34, 0.38)       ## the crane's paint: the sea's colour against brown dirt
const TALL := 17.5                           ## underside of the crane's girder
const DEEP := 1.9
const HALF := 19.5                           ## from the middle of the girder to each leg
const CAR_COLORS: Array[Color] = [
	Color(0.55, 0.12, 0.08), Color(0.16, 0.26, 0.40), Color(0.80, 0.78, 0.73), Color(0.86, 0.52, 0.10),
	Color(0.20, 0.34, 0.28), Color(0.35, 0.50, 0.58), Color(0.30, 0.32, 0.35), Color(0.78, 0.70, 0.55),
]

static var _made := {}

# ---------------------------------------------------------------- the crane

## The parts of the crane, bolted together. Its middle stands on the ground at the origin, the
## girder runs along z, the sign faces x.
static func crane() -> Array[BigPart]:
	var legs: Array[BigPart] = []
	for s: float in [-1.0, 1.0]:
		var p := BigPart.make(legs.size(), &"leg", _leg(), Transform3D(Basis.IDENTITY, Vector3(0, 0, s * HALF)), 9000.0, 420.0)
		for x: float in [-1.0, 1.0]:
			var a := Vector3(x * 3.6, 0.9, 0)
			var b := Vector3(x * 1.25, TALL, 0)
			p.box(Vector3(0.75, a.distance_to(b), 0.95), (a + b) * 0.5, Basis(Quaternion(Vector3.UP, (b - a).normalized())))
		p.box(Vector3(8.8, 0.9, 1.1), Vector3(0, 0.55, 0)).box(Vector3(5.6, 0.6, 0.5), Vector3(0, 5.6, 0))
		p.grounded = true
		legs.append(p)
	var out := legs.duplicate()
	var third := (HALF * 2.0 + 5.0) / 3.0
	var spans: Array[BigPart] = []
	for i in 3:
		var g := BigPart.make(2 + i, &"girder", _span(third), Transform3D(Basis.IDENTITY, Vector3(0, TALL, (i - 1) * third)), 5200.0, 260.0)
		g.box(Vector3(1.9, DEEP, third), Vector3(0, DEEP * 0.5, 0))
		if i > 0:
			g.link(spans[i - 1])
		spans.append(g)
	spans[0].link(legs[0])
	spans[2].link(legs[1])
	out.append_array(spans)
	var t := BigPart.make(5, &"trolley", _trolley(), Transform3D(Basis.IDENTITY, Vector3(0, TALL + DEEP, -10.0)), 1500.0, 200.0)
	t.box(Vector3(2.7, 1.1, 2.3), Vector3(0, 0.6, 0)).link(spans[0])
	var c := BigPart.make(6, &"cab", _cab(), Transform3D(Basis.IDENTITY, Vector3(1.9, TALL - 2.7, -HALF + 4.4)), 900.0, 90.0)
	c.box(Vector3(2.0, 2.4, 2.4), Vector3(0, 1.3, 0)).link(spans[0])
	var b := BigPart.make(7, &"sign", _sign(), Transform3D(Basis.IDENTITY, Vector3(0, TALL + DEEP, 6.5)), 1300.0, 150.0)
	b.box(Vector3(0.4, 3.3, 13.0), Vector3(0, 2.15, 0)).link(spans[1]).link(spans[2])
	out.append_array([t, c, b])
	return out

static func _leg() -> Mesh:
	if not _made.has(&"leg"):
		var m := CityMesher.new()
		m.mat(&"metal", STEEL)
		for x: float in [-1.0, 1.0]:
			m.bar(Vector3(x * 3.6, 0.9, 0), Vector3(x * 1.25, TALL, 0), 0.62, 0.84, 0.05)
		m.bar(Vector3(-2.9, 5.6, 0), Vector3(2.9, 5.6, 0), 0.5, 0.4)
		m.bar(Vector3(-2.0, 11.6, 0), Vector3(2.0, 11.6, 0), 0.4, 0.34)
		m.bar(Vector3(-2.8, 5.8, 0), Vector3(2.0, 11.5, 0), 0.2).bar(Vector3(2.8, 5.8, 0), Vector3(-2.0, 11.5, 0), 0.2)
		m.box(Vector3(0, TALL - 0.35, 0), Vector3(3.4, 0.7, 1.5), 0.05)
		# the foot: a beam on wheels, in the colors of danger
		m.mat(&"metal", CityKit.DARK).box(Vector3(0, 0.72, 0), Vector3(8.8, 0.62, 0.9), 0.05)
		m.mat(&"metal", CityKit.SAFETY)
		for i in 7:
			m.quad(Vector3(-3.9 + i * 1.2, 1.0, 0.46), Vector3(-3.4 + i * 1.2, 1.0, 0.46), Vector3(-3.7 + i * 1.2, 0.45, 0.46), Vector3(-4.2 + i * 1.2, 0.45, 0.46))
			m.quad(Vector3(-3.4 + i * 1.2, 1.0, -0.46), Vector3(-3.9 + i * 1.2, 1.0, -0.46), Vector3(-4.2 + i * 1.2, 0.45, -0.46), Vector3(-3.7 + i * 1.2, 0.45, -0.46))
		m.mat(&"steel", CityKit.DIM)
		for x: float in [-3.7, -2.7, 2.7, 3.7]:
			m.tube(Vector3(x, 0.34, -0.22), Vector3(x, 0.34, 0.22), 0.34, 0.34, 12)
		# the ladder
		m.mat(&"metal", CityKit.SAFETY)
		var foot := Vector3(3.95, 1.2, 0.0)
		var top := Vector3(1.7, TALL, 0.0)
		for z: float in [-0.24, 0.24]:
			m.bar(foot + Vector3(0, 0, z), top + Vector3(0, 0, z), 0.06)
		for i in 40:
			var q := foot.lerp(top, (i + 0.5) / 40.0)
			m.box(q, Vector3(0.05, 0.04, 0.48), 0.0)
		_made[&"leg"] = m.mesh()
	return _made[&"leg"]

static func _span(long: float) -> Mesh:
	if not _made.has(&"span"):
		var m := CityMesher.new()
		m.mat(&"metal", STEEL)
		var w := 0.85
		var n := 7
		for x: float in [-w, w]:
			for y: float in [0.12, DEEP - 0.12]:
				m.box(Vector3(x, y, 0), Vector3(0.24, 0.24, long), 0.0)
			for i in n:
				var z0 := -long * 0.5 + long * i / n
				var z1 := z0 + long / n
				m.bar(Vector3(x, 0.2, z0 if i % 2 == 0 else z1), Vector3(x, DEEP - 0.2, z1 if i % 2 == 0 else z0), 0.13)
				m.box(Vector3(x, DEEP * 0.5, z0), Vector3(0.13, DEEP - 0.3, 0.13), 0.0)
		for i in n:
			var z0 := -long * 0.5 + long * i / n
			m.box(Vector3(0, 0.12, z0), Vector3(w * 2.0, 0.13, 0.13), 0.0).box(Vector3(0, DEEP - 0.12, z0), Vector3(w * 2.0, 0.13, 0.13), 0.0)
		m.mat(&"steel", CityKit.DIM)
		for x: float in [-w, w]:
			m.box(Vector3(x, DEEP + 0.05, 0), Vector3(0.12, 0.12, long), 0.0)
		m.mat(&"tread").box(Vector3(-w - 0.55, DEEP - 0.1, 0), Vector3(0.8, 0.06, long), 0.0)
		m.mat(&"metal", CityKit.SAFETY)
		for y: float in [0.5, 1.0]:
			m.box(Vector3(-w - 0.95, DEEP + y, 0), Vector3(0.05, 0.05, long), 0.0)
		for i in n:
			m.box(Vector3(-w - 0.95, DEEP + 0.45, -long * 0.5 + long * (i + 0.5) / n), Vector3(0.05, 1.1, 0.05), 0.0)
		_made[&"span"] = m.mesh()
	return _made[&"span"]

static func _trolley() -> Mesh:
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.SAFETY).box(Vector3(0, 0.35, 0), Vector3(2.4, 0.4, 2.2), 0.05)
	m.mat(&"metal", CityKit.DARK).tube(Vector3(-0.8, 0.85, 0.2), Vector3(0.8, 0.85, 0.2), 0.42, 0.42, 14).box(Vector3(0.75, 0.85, -0.65), Vector3(0.7, 0.6, 0.6), 0.04)
	m.mat(&"steel", CityKit.DIM)
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x, 0.8, 0.2), Vector3(0.12, 0.8, 1.0), 0.0)
	return m.mesh()

static func _cab() -> Mesh:
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.SAFETY).box(Vector3(0, 0.42, 0), Vector3(1.9, 0.84, 2.3), 0.06).box(Vector3(0, 2.5, 0), Vector3(2.0, 0.16, 2.5), 0.05)
	for x: float in [-0.88, 0.88]:
		for z: float in [-1.08, 1.08]:
			m.box(Vector3(x, 1.6, z), Vector3(0.13, 1.7, 0.13), 0.0)
	m.glass(Color(0.35, 0.45, 0.46)).box(Vector3(0, 1.62, 0), Vector3(1.8, 1.6, 2.2), 0.0)
	return m.mesh()

## "SCRAP" on both sides of a board on posts.
static func _sign() -> Mesh:
	var m := CityMesher.new()
	m.mat(&"metal", Color(0.10, 0.11, 0.12)).box(Vector3(0, 2.15, 0), Vector3(0.22, 3.2, 13.0), 0.04)
	m.mat(&"metal", CityKit.SAFETY)
	for y: float in [0.5, 3.8]:
		m.box(Vector3(0, y, 0), Vector3(0.34, 0.14, 13.2), 0.0)
	for z: float in [-6.55, 6.55]:
		m.box(Vector3(0, 2.15, z), Vector3(0.34, 3.4, 0.14), 0.0)
	m.mat(&"steel", CityKit.DIM)
	for z: float in [-5.0, 0.0, 5.0]:
		m.bar(Vector3(0, 0, z), Vector3(0, 0.6, z), 0.2).bar(Vector3(0.9, 0, z), Vector3(0.1, 2.6, z), 0.1)
	for s: float in [-1.0, 1.0]:
		m.push(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.12, 2.15, 0)))
		m.mat(&"plaster", Color(1.0, 0.80, 0.52), 1.5)
		CityWords.write(m, "SCRAP", Vector3(0, 0, 0.02), 2.1, 0.2, 0.05)
		m.pop()
	return m.mesh()

## The magnet: a disc on chains. Its hook is at the origin, its face 2.2 m below.
static func magnet() -> BigPart:
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.DARK).tube(Vector3(0, -2.2, 0), Vector3(0, -1.82, 0), 1.15, 1.15, 24)
	m.mat(&"metal", CityKit.SAFETY).tube(Vector3(0, -1.82, 0), Vector3(0, -1.55, 0), 1.05, 0.8, 24)
	m.mat(&"steel", CityKit.DIM).tube(Vector3(0, -1.55, 0), Vector3(0, -1.35, 0), 0.4, 0.3, 14)
	for i in 3:
		var a := TAU * i / 3.0
		m.tube(Vector3(cos(a) * 0.7, -1.6, sin(a) * 0.7), Vector3(0, -0.2, 0), 0.045, 0.045, 5, false)
	m.mat(&"metal", CityKit.SAFETY).box(Vector3(0, 0.0, 0), Vector3(0.5, 0.5, 0.3), 0.06)
	return BigPart.make(0, &"magnet", m.mesh(), Transform3D.IDENTITY, 1100.0, 900.0).box(Vector3(1.9, 0.6, 1.9), Vector3(0, -1.9, 0)).box(Vector3(0.5, 0.5, 0.4))

# ---------------------------------------------------------------- pressed cars and small scrap

const BALE := Vector3(1.75, 1.06, 1.95)

## A whole car pressed into a block: the real one, folded in three and flattened.
static func bale(kind: StringName) -> Mesh:
	var key := StringName("bale_" + kind)
	if _made.has(key):
		return _made[key]
	var look := CarLook.of(kind)
	var half: float = look.long * 0.5
	var out := ArrayMesh.new()
	var from: Mesh = look.body
	for s in from.get_surface_count():
		var a := from.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in v.size():
			var p := v[i]
			var t := clampf((p.z + half) / (half * 2.0), 0.0, 0.999) * 3.0
			var f := t - floorf(t)
			if int(t) % 2 == 1:
				f = 1.0 - f
			var q := Vector3(p.x / (look.wide * 0.5), (int(t) + clampf(p.y / look.high, 0.0, 1.0)) / 1.5 - 1.0, f * 2.0 - 1.0)
			q += Vector3(sin(p.y * 9.0 + p.z * 5.0), sin(p.x * 8.0 + p.z * 7.0), sin(p.x * 6.0 + p.y * 11.0)) * 0.13
			# whatever sticks out was pressed flat against the walls of the press
			q = q.clamp(-Vector3.ONE, Vector3.ONE)
			q += Vector3(sin(q.y * 7.0 + q.z * 9.0), sin(q.x * 9.0 + q.z * 6.0), sin(q.x * 7.0 + q.y * 8.0)) * 0.035
			v[i] = q * BALE * 0.5
			c[i].a = 0.55
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = _flat(v, a[Mesh.ARRAY_INDEX])
		a[Mesh.ARRAY_COLOR] = c
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, from.surface_get_material(s))
	# what is inside, so that nobody sees through it
	var core := BigShape.new()
	core.paint(BigShape.TRIM, Color(0.05, 0.05, 0.055)).box(BALE * 0.9, Vector3.ZERO, Basis.IDENTITY, 0.0)
	core.paint(BigShape.STEEL, Color(0.45, 0.45, 0.47))
	for z: float in [-0.55, 0.0, 0.55]:
		core.box(Vector3(BALE.x * 1.05, BALE.y * 1.05, 0.05), Vector3(0, 0, z), Basis.IDENTITY, 0.0)
	var both: Array[BigPart] = [BigPart.make(0, &"", out, Transform3D.IDENTITY, 1.0, 1.0), BigPart.make(1, &"", core.mesh(), Transform3D.IDENTITY, 1.0, 1.0)]
	_made[key] = BigShape.merged(both)
	return _made[key]

static func _flat(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, idx.size(), 3):
		var f := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
		for k in 3:
			n[idx[i + k]] += f
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 1e-12 else Vector3.UP
	return n

static func tyre() -> Mesh:
	if not _made.has(&"tyre"):
		var s := BigShape.new()
		s.paint(BigShape.RUBBER, Color(0.045, 0.045, 0.05)).round_bar(0.47, 0.3, Vector3.ZERO, Vector3.UP, 16, 0.07)
		s.paint(BigShape.TRIM, Color(0.012, 0.012, 0.014)).round_bar(0.27, 0.306, Vector3.ZERO, Vector3.UP, 14, 0.0)
		_made[&"tyre"] = s.mesh()
	return _made[&"tyre"]

# ---------------------------------------------------------------- what is built from the city's kit

const BAY := 3.4

## One piece of the wall to ram. The middle one wears a painted target.
static func wall(target: bool) -> StringName:
	var id := &"yard_wall_target" if target else &"yard_wall"
	if CityKit.has(id):
		return id
	var m := CityMesher.new()
	var s := Vector3(BAY, 2.9, 0.3)
	m.mat(&"brick", Color(1.0, 0.94, 0.88)).block(Vector3(0, s.y * 0.5, 0), s, 0.02)
	m.mat(&"concrete", CityKit.PALE).box(Vector3(0, s.y - 0.09, 0), Vector3(s.x, 0.18, s.z + 0.08), 0.02)
	if target:
		for r: Array in [[1.15, 0.9, Color(0.95, 0.92, 0.85)], [0.62, 0.42, Color(0.95, 0.92, 0.85)], [0.2, 0.0, CityKit.SIGNAL]]:
			_hoop(m, Vector3(0, 1.4, s.z * 0.5 + 0.012), r[0], r[1], r[2])
	return CityKit.put(m.piece(id, &"brick", 1900.0, 100.0, Vector3i(3, 3, 1)))

## The city's own piece, made of thinner stuff: cars go through it as if it were a tin can.
static func light(id: StringName, hp: float, kg: float) -> StringName:
	var own := StringName("yard_" + id)
	if not CityKit.has(own):
		var p := CityKit.piece(id).duplicate() as CityPiece
		p.id = own
		p.hp = hp
		p.mass = kg
		CityKit.put(p)
	return own

static func _hoop(m: CityMesher, at: Vector3, outer: float, inner: float, tint: Color) -> void:
	m.mat(&"plaster", tint)
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		var p := func(t: float, r: float) -> Vector3: return at + Vector3(cos(t) * r, sin(t) * r, 0)
		m.quad(p.call(b, outer), p.call(a, outer), p.call(a, inner), p.call(b, inner))

static func fence() -> StringName:
	var id := &"yard_fence"
	if CityKit.has(id):
		return id
	var m := CityMesher.new()
	m.mat(&"corrugated", Color(0.62, 0.66, 0.66)).box(Vector3(0, 1.25, 0), Vector3(2.96, 2.2, 0.05), 0.0)
	m.mat(&"metal", CityKit.DARK)
	for x: float in [-1.45, 1.45]:
		m.box(Vector3(x, 1.25, -0.08), Vector3(0.1, 2.5, 0.1), 0.0)
	for y: float in [0.5, 1.95]:
		m.box(Vector3(0, y, -0.07), Vector3(2.96, 0.09, 0.07), 0.0)
	m.solid(Vector3(0, 1.25, 0), Vector3(2.96, 2.5, 0.12))
	return CityKit.put(m.piece(id, &"steel", 160.0, 35.0, Vector3i(3, 2, 1)))

static func lamp() -> StringName:
	var id := &"yard_lamp"
	if CityKit.has(id):
		return id
	var m := CityMesher.new()
	m.mat(&"concrete", CityKit.PALE).box(Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 1.1), 0.05)
	m.mat(&"metal", CityKit.DARK).tube(Vector3(0, 0.5, 0), Vector3(0, 10.5, 0), 0.16, 0.10, 10)
	m.box(Vector3(0, 10.5, 0), Vector3(2.4, 0.14, 0.14), 0.0)
	for x: float in [-0.95, -0.32, 0.32, 0.95]:
		m.push(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(x, 10.8, 0.1)))
		m.mat(&"metal", CityKit.DARK).box(Vector3.ZERO, Vector3(0.52, 0.42, 0.2), 0.02)
		m.mat(&"plaster", CityKit.LAMP, 5.0).box(Vector3(0, 0, 0.11), Vector3(0.44, 0.34, 0.02), 0.0)
		m.pop()
	m.solid(Vector3(0, 5.4, 0), Vector3(0.36, 10.8, 0.36)).solid(Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 1.1))
	return CityKit.put(m.piece(id, &"steel", 420.0, 60.0, Vector3i(1, 4, 1)))
