class_name CityTower extends RefCounted
## Meridian Tower: offices, 13 storeys. A tall glass lobby, an open shaft up the middle, a garden
## cut out of one corner at the sixth floor and a terrace where the top steps back.

const NX := 5
const NZ := 4
const B := 7.0
const H := 4.6
const LV := 13
const STEP := 9                       # the top part starts here

static func bay(i: int, k: int, l: int) -> bool:
	if i < 0 or k < 0 or i >= NX or k >= NZ or l < 0 or l >= LV: return false
	return i < 4 and k < 3 if l >= STEP else true
static func garden(i: int, k: int, l: int) -> bool: return (l == 5 or l == 6) and i >= 3 and k >= 2 and k < NZ and i < NX
static func shaft(i: int, k: int) -> bool: return i == 3 and k == 1
static func steps(i: int, k: int) -> bool: return i == 2 and k == 1
static func has_floor(i: int, k: int, l: int) -> bool:
	if l < 1 or not bay(i, k, l - 1): return false
	if shaft(i, k) or steps(i, k): return false
	if l == LV: return true
	if l == 1 and k >= 2: return false
	if l == 6 and garden(i, k, 6): return false
	if l >= 3 and l <= 4 and i == 1 and (k == 1 or k == 2): return false      # the well in the offices
	return true

static func frame_piece(h: float) -> StringName:
	var id := StringName("tw_frame_%d" % roundi(h * 100))
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"concrete", CityKit.PALE).block(Vector3(0, 0.02, 0.22), Vector3(B, 0.98, 0.42), 0.04)
	for x in [-3.5, 0.0]: m.block(Vector3(x, h / 2 - 0.47, 0.48), Vector3(0.36, h, 0.92), 0.06)
	m.mat(&"metal", CityKit.BRONZE).box(Vector3(0, 0.54, 0.24), Vector3(B, 0.06, 0.52), 0.0)
	return CityKit.put(m.piece(id, &"concrete", 2100.0, 110.0, Vector3i(5, 1, 1)))

static func glass_piece(h: float) -> StringName:
	var id := StringName("tw_glass_%d" % roundi(h * 100))
	if CityKit.has(id): return id
	var m := CityMesher.new()
	for x in [-1.75, 1.75]:
		m.glass(Color(0.62, 0.55, 0.42)).box(Vector3(x, h / 2, 0), Vector3(3.12, h, 0.03), 0.0)
		m.mat(&"metal", CityKit.BRONZE)
		for e in [-1.52, 0.0, 1.52]: m.box(Vector3(x + e, h / 2, 0), Vector3(0.08, h, 0.14), 0.0)
		m.box(Vector3(x, h - 0.06, 0), Vector3(3.12, 0.12, 0.14), 0.0).box(Vector3(x, h * 0.72, 0), Vector3(3.12, 0.07, 0.12), 0.0)
		m.solid(Vector3(x, h / 2, 0), Vector3(3.12, h, 0.12)).sun_bars(Vector3(x, h / 2, 0), 3.12, h, 2, -0.72, 0.10)
	return CityKit.put(m.piece(id, &"glass", 420.0, 1.0, Vector3i(6, 3, 1)))

static func corner_piece(h: float) -> StringName:
	var id := StringName("tw_corner_%d" % roundi(h * 100))
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"concrete", CityKit.PALE).block(Vector3(0, h / 2 - 0.47, 0), Vector3(1.05, h, 1.05), 0.07)
	return CityKit.put(m.piece(id, &"concrete", 3000.0, 160.0, Vector3i(1, 4, 1)))

static func lobby_piece() -> StringName:
	var id := &"tw_lobby"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := H * 2 - 0.47
	m.glass(Color(0.60, 0.57, 0.48)).box(Vector3(0, h / 2, 0), Vector3(6.1, h, 0.03), 0.0)
	m.mat(&"metal", CityKit.BRONZE)
	for i in 5: m.box(Vector3(-3.05 + i * 1.525, h / 2, 0), Vector3(0.10, h, 0.26), 0.0)
	for y in [0.1, 3.6, h - 0.1]: m.box(Vector3(0, y, 0), Vector3(6.1, 0.18, 0.20), 0.0)
	m.solid(Vector3(0, h / 2, 0), Vector3(6.1, h, 0.14)).sun_bars(Vector3(0, h / 2, 0), 6.1, h, 4, -3.6 / h, 0.17)
	return CityKit.put(m.piece(id, &"glass", 900.0, 1.0, Vector3i(5, 7, 1)))

static func door_piece() -> StringName:
	var id := &"tw_door"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := H * 2 - 0.47
	m.glass(Color(0.60, 0.57, 0.48)).box(Vector3(0, (h + 3.7) / 2, 0), Vector3(6.1, h - 3.7, 0.03), 0.0)
	m.mat(&"metal", CityKit.BRONZE)
	for i in 5: m.box(Vector3(-3.05 + i * 1.525, (h + 3.7) / 2, 0), Vector3(0.10, h - 3.7, 0.26), 0.0)
	for x in [-3.0, 3.0]: m.block(Vector3(x, 1.85, 0), Vector3(0.24, 3.7, 0.4), 0.0)
	m.block(Vector3(0, 3.75, 0.0), Vector3(6.3, 0.30, 0.6), 0.03)
	m.solid(Vector3(0, (h + 3.7) / 2, 0), Vector3(6.1, h - 3.7, 0.14)).sun_bars(Vector3(0, (h + 3.7) / 2, 0), 6.1, h - 3.7, 4, 1, 0.17)
	return CityKit.put(m.piece(id, &"glass", 700.0, 1.0, Vector3i(5, 5, 1)))

static func canopy_piece() -> StringName:
	var id := &"tw_canopy"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"concrete", CityKit.PALE).block(Vector3(0, 0, 2.4), Vector3(13.0, 0.5, 4.8), 0.08)
	m.mat(&"plaster", CityKit.LAMP, 1.4)
	for x in [-4.5, -1.5, 1.5, 4.5]: m.box(Vector3(x, -0.26, 2.6), Vector3(1.6, 0.04, 0.16), 0.0)
	m.mat(&"metal", CityKit.BRONZE).box(Vector3(0, 0.27, 4.72), Vector3(13.0, 0.10, 0.12), 0.0)
	return CityKit.put(m.piece(id, &"concrete", 9000.0, 220.0, Vector3i(8, 1, 3)))

static func roof_piece() -> StringName:
	var id := &"tw_parapet"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"concrete", CityKit.PALE).block(Vector3(0, 0.45, 0.22), Vector3(7.0, 1.85, 0.5), 0.05)
	for x in [-3.5, 0.0]: m.block(Vector3(x, 0.85, 0.48), Vector3(0.36, 2.65, 0.92), 0.06)
	return CityKit.put(m.piece(id, &"concrete", 2400.0, 110.0, Vector3i(5, 1, 1)))

static func make() -> CityPlan:
	var st := PackedFloat32Array(); st.resize(LV); st.fill(H)
	var f := CityFrame.new(&"tower", "Meridian Tower", NX, NZ, B, B, st)
	var c := CityKit.column(H, 0.95, 0.95, &"concrete", CityKit.PALE)
	var offices := CityKit.slab(B, B, &"carpet", Color(0.42, 0.50, 0.55), &"lights")
	var halls := CityKit.slab(B, B, &"tiles", CityKit.PALE, &"lights"); var plain := CityKit.slab(B, B, &"linoleum", CityKit.WARM, &"lights")
	var deck := CityKit.slab(B, B, &"paving", CityKit.WARM, &"lights")
	var top := CityKit.slab(B, B, &"roof", CityKit.PALE, &"lights")
	var fr := frame_piece(H); var gl := glass_piece(H - 1.04); var cn := corner_piece(H)
	var store := CityKit.glass(6.0, H - 0.5, 4, 2)
	var core := CityKit.wall(B, H, 0.35, &"concrete", CityKit.WARM)
	var core_door := CityKit.wall(B, H, 0.35, &"concrete", CityKit.WARM, Vector2(3.2, 3.5))
	for l in LV + 1:
		if l > 0:
			for i in NX: for k in NZ:
				if not has_floor(i, k, l): continue
				var kind := offices
				if l == LV: kind = top
				elif l == STEP and not bay(i, k, l): kind = deck
				elif l == 5 and garden(i, k, 5): kind = deck
				elif l == 1 or (i + k * 3 + l) % 4 == 0: kind = halls
				elif l % 3 == 2: kind = plain
				f.floor_bay(i, l, k, kind)
		if l == LV: break
		for i in NX + 1: for k in NZ + 1:
			if bay(i, k, l) or bay(i - 1, k, l) or bay(i, k - 1, l) or bay(i - 1, k - 1, l): f.pillar(i, l, k, c)
		for i in NX: for k in NZ:
			if not bay(i, k, l): continue
			for s in 4:
				var ni: int = i + [0, 1, 0, -1][s]; var nk: int = k + [1, 0, -1, 0][s]
				if bay(ni, nk, l):
					if garden(ni, nk, l) and not garden(i, k, l) and not shaft(i, k): f.pane(i, l, k, s, store)
					continue
				if garden(i, k, l):
					if l == 5: f.side(i, l, k, s, CityKit.railing(6.0, CityKit.BRONZE, true), CityPart.WALL, 0.1)
					continue
				if l < 2 and k >= 2:
					if l == 0:
						var gate := (s == CityFrame.S and i == 2) or (s == CityFrame.E and k == 2)
						f.pane(i, l, k, s, door_piece() if gate else lobby_piece())
						if gate and s == CityFrame.S: f.p.add(canopy_piece(), f.side_xf(i, l, k, s, 0.3, 4.7), CityPart.BEAM, 0, PackedInt32Array([f.col[Vector3i(2, 0, 4)], f.col[Vector3i(3, 0, 4)]]), 2)
					continue
				f.side(i, l, k, s, fr); f.pane(i, l, k, s, gl, 0.12, 0.56)
			# corners
			for q in 4:
				var a: Vector2i = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(-1, 1)][q]
				if bay(i + a.x, k, l) or bay(i, k + a.y, l) or garden(i, k, l) or (l < 2 and k >= 2): continue
				var ni := i + (1 if a.x > 0 else 0); var nk := k + (1 if a.y > 0 else 0)
				f.p.add(cn, Transform3D(Basis.IDENTITY, f.node(ni, nk, f.ys[l]) + Vector3(a.x * 0.42, 0, a.y * 0.42)), CityPart.WALL, l, PackedInt32Array([f.col[Vector3i(ni, l, nk)]]))
		# the shaft and the stairs
		f.side(3, l, 1, CityFrame.N, core, CityPart.CORE); f.side(3, l, 1, CityFrame.E, core, CityPart.CORE); f.side(3, l, 1, CityFrame.W, core, CityPart.CORE)
		f.side(3, l, 1, CityFrame.S, core_door, CityPart.CORE); f.side(2, l, 1, CityFrame.N, core, CityPart.CORE); f.side(2, l, 1, CityFrame.W, core, CityPart.CORE); f.side(2, l, 1, CityFrame.S, core_door, CityPart.CORE)
		for s in 4:
			for i in [2, 3]:
				var key := Vector4i(i, l, 1, s); var low := Vector4i(i, l - 1, 1, s)
				if l > 0 and f.wall.has(key) and f.wall.has(low): f.p.parts[f.wall[key]].on = PackedInt32Array([f.wall[low]]); f.p.parts[f.wall[key]].need = 1
		stairwell(f, 2, l, 1)
		var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		f.p.add(stair_number(l + 1), f.side_xf(2, l, 1, CityFrame.S, -0.18, 1.9) * turn * Transform3D(Basis.IDENTITY, Vector3(-2.52, 0, 0)), CityPart.PROP, l, PackedInt32Array([f.wall[Vector4i(2, l, 1, CityFrame.S)]]))
	# the house on the roof: the stairs come out here, and the shaft is open from here to the lobby
	var on_top: Array[int] = []
	for q in [[2, CityFrame.N, core], [3, CityFrame.N, core], [2, CityFrame.W, core], [3, CityFrame.E, core_door], [2, CityFrame.S, core_door], [3, CityFrame.S, core]]:
		var under := PackedInt32Array([f.wall[Vector4i(q[0], LV - 1, 1, q[1])]])
		on_top.append(f.p.add(q[2], f.side_xf(q[0], LV, 1, q[1]), CityPart.CORE, LV, under))
	var lid := CityKit.slab(7.2, 7.4, &"roof", CityKit.PALE, &"lights")
	for i in 2: f.slab[Vector3i(2 + i, LV + 1, 1)] = f.p.add(lid, Transform3D(Basis.IDENTITY, f.mid(2 + i, 1, f.ys[LV] + H + 0.45) + Vector3(-0.1 + 0.2 * i, 0, 0)), CityPart.SLAB, LV + 1, PackedInt32Array([on_top[i], on_top[4 + i], on_top[2 + i]]), 2)
	# edges of the roof and the terrace
	for i in NX: for k in NZ:
		for s in 4:
			var ni: int = i + [0, 1, 0, -1][s]; var nk: int = k + [1, 0, -1, 0][s]
			if bay(i, k, LV - 1) and not bay(ni, nk, LV - 1) and not shaft(i, k): f.side(i, LV, k, s, roof_piece())
			if bay(i, k, STEP - 1) and not bay(i, k, STEP) and not bay(ni, nk, STEP - 1): f.side(i, STEP, k, s, roof_piece())
	CityDraft.add(f.p, f.mid(3, 1, 0.12), 2.5, LV * H + 1.4)                    # the shaft: a way up to the house on the roof
	for l in range(1, LV): f.p.add(CityDraft.ring(6.6), Transform3D(Basis.IDENTITY, f.mid(3, 1, f.ys[l] - 0.35)), CityPart.PROP, l, PackedInt32Array([f.wall[Vector4i(3, l - 1, 1, CityFrame.N)], f.wall[Vector4i(3, l - 1, 1, CityFrame.E)], f.wall[Vector4i(3, l - 1, 1, CityFrame.W)]]), 2)
	f.p.add(CityDraft.sign_(), f.side_xf(3, 0, 1, CityFrame.S, 0.18, 4.02), CityPart.PROP, 0, PackedInt32Array([f.wall[Vector4i(3, 0, 1, CityFrame.S)]]))
	f.p.insides.append(AABB(Vector3(-17, 0.2, -13.6), Vector3(34, H * STEP - 0.4, 27.2)))
	return f.done()

## A line of light down the middle of the stairs, a piece for each floor. Origin at its lower end.
static func stair_light(h: float) -> StringName:
	var id := StringName("tw_stair_light_%d" % roundi(h * 100))
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.DARK)
	for y in [0.06, h - 0.06]: m.tube(Vector3(0, y - 0.09, 0), Vector3(0, y + 0.09, 0), 0.075, 0.075, 8)
	m.mat(&"plaster", CityKit.LAMP, 2.4).tube(Vector3(0, 0.14, 0), Vector3(0, h - 0.14, 0), 0.05, 0.05, 8)
	return CityKit.put(m.piece(id, &"glass", 9.0, 2.0, Vector3i(1, 4, 1), 60.0), &"none")

## Which floor it is, in big figures beside the door.
static func stair_number(n: int) -> StringName:
	var id := StringName("tw_floor_%d" % n)
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"plaster", CityKit.SAFETY)
	CityWords.write(m, str(n), Vector3.ZERO, 1.15, 0.2)
	return CityKit.put(m.piece(id, &"plaster", 6.0, 3.0, Vector3i(1, 1, 1), 30.0), &"none")

## Two flights and a landing in one bay, from level l to l + 1.
static func stairwell(f: CityFrame, i: int, l: int, k: int) -> void:
	var h := f.h(l); var c := f.mid(i, k, f.ys[l])
	var wall_n := PackedInt32Array([f.wall[Vector4i(i, l, k, CityFrame.N)]]) if f.wall.has(Vector4i(i, l, k, CityFrame.N)) else PackedInt32Array()
	var land := CityKit.slab(6.5, 1.5, &"concrete", CityKit.WARM, &"bare", 0.3)
	var fl := CityKit.stairs(3.0, h / 2, 3.9)
	var mid := f.p.add(land, Transform3D(Basis.IDENTITY, c + Vector3(0, h / 2, -2.55)), CityPart.STAIR, l, wall_n)
	f.p.add(fl, Transform3D(Basis.IDENTITY, c + Vector3(-1.7, 0, 0.12)), CityPart.STAIR, l, PackedInt32Array([mid]))
	f.p.add(fl, Transform3D(Basis(Vector3.UP, PI), c + Vector3(1.7, h / 2, 0.12)), CityPart.STAIR, l, PackedInt32Array([mid]))
	var low := 1.0 if l == 0 else 0.0
	f.p.add(stair_light(h - low), Transform3D(Basis.IDENTITY, c + Vector3(0, low, 0.12)), CityPart.PROP, l, PackedInt32Array([mid]))
	if l + 1 <= f.levels():
		var s_wall := Vector4i(i, l, k, CityFrame.S)
		f.p.add(land, Transform3D(Basis.IDENTITY, c + Vector3(0, h, 2.7)), CityPart.STAIR, l + 1, PackedInt32Array([f.wall[s_wall]]) if f.wall.has(s_wall) else wall_n)
