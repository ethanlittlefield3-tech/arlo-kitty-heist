class_name WreckPiece
extends RefCounted
## One kind of piece from the city's kit, made ready for breaking: its physics shapes and the
## chunks it falls apart into. Cut once per kind, whatever the number of times it is used.
##
## How a piece is cut: every collision box of the piece is split into cells round scattered points
## (each spot belongs to the nearest point). The finished mesh is clipped along the same planes, so
## a broken wall looks exactly like the whole one plus its cracks. The line where a plane meets the
## finish is then broken up into teeth, the same ones on both sides of it, and what the plane cuts
## through (the mesh's true outline there, arches and ledges and all) is closed with a rough face.

const MAX_CHUNKS := 62
const SHRINK := 0.965          ## Physics hulls are a little smaller, so neighbours do not start jammed.
const ROD_STUFF: Array[StringName] = [&"concrete"]

## How the edge of a break runs, by what it is made of: length of a tooth, how far it goes in or
## out (m), and whether the teeth have square corners, as where whole bricks come out. What is not
## here breaks along straight lines.
const TEETH := {
	&"concrete": [0.27, 0.075, false],
	&"brick": [0.25, 0.1, true],
	&"plaster": [0.2, 0.05, false],
	&"wood": [0.16, 0.06, false],
	&"dirt": [0.25, 0.08, false],
}
const WHOLE_BIT := 1.0         ## Things on a piece smaller than this come off whole.
const OUTSIDE := 0.6           ## Ledges and frames may stick out of a piece's boxes this far.
const EPS := 1e-5
const MISSING := 0.45         ## More of a part than this is never torn off without it falling apart.

## What a kilogram of the kit's stuff counts as, and how it sounds (the effects thread's names).
const SURFACE := {&"steel": &"metal", &"dirt": &"dirt"}

var id: StringName
var no := 0                                  ## Its number among all pieces.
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
var tris := 0                                ## Triangles in it.
var ready := false
var kept := false                            ## It came from the disk, cut at an earlier start.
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

## What a worker thread does after `read()`: takes the piece from the disk, and cuts it when it is
## not there yet.
func make() -> void:
	if cut == Vector3i.ONE or box_size.is_empty():
		cut_up()                             # it stays whole: nothing to keep
		return
	var sign_ := WreckShelf.sign_of(self)
	kept = WreckShelf.take(self, sign_)
	if not kept:
		cut_up()
		WreckShelf.put(self, sign_)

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
			var at: Variant = a[Mesh.ARRAY_INDEX]
			tris += ((at as PackedInt32Array).size() if at else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	_surf.clear()
	_out.clear()
	ready = true

## Without the chunks in `gone` (a bit for each): what else has to go because it would hang in the air?
## Answers all that goes, or -1 when too little would be left.
func in_one_piece(gone: int) -> int:
	var best := PackedInt32Array()
	var most := 0.0
	var seen := gone
	for c0 in n:
		if (seen >> c0) & 1:
			continue
		seen |= 1 << c0
		var group := PackedInt32Array([c0])
		var much := 0.0
		var i := 0
		while i < group.size():
			var c := group[i]
			i += 1
			much += share[c]
			for o in near[c]:
				if (seen >> o) & 1 == 0:
					seen |= 1 << o
					group.append(o)
		if much > most:
			most = much
			best = group
	if most < 1.0 - MISSING:
		return -1
	var left := 0
	for c in best:
		left |= 1 << c
	return ((1 << n) - 1) & ~left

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
	var twin := PackedInt32Array()         # the chunk behind each of them, -1 = another box of the piece
	var no := PackedInt32Array()           # a number for each, the same on both sides of it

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
				cells[c].twin.append(-1)
				cells[c].no.append(4096 + i * 64 + j)
			for c in range(first[j], first[j + 1]):
				cells[c].planes.append(Plane(-pl.normal, -pl.d))
				cells[c].twin.append(-1)
				cells[c].no.append(4096 + i * 64 + j)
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
	var me := seeds[k]
	var order: Array = range(seeds.size())
	order.erase(k)
	order.sort_custom(func(a: int, b: int) -> bool: return seeds[a].distance_squared_to(me) < seeds[b].distance_squared_to(me))
	var t := box_xf[box]
	# Ledges and frames hang outside the box: whom a chunk meets out there counts for the finish.
	var wide := _carve(size * 0.5 + Vector3.ONE * OUTSIDE, seeds, k, order)
	for j: int in wide[1]:
		if j >= 0:
			var nrm := (seeds[j] - me).normalized()
			var nn := (t.basis * nrm).normalized()
			c.planes.append(Plane(nn, t * ((me + seeds[j]) * 0.5)))
			c.twin.append(base + j)
			c.no.append(mini(base + k, base + j) * 64 + maxi(base + k, base + j))
	var tight := _carve(size * 0.5, seeds, k, order)
	var faces: Array[PackedVector3Array] = tight[0]
	# Into the piece's space.
	var seen_pts := {}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for f in faces.size():
		var poly := faces[f]
		for v in poly.size():
			var q := t * poly[v]
			poly[v] = q
			var key := (q * 500.0).round()
			if not seen_pts.has(key):
				seen_pts[key] = true
				c.points.append(q)
			lo = lo.min(q)
			hi = hi.max(q)
		if tight[1][f] >= 0:
			c.near.append(base + tight[1][f])
	c.half = (hi - lo) * 0.5
	c.mid = (hi + lo) * 0.5
	for f in faces.size():
		var poly := faces[f]
		for v in range(1, poly.size() - 1):
			c.volume += absf((poly[0] - c.mid).dot((poly[v] - c.mid).cross(poly[v + 1] - c.mid))) / 6.0
	return c

## The room round point `k` of a box with half size `h`: [its faces, whom each face looks at (-1 = out of the box)].
func _carve(h: Vector3, seeds: PackedVector3Array, k: int, order: Array) -> Array:
	var faces: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z)]),
		PackedVector3Array([Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z)]),
		PackedVector3Array([Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z)]),
		PackedVector3Array([Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z)]),
		PackedVector3Array([Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, -h.y, h.z)]),
		PackedVector3Array([Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, -h.y, -h.z)]),
	]
	var from := PackedInt32Array([-1, -1, -1, -1, -1, -1])
	var me := seeds[k]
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
				out_from.append(from[f])
		if not touched:
			continue
		var cap := _ring(rim, nrm)
		if cap.size() >= 3:
			out_faces.append(cap)
			out_from.append(j)
		faces = out_faces
		from = out_from
		reach = _reach(faces, me)
	return [faces, from]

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
var _step := 0.0                             # length of a tooth, 0 = straight breaks
var _deep := 0.0
var _square := false
var _rims := {}                              # chunk * 256 + plane -> where the finish ends there: [from, to, points] each
var _pos := PackedVector3Array()             # corners of the finish, each once
var _tri := PackedInt32Array()

func _clip_mesh(cells: Array[Cell]) -> void:
	var teeth: Array = TEETH.get(stuff, [0.0, 0.0, false])
	if teeth[0] > 0.0:
		var wide := 0.0
		for c in cells:
			wide += c.half[c.half.max_axis_index()] * 2.0 / cells.size()
		_step = clampf(wide / 4.5, teeth[0], teeth[0] * 2.0)
		_deep = teeth[1] * minf(_step / teeth[0], 1.4)
		_square = teeth[2]
	for s in _surf.size():
		_clip_surface(s, cells)

func _clip_surface(s: int, cells: Array[Cell]) -> void:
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
	# Corners at the same place are one corner: only then is it known which triangles share an edge.
	var one := PackedInt32Array()
	one.resize(V.size())
	var pos := PackedVector3Array()
	var known := {}
	for i in V.size():
		var key := (V[i] * 5000.0).round()
		var w: int = known.get(key, -1)
		if w < 0:
			w = pos.size()
			known[key] = w
			pos.append(V[i])
		one[i] = w
		home[i] = _cell_at(cells, V[i])
	var tri := PackedInt32Array()
	tri.resize(idx.size())
	for i in idx.size():
		tri[i] = one[idx[i]]
	_whole_bits(cells, pos, tri, idx, one, home)
	if s == 0:
		_pos = pos
		_tri = PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if home[idx[t]] < 0 or home[idx[t]] != home[idx[t + 1]] or home[idx[t]] != home[idx[t + 2]] or not _bit[tri[t]]:
				_tri.append(tri[t]); _tri.append(tri[t + 1]); _tri.append(tri[t + 2])
	# Edges inside one flat face: there a break runs on, at any other edge its line is pinned.
	var level := {}
	if _step > 0.0:
		for t in range(0, tri.size(), 3):
			var f := (pos[tri[t + 1]] - pos[tri[t]]).cross(pos[tri[t + 2]] - pos[tri[t]]).normalized()
			for k in 3:
				var e := _edge(tri[t + k], tri[t + (k + 1) % 3])
				if level.has(e):
					level[e] = level[e] is Vector3 and (level[e] as Vector3).dot(f) > 0.9998
				else:
					level[e] = f
	var flat := PackedByteArray([0, 0, 0])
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
		var e1 := p1 - p0
		var e2 := p2 - p0
		var face := e1.cross(e2)
		if face.length_squared() < 1e-14:
			continue
		face = face.normalized()
		if _step > 0.0:
			for k in 3:
				var is_level: Variant = level[_edge(tri[t + k], tri[t + (k + 1) % 3])]
				flat[k] = 1 if is_level is bool and is_level else 0
		var d11 := e1.dot(e1)
		var d12 := e1.dot(e2)
		var d22 := e2.dot(e2)
		var inv := 1.0 / (d11 * d22 - d12 * d12)
		for c in cells.size():
			var cell := cells[c]
			var P := PackedVector3Array([p0, p1, p2])
			var L := PackedInt32Array([-1, -2, -3])      # what runs from each corner to the next: an edge of the triangle, or a plane
			var gone := false
			for j in cell.planes.size():
				var nn := cell.planes[j].normal
				var d := cell.planes[j].d
				var over := 0
				for q in P:
					if nn.dot(q) - d > EPS:
						over += 1
				if over == 0:
					continue
				if over == P.size():
					gone = true
					break
				var P2 := PackedVector3Array()
				var L2 := PackedInt32Array()
				var m := P.size()
				for v in m:
					var qa := P[v]
					var qb := P[(v + 1) % m]
					var da := nn.dot(qa) - d
					var db := nn.dot(qb) - d
					if da <= EPS:
						P2.append(qa)
						if db <= EPS:
							L2.append(L[v])
						elif da < -EPS:
							L2.append(L[v])
							P2.append(qa.lerp(qb, da / (da - db)))
							L2.append(j)
						else:
							L2.append(j)
					elif db < -EPS:
						P2.append(qa.lerp(qb, da / (da - db)))
						L2.append(L[v])
				P = P2
				L = L2
				if P.size() < 3:
					gone = true
					break
			if gone:
				continue
			var O := _ragged(P, L, cell, c, face, flat, s == 0)
			var order := _fan(O, face)
			for v in order:
				var p := O[v]
				var w := p - p0
				var x := w.dot(e1)
				var y := w.dot(e2)
				var f1 := (d22 * x - d12 * y) * inv
				var f2 := (d11 * y - d12 * x) * inv
				var f0 := 1.0 - f1 - f2
				_corner(bag, p, (N[i0] * f0 + N[i1] * f1 + N[i2] * f2).normalized(),
					U[i0] * f0 + U[i1] * f1 + U[i2] * f2, W[i0],
					C[i0] * clampf(f0, 0.0, 1.0) + C[i1] * clampf(f1, 0.0, 1.0) + C[i2] * clampf(f2, 0.0, 1.0), T, i0, cell.mid, c)

var _bit := PackedByteArray()

## Small things on a piece (a stone of an arch, a bracket, a lamp) are not cut: each goes whole with
## the chunk that holds its middle.
func _whole_bits(cells: Array[Cell], pos: PackedVector3Array, tri: PackedInt32Array, idx: PackedInt32Array, one: PackedInt32Array, home: PackedInt32Array) -> void:
	var up := PackedInt32Array(range(pos.size()))
	for t in range(0, tri.size(), 3):
		var a := tri[t]
		while up[a] != a:
			up[a] = up[up[a]]
			a = up[a]
		for k in [1, 2]:
			var b := tri[t + k]
			while up[b] != b:
				up[b] = up[up[b]]
				b = up[b]
			if a != b:
				up[b] = a
	var rooms := {}
	for i in pos.size():
		var a := i
		while up[a] != a:
			a = up[a]
		up[i] = a
		rooms[a] = (rooms[a] as AABB).expand(pos[i]) if rooms.has(a) else AABB(pos[i], Vector3.ZERO)
	var goes := {}
	for a: int in rooms:
		var room: AABB = rooms[a]
		if room.size[room.size.max_axis_index()] < WHOLE_BIT:
			goes[a] = maxi(_cell_at(cells, room.get_center()), 0)
	_bit.resize(pos.size())
	_bit.fill(0)
	for i in pos.size():
		if goes.has(up[i]):
			_bit[i] = 1
	for i in home.size():
		if _bit[one[i]]:
			home[i] = goes[up[one[i]]]

static func _edge(a: int, b: int) -> int:
	return a * 100000 + b if a < b else b * 100000 + a

## A number from -1 to 1, always the same for the same two.
static func _luck(a: int, b: int) -> float:
	var x := (a * 73856093) ^ (b * 19349663 + 83492791)
	x = ((x >> 13) ^ x) * 1274126177
	return float((x >> 9) & 0xffff) / 32767.5 - 1.0

## How far the break has left its plane at `x` along the line it draws on a face.
func _tooth(x: float, key: int) -> float:
	var k := floori(x / _step)
	if _square:
		return roundf(_luck(key, k) * 1.4) * _deep
	return lerpf(_luck(key, k), _luck(key, k + 1), x / _step - k) * _deep

## Breaks the cut edges of a flat bit of finish up into teeth. Where a tooth lies and how deep it is
## comes from the place alone, so the chunk on the other side gets the same ones.
func _ragged(P: PackedVector3Array, L: PackedInt32Array, cell: Cell, c: int, face: Vector3, flat: PackedByteArray, keep: bool) -> PackedVector3Array:
	var m := P.size()
	var out := PackedVector3Array()
	var from := PackedInt32Array()
	for v in m:
		var now := L[v]
		var before := L[(v + m - 1) % m]
		var p := P[v]
		from.append(out.size())
		var j := maxi(now, before)
		var e := mini(now, before)
		if _step > 0.0 and j >= 0 and e < 0 and flat[-e - 1] == 1:
			var ax := cell.planes[j].normal.cross(face).abs().max_axis_index()
			p += _slide(cell, c, j, face) * _tooth(p[ax], _key(cell, j, face))
		out.append(p)
		if _step <= 0.0 or now < 0:
			continue
		var a := P[v]
		var b := P[(v + 1) % m]
		var ax := cell.planes[now].normal.cross(face).abs().max_axis_index()
		var run := b[ax] - a[ax]
		var ln := a.distance_to(b)
		if absf(run) < 1e-4 or ln < 0.1:
			continue
		var slide := _slide(cell, c, now, face)
		if slide == Vector3.ZERO:
			continue
		var key := _key(cell, now, face)
		var k := floori(a[ax] / _step) + (1 if run > 0.0 else 0)
		while true:
			var x := k * _step
			var u := (x - a[ax]) / run
			if u >= 1.0:
				break
			if u > 0.0 and u * ln > 0.035 and (1.0 - u) * ln > 0.035:
				var q := a + (b - a) * u
				if _square:
					var one := signf(run) * 0.001
					out.append(q + slide * _tooth(x - one, key))
					out.append(q + slide * _tooth(x + one, key))
				else:
					out.append(q + slide * _tooth(x, key))
			k += 1 if run > 0.0 else -1
	if keep:
		for v in m:
			if L[v] >= 0:
				var pts := PackedVector3Array()
				var last := from[v + 1] if v + 1 < m else out.size()
				for i in range(from[v], last + 1):
					pts.append(out[i % out.size()])
				var id_ := c * 256 + L[v]
				if not _rims.has(id_):
					_rims[id_] = []
				(_rims[id_] as Array).append([P[v], P[(v + 1) % m], pts])
	return out

## The way the finish gives in its own face, for one metre off the plane.
func _slide(cell: Cell, c: int, j: int, face: Vector3) -> Vector3:
	var n_ := cell.planes[j].normal
	var t := n_ - face * n_.dot(face)
	var l := t.length_squared()
	var first := c < cell.twin[j] if cell.twin[j] >= 0 else cell.box == (cell.no[j] - 4096) >> 6
	return Vector3.ZERO if l < 0.3 else t * ((1.0 if first else -1.0) / l)

func _key(cell: Cell, j: int, face: Vector3) -> int:
	return cell.no[j] * 8 + (1 if face.x > 0.3 else 0) + (2 if face.y > 0.3 else 0) + (4 if face.z > 0.3 else 0)

## Triangles of a flat outline that looks along `face`: numbers of its corners, three by three.
static func _fan(P: PackedVector3Array, face: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	if P.size() < 3:
		return out
	if P.size() == 3:
		return PackedInt32Array([0, 1, 2])
	var ax := face.abs().max_axis_index()
	var u := (ax + 1) % 3
	var w := (ax + 2) % 3
	var flat := PackedVector2Array()
	for p in P:
		flat.append(Vector2(p[u], p[w]))
	out = Geometry2D.triangulate_polygon(flat)
	if out.is_empty():
		for v in range(1, P.size() - 1):
			out.append_array([0, v, v + 1])
		return out
	# Seen along +axis (u, w) turns left: a face that looks the other way is wound the other way.
	for i in range(0, out.size(), 3):
		var a := flat[out[i]]
		var left := (flat[out[i + 1]] - a).cross(flat[out[i + 2]] - a) > 0.0
		if left != (face[ax] > 0.0):
			var x := out[i + 1]
			out[i + 1] = out[i + 2]
			out[i + 2] = x
	return out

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
			if pl.normal.dot(p) - pl.d > EPS:
				inside = false
				break
		if inside:
			return c
	return -1

# ---------------------------------------------------------------- what shows inside

## The mesh cut by one plane: its outlines in the plane's own two directions.
class Section extends RefCounted:
	var o := Vector3.ZERO
	var u := Vector3.ZERO
	var w := Vector3.ZERO
	var loops: Array[PackedVector2Array] = []
	var rooms: Array[Rect2] = []

	func flat(p: Vector3) -> Vector2:
		var q := p - o
		return Vector2(q.dot(u), q.dot(w))

var _sections := {}

func _section(no: int, pl: Plane) -> Section:
	if _sections.has(no):
		return _sections[no]
	var out := Section.new()
	_sections[no] = out
	var nn := pl.normal
	out.o = nn * pl.d
	out.u = nn.cross(Vector3.UP if absf(nn.y) < 0.8 else Vector3.RIGHT).normalized()
	out.w = nn.cross(out.u)
	var off := PackedFloat32Array()
	off.resize(_pos.size())
	for i in _pos.size():
		off[i] = nn.dot(_pos[i]) - pl.d
	# Every triangle the plane goes through leads from the edge where it dips under it to the edge
	# where it comes up again. That edge is where the next triangle dips.
	var next := {}
	for t in range(0, _tri.size(), 3):
		var a := _tri[t]
		var b := _tri[t + 1]
		var c := _tri[t + 2]
		var sa := off[a] >= 0.0
		var sb := off[b] >= 0.0
		var sc := off[c] >= 0.0
		if sa == sb and sb == sc:
			continue
		var down := _edge(a, b) if sa and not sb else (_edge(b, c) if sb and not sc else _edge(c, a))
		var up := _edge(a, b) if sb and not sa else (_edge(b, c) if sc and not sb else _edge(c, a))
		next[down] = up
	while not next.is_empty():
		var start: int = next.keys()[0]
		var loop := PackedVector2Array()
		var e := start
		while next.has(e):
			var a := e / 100000
			var b := e % 100000
			var p := _pos[a].lerp(_pos[b], off[a] / (off[a] - off[b]))
			loop.append(out.flat(p))
			var f: int = next[e]
			next.erase(e)
			e = f
		if loop.size() >= 3:
			var room := Rect2(loop[0], Vector2.ZERO)
			for p in loop:
				room = room.expand(p)
			if room.size.x > 0.004 and room.size.y > 0.004:
				out.loops.append(loop)
				out.rooms.append(room)
	return out

## The part of plane `j` that belongs to a chunk: a flat outline without the mesh in it.
func _face_of(cell: Cell, j: int, sec: Section) -> PackedVector2Array:
	var far := bounds.size.length() + 3.0
	var mid_ := cell.mid - cell.planes[j].normal * cell.planes[j].distance_to(cell.mid)
	var P := PackedVector3Array([mid_ + (sec.u + sec.w) * far, mid_ + (sec.w - sec.u) * far, mid_ - (sec.u + sec.w) * far, mid_ + (sec.u - sec.w) * far])
	for k in cell.planes.size():
		if k == j:
			continue
		var nn := cell.planes[k].normal
		var d := cell.planes[k].d
		var over := false
		for q in P:
			if nn.dot(q) > d:
				over = true
				break
		if not over:
			continue
		var P2 := PackedVector3Array()
		var m := P.size()
		for v in m:
			var qa := P[v]
			var qb := P[(v + 1) % m]
			var da := nn.dot(qa) - d
			var db := nn.dot(qb) - d
			if da <= 0.0:
				P2.append(qa)
			if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
				P2.append(qa.lerp(qb, da / (da - db)))
		P = P2
		if P.size() < 3:
			return PackedVector2Array()
	var out := PackedVector2Array()
	for p in P:
		out.append(sec.flat(p))
	return out

## Closes the chunks where the planes went through, and lets steel stick out of broken concrete.
func _fill_cuts(cells: Array[Cell], rng: RandomNumberGenerator) -> void:
	if _bags.is_empty():
		_bags.append(Bag.new())
		_tangents.append(false)
	var bag := _bags[0]
	var none := PackedFloat32Array([1, 0, 0, 1]) if _tangents[0] else PackedFloat32Array()
	var look := WreckLook.inside(stuff)
	var uv2 := Vector2(look.layer, 0.0)
	for c in cells.size():
		var cell := cells[c]
		for j in cell.planes.size():
			var sec := _section(cell.no[j], cell.planes[j])
			if sec.loops.is_empty():
				continue
			var face := _face_of(cell, j, sec)
			if face.size() < 3:
				continue
			var room := Rect2(face[0], Vector2.ZERO)
			for p in face:
				room = room.expand(p)
			var tone: float = rng.randf_range(0.9, 1.06)
			var col := Color(look.color.r * tone, look.color.g * tone, look.color.b * tone, 0.0)
			for i in sec.loops.size():
				if not room.intersects(sec.rooms[i]):
					continue
				for area: PackedVector2Array in Geometry2D.intersect_polygons(sec.loops[i], face):
					_close(bag, none, area, sec, cell, c, j, uv2, col)
					if stuff in ROD_STUFF and cell.twin[j] >= 0 and (c < cell.twin[j]) == (_luck(cell.no[j], 7) > 0.0):
						_rods(bag, none, area, sec, cell, c, j, rng)
	for s in _bags.size():
		_out.append(_shared(_bags[s].arrays(_tangents[s])))
	_bags.clear()
	_rims.clear()
	_sections.clear()

## The same triangles with every corner told once: those that share it point at it. A third less to
## keep and to send, and the graphics card works each of them out once.
static func _shared(a: Array) -> Array:
	if (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return a
	var tool := SurfaceTool.new()
	tool.create_from_arrays(a)
	tool.index()
	tool.optimize_indices_for_cache()
	return tool.commit_to_arrays()

## One rough face over a flat outline. Where the outline is the end of the finish it follows the teeth.
func _close(bag: Bag, none: PackedFloat32Array, area: PackedVector2Array, sec: Section, cell: Cell, c: int, j: int, uv2: Vector2, col: Color) -> void:
	var rims: Array = _rims.get(c * 256 + j, [])
	var nn := cell.planes[j].normal
	var P := PackedVector3Array()
	var m := area.size()
	for v in m:
		var a := area[v]
		var b := area[(v + 1) % m]
		var way := b - a
		var ln := way.length()
		if ln < 1e-4:
			continue
		way /= ln
		var on_it: Array[Array] = []
		for r: Array in rims:
			var mid_ := sec.flat((r[0] + r[1]) * 0.5) - a
			if absf(way.cross(mid_)) < 0.002 and mid_.dot(way) > 0.0 and mid_.dot(way) < ln:
				on_it.append([mid_.dot(way), r])
		if on_it.is_empty():
			_add(P, sec.o + sec.u * a.x + sec.w * a.y)
			_add(P, sec.o + sec.u * b.x + sec.w * b.y)
			continue
		on_it.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for x: Array in on_it:
			var r: Array = x[1]
			var pts: PackedVector3Array = r[2]
			if (sec.flat(r[1]) - sec.flat(r[0])).dot(way) < 0.0:
				pts = pts.duplicate()
				pts.reverse()
			for p in pts:
				_add(P, p)
	if P.size() > 1 and P[0].distance_squared_to(P[-1]) < 1e-7:
		P.remove_at(P.size() - 1)
	if P.size() < 3:
		return
	var flat := PackedVector2Array()
	for p in P:
		flat.append(sec.flat(p))
	var tri := Geometry2D.triangulate_polygon(flat)
	if tri.is_empty():
		flat = area
		tri = Geometry2D.triangulate_polygon(area)
		P = PackedVector3Array()
		for p in area:
			P.append(sec.o + sec.u * p.x + sec.w * p.y)
	for i in range(0, tri.size(), 3):
		var a := P[tri[i]]
		var b := P[tri[i + 1]]
		var d := P[tri[i + 2]]
		if absf((flat[tri[i + 1]] - flat[tri[i]]).cross(flat[tri[i + 2]] - flat[tri[i]])) * 0.5 > 0.05 and _deep > 0.0:
			var q := (a + b + d) / 3.0
			q -= nn * _deep * (0.4 + _luck(roundi(q.x * 40.0) * 7919 + roundi(q.y * 40.0), roundi(q.z * 40.0)))
			_facet(bag, none, a, b, q, nn, uv2, col, cell.mid, c)
			_facet(bag, none, b, d, q, nn, uv2, col, cell.mid, c)
			_facet(bag, none, d, a, q, nn, uv2, col, cell.mid, c)
		else:
			_facet(bag, none, a, b, d, nn, uv2, col, cell.mid, c)

func _add(P: PackedVector3Array, p: Vector3) -> void:
	if P.is_empty() or P[-1].distance_squared_to(p) > 1e-7:
		P.append(p)

## A flat triangle that is seen from the side `way` points to.
func _facet(bag: Bag, none: PackedFloat32Array, a: Vector3, b: Vector3, d: Vector3, way: Vector3, uv2: Vector2, col: Color, mid_: Vector3, c: int) -> void:
	var nr := (b - a).cross(d - a)
	if nr.length_squared() < 1e-12:
		return
	# Godot draws clockwise faces.
	if nr.dot(way) > 0.0:
		var x := b
		b = d
		d = x
	else:
		nr = -nr
	nr = nr.normalized()
	_corner(bag, a, nr, Vector2.ZERO, uv2, col, none, 0, mid_, c)
	_corner(bag, b, nr, Vector2.ZERO, uv2, col, none, 0, mid_, c)
	_corner(bag, d, nr, Vector2.ZERO, uv2, col, none, 0, mid_, c)

## Bars that stick out of one side of a break. While the chunk behind it is there they are inside it.
func _rods(bag: Bag, none: PackedFloat32Array, area: PackedVector2Array, sec: Section, cell: Cell, c: int, j: int, rng: RandomNumberGenerator) -> void:
	var look := WreckLook.rod()
	var uv2 := Vector2(look.layer, 0.0)
	var nn := cell.planes[j].normal
	# Along the wall, and through it.
	var thin := Vector3.ZERO
	thin[bounds.size.min_axis_index()] = 1.0
	var across := Vector2(thin.dot(sec.u), thin.dot(sec.w))
	if across.length() < 0.5:
		across = Vector2.RIGHT
	across = across.normalized()
	var along := across.orthogonal()
	var a0 := INF
	var a1 := -INF
	var t0 := INF
	var t1 := -INF
	for p in area:
		a0 = minf(a0, p.dot(along)); a1 = maxf(a1, p.dot(along))
		t0 = minf(t0, p.dot(across)); t1 = maxf(t1, p.dot(across))
	var ln := a1 - a0
	var thick := t1 - t0
	if ln < 0.25 or thick < 0.2:
		return
	var post := thick > 0.6
	var many := 4 if post else clampi(roundi(ln / 0.5), 1, 4)
	for k in many:
		var at: Vector2
		if post:
			at = along * (lerpf(a0, a1, 0.17 if k & 1 else 0.83)) + across * lerpf(t0, t1, 0.17 if k & 2 else 0.83)
		else:
			at = along * (a0 + ln * (k + rng.randf_range(0.25, 0.75)) / many) + across * lerpf(t0, t1, rng.randf_range(0.35, 0.65))
		if not Geometry2D.is_point_in_polygon(at, area):
			continue
		var p := sec.o + sec.u * at.x + sec.w * at.y
		var side := thin * rng.randf_range(-0.2, 0.2) * minf(thick, 0.5) + nn.cross(thin) * rng.randf_range(-0.3, 0.3)
		var l := rng.randf_range(0.25, 0.75)
		for try in 3:
			if _in_a_box(p + nn * l + side * l, 0.05):
				break
			l *= 0.6
			if try == 2:
				l = 0.0
		if l < 0.1:
			continue
		var m := p + nn * l * 0.55 + side * l * 0.2
		_rod(bag, none, p - nn * 0.12, m, p + nn * l + side * l, uv2, look.color, cell.mid, c)
		if rng.randf() < 0.16 and _in_a_box(m, 0.1):
			_lump(bag, none, m, rng.randf_range(0.06, 0.1), cell.mid, c)

func _in_a_box(p: Vector3, room: float) -> bool:
	for i in box_size.size():
		var q := (box_xf[i].affine_inverse() * p).abs()
		var h := box_size[i] * 0.5 - Vector3.ONE * room
		if q.x < h.x and q.y < h.y and q.z < h.z:
			return true
	return false

## A bit of concrete that still hangs on a bar.
func _lump(bag: Bag, none: PackedFloat32Array, at: Vector3, r: float, mid_: Vector3, c: int) -> void:
	var look := WreckLook.inside(stuff)
	var pts: Array[Vector3] = []
	for k in 6:
		var p := Vector3.ZERO
		p[k >> 1] = r * (1.0 if k & 1 else -1.0) * (1.0 + 0.35 * _luck(k, roundi(at.x * 90.0) + roundi(at.y * 70.0) * 31))
		pts.append(at + p)
	for x in 2:
		for y in 2:
			for z in 2:
				var way := Vector3(x - 0.5, y - 0.5, z - 0.5)
				_facet(bag, none, pts[x], pts[2 + y], pts[4 + z], way, Vector2(look.layer, 0.0), look.color * Color(1, 1, 1, 0), mid_, c)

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
			var r := 0.022
			var nr := (n0 + n1).normalized()
			var quad: Array[Vector3] = [p + n0 * r, q + n0 * r, q + n1 * r, p + n0 * r, q + n1 * r, p + n1 * r]
			if (quad[1] - quad[0]).cross(quad[2] - quad[0]).dot(nr) > 0.0:
				quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
			for v in quad:
				_corner(bag, v, nr, Vector2.ZERO, uv2, col, none, 0, mid_, c)
