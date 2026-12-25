class_name MeshCut
extends RefCounted
## Cuts a piece out of a mesh made by `BigShape`, along flat faces: how a door comes off a car
## with the dents it has. Works on the arrays; the vertices that were there keep their places.

const KEEP: Array[StringName] = [&"arrays", &"arrays1", &"arrays2", &"arrays3"]

## How often a mesh had to come back from the graphics card. In play it must stay as it is.
static var reads := 0


## The arrays of one surface of a mesh, kept by the mesh itself: asking the graphics card for
## them makes the whole picture wait. The caller may change what it gets.
static func arrays(m: Mesh, s := 0) -> Array:
	if not m.has_meta(KEEP[s]):
		reads += 1
		m.set_meta(KEEP[s], m.surface_get_arrays(s))
	# This mesh may be every other car's too.
	return copy(m.get_meta(KEEP[s]))


## Arrays of its own: packed arrays go by reference, a plain duplicate would still share them.
static func copy(a: Array) -> Array:
	var out := []
	for x: Variant in a:
		out.append(null if x == null else x.duplicate())
	return out


static func points(m: Mesh) -> int:
	return (m as ArrayMesh).surface_get_array_len(0)


## How rough a simpler shape may be, in metres: the first comes in at about 40 m, the second at
## about 90 m (at 1080p; the engine works it out for each thing by itself).
const ROUGH: Array[float] = [0.06, 0.14]

## `simpler`: other lists of triangles on the same points, for looking at it from afar.
static func mesh(a: Array, mat: Material, simpler: Array = []) -> ArrayMesh:
	Loading.go_on()                  # the loading picture gets its turn; nothing in play
	var m := ArrayMesh.new()
	var from_afar := {}
	var all: int = a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else 0
	for k in simpler.size():
		var fewer: PackedInt32Array = simpler[k]
		if not fewer.is_empty() and fewer.size() < all:      # what is no simpler the engine refuses
			from_afar[ROUGH[k]] = fewer
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], from_afar)
	if simpler:
		m.set_meta(&"simpler", simpler)
	m.surface_set_material(0, mat)
	m.set_meta(&"arrays", a)
	return m


## Only what `big.gdshader` reads: anything else would have to be as long as the vertices.
static func _bare(a: Array) -> void:
	for k in a.size():
		if not k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
			a[k] = null


## Takes what lies inside all the `planes` (their fronts point out) out of `a`. `mine` says
## which triangles are asked at all: (kind, a, b, c, normal) -> bool. `a` keeps the rest; the answer is
## what was cut out. `most`: look at no more than so many triangles, from the start of the mesh.
## Seats and what else is inside (`BigShape.inside`) is never cut: it stays in the car.
static func take(a: Array, planes: Array[Plane], area: AABB, mine: Callable, most := 1 << 30) -> Array:
	Loading.go_on()
	_bare(a)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var stay := PackedInt32Array()
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var oi := PackedInt32Array()
	var lo := area.position
	var hi := area.end
	var run := 0                 # what is not touched is kept in long stretches
	for i in range(0, mini(idx.size(), most * 3), 3):
		var i0 := idx[i]
		var i1 := idx[i + 1]
		var i2 := idx[i + 2]
		var p0 := v[i0]
		var p1 := v[i1]
		var p2 := v[i2]
		if (p0.x < lo.x and p1.x < lo.x and p2.x < lo.x) or (p0.x > hi.x and p1.x > hi.x and p2.x > hi.x) \
				or (p0.z < lo.z and p1.z < lo.z and p2.z < lo.z) or (p0.z > hi.z and p1.z > hi.z and p2.z > hi.z) \
				or (p0.y < lo.y and p1.y < lo.y and p2.y < lo.y) or (p0.y > hi.y and p1.y > hi.y and p2.y > hi.y) \
				or u[i0].y < 0.0 or not mine.call(int(u[i0].x + 0.5), p0, p1, p2, n[i0]):
			continue
		# A corner of the polygon is [place, weight of 1, weight of 2].
		var poly := [[p0, 0.0, 0.0], [p1, 1.0, 0.0], [p2, 0.0, 1.0]]
		var outside := []
		for pl in planes:
			var ins := []
			var outs := []
			var m := poly.size()
			for k in m:
				var q: Array = poly[k]
				var r: Array = poly[(k + 1) % m]
				var dq := pl.distance_to(q[0])
				var dr := pl.distance_to(r[0])
				if dq <= 0.0:
					ins.append(q)
				else:
					outs.append(q)
				if (dq <= 0.0) != (dr <= 0.0):
					var t := dq / (dq - dr)
					var e := [(q[0] as Vector3).lerp(r[0], t), lerpf(q[1], r[1], t), lerpf(q[2], r[2], t)]
					ins.append(e)
					outs.append(e)
			if outs.size() >= 3:
				outside.append(outs)
			poly = ins
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		stay.append_array(idx.slice(run, i))
		run = i + 3
		var first := ov.size()
		for q: Array in poly:
			var w0: float = 1.0 - q[1] - q[2]
			ov.append(q[0])
			on.append((n[i0] * w0 + n[i1] * q[1] + n[i2] * q[2]).normalized())
			oc.append(c[i0] * w0 + c[i1] * q[1] + c[i2] * q[2])
			ou.append(u[i0])
		for k in range(1, poly.size() - 1):
			oi.append_array(PackedInt32Array([first, first + k, first + k + 1]))
		for o: Array in outside:
			var f := v.size()
			for q: Array in o:
				var w0: float = 1.0 - q[1] - q[2]
				v.append(q[0])
				n.append((n[i0] * w0 + n[i1] * q[1] + n[i2] * q[2]).normalized())
				c.append(c[i0] * w0 + c[i1] * q[1] + c[i2] * q[2])
				u.append(u[i0])
			for k in range(1, o.size() - 1):
				stay.append_array(PackedInt32Array([f, f + k, f + k + 1]))
	stay.append_array(idx.slice(run))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV2] = u
	a[Mesh.ARRAY_INDEX] = stay
	return pack(ov, on, oc, ou, oi)


static func pack(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, i: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV2] = u
	a[Mesh.ARRAY_INDEX] = i
	return a


## Puts the faces of `b` behind those of `a`, moved by `by`.
static func add(a: Array, b: Array, by := Vector3.ZERO) -> void:
	_bare(a)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var first := v.size()
	var bv: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
	if by != Vector3.ZERO:
		bv = Transform3D(Basis.IDENTITY, by) * bv
	v.append_array(bv)
	a[Mesh.ARRAY_VERTEX] = v
	for k: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
		var q: Variant = a[k]
		q.append_array(b[k])
		a[k] = q
	var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for k: int in b[Mesh.ARRAY_INDEX]:
		i.append(k + first)
	a[Mesh.ARRAY_INDEX] = i


## Takes away the triangles made of the vertices from..to (a wheel of a car).
static func without(a: Array, from: int, to: int) -> void:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	var run := 0
	for i in range(0, idx.size(), 3):
		if idx[i] >= from and idx[i] < to:
			if run < i:
				keep.append_array(idx.slice(run, i))
			run = i + 3
	keep.append_array(idx.slice(run))
	a[Mesh.ARRAY_INDEX] = keep
