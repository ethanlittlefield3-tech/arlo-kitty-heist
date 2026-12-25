class_name CityMural extends RefCounted
## Big paintings on blind walls. A picture is a list of flat shapes over the whole wall, in metres;
## every wall piece gets the part of it that falls on it, so the painting breaks with the wall.

const NIGHT := Color(0.10, 0.23, 0.27)
const TEAL := Color(0.17, 0.42, 0.45)
const CREAM := Color(1.0, 0.92, 0.76)
const SUN := Color(1.0, 0.56, 0.20)
const RED := Color(0.74, 0.20, 0.11)
const DUSK := Color(0.42, 0.16, 0.18)

static func circle(c: Vector2, r: float, n := 40) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n: o.append(c + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r)
	return o

static func rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array: return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])

static func ring(c: Vector2, r0: float, r1: float, a0: float, a1: float, n := 18) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n + 1: var a := lerpf(a0, a1, float(i) / n); o.append(c + Vector2(cos(a), sin(a)) * r1)
	for i in n + 1: var a := lerpf(a1, a0, float(i) / n); o.append(c + Vector2(cos(a), sin(a)) * r0)
	return o

## A kestrel with its wings up, `s` = half its span, head to the right.
static func bird(at: Vector2, s: float, flip := 1.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q in [[1.05, 0.02], [0.92, 0.14], [0.70, 0.15], [0.52, 0.10], [0.44, 0.34], [0.20, 0.70], [-0.18, 1.02], [-0.62, 1.18], [-0.44, 0.92], [-0.66, 0.90], [-0.42, 0.68], [-0.60, 0.62], [-0.32, 0.46], [-0.40, 0.36], [-0.10, 0.20], [-0.42, 0.02], [-1.02, -0.22], [-0.98, -0.40], [-0.60, -0.36], [-0.12, -0.20], [0.16, -0.34], [0.30, -0.62], [0.22, -1.00], [0.44, -0.74], [0.46, -0.96], [0.60, -0.62], [0.68, -0.80], [0.70, -0.42], [0.62, -0.14], [0.82, -0.04], [0.96, -0.06]]: o.append(at + Vector2(q[0] * flip, q[1]) * s)
	return o

## The picture for a wall `w` wide and `h` high: [[color, shape] ...], painted in this order.
static func picture(kind: int, w: float, h: float) -> Array:
	var p := []
	match kind:
		0:                                       # sun over the bay, and the bird
			p.append([NIGHT, rect(0, 0, w, h)]); p.append([TEAL, rect(0, 0, w, h * 0.52)])
			var c := Vector2(w * 0.5, h * 0.60)
			for i in 3: p.append([[DUSK, RED, SUN][i], circle(c, [6.9, 5.9, 4.9][i])])
			for i in 5: p.append([NIGHT if i < 2 else TEAL, rect(0, c.y - 5.6 + i * 1.02, w, c.y - 5.6 + i * 1.02 + 0.62 - i * 0.10)])
			for i in 6: p.append([[CREAM, SUN, RED, DUSK, NIGHT, CREAM][i], rect(0, 9.6 - i * 1.45, w, 10.6 - i * 1.45)])
			p.append([CREAM, bird(Vector2(w * 0.50, h * 0.66), 4.7)]); p.append([NIGHT, circle(Vector2(w * 0.50 + 4.15, h * 0.66 + 0.33), 0.20, 10)])
		1:                                       # four bands that climb, turn and leave
			p.append([CREAM, rect(0, 0, w, h)])
			for i in 4:
				var c: Color = [NIGHT, TEAL, SUN, RED][i]; var x := 1.0 + i * 1.5; var turn := Vector2(w - 1.0, h * 0.52); var r := turn.x - x
				p.append([c, rect(x, 0, x + 1.5, turn.y)]); p.append([c, ring(turn, r - 1.5, r, PI, PI / 2)]); p.append([c, rect(turn.x, turn.y + r - 1.5, w, turn.y + r)])
			p.append([SUN, circle(Vector2(w - 4.2, h * 0.30), 2.9)]); p.append([NIGHT, bird(Vector2(4.6, h * 0.90), 2.6)])
	return p

## The wall piece at `cell` (its lower left corner on the wall, looking at it) with its part of the picture.
static func piece(kind: int, wall: Vector2, cell: Rect2, t: float) -> StringName:
	var id := StringName("mural_%d_%d_%d" % [kind, roundi(cell.position.x * 10), roundi(cell.position.y * 10)])
	if CityKit.has(id): return id
	var m := CityMesher.new(); m.mat(&"board", CityKit.PALE).block(Vector3(0, cell.size.y / 2, 0), Vector3(cell.size.x, cell.size.y, t), 0.0)
	var edge := rect(cell.position.x, cell.position.y, cell.end.x, cell.end.y); var o := Vector2(cell.get_center().x, cell.position.y); var n := 0
	for q in picture(kind, wall.x, wall.y):
		n += 1; m.mat(&"board", q[0])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(q[1], edge):
			if part.size() < 3: continue
			var tr := Geometry2D.triangulate_polygon(part); var base := m.b.v.size(); var z := t / 2 + 0.003 * n
			for v in part: m.vert(Vector3(v.x - o.x, v.y - o.y, z), Vector3.BACK)
			for i in range(0, tr.size(), 3):
				var a := part[tr[i]]; var b := part[tr[i + 1]]; var c := part[tr[i + 2]]; var ccw := (b - a).cross(c - a) > 0.0
				m.b.i.append_array([base + tr[i], base + tr[i + 2], base + tr[i + 1]] if ccw else [base + tr[i], base + tr[i + 1], base + tr[i + 2]])
	return CityKit.put(m.piece(id, &"concrete", 4200.0, 180.0, Vector3i(5, 4, 1)))
