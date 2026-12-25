class_name LandlordTenement
extends RefCounted
## The plan of the house on the Landlord's back: three storeys of brick, a fire escape, a water
## barrel, and a sign down its front corner. Built from the city's own pieces and paint, so it
## stands, cracks and falls like every other house in the block.
## Its own space: y = 0 is the top of the tray, the front is -z.

const BX := 3.85
const BZ := 4.35
const H := 3.6
const STOREYS := 3
const FLOOR := 0.3

const BRICK := Color(1.0, 0.80, 0.72)
const COPPER := Color(0.36, 0.56, 0.50)
const IRON := Color(0.23, 0.22, 0.22)
const PAPER := Color(0.60, 0.70, 0.58)      ## the walls of its rooms
const CREAM := Color(0.86, 0.80, 0.68)


static func make() -> CityPlan:
	var f := CityFrame.new(&"landlord_house", "The Landlord's house", 2, 2, BX, BZ, PackedFloat32Array([H, H, H]))
	var post := CityKit.column(H, 0.5, 0.5, &"brick", BRICK)
	var boards := CityKit.slab(BX, BZ, &"wood", Color(0.86, 0.72, 0.58), &"bare", FLOOR)
	var gravel := CityKit.slab(BX, BZ, &"gravel", CityKit.WARM, &"bare", FLOOR)
	for l in STOREYS + 1:
		if l > 0:
			for i in 2: for k in 2:
				# One bay of every floor is open: the way up through the house.
				if [Vector2i(-1, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1)][l] == Vector2i(i, k):
					continue
				f.floor_bay(i, l, k, gravel if l == STOREYS else boards)
		if l == STOREYS:
			break
		for i in 3: for k in 3:
			f.pillar(i, l, k, post)
		for i in 2:
			for s: int in [CityFrame.N, CityFrame.S]:
				var k := 0 if s == CityFrame.N else 1
				var door := l == 0 and (s == CityFrame.N or i == 1)
				f.side(i, l, k, s, doorway(BX) if door else wall(BX, (i + l) % 3), CityPart.WALL, 0.05)
				if not door:
					f.pane(i, l, k, s, pane((i * 2 + l + s) % 3), 0.05, 0.86)
			for s: int in [CityFrame.E, CityFrame.W]:
				var side := 1 if s == CityFrame.E else 0
				f.side(side, l, i, s, wall(BZ, (i * 2 + l + side) % 3), CityPart.WALL, 0.05)
				f.pane(side, l, i, s, pane((i + l * 2 + s + 1) % 3), 0.05, 0.86)
		for i in 2:
			f.put(l, -1.6 + 3.1 * i, 1.5 - 2.6 * i, lamp(), 0.0, CityPart.TRIM, Color.WHITE, H - FLOOR)
	_furnish(f)
	for i in 2:
		f.side(i, STOREYS, 0, CityFrame.N, cornice(BX), CityPart.WALL, 0.08)
		f.side(i, STOREYS, 1, CityFrame.S, cornice(BX), CityPart.WALL, 0.08)
		f.side(0, STOREYS, i, CityFrame.W, cornice(BZ), CityPart.WALL, 0.08)
		f.side(1, STOREYS, i, CityFrame.E, cornice(BZ), CityPart.WALL, 0.08)
	for l in [1, 2]:
		f.side(1, l, 1, CityFrame.E, escape(l == 1), CityPart.STAIR, 0.22)
	# The sign's three boards, one on each storey, down the front right corner.
	for l in STOREYS:
		var at := Transform3D(Basis.IDENTITY, Vector3(BX - 0.12, f.ys[l], -BZ - 0.98))
		f.p.add(board(l), at, CityPart.TRIM, l, PackedInt32Array([f.wall[Vector4i(1, l, 0, CityFrame.N)]]), 1, Color.WHITE, &"sign")
	f.put(STOREYS, 1.95, 2.0, barrel())
	f.put(STOREYS, 2.2, -2.3, fan())
	f.put(STOREYS, -2.6, -3.3, mast())
	f.p.insides.append(AABB(Vector3(-BX, 0.0, -BZ), Vector3(BX * 2.0, H * STOREYS, BZ * 2.0)))
	return f.done()


## Somebody lives here: what falls out of it is not only bricks. Clear of the way up, which goes
## through the open bays.
static func _furnish(f: CityFrame) -> void:
	f.put(0, 0.0, 0.0, lino(), 0.0, CityPart.TRIM)
	f.put(0, -3.25, -2.2, counter(), PI * 0.5)
	f.put(0, 3.2, 2.3, wardrobe(), -PI * 0.5)
	f.put(1, -2.55, -2.35, bed(), PI * 0.5)
	f.put(1, 2.2, 3.55, tub(), PI)
	f.put(2, -3.3, -2.2, stove(), PI * 0.5)
	f.put(2, 1.95, 3.45, sofa(), PI)


## Brick with a window in it. 0 plain, 1 an air conditioner under the window, 2 a flower box.
static func wall(w: float, kind: int) -> StringName:
	var id := StringName("ll_wall_%d_%d" % [roundi(w * 100), kind])
	if CityKit.has(id): return id
	var m := CityMesher.new()
	var h := H - FLOOR
	var side := (w - 1.7) * 0.5
	m.mat(&"brick", BRICK)
	for sx: float in [-1.0, 1.0]:
		m.block(Vector3(sx * (w - side) * 0.5, h * 0.5, 0), Vector3(side, h, 0.3), 0.015)
	m.block(Vector3(0, 0.425, 0), Vector3(1.7, 0.85, 0.3), 0.0)
	m.block(Vector3(0, (h + 2.75) * 0.5, 0), Vector3(1.7, h - 2.75, 0.3), 0.0)
	# Papered inside, with boards along the foot.
	m.mat(&"plaster", PAPER)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * (w - side) * 0.5, h * 0.5, -0.16), Vector3(side, h, 0.03), 0.0)
	m.box(Vector3(0, 0.42, -0.16), Vector3(1.7, 0.84, 0.03), 0.0).box(Vector3(0, (h + 2.75) * 0.5, -0.16), Vector3(1.7, h - 2.75, 0.03), 0.0)
	m.mat(&"wood", CREAM).box(Vector3(0, 0.12, -0.19), Vector3(w - 0.5, 0.24, 0.04), 0.0)
	m.mat(&"stone", CityKit.PALE)
	m.box(Vector3(0, 0.88, 0.1), Vector3(2.0, 0.14, 0.42), 0.03)
	m.box(Vector3(0, 2.86, 0.08), Vector3(2.1, 0.28, 0.3), 0.03).box(Vector3(0, 2.9, 0.14), Vector3(0.34, 0.4, 0.3), 0.03)
	# A band of stone hides the edge of the floor above.
	m.box(Vector3(0, h + 0.15, 0.06), Vector3(w, 0.24, 0.42), 0.03)
	if kind == 1:
		m.mat(&"metal", Color(0.62, 0.62, 0.60)).box(Vector3(0.3, 1.16, 0.32), Vector3(0.82, 0.5, 0.6), 0.04)
		m.mat(&"metal", CityKit.DARK).box(Vector3(0.3, 1.16, 0.63), Vector3(0.66, 0.34, 0.02), 0.0)
		m.mat(&"rust", CityKit.DIM).box(Vector3(0.3, 0.42, 0.16), Vector3(0.12, 0.8, 0.02), 0.0)
	elif kind == 2:
		m.mat(&"wood", Color(0.55, 0.40, 0.30)).box(Vector3(0, 0.86, 0.38), Vector3(1.6, 0.26, 0.28), 0.02)
		m.mat(&"leaves", Color(0.9, 1.0, 0.8))
		for i in 5:
			m.box(Vector3(-0.62 + 0.31 * i, 1.07 + 0.05 * (i % 2), 0.38), Vector3(0.30, 0.26, 0.30), 0.09)
	return CityKit.put(m.piece(id, &"brick", 1500.0 * 0.3 * (w * h - 3.2) * 0.6, 95.0, Vector3i(3, 3, 1)))


## A way in, wide enough for the exo.
static func doorway(w: float) -> StringName:
	var id := StringName("ll_door_%d" % roundi(w * 100))
	if CityKit.has(id): return id
	var m := CityMesher.new()
	var h := H - FLOOR
	var side := (w - 2.5) * 0.5
	m.mat(&"brick", BRICK)
	for sx: float in [-1.0, 1.0]:
		m.block(Vector3(sx * (w - side) * 0.5, h * 0.5, 0), Vector3(side, h, 0.3), 0.015)
	m.block(Vector3(0, (h + 3.0) * 0.5, 0), Vector3(2.5, h - 3.0, 0.3), 0.0)
	m.mat(&"stone", CityKit.PALE)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 1.33, 1.5, 0.1), Vector3(0.2, 3.0, 0.3), 0.03)
	m.box(Vector3(0, 3.1, 0.12), Vector3(3.0, 0.26, 0.4), 0.04)
	m.box(Vector3(0, h + 0.15, 0.06), Vector3(w, 0.24, 0.42), 0.03)
	return CityKit.put(m.piece(id, &"brick", 1900.0, 95.0, Vector3i(3, 3, 1)))


## A window. 0 dark behind drawn curtains, 1 lit behind open ones, 2 lit with the blind half down.
static func pane(kind: int) -> StringName:
	var id := StringName("ll_pane_%d" % kind)
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.glass(Color(0.42, 0.50, 0.52) if kind == 0 else Color(0.95, 0.66, 0.34), 0.0 if kind == 0 else 0.12)
	m.box(Vector3(0, 0.95, -0.03), Vector3(1.66, 1.84, 0.03), 0.0)
	if kind == 2:
		m.mat(&"plaster", Color(0.93, 0.74, 0.46), 0.5).box(Vector3(0, 1.38, -0.12), Vector3(1.6, 0.98, 0.02), 0.0)
		m.mat(&"wood", CREAM).box(Vector3(0, 0.88, -0.12), Vector3(1.6, 0.05, 0.05), 0.0)
	else:
		# Folds: strips that stand to and fro.
		var wide := 0.80 if kind == 0 else 0.44
		m.mat(&"carpet", Color(0.50, 0.60, 0.62) if kind == 0 else Color(0.72, 0.20, 0.12), 0.0 if kind == 0 else 0.25)
		for sx: float in [-1.0, 1.0]:
			for n in 4:
				m.box(Vector3(sx * (0.80 - wide * (n + 0.5) / 4.0), 0.95, -0.12 - 0.035 * (n % 2)), Vector3(wide / 4.0, 1.84, 0.05), 0.0)
	m.mat(&"wood", Color(0.86, 0.82, 0.74))
	for x: float in [-0.81, 0.0, 0.81]:
		m.box(Vector3(x, 0.95, 0), Vector3(0.08, 1.9, 0.1), 0.0)
	for y: float in [0.05, 0.95, 1.85]:
		m.box(Vector3(0, y, 0), Vector3(1.6, 0.09, 0.1), 0.0)
	m.solid(Vector3(0, 0.95, 0), Vector3(1.7, 1.9, 0.12))
	return CityKit.put(m.piece(id, &"glass", 90.0, 1.0, Vector3i(2, 2, 1)))


# --- what stands in its rooms: the back at -z, the front towards +z. Not hidden from afar: the
# house walks, and what is judged by where it was built would be hidden near it too. No shadows:
# the walls round them throw those.


## The floor of the lowest storey is the robot's iron tray: somebody laid it with linoleum.
static func lino() -> StringName:
	var id := &"ll_lino"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"linoleum", Color(0.80, 0.62, 0.48)).box(Vector3(0, 0.012, 0), Vector3(BX * 2.0 - 0.5, 0.024, BZ * 2.0 - 0.5), 0.0)
	return CityKit.put(m.piece(id, &"wood", 60.0, 30.0), &"none")


static func bed() -> StringName:
	var id := &"ll_bed"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", Color(0.42, 0.30, 0.16))
	for z: float in [-1.05, 1.05]:
		for x: float in [-0.75, 0.75]:
			m.box(Vector3(x, 0.55 if z < 0.0 else 0.4, z), Vector3(0.07, 1.1 if z < 0.0 else 0.8, 0.07), 0.0)
		m.box(Vector3(0, 1.05 if z < 0.0 else 0.75, z), Vector3(1.5, 0.05, 0.05), 0.0)
		for i in 5:
			m.box(Vector3(-0.5 + 0.25 * i, 0.72 if z < 0.0 else 0.56, z), Vector3(0.03, 0.62 if z < 0.0 else 0.36, 0.03), 0.0)
	m.mat(&"carpet", CREAM).box(Vector3(0, 0.44, 0), Vector3(1.44, 0.26, 2.0), 0.07)
	m.box(Vector3(0, 0.64, -0.76), Vector3(0.9, 0.16, 0.42), 0.07)
	m.mat(&"carpet", Color(0.62, 0.20, 0.16)).box(Vector3(0, 0.50, 0.28), Vector3(1.54, 0.28, 1.46), 0.06)
	m.solid(Vector3(0, 0.35, 0), Vector3(1.55, 0.7, 2.15))
	return CityKit.put(m.piece(id, &"wood", 70.0, 12.0, Vector3i(2, 1, 2)), &"none")


static func tub() -> StringName:
	var id := &"ll_tub"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"tiles", Color(0.95, 0.94, 0.90))
	m.box(Vector3(0, 0.26, 0), Vector3(1.6, 0.1, 0.7), 0.03)
	for z: float in [-0.38, 0.38]:
		m.box(Vector3(0, 0.48, z), Vector3(1.75, 0.5, 0.08), 0.03)
	for x: float in [-0.86, 0.86]:
		m.box(Vector3(x, 0.50, 0), Vector3(0.09, 0.56, 0.78), 0.03)
	m.mat(&"steel", Color(0.75, 0.62, 0.36))
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.28, 0.28]:
			m.box(Vector3(x, 0.1, z), Vector3(0.1, 0.2, 0.1), 0.0)
	m.bar(Vector3(0.7, 0.7, -0.44), Vector3(0.7, 1.9, -0.44), 0.05).bar(Vector3(0.7, 1.9, -0.44), Vector3(0.45, 1.9, 0.0), 0.05)
	m.solid(Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 0.85))
	return CityKit.put(m.piece(id, &"steel", 140.0, 30.0, Vector3i.ONE), &"none")


## A range with a pipe, a sink beside it and pans over it.
static func stove() -> StringName:
	var id := &"ll_stove"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", Color(0.80, 0.78, 0.70)).box(Vector3(-0.7, 0.46, 0), Vector3(1.0, 0.92, 0.75), 0.04)
	m.mat(&"metal", IRON).box(Vector3(-0.7, 0.94, 0), Vector3(1.0, 0.05, 0.75), 0.0).box(Vector3(-0.7, 0.42, 0.38), Vector3(0.7, 0.42, 0.03), 0.0)
	m.tube(Vector3(-0.7, 0.95, -0.25), Vector3(-0.7, 3.2, -0.25), 0.09, 0.09, 8)
	m.tube(Vector3(-0.5, 0.97, 0.1), Vector3(-0.5, 1.15, 0.1), 0.16, 0.17, 10)
	m.mat(&"wood", COPPER).box(Vector3(0.6, 0.44, 0), Vector3(1.4, 0.88, 0.7), 0.03)
	m.mat(&"tiles", Color(0.95, 0.94, 0.90)).box(Vector3(0.6, 0.91, 0), Vector3(1.46, 0.08, 0.75), 0.02)
	m.mat(&"wood", CREAM).box(Vector3(0.6, 1.75, -0.18), Vector3(1.4, 0.7, 0.32), 0.03)
	m.solid(Vector3(0, 0.48, 0), Vector3(2.5, 0.96, 0.75))
	return CityKit.put(m.piece(id, &"wood", 180.0, 25.0, Vector3i(2, 1, 1)), &"none")


## A sofa, with a lamp that is on beside it.
static func sofa() -> StringName:
	var id := &"ll_sofa"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"carpet", Color(0.72, 0.50, 0.20))
	m.box(Vector3(-0.3, 0.30, 0.05), Vector3(1.9, 0.36, 0.8), 0.06).box(Vector3(-0.3, 0.68, -0.30), Vector3(1.9, 0.6, 0.22), 0.07)
	for x: float in [-1.25, 0.65]:
		m.box(Vector3(x, 0.44, 0.05), Vector3(0.2, 0.62, 0.84), 0.06)
	m.mat(&"metal", IRON).tube(Vector3(1.15, 0, -0.1), Vector3(1.15, 1.5, -0.1), 0.03, 0.03, 6).box(Vector3(1.15, 0.03, -0.1), Vector3(0.32, 0.05, 0.32), 0.0)
	m.mat(&"plaster", CityKit.LAMP, 1.6).tube(Vector3(1.15, 1.42, -0.1), Vector3(1.15, 1.75, -0.1), 0.24, 0.15, 10)
	m.solid(Vector3(-0.3, 0.45, 0), Vector3(2.1, 0.9, 0.9))
	return CityKit.put(m.piece(id, &"wood", 80.0, 12.0, Vector3i(2, 1, 1)), &"none")


## Where the rent is paid: a counter, a bell, and a rack with a key for every room.
static func counter() -> StringName:
	var id := &"ll_counter"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"wood", Color(0.46, 0.28, 0.18)).box(Vector3(0, 0.52, 0.25), Vector3(2.2, 1.04, 0.5), 0.03).box(Vector3(0, 1.08, 0.25), Vector3(2.34, 0.08, 0.64), 0.02)
	m.box(Vector3(0, 1.9, -0.36), Vector3(1.7, 0.95, 0.08), 0.02)
	m.mat(&"steel", Color(0.80, 0.62, 0.28)).tube(Vector3(0.55, 1.12, 0.32), Vector3(0.55, 1.2, 0.32), 0.09, 0.03, 8)
	for i in 6: for j in 2:
		if (i + j * 2) % 5 != 0:
			m.box(Vector3(-0.65 + i * 0.26, 2.08 - j * 0.42, -0.30), Vector3(0.07, 0.2, 0.03), 0.0)
	m.solid(Vector3(0, 0.55, 0.25), Vector3(2.3, 1.1, 0.6))
	return CityKit.put(m.piece(id, &"wood", 160.0, 22.0, Vector3i(3, 1, 1)), &"none")


static func wardrobe() -> StringName:
	var id := &"ll_wardrobe"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"wood", Color(0.40, 0.24, 0.16)).box(Vector3(0, 1.1, 0), Vector3(1.3, 2.1, 0.6), 0.03).box(Vector3(0, 2.2, 0), Vector3(1.42, 0.12, 0.7), 0.03)
	m.mat(&"wood", Color(0.52, 0.33, 0.22), 0.0, true)
	for x: float in [-0.32, 0.32]:
		m.box(Vector3(x, 1.12, 0.31), Vector3(0.56, 1.86, 0.04), 0.02)
	m.solid(Vector3(0, 1.1, 0), Vector3(1.3, 2.2, 0.62))
	return CityKit.put(m.piece(id, &"wood", 110.0, 18.0, Vector3i(1, 2, 1)), &"none")


static func cornice(w: float) -> StringName:
	var id := StringName("ll_cornice_%d" % roundi(w * 100))
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"brick", BRICK).block(Vector3(0, 0.45, 0), Vector3(w + 0.1, 0.9, 0.3), 0.02)
	m.mat(&"metal", COPPER).box(Vector3(0, 0.96, 0.03), Vector3(w + 0.16, 0.14, 0.44), 0.03)
	m.box(Vector3(0, 0.22, 0.36), Vector3(w + 0.3, 0.22, 0.6), 0.04).box(Vector3(0, 0.02, 0.24), Vector3(w + 0.2, 0.2, 0.34), 0.03)
	for i in 6:
		m.box(Vector3((i - 2.5) * w / 6.0, 0.0, 0.42), Vector3(0.16, 0.3, 0.42), 0.03)
	return CityKit.put(m.piece(id, &"brick", 1100.0, 90.0, Vector3i(3, 1, 1)))


## A landing of the fire escape with its rail, and a ladder down from it.
static func escape(low: bool) -> StringName:
	var id: StringName = &"ll_escape_low" if low else &"ll_escape"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", IRON)
	m.solid(Vector3(0, 0.0, 0.62), Vector3(3.6, 0.12, 1.2))
	for i in 9:
		m.box(Vector3(0, 0.02, 0.1 + i * 0.13), Vector3(3.6, 0.05, 0.07), 0.0)
	for sx: float in [-1.75, 0.0, 1.75]:
		m.box(Vector3(sx, -0.03, 0.62), Vector3(0.08, 0.1, 1.2), 0.0)
		m.bar(Vector3(sx, -0.05, 1.15), Vector3(sx, -0.95, 0.06), 0.07)
	for i in 13:
		m.box(Vector3(-1.75 + i * 3.5 / 12.0, 0.52, 1.2), Vector3(0.035, 1.0, 0.035), 0.0)
	for y: float in [0.55, 1.05]:
		m.box(Vector3(0, y, 1.2), Vector3(3.6, 0.05, 0.05), 0.0)
		for sx: float in [-1.78, 1.78]:
			m.box(Vector3(sx, y, 0.62), Vector3(0.05, 0.05, 1.2), 0.0)
	var down := 2.2 if low else H
	for sx: float in [-0.28, 0.28]:
		m.bar(Vector3(1.2 + sx, 0.9, 0.95), Vector3(1.2 + sx, -down, 0.95), 0.05)
	for i in int((down + 0.8) / 0.33):
		m.box(Vector3(1.2, 0.75 - i * 0.33, 0.95), Vector3(0.56, 0.04, 0.04), 0.0)
	return CityKit.put(m.piece(id, &"steel", 260.0, 60.0, Vector3i(3, 1, 1)))


## One board of the sign. The letters are lights of their own: see LandlordHouse.
static func board(l: int) -> StringName:
	var id := StringName("ll_board_%d" % l)
	if CityKit.has(id): return id
	var m := CityMesher.new()
	var tall := H + (0.5 if l == STOREYS - 1 else 0.0)
	m.mat(&"metal", Color(0.12, 0.17, 0.18)).box(Vector3(0, tall * 0.5, 0), Vector3(0.3, tall, 1.16), 0.04)
	m.mat(&"metal", CityKit.OCHRE)
	for sz: float in [-1.0, 1.0]:
		m.box(Vector3(0, tall * 0.5, sz * 0.6), Vector3(0.36, tall, 0.08), 0.02)
	if l == 0:
		m.box(Vector3(0, 0.03, 0), Vector3(0.38, 0.1, 1.28), 0.02)
	if l == STOREYS - 1:
		m.box(Vector3(0, tall, 0), Vector3(0.38, 0.12, 1.28), 0.02)
	m.mat(&"steel", IRON)
	for y: float in [0.6, 2.9]:
		m.box(Vector3(0, y, 0.74), Vector3(0.1, 0.1, 0.5), 0.0)
	return CityKit.put(m.piece(id, &"steel", 240.0, 45.0))


static func lamp() -> StringName:
	var id := &"ll_lamp"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", IRON).tube(Vector3(0, 0, 0), Vector3(0, -0.4, 0), 0.02, 0.02, 5)
	m.mat(&"metal", COPPER).tube(Vector3(0, -0.36, 0), Vector3(0, -0.52, 0), 0.06, 0.26, 10)
	m.mat(&"plaster", CityKit.LAMP, 3.0).tube(Vector3(0, -0.5, 0), Vector3(0, -0.56, 0), 0.18, 0.12, 8)
	return CityKit.put(m.piece(id, &"steel", 6.0, 5.0, Vector3i.ONE))


## The water barrel on the roof: staves, hoops and a tin hat.
static func barrel() -> StringName:
	var id := &"ll_barrel"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", IRON)
	for sx: float in [-0.7, 0.7]:
		for sz: float in [-0.7, 0.7]:
			m.bar(Vector3(sx * 1.1, 0, sz * 1.1), Vector3(sx, 1.0, sz), 0.12)
	m.bar(Vector3(-0.8, 0.1, -0.75), Vector3(0.7, 0.95, -0.72), 0.06).bar(Vector3(-0.8, 0.1, 0.75), Vector3(0.7, 0.95, 0.72), 0.06)
	m.box(Vector3(0, 1.02, 0), Vector3(1.9, 0.12, 1.9), 0.02)
	m.mat(&"wood", Color(0.62, 0.44, 0.32), 0.0, true).tube(Vector3(0, 1.08, 0), Vector3(0, 2.9, 0), 1.0, 0.94, 18)
	m.mat(&"metal", IRON)
	for y: float in [1.3, 1.75, 2.2, 2.65]:
		m.tube(Vector3(0, y, 0), Vector3(0, y + 0.07, 0), 1.02, 1.02, 18)
	m.mat(&"metal", COPPER).tube(Vector3(0, 2.88, 0), Vector3(0, 3.6, 0), 1.14, 0.06, 18)
	m.solid(Vector3(0, 1.9, 0), Vector3(1.7, 2.2, 1.7)).solid(Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.6))
	return CityKit.put(m.piece(id, &"wood", 1500.0, 70.0))


static func fan() -> StringName:
	var id := &"ll_fan"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", Color(0.58, 0.60, 0.60)).block(Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.1), 0.05)
	m.mat(&"metal", CityKit.DARK).tube(Vector3(0, 0.98, 0), Vector3(0, 1.08, 0), 0.42, 0.42, 14)
	for i in 5:
		m.box(Vector3(0, 0.22 + i * 0.14, 0.56), Vector3(1.2, 0.06, 0.04), 0.0)
	m.mat(&"steel", CityKit.DIM).bar(Vector3(-0.75, 0.3, 0), Vector3(-1.6, 0.12, 0), 0.24)
	return CityKit.put(m.piece(id, &"steel", 320.0, 60.0))


## An aerial, and the washing.
static func mast() -> StringName:
	var id := &"ll_mast"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"steel", CityKit.DIM).bar(Vector3.ZERO, Vector3(0, 3.4, 0), 0.07)
	for i in 5:
		m.box(Vector3(0, 2.3 + i * 0.24, 0), Vector3(1.3 - i * 0.18, 0.03, 0.03), 0.0)
	m.bar(Vector3(3.0, 0, 0.4), Vector3(3.0, 2.0, 0.4), 0.07)
	m.box(Vector3(1.5, 1.86, 0.2), Vector3(3.05, 0.02, 0.02), 0.0)
	var cloth: Array[Color] = [Color(0.85, 0.84, 0.80), Color(0.72, 0.30, 0.22), Color(0.80, 0.66, 0.40), Color(0.44, 0.52, 0.58)]
	for i in 4:
		m.mat(&"plaster", cloth[i]).box(Vector3(0.55 + i * 0.66, 1.42 - 0.08 * (i % 2), 0.2), Vector3(0.5, 0.85 + 0.16 * (i % 2), 0.03), 0.0)
	m.solid(Vector3(0, 1.4, 0), Vector3(0.12, 2.8, 0.12))
	return CityKit.put(m.piece(id, &"steel", 40.0, 10.0))
