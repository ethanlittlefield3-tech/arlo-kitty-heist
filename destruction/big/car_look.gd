class_name CarLook
extends RefCounted
## Draws the cars: chunky, clean, front towards -Z, standing on y = 0. Each kind is made once.
## `of(kind)` -> {body: Mesh, wheel: Mesh, wheels: [Vector3], wheel_r, boxes: [[size, middle]],
## mass, long, wide, high, fuel: Vector3, and what can be torn off: door, hood, panels,
## and what is behind them: cabin, bay, hold (see `CarParts`), of which `seen` can be seen from the start}

const KINDS: Array[StringName] = [&"sedan", &"hatch", &"pickup", &"van", &"truck", &"bus"]
## Street colours: mostly quiet, now and then a loud one.
const COLORS: Array[Color] = [
	Color(0.80, 0.78, 0.73), Color(0.30, 0.32, 0.35), Color(0.09, 0.10, 0.12), Color(0.62, 0.64, 0.66),
	Color(0.16, 0.26, 0.40), Color(0.55, 0.12, 0.08), Color(0.86, 0.52, 0.10), Color(0.20, 0.34, 0.28),
	Color(0.78, 0.70, 0.55), Color(0.35, 0.50, 0.58),
]
const INK := Color(0.035, 0.037, 0.042)
const PANE := Color(0.03, 0.045, 0.055)
const WHITE_LAMP := Color(1.0, 0.93, 0.80)
const RED_LAMP := Color(1.0, 0.09, 0.05)
const AMBER := Color(1.0, 0.45, 0.06)
const SILVER := Color(0.72, 0.73, 0.75)
const RIM := 0.68                ## The rim's share of a wheel's radius.

static var _made := {}


static func of(kind: StringName) -> Dictionary:
	if not _made.has(kind):
		match kind:
			&"hatch": _made[kind] = _hatch()
			&"pickup": _made[kind] = _pickup()
			&"van": _made[kind] = _van()
			&"truck": _made[kind] = _truck()
			&"bus": _made[kind] = _bus()
			_: _made[kind] = _sedan()
		CarParts.see_through(kind, _made[kind])
	return _made[kind]


## A side view from the front bumper to the back one, with round wheel arches cut out of the
## bottom edge. `top` runs from the back over the roof to the front.
static func _side(z0: float, z1: float, y0: float, axles: Array, r: float, hub: float, top: Array) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(z0, y0)])
	for a: float in axles:
		for k in 9:
			var t := PI - PI * k / 8.0
			out.append(Vector2(a + cos(t) * r, maxf(hub + sin(t) * r, y0)))
	out.append(Vector2(z1, y0))
	for p: Vector2 in top:
		out.append(p)
	return out


## A tyre with round shoulders and a rim that lies deep in it, the same from both sides.
static func _wheel(r: float, wide: float) -> ArrayMesh:
	var key := "wheel_%.2f" % r
	if _made.has(key):
		return _made[key]
	var s := BigShape.new()
	var h := wide * 0.5
	var rim := r * RIM
	s.paint(BigShape.RUBBER, INK).lathe(PackedVector2Array([Vector2(-h + 0.015, rim), Vector2(-h, r * 0.80), Vector2(-h + 0.018, r * 0.93), Vector2(-h + 0.06, r),
		Vector2(h - 0.06, r), Vector2(h - 0.018, r * 0.93), Vector2(h, r * 0.80), Vector2(h - 0.015, rim)]), Vector3.ZERO, 18)
	for x: float in [-1.0, 1.0]:
		var lip := PackedVector2Array([Vector2(x * (h - 0.012), rim), Vector2(x * (h - 0.012), r * 0.60)])
		var well := PackedVector2Array([Vector2(x * (h - 0.012), r * 0.60), Vector2(x * (h - 0.075), r * 0.56), Vector2(x * (h - 0.075), 0.0)])
		if x < 0.0:
			lip.reverse()
			well.reverse()
		s.paint(BigShape.CHROME, SILVER).lathe(lip, Vector3.ZERO, 18)
		s.paint(BigShape.TRIM, INK * 0.7).lathe(well, Vector3.ZERO, 18)
		s.paint(BigShape.CHROME, SILVER * 0.85)
		for k in 5:
			var a := TAU * (k + 0.25) / 5.0
			s.box(Vector3(0.035, r * 0.17, r * 0.54), Vector3(x * (h - 0.04), sin(a) * r * 0.345, cos(a) * r * 0.345), Basis(Vector3.RIGHT, -a), 0.0)
		s.round_bar(r * 0.15, 0.05, Vector3(x * (h - 0.036), 0, 0), Vector3.RIGHT, 8, 0.012)
	_made[key] = s.mesh()
	return _made[key]


## What fills the arches and the floor from inside, so that nobody sees through the car.
static func _under(s: BigShape, z0: float, z1: float, wide: float, y0: float, high: float) -> void:
	s.paint(BigShape.TRIM, INK).box(Vector3(wide - 0.5, high, z1 - z0 - 0.3), Vector3(0, y0 + high * 0.5 - 0.06, (z0 + z1) * 0.5), Basis.IDENTITY, 0.0)


static func _lamps(s: BigShape, z0: float, z1: float, half: float, y: float, yb: float, size := Vector3(0.42, 0.16, 0.06)) -> void:
	for x: float in [-1.0, 1.0]:
		var xf := x * (half - size.x * 0.62)
		var xb := x * (half - size.x * 0.6)
		# Each lamp sits in a dark housing, the front ones with a bright rim round the lens.
		s.paint(BigShape.TRIM, INK).box(Vector3(size.x + 0.05, size.y + 0.05, 0.05), Vector3(xf, y, z0 + 0.005), Basis.IDENTITY, 0.012)
		s.box(Vector3(size.x * 0.9 + 0.04, size.y + 0.04, 0.05), Vector3(xb, yb, z1 - 0.005), Basis.IDENTITY, 0.012)
		s.paint(BigShape.CHROME, SILVER).box(Vector3(size.x * 0.96, size.y * 0.96, 0.05), Vector3(xf, y, z0 - 0.004), Basis.IDENTITY, 0.01)
		for k in 2:
			s.paint(BigShape.LIGHT, WHITE_LAMP, 6.0).box(Vector3(size.x * 0.42, size.y * 0.78, 0.05), Vector3(xf + (k - 0.5) * size.x * 0.47, y, z0 - 0.012), Basis.IDENTITY, 0.012)
		s.paint(BigShape.LIGHT, RED_LAMP, 4.0).box(Vector3(size.x * 0.58, size.y * 0.88, size.z), Vector3(xb + x * size.x * 0.14, yb, z1 + 0.005), Basis.IDENTITY, 0.015)
		s.paint(BigShape.LIGHT, AMBER, 5.0).box(Vector3(size.x * 0.24, size.y * 0.88, size.z), Vector3(xb - x * size.x * 0.30, yb, z1 + 0.003), Basis.IDENTITY, 0.015)
		s.box(Vector3(0.03, size.y * 0.5, 0.14), Vector3(x * (half - 0.004), y, z0 + 0.26), Basis.IDENTITY, 0.008)


## A frame with bright slats in it, on the nose at `z`.
static func _grille(s: BigShape, size: Vector2, y: float, z: float, slats := 3) -> void:
	s.paint(BigShape.CHROME, SILVER).box(Vector3(size.x + 0.05, size.y + 0.04, 0.04), Vector3(0, y, z + 0.012), Basis.IDENTITY, 0.012)
	s.paint(BigShape.TRIM, INK * 0.6).box(Vector3(size.x, size.y, 0.04), Vector3(0, y, z), Basis.IDENTITY, 0.0)
	s.paint(BigShape.CHROME, SILVER * 0.8)
	for k in slats:
		s.box(Vector3(size.x - 0.02, 0.016, 0.03), Vector3(0, y + size.y * ((k + 1.0) / (slats + 1.0) - 0.5), z - 0.012), Basis.IDENTITY, 0.0)


## The gap round a door: a thin dark line that lies on the skin, up to the windows (`top`).
static func _gap(s: BigShape, side: PackedVector2Array, skin: Callable, top: float) -> void:
	var mid := Vector2.ZERO
	for p in side:
		mid += p / side.size()
	s.paint(BigShape.TRIM, INK)
	for k in side.size():
		# A little inside the cut, so that the line goes with the door.
		var a := side[k] + (mid - side[k]).normalized() * 0.012
		var b := side[(k + 1) % side.size()] + (mid - side[(k + 1) % side.size()]).normalized() * 0.012
		if a.y > top and b.y > top:
			continue
		if a.y > top:
			a = b.lerp(a, (top - b.y) / (a.y - b.y))
		elif b.y > top:
			b = a.lerp(b, (top - a.y) / (b.y - a.y))
		for x: float in [-1.0, 1.0]:
			s.bar(Vector3(x * (skin.call(a.y) - 0.002), a.y, a.x), Vector3(x * (skin.call(b.y) - 0.002), b.y, b.x), 0.017)


## Black lips round the wheel arches, and a sill between them.
static func _skirts(s: BigShape, axles: Array, r: float, hub: float, y0: float, skin: Callable, lips := true) -> void:
	s.paint(BigShape.TRIM, INK * 1.4)
	for x: float in [-1.0, 1.0]:
		var z0: float = axles[0] + r
		var z1: float = axles[-1] - r
		if z1 > z0:
			s.box(Vector3(0.05, 0.10, z1 - z0), Vector3(x * (skin.call(y0 + 0.05) - 0.012), y0 + 0.045, (z0 + z1) * 0.5), Basis.IDENTITY, 0.012)
		if not lips:
			continue
		for a: float in axles:
			for k in 8:
				var t0 := PI * k / 8.0
				var t1 := PI * (k + 1) / 8.0
				var p := Vector2(a + cos(t0) * (r + 0.012), maxf(hub + sin(t0) * (r + 0.012), y0))
				var q := Vector2(a + cos(t1) * (r + 0.012), maxf(hub + sin(t1) * (r + 0.012), y0))
				if p.distance_to(q) > 0.01:
					s.bar(Vector3(x * (skin.call(p.y) - 0.008), p.y, p.x), Vector3(x * (skin.call(q.y) - 0.008), q.y, q.x), 0.045)


static func _handle(s: BigShape, half: float, z: float, y: float) -> void:
	for x: float in [-1.0, 1.0]:
		s.paint(BigShape.TRIM, INK * 0.6).box(Vector3(0.02, 0.07, 0.16), Vector3(x * (half - 0.004), y - 0.005, z), Basis.IDENTITY, 0.008)
		s.paint(BigShape.CHROME, SILVER).box(Vector3(0.022, 0.026, 0.2), Vector3(x * (half + 0.022), y + 0.004, z), Basis.IDENTITY, 0.008)


## Two wipers resting on the screen: `y`, `z` where they are held, `up` along the glass.
static func _wipers(s: BigShape, half: float, y: float, z: float, up: Vector3) -> void:
	s.paint(BigShape.TRIM, INK * 0.6)
	for x: float in [-0.15, 0.8]:
		var foot := Vector3(x * half, y, z)
		s.bar(foot, foot + (up * 0.14 + Vector3(-0.42, 0, 0)), 0.016)


static func _mirrors(s: BigShape, half: float, z: float, y: float, size := Vector3(0.2, 0.15, 0.1)) -> void:
	for x: float in [-1.0, 1.0]:
		s.paint(BigShape.PAINT).box(size, Vector3(x * (half + size.x * 0.5), y, z), Basis.IDENTITY, 0.03)


static func _bumpers(s: BigShape, z0: float, z1: float, wide: float, y: float, kind := BigShape.TRIM) -> void:
	var c := INK * 1.4 if kind == BigShape.TRIM else SILVER if kind == BigShape.CHROME else Color.WHITE
	for z: float in [z0, z1]:
		var out := signf(z)
		s.paint(kind, c).box(Vector3(wide * 0.97, 0.20, 0.18), Vector3(0, y, z), Basis.IDENTITY, 0.045)
		s.paint(BigShape.TRIM, INK).box(Vector3(wide * 0.90, 0.09, 0.14), Vector3(0, y - 0.12, z - out * 0.01), Basis.IDENTITY, 0.02)
		if kind == BigShape.PAINT:
			s.box(Vector3(wide * 0.975, 0.045, 0.19), Vector3(0, y + 0.01, z), Basis.IDENTITY, 0.012)
		# The number plate: letters are only bars, there is no text to read.
		var at := z + out * 0.098
		s.paint(BigShape.TRIM, Color(0.78, 0.77, 0.72)).box(Vector3(0.40, 0.115, 0.012), Vector3(0, y + 0.012, at), Basis.IDENTITY, 0.0)
		s.paint(BigShape.TRIM, Color(0.05, 0.07, 0.16))
		for k in 6:
			s.box(Vector3(0.034 if k % 3 else 0.022, 0.066, 0.006), Vector3(-0.145 + k * 0.054 + (0.03 if k > 2 else 0.0), y + 0.012, at + out * 0.006), Basis.IDENTITY, 0.0)
	s.paint(BigShape.CHROME, SILVER * 0.7).round_bar(0.032, 0.16, Vector3(wide * 0.30, y - 0.15, z1 + 0.04), Vector3.BACK, 8, 0.0)


static func _wheels_at(axles: Array, half: float, r: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a: float in axles:
		out.append(Vector3(-half, r, a))
		out.append(Vector3(half, r, a))
	return out


## The glass house: dark glass all round, a painted roof, slim pillars, black rubber where glass
## meets paint. `g`: side view of it as [front foot, front top, back top, back foot].
static func _cabin(s: BigShape, g: Array, half0: float, half1: float, pillars: Array) -> void:
	var y0: float = minf(g[0].y, g[3].y)
	var y1: float = g[1].y
	var w := func(y: float) -> float: return lerpf(half0, half1, clampf((y - y0) / (y1 - y0), 0.0, 1.0))
	s.paint(BigShape.GLASS, PANE).profile(PackedVector2Array([g[0], g[3], g[2], g[1]]), w, 0.05, 0.5)
	s.paint(BigShape.PAINT)
	var mid: float = (g[1].x + g[2].x) * 0.5
	s.box(Vector3(half1 * 2.0 + 0.02, 0.08, g[2].x - g[1].x + 0.14), Vector3(0, y1 + 0.02, mid), Basis.IDENTITY, 0.038)
	for x: float in [-1.0, 1.0]:
		# `proud`: how far a bar of this thickness stands out of the glass.
		var foot := func(p: Vector2, thick: float, proud: float) -> Vector3: return Vector3(x * (w.call(p.y) + proud - thick * 0.5), p.y, p.x)
		s.paint(BigShape.PAINT)
		s.bar(foot.call(g[0] + Vector2(0.02, -0.05), 0.07, 0.012), foot.call(g[1], 0.07, 0.012), 0.07, 0.018)
		s.bar(foot.call(g[3] + Vector2(-0.05, -0.05), 0.12, 0.012), foot.call(g[2] + Vector2(-0.02, 0), 0.12, 0.012), 0.12, 0.022)
		s.paint(BigShape.TRIM, INK)
		for z: float in pillars:
			s.bar(foot.call(Vector2(z, y0), 0.07, 0.006), foot.call(Vector2(z, y1), 0.07, 0.006), 0.07)
		s.bar(foot.call(g[0] + Vector2(0.04, 0.012), 0.03, 0.012), foot.call(g[3] + Vector2(-0.04, 0.012), 0.03, 0.012), 0.03)
		s.bar(foot.call(g[1] + Vector2(0, -0.03), 0.03, 0.01), foot.call(g[2] + Vector2(0, -0.03), 0.03, 0.01), 0.03)
	for q: Vector2 in [g[0], g[3]]:
		var half: float = w.call(q.y) - 0.05
		s.bar(Vector3(-half, q.y + 0.012, q.x), Vector3(half, q.y + 0.012, q.x), 0.035)
	var up := Vector3(0, g[1].y - g[0].y, g[1].x - g[0].x).normalized()
	_wipers(s, half0, g[0].y + 0.05, g[0].x + 0.005, up)


## A window in a painted skin: the pane, black rubber round it, and the hole behind it, which is
## cut when the car is done (`CarParts.see_through`). `points` lie a little proud of the skin.
static func _pane(s: BigShape, windows: Array, points: PackedVector3Array, way: Vector3) -> void:
	var out := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	out *= signf(out.dot(way))
	s.paint(BigShape.GLASS, PANE).face(points, out)
	s.paint(BigShape.TRIM, INK)
	var mid := Vector3.ZERO
	for p in points:
		mid += p / points.size()
	var planes: Array[Plane] = []
	var area := AABB(points[0] - out * 0.004, Vector3.ZERO)
	for k in points.size():
		var a := points[k]
		var b := points[(k + 1) % points.size()]
		var n := (b - a).cross(out).normalized()
		n *= signf(n.dot(a - mid))
		planes.append(Plane(n, a))
		area = area.expand(a - out * 0.004).expand(a - out * 0.12)
		s.bar(a, b, 0.032)
	windows.append({"out": out, "planes": planes, "area": area})


static func _sedan() -> Dictionary:
	var s := BigShape.new()
	var ax := [-1.42, 1.40]
	var half := 0.93
	_under(s, -2.02, 2.2, half * 2.0, 0.30, 0.55)
	s.paint(BigShape.PAINT)
	var w := func(y: float) -> float: return half - 0.05 * absf(y - 0.66) - maxf(y - 0.86, 0.0) * 0.35
	s.profile(_side(-2.24, 2.22, 0.30, ax, 0.44, 0.35, [Vector2(2.32, 0.55), Vector2(2.26, 0.98), Vector2(1.70, 1.04), Vector2(0.4, 0.98), Vector2(-0.80, 0.96), Vector2(-1.95, 0.80), Vector2(-2.30, 0.66)]), w, 0.05)
	_cabin(s, [Vector2(-0.92, 0.94), Vector2(-0.12, 1.42), Vector2(0.98, 1.42), Vector2(1.72, 1.02)], 0.85, 0.66, [0.42])
	_lamps(s, -2.28, 2.29, half, 0.61, 0.80, Vector3(0.42, 0.13, 0.06))
	_grille(s, Vector2(0.86, 0.10), 0.61, -2.30, 2)
	_bumpers(s, -2.27, 2.29, half * 2.0, 0.42, BigShape.PAINT)
	var door := PackedVector2Array([Vector2(-0.60, 0.36), Vector2(0.37, 0.36), Vector2(0.37, 1.37), Vector2(-0.20, 1.37), Vector2(-0.60, 1.13)])
	_gap(s, door, w, 0.94)
	_gap(s, PackedVector2Array([Vector2(0.385, 0.36), Vector2(0.90, 0.36), Vector2(0.93, 0.52), Vector2(1.04, 0.68), Vector2(1.20, 0.80), Vector2(1.32, 0.96), Vector2(1.32, 1.2), Vector2(0.385, 1.2)]), w, 0.95)
	_skirts(s, ax, 0.44, 0.35, 0.30, w, false)
	_handle(s, 0.92, 0.22, 0.86)
	_handle(s, 0.92, 1.05, 0.88)
	_mirrors(s, 0.84, -0.62, 1.03)
	return {"body": s.mesh(), "wheel": _wheel(0.35, 0.24), "wheels": _wheels_at(ax, 0.80, 0.35), "wheel_r": 0.35,
		"boxes": [[Vector3(1.86, 0.72, 4.6), Vector3(0, 0.62, 0)], [Vector3(1.5, 0.5, 2.0), Vector3(0, 1.2, 0.4)]],
		"mass": 1400.0, "long": 4.7, "wide": 1.86, "high": 1.47, "fuel": Vector3(0, 0.45, 1.5),
		"door": {"side": door, "belt": 0.95, "skin": w, "house": func(y: float) -> float: return lerpf(0.85, 0.66, clampf((y - 0.94) / 0.48, 0.0, 1.0)), "grip": Vector2(0.22, 0.86), "kg": 90.0},
		"hood": {"z0": -2.12, "z1": -0.96, "half": 0.80, "y": [Vector2(-2.12, 0.735), Vector2(-1.95, 0.80), Vector2(-0.96, 0.937)], "kg": 60.0},
		"cabin": {"z0": -0.95, "z1": 1.62, "half": 0.80, "floor": 0.34, "belt": 0.95, "roof": 1.375, "roof_z": Vector2(-0.12, 0.98), "roof_half": 0.64, "seats": [0.0, 0.95], "dash": -0.72, "sill": true}, "under": 0.79, "seen": [&"cabin"]}


static func _hatch() -> Dictionary:
	var s := BigShape.new()
	var ax := [-1.18, 1.22]
	var half := 0.88
	_under(s, -1.78, 1.85, half * 2.0, 0.32, 0.6)
	s.paint(BigShape.PAINT)
	var w := func(y: float) -> float: return half - 0.05 * absf(y - 0.7) - maxf(y - 0.9, 0.0) * 0.3
	s.profile(_side(-1.86, 1.84, 0.32, ax, 0.42, 0.34, [Vector2(1.94, 0.6), Vector2(1.90, 1.04), Vector2(0.4, 1.04), Vector2(-0.95, 1.0), Vector2(-1.66, 0.86), Vector2(-1.93, 0.68)]), w, 0.05)
	_cabin(s, [Vector2(-1.05, 0.98), Vector2(-0.35, 1.54), Vector2(1.35, 1.54), Vector2(1.86, 1.02)], 0.82, 0.67, [0.35])
	s.paint(BigShape.PAINT).box(Vector3(1.2, 0.05, 0.3), Vector3(0, 1.57, 1.52), Basis.IDENTITY, 0.02)
	_lamps(s, -1.89, 1.93, half, 0.72, 0.88, Vector3(0.36, 0.2, 0.06))
	_grille(s, Vector2(0.80, 0.10), 0.74, -1.90, 2)
	_bumpers(s, -1.89, 1.91, half * 2.0, 0.44)
	var door := PackedVector2Array([Vector2(-0.70, 0.38), Vector2(0.30, 0.38), Vector2(0.30, 1.49), Vector2(-0.38, 1.49), Vector2(-0.70, 1.23)])
	_gap(s, door, w, 0.98)
	_skirts(s, ax, 0.42, 0.34, 0.32, w)
	_handle(s, 0.875, 0.14, 0.92)
	_mirrors(s, 0.80, -0.75, 1.08)
	return {"body": s.mesh(), "wheel": _wheel(0.34, 0.22), "wheels": _wheels_at(ax, 0.76, 0.34), "wheel_r": 0.34,
		"boxes": [[Vector3(1.76, 0.76, 3.84), Vector3(0, 0.68, 0)], [Vector3(1.46, 0.54, 2.3), Vector3(0, 1.3, 0.45)]],
		"mass": 1150.0, "long": 3.9, "wide": 1.76, "high": 1.6, "fuel": Vector3(0, 0.45, 1.2),
		"door": {"side": door, "belt": 0.99, "skin": w, "house": func(y: float) -> float: return lerpf(0.82, 0.67, clampf((y - 0.98) / 0.56, 0.0, 1.0)), "grip": Vector2(0.14, 0.92), "kg": 85.0},
		"hood": {"z0": -1.76, "z1": -1.06, "half": 0.74, "y": [Vector2(-1.76, 0.80), Vector2(-1.66, 0.86), Vector2(-1.06, 0.978)], "kg": 50.0},
		"cabin": {"z0": -1.05, "z1": 1.70, "half": 0.75, "floor": 0.36, "belt": 0.99, "roof": 1.495, "roof_z": Vector2(-0.35, 1.35), "roof_half": 0.65, "seats": [-0.05, 0.85], "dash": -0.82, "sill": true}, "under": 0.86, "seen": [&"cabin"]}


static func _pickup() -> Dictionary:
	var s := BigShape.new()
	var ax := [-1.75, 1.65]
	var half := 1.0
	_under(s, -2.6, 2.6, half * 2.0, 0.44, 0.5)
	s.paint(BigShape.PAINT)
	var w := func(y: float) -> float: return half - 0.03 * absf(y - 0.8)
	s.profile(_side(-2.62, 0.62, 0.42, [ax[0]], 0.53, 0.43, [Vector2(0.62, 1.14), Vector2(-0.95, 1.14), Vector2(-2.3, 1.08), Vector2(-2.68, 0.98)]), w, 0.05)
	_cabin(s, [Vector2(-1.10, 1.12), Vector2(-0.55, 1.80), Vector2(0.52, 1.80), Vector2(0.60, 1.12)], 0.94, 0.78, [])
	# The bed: a floor, two sides, a tail board.
	for x: float in [-1.0, 1.0]:
		var keep := s.at
		s.at = Transform3D(Basis.IDENTITY, Vector3(x * 0.92, 0, 0))
		s.paint(BigShape.PAINT).profile(_side(0.68, 2.66, 0.42, [ax[1]], 0.53, 0.43, [Vector2(2.66, 1.12), Vector2(0.68, 1.12)]), func(_y: float) -> float: return 0.08, 0.02)
		s.at = keep
	s.paint(BigShape.PAINT).box(Vector3(1.8, 0.62, 0.08), Vector3(0, 0.80, 2.64), Basis.IDENTITY, 0.02).box(Vector3(1.8, 0.7, 0.06), Vector3(0, 0.80, 0.70), Basis.IDENTITY, 0.02)
	s.paint(BigShape.TRIM, INK).box(Vector3(1.74, 0.08, 1.95), Vector3(0, 0.76, 1.66), Basis.IDENTITY, 0.0)
	# A tool chest and a spare wheel in it.
	s.paint(BigShape.STEEL, Color(0.5, 0.51, 0.53)).box(Vector3(1.6, 0.36, 0.42), Vector3(0, 0.98, 0.98), Basis.IDENTITY, 0.03)
	s.paint(BigShape.RUBBER, INK).round_bar(0.4, 0.24, Vector3(0.25, 0.92, 1.85), Vector3.UP, 14, 0.05)
	_lamps(s, -2.65, 2.67, half, 0.88, 0.92, Vector3(0.36, 0.24, 0.06))
	_grille(s, Vector2(1.10, 0.24), 0.88, -2.68, 4)
	_bumpers(s, -2.68, 2.72, half * 2.0, 0.52, BigShape.CHROME)
	var door := PackedVector2Array([Vector2(-0.82, 0.52), Vector2(0.46, 0.52), Vector2(0.46, 1.75), Vector2(-0.60, 1.75), Vector2(-0.82, 1.50)])
	_gap(s, door, w, 1.11)
	_skirts(s, ax, 0.53, 0.43, 0.42, w)
	_handle(s, 0.99, 0.34, 1.0)
	_mirrors(s, 0.93, -0.88, 1.24, Vector3(0.24, 0.22, 0.1))
	return {"body": s.mesh(), "wheel": _wheel(0.43, 0.28), "wheels": _wheels_at(ax, 0.86, 0.43), "wheel_r": 0.43,
		"boxes": [[Vector3(2.0, 0.76, 5.36), Vector3(0, 0.80, 0)], [Vector3(1.7, 0.66, 1.5), Vector3(0, 1.48, -0.15)]],
		"mass": 2000.0, "long": 5.4, "wide": 2.0, "high": 1.86, "fuel": Vector3(0, 0.55, 1.4),
		"door": {"side": door, "belt": 1.12, "skin": w, "house": func(y: float) -> float: return lerpf(0.94, 0.78, clampf((y - 1.12) / 0.68, 0.0, 1.0)), "grip": Vector2(0.34, 1.0), "kg": 110.0},
		"hood": {"z0": -2.52, "z1": -1.14, "half": 0.86, "y": [Vector2(-2.52, 1.022), Vector2(-2.3, 1.08), Vector2(-1.14, 1.132)], "kg": 70.0},
		"panels": [{"id": &"tailgate", "box": AABB(Vector3(-0.60, 0.635, 2.56), Vector3(1.20, 0.49, 0.16)), "out": Vector3(0, 0, 1), "face": 2.68, "at": Vector3(0, 1.0, 2.68), "kg": 45.0}],
		"cabin": {"z0": -1.12, "z1": 0.58, "half": 0.88, "floor": 0.50, "belt": 1.12, "roof": 1.755, "roof_z": Vector2(-0.55, 0.52), "roof_half": 0.76, "seats": [0.05], "dash": -0.90, "sill": true}, "under": 0.88, "seen": [&"cabin"]}


static func _van() -> Dictionary:
	var s := BigShape.new()
	var ax := [-1.70, 1.62]
	var half := 1.02
	_under(s, -2.55, 2.6, half * 2.0, 0.40, 0.6)
	s.paint(BigShape.PAINT)
	var w := func(y: float) -> float: return half - 0.03 * absf(y - 0.9) - maxf(y - 1.2, 0.0) * 0.10
	s.profile(_side(-2.58, 2.62, 0.40, ax, 0.47, 0.38, [Vector2(2.66, 2.20), Vector2(2.54, 2.34), Vector2(-1.05, 2.34), Vector2(-1.35, 2.20), Vector2(-2.10, 1.24), Vector2(-2.58, 1.02)]), w, 0.07)
	# Windscreen and front side windows, and two in the back.
	var windows := []
	_pane(s, windows, PackedVector3Array([Vector3(-0.80, 1.30, -2.065), Vector3(0.80, 1.30, -2.065), Vector3(0.72, 2.10, -1.44), Vector3(-0.72, 2.10, -1.44)]), Vector3(0, 0.6, -1))
	for x: float in [-1.0, 1.0]:
		var o := x * 0.008
		_pane(s, windows, PackedVector3Array([Vector3(x * w.call(1.28) + o, 1.28, -1.88), Vector3(x * w.call(1.28) + o, 1.28, -0.78), Vector3(x * w.call(2.02) + o, 2.02, -0.78), Vector3(x * w.call(2.02) + o, 2.02, -1.30)]), Vector3(x, 0, 0))
		_pane(s, windows, PackedVector3Array([Vector3(x * 0.12, 1.35, 2.668), Vector3(x * 0.80, 1.35, 2.668), Vector3(x * 0.76, 2.0, 2.668), Vector3(x * 0.12, 2.0, 2.668)]), Vector3(0, 0, 1))
	s.paint(BigShape.TRIM, INK).box(Vector3(0.02, 1.7, 0.02), Vector3(0, 1.4, 2.66), Basis.IDENTITY, 0.0)
	var door := PackedVector2Array([Vector2(-0.70, 0.48), Vector2(0.52, 0.48), Vector2(0.52, 2.18), Vector2(-0.70, 2.18)])
	_gap(s, door, w, 5.0)
	_gap(s, PackedVector2Array([Vector2(-1.22, 0.48), Vector2(-0.74, 0.48), Vector2(-0.74, 2.10), Vector2(-1.38, 2.10), Vector2(-1.92, 1.24), Vector2(-1.92, 0.88), Vector2(-1.70, 0.88), Vector2(-1.36, 0.74)]), w, 1.24)
	_skirts(s, ax, 0.47, 0.38, 0.40, w)
	_wipers(s, 0.9, 1.34, -2.06, Vector3(0, 0.79, 0.61))
	s.paint(BigShape.TRIM, INK)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.04, 0.05, 3.2), Vector3(x * 1.012, 1.16, 0.95), Basis.IDENTITY, 0.0)
	_handle(s, 1.02, -0.9, 1.05)
	_handle(s, 1.02, 0.4, 1.05)
	s.paint(BigShape.STEEL, Color(0.5, 0.51, 0.53))
	for z: float in [-0.7, 0.8, 2.2]:
		s.bar(Vector3(-0.8, 2.44, z), Vector3(0.8, 2.44, z), 0.06)
	for x: float in [-0.7, 0.7]:
		s.bar(Vector3(x, 2.46, -0.8), Vector3(x, 2.46, 2.3), 0.05)
	_lamps(s, -2.60, 2.66, half, 0.84, 1.0, Vector3(0.34, 0.26, 0.06))
	_grille(s, Vector2(1.05, 0.22), 0.82, -2.61)
	_bumpers(s, -2.60, 2.66, half * 2.0, 0.5)
	_mirrors(s, 0.99, -1.62, 1.42, Vector3(0.22, 0.32, 0.1))
	return {"body": s.mesh(), "wheel": _wheel(0.38, 0.26), "wheels": _wheels_at(ax, 0.88, 0.38), "wheel_r": 0.38,
		"boxes": [[Vector3(2.04, 0.94, 5.24), Vector3(0, 0.87, 0.04)], [Vector3(1.94, 1.0, 4.1), Vector3(0, 1.84, 0.6)]],
		"mass": 2400.0, "long": 5.3, "wide": 2.04, "high": 2.46, "fuel": Vector3(0, 0.55, 1.4),
		"door": {"side": door, "belt": 2.18, "skin": w, "house": w, "grip": Vector2(0.4, 1.05), "kg": 130.0},
		"cabin": {"z0": -0.75, "z1": 2.5, "half": 0.90, "floor": 0.46, "belt": 2.2, "roof": 2.25, "roof_z": Vector2(-0.75, 2.5), "roof_half": 0.90, "seats": [], "dash": -9.0, "cargo": true}, "under": 0.94,
		"cab": {"z0": -2.0, "z1": -0.76, "half": 0.90, "floor": 0.95, "belt": 1.28, "lintel": 2.02, "roof": 2.25, "roof_z": Vector2(-1.35, -0.76), "roof_half": 0.90, "seats": [-1.32], "dash": -1.85},
		"seen": [&"cabin"], "windows": windows}


static func _truck() -> Dictionary:
	var s := BigShape.new()
	var ax := [-2.55, 2.10]
	var half := 1.18
	s.paint(BigShape.TRIM, INK)
	for x: float in [-0.45, 0.45]:
		s.box(Vector3(0.16, 0.3, 7.0), Vector3(x, 0.78, 0.3), Basis.IDENTITY, 0.0)
	for z: float in ax:
		s.box(Vector3(1.7, 0.18, 0.18), Vector3(0, 0.5, z), Basis.IDENTITY, 0.0)
	s.box(Vector3(0.6, 0.5, 1.1), Vector3(0.9, 0.72, -0.6), Basis.IDENTITY, 0.05).box(Vector3(0.5, 0.45, 0.8), Vector3(-0.92, 0.72, -0.7), Basis.IDENTITY, 0.05)
	# The cab.
	s.paint(BigShape.PAINT)
	var w := func(y: float) -> float: return half - maxf(y - 1.3, 0.0) * 0.08
	s.profile(_side(-3.72, -1.60, 0.50, [ax[0]], 0.60, 0.50, [Vector2(-1.60, 2.62), Vector2(-3.05, 2.62), Vector2(-3.46, 1.50), Vector2(-3.74, 1.30)]), w, 0.07)
	var windows := []
	_pane(s, windows, PackedVector3Array([Vector3(-0.96, 1.58, -3.445), Vector3(0.96, 1.58, -3.445), Vector3(0.88, 2.46, -3.125), Vector3(-0.88, 2.46, -3.125)]), Vector3(0, 0.3, -1))
	for x: float in [-1.0, 1.0]:
		var o := x * 0.01
		_pane(s, windows, PackedVector3Array([Vector3(x * w.call(1.55) + o, 1.55, -3.30), Vector3(x * w.call(1.55) + o, 1.55, -1.95), Vector3(x * w.call(2.36) + o, 2.36, -1.95), Vector3(x * w.call(2.36) + o, 2.36, -3.02)]), Vector3(x, 0, 0))
	# The box behind it.
	s.paint(BigShape.PAINT, Color(0.86, 0.85, 0.81)).box(Vector3(2.42, 2.5, 5.2), Vector3(0, 2.24, 1.25), Basis.IDENTITY, 0.06)
	s.paint(BigShape.STEEL, Color(0.6, 0.6, 0.61))
	for z: float in [-1.36, 3.86]:
		for x: float in [-1.0, 1.0]:
			s.box(Vector3(0.09, 2.52, 0.09), Vector3(x * 1.19, 2.24, z), Basis.IDENTITY, 0.01)
		s.box(Vector3(2.44, 0.09, 0.09), Vector3(0, 3.47, z), Basis.IDENTITY, 0.01).box(Vector3(2.44, 0.09, 0.09), Vector3(0, 1.02, z), Basis.IDENTITY, 0.01)
	s.paint(BigShape.PAINT)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.012, 0.5, 4.9), Vector3(x * 1.214, 1.65, 1.25), Basis.IDENTITY, 0.0)
	s.paint(BigShape.TRIM, INK)
	for k in 7:
		s.box(Vector3(2.1, 0.02, 0.03), Vector3(0, 1.3 + k * 0.3, 3.87), Basis.IDENTITY, 0.0)
	_lamps(s, -3.73, 3.88, half, 0.92, 0.84, Vector3(0.34, 0.24, 0.06))
	_grille(s, Vector2(1.25, 0.38), 1.0, -3.76, 5)
	_bumpers(s, -3.76, 3.86, half * 2.0, 0.62)
	_gap(s, PackedVector2Array([Vector2(-3.05, 1.16), Vector2(-1.98, 1.16), Vector2(-1.98, 2.40), Vector2(-3.00, 2.40), Vector2(-3.05, 2.34)]), w, 1.54)
	_skirts(s, [ax[0]], 0.60, 0.50, 0.50, w)
	_wipers(s, 1.0, 1.60, -3.45, Vector3(0, 0.94, 0.34))
	_handle(s, 1.18, -2.1, 1.4)
	_mirrors(s, 1.14, -3.2, 1.9, Vector3(0.2, 0.55, 0.12))
	var wheels := _wheels_at(ax, 1.0, 0.5)
	return {"body": s.mesh(), "wheel": _wheel(0.5, 0.34), "wheels": wheels, "wheel_r": 0.5,
		"boxes": [[Vector3(2.36, 2.1, 2.15), Vector3(0, 1.57, -2.65)], [Vector3(2.42, 2.9, 5.2), Vector3(0, 2.05, 1.25)]],
		"mass": 5200.0, "long": 7.6, "wide": 2.42, "high": 3.5, "fuel": Vector3(0.9, 0.7, -0.6),
		"door": {"side": PackedVector2Array([Vector2(-3.05, 1.16), Vector2(-1.98, 1.16), Vector2(-1.98, 2.40), Vector2(-3.00, 2.40), Vector2(-3.05, 2.34)]), "belt": 1.55, "skin": w, "house": w, "grip": Vector2(-2.1, 1.4), "kg": 120.0},
		"panels": [{"id": &"rollerdoor", "box": AABB(Vector3(-1.09, 1.10, 3.74), Vector3(2.18, 2.30, 0.18)), "out": Vector3(0, 0, 1), "face": 3.85, "at": Vector3(0, 1.45, 3.88), "kg": 160.0, "room": true}],
		"hold": {"z0": -1.30, "z1": 3.80, "half": 1.15, "low": 1.04, "top": 3.42},
		"cabin": {"z0": -3.3, "z1": -1.68, "half": 1.04, "floor": 1.05, "belt": 1.55, "lintel": 2.36, "roof": 2.55, "roof_z": Vector2(-3.0, -1.68), "roof_half": 0.98, "seats": [-2.1], "dash": -3.05}, "under": -1.0, "seen": [&"cabin"], "windows": windows}


static func _bus() -> Dictionary:
	var s := BigShape.new()
	var ax := [-3.2, 2.9]
	var half := 1.25
	_under(s, -5.2, 5.2, half * 2.0, 0.42, 0.7)
	s.paint(BigShape.PAINT)
	var w := func(y: float) -> float: return half - maxf(y - 2.6, 0.0) * 0.25
	s.profile(_side(-5.22, 5.22, 0.40, ax, 0.60, 0.50, [Vector2(5.26, 2.9), Vector2(5.05, 3.08), Vector2(-4.95, 3.08), Vector2(-5.16, 2.92), Vector2(-5.30, 1.2)]), w, 0.08, 0.6)
	# One dark band of windows, painted posts between them.
	var windows := []
	for x: float in [-1.0, 1.0]:
		_pane(s, windows, PackedVector3Array([Vector3(x * 1.258, 1.42, -4.95), Vector3(x * 1.258, 1.42, 4.95), Vector3(x * 1.258, 2.54, 4.95), Vector3(x * 1.258, 2.54, -4.95)]), Vector3(x, 0, 0))
	_pane(s, windows, PackedVector3Array([Vector3(-1.1, 1.15, -5.315), Vector3(1.1, 1.15, -5.315), Vector3(1.06, 2.72, -5.215), Vector3(-1.06, 2.72, -5.215)]), Vector3(0, 0, -1))
	_pane(s, windows, PackedVector3Array([Vector3(-0.95, 1.7, 5.262), Vector3(0.95, 1.7, 5.262), Vector3(0.95, 2.6, 5.268), Vector3(-0.95, 2.6, 5.268)]), Vector3(0, 0, 1))
	s.paint(BigShape.PAINT)
	for x: float in [-1.0, 1.0]:
		for z: float in [-3.4, -1.9, -0.4, 1.1, 2.6, 4.1]:
			s.box(Vector3(0.05, 1.14, 0.12), Vector3(x * 1.247, 1.98, z), Basis.IDENTITY, 0.0)
	# Doors on the right side, a stripe, vents on the roof, the line's number.
	s.paint(BigShape.TRIM, INK)
	# (The front one ahead of the wheel.)
	for z: float in [-5.0, 0.35]:
		s.box(Vector3(0.03, 2.05, 0.03), Vector3(1.262, 1.5, z), Basis.IDENTITY, 0.0).box(Vector3(0.03, 2.05, 0.03), Vector3(1.262, 1.5, z + 1.1), Basis.IDENTITY, 0.0)
	s.paint(BigShape.PAINT, Color(0.92, 0.90, 0.84))
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.02, 0.16, 10.2), Vector3(x * 1.25, 1.22, 0), Basis.IDENTITY, 0.0)
	s.box(Vector3(1.7, 0.24, 2.2), Vector3(0, 3.18, 1.8), Basis.IDENTITY, 0.08).box(Vector3(1.3, 0.16, 1.2), Vector3(0, 3.14, -2.2), Basis.IDENTITY, 0.06)
	s.paint(BigShape.LIGHT, AMBER, 3.5)
	for k in 9:
		s.box(Vector3(0.07, 0.13, 0.02), Vector3(-0.55 + k * 0.13 + (0.06 if k > 2 else 0.0), 2.84, -5.225), Basis.IDENTITY, 0.0)
	_lamps(s, -5.30, 5.26, half, 0.82, 0.95, Vector3(0.36, 0.22, 0.06))
	_bumpers(s, -5.30, 5.28, half * 2.0, 0.55)
	_skirts(s, ax, 0.60, 0.50, 0.40, w)
	_wipers(s, 1.1, 1.20, -5.325, Vector3(0, 1.0, 0.06))
	_mirrors(s, 1.2, -5.15, 2.2, Vector3(0.2, 0.5, 0.12))
	return {"body": s.mesh(), "wheel": _wheel(0.5, 0.32), "wheels": _wheels_at(ax, 1.08, 0.5), "wheel_r": 0.5,
		"boxes": [[Vector3(2.5, 2.66, 10.5), Vector3(0, 1.75, 0)]],
		"mass": 9000.0, "long": 10.6, "wide": 2.5, "high": 3.3, "fuel": Vector3(0, 0.6, 3.6),
		"panels": [
			{"id": &"busdoor_front", "box": AABB(Vector3(1.10, 0.52, -4.98), Vector3(0.25, 2.0, 1.06)), "out": Vector3(1, 0, 0), "face": 1.25, "at": Vector3(1.27, 1.3, -4.45), "kg": 110.0, "room": true, "pane": 1.42},
			{"id": &"busdoor_middle", "box": AABB(Vector3(1.10, 0.52, 0.37), Vector3(0.25, 2.0, 1.06)), "out": Vector3(1, 0, 0), "face": 1.25, "at": Vector3(1.27, 1.3, 0.90), "kg": 110.0, "room": true, "pane": 1.42}],
		"hold": {"z0": -5.0, "z1": 5.0, "half": 1.17, "low": 1.08, "top": 2.98, "sill": 1.40, "lintel": 2.55,
			"driver": {"z0": -5.0, "z1": -4.0, "half": 1.16, "floor": 1.085, "belt": 1.36, "roof": 2.975, "roof_z": Vector2(-5.0, -4.0), "roof_half": 1.16, "seats": [-4.45], "dash": -4.95}, "seats": [-2.9, -2.0, -1.1, -0.2, 2.0, 2.9, 3.8, 4.6]},
		"seen": [&"hold"], "windows": windows}
