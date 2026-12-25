class_name ToyBuilding
## A plain building in the city's format, for tests and for the speed test: columns, floors,
## outside walls with windows, inside walls, desks. The real ones come from city/.

class Piece extends RefCounted:
	var id: StringName
	var mesh: Mesh
	var box_xf: Array[Transform3D] = []
	var box_size := PackedVector3Array()
	var stuff: StringName = &"concrete"
	var mass := 100.0
	var hp := 100.0
	var cut := Vector3i.ONE
	var seen := 0.0
	var loose := false

class Part extends RefCounted:
	var piece: StringName
	var xf := Transform3D.IDENTITY
	var role := 0
	var level := 0
	var on := PackedInt32Array()
	var need := 1
	var tint := Color.WHITE
	var tag: StringName = &""

class Plan extends RefCounted:
	var id: StringName = &"toy"
	var title := "Toy"
	var xf := Transform3D.IDENTITY
	var parts: Array = []
	var kit := {}
	var bounds := AABB()
	var storey_h := 4.6
	var bay := Vector2(6.5, 6.5)
	var nodes: Array[Dictionary] = []
	var marks := {}

const STOREY := 4.6
const SLAB_H := 0.45

static var _kit := {}
static var _mats := {}

static func mat(name: StringName, c: Color, rough := 0.9, metal := 0.0) -> Material:
	if not _mats.has(name):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[name] = WreckLook.movable(m)
	return _mats[name]

## A piece made of boxes: [centre, size] each.
static func boxes(id: StringName, list: Array, stuff: StringName, m: Material, mass: float, hp: float, cut: Vector3i) -> Piece:
	if _kit.has(id):
		return _kit[id]
	var p := Piece.new()
	p.id = id
	p.stuff = stuff
	p.mass = mass
	p.hp = hp
	p.cut = cut
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in list:
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		p.box_xf.append(Transform3D(Basis.IDENTITY, c))
		p.box_size.append(s)
		var bm := BoxMesh.new()
		bm.size = s
		st.append_from(bm, 0, Transform3D(Basis.IDENTITY, c))
	st.set_material(m)
	p.mesh = st.commit()
	_kit[id] = p
	return p

static func kit() -> Dictionary:
	if not _kit.is_empty():
		return _kit
	var conc := mat(&"conc", Color(0.72, 0.69, 0.64))
	var wall := mat(&"wall", Color(0.80, 0.70, 0.58))
	var brick := mat(&"brick", Color(0.62, 0.36, 0.27))
	var plas := mat(&"plas", Color(0.90, 0.88, 0.83))
	var glass := mat(&"glass", Color(0.45, 0.62, 0.68, 0.45), 0.1)
	var steel := mat(&"steel", Color(0.35, 0.36, 0.38), 0.5, 0.6)
	var wood := mat(&"wood", Color(0.55, 0.38, 0.24))
	var B := 6.5
	var H := STOREY - SLAB_H
	boxes(&"col", [[Vector3(0, H * 0.5, 0), Vector3(0.8, H, 0.8)]], &"concrete", conc, 3200.0, 300.0, Vector3i(2, 5, 1))
	boxes(&"slab", [[Vector3(0, -SLAB_H * 0.5, 0), Vector3(B, SLAB_H, B)]], &"concrete", conc, 8000.0, 140.0, Vector3i(5, 1, 5))
	var w := B - 0.8
	boxes(&"wall_win", [
		[Vector3(-w * 0.5 + 0.6, H * 0.5, 0), Vector3(1.2, H, 0.3)],
		[Vector3(w * 0.5 - 0.6, H * 0.5, 0), Vector3(1.2, H, 0.3)],
		[Vector3(0, 0.45, 0), Vector3(w - 2.4, 0.9, 0.3)],
		[Vector3(0, H - 0.4, 0), Vector3(w - 2.4, 0.8, 0.3)]], &"brick", brick, 2400.0, 100.0, Vector3i(5, 4, 1))
	boxes(&"pane", [[Vector3(0, 0.9 + (H - 1.7) * 0.5, 0), Vector3(w - 2.4, H - 1.7, 0.06)]], &"glass", glass, 90.0, 1.0, Vector3i.ONE)
	boxes(&"wall", [[Vector3(0, H * 0.5, 0), Vector3(w, H, 0.3)]], &"concrete", wall, 3400.0, 100.0, Vector3i(5, 4, 1))
	boxes(&"part", [[Vector3(0, H * 0.5, 0), Vector3(w, H, 0.16)]], &"plaster", plas, 700.0, 40.0, Vector3i(4, 3, 1))
	boxes(&"desk", [[Vector3(0, 0.95, 0), Vector3(2.0, 0.1, 1.0)], [Vector3(-0.85, 0.45, 0), Vector3(0.12, 0.9, 0.9)], [Vector3(0.85, 0.45, 0), Vector3(0.12, 0.9, 0.9)]], &"wood", wood, 60.0, 30.0, Vector3i.ONE)
	boxes(&"ledge", [[Vector3(0, 0, 0), Vector3(B, 0.25, 0.5)]], &"concrete", conc, 300.0, 40.0, Vector3i.ONE)
	boxes(&"mast", [[Vector3(0, 0.9, 0), Vector3(0.3, 1.8, 0.3)]], &"steel", steel, 200.0, 120.0, Vector3i.ONE)
	return _kit

static func plan(nx := 3, nz := 3, ns := 6, at := Transform3D.IDENTITY, id: StringName = &"toy") -> Plan:
	var pl := Plan.new()
	pl.id = id
	pl.xf = at
	pl.kit = kit()
	var B := 6.5
	var ox := -nx * B * 0.5
	var oz := -nz * B * 0.5
	var cols := {}
	var slabs := {}
	for l in ns:
		var y := l * STOREY
		for x in nx + 1:
			for z in nz + 1:
				var on := PackedInt32Array()
				if l > 0:
					on.append(cols[Vector3i(x, l - 1, z)])
				cols[Vector3i(x, l, z)] = _add(pl, &"col", Vector3(ox + x * B, y, oz + z * B), 0.0, Breakable.COLUMN, l, on, 1)
		for x in nx:
			for z in nz:
				var on := PackedInt32Array([cols[Vector3i(x, l, z)], cols[Vector3i(x + 1, l, z)], cols[Vector3i(x, l, z + 1)], cols[Vector3i(x + 1, l, z + 1)]])
				# The floor over this storey: it is the floor of the next one.
				slabs[Vector3i(x, l + 1, z)] = _add(pl, &"slab", Vector3(ox + (x + 0.5) * B, y + STOREY, oz + (z + 0.5) * B), 0.0, Breakable.SLAB, l + 1, on, 3)
	for l in ns:
		var y := l * STOREY
		for x in nx:
			for side in 2:
				var under: int = slabs.get(Vector3i(x, l, 0 if side == 0 else nz - 1), -1)
				var on := PackedInt32Array([under]) if under >= 0 else PackedInt32Array()
				var i := _add(pl, &"wall_win", Vector3(ox + (x + 0.5) * B, y, oz + (0.0 if side == 0 else nz * B)), 0.0, Breakable.WALL, l, on, 1)
				_add(pl, &"pane", Vector3(ox + (x + 0.5) * B, y, oz + (0.0 if side == 0 else nz * B)), 0.0, Breakable.GLASS, l, PackedInt32Array([i]), 1)
				_add(pl, &"ledge", Vector3(ox + (x + 0.5) * B, y + STOREY - 0.2, oz + (-0.6 if side == 0 else nz * B + 0.6)), 0.0, Breakable.TRIM, l, PackedInt32Array([slabs[Vector3i(x, l + 1, 0 if side == 0 else nz - 1)]]), 1)
		for z in nz:
			for side in 2:
				var under: int = slabs.get(Vector3i(0 if side == 0 else nx - 1, l, z), -1)
				var on := PackedInt32Array([under]) if under >= 0 else PackedInt32Array()
				var i := _add(pl, &"wall_win" if z % 2 == 0 else &"wall", Vector3(ox + (0.0 if side == 0 else nx * B), y, oz + (z + 0.5) * B), 90.0, Breakable.WALL, l, on, 1)
				if z % 2 == 0:
					_add(pl, &"pane", Vector3(ox + (0.0 if side == 0 else nx * B), y, oz + (z + 0.5) * B), 90.0, Breakable.GLASS, l, PackedInt32Array([i]), 1)
		for x in range(1, nx):
			for z in nz:
				if (x + z + l) % 2 == 0:
					var under: int = slabs.get(Vector3i(x, l, z), -1)
					_add(pl, &"part", Vector3(ox + x * B, y, oz + (z + 0.5) * B), 90.0, Breakable.WALL, l, PackedInt32Array([under]) if under >= 0 else PackedInt32Array(), 1)
		for x in nx:
			for z in nz:
				var under: int = slabs.get(Vector3i(x, l, z), -1)
				_add(pl, &"desk", Vector3(ox + (x + 0.5) * B + 1.0, y, oz + (z + 0.5) * B - 0.8), 20.0 * (x + z), Breakable.PROP, l, PackedInt32Array([under]) if under >= 0 else PackedInt32Array(), 1)
	for x in nx:
		_add(pl, &"mast", Vector3(ox + (x + 0.5) * B, ns * STOREY, oz + 0.5 * B), 0.0, Breakable.PROP, ns, PackedInt32Array([slabs[Vector3i(x, ns, 0)]]), 1)
	return pl

static func _add(pl: Plan, piece: StringName, at: Vector3, yaw: float, role: int, level: int, on: PackedInt32Array, need: int) -> int:
	var p := Part.new()
	p.piece = piece
	p.xf = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	p.role = role
	p.level = level
	p.on = on
	p.need = need if not on.is_empty() else 0
	pl.parts.append(p)
	return pl.parts.size() - 1
