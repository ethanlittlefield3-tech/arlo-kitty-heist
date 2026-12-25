class_name WreckPiece
extends RefCounted
## One kind of piece from the city's kit, made ready for breaking: its physics shapes and the
## chunks it falls apart into. Cut once per kind, whatever the number of times it is used.
##
## How a piece is cut: every collision box of the piece is split into cells round scattered points
## (each spot belongs to the nearest point). The finished mesh is clipped along the same planes, so
## a broken wall looks exactly like the whole one plus its cracks, and the cut faces are filled in
## with rubble.

const MAX_CHUNKS := 62
const SHRINK := 0.965          ## Physics hulls are a little smaller, so neighbours do not start jammed.
const ROD_STUFF: Array[StringName] = [&"concrete"]

## What a kilogram of the kit's stuff counts as, and how it sounds (the effects thread's names).
const SURFACE := {&"steel": &"metal", &"dirt": &"dirt"}

var id: StringName
var stuff: StringName = &"concrete"
var surface: StringName = &"concrete"
var mass := 100.0
var hp := 100.0
var mesh: Mesh
var box_xf: Array[Transform3D] = []
var box_size := PackedVector3Array()
var box_rid: Array[RID] = []
var bounds := AABB()           ## Of the boxes, in the piece's space.
var cut := Vector3i.ONE
var seen := 0.0
var shade: Array[Transform3D] = []           ## The blocks the sun sees of it (CityShade).
var panes := []                              ## Its windows and railings, for the sun (CityShade).
var casts := true                            ## Or it casts with its own mesh.

var n := 1                                   ## Number of chunks (1: it never breaks up).
var mid := PackedVector3Array()              ## Middle of each chunk, in the piece's space.
var half := PackedVector3Array()             ## Half its size, along the piece's axes.
var share := PackedFloat32Array()            ## Its part of the mass.
var near: Array[PackedInt32Array] = []       ## Chunks it hangs together with.
var hulls: Array[PackedVector3Array] = []
var hull_rid: Array[RID] = []
var chunk_mesh: ArrayMesh
var ready := false
var task := -1                               ## The worker that is cutting it, -1 = none.

var _surf: Array[Array] = []                 # arrays read from the mesh, one per surface
var _mats: Array[Material] = []
var _out: Array[Array] = []                  # finished arrays for chunk_mesh
var _seed := 1

static func from_kit(piece: Object) -> WreckPiece:
	var w := WreckPiece.new()
	w.id = piece.get(&"id")
	w.stuff = piece.get(&"stuff")
	w.surface = SURFACE.get(w.stuff, w.stuff)
	w.mass = maxf(float(piece.get(&"mass")), 1.0)
	w.hp = maxf(float(piece.get(&"hp")), 1.0)
	w.mesh = piece.get(&"mesh")
	w.cut = piece.get(&"cut")
	var s: Variant = piece.get(&"seen")
	w.seen = float(s) if s != null else 0.0
	w.box_size = piece.get(&"box_size")
	var sun: Variant = piece.get(&"shadow")
	if sun != null:
		w.casts = sun == &"own"
		if sun == &"box":
			for t: Transform3D in piece.get(&"shade"):
				w.shade.append(t)
	var sheets: Variant = piece.get(&"panes")
	if sheets != null:
		w.panes = sheets
	for t: Transform3D in piece.get(&"box_xf"):
		w.box_xf.append(t)
	w._seed = absi(hash(w.id)) % 100000 + 1
	var first := true
	for i in w.box_size.size():
		var b := w.box_xf[i] * AABB(-w.box_size[i] * 0.5, w.box_size[i])
		w.bounds = b if first else w.bounds.merge(b)
		first = false
	if first:
		w.bounds = w.mesh.get_aabb() if w.mesh else AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2)
	for i in w.box_size.size():
		var r := PhysicsServer3D.box_shape_create()
		PhysicsServer3D.shape_set_data(r, w.box_size[i] * 0.5)
		w.box_rid.append(r)
	return w

## Takes the mesh's points (main thread only). A mesh that brings them along (meta `surfaces`: an
## Array with the arrays of each surface) need not be asked: asking makes the picture wait until
## the graphics card has sent them back.
func read() -> void:
	if mesh == null:
		return
	var had: Array = mesh.get_meta(&"surfaces", [])
	for s in mesh.get_surface_count():
		_surf.append(had[s] if s < had.size() else mesh.surface_get_arrays(s))
		_mats.append(mesh.surface_get_material(s))
	if not had.is_empty():
		mesh.remove_meta(&"surfaces")

## Does the cutting. Safe to run on a worker thread after `read()`.
func cut_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var cells: Array[Cell] = []
	if cut != Vector3i.ONE and not box_size.is_empty():
		_make_cells(cells, rng)
	if cells.size() < 2:
		n = 1
		mid = PackedVector3Array([bounds.get_center()])
		half = PackedVector3Array([bounds.size * 0.5])
		share = PackedFloat32Array([1.0])
		near = [PackedInt32Array()]
		hulls = [PackedVector3Array()]
		return
	n = cells.size()
	var whole := 0.0
	for c in cells:
		whole += c.volume
	for c in cells:
		mid.append(c.mid)
		half.append(c.half)
		share.append(c.volume / whole)
		near.append(c.near)
		var pts := PackedVector3Array()
		for p in c.points:
			pts.append(c.mid + (p - c.mid) * SHRINK)
		hulls.append(pts)
	_clip_mesh(cells)
	_fill_cuts(cells, rng)

## Hands the result to the servers (main thread).
func finish() -> void:
	if n > 1:
		for h in hulls:
			var r := PhysicsServer3D.convex_polygon_shape_create()
			PhysicsServer3D.shape_set_data(r, h)
			hull_rid.append(r)
		chunk_mesh = ArrayMesh.new()
		for s in _out.size():
			var a := _out[s]
			if (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			chunk_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
				Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			chunk_mesh.surface_set_material(chunk_mesh.get_surface_count() - 1, _mats[s] if s < _mats.size() else null)
	_surf.clear()
	_out.clear()
	ready = true

func free_shapes() -> void:
	for r in box_rid:
		PhysicsServer3D.free_rid(r)
	for r in hull_rid:
		PhysicsServer3D.free_rid(r)
	box_rid.clear()
	hull_rid.clear()

# ---------------------------------------------------------------- cells

class Cell extends RefCounted:
	var box := 0
	var mid := Vector3.ZERO
	var half := Vector3.ZERO
	var volume := 0.0
	var points := PackedVector3Array()
	var near := PackedInt32Array()
	var planes: Array[Plane] = []          # keep the side where distance <= 0
	var cuts: Array[PackedVector3Array] = []
	var cut_n := PackedVector3Array()

func _make_cells(cells: Array[Cell], rng: RandomNumberGenerator) -> void:
	var step := Vector3(bounds.size.x / maxi(cut.x, 1), bounds.size.y / maxi(cut.y, 1), bounds.size.z / maxi(cut.z, 1))
	var first := PackedInt32Array()
	# Too many for one piece: bigger chunks.
	while true:
		var count := 0
		for i in box_size.size():
			var g := _grid(i, step)
			count += g.x * g.y * g.z
		if count <= MAX_CHUNKS:
			break
		step *= 1.12
	for i in box_size.size():
		first.append(cells.size())
		var size := box_size[i]
		var g := _grid(i, step)
		var seeds := PackedVector3Array()
		for x in g.x:
			for y in g.y:
				for z in g.z:
					var at := Vector3((x + 0.5) / g.x - 0.5, (y + 0.5) / g.y - 0.5, (z + 0.5) / g.z - 0.5) * size
					var room := Vector3(size.x / g.x, size.y / g.y, size.z / g.z)
					var j := Vector3(rng.randf_range(-0.33, 0.33), rng.randf_range(-0.33, 0.33), rng.randf_range(-0.33, 0.33))
					if g.x == 1: j.x *= 0.35
					if g.y == 1: j.y *= 0.35
					if g.z == 1: j.z *= 0.35
					seeds.append(at + room * j)
		for k in seeds.size():
			cells.append(_cell(i, size, seeds, k, cells.size() - k))
	first.append(cells.size())
	# Between the boxes: a plane down the middle of the gap, and who touches whom.
	for i in box_size.size():
		for j in range(i + 1, box_size.size()):
			var pl := _between(i, j)
			for c in range(first[i], first[i + 1]):
				cells[c].planes.append(pl)
			for c in range(first[j], first[j + 1]):
				cells[c].planes.append(Plane(-pl.normal, -pl.d))
			for a in range(first[i], first[i + 1]):
				var ba := AABB(cells[a].mid - cells[a].half, cells[a].half * 2.0).grow(0.04)
				for b in range(first[j], first[j + 1]):
					if ba.intersects(AABB(cells[b].mid - cells[b].half, cells[b].half * 2.0)):
						cells[a].near.append(b)
						cells[b].near.append(a)

func _grid(i: int, step: Vector3) -> Vector3i:
	# The box may be turned: measure the wanted step along the box's own axes.
	var b := box_xf[i].basis
	var s := box_size[i]
	var g := Vector3i.ONE
	for a in 3:
		var ax: Vector3 = b[a].abs()
		var want := ax.x * step.x + ax.y * step.y + ax.z * step.z
		g[a] = clampi(roundi(s[a] / maxf(want, 0.05)), 1, 16)
	return g

func _cell(box: int, size: Vector3, seeds: PackedVector3Array, k: int, base: int) -> Cell:
	var c := Cell.new()
	c.box = box
	var h := size * 0.5
	var faces: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z)]),
		PackedVector3Array([Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z)]),
		PackedVector3Array([Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z)]),
		PackedVector3Array([Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z)]),
		PackedVector3Array([Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, -h.y, h.z)]),
		PackedVector3Array([Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, -h.y, -h.z)]),
	]
	var normals := PackedVector3Array([Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD])
	var from := PackedInt32Array([-1, -1, -1, -1, -1, -1])
	var me := seeds[k]
	var order: Array = range(seeds.size())
	order.erase(k)
	order.sort_custom(func(a: int, b: int) -> bool: return seeds[a].distance_squared_to(me) < seeds[b].distance_squared_to(me))
	var reach := _reach(faces, me)
	for j: int in order:
		var other := seeds[j]
		var way := other - me
		var dist := way.length()
		if dist * 0.5 > reach:
			break
		var nrm := way / dist
		var d := nrm.dot((me + other) * 0.5)
		var rim := PackedVector3Array()
		var out_faces: Array[PackedVector3Array] = []
		var out_normals := PackedVector3Array()
		var out_from := PackedInt32Array()
		var touched := false
		for f in faces.size():
			var poly := faces[f]
			var res := PackedVector3Array()
			var m := poly.size()
			for v in m:
				var a := poly[v]
				var b := poly[(v + 1) % m]
				var da := nrm.dot(a) - d
				var db := nrm.dot(b) - d
				if da <= 0.0:
					res.append(a)
				else:
					touched = true
				if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
					var p := a + (b - a) * (da / (da - db))
					res.append(p)
					rim.append(p)
				elif da == 0.0:
					rim.append(a)
			if res.size() >= 3:
				out_faces.append(res)
				out_normals.append(normals[f])
				out_from.append(from[f])
		if not touched:
			continue
		var cap := _ring(rim, nrm)
		if cap.size() >= 3:
			out_faces.append(cap)
			out_normals.append(nrm)
			out_from.append(j)
		faces = out_faces
		normals = out_normals
		from = out_from
		reach = _reach(faces, me)
	# Into the piece's space.
	var t := box_xf[box]
	var seen_pts := {}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var sum := Vector3.ZERO
	for f in faces.size():
		var poly := faces[f]
		for v in poly.size():
			var q := t * poly[v]
			poly[v] = q
			var key := (q * 500.0).round()
			if not seen_pts.has(key):
				seen_pts[key] = true
				c.points.append(q)
				sum += q
			lo = lo.min(q)
			hi = hi.max(q)
		var nn := (t.basis * normals[f]).normalized()
		if from[f] >= 0:
			c.cuts.append(poly)
			c.cut_n.append(nn)
			c.near.append(base + from[f])
			c.planes.append(Plane(nn, poly[0]))
		elif _inner_face(box, poly, nn):
			c.cuts.append(poly)
			c.cut_n.append(nn)
	c.mid = sum / maxi(c.points.size(), 1)
	c.half = (hi - lo) * 0.5
	c.mid = (hi + lo) * 0.5
	for f in faces.size():
		var poly := faces[f]
		for v in range(1, poly.size() - 1):
			c.volume += absf((poly[0] - c.mid).dot((poly[v] - c.mid).cross(poly[v + 1] - c.mid))) / 6.0
	return c

func _reach(faces: Array[PackedVector3Array], me: Vector3) -> float:
	var r := 0.0
	for poly in faces:
		for p in poly:
			r = maxf(r, p.distance_squared_to(me))
	return sqrt(r)

## Puts the points of a flat cut in order round its middle.
func _ring(pts: PackedVector3Array, nrm: Vector3) -> PackedVector3Array:
	var uniq := PackedVector3Array()
	for p in pts:
		var fresh := true
		for q in uniq:
			if p.distance_squared_to(q) < 1e-7:
				fresh = false
				break
		if fresh:
			uniq.append(p)
	if uniq.size() < 3:
		return PackedVector3Array()
	var c := Vector3.ZERO
	for p in uniq:
		c += p
	c /= uniq.size()
	var u := (uniq[0] - c).normalized()
	var v := nrm.cross(u)
	var list := Array(uniq)
	list.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2((a - c).dot(v), (a - c).dot(u)) > atan2((b - c).dot(v), (b - c).dot(u)))
	return PackedVector3Array(list)

## A side of one box that lies against another box of the same piece shows once that one is gone.
func _inner_face(box: int, poly: PackedVector3Array, nrm: Vector3) -> bool:
	if box_size.size() < 2:
		return false
	var c := Vector3.ZERO
	for p in poly:
		c += p
	c = c / poly.size() + nrm * 0.05
	for j in box_size.size():
		if j != box:
			var q := box_xf[j].affine_inverse() * c
			if absf(q.x) <= box_size[j].x * 0.5 and absf(q.y) <= box_size[j].y * 0.5 and absf(q.z) <= box_size[j].z * 0.5:
				return true
	return false

func _between(i: int, j: int) -> Plane:
	var best := -INF
	var out := Plane(Vector3.UP, 0.0)
	var ci := box_xf[i].origin
	var cj := box_xf[j].origin
	for a in 6:
		var ax: Vector3 = (box_xf[i].basis[a] if a < 3 else box_xf[j].basis[a - 3]).normalized()
		if ax.dot(cj - ci) < 0.0:
			ax = -ax
		var end_i := ax.dot(ci) + _along(i, ax)
		var start_j := ax.dot(cj) - _along(j, ax)
		if start_j - end_i > best:
			best = start_j - end_i
			out = Plane(ax, (end_i + start_j) * 0.5)
	return out

func _along(i: int, ax: Vector3) -> float:
	var b := box_xf[i].basis
	var h := box_size[i] * 0.5
	return absf(b.x.dot(ax)) * h.x + absf(b.y.dot(ax)) * h.y + absf(b.z.dot(ax)) * h.z

# ---------------------------------------------------------------- the mesh

## One surface being put together.
class Bag extends RefCounted:
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var tg := PackedFloat32Array()
	var c0 := PackedFloat32Array()

	func arrays(with_tangents: bool) -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = nr
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = col
		if with_tangents:
			a[Mesh.ARRAY_TANGENT] = tg
		a[Mesh.ARRAY_CUSTOM0] = c0
		return a

var _bags: Array[Bag] = []
var _tangents: Array[bool] = []

func _clip_mesh(cells: Array[Cell]) -> void:
	for s in _surf.size():
		var a := _surf[s]
		var bag := Bag.new()
		_bags.append(bag)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var W: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var C: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var T: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		_tangents.append(not T.is_empty())
		if N.size() != V.size():
			N = PackedVector3Array(); N.resize(V.size()); N.fill(Vector3.UP)
		if U.size() != V.size():
			U = PackedVector2Array(); U.resize(V.size())
		if W.size() != V.size():
			W = PackedVector2Array(); W.resize(V.size())
		if C.size() != V.size():
			C = PackedColorArray(); C.resize(V.size()); C.fill(Color.WHITE)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(V.size()))
		# Which chunk each corner is in: a triangle with all three in one chunk needs no clipping.
		var home := PackedInt32Array()
		home.resize(V.size())
		for i in V.size():
			home[i] = _cell_at(cells, V[i])
		var P := PackedVector3Array()
		var F := PackedVector3Array()      # corner weights
		for t in range(0, idx.size(), 3):
			var i0 := idx[t]
			var i1 := idx[t + 1]
			var i2 := idx[t + 2]
			var h0 := home[i0]
			if h0 >= 0 and h0 == home[i1] and h0 == home[i2]:
				_corner(bag, V[i0], N[i0], U[i0], W[i0], C[i0], T, i0, cells[h0].mid, h0)
				_corner(bag, V[i1], N[i1], U[i1], W[i1], C[i1], T, i1, cells[h0].mid, h0)
				_corner(bag, V[i2], N[i2], U[i2], W[i2], C[i2], T, i2, cells[h0].mid, h0)
				continue
			var p0 := V[i0]
			var p1 := V[i1]
			var p2 := V[i2]
			for c in cells.size():
				var cell := cells[c]
				P = PackedVector3Array([p0, p1, p2])
				F = PackedVector3Array([Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)])
				var gone := false
				for pl in cell.planes:
					var nn := pl.normal
					var d := pl.d
					var over := 0
					for q in P:
						if nn.dot(q) - d > 1e-5:
							over += 1
					if over == 0:
						continue
					if over == P.size():
						gone = true
						break
					var P2 := PackedVector3Array()
					var F2 := PackedVector3Array()
					var m := P.size()
					for v in m:
						var qa := P[v]
						var qb := P[(v + 1) % m]
						var da := nn.dot(qa) - d
						var db := nn.dot(qb) - d
						if da <= 1e-5:
							P2.append(qa)
							F2.append(F[v])
						if (da < -1e-5 and db > 1e-5) or (da > 1e-5 and db < -1e-5):
							var k := da / (da - db)
							P2.append(qa.lerp(qb, k))
							F2.append(F[v].lerp(F[(v + 1) % m], k))
					P = P2
					F = F2
					if P.size() < 3:
						gone = true
						break
				if gone:
					continue
				for v in range(1, P.size() - 1):
					for w: int in [0, v, v + 1]:
						var f := F[w]
						_corner(bag, P[w], (N[i0] * f.x + N[i1] * f.y + N[i2] * f.z).normalized(),
							U[i0] * f.x + U[i1] * f.y + U[i2] * f.z,
							W[i0],
							C[i0] * f.x + C[i1] * f.y + C[i2] * f.z, T, i0, cell.mid, c)

func _corner(bag: Bag, p: Vector3, nr: Vector3, uv: Vector2, uv2: Vector2, col: Color, T: PackedFloat32Array, i: int, m: Vector3, c: int) -> void:
	bag.v.append(p)
	bag.nr.append(nr)
	bag.uv.append(uv)
	bag.uv2.append(uv2)
	bag.col.append(col)
	if not T.is_empty():
		bag.tg.append(T[i * 4]); bag.tg.append(T[i * 4 + 1]); bag.tg.append(T[i * 4 + 2]); bag.tg.append(T[i * 4 + 3])
	bag.c0.append(m.x); bag.c0.append(m.y); bag.c0.append(m.z); bag.c0.append(float(c))

func _cell_at(cells: Array[Cell], p: Vector3) -> int:
	for c in cells.size():
		var inside := true
		for pl in cells[c].planes:
			if pl.normal.dot(p) - pl.d > 1e-5:
				inside = false
				break
		if inside:
			return c
	return -1

## The cut faces, and bars of steel that stick out of broken concrete.
func _fill_cuts(cells: Array[Cell], rng: RandomNumberGenerator) -> void:
	if _bags.is_empty():
		_bags.append(Bag.new())
		_tangents.append(false)
	var bag := _bags[0]
	var tang := _tangents[0]
	var look := WreckLook.inside(stuff)
	var uv2 := Vector2(look.layer, 0.0)
	var none := PackedFloat32Array([1, 0, 0, 1]) if tang else PackedFloat32Array()
	for c in cells.size():
		var cell := cells[c]
		for f in cell.cuts.size():
			var poly := cell.cuts[f]
			var nr := cell.cut_n[f]
			var tone: float = rng.randf_range(0.9, 1.06)
			var col := Color(look.color.r * tone, look.color.g * tone, look.color.b * tone, 0.0)
			for v in range(1, poly.size() - 1):
				var a := poly[0]
				var b := poly[v]
				var d := poly[v + 1]
				# Godot draws clockwise faces: keep the side that looks along nr.
				if (b - a).cross(d - a).dot(nr) > 0.0:
					var x := b
					b = d
					d = x
				_corner(bag, a, nr, Vector2.ZERO, uv2, col, none, 0, cell.mid, c)
				_corner(bag, b, nr, Vector2.ZERO, uv2, col, none, 0, cell.mid, c)
				_corner(bag, d, nr, Vector2.ZERO, uv2, col, none, 0, cell.mid, c)
	if stuff in ROD_STUFF:
		_rods(bag, none, cells, rng)
	for s in _bags.size():
		_out.append(_bags[s].arrays(_tangents[s]))
	_bags.clear()

func _rods(bag: Bag, none: PackedFloat32Array, cells: Array[Cell], rng: RandomNumberGenerator) -> void:
	var look := WreckLook.rod()
	var uv2 := Vector2(look.layer, 0.0)
	var lo := bounds.position
	var hi := bounds.end
	var s := bounds.size
	var thin := s.min_axis_index()
	var long := s.max_axis_index()
	var post := s[long] > 2.2 * maxf(s[(long + 1) % 3], s[(long + 2) % 3])
	for c in cells.size():
		var cell := cells[c]
		var dirs := PackedInt32Array([long]) if post else PackedInt32Array([(thin + 1) % 3, (thin + 2) % 3])
		for ax in dirs:
			var u := (ax + 1) % 3
			var w := (ax + 2) % 3
			for k in (4 if post else 2):
				var p := cell.mid
				if post:
					p[u] = lerpf(lo[u], hi[u], 0.2 if k & 1 else 0.8)
					p[w] = lerpf(lo[w], hi[w], 0.2 if k & 2 else 0.8)
				else:
					var side := u if u != thin else w
					p[side] += cell.half[side] * (0.45 if k else -0.45) * rng.randf_range(0.7, 1.1)
					p[thin] = lerpf(lo[thin], hi[thin], 0.5)
				var a := p
				var b := p
				a[ax] = maxf(cell.mid[ax] - cell.half[ax] * 0.8 - rng.randf_range(0.12, 0.34), lo[ax] + 0.05)
				b[ax] = minf(cell.mid[ax] + cell.half[ax] * 0.8 + rng.randf_range(0.12, 0.34), hi[ax] - 0.05)
				if b[ax] - a[ax] < 0.2:
					continue
				var bend := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.07
				bend[ax] = 0.0
				_rod(bag, none, a + bend, a.lerp(b, 0.2), b + bend * -1.0, uv2, look.color, cell.mid, c)

func _rod(bag: Bag, none: PackedFloat32Array, a: Vector3, m: Vector3, b: Vector3, uv2: Vector2, col: Color, mid_: Vector3, c: int) -> void:
	var pts: Array[Vector3] = [a, m, b]
	for i in 2:
		var p := pts[i]
		var q := pts[i + 1]
		var d := (q - p).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := d.cross(u)
		for k in 3:
			var n0 := (u * cos(k * TAU / 3.0) + w * sin(k * TAU / 3.0))
			var n1 := (u * cos((k + 1) * TAU / 3.0) + w * sin((k + 1) * TAU / 3.0))
			var r := 0.028
			var nr := (n0 + n1).normalized()
			var quad: Array[Vector3] = [p + n0 * r, q + n0 * r, q + n1 * r, p + n0 * r, q + n1 * r, p + n1 * r]
			if (quad[1] - quad[0]).cross(quad[2] - quad[0]).dot(nr) > 0.0:
				quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
			for v in quad:
				_corner(bag, v, nr, Vector2.ZERO, uv2, col, none, 0, mid_, c)
