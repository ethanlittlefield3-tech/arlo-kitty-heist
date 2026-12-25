class_name CityFrame extends RefCounted
## Helps a building's plan: a grid of bays, storeys, pillars and floors, and who carries whom.

enum { S, E, N, W }                   ## sides of a bay: +z, +x, -z, -x

static var made := {}                 ## plan id -> its frame, for whoever puts things in and on it

var p := CityPlan.new()
var nx: int
var nz: int
var bx: float
var bz: float
var ys := PackedFloat32Array()        ## height of each floor; the last is the roof
var t := 0.45
var col := {}                         ## Vector3i(i, level, k) -> part
var slab := {}
var wall := {}                        ## Vector4i(i, level, k, side) -> part

func _init(id: StringName, title: String, bays_x: int, bays_z: int, bay_x: float, bay_z: float, storeys: PackedFloat32Array) -> void:
	p.id = id; p.title = title; p.bay = Vector2(bay_x, bay_z); p.storey_h = storeys[mini(1, storeys.size() - 1)]
	nx = bays_x; nz = bays_z; bx = bay_x; bz = bay_z
	var y := 0.0
	ys.append(0.0)
	for h in storeys: y += h; ys.append(y)

func levels() -> int: return ys.size() - 1
func h(l: int) -> float: return ys[l + 1] - ys[l]
func node(i: int, k: int, y := 0.0) -> Vector3: return Vector3((i - nx * 0.5) * bx, y, (k - nz * 0.5) * bz)
func mid(i: int, k: int, y := 0.0) -> Vector3: return Vector3((i + 0.5 - nx * 0.5) * bx, y, (k + 0.5 - nz * 0.5) * bz)

## A pillar of level l at a corner of the grid. Stands on the pillar under it, on `on`, or on the ground.
func pillar(i: int, l: int, k: int, piece: StringName, on := PackedInt32Array(), tint := Color.WHITE) -> int:
	if on.is_empty() and l > 0 and col.has(Vector3i(i, l - 1, k)): on = PackedInt32Array([col[Vector3i(i, l - 1, k)]])
	var id := p.add(piece, Transform3D(Basis.IDENTITY, node(i, k, ys[l])), CityPart.COLUMN, l, on, 1, tint)
	col[Vector3i(i, l, k)] = id
	return id

## The floor of level l in bay (i, k), resting on the pillars of the storey below.
func floor_bay(i: int, l: int, k: int, piece: StringName, also := PackedInt32Array(), tint := Color.WHITE) -> int:
	var on := PackedInt32Array()
	for c in [Vector3i(i, l - 1, k), Vector3i(i + 1, l - 1, k), Vector3i(i, l - 1, k + 1), Vector3i(i + 1, l - 1, k + 1)]:
		if col.has(c): on.append(col[c])
	on.append_array(also)
	var id := p.add(piece, Transform3D(Basis.IDENTITY, mid(i, k, ys[l])), CityPart.SLAB, l, on, maxi(1, on.size() - 1), tint)
	slab[Vector3i(i, l, k)] = id
	return id

## Where a wall on a side of a bay stands; `out` moves it outwards.
func side_xf(i: int, l: int, k: int, side: int, out := 0.0, up := 0.0) -> Transform3D:
	var c := mid(i, k, ys[l] + up); var a: float = [0.0, PI / 2, PI, -PI / 2][side]
	var b := Basis(Vector3.UP, a); var d := (bz if side == S or side == N else bx) * 0.5 + out
	return Transform3D(b, c + b.z * d)

func under(i: int, l: int, k: int) -> PackedInt32Array:
	return PackedInt32Array([slab[Vector3i(i, l, k)]]) if slab.has(Vector3i(i, l, k)) else PackedInt32Array()

## What carries a wall on a side of a bay: the floor there, or else the pillars at its two ends.
func foot(i: int, l: int, k: int, s: int) -> PackedInt32Array:
	var on := under(i, l, k)
	if not on.is_empty() or l == 0: return on
	var ends: Array = [[Vector3i(i, l, k + 1), Vector3i(i + 1, l, k + 1)], [Vector3i(i + 1, l, k), Vector3i(i + 1, l, k + 1)], [Vector3i(i, l, k), Vector3i(i + 1, l, k)], [Vector3i(i, l, k), Vector3i(i, l, k + 1)]][s]
	for c in ends:
		if col.has(c): on.append(col[c])
	return on

func side(i: int, l: int, k: int, s: int, piece: StringName, role := CityPart.WALL, out := 0.0, tint := Color.WHITE, up := 0.0) -> int:
	var id := p.add(piece, side_xf(i, l, k, s, out, up), role, l, foot(i, l, k, s), 1, tint)
	if role == CityPart.WALL or role == CityPart.CORE: wall[Vector4i(i, l, k, s)] = id
	return id

## Glass in the wall that was just put on that side.
func pane(i: int, l: int, k: int, s: int, piece: StringName, out := 0.0, up := 0.0, along := 0.0) -> int:
	var on := foot(i, l, k, s); var key := Vector4i(i, l, k, s)
	if wall.has(key): on = PackedInt32Array([wall[key]])
	var x := side_xf(i, l, k, s, out, up)
	x.origin += x.basis.x * along
	return p.add(piece, x, CityPart.GLASS, l, on, 1)

## Something standing on the floor of a level, at (x, z) in the building's space.
func put(l: int, x: float, z: float, piece: StringName, turn := 0.0, role := CityPart.PROP, tint := Color.WHITE, up := 0.0) -> int:
	var i := clampi(floori(x / bx + nx * 0.5), 0, nx - 1); var k := clampi(floori(z / bz + nz * 0.5), 0, nz - 1)
	return p.add(piece, Transform3D(Basis(Vector3.UP, turn), Vector3(x, ys[l] + up, z)), role, l, under(i, l, k), 1, tint)

func done() -> CityPlan:
	made[p.id] = self
	p.measure()
	return p
