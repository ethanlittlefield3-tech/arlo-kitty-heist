class_name CityExchange extends RefCounted
## Union Exchange: a brick station the railway runs straight through. A covered street below,
## the platforms at the second floor, a well through the upper floors to a glass roof.
## The rail runs along x through the middle (z = 0) at the height of floor 2.

const NX := 6
const NZ := 4
const B := 7.0
const H := 4.6
const LV := 7

static func hall(k: int, l: int) -> bool: return (k == 1 or k == 2) and l < 4      # the street and the rail hall
static func well(i: int, k: int) -> bool: return (i == 2 or i == 3) and (k == 1 or k == 2)
static func has_floor(i: int, k: int, l: int) -> bool:
	if l == 1 or l == 3: return not hall(k, l)
	if l >= 4 and well(i, k): return false
	return l >= 1

## A stone arch two storeys high.
static func arch() -> StringName:
	var id := &"ex_arch"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := H * 2; var r := 2.35; var top := 7.9; var hw := B / 2
	var o := PackedVector2Array([Vector2(-hw, 0), Vector2(-r, 0)])
	for i in 13: var a := PI - PI * i / 12; o.append(Vector2(cos(a) * r, top - r + sin(a) * r))
	o.append_array([Vector2(r, 0), Vector2(hw, 0), Vector2(hw, h), Vector2(-hw, h)])
	m.mat(&"stone", CityKit.PALE).plate(o, -0.35, 0.35)
	m.mat(&"stone", CityKit.WARM)
	for i in 13:                                   # the ring of wedge stones
		var a := PI - PI * (i + 0.0) / 12; var c := Vector2(cos(a), sin(a)); var big := 1.35 if i == 6 else 1.0
		m.push(Transform3D(Basis(Vector3.BACK, a - PI / 2), Vector3(c.x * (r + 0.28), top - r + c.y * (r + 0.28), 0.30)))
		m.box(Vector3(0, 0.06 if i == 6 else 0.0, 0), Vector3(0.56, 0.6 * big, 0.34 * big), 0.03); m.pop()
	for sx in [-1.0, 1.0]:
		m.box(Vector3(sx * (hw - 0.45), 0.45, 0.42), Vector3(1.1, 0.9, 0.3), 0.05).box(Vector3(sx * (hw - 0.45), h / 2, 0.40), Vector3(0.8, h, 0.16), 0.03).box(Vector3(sx * (hw - 0.45), top - r, 0.44), Vector3(1.1, 0.36, 0.28), 0.04)
	m.box(Vector3(0, h - 0.2, 0.45), Vector3(B, 0.5, 0.36), 0.05)
	m.solid(Vector3(-hw + 0.57, h / 2, 0), Vector3(1.15, h, 0.7)).solid(Vector3(hw - 0.57, h / 2, 0), Vector3(1.15, h, 0.7)).solid(Vector3(0, h - 0.65, 0), Vector3(4.7, 1.3, 0.7))
	m.solid(Vector3(-1.95, 7.1, 0), Vector3(0.9, 1.4, 0.7), Basis(Vector3.BACK, 0.7)).solid(Vector3(1.95, 7.1, 0), Vector3(0.9, 1.4, 0.7), Basis(Vector3.BACK, -0.7))
	return CityKit.put(m.sun_solid().piece(id, &"concrete", 9000.0, 220.0, Vector3i(6, 7, 1)))

## A tall station window between brick piers, two storeys.
static func tall() -> StringName:
	var id := &"ex_tall"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := H * 2
	m.mat(&"brick", CityKit.WARM)
	for sx in [-1.0, 1.0]: m.block(Vector3(sx * 2.95, h / 2, 0.05), Vector3(1.1, h, 0.62), 0.03)
	m.block(Vector3(0, 0.5, 0), Vector3(4.8, 1.0, 0.5), 0.02).block(Vector3(0, h - 0.55, 0), Vector3(4.8, 1.1, 0.5), 0.02)
	m.mat(&"stone", CityKit.PALE).box(Vector3(0, 1.06, 0.12), Vector3(5.0, 0.2, 0.7), 0.04).box(Vector3(0, h - 1.05, 0.2), Vector3(5.1, 0.34, 0.5), 0.04)
	for sx in [-1.0, 1.0]: m.box(Vector3(sx * 2.95, h - 1.0, 0.22), Vector3(1.24, 0.3, 0.5), 0.04).box(Vector3(sx * 2.95, 0.3, 0.2), Vector3(1.24, 0.6, 0.5), 0.05)
	return CityKit.put(m.piece(id, &"brick", 6000.0, 170.0, Vector3i(5, 6, 1)))

static func bricks() -> StringName:
	var id := &"ex_brick"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := H
	m.mat(&"brick", CityKit.WARM)
	for x in [-3.15, 0.0, 3.15]: m.block(Vector3(x, h / 2, 0.02), Vector3(0.70 if x != 0.0 else 0.9, h, 0.5), 0.02)
	for x in [-1.625, 1.625]: m.block(Vector3(x, 0.35, 0), Vector3(2.35, 0.7, 0.42), 0.0).block(Vector3(x, h - 0.4, 0), Vector3(2.35, 0.8, 0.42), 0.0)
	m.mat(&"stone", CityKit.PALE)
	for x in [-1.625, 1.625]: m.box(Vector3(x, 0.74, 0.14), Vector3(2.6, 0.16, 0.62), 0.03).box(Vector3(x, h - 0.72, 0.16), Vector3(2.7, 0.34, 0.36), 0.03)
	m.box(Vector3(0, 0.0, 0.2), Vector3(B, 0.22, 0.36), 0.03)
	return CityKit.put(m.piece(id, &"brick", 5200.0, 130.0, Vector3i(5, 3, 1)))

static func cornice() -> StringName:
	var id := &"ex_cornice"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"stone", CityKit.PALE).block(Vector3(0, 0.55, 0.0), Vector3(B, 1.5, 0.5), 0.03)
	m.box(Vector3(0, 0.0, 0.45), Vector3(B, 0.36, 0.9), 0.05).box(Vector3(0, -0.3, 0.3), Vector3(B, 0.3, 0.55), 0.05).box(Vector3(0, 1.32, 0.0), Vector3(B, 0.18, 0.7), 0.04)
	for i in 7: m.box(Vector3(-3.0 + i, -0.28, 0.58), Vector3(0.34, 0.34, 0.5), 0.03)
	return CityKit.put(m.piece(id, &"concrete", 5200.0, 150.0, Vector3i(5, 1, 1)))

## The end of the rail hall: 14 m wide, open, with a stone frame.
static func portal() -> StringName:
	var id := &"ex_portal"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"stone", CityKit.PALE).block(Vector3(0, 8.2, 0), Vector3(14.0, 2.0, 0.8), 0.06)
	for sx in [-1.0, 1.0]: m.block(Vector3(sx * 6.5, 3.6, 0), Vector3(1.0, 7.2, 0.8), 0.05)
	m.mat(&"stone", CityKit.WARM).box(Vector3(0, 9.0, 0.3), Vector3(14.0, 0.5, 0.7), 0.05).box(Vector3(0, 7.3, 0.2), Vector3(14.0, 0.26, 0.7), 0.04)
	return CityKit.put(m.piece(id, &"concrete", 16000.0, 260.0, Vector3i(10, 6, 1)))

static func make() -> CityPlan:
	var st := PackedFloat32Array(); st.resize(LV); st.fill(H)
	var f := CityFrame.new(&"exchange", "Union Exchange", NX, NZ, B, B, st)
	var c := CityKit.column(H, 0.85, 0.85, &"stone", CityKit.PALE); var cs := CityKit.column(H, 0.8, 0.8, &"concrete", CityKit.WARM); var mid := CityKit.column(H, 1.3, 1.3, &"stone", CityKit.WARM)
	var stone := CityKit.slab(B, B, &"tiles", CityKit.WARM, &"ribs"); var platform := CityKit.slab(B, B, &"herringbone", CityKit.WARM, &"ribs"); var wood := CityKit.slab(B, B, &"wood", CityKit.PALE, &"lights"); var deck := CityKit.slab(B, B, &"concrete", CityKit.DIM, &"ribs", 0.55); var top := CityKit.slab(B, B, &"gravel", CityKit.PALE, &"bare")
	var girder := CityKit.beam(2 * B, 0.8, 1.4, &"concrete", CityKit.WARM)
	var tall_glass := CityKit.glass(4.8, H * 2 - 2.1, 4, 4, CityKit.TEAL, Color(0.62, 0.60, 0.50)); var small := CityKit.glass(2.3, 3.0, 2, 3, CityKit.TEAL, Color(0.58, 0.56, 0.48))
	var over := {}
	for l in LV + 1:
		if l == 4:
			for i in NX + 1:                       # girders over the rail hall
				over[i] = f.p.add(girder, Transform3D(Basis(Vector3.UP, PI / 2), f.node(i, 2, f.ys[4] - 0.45)), CityPart.BEAM, 4, PackedInt32Array([f.col[Vector3i(i, 3, 1)], f.col[Vector3i(i, 3, 3)]]), 2)
		if l > 0:
			for i in NX: for k in NZ:
				if not has_floor(i, k, l): continue
				var also := PackedInt32Array([over[i], over[i + 1]]) if l == 4 and (k == 1 or k == 2) else PackedInt32Array()
				f.floor_bay(i, l, k, top if l == LV else (deck if l == 2 and hall(k, l) else (platform if l == 2 else (stone if l <= 3 else wood))), also)
		if l == LV: break
		for i in NX + 1: for k in NZ + 1:
			if k == 2 and (l == 2 or l == 3): continue
			if k == 2 and l >= 4 and i == 3: continue
			var on := PackedInt32Array([over[i]]) if l == 4 and k == 2 else PackedInt32Array()
			f.pillar(i, l, k, mid if k == 2 and l < 2 else (c if l < 4 else cs), on)
		for i in NX: for s in [CityFrame.S, CityFrame.N]:
			var k := NZ - 1 if s == CityFrame.S else 0
			if l == 0:
				var a := f.p.add(arch(), f.side_xf(i, 0, k, s, 0.35), CityPart.WALL, 0)
				if s == CityFrame.S and i > 0: f.p.nodes.append({part = a, node = CityBanner.make.bind(i % 2), xf = f.side_xf(i, 0, k, s, 1.05, 8.7).translated_local(Vector3(-B / 2, 0, 0))})
			elif l == 2:
				f.side(i, 2, k, s, tall(), CityPart.WALL, 0.3); f.pane(i, 2, k, s, tall_glass, 0.3, 1.0)
			elif l >= 4:
				f.side(i, l, k, s, bricks(), CityPart.WALL, 0.3)
				for x in [-1.625, 1.625]: f.pane(i, l, k, s, small, 0.3, 0.8, x)
		for k in NZ: for s in [CityFrame.E, CityFrame.W]:
			var i := NX - 1 if s == CityFrame.E else 0
			if l == 0 and (k == 0 or k == 3): f.p.add(arch(), f.side_xf(i, 0, k, s, 0.35), CityPart.WALL, 0)
			elif l == 2 and (k == 0 or k == 3): f.side(i, 2, k, s, tall(), CityPart.WALL, 0.3); f.pane(i, 2, k, s, tall_glass, 0.3, 1.0)
			elif l >= 4:
				f.side(i, l, k, s, bricks(), CityPart.WALL, 0.3)
				for x in [-1.625, 1.625]: f.pane(i, l, k, s, small, 0.3, 0.8, x)
	for s in [CityFrame.E, CityFrame.W]:
		var i := NX - 1 if s == CityFrame.E else 0
		var x := f.side_xf(i, 2, 1, s, 0.35); x.origin.z = 0.0
		var ci := NX if s == CityFrame.E else 0
		f.p.add(portal(), x, CityPart.WALL, 2, PackedInt32Array([f.col[Vector3i(ci, 2, 1)], f.col[Vector3i(ci, 2, 3)]]), 1)
	for i in NX: f.side(i, LV, NZ - 1, CityFrame.S, cornice(), CityPart.WALL, 0.3); f.side(i, LV, 0, CityFrame.N, cornice(), CityPart.WALL, 0.3)
	for k in NZ: f.side(0, LV, k, CityFrame.W, cornice(), CityPart.WALL, 0.3); f.side(NX - 1, LV, k, CityFrame.E, cornice(), CityPart.WALL, 0.3)
	# the rails through the hall
	for i in NX: f.p.add(CityRail.deck(false), Transform3D(Basis.IDENTITY, f.node(i, 2, CityLayout.RAIL_TOP) + Vector3(B / 2, 0, 0)), CityPart.SLAB, 2, PackedInt32Array([f.slab[Vector3i(i, 2, 1)], f.slab[Vector3i(i, 2, 2)]]), 1, Color.WHITE, &"track")
	# railings round the well and along the platforms
	var r := CityKit.railing(6.2, CityKit.TEAL)
	for l in range(4, LV):
		for i in [2, 3]: f.side(i, l, 0, CityFrame.S, r); f.side(i, l, 3, CityFrame.N, r)
		for k in [1, 2]: f.side(1, l, k, CityFrame.E, r); f.side(4, l, k, CityFrame.W, r)
	f.p.insides.append(AABB(Vector3(-20.6, 0.2, -13.6), Vector3(41.2, LV * H - 0.6, 27.2)))
	return f.done()
