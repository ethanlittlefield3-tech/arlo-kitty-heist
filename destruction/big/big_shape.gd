class_name BigShape
extends RefCounted
## Makes chunky steel shapes out of a few calls: beveled boxes, bars, wheels and cut-out profiles
## (a car body is one). Everything ends in one mesh with one material, `big.gdshader`.
##
##   var s := BigShape.new()
##   s.paint(BigShape.PAINT, Color.WHITE)          # what the next shapes are made of
##   s.box(Vector3(2, 1, 4), Vector3(0, 0.5, 0))
##   var mesh := s.mesh()
##
## In the mesh: COLOR.rgb = colour, COLOR.a = wear (1 on edges), UV2.x = what it is made of,
## UV2.y = how much it glows, below 0 for what is inside a car (seen through its windows).

enum { NEAR = 1, FAR = 2, FARTHER = 4 }
enum { PAINT, STEEL, RUBBER, GLASS, LIGHT, CONCRETE, WOOD, TRIM, CHROME }

static var _material: ShaderMaterial
static var _pane: ShaderMaterial

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _i := PackedInt32Array()
var _far := PackedInt32Array()      # the same from 40 m: no cut edges, half as round
var _farther := PackedInt32Array()  # and from 90 m: nothing thinner than a roof post
var _to := NEAR | FAR | FARTHER     # which of the three what comes next goes into
var _kind := PAINT
var _color := Color.WHITE
var _glow := 0.0
var at := Transform3D.IDENTITY      ## Everything added is moved by this.
var inside := false                 ## What comes next is inside a car: darker, and never cut with its skin.


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://destruction/big/big.gdshader")
	return _material


static func pane() -> ShaderMaterial:
	if _pane == null:
		_pane = ShaderMaterial.new()
		_pane.shader = preload("res://destruction/big/pane.gdshader")
	return _pane


## A car's mesh: its windows are a small surface of their own, glass one can look through. The
## arrays it keeps (`MeshCut.arrays`) have everything, so it can be cut and dented like any other.
## `parts`: what `split` made of the arrays, when another thread did that already.
static func car_mesh(a: Array, parts: Array = [], from_afar: Array = []) -> ArrayMesh:
	if parts.is_empty():
		parts = split(a)
	var solid := a.duplicate()
	solid[Mesh.ARRAY_INDEX] = parts[0]
	# The panes are a surface of their own, from afar too.
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var bare: Array = []
	for l: PackedInt32Array in from_afar:
		var some := PackedInt32Array()
		for i in range(0, l.size(), 3):
			if int(u[l[i]].x + 0.5) != GLASS:
				some.append_array(l.slice(i, i + 3))
		bare.append(some)
	var m := MeshCut.mesh(solid, material(), bare)
	m.set_meta(MeshCut.KEEP[0], a)
	var glass: Array = parts[1]
	if not (glass[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, glass)
		m.surface_set_material(1, pane())
		m.set_meta(MeshCut.KEEP[1], glass)
	return m


## [the triangles that are no window, the windows as arrays of their own].
static func split(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var solid := PackedInt32Array()
	var g := BigShape.new()
	var run := 0
	for i in range(0, idx.size(), 3):
		if int(u[idx[i]].x + 0.5) != GLASS:
			continue
		solid.append_array(idx.slice(run, i))
		run = i + 3
		for k in 3:
			var j := idx[i + k]
			g._i.append(g._v.size())
			g._v.append(v[j])
			g._n.append(n[j])
			g._c.append(c[j])
			g._u.append(u[j])
	solid.append_array(idx.slice(run))
	return [solid, g.arrays()]


func paint(kind: int, color := Color.WHITE, glow := 0.0) -> BigShape:
	_kind = kind
	_color = color
	_glow = glow
	return self


func mesh() -> ArrayMesh:
	return MeshCut.mesh(arrays(), material(), simpler())


## The same as plain arrays, to be added to another mesh.
func arrays() -> Array:
	return MeshCut.pack(_v, _n, _c, _u, _i)


## The lists of triangles for looking at it from 40 and from 90 m.
func simpler() -> Array:
	return [_far, _farther]


## Leaves out of what comes next what is too thin to be seen from afar. `middle`: the middle one of
## its three sizes. Answers what `_to` was.
func _thin(middle: float) -> int:
	var was := _to
	if _kind != LIGHT and _kind != GLASS:
		if middle < 0.05:
			_to &= NEAR
		elif middle < 0.065:        # (the posts of a roof have 0.07)
			_to &= NEAR | FAR
	return was


func _put(ids: PackedInt32Array) -> void:
	if _to & NEAR:
		_i.append_array(ids)
	if _to & FAR:
		_far.append_array(ids)
	if _to & FARTHER:
		_farther.append_array(ids)


static func _middle(a: float, b: float, c: float) -> float:
	return a + b + c - minf(a, minf(b, c)) - maxf(a, maxf(b, c))


# ---------------------------------------------------------------- triangles

func _vert(p: Vector3, n: Vector3, wear := 0.0) -> int:
	_v.append(at * p)
	_n.append((at.basis * n).normalized())
	_c.append(Color(_color.r, _color.g, _color.b, wear))
	_u.append(Vector2(_kind, -1.0 - _glow if inside else _glow))
	return _v.size() - 1


## A flat face through three or more points. `out` tells which side is the front.
func face(points: PackedVector3Array, out: Vector3, wear := 0.0) -> void:
	var n := Vector3.ZERO
	for k in points.size():
		var a := points[k]
		var b := points[(k + 1) % points.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	n = n.normalized()
	var turn := n.dot(out) < 0.0
	if turn:
		n = -n
	var first := -1
	var last := -1
	for k in points.size():
		var i := _vert(points[k], n, wear)
		if k == 0:
			first = i
		elif k >= 2:
			_tri(first, last, i, turn)
		last = i


## Godot draws clockwise faces.
func _tri(a: int, b: int, c: int, turn: bool) -> void:
	_put(PackedInt32Array([a, b, c]) if turn else PackedInt32Array([a, c, b]))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, wear := 0.0) -> void:
	face(PackedVector3Array([a, b, c, d]), out, wear)


# ---------------------------------------------------------------- shapes

## A box with cut edges. `taper` makes the top smaller (x and z share of the bottom).
func box(size: Vector3, mid := Vector3.ZERO, turn := Basis.IDENTITY, bevel := 0.04, taper := Vector2.ONE) -> BigShape:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.8)
	var keep := at
	at = at * Transform3D(turn, mid)
	var p := func(x: float, y: float, z: float) -> Vector3:
		var k := (y / size.y + 0.5) if size.y > 0.0 else 0.0
		return Vector3(x * lerpf(1.0, taper.x, k), y, z * lerpf(1.0, taper.y, k))
	var was := _thin(_middle(size.x, size.y, size.z))
	var cut := b > 0.001
	if cut and _to & ~NEAR:
		# From afar its edges are not cut.
		var all := _to
		_to &= ~NEAR
		for s: float in [-1.0, 1.0]:
			quad(p.call(s * h.x, -h.y, -h.z), p.call(s * h.x, h.y, -h.z), p.call(s * h.x, h.y, h.z), p.call(s * h.x, -h.y, h.z), Vector3(s, 0, 0))
			quad(p.call(-h.x, s * h.y, -h.z), p.call(h.x, s * h.y, -h.z), p.call(h.x, s * h.y, h.z), p.call(-h.x, s * h.y, h.z), Vector3(0, s, 0))
			quad(p.call(-h.x, -h.y, s * h.z), p.call(h.x, -h.y, s * h.z), p.call(h.x, h.y, s * h.z), p.call(-h.x, h.y, s * h.z), Vector3(0, 0, s))
		_to = all & NEAR
	var i := h - Vector3(b, b, b)
	for s: float in [-1.0, 1.0]:
		quad(p.call(s * h.x, -i.y, -i.z), p.call(s * h.x, i.y, -i.z), p.call(s * h.x, i.y, i.z), p.call(s * h.x, -i.y, i.z), Vector3(s, 0, 0))
		quad(p.call(-i.x, s * h.y, -i.z), p.call(i.x, s * h.y, -i.z), p.call(i.x, s * h.y, i.z), p.call(-i.x, s * h.y, i.z), Vector3(0, s, 0))
		quad(p.call(-i.x, -i.y, s * h.z), p.call(i.x, -i.y, s * h.z), p.call(i.x, i.y, s * h.z), p.call(-i.x, i.y, s * h.z), Vector3(0, 0, s))
	if cut:
		for s: float in [-1.0, 1.0]:
			for t: float in [-1.0, 1.0]:
				quad(p.call(s * h.x, t * i.y, -i.z), p.call(s * i.x, t * h.y, -i.z), p.call(s * i.x, t * h.y, i.z), p.call(s * h.x, t * i.y, i.z), Vector3(s, t, 0), 1.0)
				quad(p.call(s * h.x, -i.y, t * i.z), p.call(s * i.x, -i.y, t * h.z), p.call(s * i.x, i.y, t * h.z), p.call(s * h.x, i.y, t * i.z), Vector3(s, 0, t), 1.0)
				quad(p.call(-i.x, s * h.y, t * i.z), p.call(-i.x, s * i.y, t * h.z), p.call(i.x, s * i.y, t * h.z), p.call(i.x, s * h.y, t * i.z), Vector3(0, s, t), 1.0)
				for r: float in [-1.0, 1.0]:
					face(PackedVector3Array([p.call(s * h.x, t * i.y, r * i.z), p.call(s * i.x, t * h.y, r * i.z), p.call(s * i.x, t * i.y, r * h.z)]), Vector3(s, t, r), 1.0)
	_to = was
	at = keep
	return self


## A square bar from a to b.
func bar(a: Vector3, b: Vector3, thick: float, bevel := 0.0) -> BigShape:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	return box(Vector3(thick, thick, d.length()), (a + b) * 0.5, Basis.looking_at(d, up), bevel)


## A round thing along `axis` through `mid`: wheels, tanks, pipes. `r2` = radius at the far end.
func round_bar(r: float, length: float, mid: Vector3, axis: Vector3, sides := 14, bevel := 0.03, r2 := -1.0) -> BigShape:
	var far := r if r2 < 0.0 else r2
	var was := _thin(_middle(2.0 * maxf(r, far), 2.0 * maxf(r, far), length))
	if _to & ~NEAR and (sides >= 10 or bevel > 0.0):
		var all := _to
		_to &= ~NEAR
		round_bar(r, length, mid, axis, maxi(6, sides / 2) if sides >= 10 else sides, 0.0, r2)
		_to = all & NEAR
	var ax := axis.normalized()
	var x := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := ax.cross(x)
	var rings := [[-length * 0.5, r - bevel], [-length * 0.5 + bevel, r], [length * 0.5 - bevel, far], [length * 0.5, far - bevel]]
	if bevel <= 0.0:
		rings = [[-length * 0.5, r], [length * 0.5, far]]
	for k in rings.size() - 1:
		var edge := bevel > 0.0 and k != 1
		var slope: float = (rings[k][1] - rings[k + 1][1]) / maxf(rings[k + 1][0] - rings[k][0], 0.0001)
		for s in sides:
			var ids := []
			for q: Vector2i in [Vector2i(k, s), Vector2i(k + 1, s), Vector2i(k + 1, s + 1), Vector2i(k, s + 1)]:
				var a := TAU * q.y / sides
				var out := x * cos(a) + y * sin(a)
				ids.append(_vert(mid + ax * rings[q.x][0] + out * rings[q.x][1], out + ax * slope, 1.0 if edge else 0.0))
			_put(PackedInt32Array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]]))
	for e: int in [0, rings.size() - 1]:
		var ring := PackedVector3Array()
		for s in sides:
			var a := TAU * s / sides
			ring.append(mid + ax * rings[e][0] + (x * cos(a) + y * sin(a)) * rings[e][1])
		if rings[e][1] > 0.01:
			face(ring, ax * (-1.0 if e == 0 else 1.0))
	_to = was
	return self


## Turned on a lathe around the X axis through `mid`: `side` is the outline as (x, radius), walked
## from the left end over the outside to the right one.
func lathe(side: PackedVector2Array, mid: Vector3, sides := 16, wear := 0.0) -> BigShape:
	var was := _to
	if _to & ~NEAR and sides >= 12:
		# The rounding of a tyre's shoulder does not matter there: every second point of the outline.
		var few := PackedVector2Array()
		for k in side.size():
			if k % 2 == 0 or k == side.size() - 1:
				few.append(side[k])
		_to &= FAR
		lathe(few, mid, 10, wear)
		_to = was & FARTHER
		lathe(few, mid, 8, wear)
		_to = was & NEAR
	for k in side.size() - 1:
		var p := side[k]
		var q := side[k + 1]
		var n := Vector2(p.y - q.y, q.x - p.x).normalized()
		for s in sides:
			var ids := []
			for c: Vector2i in [Vector2i(0, s), Vector2i(1, s), Vector2i(1, s + 1), Vector2i(0, s + 1)]:
				var r := q if c.x else p
				var a := TAU * c.y / sides
				var out := Vector3(0, sin(a), cos(a))
				ids.append(_vert(mid + Vector3(r.x, 0, 0) + out * r.y, out * n.y + Vector3(n.x, 0, 0), wear))
			if p.y > 0.001:
				_put(PackedInt32Array([ids[0], ids[3], ids[1]]))
			if q.y > 0.001:
				_put(PackedInt32Array([ids[1], ids[3], ids[2]]) if p.y > 0.001 else PackedInt32Array([ids[0], ids[2], ids[1]]))
	_to = was
	return self


## A side view (z along x of the points, y up) made `half(y)` wide to both sides: a car body.
## The sides are cut into strips, so that a dent has something to bend.
func profile(side: PackedVector2Array, half: Callable, bevel := 0.06, strip := 0.4) -> BigShape:
	var was := _thin(1.0)
	if _to & ~NEAR and strip < 50.0:
		# From afar nobody sees a dent: no strips.
		var all := _to
		_to &= ~NEAR
		profile(side, half, bevel, 100.0)
		_to = all & NEAR
	var across := 4 if strip < 50.0 else 1
	var pts := side
	if Geometry2D.is_polygon_clockwise(pts):
		pts = side.duplicate()
		pts.reverse()
	var n := pts.size()
	var inner := PackedVector2Array()
	for k in n:
		var a := (pts[k] - pts[(k + n - 1) % n]).normalized()
		var b := (pts[(k + 1) % n] - pts[k]).normalized()
		var na := Vector2(-a.y, a.x)
		var nb := Vector2(-b.y, b.x)
		var m := (na + nb).normalized()
		inner.append(pts[k] + m * bevel / maxf(m.dot(na), 0.35))
	# The rim: across the width, in four strips.
	for k in n:
		var p := pts[k]
		var q := pts[(k + 1) % n]
		var e := (q - p)
		var out := Vector3(0, -e.x, e.y).normalized()
		if e.length() < 0.001:
			continue
		var parts := maxi(1, int(ceilf(e.length() / 0.55))) if across > 1 else 1
		for j in parts:
			var p1 := p.lerp(q, float(j) / parts)
			var q1 := p.lerp(q, float(j + 1) / parts)
			var wp: float = half.call(p1.y) - bevel
			var wq: float = half.call(q1.y) - bevel
			for s in across:
				var f0 := float(s) / across * 2.0 - 1.0
				var f1 := float(s + 1) / across * 2.0 - 1.0
				quad(Vector3(f0 * wp, p1.y, p1.x), Vector3(f1 * wp, p1.y, p1.x), Vector3(f1 * wq, q1.y, q1.x), Vector3(f0 * wq, q1.y, q1.x), out)
		var ip := inner[k]
		var iq := inner[(k + 1) % n]
		for s: float in [-1.0, 1.0]:
			quad(Vector3(s * (half.call(p.y) - bevel), p.y, p.x), Vector3(s * half.call(ip.y), ip.y, ip.x), Vector3(s * half.call(iq.y), iq.y, iq.x), Vector3(s * (half.call(q.y) - bevel), q.y, q.x), out + Vector3(s, 0, 0), 1.0)
	# The two sides.
	var lo := INF
	var hi := -INF
	for p in inner:
		lo = minf(lo, p.x)
		hi = maxf(hi, p.x)
	var strips := maxi(1, int(ceilf((hi - lo) / strip)))
	for k in strips:
		var x0 := lerpf(lo, hi, float(k) / strips)
		var x1 := lerpf(lo, hi, float(k + 1) / strips)
		var cut := PackedVector2Array([Vector2(x0, -50), Vector2(x1, -50), Vector2(x1, 50), Vector2(x0, 50)])
		for poly in Geometry2D.intersect_polygons(inner, cut):
			var tri := Geometry2D.triangulate_polygon(poly)
			for t in range(0, tri.size(), 3):
				for s: float in [-1.0, 1.0]:
					var f := PackedVector3Array()
					for j in 3:
						var p := poly[tri[t + j]]
						f.append(Vector3(s * half.call(p.y), p.y, p.x))
					face(f, Vector3(s, 0, 0))
					# Round as the body is there, and not flat face by face.
					for j in 3:
						var y := f[j].y
						var slope: float = (half.call(y + 0.03) - half.call(y - 0.03)) / 0.06
						_n[_n.size() - 3 + j] = (at.basis * Vector3(s, -slope, 0)).normalized()
	_to = was
	return self


## A steel lattice of four posts with crossed braces, along +Y (bottom at y 0) or any `turn`.
func lattice(wide: float, deep: float, length: float, post: float, steps: int) -> BigShape:
	var c := [Vector3(-wide, 0, -deep) * 0.5, Vector3(wide, 0, -deep) * 0.5, Vector3(wide, 0, deep) * 0.5, Vector3(-wide, 0, deep) * 0.5]
	for k in 4:
		bar(c[k], c[k] + Vector3(0, length, 0), post, post * 0.2)
	for s in steps:
		var y0 := length * s / steps
		var y1 := length * (s + 1) / steps
		for k in 4:
			var a: Vector3 = c[k]
			var b: Vector3 = c[(k + 1) % 4]
			bar(a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), post * 0.6)
			if (s + k) % 2 == 0:
				bar(a + Vector3(0, y0, 0), b + Vector3(0, y1, 0), post * 0.55)
			else:
				bar(b + Vector3(0, y0, 0), a + Vector3(0, y1, 0), post * 0.55)
	return self


## The parts of a body as one mesh: a surface for each material.
static func merged(parts: Array[BigPart]) -> ArrayMesh:
	var tools := {}
	for p in parts:
		if p.mesh == null:
			continue
		for s in p.mesh.get_surface_count():
			var mat := p.mesh.surface_get_material(s)
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
			(tools[mat] as SurfaceTool).append_from(p.mesh, s, p.xf)
	var out := ArrayMesh.new()
	for mat: Material in tools:
		(tools[mat] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Pushes the skin of a mesh in, the way a blow would. Answers a new mesh (or null: nothing near).
static func dented(from: Mesh, hit_at: Vector3, dir: Vector3, deep: float, wide: float) -> ArrayMesh:
	var all: Array[Array] = []
	var any := false
	for s in from.get_surface_count():
		all.append(MeshCut.arrays(from, s))
		any = press(all[s], [[hit_at, dir, deep, wide]]) or any
	if not any:
		return null
	var out := ArrayMesh.new()
	for s in all.size():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[s])
		out.surface_set_material(s, from.surface_get_material(s))
		out.set_meta(MeshCut.KEEP[s], all[s])
	return out


## The dents ([at, dir, deep, wide] each) in the arrays of a mesh. Answers whether any point moved.
static func press(a: Array, dents: Array) -> bool:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var any := false
	for d: Array in dents:
		var hit_at: Vector3 = d[0]
		var dir: Vector3 = d[1]
		var deep: float = d[2]
		var wide: float = d[3]
		var w2 := wide * wide
		for i in v.size():
			var d2 := v[i].distance_squared_to(hit_at)
			if d2 < w2:
				any = true
				var k := 1.0 - d2 / w2
				# The same point gets the same crumple on every face that shares it.
				var p := v[i]
				var h := sin(p.x * 7.3 + p.z * 5.1) * sin(p.y * 6.7 + p.z * 3.7)
				v[i] = p + dir * deep * k * (0.8 + 0.4 * h)
				n[i] = (n[i] - (p - hit_at) * k * deep / w2 * 3.0 + Vector3(h, h * 0.6, -h) * k * 0.25).normalized()
				if c.size() > i:
					c[i].a = maxf(c[i].a, k * 0.8)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	if c.size() > 0:
		a[Mesh.ARRAY_COLOR] = c
	return any
