class_name InsidePlay extends RefCounted
## Things to play and to fight with: arcade machines, a boxing ring, loudspeakers, a forklift, crates;
## and what makes a wall somebody's: posters, shelves, a radiator.

const K := preload("res://city/inside/tints.gd")
const G := preload("res://city/inside/kit_glow.gd")

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))
static func _q(m: InsideMaker, x0: float, y0: float, x1: float, y1: float, z: float) -> void: m.quad(_v(x0, y1, z), _v(x1, y1, z), _v(x1, y0, z), _v(x0, y0, z))

static func make() -> void:
	arcade(); music(); ring(); loads(); on_walls()

# ---- machines to play on

const BUG := ["..#..#..", "...##...", "..####..", ".##..##.", "########", "#.####.#", "#.#..#.#", "...##..."]

static func arcade() -> void:
	# its sides take the tint, and so does a little of its light
	var side := PackedVector2Array([Vector2(-0.36, 0.0), Vector2(0.42, 0.0), Vector2(0.42, 1.90), Vector2(-0.34, 1.90), Vector2(-0.36, 1.62), Vector2(-0.10, 1.56), Vector2(-0.22, 1.08), Vector2(-0.48, 0.98), Vector2(-0.48, 0.88), Vector2(-0.36, 0.82)])
	var m := _n(); m.mat(&"plaster", K.WHITE)
	for x in [-0.40, 0.36]: m.push(Transform3D(Basis(Vector3.UP, PI / 2), _v(x, 0, 0))); m.plate(side, 0.0, 0.04); m.pop()
	m.mat(&"metal", K.INK).box(_v(0, 0.42, -0.03), _v(0.74, 0.84, 0.74), 0.0).box(_v(0, 1.4, -0.24), _v(0.74, 1.0, 0.34), 0.0); m.push(Transform3D(Basis(Vector3.RIGHT, 0.36), _v(0, 0.99, 0.33))); m.box(Vector3.ZERO, _v(0.72, 0.05, 0.30), 0.0)
	m.mat(&"plaster", G.RED, 1.0).tube(_v(-0.2, 0.02, 0), _v(-0.2, 0.12, 0), 0.03, 0.035, 6)
	for i in 4: m.mat(&"plaster", [G.AMBER, G.GREEN, G.CYAN, G.PINK][i], 1.6).box(_v(0.02 + (i % 2) * 0.12, 0.03, -0.05 + (i / 2) * 0.1), _v(0.06, 0.02, 0.06), 0.0)
	m.pop(); m.push(Transform3D(Basis(Vector3.RIGHT, -0.25), _v(0, 1.32, 0.17))); m.mat(&"plaster", Color(0.03, 0.05, 0.16), 1.2); _q(m, -0.34, -0.25, 0.34, 0.25, 0.0); m.mat(&"plaster", G.GREEN, 2.0)
	for y in 8: _row(m, BUG[y], y)
	m.mat(&"plaster", G.PINK, 2.0); _q(m, -0.05, -0.22, 0.05, -0.18, 0.004); m.mat(&"plaster", W, 1.6)
	for i in 5: _q(m, -0.30 + i * 0.13, 0.20, -0.27 + i * 0.13, 0.22, 0.004)
	m.pop(); m.mat(&"plaster", W, 1.5); m.box(_v(0, 1.76, 0.345), _v(0.72, 0.24, 0.02), 0.0); m.mat(&"plaster", K.INK); CityWords.write(m, "ROBO", _v(0, 1.76, 0.36), 0.15, 0.2, 0.0)
	m.mat(&"plaster", K.WHITE).far(_v(0, 0.95, -0.02), _v(0.80, 1.88, 0.74)); m.mat(&"plaster", Color(0.3, 0.9, 0.8), 0.8).far(_v(0, 1.33, 0.30), _v(0.66, 0.5, 0.2)); m.solid(_v(0, 0.95, -0.02), _v(0.80, 1.90, 0.80)); m.shine(2.4, Color(0.9, 1.0, 1.0), _v(0, 1.5, 0.5), _v(0.6, 0.7, 0.05))
	m.done(&"arcade", &"metal", 128.0, 36.0, 11.0, {act = &"arc", reach = 4.0, bits = [[&"bit_panel", _t(-0.4, 0.9, 0, PI / 2)], [&"bit_panel", _t(0.4, 0.9, 0, PI / 2)], [&"bit_shard", _t(0, 1.3, 0.3)], [&"bit_shard", _t(0.1, 1.7, 0.3)], [&"bit_panel", _t(0, 0.4, 0.2)]]})

const W := Color(1, 1, 1)

static func _row(m: InsideMaker, line: String, y: int) -> void:
	var from := -1
	for x in line.length() + 1:
		var on := x < line.length() and line[x] == "#"
		if on and from < 0: from = x
		elif not on and from >= 0: _q(m, -0.16 + from * 0.04, 0.14 - (y + 1) * 0.036, -0.16 + x * 0.04, 0.14 - y * 0.036, 0.004); from = -1

# ---- loud things

static func _cone(m: InsideMaker, y: float, z: float, r: float) -> void:
	m.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), _v(0, y, z))); m.mat(&"steel", K.GREY).lathe(PackedVector2Array([Vector2(r, 0.0), Vector2(r, 0.02), Vector2(r * 0.88, 0.02), Vector2(r * 0.88, 0.0)]), 14); m.mat(&"metal", K.SOOT).lathe(PackedVector2Array([Vector2(r * 0.88, 0.012), Vector2(r * 0.35, -0.0), Vector2(r * 0.3, 0.02), Vector2(0.0, 0.05)]), 14, 0.0, TAU, 60.0); m.pop()

static func music() -> void:
	# a loudspeaker: smash it and its last note throws back whatever stands near
	var m := _n(); m.mat(&"metal", K.INK).lump(_v(0, 0.80, 0), _v(0.96, 1.60, 0.72), 0.03); _cone(m, 0.52, 0.362, 0.38); _cone(m, 1.20, 0.362, 0.24); m.mat(&"steel", K.GREY)
	for x in [-0.45, 0.45]: for y in [0.05, 1.55]: m.box(_v(x, y, 0.35), _v(0.09, 0.09, 0.05), 0.0)
	m.mat(&"plaster", G.CYAN, 3.0).box(_v(0.36, 1.48, 0.362), _v(0.06, 0.02, 0.005), 0.0)
	m.done(&"speaker", &"wood", 72.0, 22.0, 12.0, {act = &"boom", reach = 6.0, bits = [[&"bit_panel", _t(-0.3, 0.6, 0.3)], [&"bit_panel", _t(0.3, 0.9, 0.3)], [&"bit_wheel", _t(0, 0.6, 0.4)], [&"bit_wheel", _t(0, 1.2, 0.4)], [&"bit_board", _t(0, 1.4, 0)]]})
	# the desk behind which somebody plays records; its front glows in the tint
	m = _n(); m.mat(&"metal", K.INK).lump(_v(0, 0.50, -0.02), _v(2.0, 1.0, 0.70), 0.02); m.mat(&"plaster", W, 1.3)
	for i in 8: var h: float = [0.5, 0.78, 0.36, 0.66, 0.82, 0.44, 0.7, 0.3][i]; _q(m, -0.90 + i * 0.23, 0.08, -0.73 + i * 0.23, 0.08 + h, 0.335)
	m.mat(&"steel", K.GREY).box(_v(0, 1.02, -0.02), _v(2.0, 0.04, 0.7), 0.0); m.mat(&"metal", K.INK)
	for x in [-0.62, 0.62]: m.tube(_v(x, 1.04, 0), _v(x, 1.07, 0), 0.27, 0.27, 16)
	m.box(_v(0, 1.07, 0), _v(0.46, 0.07, 0.56), 0.0); m.mat(&"plaster", G.RED, 0.6)
	for x in [-0.62, 0.62]: m.tube(_v(x, 1.07, 0), _v(x, 1.075, 0), 0.09, 0.09, 10)
	for i in 6: m.mat(&"plaster", [G.GREEN, G.AMBER, G.CYAN][i % 3], 2.0).box(_v(-0.15 + (i % 3) * 0.15, 1.11, -0.12 + (i / 3) * 0.2), _v(0.05, 0.015, 0.05), 0.0)
	m.shine(3.0, W, _v(0, 0.6, 0.45), _v(1.8, 0.7, 0.05)); m.done(&"decks", &"metal", 86.0, 30.0, 11.0, {act = &"arc", reach = 3.5, top = 1.08, bits = [[&"bit_panel", _t(-0.6, 0.5, 0.3)], [&"bit_panel", _t(0.6, 0.5, 0.3)], [&"bit_wheel", _t(-0.6, 1.1, 0, 0.4)], [&"bit_wheel", _t(0.6, 1.1, 0, 0.8)], [&"bit_shard", _t(0, 0.6, 0.3)]]})

# ---- the boxing ring: four floors of 2.4 m, and a side of posts and ropes for each edge

static func ring() -> void:
	var m := _n(); m.mat(&"carpet", Color(1.0, 1.0, 0.98)).box(_v(0, 0.60, 0), _v(2.44, 0.05, 2.44), 0.0); m.mat(&"carpet", K.NAVY * 1.4).box(_v(0, 0.30, 0), _v(2.40, 0.56, 2.40), 0.0).far(_v(0, 0.3, 0), _v(2.4, 0.56, 2.4)); m.mat(&"carpet", Color(0.9, 0.88, 0.84)).far(_v(0, 0.6, 0), _v(2.44, 0.06, 2.44)); m.mat(&"plaster", K.RED).box(_v(0, 0.50, 0), _v(2.42, 0.08, 2.42), 0.0)
	m.solid(_v(0, 0.3125, 0), _v(2.44, 0.625, 2.44)); m.done(&"ring_floor", &"wood", 215.0, 60.0, 12.0, {top = 0.625, bits = [[&"bit_board", _t(-0.7, 0.5, -0.7)], [&"bit_board", _t(0.7, 0.5, -0.7)], [&"bit_board", _t(-0.7, 0.5, 0.7)], [&"bit_board", _t(0.7, 0.5, 0.7)], [&"bit_leg", _t(0.4, 0.3, 0)], [&"bit_leg", _t(-0.4, 0.3, 0.2)], [&"bit_cloth", _t(0, 0.7, 0)]]})
	m = _n(); m.mat(&"steel", Color(1.5, 1.5, 1.5))
	for x in [-2.18, 2.18]: m.box(_v(x, 0.72, 0), _v(0.09, 1.44, 0.09), 0.0).box(_v(x, 0.02, 0), _v(0.3, 0.04, 0.3), 0.0)
	m.mat(&"carpet", W); for x in [-2.18, 2.18]: m.box(_v(x, 0.90, 0.02), _v(0.18, 0.86, 0.18), 0.03).far(_v(x, 0.72, 0), _v(0.16, 1.44, 0.16))
	for i in 3: m.mat(&"plaster", [K.RED, K.WHITE, K.NAVY * 2.0][i]).box(_v(0, 0.52 + i * 0.36, 0), _v(4.3, 0.045, 0.045), 0.0)
	m.mat(&"plaster", K.WHITE).far(_v(0, 0.9, 0), _v(4.3, 0.05, 0.05))
	for x in [-2.18, 2.18]: m.solid(_v(x, 0.72, 0), _v(0.28, 1.44, 0.28))
	m.solid(_v(0, 0.88, 0), _v(4.2, 0.80, 0.05)); m.done(&"ring_side", &"metal", 46.0, 16.0, 13.0, {bits = [[&"bit_leg", _t(-2.1, 0.8, 0)], [&"bit_leg", _t(2.1, 0.8, 0)], [&"bit_cushion", _t(-2.1, 0.9, 0)], [&"bit_cushion", _t(2.1, 0.9, 0)]]})

# ---- loads

static func loads() -> void:
	# a crate
	var m := _n(); m.mat(&"wood", K.PINE * 0.8).box(_v(0, 0.52, 0), _v(0.98, 0.96, 0.98), 0.0); m.mat(&"wood", K.PINE)
	for x in [-1.0, 1.0]:
		for y in [0.07, 0.97]: m.box(_v(0, y, x * 0.5), _v(1.08, 0.14, 0.05), 0.0).box(_v(x * 0.5, y, 0), _v(0.05, 0.14, 0.98), 0.0)
		for z in [-0.47, 0.47]: m.box(_v(z, 0.52, x * 0.5), _v(0.13, 0.78, 0.05), 0.0).box(_v(x * 0.5, 0.52, z), _v(0.05, 0.78, 0.13), 0.0)
	m.bar(_v(-0.4, 0.15, 0.505), _v(0.4, 0.89, 0.505), 0.12, 0.03).bar(_v(0.4, 0.15, -0.505), _v(-0.4, 0.89, -0.505), 0.12, 0.03); m.far(_v(0, 0.52, 0), _v(1.06, 1.04, 1.06)); m.solid(_v(0, 0.52, 0), _v(1.06, 1.04, 1.06))
	m.done(&"crate", &"wood", 88.0, 18.0, 11.0, {act = &"cans", top = 1.04, bits = [[&"bit_board", _t(-0.3, 0.3, 0.5, 0.3)], [&"bit_board", _t(0.3, 0.8, 0.5)], [&"bit_board", _t(0.5, 0.5, 0, PI / 2)], [&"bit_board", _t(-0.5, 0.5, 0, PI / 2)], [&"bit_board", _t(0, 1.0, 0)], [&"bit_board", _t(0, 0.5, -0.5)]]})
	# empty pallets
	m = _n()
	for i in 6:
		m.mat(&"wood", K.PINE * [1.0, 0.8, 0.92, 0.7, 1.05, 0.85][i]); var o := _v([0.0, 0.03, -0.02, 0.02, -0.03, 0.01][i], i * 0.15, 0)
		for z in [-0.42, 0.0, 0.42]: m.box(o + _v(0, 0.05, z), _v(1.2, 0.10, 0.10), 0.0)
		m.box(o + _v(0, 0.125, 0), _v(1.2, 0.04, 1.0), 0.0)
	m.mat(&"wood", K.PINE).far(_v(0, 0.45, 0), _v(1.2, 0.88, 1.0)); m.solid(_v(0, 0.45, 0), _v(1.2, 0.90, 1.0)); m.done(&"pallets", &"wood", 126.0, 20.0, 12.0, {top = 0.9, bits = [[&"bit_board", _t(-0.3, 0.1, 0)], [&"bit_board", _t(0.3, 0.3, 0.2)], [&"bit_board", _t(-0.2, 0.5, -0.2)], [&"bit_board", _t(0.2, 0.7, 0)], [&"bit_board", _t(0, 0.9, 0.2)], [&"bit_board", _t(0.1, 0.8, -0.3)]]})
	# a forklift, its bottle of gas on its back: a ton and a half on a hook
	m = _n(); m.mat(&"metal", W).box(_v(0, 0.58, -0.10), _v(1.02, 0.56, 1.30), 0.05).box(_v(0, 0.88, -0.60), _v(1.02, 0.54, 0.42), 0.06); m.mat(&"metal", K.INK).box(_v(0, 0.92, -0.18), _v(0.52, 0.12, 0.48), 0.03).box(_v(0, 1.24, -0.42), _v(0.50, 0.52, 0.10), 0.03).bar(_v(0, 0.86, 0.42), _v(0, 1.24, 0.22), 0.05).tube(_v(0, 1.24, 0.22), _v(0, 1.27, 0.205), 0.17, 0.17, 10)
	for x in [-0.46, 0.46]: m.bar(_v(x, 0.86, 0.50), _v(x, 2.12, 0.26), 0.06).bar(_v(x, 1.12, -0.68), _v(x, 2.12, -0.52), 0.06).box(_v(x, 2.12, -0.13), _v(0.06, 0.06, 0.86), 0.0)
	for i in 5: m.box(_v(0, 2.14, -0.50 + i * 0.185), _v(0.98, 0.04, 0.06), 0.0)
	m.mat(&"steel", K.GREY); for x in [-0.30, 0.30]: m.box(_v(x, 1.12, 0.74), _v(0.10, 2.10, 0.14), 0.0).box(_v(x, 0.10, 1.38), _v(0.13, 0.05, 1.08), 0.0).box(_v(x, 0.34, 0.86), _v(0.13, 0.52, 0.05), 0.0)
	m.box(_v(0, 0.55, 0.85), _v(0.86, 0.09, 0.05), 0.0).box(_v(0, 2.10, 0.74), _v(0.66, 0.08, 0.12), 0.0); m.mat(&"metal", K.INK)
	for q in [[0.44, 0.40, 0.28], [-0.62, 0.40, 0.24]]: for x in [-1.0, 1.0]: m.tube(_v(x * 0.36, q[2], q[0]), _v(x * 0.56, q[2], q[0]), q[2], q[2], 12)
	m.mat(&"metal", K.RED).tube(_v(-0.34, 1.30, -0.66), _v(0.34, 1.30, -0.66), 0.17, 0.17, 10); m.mat(&"plaster", Color(1.0, 0.86, 0.6), 2.5).box(_v(-0.38, 0.72, 0.56), _v(0.14, 0.10, 0.02), 0.0).box(_v(0.38, 0.72, 0.56), _v(0.14, 0.10, 0.02), 0.0)
	m.mat(&"metal", W).far(_v(0, 0.66, -0.16), _v(1.02, 0.84, 1.34)); m.mat(&"metal", K.INK).far(_v(0, 2.12, -0.13), _v(0.98, 0.08, 0.9)).far(_v(0, 1.12, 0.76), _v(0.72, 2.1, 0.12)).far(_v(0, 0.12, 1.36), _v(0.72, 0.05, 1.0))
	m.solid(_v(0, 0.62, -0.13), _v(1.10, 1.24, 1.42)).solid(_v(0, 1.70, -0.13), _v(0.98, 0.92, 0.88)).solid(_v(0, 1.12, 0.76), _v(0.72, 2.10, 0.20)).solid(_v(0, 0.10, 1.38), _v(0.74, 0.08, 1.08))
	m.done(&"forklift", &"metal", 1500.0, 120.0, 16.0, {act = &"gas", reach = 5.0, bits = [[&"bit_panel", _t(-0.4, 0.8, -0.3)], [&"bit_panel", _t(0.4, 0.8, -0.3)], [&"bit_panel", _t(0, 1.2, -0.5)], [&"bit_wheel", _t(-0.5, 0.3, 0.4)], [&"bit_wheel", _t(0.5, 0.3, 0.4)], [&"bit_wheel", _t(0.5, 0.3, -0.6)], [&"bit_leg", _t(0.4, 1.7, 0)], [&"bit_leg", _t(-0.4, 1.7, 0)], [&"bit_leg", _t(0.3, 1.2, 0.7)], [&"engine", _t(0, 0.6, -0.3)]]})
	m = _n(); m.mat(&"metal", K.SOOT).lump(Vector3.ZERO, _v(0.8, 0.6, 0.9), 0.05); m.mat(&"steel", K.GREY).box(_v(0, 0.32, 0.1), _v(0.5, 0.1, 0.6), 0.0).tube(_v(0.42, 0.05, 0.2), _v(0.5, 0.05, 0.2), 0.16, 0.16, 10); m.done(&"engine", &"metal", 330.0, 1e6, INF)

# ---- on walls

static func on_walls() -> void:
	# posters
	for q in ["towers", "robot", "train", "live"]:
		var m := _n(); m.mat(&"plaster", K.CREAM).box(_v(0, 0, 0.008), _v(1.02, 1.44, 0.016), 0.0).far(_v(0, 0, 0.02), _v(1.02, 1.44, 0.03))
		match q:
			"towers":
				for i in 4: m.mat(&"plaster", [Color(0.95, 0.62, 0.20), Color(0.92, 0.40, 0.14), Color(0.66, 0.20, 0.14), Color(0.30, 0.10, 0.16)][i]); _q(m, -0.47, -0.42 + i * 0.27, 0.47, -0.15 + i * 0.27, 0.018)
				m.mat(&"plaster", Color(1.0, 0.88, 0.5)).tube(_v(0.16, 0.04, 0.018), _v(0.16, 0.04, 0.021), 0.22, 0.22, 18); m.mat(&"plaster", K.INK)
				for i in 6: _q(m, -0.47 + i * 0.157, -0.42, -0.47 + (i + 0.9) * 0.157, -0.42 + [0.30, 0.62, 0.42, 0.84, 0.36, 0.52][i], 0.024)
				CityWords.write(m, "MERIDIAN", _v(0, -0.565, 0.018), 0.12, 0.2)
			"robot":
				m.mat(&"plaster", K.RED); _q(m, -0.47, -0.42, 0.47, 0.66, 0.018); m.mat(&"plaster", K.INK); _q(m, -0.26, -0.10, 0.26, 0.40, 0.022); _q(m, -0.36, -0.42, 0.36, -0.14, 0.022); _q(m, -0.36, 0.04, -0.29, 0.26, 0.022); _q(m, 0.29, 0.04, 0.36, 0.26, 0.022); _q(m, -0.02, 0.40, 0.02, 0.56, 0.022); m.mat(&"plaster", K.MUSTARD); _q(m, -0.18, 0.14, -0.05, 0.26, 0.026); _q(m, 0.05, 0.14, 0.18, 0.26, 0.026)
				for i in 5: _q(m, -0.18 + i * 0.08, -0.03, -0.14 + i * 0.08, 0.05, 0.026)
				m.mat(&"plaster", K.INK); CityWords.write(m, "BOT FIGHT", _v(0, -0.565, 0.018), 0.11, 0.2)
			"train":
				m.mat(&"plaster", K.TEAL * 1.6); _q(m, -0.47, -0.42, 0.47, 0.66, 0.018); m.mat(&"plaster", K.MUSTARD)
				for i in 5: m.quad(_v(-0.47, 0.60 - i * 0.12, 0.020), _v(0.47, 0.44 - i * 0.05, 0.020), _v(0.47, 0.41 - i * 0.05, 0.020), _v(-0.47, 0.54 - i * 0.12, 0.020))
				m.mat(&"plaster", K.CREAM); m.quad(_v(-0.30, 0.22, 0.024), _v(0.16, 0.30, 0.024), _v(0.16, -0.36, 0.024), _v(-0.30, -0.36, 0.024)); m.mat(&"plaster", K.INK); m.quad(_v(-0.24, 0.16, 0.026), _v(0.11, 0.22, 0.026), _v(0.11, -0.02, 0.026), _v(-0.24, -0.02, 0.026)); _q(m, -0.30, -0.36, 0.16, -0.30, 0.026); m.quad(_v(0.16, 0.30, 0.024), _v(0.47, 0.20, 0.024), _v(0.47, -0.20, 0.024), _v(0.16, -0.36, 0.024)); m.mat(&"plaster", K.RED); _q(m, -0.30, -0.14, 0.16, -0.08, 0.027)
				m.mat(&"plaster", K.INK); CityWords.write(m, "UNION LINE", _v(0, -0.565, 0.018), 0.10, 0.2)
			"live":
				m.mat(&"plaster", K.INK); _q(m, -0.47, -0.42, 0.47, 0.66, 0.018)
				for i in 9: m.mat(&"plaster", [K.ORANGE, K.MUSTARD, K.ROSE][i % 3]); var a := TAU * i / 9.0; var b := a + 0.32; m.tri(_v(0, 0.12, 0.020), _v(cos(b) * 0.46, 0.12 + sin(b) * 0.46, 0.020), _v(cos(a) * 0.46, 0.12 + sin(a) * 0.46, 0.020))
				m.mat(&"plaster", K.CREAM).tube(_v(0, 0.12, 0.018), _v(0, 0.12, 0.024), 0.17, 0.17, 14); m.mat(&"plaster", K.RED).tube(_v(0, 0.12, 0.018), _v(0, 0.12, 0.027), 0.05, 0.05, 8); m.mat(&"plaster", K.RED); CityWords.write(m, "LIVE TONIGHT", _v(0, -0.565, 0.018), 0.084, 0.2)
		m.solid(_v(0, 0, 0.02), _v(1.02, 1.44, 0.04)); m.done(StringName("poster_" + q), &"plaster", 2.0, 2.0, 6.0, {hold = InsideKind.WALL, bits = [[&"bit_paper", _t(-0.2, 0.3, 0.05)], [&"bit_paper", _t(0.2, -0.2, 0.05)]]})
	# a shelf on a wall, with what people put there
	var m := _n(); m.mat(&"wood", K.OAK).box(_v(0, 0, 0.14), _v(1.5, 0.045, 0.27), 0.0).far(_v(0, 0.08, 0.13), _v(1.5, 0.2, 0.24)); m.mat(&"steel", K.GREY); for x in [-0.6, 0.6]: m.bar(_v(x, -0.22, 0.01), _v(x, -0.02, 0.22), 0.025)
	var x0 := -0.68
	for i in 9: var w: float = [0.05, 0.07, 0.04, 0.06, 0.08, 0.05, 0.06, 0.04, 0.07][i]; var h: float = [0.26, 0.30, 0.22, 0.28, 0.25, 0.31, 0.24, 0.27, 0.22][i]; m.mat(&"plaster", K.CLOTH[i]).box(_v(x0 + w / 2, 0.022 + h / 2, 0.13), _v(w - 0.006, h, 0.18), 0.0); x0 += w
	m.mat(&"stone", Color(1.15, 0.8, 0.6)).tube(_v(0.18, 0.022, 0.14), _v(0.18, 0.17, 0.14), 0.07, 0.09, 8); m.mat(&"plaster", Color(0.10, 0.25, 0.08))
	for i in 5: var a := TAU * i / 5; m.tri(_v(0.18, 0.16, 0.14), _v(0.18 + cos(a + 0.5) * 0.12, 0.38, 0.14 + sin(a + 0.5) * 0.10), _v(0.18 + cos(a) * 0.14, 0.32, 0.14 + sin(a) * 0.12)).tri(_v(0.18, 0.16, 0.14), _v(0.18 + cos(a) * 0.14, 0.32, 0.14 + sin(a) * 0.12), _v(0.18 + cos(a + 0.5) * 0.12, 0.38, 0.14 + sin(a + 0.5) * 0.10))
	m.mat(&"steel", K.MUSTARD).tube(_v(0.52, 0.022, 0.14), _v(0.52, 0.24, 0.14), 0.08, 0.02, 8).tube(_v(0.52, 0.24, 0.14), _v(0.52, 0.34, 0.14), 0.02, 0.07, 8)
	m.solid(_v(0, 0.06, 0.14), _v(1.5, 0.30, 0.27)); m.done(&"shelf_wall", &"wood", 14.0, 6.0, 7.0, {hold = InsideKind.WALL, bits = [[&"bit_board", _t(0, 0, 0.1)], [&"bit_book", _t(-0.5, 0.2, 0.15)], [&"bit_book", _t(-0.3, 0.2, 0.15)], [&"bit_book", _t(-0.6, 0.2, 0.15)], [&"bit_pot", _t(0.2, 0.1, 0.15)]]})
	# a radiator
	m = _n(); m.mat(&"metal", K.CREAM); for i in 9: m.box(_v(-0.48 + i * 0.12, 0, 0.10), _v(0.09, 0.62, 0.11), 0.0)
	m.box(_v(0, 0.24, 0.10), _v(1.06, 0.05, 0.05), 0.0).box(_v(0, -0.24, 0.10), _v(1.06, 0.05, 0.05), 0.0).bar(_v(0.52, -0.24, 0.10), _v(0.52, -0.55, 0.10), 0.03).far(_v(0, 0, 0.10), _v(1.06, 0.62, 0.11)); m.solid(_v(0, 0, 0.09), _v(1.08, 0.64, 0.17)); m.done(&"radiator", &"metal", 46.0, 14.0, 10.0, {hold = InsideKind.WALL, act = &"steam", reach = 3.0, bits = [[&"bit_panel", _t(-0.2, 0, 0.1)], [&"bit_leg", _t(0.3, 0, 0.1)], [&"bit_leg", _t(0.4, 0.1, 0.1, 1.0)]]})
