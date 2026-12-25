class_name CityCorners extends RefCounted
## The low corners of the block: a row of old shops in the south east, one to three storeys with flat
## roofs to jump between and an alley, and a filling station in the south west. Front = +z.

const NX := 8
const NZ := 2
const B := 7.0
const H := 4.6
const TALL := [2, 2, 1, 1, 0, 3, 3, 2]                 # storeys over each bay; 0 is the alley
const SHOP := [["BAKERY", 0], ["RADIO", 1], ["NOODLES", 2], ["NOODLES", 3], ["", 0], ["HARDWARE", 4], ["HARDWARE", 5], ["LAUNDRY", 6]]
const PAINT := [Color(0.72, 0.24, 0.13), Color(0.16, 0.27, 0.36), Color(0.62, 0.14, 0.10), Color(0.62, 0.14, 0.10), Color(0.16, 0.30, 0.24), Color(0.16, 0.30, 0.24), Color(0.36, 0.44, 0.48)]

static func bay(i: int, k: int, l: int) -> bool: return i >= 0 and i < NX and k >= 0 and k < NZ and l >= 0 and l < TALL[i]
static func house(i: int) -> int: return [0, 0, 1, 1, -1, 2, 2, 3][i]

## A shop front: a window, a wide way in, the name over it. `half`: 0 the whole name, 1 left half, 2 right half.
static func front(kind: int, word: String, door_left: bool) -> StringName:
	var id := StringName("sh_front_%d%s" % [kind, "l" if door_left else "r"])
	if CityKit.has(id): return id
	var m := CityMesher.new(); var c: Color = PAINT[kind]; var s := -1.0 if door_left else 1.0
	m.mat(&"metal", c)
	for x in [-3.32, 3.32]: m.block(Vector3(x, 1.75, 0.05), Vector3(0.36, 3.5, 0.5), 0.04)
	m.block(Vector3(-s * 0.22, 1.75, 0.05), Vector3(0.24, 3.5, 0.42), 0.03)
	m.block(Vector3(-s * 1.75, 0.35, 0.05), Vector3(2.9, 0.7, 0.4), 0.03)
	m.block(Vector3(0, 4.02, 0.08), Vector3(7.0, 1.1, 0.56), 0.04); m.box(Vector3(0, 4.62, 0.2), Vector3(7.0, 0.14, 0.84), 0.03).box(Vector3(0, 3.46, 0.16), Vector3(7.0, 0.1, 0.6), 0.02)
	m.mat(&"plaster", Color(1.0, 0.90, 0.68), 1.3); CityWords.write(m, word, Vector3(0, 4.02, 0.37), 0.66, 0.17, 0.05)
	for i in 10:                                          # the awning over the window
		var x0 := -s * 1.75 - 1.5 + i * 0.3; m.mat(&"plaster", c * 1.2 if i % 2 == 0 else Color(0.93, 0.91, 0.86))
		m.quad(Vector3(x0, 3.42, 0.4), Vector3(x0 + 0.3, 3.42, 0.4), Vector3(x0 + 0.3, 2.86, 1.7), Vector3(x0, 2.86, 1.7)); m.quad(Vector3(x0, 2.86, 1.7), Vector3(x0 + 0.3, 2.86, 1.7), Vector3(x0 + 0.3, 3.40, 0.4), Vector3(x0, 3.40, 0.4))
		m.quad(Vector3(x0, 2.86, 1.7), Vector3(x0 + 0.3, 2.86, 1.7), Vector3(x0 + 0.3, 2.64, 1.7), Vector3(x0, 2.64, 1.7))
	return CityKit.put(m.piece(id, &"steel", 1500.0, 80.0, Vector3i(4, 3, 1)))

## A brick wall without windows, with something painted on it long ago.
static func painted(word: String, small: String) -> StringName:
	var id := StringName("sh_wall_" + word)
	if CityKit.has(id): return id
	var m := CityMesher.new(); m.mat(&"brick", CityKit.WARM).block(Vector3(0, H / 2, 0), Vector3(B, H, 0.35), 0.02)
	m.mat(&"plaster", Color(0.80, 0.76, 0.68)); CityWords.write(m, word, Vector3(0, H * 0.60, 0.185), 1.5, 0.19); CityWords.write(m, small, Vector3(0, H * 0.27, 0.185), 0.52, 0.17)
	return CityKit.put(m.piece(id, &"brick", 5200.0, 130.0, Vector3i(5, 4, 1)))

static func shops() -> CityPlan:
	var st := PackedFloat32Array([H, H, H])
	var f := CityFrame.new(&"shops", "Mill Row", NX, NZ, B, B, st)
	var c := CityKit.column(H, 0.5, 0.5, &"concrete", CityKit.WARM); var floor_ := CityKit.slab(B, B, &"wood", CityKit.PALE, &"lights"); var top := CityKit.slab(B, B, &"roof", CityKit.PALE, &"lights")
	var plain := CityKit.wall(B, H, 0.35, &"brick", CityKit.WARM); var door := CityKit.wall(B, H, 0.35, &"brick", CityKit.WARM, Vector2(3.2, 3.5), 1.2); var party := CityKit.wall(B, 4.15, 0.22, &"plaster", CityKit.PALE); var party_door := CityKit.wall(B, 4.15, 0.22, &"plaster", CityKit.PALE, Vector2(3.2, 3.4), 1.0)
	var win := CityKit.glass(2.3, 3.0, 2, 3, CityKit.TEAL, Color(0.58, 0.56, 0.48)); var pane := CityKit.glass(2.7, 2.75, 2, 1, CityKit.DARK, Color(0.60, 0.60, 0.52)); var edge := CityKit.wall(B, 1.15, 0.35, &"brick", CityKit.WARM)
	var brick := [Color(1.0, 0.96, 0.92), Color(0.80, 0.84, 0.90), Color(1.22, 1.12, 0.96), Color(0.86, 0.74, 0.68)]
	for l in 4:
		for i in NX: for k in NZ:
			if l > 0 and bay(i, k, l - 1): f.floor_bay(i, l, k, floor_ if bay(i, k, l) else top)
		for i in NX + 1: for k in NZ + 1:
			if bay(i, 0, l) or bay(i - 1, 0, l): f.pillar(i, l, k, c)
		for i in NX:
			if not bay(i, 0, l):
				if l > 0 and bay(i, 0, l - 1):                 # the edge of a roof
					var t: Color = brick[house(i)]
					for k in NZ:
						if not bay(i - 1, k, l): if not bay(i - 1, k, l - 1): f.side(i, l, k, CityFrame.W, edge, CityPart.WALL, -0.1, t)
						if not bay(i + 1, k, l): if not bay(i + 1, k, l - 1): f.side(i, l, k, CityFrame.E, edge, CityPart.WALL, -0.1, t)
					f.side(i, l, 1, CityFrame.S, edge, CityPart.WALL, 0.15, t); f.side(i, l, 0, CityFrame.N, edge, CityPart.WALL, 0.15, t)
				continue
			var t: Color = brick[house(i)]; var left := i % 2 == 0
			if l == 0:
				f.side(i, 0, 1, CityFrame.S, front(SHOP[i][1], SHOP[i][0], left), CityPart.WALL, 0.1); f.pane(i, 0, 1, CityFrame.S, pane, 0.1, 0.7, 1.75 if left else -1.75)
				f.side(i, 0, 0, CityFrame.N, door if i % 2 == 1 else plain, CityPart.WALL, 0.1, t)
			else:
				for q in [[1, CityFrame.S], [0, CityFrame.N]]:
					f.side(i, l, q[0], q[1], CityExchange.bricks(), CityPart.WALL, 0.15, t)
					for x in [-1.625, 1.625]: f.pane(i, l, q[0], q[1], win, 0.15, 0.8, x)
			for k in NZ:
				for s in [CityFrame.E, CityFrame.W]:
					var ni: int = i + (1 if s == CityFrame.E else -1)
					if not bay(ni, k, l):
						var w := plain
						if i == 7 and l == 0 and k == 1: w = painted("EAT", "GOOD NOODLES")
						elif i == 0 and l == 1 and k == 1: w = painted("NUNCHUCK", "RADIO AND TV")
						elif i == 5 and l == 1 and k == 1: w = painted("PAINT", "ROPE AND NAILS")
						f.side(i, l, k, s, w, CityPart.WALL, 0.1, t)
					elif s == CityFrame.E and house(ni) != house(i): f.side(i, l, k, s, party_door if l == 0 and k == 0 else party)
	f.p.insides.append(AABB(Vector3(-27.8, 0.2, -6.8), Vector3(27.6, 4.0, 13.6))); f.p.insides.append(AABB(Vector3(7.2, 0.2, -6.8), Vector3(20.6, 8.8, 13.6)))
	return f.done()

# ================================================================ the filling station

static func canopy() -> StringName:
	if CityKit.has(&"fu_canopy"): return &"fu_canopy"
	var m := CityMesher.new(); var a := 10.0; var b := 13.0
	m.mat(&"metal", CityKit.PALE).block(Vector3(0, 0.45, 0), Vector3(a, 0.9, b), 0.03); m.mat(&"metal", CityKit.SIGNAL)
	for z in [-b / 2 - 0.02, b / 2 + 0.02]: m.box(Vector3(0, 0.55, z), Vector3(a, 0.44, 0.06), 0.0)
	m.mat(&"plaster", CityKit.LAMP, 2.4)
	for x in [-2.6, 2.6]: for z in [-3.6, 0.0, 3.6]: m.box(Vector3(x, -0.02, z), Vector3(1.1, 0.05, 1.1), 0.0)
	m.mat(&"metal", CityKit.DIM)
	for z in [-4.0, 0.0, 4.0]: m.box(Vector3(0, 0.95, z), Vector3(a, 0.12, 0.3), 0.0)
	return CityKit.put(m.piece(&"fu_canopy", &"steel", 5200.0, 120.0, Vector3i(6, 1, 7)))

static func island() -> StringName:
	if CityKit.has(&"fu_island"): return &"fu_island"
	var m := CityMesher.new(); m.mat(&"concrete", CityKit.PALE).block(Vector3(0, 0.09, 0), Vector3(1.5, 0.18, 6.4), 0.05); m.mat(&"metal", CityKit.SAFETY)
	for z in [-2.95, 2.95]: m.block(Vector3(0, 0.62, z), Vector3(0.9, 0.9, 0.16), 0.05)
	return CityKit.put(m.piece(&"fu_island", &"concrete", 1500.0, 150.0, Vector3i(1, 1, 4)))

static func post() -> StringName:
	if CityKit.has(&"fu_post"): return &"fu_post"
	var m := CityMesher.new(); m.mat(&"metal", CityKit.PALE).block(Vector3(0, 3.0, 0), Vector3(0.5, 6.0, 0.5), 0.05); m.mat(&"metal", CityKit.SIGNAL).box(Vector3(0, 0.7, 0), Vector3(0.54, 1.0, 0.54), 0.05)
	return CityKit.put(m.piece(&"fu_post", &"steel", 900.0, 170.0, Vector3i(1, 4, 1)))

## The tall sign at the road, to be read from both sides.
static func pylon() -> StringName:
	if CityKit.has(&"fu_pylon"): return &"fu_pylon"
	var m := CityMesher.new(); m.mat(&"metal", CityKit.DIM)
	for x in [-1.3, 1.3]: m.block(Vector3(x, 6.0, 0), Vector3(0.32, 12.0, 0.32), 0.03)
	m.mat(&"metal", CityKit.SIGNAL).block(Vector3(0, 10.4, 0), Vector3(5.4, 2.6, 0.5), 0.10); m.mat(&"metal", Color(0.13, 0.15, 0.18)).block(Vector3(0, 7.6, 0), Vector3(4.0, 2.6, 0.4), 0.05)
	for s in 2:
		m.push(Transform3D(Basis(Vector3.UP, PI * s), Vector3.ZERO)); m.mat(&"plaster", Color(1.0, 0.96, 0.88), 1.6); CityWords.write(m, "KESTREL", Vector3(0, 10.55, 0.265), 1.0, 0.19); CityWords.write(m, "FUEL", Vector3(0, 9.5, 0.265), 0.42, 0.18)
		m.mat(&"plaster", Color(1.0, 0.70, 0.22), 2.2); CityWords.write(m, "U 3.49", Vector3(0, 8.25, 0.215), 0.62, 0.17); CityWords.write(m, "D 3.86", Vector3(0, 7.35, 0.215), 0.62, 0.17); CityWords.write(m, "E 0.42", Vector3(0, 6.6, 0.215), 0.42, 0.17); m.pop()
	return CityKit.put(m.piece(&"fu_pylon", &"steel", 1700.0, 90.0, Vector3i(3, 6, 1)), &"own")

static func fuel() -> CityPlan:
	var f := CityFrame.new(&"fuel", "Kestrel Fuel", 2, 1, B, B, PackedFloat32Array([H]))
	# the shop: two bays at the back
	var c := CityKit.column(H, 0.5, 0.5, &"concrete", CityKit.WARM); var top := CityKit.slab(B, B, &"roof", CityKit.PALE, &"lights"); var back := CityKit.wall(B, H, 0.3, &"plaster", CityKit.PALE); var glass := CityKit.glass(6.4, 3.6, 4, 1, CityKit.DARK, Color(0.60, 0.60, 0.52)); var way := CityKit.wall(B, H, 0.3, &"metal", CityKit.PALE, Vector2(3.4, 3.6)); var band := CityKit.wall(B, 1.3, 0.4, &"metal", CityKit.SIGNAL)
	for i in 3: for k in 2: f.pillar(i, 0, k, c)
	for i in 2: f.floor_bay(i, 1, 0, top)
	f.side(0, 0, 0, CityFrame.S, way); f.pane(1, 0, 0, CityFrame.S, glass)
	for q in [[0, CityFrame.N], [1, CityFrame.N], [0, CityFrame.W], [1, CityFrame.E]]: f.side(q[0], 0, 0, q[1], back)
	for q in [[0, CityFrame.N], [1, CityFrame.N], [0, CityFrame.W], [1, CityFrame.E], [0, CityFrame.S], [1, CityFrame.S]]: f.side(q[0], 1, 0, q[1], band, CityPart.WALL, 0.1, Color.WHITE)
	f.p.insides.append(AABB(Vector3(-6.8, 0.2, -3.3), Vector3(13.6, 4.0, 6.6)))
	# the canopy over the pumps, in front of it
	var posts := {}
	for i in 3: for k in 2: posts[Vector2i(i, k)] = f.p.add(post(), Transform3D(Basis.IDENTITY, Vector3((i - 1) * 9.4, 0, 10.0 + k * 8.0)), CityPart.COLUMN, 0)
	for i in 2: f.p.add(canopy(), Transform3D(Basis.IDENTITY, Vector3((i - 0.5) * 10.0, 6.0, 14.0)), CityPart.SLAB, 1, PackedInt32Array([posts[Vector2i(i, 0)], posts[Vector2i(i + 1, 0)], posts[Vector2i(i, 1)], posts[Vector2i(i + 1, 1)]]), 3)
	for x in [-4.7, 4.7]: f.p.add(island(), Transform3D(Basis.IDENTITY, Vector3(x, 0, 14.0)), CityPart.WALL, 0)
	f.p.add(pylon(), Transform3D(Basis.IDENTITY, Vector3(-17.0, 0, 24.5)), CityPart.COLUMN, 0)
	return f.done()
