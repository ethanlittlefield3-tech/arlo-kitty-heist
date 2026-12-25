class_name CityHalden extends RefCounted
## Halden Court: a long concrete slab of flats on stilts, nine storeys. Deep balconies in front,
## open galleries behind, two stair towers, and a gate three storeys high cut right through it.
## Front is +z in its own space (it faces west in the city).

const NX := 9
const NZ := 2
const BX := 6.0
const BZ := 7.0
const LV := 9

static func gate(i: int, l: int) -> bool: return i >= 3 and i <= 5 and l >= 3 and l <= 5
static func bay(i: int, k: int, l: int) -> bool: return i >= 0 and k >= 0 and i < NX and k < NZ and l >= 0 and l < LV and not gate(i, l)

static func balcony(kind: int) -> StringName:
	var id := StringName("ha_balcony_%d" % kind)
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"board", CityKit.PALE).block(Vector3(0, -0.20, 1.0), Vector3(5.98, 0.42, 2.0), 0.05)
	m.block(Vector3(0, 0.62, 1.92), Vector3(5.98, 1.26, 0.22), 0.06)
	m.block(Vector3(-2.9, 0.62, 0.95), Vector3(0.18, 1.26, 1.75), 0.04)
	if kind == 1:                                   # a wall between neighbours, all the way up
		m.block(Vector3(2.9, 1.95, 1.0), Vector3(0.2, 4.0, 2.0), 0.05)
	elif kind == 2:                                 # a colored panel in the front
		m.mat(&"metal", CityKit.OCHRE).box(Vector3(1.4, 0.66, 2.05), Vector3(2.4, 0.86, 0.05), 0.02)
	m.mat(&"steel", CityKit.DIM).tube(Vector3(-2.2, -0.42, 1.9), Vector3(-2.2, -0.62, 1.9), 0.05, 0.05, 6)
	return CityKit.put(m.piece(id, &"concrete", 3600.0, 120.0, Vector3i(4, 1, 1)))

static func front() -> StringName:
	var id := &"ha_front"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := 4.15
	m.mat(&"board", CityKit.WARM).block(Vector3(-2.75, h / 2, 0), Vector3(0.5, h, 0.28), 0.03).block(Vector3(2.75, h / 2, 0), Vector3(0.5, h, 0.28), 0.03)
	m.block(Vector3(0, h - 0.27, 0), Vector3(5.0, 0.54, 0.28), 0.03)
	return CityKit.put(m.piece(id, &"concrete", 1300.0, 90.0, Vector3i(4, 1, 1)))

static func back() -> StringName:
	var id := &"ha_back"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := 4.15
	m.mat(&"board", CityKit.WARM)
	m.block(Vector3(-2.7, h / 2, 0), Vector3(0.6, h, 0.28), 0.03).block(Vector3(0.55, h / 2, 0), Vector3(0.7, h, 0.28), 0.03).block(Vector3(2.75, h / 2, 0), Vector3(0.5, h, 0.28), 0.03)
	m.block(Vector3(0.05, h - 0.3, 0), Vector3(4.9, 0.6, 0.28), 0.03).block(Vector3(1.7, 0.6, 0), Vector3(1.6, 1.2, 0.28), 0.03)
	return CityKit.put(m.piece(id, &"concrete", 1700.0, 90.0, Vector3i(4, 2, 1)))

static func gallery() -> StringName:
	var id := &"ha_gallery"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"board", CityKit.PALE).block(Vector3(0, -0.20, 0.95), Vector3(5.98, 0.42, 1.9), 0.05)
	m.mat(&"metal", CityKit.TEAL)
	for i in 13: m.box(Vector3(-2.85 + i * 0.475, 0.55, 1.8), Vector3(0.05, 1.1, 0.05), 0.0)
	m.box(Vector3(0, 1.1, 1.8), Vector3(5.98, 0.08, 0.12), 0.0)
	m.solid(Vector3(0, 0.55, 1.8), Vector3(5.98, 1.1, 0.08)).sun_bars(Vector3(0, 0.55, 1.8), 5.75, 1.14, 12, 1, 0.06)
	return CityKit.put(m.piece(id, &"concrete", 2600.0, 110.0, Vector3i(4, 1, 1)))

static func make() -> CityPlan:
	var st := PackedFloat32Array([6.4]); for i in LV - 1: st.append(4.6)
	var f := CityFrame.new(&"halden", "Halden Court", NX, NZ, BX, BZ, st)
	var leg := CityKit.column(6.4, 0.9, 1.7, &"board", CityKit.PALE); var c := CityKit.column(4.6, 0.6, 0.6, &"concrete", CityKit.WARM)
	var flat := CityKit.slab(BX, BZ, &"wood", Color(0.95, 0.86, 0.74), &"bare"); var top := CityKit.slab(BX, BZ, &"gravel", CityKit.WARM, &"bare"); var deck := CityKit.slab(BX, BZ, &"tiles", CityKit.WARM, &"bare")
	var low := CityKit.slab(BX, BZ, &"wood", Color(0.95, 0.86, 0.74), &"lights")
	var party := CityKit.wall(BZ, 4.15, 0.22, &"plaster", CityKit.PALE); var party_door := CityKit.wall(BZ, 4.15, 0.22, &"plaster", CityKit.PALE, Vector2(3.0, 3.3), 0.6)
	var end := CityKit.wall(BZ, 4.6, 0.4, &"board", CityKit.PALE)
	var win := CityKit.glass(5.0, 3.6, 3, 1, CityKit.DARK); var small := CityKit.glass(1.6, 2.35, 1, 1, CityKit.DARK)
	var big := CityKit.beam(18.0, 0.9, 1.7, &"board", CityKit.PALE)
	var spans := {}
	for l in LV + 1:
		if l > 0:
			if l == 6:                              # three deep beams carry what stands over the gate
				for k in NZ + 1: spans[k] = f.p.add(big, Transform3D(Basis.IDENTITY, f.node(3, k, f.ys[l]) + Vector3(9.0, -0.46, 0)), CityPart.BEAM, l, PackedInt32Array([f.col[Vector3i(3, 5, k)], f.col[Vector3i(6, 5, k)]]), 2)
			for i in NX: for k in NZ:
				if not bay(i, k, l - 1) and not bay(i, k, l): continue
				var also := PackedInt32Array([spans[k], spans[k + 1]]) if l == 6 and i >= 3 and i <= 5 else PackedInt32Array()
				f.floor_bay(i, l, k, top if l == LV else (deck if gate(i, l) else (low if l == 1 else flat)), also)
		if l == LV: break
		for i in NX + 1: for k in NZ + 1:
			if not (bay(i, 0, l) or bay(i - 1, 0, l)): continue
			var on := PackedInt32Array([spans[k]]) if l == 6 and (i == 4 or i == 5) else PackedInt32Array()
			f.pillar(i, l, k, leg if l == 0 else c, on)
		if l == 0: continue
		for i in NX:
			if gate(i, l):
				if l == 3:
					for s in [CityFrame.S, CityFrame.N]: f.side(i, l, 1 if s == CityFrame.S else 0, s, CityKit.railing(5.4, CityKit.TEAL))
				continue
			f.side(i, l, 1, CityFrame.S, front()); f.pane(i, l, 1, CityFrame.S, win)
			f.side(i, l, 1, CityFrame.S, balcony(1 if (i + l) % 3 == 0 else (2 if (i * 2 + l) % 3 == 0 else 0)), CityPart.STAIR, 0.0)
			f.side(i, l, 0, CityFrame.N, back()); f.pane(i, l, 0, CityFrame.N, small, 0.0, 1.2, 1.7)
			f.side(i, l, 0, CityFrame.N, gallery(), CityPart.STAIR, 0.0)
			for k in NZ:
				if i < NX - 1 and not gate(i + 1, l): f.side(i, l, k, CityFrame.E, party_door if (i + l + k) % 2 == 0 else party, CityPart.WALL, 0.0)
				elif i == NX - 1: f.side(i, l, k, CityFrame.E, CityMural.piece(1, Vector2(2 * BZ, 8 * 4.6), Rect2((1 - k) * BZ, (l - 1) * 4.6, BZ, 4.6), 0.4), CityPart.WALL, 0.1)
				elif gate(i + 1, l): f.side(i, l, k, CityFrame.E, end, CityPart.WALL, 0.1)
				if i == 0: f.side(i, l, k, CityFrame.W, CityMural.piece(0, Vector2(2 * BZ, 8 * 4.6), Rect2(k * BZ, (l - 1) * 4.6, BZ, 4.6), 0.4), CityPart.WALL, 0.1)
				elif gate(i - 1, l): f.side(i, l, k, CityFrame.W, end, CityPart.WALL, 0.1)
	# parapet
	var par := CityKit.wall(BX, 1.3, 0.3, &"board", CityKit.PALE); var par_e := CityKit.wall(BZ, 1.3, 0.3, &"board", CityKit.PALE)
	for i in NX: f.side(i, LV, 0, CityFrame.N, par); f.side(i, LV, 1, CityFrame.S, par)
	for k in NZ: f.side(0, LV, k, CityFrame.W, par_e); f.side(NX - 1, LV, k, CityFrame.E, par_e)
	# two stair towers at the back, taller than the roof
	for i in [1, 7]:
		var cx: float = f.mid(i, 0).x; var under := {}
		for l in LV + 1:
			var h: float = f.h(mini(l, LV - 1)); var y: float = f.ys[l]
			for s in 4:
				var a: float = [0.0, PI / 2, PI, -PI / 2][s]; var b := Basis(Vector3.UP, a)
				var kind := CityKit.wall(5.4, h, 0.4, &"board", CityKit.PALE, Vector2(1.0, h - 0.9) if s == 2 else (Vector2(3.0, 3.5) if s == 0 else Vector2.ZERO))
				var on := PackedInt32Array([under[s]]) if under.has(s) else PackedInt32Array()
				under[s] = f.p.add(kind, Transform3D(b, Vector3(cx, y, -BZ - 4.8) + b.z * 2.5), CityPart.CORE, l, on)
			if l > 0: f.p.add(CityKit.slab(4.6, 2.0, &"concrete", CityKit.WARM, &"bare", 0.3), Transform3D(Basis.IDENTITY, Vector3(cx, y, -BZ - 3.4)), CityPart.STAIR, l, PackedInt32Array([under[1]]))
		f.p.add(CityKit.slab(5.8, 5.8, &"roof", CityKit.PALE), Transform3D(Basis.IDENTITY, Vector3(cx, f.ys[LV] + 4.6 + 0.45, -BZ - 4.8)), CityPart.SLAB, LV + 1, PackedInt32Array([under[0], under[1], under[2], under[3]]), 3)
	f.p.insides.append(AABB(Vector3(-27, 6.6, -7), Vector3(54, 36, 14)))
	return f.done()
