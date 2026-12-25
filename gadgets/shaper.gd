class_name GadgetShaper
extends RefCounted
## Builds the gadgets' meshes in code: turned parts and bevelled blocks, one surface for each
## material. Hard edges get a small bevel, so they catch the low sun.

var _tools := {}      ## material -> SurfaceTool


func _st(mat: Material) -> SurfaceTool:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		_tools[mat] = st
	return _tools[mat]


## Turned on a lathe round the Y axis. `line` is the outline from bottom to top: x is the
## radius, y the height. Every stretch of it is its own face, smooth round and sharp between.
func turn(mat: Material, line: Array[Vector2], sides := 24, xf := Transform3D.IDENTITY) -> GadgetShaper:
	var st := _st(mat)
	for i in line.size() - 1:
		var p := line[i]
		var q := line[i + 1]
		if p.distance_to(q) < 0.00001:
			continue
		var slope := (q - p).normalized()
		var n2 := Vector2(slope.y, -slope.x)
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var c0 := Vector3(cos(a0), 0, sin(a0))
			var c1 := Vector3(cos(a1), 0, sin(a1))
			var v := [c0 * p.x + Vector3.UP * p.y, c1 * p.x + Vector3.UP * p.y,
				c1 * q.x + Vector3.UP * q.y, c0 * q.x + Vector3.UP * q.y]
			var n := [(c0 * n2.x + Vector3.UP * n2.y).normalized(), (c1 * n2.x + Vector3.UP * n2.y).normalized()]
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				for j: int in t:
					st.set_normal((xf.basis * n[0 if j == 0 or j == 3 else 1]).normalized())
					st.set_uv(Vector2(float(k) / sides, float(i) / line.size()))
					st.add_vertex(xf * v[j])
	return self


## A block with its edges taken off.
func block(mat: Material, size: Vector3, xf := Transform3D.IDENTITY, bevel := 0.012, taper := 1.0) -> GadgetShaper:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
	var st := _st(mat)
	# Three points at each corner, one on each of its faces.
	var at := func(s: Vector3, face: int) -> Vector3:
		var p := Vector3(s.x * (h.x - (0.0 if face == 0 else b)), s.y * (h.y - (0.0 if face == 1 else b)), s.z * (h.z - (0.0 if face == 2 else b)))
		if taper != 1.0 and s.y > 0.0:
			p.x *= taper
			p.z *= taper
		return xf * p
	var quad := func(a: Vector3, b2: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
		var n := (c - a).cross(b2 - a)
		if n.length() < 1e-9:
			n = (d - a).cross(c - a)
		n = n.normalized()
		var v := [a, b2, c, d]
		if n.dot(xf.basis * out) < 0.0:
			n = -n
			v = [a, d, c, b2]
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v[j])
	for f in 3:
		for s: float in [-1.0, 1.0]:
			var c: Array[Vector3] = []
			for uv: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var corner := Vector3.ZERO
				corner[f] = s
				corner[(f + 1) % 3] = uv[0]
				corner[(f + 2) % 3] = uv[1]
				c.append(at.call(corner, f))
			var out := Vector3.ZERO
			out[f] = s
			quad.call(c[0], c[1], c[2], c[3], out)
	for f in 3:
		var g := (f + 1) % 3
		var e := (f + 2) % 3
		for s: float in [-1.0, 1.0]:
			for t: float in [-1.0, 1.0]:
				var p := Vector3.ZERO
				p[f] = s
				p[g] = t
				p[e] = -1.0
				var q := p
				q[e] = 1.0
				var out := Vector3.ZERO
				out[f] = s
				out[g] = t
				quad.call(at.call(p, f), at.call(q, f), at.call(q, g), at.call(p, g), out)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				quad.call(at.call(s, 0), at.call(s, 1), at.call(s, 2), at.call(s, 2), s)
	return self


func done() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat: Material in _tools:
		var st: SurfaceTool = _tools[mat]
		st.index()
		st.commit(mesh)
	return mesh


## Turned parts lie along Y; this lays one along Z, for things that point.
static func lie(at := Vector3.ZERO, turn_by := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, turn_by), at)
