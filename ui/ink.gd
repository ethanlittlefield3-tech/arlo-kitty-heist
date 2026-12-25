class_name Ink
extends RefCounted
## Flat, chunky shapes with clean edges, for everything the display and the menus draw. Godot's own
## polygons have jagged edges; these carry a soft rim one pixel wide. All shapes of a Control go to
## the card as one batch: collect them, then `put(self)` inside `_draw`.
##
## Every shape can have a dark edge (`edge` pixels of SOOT round it), so it reads on a bright sky
## and on a dark wall alike. Shapes must be convex; `path` and `ring` make long and bent ones.

const SOOT := Color(0.075, 0.062, 0.055, 0.62)

var soft := 1.0                      ## width of the soft rim
var _p := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func clear() -> Ink:
	_p.clear()
	_c.clear()
	_i.clear()
	return self

func put(on: CanvasItem) -> void:
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _i, _p, _c)

func is_empty() -> bool:
	return _i.is_empty()

## A convex shape, corners in order (either way round).
func poly(pts: PackedVector2Array, col: Color, edge := 0.0) -> void:
	var n := pts.size()
	if n < 3 or col.a <= 0.002:
		return
	if edge > 0.0:
		poly(grown(pts, edge), Color(SOOT, SOOT.a * col.a))
	var way := 1.0 if _area(pts) > 0.0 else -1.0
	var at := _p.size()
	var clear_col := Color(col, 0.0)
	var h := soft * 0.5
	for k in n:
		var o := _corner(pts[(k + n - 1) % n], pts[k], pts[(k + 1) % n]) * way
		_p.append(pts[k] - o * h)
		_c.append(col)
		_p.append(pts[k] + o * h)
		_c.append(clear_col)
	for k in range(1, n - 1):
		_i.append_array([at, at + k * 2, at + k * 2 + 2])
	for k in n:
		var a := at + k * 2
		var b := at + ((k + 1) % n) * 2
		_i.append_array([a, a + 1, b + 1, a, b + 1, b])

## A box with cut corners. `cut` 0 is a plain box; `lean` pushes the top edge to the right.
func box(r: Rect2, cut: float, col: Color, edge := 0.0, lean := 0.0) -> void:
	poly(box_points(r, cut, lean), col, edge)

static func box_points(r: Rect2, cut: float, lean := 0.0) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	var c := minf(cut, minf(r.size.x, r.size.y) * 0.5)
	var pts: PackedVector2Array
	if c <= 0.01:
		pts = [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	else:
		pts = [Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
			Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)]
	if lean != 0.0:
		for k in pts.size():
			pts[k].x += lean * (b.y - pts[k].y) / maxf(r.size.y, 0.001)
	return pts

## A straight stroke with square ends.
func stroke(a: Vector2, b: Vector2, width: float, col: Color, edge := 0.0) -> void:
	if a.is_equal_approx(b):
		return
	var n := (b - a).normalized().orthogonal() * width * 0.5
	poly([a + n, b + n, b - n, a - n], col, edge)

## A stroke through several points, with sharp corners.
func path(pts: PackedVector2Array, width: float, col: Color, edge := 0.0, closed := false) -> void:
	if edge > 0.0:
		_path(pts, width + edge * 2.0, Color(SOOT, SOOT.a * col.a), closed, edge)
	_path(pts, width, col, closed, 0.0)

func _path(pts: PackedVector2Array, width: float, col: Color, closed: bool, longer: float) -> void:
	var n := pts.size()
	if n < 2 or col.a <= 0.002:
		return
	var q := pts.duplicate()
	if not closed and longer > 0.0:
		q[0] += (q[0] - q[1]).normalized() * longer
		q[n - 1] += (q[n - 1] - q[n - 2]).normalized() * longer
	var at := _p.size()
	var none := Color(col, 0.0)
	var h := width * 0.5
	for k in n:
		var o: Vector2
		if closed or (k > 0 and k < n - 1):
			o = _corner(q[(k + n - 1) % n], q[k], q[(k + 1) % n])
		elif k == 0:
			o = (q[1] - q[0]).normalized().orthogonal()
		else:
			o = (q[n - 1] - q[n - 2]).normalized().orthogonal()
		_p.append_array([q[k] - o * (h + soft * 0.5), q[k] - o * (h - soft * 0.5), q[k] + o * (h - soft * 0.5), q[k] + o * (h + soft * 0.5)])
		_c.append_array([none, col, col, none])
	for k in (n if closed else n - 1):
		var a := at + k * 4
		var b := at + ((k + 1) % n) * 4
		for s in 3:
			_i.append_array([a + s, a + s + 1, b + s + 1, a + s, b + s + 1, b + s])

## A piece of a ring, from one angle to another (radians, 0 = right, clockwise).
func ring(at: Vector2, radius: float, width: float, from: float, to: float, col: Color, edge := 0.0) -> void:
	if absf(to - from) < 0.002 or col.a <= 0.002:
		return
	var full := absf(to - from) > TAU - 0.01
	var steps := clampi(int(absf(to - from) * radius / 7.0) + 2, 3, 64)
	var pts := PackedVector2Array()
	for k in (steps if full else steps + 1):
		pts.append(at + Vector2.from_angle(lerpf(from, to, float(k) / steps)) * radius)
	path(pts, width, col, edge, full)

## A bow bent round `at`, thick in its middle and running out to nothing at both ends. It bulges outward.
func bow(at: Vector2, radius: float, thick: float, way: float, half: float, col: Color, edge := 0.0) -> void:
	if edge > 0.0:
		_bow(at, radius - edge, thick + edge * 2.0, way, half + edge * 4.0 / radius, Color(SOOT, SOOT.a * col.a))
	_bow(at, radius, thick, way, half, col)

func _bow(at: Vector2, radius: float, thick: float, way: float, half: float, col: Color) -> void:
	if col.a <= 0.002:
		return
	var steps := clampi(int(half * 2.0 * radius / 9.0), 6, 48)
	var none := Color(col, 0.0)
	var from := _p.size()
	var h := soft * 0.5
	for k in steps + 1:
		var u := 2.0 * k / steps - 1.0
		var d := Vector2.from_angle(way + half * u)
		var out := radius + thick * (1.0 - u * u)
		_p.append_array([at + d * (radius - h), at + d * (radius + h), at + d * maxf(out - h, radius), at + d * (out + h)])
		_c.append_array([none, col, col, none])
	for k in steps:
		var a := from + k * 4
		for s in 3:
			_i.append_array([a + s, a + s + 1, a + s + 5, a + s, a + s + 5, a + s + 4])

func disc(at: Vector2, radius: float, col: Color, edge := 0.0, steps := 0) -> void:
	var n := steps if steps > 2 else clampi(int(radius * 0.9) + 8, 8, 48)
	var pts := PackedVector2Array()
	for k in n:
		pts.append(at + Vector2.from_angle(TAU * k / n) * radius)
	poly(pts, col, edge)

## A wedge that points along `dir`: `at` is its tip.
func wedge(at: Vector2, dir: Vector2, length: float, width: float, col: Color, edge := 0.0, notch := 0.0) -> void:
	var d := dir.normalized()
	var s := d.orthogonal() * width * 0.5
	var back := at - d * length
	if notch <= 0.0:
		poly([at, back + s, back - s], col, edge)
		return
	if edge > 0.0:
		var dark := Color(SOOT, SOOT.a * col.a)
		path([back + s, at, back - s], notch + edge * 2.0, dark)
	path([back + s, at, back - s], notch, col)

# ---------------------------------------------------------------- sums

## The same convex shape, `by` pixels bigger all round.
static func grown(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	var way := 1.0 if _area(pts) > 0.0 else -1.0
	var n := pts.size()
	var out := PackedVector2Array()
	for k in n:
		out.append(pts[k] + _corner(pts[(k + n - 1) % n], pts[k], pts[(k + 1) % n]) * way * by)
	return out

## The way a corner moves when both its sides move one pixel out (to the left of the walk).
static func _corner(before: Vector2, at: Vector2, after: Vector2) -> Vector2:
	var a := (at - before).normalized()
	var b := (after - at).normalized()
	if a == Vector2.ZERO:
		a = b
	if b == Vector2.ZERO:
		b = a
	var na := Vector2(a.y, -a.x)
	var nb := Vector2(b.y, -b.x)
	var m := na + nb
	var l := m.length_squared()
	if l < 0.02:
		return na
	return m * minf(2.0 / l, 2.5)

static func _area(pts: PackedVector2Array) -> float:
	var s := 0.0
	for k in pts.size():
		s += pts[k].cross(pts[(k + 1) % pts.size()])
	return s
