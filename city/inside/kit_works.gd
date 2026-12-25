class_name InsideWorks extends RefCounted
## Things of Kessler Garage (workshop, pay desk, parking decks) and of the building site, Lot 9.

const K := preload("res://city/inside/tints.gd")

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

static func make() -> void:
	workshop(); decks(); site(); materials()

## A tyre lying flat, its middle at `c`.
static func _tyre(m: InsideMaker, c: Vector3, r := 0.35, w := 0.22) -> void:
	m.lathe(PackedVector2Array([Vector2(c.x * 0 + r * 0.58, c.y + w * 0.40), Vector2(r * 0.90, c.y + w * 0.5), Vector2(r, c.y + w * 0.32), Vector2(r, c.y - w * 0.32), Vector2(r * 0.90, c.y - w * 0.5), Vector2(r * 0.58, c.y - w * 0.40), Vector2(r * 0.58, c.y + w * 0.40)]), 14, 0.0, TAU, 50.0)

# ---- the workshop

static func workshop() -> void:
	var rubber := Color(0.055, 0.055, 0.06)
	# one tyre: 11 kilos, and it bounces
	var m := _n(); m.mat(&"roof", Color(0.7, 0.7, 0.72)); _tyre(m, Vector3.ZERO); m.far(Vector3.ZERO, _v(0.62, 0.22, 0.62)); m.can(Vector3.ZERO, 0.35, 0.21); m.done(&"tyre", &"wood", 11.0, 1e6, INF, {bounce = 0.78, grip = 0.9})
	m = _n(); m.mat(&"roof", Color(0.7, 0.7, 0.72)); var r := RandomNumberGenerator.new(); r.seed = 3
	for i in 5: m.push(_t(r.randf_range(-0.05, 0.05), 0.11 + i * 0.22, r.randf_range(-0.05, 0.05))); _tyre(m, Vector3.ZERO); m.pop()
	m.far(_v(0, 0.55, 0), _v(0.62, 1.1, 0.62)); m.can(_v(0, 0.55, 0), 0.36, 1.10); m.done(&"tyres", &"wood", 55.0, 7.0, 4.5, {bounce = 0.4, grip = 0.9, bits = [[&"tyre", _t(0, 0.11, 0)], [&"tyre", _t(0.02, 0.34, 0)], [&"tyre", _t(-0.02, 0.57, 0.02)], [&"tyre", _t(0, 0.80, 0)], [&"tyre", _t(0.03, 1.03, 0)]]})
	# a chest of tools on wheels
	m = _n(); m.mat(&"metal", K.RED).lump(_v(0, 0.62, 0), _v(1.1, 0.92, 0.55), 0.02).box(_v(0, 1.26, -0.03), _v(1.0, 0.34, 0.46), 0.02).far(_v(0, 1.26, -0.03), _v(1.0, 0.34, 0.46)); m.mat(&"steel", Color(1.3, 1.3, 1.3))
	for y in [0.32, 0.50, 0.66, 0.82, 0.98]: m.box(_v(0, y, 0.285), _v(0.96, 0.025, 0.02), 0.0)
	for y in [1.20, 1.32]: m.box(_v(0, y, 0.21), _v(0.86, 0.02, 0.02), 0.0)
	m.mat(&"metal", K.INK)
	for x in [-0.45, 0.45]: for z in [-0.2, 0.2]: m.tube(_v(x - 0.02, 0.08, z), _v(x + 0.02, 0.08, z), 0.08, 0.08, 8)
	m.solid(_v(0, 1.26, -0.03), _v(1.0, 0.34, 0.46)).solid(_v(0, 0.08, 0), _v(0.95, 0.16, 0.45)); m.done(&"toolchest", &"metal", 172.0, 50.0, 14.0, {grip = 0.09, bits = [[&"bit_panel", _t(-0.2, 0.5, 0.2)], [&"bit_panel", _t(0.2, 0.9, 0.2)], [&"bit_panel", _t(0, 1.2, 0)], [&"wrench", _t(-0.3, 0.9, 0.1)], [&"wrench", _t(0, 0.8, 0.1, 0.5)], [&"wrench", _t(0.3, 0.7, 0.1, 1.0)], [&"wrench", _t(0.1, 1.1, 0.1, 2.0)]]})
	m = _n(); m.mat(&"steel", Color(1.6, 1.6, 1.6)).box(Vector3.ZERO, _v(0.42, 0.03, 0.05), 0.0).box(_v(0.24, 0, 0.03), _v(0.09, 0.035, 0.04), 0.0).box(_v(0.24, 0, -0.03), _v(0.09, 0.035, 0.04), 0.0).solid(Vector3.ZERO, _v(0.52, 0.05, 0.08)); m.done(&"wrench", &"metal", 2.2, 1e6, INF, {is_bit = true, bounce = 0.25})
	# an engine in a stand
	m = _n(); _engine(m, _v(0, 0.92, 0)); m.mat(&"metal", K.MUSTARD).box(_v(0, 0.10, 0), _v(0.10, 0.10, 1.3), 0.0).box(_v(0, 0.10, -0.6), _v(0.95, 0.10, 0.10), 0.0).box(_v(0, 0.10, 0.6), _v(0.5, 0.10, 0.10), 0.0).box(_v(0, 0.55, -0.55), _v(0.12, 0.9, 0.12), 0.0); m.solid(_v(0, 0.92, 0.02), _v(0.72, 0.72, 0.86)).solid(_v(0, 0.12, 0), _v(0.9, 0.24, 1.3)).solid(_v(0, 0.55, -0.55), _v(0.14, 0.9, 0.14)); m.mat(&"steel", K.GREY).far(_v(0, 0.92, 0), _v(0.7, 0.7, 0.84)).far(_v(0, 0.3, -0.4), _v(0.5, 0.5, 0.3))
	m.done(&"engine_stand", &"metal", 318.0, 60.0, 11.0, {grip = 0.3, bits = [[&"engine", _t(0, 0.92, 0)], [&"bit_leg", _t(0, 0.4, -0.5)], [&"bit_leg", _t(0.3, 0.2, 0.5, 1.0)]]})
	m = _n(); _engine(m, Vector3.ZERO); m.solid(_v(0, 0, 0.02), _v(0.70, 0.70, 0.84)); m.mat(&"steel", K.GREY).far(Vector3.ZERO, _v(0.7, 0.7, 0.84)); m.done(&"engine", &"metal", 245.0, 1e6, INF, {})
	# a compressor: an air tank under pressure
	m = _n(); m.mat(&"metal", K.ORANGE).tube(_v(-0.62, 0.50, 0), _v(0.62, 0.50, 0), 0.27, 0.27, 14, false).tube(_v(-0.74, 0.50, 0), _v(-0.62, 0.50, 0), 0.14, 0.27, 14).tube(_v(0.62, 0.50, 0), _v(0.74, 0.50, 0), 0.27, 0.14, 14).far(_v(0, 0.5, 0), _v(1.4, 0.5, 0.5)); m.mat(&"steel", K.GREY).box(_v(-0.18, 0.90, 0), _v(0.36, 0.30, 0.30), 0.02).box(_v(0.30, 0.86, 0), _v(0.34, 0.22, 0.24), 0.02).far(_v(0.05, 0.88, 0), _v(0.85, 0.28, 0.28)); m.mat(&"metal", K.INK).tube(_v(-0.18, 0.92, 0.17), _v(-0.18, 0.92, 0.21), 0.19, 0.19, 12).box(_v(-0.45, 0.13, 0), _v(0.07, 0.26, 0.4), 0.0).box(_v(0.45, 0.13, 0), _v(0.07, 0.26, 0.4), 0.0)
	m.can(_v(0, 0.50, 0), 0.27, 1.45, Basis(Vector3.BACK, PI / 2)); m.solid(_v(0.05, 0.88, 0), _v(0.85, 0.32, 0.32)).solid(_v(0, 0.12, 0), _v(1.0, 0.24, 0.4)); m.done(&"compressor", &"metal", 128.0, 18.0, 10.0, {act = &"burst", reach = 4.0, bits = [[&"bit_panel", _t(-0.3, 0.5, 0)], [&"bit_panel", _t(0.3, 0.5, 0)], [&"bit_wheel", _t(-0.2, 0.9, 0.2)], [&"bit_leg", _t(0.3, 0.8, 0)]]})
	# two bottles of gas on a cart: hit them and stand back
	m = _n()
	for q in [[-0.17, K.RED], [0.17, K.TEAL]]: m.mat(&"metal", q[1]).tube(_v(q[0], 0.10, 0), _v(q[0], 1.28, 0), 0.145, 0.145, 12, false).tube(_v(q[0], 1.28, 0), _v(q[0], 1.42, 0), 0.145, 0.05, 12, false); m.mat(&"steel", K.MUSTARD).tube(_v(q[0], 1.42, 0), _v(q[0], 1.54, 0), 0.03, 0.03, 6); m.can(_v(q[0], 0.76, 0), 0.15, 1.52)
	m.mat(&"metal", K.INK).box(_v(0, 0.06, 0.02), _v(0.70, 0.06, 0.38), 0.0).bar(_v(-0.33, 0.06, -0.18), _v(-0.33, 1.30, -0.26), 0.035).bar(_v(0.33, 0.06, -0.18), _v(0.33, 1.30, -0.26), 0.035).bar(_v(-0.33, 1.28, -0.26), _v(0.33, 1.28, -0.26), 0.035).tube(_v(-0.42, 0.16, -0.16), _v(-0.37, 0.16, -0.16), 0.16, 0.16, 12).tube(_v(0.37, 0.16, -0.16), _v(0.42, 0.16, -0.16), 0.16, 0.16, 12); m.mat(&"metal", Color(0.4, 0.18, 0.16)).far(_v(0, 0.75, 0), _v(0.62, 1.4, 0.3)); m.done(&"gas", &"metal", 116.0, 14.0, 13.0, {act = &"bang", reach = 6.0, bits = [[&"bit_panel", _t(-0.2, 0.7, 0)], [&"bit_panel", _t(0.2, 0.7, 0)], [&"bit_wheel", _t(-0.4, 0.2, 0)]]})
	# a steel bench with a vice
	m = _n(); m.mat(&"wood", K.OAK * 0.7).box(_v(0, 0.90, 0), _v(2.4, 0.08, 0.8), 0.01).far(_v(0, 0.88, 0), _v(2.4, 0.12, 0.8)); m.mat(&"metal", K.TEAL)
	for x in [-1.1, 1.1]: for z in [-0.32, 0.32]: m.box(_v(x, 0.43, z), _v(0.08, 0.86, 0.08), 0.0)
	m.box(_v(0, 0.25, 0), _v(2.2, 0.04, 0.68), 0.0).box(_v(0.62, 0.66, 0.02), _v(0.7, 0.36, 0.66), 0.0).far(_v(0.6, 0.5, 0), _v(0.8, 0.6, 0.66)); m.mat(&"steel", K.GREY).box(_v(-0.85, 1.02, 0.28), _v(0.18, 0.16, 0.34), 0.02).box(_v(-0.85, 1.12, 0.40), _v(0.26, 0.10, 0.07), 0.0).box(_v(-0.85, 1.12, 0.30), _v(0.26, 0.10, 0.07), 0.0); m.mat(&"metal", K.RED).box(_v(0.1, 1.03, -0.15), _v(0.5, 0.18, 0.24), 0.0); m.mat(&"metal", K.MUSTARD).box(_v(0.65, 0.98, 0.1), _v(0.3, 0.08, 0.2), 0.0)
	m.solid(_v(0, 0.90, 0), _v(2.4, 0.08, 0.8)).solid(_v(-1.1, 0.43, 0), _v(0.1, 0.86, 0.72)).solid(_v(1.1, 0.43, 0), _v(0.1, 0.86, 0.72)); m.done(&"workbench", &"metal", 158.0, 48.0, 13.0, {top = 0.94, bits = [[&"bit_board", _t(-0.8, 0.9, 0)], [&"bit_board", _t(0, 0.9, 0)], [&"bit_board", _t(0.8, 0.9, 0)], [&"bit_leg", _t(-1.1, 0.5, 0.3)], [&"bit_leg", _t(1.1, 0.5, -0.3)], [&"wrench", _t(0.2, 1.0, 0)], [&"wrench", _t(0.4, 1.0, 0, 1.0)]]})
	# tools on the wall
	m = _n(); m.mat(&"metal", K.GREY).box(_v(0, 0, 0.02), _v(2.2, 1.0, 0.03), 0.0).far(_v(0, 0, 0.03), _v(2.2, 1.0, 0.05)); r.seed = 12
	for i in 13: m.mat(&"steel" if i % 3 else &"metal", Color(1.5, 1.5, 1.5) if i % 3 else [K.RED, K.MUSTARD, K.ORANGE, K.TEAL][i % 4]).box(_v(-1.0 + i * 0.165, r.randf_range(0.02, 0.2), 0.05), _v(0.05, r.randf_range(0.25, 0.55), 0.03), 0.0); m.box(_v(-1.0 + i * 0.165, 0.30, 0.05), _v(0.10, 0.06, 0.035), 0.0)
	m.solid(_v(0, 0, 0.04), _v(2.2, 1.0, 0.08)); m.done(&"tools", &"metal", 30.0, 10.0, 9.0, {hold = InsideKind.WALL, bits = [[&"wrench", _t(-0.8, 0, 0.1, 1.5)], [&"wrench", _t(-0.4, 0.1, 0.1, 1.2)], [&"wrench", _t(0, 0, 0.1)], [&"wrench", _t(0.4, 0.1, 0.1, 0.5)], [&"wrench", _t(0.8, 0, 0.1, 2.5)], [&"bit_panel", _t(-0.5, 0, 0)], [&"bit_panel", _t(0.5, 0, 0)]]})
	# a two-post lift: the posts and their arms
	m = _n(); m.mat(&"metal", K.NAVY * 2.0)
	for s in [-1.0, 1.0]: m.box(_v(s * 1.55, 1.75, 0), _v(0.30, 3.5, 0.36), 0.02).far(_v(s * 1.55, 1.75, 0), _v(0.3, 3.5, 0.36)).solid(_v(s * 1.55, 1.75, 0), _v(0.32, 3.5, 0.38)); m.box(_v(s * 1.6, 0.03, 0), _v(0.6, 0.06, 0.9), 0.0); m.mat(&"metal", K.MUSTARD).bar(_v(s * 1.42, 0.35, 0.05), _v(s * 0.55, 0.30, 0.85), 0.14).bar(_v(s * 1.42, 0.35, -0.05), _v(s * 0.55, 0.30, -0.85), 0.14); m.mat(&"metal", K.NAVY * 2.0)
	m.box(_v(0, 3.45, 0), _v(3.3, 0.12, 0.26), 0.0).solid(_v(0, 3.45, 0), _v(3.3, 0.12, 0.26)).solid(_v(0, 0.03, 0), _v(3.8, 0.06, 0.9)); m.done(&"lift", &"metal", 690.0, 110.0, 12.0, {bits = [[&"girder", _t(-1.55, 1.75, 0)], [&"girder", _t(1.55, 1.75, 0)], [&"bit_leg", _t(-0.8, 0.4, 0.5)], [&"bit_leg", _t(0.8, 0.4, -0.5)], [&"bit_panel", _t(0, 3.4, 0)]]})
	m = _n(); m.mat(&"metal", K.NAVY * 2.0).lump(Vector3.ZERO, _v(0.30, 3.3, 0.36), 0.02); m.done(&"girder", &"metal", 235.0, 1e6, INF, {})
	m = _n(); m.mat(&"metal", K.RED).box(_v(0, 0.10, 0.10), _v(0.30, 0.10, 0.66), 0.02).tube(_v(0, 0.13, 0.30), _v(0, 0.17, 0.30), 0.07, 0.07, 10).bar(_v(0, 0.14, -0.22), _v(0, 0.95, -0.62), 0.04); m.mat(&"metal", K.INK).box(_v(0, 0.95, -0.62), _v(0.34, 0.05, 0.05), 0.0)
	for x in [-0.16, 0.16]: for z in [-0.16, 0.38]: m.tube(_v(x - 0.02, 0.05, z), _v(x + 0.02, 0.05, z), 0.05, 0.05, 8)
	m.solid(_v(0, 0.11, 0.10), _v(0.36, 0.2, 0.7)).solid(_v(0, 0.55, -0.42), _v(0.1, 0.8, 0.4)); m.done(&"jack", &"metal", 36.0, 40.0, 18.0, {grip = 0.1, bits = [[&"bit_leg", _t(0, 0.6, -0.4)], [&"bit_panel", _t(0, 0.1, 0.1)]]})

static func _engine(m: InsideMaker, c: Vector3) -> void:
	m.push(Transform3D(Basis.IDENTITY, c)); m.mat(&"steel", Color(0.8, 0.8, 0.82)).box(_v(0, -0.04, 0), _v(0.44, 0.40, 0.74), 0.03).box(_v(0, -0.30, 0), _v(0.34, 0.16, 0.66), 0.03)
	for s in [-1.0, 1.0]: m.push(Transform3D(Basis(Vector3.BACK, -s * 0.6), _v(s * 0.20, 0.20, 0))); m.mat(&"steel", Color(1.2, 1.2, 1.2)).box(Vector3.ZERO, _v(0.24, 0.26, 0.70), 0.02); m.mat(&"metal", K.RED).box(_v(0, 0.16, 0), _v(0.20, 0.07, 0.66), 0.02); m.pop()
	m.mat(&"metal", K.INK).tube(_v(0, 0.30, -0.12), _v(0, 0.40, -0.12), 0.18, 0.18, 12).tube(_v(0, -0.18, 0.37), _v(0, -0.18, 0.43), 0.14, 0.14, 12).tube(_v(0.18, 0.08, 0.37), _v(0.18, 0.08, 0.42), 0.09, 0.09, 10).tube(_v(-0.17, 0.10, 0.37), _v(-0.17, 0.10, 0.42), 0.07, 0.07, 10); m.pop()

# ---- the parking decks

static func decks() -> void:
	var m := _n(); m.mat(&"plaster", K.ORANGE).tube(_v(0, 0.03, 0), _v(0, 0.70, 0), 0.17, 0.03, 12); m.mat(&"plaster", K.WHITE, 0.3).tube(_v(0, 0.30, 0), _v(0, 0.44, 0), 0.119, 0.089, 12, false); m.mat(&"roof").box(_v(0, 0.02, 0), _v(0.42, 0.04, 0.42), 0.0); m.can(_v(0, 0.30, 0), 0.13, 0.60); m.solid(_v(0, 0.02, 0), _v(0.42, 0.04, 0.42)); m.done(&"cone", &"wood", 4.0, 1e6, INF, {bounce = 0.4})
	# the machine that takes the money
	m = _n(); m.mat(&"metal", K.MUSTARD).lump(_v(0, 0.92, 0), _v(0.72, 1.84, 0.52), 0.04); m.mat(&"metal", K.INK).box(_v(0, 1.30, 0.262), _v(0.52, 0.50, 0.02), 0.0); m.mat(&"plaster", Color(0.4, 0.85, 1.0), 2.4).box(_v(0, 1.42, 0.273), _v(0.40, 0.18, 0.005), 0.0); m.mat(&"plaster", Color(0.2, 1.0, 0.4), 3.0).box(_v(0.16, 1.16, 0.273), _v(0.08, 0.04, 0.005), 0.0); m.mat(&"plaster", K.WHITE); CityWords.write(m, "P", _v(0, 1.70, 0.262), 0.20, 0.2, 0.01)
	m.done(&"paydesk", &"metal", 215.0, 55.0, 14.0, {act = &"spark", bits = [[&"bit_panel", _t(0, 1.2, 0.2)], [&"bit_panel", _t(0, 0.6, 0.2)], [&"bit_shard", _t(0, 1.4, 0.3)], [&"bit_tin", _t(0, 0.9, 0.2)], [&"bit_tin", _t(0.1, 0.8, 0.2)]]})
	# a post that charges cars: 50 kilowatts looking for a way out
	m = _n(); m.mat(&"metal", K.WHITE).lump(_v(0, 0.85, 0), _v(0.44, 1.7, 0.30), 0.05); m.mat(&"metal", K.INK).box(_v(0, 1.36, 0.152), _v(0.32, 0.34, 0.01), 0.0); m.mat(&"plaster", Color(0.2, 1.0, 0.55), 3.5).box(_v(0, 1.40, 0.16), _v(0.22, 0.10, 0.004), 0.0).box(_v(0, 1.62, 0.152), _v(0.36, 0.03, 0.01), 0.0); m.mat(&"metal", K.INK).bar(_v(0.16, 1.05, 0.17), _v(0.26, 0.45, 0.22), 0.035).bar(_v(0.26, 0.45, 0.22), _v(0.05, 0.30, 0.20), 0.035).bar(_v(0.05, 0.30, 0.20), _v(-0.12, 1.0, 0.17), 0.035)
	m.done(&"charger", &"metal", 96.0, 26.0, 10.0, {act = &"arc", reach = 7.0, bits = [[&"bit_panel", _t(0, 0.6, 0.1)], [&"bit_panel", _t(0, 1.2, 0.1)], [&"bit_shard", _t(0, 1.4, 0.2)]]})
	# a shopping cart somebody left
	m = _n(); m.mat(&"steel", Color(1.4, 1.4, 1.4))
	for i in 7: var x := -0.27 + i * 0.09; m.bar(_v(x, 0.52, -0.42), _v(x, 0.62, 0.42), 0.012).bar(_v(x, 0.62, 0.42), _v(x * 1.05, 0.98, 0.50), 0.012).bar(_v(x, 0.52, -0.42), _v(x * 1.05, 1.0, -0.46), 0.012)
	for s in [-1.0, 1.0]:
		for i in 5: m.bar(_v(s * 0.28, 0.54 + i * 0.11, -0.44), _v(s * 0.28, 0.62 + i * 0.09, 0.46), 0.012)
		m.bar(_v(s * 0.24, 0.12, -0.40), _v(s * 0.26, 0.55, -0.40), 0.03).bar(_v(s * 0.24, 0.12, -0.40), _v(s * 0.24, 0.16, 0.42), 0.03)
	m.mat(&"metal", K.RED).bar(_v(-0.29, 1.03, -0.54), _v(0.29, 1.03, -0.54), 0.04); m.mat(&"metal", K.INK)
	for s in [-0.22, 0.22]: for z in [-0.38, 0.38]: m.tube(_v(s - 0.015, 0.06, z), _v(s + 0.015, 0.06, z), 0.06, 0.06, 8)
	m.mat(&"steel", K.GREY).far(_v(0, 0.77, 0), _v(0.54, 0.40, 0.88)); m.solid(_v(0, 0.76, 0), _v(0.58, 0.48, 0.96)).solid(_v(0, 0.28, 0), _v(0.5, 0.52, 0.84)); m.done(&"trolley", &"metal", 26.0, 28.0, 16.0, {grip = 0.07, bounce = 0.15, bits = [[&"bit_leg", _t(-0.2, 0.5, 0)], [&"bit_leg", _t(0.2, 0.7, 0)], [&"bit_leg", _t(0, 0.9, -0.4)]]})
	# a motorcycle: 205 kilos on two wheels
	m = _n()
	for x in [-0.72, 0.74]: m.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), _v(x, 0.33, 0))); m.mat(&"roof", Color(0.7, 0.7, 0.72)); _tyre(m, Vector3.ZERO, 0.33, 0.15 if x > 0 else 0.20); m.mat(&"steel", K.GREY).tube(_v(0, -0.05, 0), _v(0, 0.05, 0), 0.19, 0.19, 10); m.pop()
	m.mat(&"metal", K.RED).box(_v(0.12, 0.86, 0), _v(0.56, 0.24, 0.28), 0.07).box(_v(-0.72, 0.80, 0), _v(0.42, 0.08, 0.18), 0.03).box(_v(0.74, 0.70, 0), _v(0.44, 0.05, 0.15), 0.02); m.mat(&"carpet", K.INK).box(_v(-0.38, 0.88, 0), _v(0.62, 0.12, 0.27), 0.04); m.mat(&"steel", Color(0.9, 0.9, 0.9)).box(_v(0.02, 0.48, 0), _v(0.46, 0.36, 0.28), 0.03)
	for i in 4: m.box(_v(0.06, 0.60 + i * 0.05, 0), _v(0.24, 0.02, 0.32), 0.0)
	m.mat(&"steel", Color(1.6, 1.6, 1.6)).bar(_v(0.74, 0.33, 0.10), _v(0.50, 1.0, 0.09), 0.05).bar(_v(0.74, 0.33, -0.10), _v(0.50, 1.0, -0.09), 0.05).tube(_v(0.05, 0.28, 0.17), _v(-0.80, 0.34, 0.19), 0.045, 0.06, 8).bar(_v(0.48, 1.06, -0.36), _v(0.48, 1.06, 0.36), 0.03); m.mat(&"plaster", Color(1.0, 0.92, 0.72), 1.2).tube(_v(0.62, 0.92, 0), _v(0.68, 0.92, 0), 0.10, 0.11, 12); m.mat(&"metal", K.RED).far(_v(0, 0.80, 0), _v(1.1, 0.3, 0.26)); m.mat(&"metal", K.INK).far(_v(0, 0.36, 0), _v(2.0, 0.5, 0.16))
	m.solid(_v(0, 0.68, 0), _v(1.2, 0.62, 0.32)).solid(_v(0.50, 1.0, 0), _v(0.12, 0.16, 0.72))
	for x in [-0.72, 0.74]: m.can(_v(x, 0.33, 0), 0.33, 0.18, Basis(Vector3.RIGHT, PI / 2))
	m.done(&"motorcycle", &"metal", 205.0, 55.0, 14.0, {act = &"gas", reach = 3.5, bounce = 0.12, bits = [[&"tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2), _v(-0.72, 0.33, 0))], [&"tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2), _v(0.74, 0.33, 0))], [&"bit_panel", _t(0, 0.9, 0)], [&"bit_cushion", _t(-0.4, 0.9, 0)], [&"bit_leg", _t(0.5, 0.9, 0)]]})
	# the pay booth: a little house of tin and glass
	m = _n(); m.mat(&"metal", K.CREAM).box(_v(0, 0.10, 0), _v(2.2, 0.20, 1.7), 0.02).box(_v(0, 0.66, 0.82), _v(2.2, 0.95, 0.07), 0.0).box(_v(-1.07, 0.66, 0), _v(0.07, 0.95, 1.6), 0.0).box(_v(1.07, 0.66, 0), _v(0.07, 0.95, 1.6), 0.0).box(_v(0, 1.30, -0.82), _v(2.2, 2.2, 0.06), 0.0).box(_v(0, 2.52, 0), _v(2.5, 0.20, 2.0), 0.03).far(_v(0, 0.6, 0), _v(2.2, 1.1, 1.7)).far(_v(0, 2.5, 0), _v(2.5, 0.2, 2.0)); m.mat(&"metal", K.ORANGE).box(_v(0, 0.95, 0.86), _v(2.2, 0.16, 0.02), 0.0)
	for x in [-1.07, 1.07]: m.mat(&"metal", K.GREY).box(_v(x, 1.8, 0.82), _v(0.08, 1.4, 0.08), 0.0).box(_v(x, 1.8, -0.8), _v(0.08, 1.4, 0.08), 0.0)
	m.mat(&"plaster", Color(1.0, 0.90, 0.68), 3.0).box(_v(0, 2.40, 0), _v(1.2, 0.03, 0.3), 0.0); m.mat(&"plaster", K.INK); CityWords.write(m, "PAY HERE", _v(0, 2.52, 1.0), 0.13, 0.17, 0.01); m.mat(&"wood", K.OAK).box(_v(0, 1.0, 0.55), _v(2.0, 0.05, 0.5), 0.0); m.mat(&"carpet", K.NAVY).box(_v(0.2, 0.72, -0.1), _v(0.46, 0.1, 0.46), 0.03); m.glass(Color(0.6, 0.72, 0.72)).box(_v(0, 1.78, 0.82), _v(2.06, 1.26, 0.02), 0.0).box(_v(-1.07, 1.78, 0), _v(0.02, 1.26, 1.5), 0.0).box(_v(1.07, 1.78, 0), _v(0.02, 1.26, 1.5), 0.0)
	m.solid(_v(0, 1.30, 0), _v(2.24, 2.6, 1.74)); m.done(&"booth", &"metal", 640.0, 65.0, 10.0, {act = &"spark", bits = [[&"bit_panel", _t(-0.6, 0.7, 0.8)], [&"bit_panel", _t(0.6, 0.7, 0.8)], [&"bit_panel", _t(-1.0, 0.7, 0)], [&"bit_panel", _t(1.0, 0.7, 0)], [&"bit_panel", _t(-0.5, 2.5, 0.3)], [&"bit_panel", _t(0.5, 2.5, -0.3)], [&"bit_panel", _t(0, 1.3, -0.8)], [&"bit_shard", _t(-0.5, 1.8, 0.8)], [&"bit_shard", _t(0.5, 1.8, 0.8)], [&"bit_shard", _t(-1.0, 1.8, 0)], [&"bit_shard", _t(1.0, 1.8, 0)], [&"bit_leg", _t(-1.0, 1.8, 0.8)], [&"bit_leg", _t(1.0, 1.8, 0.8)], [&"chair", _t(0.2, 0.3, 0)]]})
	# a sign that hangs under the deck
	for q in [[&"sign_exit", "EXIT", Color(0.06, 0.42, 0.20)], [&"sign_pay", "PAY", K.NAVY]]:
		m = _n(); m.mat(&"metal", q[2]).box(_v(0, -0.55, 0), _v(1.6, 0.46, 0.10), 0.02).far(_v(0, -0.55, 0), _v(1.6, 0.46, 0.1)); m.mat(&"steel", K.GREY).bar(_v(-0.6, 0, 0), _v(-0.6, -0.32, 0), 0.03).bar(_v(0.6, 0, 0), _v(0.6, -0.32, 0), 0.03); m.mat(&"plaster", K.WHITE, 1.8)
		for s in [0.0, PI]: m.push(Transform3D(Basis(Vector3.UP, s), Vector3.ZERO)); CityWords.write(m, q[1], _v(0, -0.55, 0.05), 0.28, 0.18, 0.008); m.pop()
		m.solid(_v(0, -0.55, 0), _v(1.6, 0.46, 0.1)); m.done(q[0], &"metal", 24.0, 14.0, 9.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_panel", _t(-0.4, -0.5, 0)], [&"bit_panel", _t(0.4, -0.5, 0)]]})

# ---- the building site

static func site() -> void:
	# a mixer
	var m := _n(); m.mat(&"metal", K.MUSTARD); m.push(Transform3D(Basis(Vector3.BACK, 0.5), _v(0.05, 0.98, 0))); m.lathe(PackedVector2Array([Vector2(0.0, -0.44), Vector2(0.24, -0.44), Vector2(0.44, -0.14), Vector2(0.44, 0.10), Vector2(0.24, 0.48), Vector2(0.21, 0.48), Vector2(0.40, 0.08), Vector2(0.0, -0.30)].slice(0, 7)), 14, 0.0, TAU, 40.0); m.mat(&"steel", K.GREY).tube(_v(0, -0.10, 0), _v(0, -0.02, 0), 0.47, 0.47, 14, false); m.pop(); m.mat(&"metal", K.INK)
	for z in [-0.42, 0.42]: m.bar(_v(-0.55, 0.05, z), _v(0.0, 0.95, z), 0.06).bar(_v(0.55, 0.05, z), _v(0.0, 0.95, z), 0.06).bar(_v(-0.55, 0.06, z), _v(0.55, 0.06, z), 0.06).tube(_v(0.55, 0.20, z - 0.04), _v(0.55, 0.20, z + 0.04), 0.20, 0.20, 12)
	m.mat(&"metal", K.ORANGE).box(_v(-0.42, 0.62, 0), _v(0.36, 0.44, 0.40), 0.03).far(_v(-0.4, 0.5, 0), _v(0.4, 0.6, 0.6)); m.mat(&"metal", K.MUSTARD).far(_v(0.05, 1.0, 0), _v(0.8, 0.85, 0.8)); m.ball(_v(0.05, 0.98, 0), 0.46); m.solid(_v(0, 0.35, 0), _v(1.25, 0.70, 0.95)); m.done(&"mixer", &"metal", 186.0, 60.0, 14.0, {act = &"dust", bits = [[&"mixer_drum", _t(0.05, 1.0, 0)], [&"bit_leg", _t(-0.4, 0.5, 0.4)], [&"bit_leg", _t(0.4, 0.5, -0.4)], [&"bit_wheel", _t(0.5, 0.3, 0.4)], [&"bit_panel", _t(-0.4, 0.6, 0)]]})
	m = _n(); m.mat(&"metal", K.MUSTARD).lathe(PackedVector2Array([Vector2(0.0, -0.44), Vector2(0.24, -0.44), Vector2(0.44, -0.14), Vector2(0.44, 0.10), Vector2(0.24, 0.48), Vector2(0.21, 0.48), Vector2(0.40, 0.08)]), 14, 0.0, TAU, 40.0).far(Vector3.ZERO, _v(0.8, 0.9, 0.8)); m.can(Vector3.ZERO, 0.42, 0.84); m.done(&"mixer_drum", &"metal", 62.0, 1e6, INF, {bounce = 0.2})
	# lamps on a tripod
	m = _n(); m.mat(&"metal", K.MUSTARD)
	for i in 3: var a := TAU * i / 3; m.bar(_v(0, 1.0, 0), _v(cos(a) * 0.55, 0.0, sin(a) * 0.55), 0.035)
	m.bar(_v(0, 0.95, 0), _v(0, 1.85, 0), 0.035).bar(_v(-0.45, 1.80, 0), _v(0.45, 1.80, 0), 0.035)
	for x in [-0.36, 0.36]: m.push(Transform3D(Basis(Vector3.RIGHT, 0.25), _v(x, 1.98, 0.05))); m.mat(&"metal", K.INK).box(Vector3.ZERO, _v(0.42, 0.30, 0.12), 0.02); m.mat(&"plaster", Color(1.0, 0.92, 0.74), 9.0).box(_v(0, 0, 0.062), _v(0.34, 0.22, 0.005), 0.0); m.pop()
	m.mat(&"plaster", Color(1.0, 0.92, 0.7), 1.0).far(_v(0, 1.98, 0.05), _v(1.1, 0.28, 0.12)); m.solid(_v(0, 0.55, 0), _v(0.5, 1.1, 0.5)).solid(_v(0, 1.95, 0.05), _v(1.14, 0.36, 0.2)); m.done(&"worklight", &"metal", 15.0, 8.0, 8.0, {act = &"spark", bits = [[&"bit_leg", _t(-0.2, 0.6, 0)], [&"bit_leg", _t(0.2, 0.6, 0)], [&"bit_leg", _t(0, 1.4, 0)], [&"bit_shard", _t(0.3, 1.9, 0)]]})
	# the little blue house at the end of the yard
	m = _n(); m.mat(&"plaster", K.TEAL * 2.2).lump(_v(0, 1.12, 0), _v(1.14, 2.16, 1.14), 0.04); m.mat(&"plaster", K.WHITE).box(_v(0, 2.28, 0), _v(1.22, 0.18, 1.22), 0.05).far(_v(0, 2.28, 0), _v(1.2, 0.18, 1.2)); m.mat(&"plaster", K.TEAL * 1.5).box(_v(0, 1.10, 0.575), _v(0.84, 1.90, 0.03), 0.0); m.mat(&"plaster", K.WHITE).box(_v(0, 1.62, 0.592), _v(0.30, 0.30, 0.006), 0.0); m.mat(&"metal", K.INK).box(_v(0.33, 1.05, 0.60), _v(0.05, 0.16, 0.03), 0.0)
	for y in [0.32, 0.40, 0.48]: m.box(_v(0, y, 0.592), _v(0.5, 0.03, 0.006), 0.0)
	m.done(&"loo", &"plaster", 104.0, 24.0, 9.0, {act = &"slosh", bits = [[&"bit_panel", _t(0, 1.0, 0.5)], [&"bit_panel", _t(-0.5, 1.4, 0, PI / 2)], [&"bit_panel", _t(0.5, 0.8, 0, PI / 2)], [&"bit_panel", _t(0, 2.2, 0)], [&"bit_enamel", _t(0, 0.5, 0)], [&"bit_paper", _t(0, 1.0, 0)]]})
	# a scaffold on wheels, two decks
	m = _n(); m.mat(&"steel", Color(1.3, 1.3, 1.3))
	for x in [-1.15, 1.15]:
		for z in [-0.55, 0.55]: m.bar(_v(x, 0.12, z), _v(x, 3.85, z), 0.055)
		for i in 8: m.bar(_v(x, 0.5 + i * 0.42, -0.55), _v(x, 0.5 + i * 0.42, 0.55), 0.035)
	for z in [-0.55, 0.55]: m.bar(_v(-1.15, 0.3, z), _v(1.15, 1.9, z), 0.035).bar(_v(1.15, 2.2, z), _v(-1.15, 3.2, z), 0.035).bar(_v(-1.15, 3.81, z), _v(1.15, 3.81, z), 0.045).bar(_v(-1.15, 3.45, z), _v(1.15, 3.45, z), 0.035)
	m.mat(&"wood", K.PINE).box(_v(0, 1.95, 0), _v(2.3, 0.05, 1.05), 0.0).box(_v(0, 3.0, 0), _v(2.3, 0.05, 1.05), 0.0).far(_v(0, 1.95, 0), _v(2.3, 0.07, 1.05)).far(_v(0, 3.0, 0), _v(2.3, 0.07, 1.05)); m.mat(&"steel", K.GREY).far(_v(-1.15, 1.95, 0), _v(0.06, 3.8, 0.7)).far(_v(1.15, 1.95, 0), _v(0.06, 3.8, 0.7)); m.mat(&"metal", K.INK)
	for x in [-1.15, 1.15]: for z in [-0.55, 0.55]: m.tube(_v(x - 0.03, 0.1, z), _v(x + 0.03, 0.1, z), 0.10, 0.10, 8)
	m.solid(_v(-1.15, 1.94, 0), _v(0.08, 3.88, 1.15)).solid(_v(1.15, 1.94, 0), _v(0.08, 3.88, 1.15)).solid(_v(0, 1.95, 0), _v(2.3, 0.07, 1.05)).solid(_v(0, 3.0, 0), _v(2.3, 0.07, 1.05)); m.done(&"scaffold", &"metal", 215.0, 34.0, 8.0, {grip = 0.35, bits = [[&"pole", _t(-1.1, 1.4, 0.5)], [&"pole", _t(1.1, 1.4, -0.5)], [&"pole", _t(-1.1, 3.0, -0.5)], [&"pole", _t(1.1, 3.0, 0.5)], [&"plank", _t(0, 1.95, 0.25)], [&"plank", _t(0, 1.95, -0.25)], [&"plank", _t(0, 3.4, 0.25)], [&"plank", _t(0, 3.4, -0.25)]]})
	m = _n(); m.mat(&"steel", Color(1.3, 1.3, 1.3)).tube(_v(0, -1.1, 0), _v(0, 1.1, 0), 0.032, 0.032, 7).can(Vector3.ZERO, 0.035, 2.2); m.far(Vector3.ZERO, _v(0.06, 2.2, 0.06)); m.done(&"pole", &"metal", 13.0, 1e6, INF, {bounce = 0.3, grip = 0.35})
	m = _n(); m.mat(&"wood", K.PINE).box(Vector3.ZERO, _v(2.4, 0.055, 0.30), 0.0).solid(Vector3.ZERO, _v(2.4, 0.06, 0.30)); m.far(Vector3.ZERO, _v(2.4, 0.06, 0.3)); m.done(&"plank", &"wood", 16.0, 30.0, 17.0, {bits = [[&"bit_board", _t(-0.7, 0, 0)], [&"bit_board", _t(0.7, 0, 0)]]})
	# a steel prop between floor and floor
	m = _n(); m.mat(&"metal", K.RED).tube(_v(0, 0.02, 0), _v(0, 2.2, 0), 0.05, 0.05, 8, false); m.mat(&"steel", Color(1.3, 1.3, 1.3)).tube(_v(0, 2.2, 0), _v(0, 4.0, 0), 0.035, 0.035, 8, false).box(_v(0, 0.01, 0), _v(0.26, 0.02, 0.26), 0.0).box(_v(0, 4.0, 0), _v(0.26, 0.02, 0.26), 0.0).box(_v(0, 2.18, 0), _v(0.13, 0.08, 0.13), 0.0); m.far(_v(0, 2.0, 0), _v(0.08, 4.0, 0.08)); m.can(_v(0, 2.0, 0), 0.05, 4.0); m.solid(_v(0, 0.01, 0), _v(0.26, 0.03, 0.26)); m.done(&"prop", &"metal", 24.0, 1e6, INF, {bounce = 0.25, grip = 0.5})
	# a wheelbarrow
	m = _n(); m.mat(&"metal", Color(0.08, 0.30, 0.14)); m.push(Transform3D(Basis(Vector3.BACK, 0.06), _v(0.05, 0.52, 0)))
	m.quad(_v(-0.46, 0.18, 0.33), _v(0.50, 0.18, 0.33), _v(0.32, -0.12, 0.20), _v(-0.30, -0.12, 0.20)).quad(_v(0.50, 0.18, -0.33), _v(-0.46, 0.18, -0.33), _v(-0.30, -0.12, -0.20), _v(0.32, -0.12, -0.20)).quad(_v(0.50, 0.18, 0.33), _v(0.50, 0.18, -0.33), _v(0.32, -0.12, -0.20), _v(0.32, -0.12, 0.20)).quad(_v(-0.46, 0.18, -0.33), _v(-0.46, 0.18, 0.33), _v(-0.30, -0.12, 0.20), _v(-0.30, -0.12, -0.20)); m.mat(&"dirt", Color(1.6, 1.5, 1.4)).box(_v(0.01, 0.05, 0), _v(0.72, 0.16, 0.46), 0.05); m.pop(); m.mat(&"metal", K.INK).tube(_v(0.62, 0.19, -0.05), _v(0.62, 0.19, 0.05), 0.19, 0.19, 12)
	for z in [-0.24, 0.24]: m.bar(_v(0.62, 0.19, z * 0.35), _v(-0.85, 0.62, z * 1.15), 0.035).bar(_v(-0.28, 0.42, z), _v(-0.36, 0.0, z), 0.035)
	m.mat(&"metal", Color(0.08, 0.30, 0.14)).far(_v(0.05, 0.52, 0), _v(0.85, 0.28, 0.55)); m.solid(_v(0.05, 0.52, 0), _v(0.94, 0.34, 0.64)).solid(_v(-0.33, 0.2, 0), _v(0.08, 0.40, 0.5)); m.can(_v(0.62, 0.19, 0), 0.19, 0.1, Basis(Vector3.RIGHT, PI / 2)); m.done(&"barrow", &"metal", 38.0, 26.0, 15.0, {act = &"dirt", bits = [[&"bit_panel", _t(0, 0.5, 0)], [&"bit_wheel", _t(0.6, 0.2, 0)], [&"bit_leg", _t(-0.5, 0.5, 0.2)], [&"bit_leg", _t(-0.5, 0.5, -0.2)]]})

static func materials() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 17
	# bags of cement on a pallet
	var m := _n(); _pallet(m)
	for i in 5: for j in 3: m.mat(&"plaster", Color(0.62, 0.58, 0.48) * r.randf_range(0.9, 1.1)).box(_v(-0.38 + (j * 0.38), 0.24 + i * 0.145, 0.0) + _v(r.randf_range(-0.02, 0.02), 0, r.randf_range(-0.03, 0.03)), _v(0.37, 0.14, 0.62) if i % 2 == 0 else _v(0.36, 0.14, 0.64), 0.04 if i == 4 else 0.0); m.mat(&"plaster", K.RED).box(_v(-0.38 + (j * 0.38), 0.24 + i * 0.145, 0.0), _v(0.2, 0.145, 0.655), 0.0)
	m.mat(&"plaster", Color(0.66, 0.55, 0.46)).far(_v(0, 0.52, 0), _v(1.15, 0.78, 0.64)); m.solid(_v(0, 0.47, 0), _v(1.18, 0.94, 0.80)); m.done(&"cement", &"concrete", 390.0, 24.0, 8.0, {act = &"dust", bits = [[&"cement_bag", _t(-0.35, 0.3, 0)], [&"cement_bag", _t(0.35, 0.3, 0)], [&"cement_bag", _t(0, 0.5, 0, 0.3)], [&"cement_bag", _t(-0.3, 0.7, 0)], [&"cement_bag", _t(0.3, 0.85, 0, 0.2)], [&"bit_board", _t(0, 0.1, 0.2)], [&"bit_board", _t(0, 0.1, -0.2)]]})
	m = _n(); m.mat(&"plaster", Color(0.62, 0.58, 0.48)).box(Vector3.ZERO, _v(0.40, 0.15, 0.64), 0.05).solid(Vector3.ZERO, _v(0.38, 0.14, 0.62)); m.mat(&"plaster", K.RED).box(Vector3.ZERO, _v(0.2, 0.155, 0.655), 0.0); m.far(Vector3.ZERO, _v(0.38, 0.14, 0.62)); m.done(&"cement_bag", &"concrete", 25.0, 4.0, 7.0, {act = &"dust", grip = 0.95})
	# blocks on a pallet
	m = _n(); _pallet(m)
	for i in 4: for j in 5: m.mat(&"concrete", K.WHITE * r.randf_range(1.1, 1.5)).box(_v(-0.46 + j * 0.23, 0.25 + i * 0.205, 0), _v(0.22, 0.195, 0.78), 0.012 if i == 3 else 0.0)
	m.mat(&"concrete", K.WHITE * 1.3).far(_v(0, 0.55, 0), _v(1.15, 0.82, 0.78)); m.solid(_v(0, 0.48, 0), _v(1.18, 0.96, 0.80)); m.done(&"blocks", &"concrete", 720.0, 38.0, 8.0, {act = &"dust", bits = [[&"block", _t(-0.45, 0.25, 0.2)], [&"block", _t(0.0, 0.25, -0.2)], [&"block", _t(0.45, 0.25, 0.2)], [&"block", _t(-0.3, 0.5, 0)], [&"block", _t(0.2, 0.5, 0.2)], [&"block", _t(0.4, 0.75, -0.1)], [&"block", _t(-0.1, 0.8, 0)], [&"block", _t(-0.4, 0.85, 0.1)], [&"bit_board", _t(0, 0.1, 0)]]})
	m = _n(); m.mat(&"concrete", K.WHITE * 1.3).lump(Vector3.ZERO, _v(0.44, 0.21, 0.22), 0.015); m.done(&"block", &"concrete", 24.0, 40.0, 20.0, {bits = [[&"bit_pot", _t(0, 0, 0)]]})
	# sheets of plasterboard
	m = _n()
	for i in 9: m.mat(&"plaster", (K.WHITE if i % 3 else Color(0.55, 0.62, 0.52)) * r.randf_range(0.92, 1.05)).box(_v(r.randf_range(-0.03, 0.03), 0.16 + i * 0.055, r.randf_range(-0.03, 0.03)), _v(2.5, 0.052, 1.25), 0.0)
	m.mat(&"wood", K.PINE)
	for x in [-0.9, 0.0, 0.9]: m.box(_v(x, 0.065, 0), _v(0.10, 0.13, 1.2), 0.0)
	m.mat(&"plaster", K.WHITE).far(_v(0, 0.38, 0), _v(2.5, 0.5, 1.25)); m.solid(_v(0, 0.32, 0), _v(2.52, 0.62, 1.27)); m.done(&"sheets", &"plaster", 300.0, 20.0, 7.0, {act = &"dust", bits = [[&"sheet", _t(0, 0.2, 0)], [&"sheet", _t(0.02, 0.35, 0)], [&"sheet", _t(0, 0.5, 0.02)], [&"sheet", _t(0, 0.65, 0)], [&"bit_leg", _t(0, 0.1, 0)]]})
	m = _n(); m.mat(&"plaster", K.WHITE).box(Vector3.ZERO, _v(2.4, 0.045, 1.2), 0.0).solid(Vector3.ZERO, _v(2.4, 0.05, 1.2)); m.far(Vector3.ZERO, _v(2.4, 0.05, 1.2)); m.done(&"sheet", &"plaster", 29.0, 5.0, 7.0, {act = &"dust", bits = [[&"bit_sheet", _t(-0.6, 0, 0.2)], [&"bit_sheet", _t(0.1, 0, -0.2, 0.5)], [&"bit_sheet", _t(0.8, 0, 0.1, 1.0)]]})
	m = _n(); m.mat(&"plaster", K.WHITE).plate(PackedVector2Array([Vector2(-0.4, -0.3), Vector2(0.35, -0.36), Vector2(0.44, 0.1), Vector2(0.1, 0.36), Vector2(-0.34, 0.24)]), -0.02, 0.02); m.solid(Vector3.ZERO, _v(0.7, 0.55, 0.05)); m.done(&"bit_sheet", &"plaster", 5.0, 1e6, INF, {is_bit = true})
	# a bundle of reinforcing steel, 4 m long
	m = _n(); m.mat(&"rust", Color(2.0, 2.0, 2.0))
	for i in 11: var a := TAU * i / 8.0; var q := 0.09 if i < 8 else 0.035; m.tube(_v(-2.0 + r.randf_range(-0.1, 0.1), 0.13 + sin(a) * q, cos(a) * q), _v(2.0 + r.randf_range(-0.1, 0.1), 0.13 + sin(a) * q, cos(a) * q), 0.03, 0.03, 5)
	m.mat(&"metal", K.INK)
	for x in [-1.2, 0.0, 1.2]: m.tube(_v(x - 0.02, 0.13, 0), _v(x + 0.02, 0.13, 0), 0.13, 0.13, 8)
	m.mat(&"rust", Color(2.0, 2.0, 2.0)).far(_v(0, 0.13, 0), _v(4.0, 0.22, 0.22)); m.solid(_v(0, 0.13, 0), _v(4.0, 0.25, 0.25)); m.done(&"rebar", &"metal", 340.0, 1e6, INF, {grip = 0.5})
	# a thousand liters of water in a cage
	m = _n(); m.mat(&"plaster", Color(0.62, 0.74, 0.78), 0.12).box(_v(0, 0.68, 0), _v(1.10, 0.98, 0.92), 0.08).far(_v(0, 0.68, 0), _v(1.1, 0.98, 0.92)); m.mat(&"plaster", Color(0.16, 0.40, 0.50), 0.15).box(_v(0, 0.56, 0), _v(1.106, 0.70, 0.926), 0.06); m.mat(&"steel", Color(1.3, 1.3, 1.3))
	for y in [0.30, 0.56, 0.82, 1.08]: for s in [-1.0, 1.0]: m.box(_v(0, y, s * 0.485), _v(1.18, 0.03, 0.03), 0.0).box(_v(s * 0.575, y, 0), _v(0.03, 0.03, 1.0), 0.0)
	for i in 5: for s in [-1.0, 1.0]: m.box(_v(-0.56 + i * 0.28, 0.68, s * 0.485), _v(0.03, 1.0, 0.03), 0.0)
	for i in 4: for s in [-1.0, 1.0]: m.box(_v(s * 0.575, 0.68, -0.46 + i * 0.307), _v(0.03, 1.0, 0.03), 0.0)
	m.mat(&"metal", K.INK).tube(_v(0, 1.16, 0), _v(0, 1.21, 0), 0.12, 0.12, 12).box(_v(0, 0.09, 0), _v(1.18, 0.14, 0.98), 0.0); m.solid(_v(0, 0.60, 0), _v(1.2, 1.2, 1.0)); m.done(&"tank", &"plaster", 980.0, 24.0, 9.0, {act = &"flood", reach = 6.0, bits = [[&"bit_panel", _t(-0.4, 0.6, 0.4)], [&"bit_panel", _t(0.4, 0.6, -0.4)], [&"bit_panel", _t(0, 1.1, 0)], [&"bit_leg", _t(-0.5, 0.7, 0.4)], [&"bit_leg", _t(0.5, 0.7, 0.4)], [&"bit_leg", _t(0.5, 0.7, -0.4)], [&"bit_board", _t(0, 0.1, 0)]]})
	# tins of paint
	m = _n()
	for i in 9: var c: Color = [K.ORANGE, K.WHITE, K.TEAL, K.RED, K.MUSTARD, K.WHITE, K.NAVY, K.CREAM, K.OLIVE][i]; var p := _v([-0.27, 0.0, 0.27, -0.14, 0.14, 0.0, -0.13, 0.15, 0.02][i], [0.0, 0.0, 0.0, 0.29, 0.29, 0.58, 0.0, 0.0, 0.29][i], [0.0, 0.02, -0.02, 0.0, 0.01, 0.0, 0.24, 0.25, 0.24][i]); m.mat(&"steel", Color(1.4, 1.4, 1.4)).tube(p, p + _v(0, 0.28, 0), 0.125, 0.125, 10); m.mat(&"plaster", c).tube(p + _v(0, 0.05, 0), p + _v(0, 0.23, 0), 0.128, 0.128, 10, false)
	m.mat(&"plaster", Color(0.6, 0.5, 0.42)).far(_v(0, 0.36, 0.08), _v(0.66, 0.7, 0.44)); m.solid(_v(0, 0.42, 0.08), _v(0.78, 0.84, 0.5)); m.done(&"paint", &"metal", 78.0, 9.0, 6.0, {act = &"paint", bits = [[&"tin", _t(-0.27, 0.14, 0)], [&"tin", _t(0, 0.14, 0)], [&"tin", _t(0.27, 0.14, 0)], [&"tin", _t(-0.14, 0.44, 0)], [&"tin", _t(0.14, 0.44, 0)], [&"tin", _t(0, 0.74, 0)]]})
	m = _n(); m.mat(&"steel", Color(1.4, 1.4, 1.4)).tube(_v(0, -0.14, 0), _v(0, 0.14, 0), 0.125, 0.125, 10); m.mat(&"plaster", Color(1, 1, 1)).tube(_v(0, -0.09, 0), _v(0, 0.09, 0), 0.128, 0.128, 10, false); m.can(Vector3.ZERO, 0.128, 0.28); m.done(&"tin", &"metal", 9.0, 5.0, 11.0, {act = &"paint", bounce = 0.25})
	# a heater that glows
	m = _n(); m.mat(&"metal", K.RED).tube(_v(-0.45, 0.45, 0), _v(0.45, 0.45, 0), 0.24, 0.24, 14, false).far(_v(0, 0.45, 0), _v(0.9, 0.46, 0.46)); m.mat(&"plaster", Color(1.0, 0.32, 0.06), 6.0).tube(_v(0.38, 0.45, 0), _v(0.40, 0.45, 0), 0.22, 0.22, 14); m.mat(&"metal", K.INK).tube(_v(-0.44, 0.45, 0), _v(-0.40, 0.45, 0), 0.22, 0.22, 12).box(_v(0, 0.13, 0), _v(0.8, 0.18, 0.36), 0.0).bar(_v(-0.3, 0.66, 0), _v(-0.3, 0.86, 0), 0.03).bar(_v(0.3, 0.66, 0), _v(0.3, 0.86, 0), 0.03).bar(_v(-0.3, 0.86, 0), _v(0.3, 0.86, 0), 0.03); m.can(_v(0, 0.45, 0), 0.25, 0.9, Basis(Vector3.BACK, PI / 2)); m.solid(_v(0, 0.12, 0), _v(0.8, 0.24, 0.4)); m.done(&"heater", &"metal", 34.0, 12.0, 11.0, {act = &"gas", reach = 4.0, bits = [[&"bit_panel", _t(0, 0.4, 0)], [&"bit_leg", _t(0, 0.8, 0)]]})

static func _pallet(m: InsideMaker) -> void:
	m.mat(&"wood", K.PINE)
	for i in 5: m.box(_v(0, 0.135, -0.36 + i * 0.18), _v(1.2, 0.025, 0.11), 0.0)
	for x in [-0.53, 0.0, 0.53]: m.box(_v(x, 0.06, 0), _v(0.10, 0.12, 0.8), 0.0)
