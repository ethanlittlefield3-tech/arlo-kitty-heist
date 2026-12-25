class_name TrainLook
extends RefCounted
## Draws the goods train: an engine and four kinds of wagons. Front towards -Z, y = 0 is the top
## of the rail. Each kind is made once. `parts(kind)` gives fresh parts for one wagon.

const KINDS: Array[StringName] = [&"engine", &"boxes", &"cistern", &"steel", &"covered"]
const LONG := 15.6            ## Body length; wagons stand one every 16.6 m.
const GAP := 16.6
const WIDE := 3.0

const TEAL := Color(0.07, 0.22, 0.23)
const CREAM := Color(0.80, 0.74, 0.62)
const ORANGE := Color(0.85, 0.36, 0.07)
const INK := Color(0.035, 0.037, 0.042)
const IRON := Color(0.30, 0.30, 0.31)

static var _made := {}


static func parts(kind: StringName) -> Array[BigPart]:
	var out: Array[BigPart] = []
	match kind:
		&"engine":
			var p := BigPart.make(0, &"body", _mesh(&"engine"), Transform3D.IDENTITY, 24000.0, 1600.0)
			p.box(Vector3(WIDE, 3.0, LONG), Vector3(0, 1.95, 0)).box(Vector3(2.4, 0.7, LONG - 2.0), Vector3(0, 0.45, 0))
			out.append(p)
		&"cistern":
			var f := _frame(8000.0)
			var t := BigPart.make(1, &"cistern", _mesh(&"cistern"), Transform3D.IDENTITY, 9000.0, 260.0)
			t.box(Vector3(2.2, 2.7, 13.6), Vector3(0, 2.55, 0)).box(Vector3(2.75, 1.5, 13.6), Vector3(0, 2.55, 0))
			t.link(f)
			out.append_array([f, t])
		&"steel":
			var f := _frame(8000.0)
			out.append(f)
			for i in 4:
				var c := BigPart.make(i + 1, &"coil", _mesh(&"coil"), Transform3D(Basis.IDENTITY, Vector3(0, 2.02, -5.1 + i * 3.4)), 2400.0, 120.0)
				c.box(Vector3(1.6, 1.75, 1.15)).box(Vector3(1.6, 1.15, 1.75))
				c.link(f)
				out.append(c)
		&"covered":
			var p := BigPart.make(0, &"body", _mesh(&"covered"), Transform3D.IDENTITY, 14000.0, 900.0)
			p.box(Vector3(2.9, 3.1, LONG - 0.4), Vector3(0, 2.35, 0)).box(Vector3(2.4, 0.8, LONG - 2.0), Vector3(0, 0.5, 0))
			out.append(p)
		_:
			var f := _frame(8000.0)
			out.append(f)
			for i in 2:
				var k := BigPart.make(i + 1, &"container", _mesh(&"container"), Transform3D(Basis.IDENTITY, Vector3(0, 1.18, -3.7 + i * 7.4)), 3800.0, 200.0)
				k.box(Vector3(2.44, 2.6, 6.06), Vector3(0, 1.3, 0))
				k.link(f)
				out.append(k)
	return out


static func _frame(kg: float) -> BigPart:
	var p := BigPart.make(0, &"body", _mesh(&"flat"), Transform3D.IDENTITY, kg, 900.0)
	return p.box(Vector3(2.8, 0.42, LONG), Vector3(0, 0.95, 0)).box(Vector3(2.4, 0.7, LONG - 3.0), Vector3(0, 0.45, 0))


static func _mesh(kind: StringName) -> Mesh:
	if not _made.has(kind):
		var s := BigShape.new()
		match kind:
			&"engine": _engine(s)
			&"flat": _flat(s)
			&"cistern": _cistern(s)
			&"coil": _coil(s)
			&"covered": _covered(s)
			_: _container(s)
		_made[kind] = s.mesh()
	return _made[kind]


## Two axles in a heavy frame.
static func _bogie(s: BigShape, z: float) -> void:
	for dz: float in [-1.05, 1.05]:
		for x: float in [-0.76, 0.76]:
			s.paint(BigShape.STEEL, Color(0.42, 0.40, 0.38)).round_bar(0.46, 0.13, Vector3(x, 0.46, z + dz), Vector3.RIGHT, 18, 0.02)
		s.paint(BigShape.TRIM, INK).round_bar(0.1, 1.5, Vector3(0, 0.46, z + dz), Vector3.RIGHT, 8, 0.0)
	s.paint(BigShape.TRIM, INK)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.2, 0.3, 3.1), Vector3(x, 0.58, z), Basis.IDENTITY, 0.05)
		s.box(Vector3(0.26, 0.4, 0.8), Vector3(x, 0.52, z), Basis.IDENTITY, 0.05)
		for dz: float in [-1.05, 1.05]:
			s.paint(BigShape.STEEL, IRON).round_bar(0.17, 0.16, Vector3(x * 1.12, 0.46, z + dz), Vector3.RIGHT, 10, 0.03)
			s.paint(BigShape.TRIM, INK)


static func _ends(s: BigShape, z: float) -> void:
	for e: float in [-1.0, 1.0]:
		for x: float in [-0.88, 0.88]:
			s.paint(BigShape.STEEL, IRON).round_bar(0.1, 0.4, Vector3(x, 1.0, e * (z + 0.16)), Vector3.BACK, 8, 0.0)
			s.round_bar(0.24, 0.08, Vector3(x, 1.0, e * (z + 0.38)), Vector3.BACK, 14, 0.02)
		s.paint(BigShape.TRIM, INK).box(Vector3(0.24, 0.24, 0.9), Vector3(0, 0.9, e * (z + 0.3)), Basis.IDENTITY, 0.04)


static func _flat(s: BigShape) -> void:
	_bogie(s, -5.3)
	_bogie(s, 5.3)
	_ends(s, LONG * 0.5)
	s.paint(BigShape.PAINT, Color(0.27, 0.12, 0.07))
	s.box(Vector3(2.8, 0.14, LONG), Vector3(0, 1.09, 0), Basis.IDENTITY, 0.03)
	for x: float in [-1.3, 1.3]:
		s.box(Vector3(0.16, 0.42, LONG), Vector3(x, 0.92, 0), Basis.IDENTITY, 0.03)
	for x: float in [-0.35, 0.35]:
		s.box(Vector3(0.14, 0.5, 9.0), Vector3(x, 0.78, 0), Basis.IDENTITY, 0.0)
	for k in 7:
		s.box(Vector3(2.5, 0.2, 0.14), Vector3(0, 0.92, -6.0 + k * 2.0), Basis.IDENTITY, 0.0)
	s.paint(BigShape.PAINT, CREAM)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.02, 0.16, 1.6), Vector3(x * 1.385, 0.94, -5.6), Basis.IDENTITY, 0.0)


static func _engine(s: BigShape) -> void:
	_bogie(s, -4.9)
	_bogie(s, 4.9)
	_ends(s, LONG * 0.5 - 0.1)
	s.paint(BigShape.TRIM, INK).box(Vector3(2.7, 0.5, LONG - 0.6), Vector3(0, 0.85, 0), Basis.IDENTITY, 0.05)
	s.box(Vector3(2.0, 0.6, 3.6), Vector3(0, 0.55, 0), Basis.IDENTITY, 0.1)
	# One long body, cabs at both ends with sloping noses.
	var side := PackedVector2Array([Vector2(-7.55, 0.95), Vector2(7.55, 0.95), Vector2(7.70, 1.35), Vector2(7.62, 2.10), Vector2(6.95, 3.42), Vector2(6.55, 3.66), Vector2(-6.55, 3.66), Vector2(-6.95, 3.42), Vector2(-7.62, 2.10), Vector2(-7.70, 1.35)])
	var w := func(y: float) -> float: return 1.48 - maxf(y - 2.9, 0.0) * 0.32
	s.paint(BigShape.PAINT, TEAL).profile(side, w, 0.09, 0.9)
	# A cream band along the windows, an orange line under it.
	for x: float in [-1.0, 1.0]:
		s.paint(BigShape.PAINT, CREAM).box(Vector3(0.02, 0.72, 13.4), Vector3(x * 1.482, 2.46, 0), Basis.IDENTITY, 0.0)
		s.paint(BigShape.PAINT, ORANGE).box(Vector3(0.024, 0.16, 14.6), Vector3(x * 1.482, 1.98, 0), Basis.IDENTITY, 0.0)
		s.paint(BigShape.GLASS, Color(0.03, 0.045, 0.055))
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(0.05, 0.62, 0.95), Vector3(x * 1.475, 2.48, e * 5.85), Basis.IDENTITY, 0.0)
		s.paint(BigShape.TRIM, INK)
		for k in 5:
			s.box(Vector3(0.05, 0.66, 1.35), Vector3(x * 1.478, 2.46, -3.4 + k * 1.7), Basis.IDENTITY, 0.0)
			for j in 5:
				s.box(Vector3(0.09, 0.03, 1.3), Vector3(x * 1.48, 2.2 + j * 0.13, -3.4 + k * 1.7), Basis.IDENTITY, 0.0)
		for e: float in [-1.0, 1.0]:
			s.paint(BigShape.STEEL, Color(0.6, 0.6, 0.6)).bar(Vector3(x * 1.52, 1.1, e * 5.0), Vector3(x * 1.52, 2.9, e * 5.0), 0.045)
			s.bar(Vector3(x * 1.52, 1.1, e * 4.35), Vector3(x * 1.52, 2.9, e * 4.35), 0.045)
	for e: float in [-1.0, 1.0]:
		s.paint(BigShape.GLASS, Color(0.03, 0.045, 0.055))
		for x: float in [-0.62, 0.62]:
			s.quad(Vector3(x - 0.55, 2.28, e * 7.545), Vector3(x + 0.55, 2.28, e * 7.545), Vector3(x + 0.5, 3.22, e * 7.065), Vector3(x - 0.5, 3.22, e * 7.065), Vector3(0, 0.4, e))
		# Warning stripes on the nose.
		s.paint(BigShape.PAINT, ORANGE).box(Vector3(2.7, 0.55, 0.05), Vector3(0, 1.62, e * 7.68), Basis.IDENTITY, 0.0)
		s.paint(BigShape.TRIM, INK)
		for k in 6:
			s.box(Vector3(0.2, 0.62, 0.06), Vector3(-1.1 + k * 0.44, 1.62, e * 7.685), Basis(Vector3.BACK, 0.6), 0.0)
		for x: float in [-1.0, 1.0]:
			s.paint(BigShape.LIGHT, Color(1.0, 0.93, 0.8), 9.0).round_bar(0.15, 0.1, Vector3(x * 1.02, 1.12, e * 7.66), Vector3.BACK, 12, 0.02)
		s.paint(BigShape.LIGHT, Color(1.0, 0.93, 0.8), 9.0).round_bar(0.17, 0.12, Vector3(0, 3.42, e * 6.98), Vector3.BACK, 12, 0.02)
		# A plough.
		s.paint(BigShape.PAINT, INK).box(Vector3(2.5, 0.55, 0.3), Vector3(0, 0.42, e * 7.5), Basis(Vector3.RIGHT, e * -0.25), 0.05)
	s.paint(BigShape.TRIM, INK)
	for z: float in [-3.6, 0.0, 3.6]:
		s.round_bar(0.72, 0.22, Vector3(0, 3.76, z), Vector3.UP, 18, 0.04)
		s.paint(BigShape.STEEL, IRON).round_bar(0.5, 0.06, Vector3(0, 3.88, z), Vector3.UP, 12, 0.0).paint(BigShape.TRIM, INK)
	s.paint(BigShape.STEEL, Color(0.7, 0.6, 0.35))
	for x: float in [-0.25, 0.25]:
		s.round_bar(0.06, 0.7, Vector3(x, 3.8, -5.6), Vector3.BACK, 8, 0.0, 0.14)


static func _cistern(s: BigShape) -> void:
	s.paint(BigShape.PAINT, CREAM).round_bar(1.36, 13.2, Vector3(0, 2.52, 0), Vector3.BACK, 24, 0.22)
	s.paint(BigShape.PAINT, ORANGE).round_bar(1.375, 1.0, Vector3(0, 2.52, -2.6), Vector3.BACK, 24, 0.0)
	s.paint(BigShape.STEEL, IRON)
	for z: float in [-6.0, -3.6, 0.0, 3.6, 6.0]:
		s.round_bar(1.40, 0.1, Vector3(0, 2.52, z), Vector3.BACK, 24, 0.0)
	for z: float in [-4.8, 4.8]:
		s.box(Vector3(2.3, 0.7, 0.4), Vector3(0, 1.45, z), Basis.IDENTITY, 0.04)
	s.round_bar(0.42, 0.4, Vector3(0, 3.95, 0), Vector3.UP, 14, 0.05)
	s.paint(BigShape.TRIM, INK).box(Vector3(0.7, 0.05, 9.0), Vector3(0, 3.92, 0), Basis.IDENTITY, 0.0)
	# A flame sign: this one burns.
	for x: float in [-1.0, 1.0]:
		s.paint(BigShape.PAINT, Color(0.75, 0.07, 0.03)).box(Vector3(0.03, 0.8, 0.8), Vector3(x * 1.385, 2.52, 1.7), Basis(Vector3.RIGHT, PI / 4), 0.0)


static func _coil(s: BigShape) -> void:
	s.paint(BigShape.STEEL, Color(0.62, 0.63, 0.65)).round_bar(0.9, 1.5, Vector3.ZERO, Vector3.RIGHT, 24, 0.06)
	s.paint(BigShape.TRIM, INK).round_bar(0.36, 1.53, Vector3.ZERO, Vector3.RIGHT, 14, 0.0)
	s.paint(BigShape.STEEL, Color(0.4, 0.4, 0.42))
	for x: float in [-1.0, 1.0]:
		s.round_bar(0.62, 0.02, Vector3(x * 0.755, 0, 0), Vector3.RIGHT, 20, 0.0)
	s.paint(BigShape.TRIM, INK)
	for x: float in [-1.0, 1.0]:
		s.round_bar(0.36, 0.03, Vector3(x * 0.765, 0, 0), Vector3.RIGHT, 14, 0.0)
	for x: float in [-0.45, 0.45]:
		s.round_bar(0.912, 0.08, Vector3(x, 0, 0), Vector3.RIGHT, 24, 0.0)


static func _covered(s: BigShape) -> void:
	_bogie(s, -5.3)
	_bogie(s, 5.3)
	_ends(s, LONG * 0.5 - 0.1)
	s.paint(BigShape.TRIM, INK).box(Vector3(2.6, 0.4, LONG - 0.4), Vector3(0, 0.9, 0), Basis.IDENTITY, 0.03)
	var side := PackedVector2Array([Vector2(-7.6, 0.9), Vector2(7.6, 0.9), Vector2(7.6, 3.55), Vector2(7.4, 3.8), Vector2(-7.4, 3.8), Vector2(-7.6, 3.55)])
	var w := func(y: float) -> float: return 1.44 - maxf(y - 3.3, 0.0) * 0.8
	s.paint(BigShape.PAINT, Color(0.36, 0.13, 0.07)).profile(side, w, 0.06, 1.0)
	for x: float in [-1.0, 1.0]:
		for k in 13:
			if absf(k - 6.0) > 1.0:
				s.box(Vector3(0.08, 2.4, 0.1), Vector3(x * 1.46, 2.15, -7.2 + k * 1.2), Basis.IDENTITY, 0.0)
		s.box(Vector3(0.1, 2.3, 2.5), Vector3(x * 1.48, 2.12, 0), Basis.IDENTITY, 0.03)
		s.paint(BigShape.STEEL, IRON).box(Vector3(0.12, 0.1, 5.2), Vector3(x * 1.49, 3.34, 0.8), Basis.IDENTITY, 0.0).box(Vector3(0.06, 1.6, 0.06), Vector3(x * 1.55, 2.0, 0.9), Basis.IDENTITY, 0.0)
		s.paint(BigShape.PAINT, CREAM).box(Vector3(0.03, 0.5, 2.0), Vector3(x * 1.47, 1.5, -4.8), Basis.IDENTITY, 0.0)
		s.paint(BigShape.PAINT, Color(0.36, 0.13, 0.07))


static func _container(s: BigShape) -> void:
	# White paint: each box gets its own colour from the shader's `paint`.
	s.paint(BigShape.PAINT).box(Vector3(2.32, 2.48, 5.94), Vector3(0, 1.3, 0), Basis.IDENTITY, 0.0)
	for x: float in [-1.0, 1.0]:
		for k in 15:
			s.box(Vector3(0.05, 2.2, 0.2), Vector3(x * 1.175, 1.3, -2.66 + k * 0.38), Basis.IDENTITY, 0.02)
		for z: float in [-1.0, 1.0]:
			s.box(Vector3(0.16, 2.6, 0.16), Vector3(x * 1.14, 1.3, z * 2.95), Basis.IDENTITY, 0.02)
		for y: float in [0.09, 2.51]:
			s.box(Vector3(0.14, 0.18, 6.06), Vector3(x * 1.15, y, 0), Basis.IDENTITY, 0.02)
	for z: float in [-1.0, 1.0]:
		for y: float in [0.09, 2.51]:
			s.box(Vector3(2.44, 0.18, 0.14), Vector3(0, y, z * 2.96), Basis.IDENTITY, 0.02)
	s.paint(BigShape.STEEL, Color(0.6, 0.6, 0.6))
	for x: float in [-0.75, -0.3, 0.3, 0.75]:
		s.bar(Vector3(x, 0.15, 3.0), Vector3(x, 2.45, 3.0), 0.05)
