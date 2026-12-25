class_name InsideStation extends RefCounted
## Things of the Union Exchange: the station's hall, its shops, the parcels, the archive, the club.

const K := preload("res://city/inside/tints.gd")

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

static func make() -> void:
	hall(); luggage(); shops(); archive(); club()

# ---- the hall

static func hall() -> void:
	# a bench: oak on iron feet
	var m := _n(); m.mat(&"wood", K.OAK)
	for i in 4: m.box(_v(0, 0.46, -0.16 + i * 0.12), _v(2.6, 0.045, 0.10), 0.0)
	for i in 3: m.box(_v(0, 0.62 + i * 0.13, -0.27 - i * 0.03), _v(2.6, 0.10, 0.04), 0.0)
	m.far(_v(0, 0.44, 0.02), _v(2.6, 0.08, 0.5)).far(_v(0, 0.75, -0.3), _v(2.6, 0.38, 0.06)); m.mat(&"metal", Color(0.05, 0.10, 0.08))
	for x in [-1.1, 0.0, 1.1]: m.box(_v(x, 0.22, 0.18), _v(0.06, 0.44, 0.07), 0.0).box(_v(x, 0.42, 0.0), _v(0.07, 0.05, 0.5), 0.0).bar(_v(x, 0.0, -0.24), _v(x, 0.98, -0.36), 0.07)
	m.solid(_v(0, 0.24, 0), _v(2.6, 0.48, 0.5)).solid(_v(0, 0.74, -0.3), _v(2.6, 0.5, 0.1)); m.done(&"bench", &"wood", 92.0, 24.0, 12.0, {bits = [[&"bit_board", _t(-0.8, 0.5, 0)], [&"bit_board", _t(0.1, 0.5, 0.1)], [&"bit_board", _t(0.9, 0.5, 0)], [&"bit_board", _t(-0.4, 0.8, -0.3)], [&"bit_board", _t(0.5, 0.8, -0.3)], [&"bit_leg", _t(-1.1, 0.4, 0)], [&"bit_leg", _t(1.1, 0.4, 0)]]})
	# a ticket machine
	m = _n(); m.mat(&"metal", K.TEAL).lump(_v(0, 0.95, 0), _v(0.95, 1.9, 0.62), 0.04); m.mat(&"metal", K.INK).box(_v(0, 1.36, 0.312), _v(0.72, 0.52, 0.02), 0.0).box(_v(0.18, 0.84, 0.312), _v(0.34, 0.20, 0.02), 0.0).box(_v(0, 0.42, 0.312), _v(0.5, 0.18, 0.02), 0.0); m.mat(&"plaster", Color(0.95, 0.62, 0.25), 1.9).box(_v(0, 1.38, 0.323), _v(0.62, 0.40, 0.01), 0.0); m.mat(&"plaster", K.WHITE, 2.4)
	for i in 6: m.box(_v(-0.19 + (i % 3) * 0.19, 1.47 - (i / 3) * 0.17, 0.33), _v(0.15, 0.11, 0.004), 0.0)
	m.mat(&"plaster", Color(0.25, 1.0, 0.5), 3.0).box(_v(-0.24, 0.86, 0.322), _v(0.12, 0.03, 0.005), 0.0); m.mat(&"plaster", K.CREAM).box(_v(0, 1.78, 0.314), _v(0.8, 0.12, 0.01), 0.0)
	m.done(&"tickets", &"metal", 276.0, 55.0, 14.0, {act = &"spark", bits = [[&"bit_panel", _t(0, 1.4, 0.3)], [&"bit_panel", _t(0, 0.6, 0.3)], [&"bit_panel", _t(0.2, 1.0, -0.2)], [&"bit_shard", _t(0, 1.4, 0.35)], [&"bit_paper", _t(0, 0.8, 0.3)], [&"bit_paper", _t(0.1, 0.7, 0.3)]]})
	# the big clock that hangs over the platforms: 340 kilos
	m = _n(); m.mat(&"metal", Color(0.05, 0.10, 0.08)).bar(Vector3.ZERO, _v(0, -1.6, 0), 0.09).tube(_v(0, -2.55, -0.28), _v(0, -2.55, 0.28), 0.98, 0.98, 28, false)
	for s in [-1.0, 1.0]:
		m.mat(&"steel", K.MUSTARD).tube(_v(0, -2.55, s * 0.28), _v(0, -2.55, s * 0.31), 1.02, 1.02, 28); m.mat(&"plaster", Color(1.0, 0.93, 0.78), 1.1).tube(_v(0, -2.55, s * 0.30), _v(0, -2.55, s * 0.316), 0.90, 0.90, 28); m.mat(&"metal", K.INK)
		for k in 12: var a := TAU * k / 12; m.push(Transform3D(Basis(Vector3.BACK, a), _v(0, -2.55, s * 0.322))); m.box(_v(0, 0.76, 0), _v(0.05 if k % 3 else 0.09, 0.18, 0.006), 0.0); m.pop()
		m.push(Transform3D(Basis(Vector3.BACK, -s * 1.9), _v(0, -2.55, s * 0.330))); m.box(_v(0, 0.22, 0), _v(0.08, 0.60, 0.008), 0.0); m.pop(); m.push(Transform3D(Basis(Vector3.BACK, s * 0.7), _v(0, -2.55, s * 0.336))); m.box(_v(0, 0.33, 0), _v(0.05, 0.86, 0.008), 0.0); m.pop()
	m.mat(&"plaster", Color(0.9, 0.85, 0.72)).far(_v(0, -2.55, 0), _v(1.7, 1.7, 0.6)); m.can(_v(0, -2.55, 0), 1.0, 0.62, Basis(Vector3.RIGHT, PI / 2)); m.solid(_v(0, -0.8, 0), _v(0.12, 1.6, 0.12)); m.done(&"clock", &"metal", 340.0, 90.0, 15.0, {hold = InsideKind.CEILING, act = &"strings", bits = [[&"bit_panel", _t(0, -2.2, 0.3)], [&"bit_panel", _t(0.4, -2.6, 0.3)], [&"bit_shard", _t(-0.3, -2.5, 0.3)], [&"bit_shard", _t(0.3, -2.8, 0.3)], [&"bit_wheel", _t(0, -2.5, 0)], [&"bit_leg", _t(0, -1.4, 0)]]})
	# the board of departures
	m = _n(); m.mat(&"metal", K.INK).box(_v(0, -1.65, 0), _v(5.2, 1.7, 0.34), 0.03).far(_v(0, -1.65, 0), _v(5.2, 1.7, 0.34)); m.mat(&"steel", K.GREY).bar(_v(-1.9, 0, 0), _v(-1.9, -0.8, 0), 0.07).bar(_v(1.9, 0, 0), _v(1.9, -0.8, 0), 0.07); var r := RandomNumberGenerator.new(); r.seed = 8
	for s in [-1.0, 1.0]:
		m.push(Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3.ZERO)); m.mat(&"plaster", K.WHITE, 0.6); CityWords.write(m, "DEPARTURES", _v(-1.25, -0.98, 0.175), 0.16, 0.16, 0.0)
		for i in 6:
			var y := -1.24 - i * 0.18; m.mat(&"plaster", Color(1.0, 0.62, 0.14), 2.2); var x := -2.45
			for w: float in [0.42, 0.0, r.randf_range(0.9, 1.7), 0.0]:
				if w > 0.0:
					var e := x
					while e < x + w: var l := r.randf_range(0.10, 0.24); m.quad(_v(e, y + 0.045, 0.174), _v(minf(e + l, x + w), y + 0.045, 0.174), _v(minf(e + l, x + w), y - 0.045, 0.174), _v(e, y - 0.045, 0.174)); e += l + 0.035
				x += w + 0.20
			m.quad(_v(1.95, y + 0.045, 0.174), _v(2.2, y + 0.045, 0.174), _v(2.2, y - 0.045, 0.174), _v(1.95, y - 0.045, 0.174)); m.mat(&"plaster", Color(0.3, 1.0, 0.5) if i % 3 else Color(1.0, 0.2, 0.1), 2.6); m.quad(_v(2.3, y + 0.03, 0.174), _v(2.42, y + 0.03, 0.174), _v(2.42, y - 0.03, 0.174), _v(2.3, y - 0.03, 0.174))
		m.pop()
	m.solid(_v(0, -1.65, 0), _v(5.2, 1.7, 0.34)); m.done(&"departures", &"metal", 390.0, 70.0, 13.0, {hold = InsideKind.CEILING, act = &"arc", reach = 5.0, bits = [[&"bit_panel", _t(-2.0, -1.6, 0)], [&"bit_panel", _t(-1.0, -1.6, 0)], [&"bit_panel", _t(0, -1.6, 0)], [&"bit_panel", _t(1.0, -1.6, 0)], [&"bit_panel", _t(2.0, -1.6, 0)], [&"bit_shard", _t(-0.6, -1.5, 0.2)], [&"bit_shard", _t(0.7, -1.7, 0.2)]]})
	# signs over the platforms
	for n in 4:
		m = _n(); m.mat(&"metal", K.NAVY).box(_v(0, -0.95, 0), _v(2.6, 0.62, 0.16), 0.02).far(_v(0, -0.95, 0), _v(2.6, 0.62, 0.16)); m.mat(&"steel", K.GREY).bar(_v(-0.9, 0, 0), _v(-0.9, -0.64, 0), 0.04).bar(_v(0.9, 0, 0), _v(0.9, -0.64, 0), 0.04)
		for s in [0.0, PI]:
			m.push(Transform3D(Basis(Vector3.UP, s), Vector3.ZERO)); m.mat(&"plaster", Color(1.0, 0.80, 0.30), 1.4).box(_v(-0.95, -0.95, 0.083), _v(0.46, 0.46, 0.008), 0.0); m.mat(&"plaster", K.INK); CityWords.write(m, str(n + 1), _v(-0.95, -0.95, 0.09), 0.36, 0.2, 0.0); m.mat(&"plaster", K.WHITE, 1.2); CityWords.write(m, ["CITY", "NORTH", "HARBOR", "AIRPORT"][n], _v(0.28, -0.95, 0.083), 0.30, 0.17, 0.0, 0.78 if n == 3 else 1.0); m.pop()
		m.solid(_v(0, -0.95, 0), _v(2.6, 0.62, 0.16)); m.done(StringName("sign_%d" % (n + 1)), &"metal", 58.0, 22.0, 10.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_panel", _t(-0.8, -0.9, 0)], [&"bit_panel", _t(0, -0.9, 0)], [&"bit_panel", _t(0.8, -0.9, 0)]]})
	# lockers for luggage
	m = _n(); m.mat(&"metal", K.ORANGE).lump(_v(0, 1.0, 0), _v(1.8, 2.0, 0.7), 0.02); m.mat(&"metal", K.SOOT)
	for i in 4: m.box(_v(-0.9 + i * 0.6, 1.0, 0.352), _v(0.02, 1.96, 0.008), 0.0)
	for i in 5: m.box(_v(0, 0.03 + i * 0.485, 0.352), _v(1.8, 0.02, 0.008), 0.0)
	for i in 12: m.box(_v(-0.40 + (i % 3) * 0.6, 0.27 + (i / 3) * 0.485, 0.36), _v(0.05, 0.09, 0.02), 0.0)
	m.mat(&"plaster", K.WHITE)
	for i in 12: m.box(_v(-0.72 + (i % 3) * 0.6, 0.42 + (i / 3) * 0.485, 0.353), _v(0.10, 0.06, 0.004), 0.0)
	m.done(&"lockers", &"metal", 168.0, 50.0, 16.0, {bits = [[&"bit_panel", _t(-0.6, 0.5, 0.3)], [&"bit_panel", _t(0, 1.2, 0.3)], [&"bit_panel", _t(0.6, 0.8, 0.3)], [&"bit_panel", _t(0, 1.8, 0)], [&"suitcase", _t(-0.3, 0.6, 0)], [&"bit_cloth", _t(0.3, 1.2, 0)]]})
	# a letter box, a bin, a post with a belt
	m = _n(); m.mat(&"metal", K.RED).tube(_v(0, 0.08, 0), _v(0, 1.36, 0), 0.30, 0.30, 16, false).lathe(PackedVector2Array([Vector2(0.0, 1.33), Vector2(0.35, 1.33), Vector2(0.35, 1.38), Vector2(0.22, 1.50), Vector2(0.0, 1.56)]), 16).far(_v(0, 0.78, 0), _v(0.54, 1.5, 0.54)); m.mat(&"metal", K.INK).tube(_v(0, 0, 0), _v(0, 0.09, 0), 0.34, 0.34, 16).box(_v(0, 1.16, 0.29), _v(0.32, 0.05, 0.04), 0.0); m.mat(&"plaster", K.WHITE).box(_v(0, 0.92, 0.29), _v(0.2, 0.24, 0.03), 0.0)
	m.can(_v(0, 0.76, 0), 0.33, 1.52); m.done(&"postbox", &"metal", 188.0, 75.0, 18.0, {act = &"papers", bits = [[&"bit_panel", _t(0, 0.6, 0.2)], [&"bit_panel", _t(0, 1.1, -0.2)], [&"bit_paper", _t(0, 0.9, 0)], [&"bit_paper", _t(0.1, 1.0, 0)], [&"bit_paper", _t(-0.1, 1.1, 0)], [&"bit_paper", _t(0, 1.2, 0.1)]]})
	m = _n(); m.mat(&"metal", K.GREY).tube(_v(0, 0.02, 0), _v(0, 0.82, 0), 0.24, 0.29, 14, false).far(_v(0, 0.42, 0), _v(0.48, 0.84, 0.48)); m.mat(&"metal", K.INK).tube(_v(0, 0.78, 0), _v(0, 0.80, 0), 0.27, 0.27, 14).tube(_v(0, 0.82, 0), _v(0, 0.86, 0), 0.30, 0.30, 14, false); m.can(_v(0, 0.43, 0), 0.28, 0.86); m.done(&"bin", &"metal", 15.0, 12.0, 13.0, {act = &"papers", bounce = 0.15, bits = [[&"bit_panel", _t(0, 0.5, 0)], [&"bit_paper", _t(0, 0.5, 0)], [&"bit_tin", _t(0.1, 0.6, 0)], [&"bit_tin", _t(-0.1, 0.7, 0)]]})
	m = _n(); m.mat(&"steel", K.MUSTARD).tube(_v(0, 0, 0), _v(0, 0.05, 0), 0.19, 0.17, 14).tube(_v(0, 0.05, 0), _v(0, 0.98, 0), 0.03, 0.03, 8, false).tube(_v(0, 0.98, 0), _v(0, 1.05, 0), 0.05, 0.04, 10); m.mat(&"carpet", K.RED).box(_v(0.82, 0.90, 0), _v(1.6, 0.06, 0.012), 0.0); m.can(_v(0, 0.03, 0), 0.19, 0.06).can(_v(0, 0.52, 0), 0.05, 1.0); m.done(&"post", &"metal", 9.0, 8.0, 14.0, {bits = [[&"bit_leg", _t(0, 0.5, 0)]]})
	# a telephone box
	m = _n(); m.mat(&"metal", K.RED).box(_v(0, 0.08, 0), _v(0.98, 0.16, 0.98), 0.02).box(_v(0, 2.40, 0), _v(1.02, 0.34, 1.02), 0.05)
	for x in [-0.44, 0.44]: for z in [-0.44, 0.44]: m.box(_v(x, 1.2, z), _v(0.10, 2.1, 0.10), 0.0)
	for y in [0.55, 0.98, 1.41, 1.84]: for s in [-0.45, 0.45]: m.box(_v(s, y, 0), _v(0.03, 0.03, 0.8), 0.0).box(_v(0, y, s), _v(0.8, 0.03, 0.03), 0.0)
	m.far(_v(0, 1.28, 0), _v(0.96, 2.56, 0.96)); m.mat(&"plaster", Color(1.0, 0.92, 0.72), 1.6).box(_v(0, 2.42, 0.515), _v(0.74, 0.14, 0.01), 0.0).box(_v(0, 2.215, 0), _v(0.5, 0.03, 0.5), 0.0); m.mat(&"metal", K.INK).box(_v(0, 1.25, -0.36), _v(0.36, 0.62, 0.14), 0.0); m.glass(Color(0.55, 0.68, 0.68)).box(_v(-0.45, 1.2, 0), _v(0.01, 2.0, 0.8), 0.0).box(_v(0.45, 1.2, 0), _v(0.01, 2.0, 0.8), 0.0).box(_v(0, 1.2, -0.45), _v(0.8, 2.0, 0.01), 0.0)
	m.solid(_v(0, 1.28, 0), _v(1.0, 2.56, 1.0)); m.done(&"phonebox", &"metal", 330.0, 65.0, 14.0, {act = &"spark", bits = [[&"bit_panel", _t(0, 2.3, 0)], [&"bit_panel", _t(0, 1.2, -0.4)], [&"bit_leg", _t(-0.4, 1.2, 0.4)], [&"bit_leg", _t(0.4, 1.2, 0.4)], [&"bit_shard", _t(-0.4, 1.2, 0)], [&"bit_shard", _t(0.4, 1.4, 0)], [&"bit_shard", _t(0, 0.9, -0.4)]]})

# ---- luggage

static func luggage() -> void:
	for q in [[&"suitcase", Color(0.40, 0.17, 0.07), 0.62, 0.44, 0.22, 17.0], [&"suitcase_red", K.RED, 0.52, 0.70, 0.27, 21.0], [&"suitcase_blue", K.TEAL, 0.48, 0.62, 0.25, 18.0]]:
		var m := _n(); var w: float = q[2]; var h: float = q[3]; var d: float = q[4]; m.mat(&"plaster", q[1]).lump(_v(0, h / 2 + 0.03, 0), _v(w, h, d), 0.03); m.mat(&"metal", K.SOOT).box(_v(0, h + 0.07, 0), _v(0.2, 0.025, 0.03), 0.0).box(_v(-0.09, h + 0.045, 0), _v(0.02, 0.05, 0.03), 0.0).box(_v(0.09, h + 0.045, 0), _v(0.02, 0.05, 0.03), 0.0)
		for x in [-w * 0.28, w * 0.28]: m.mat(&"plaster", Color(0.10, 0.045, 0.02)).box(_v(x, h / 2 + 0.03, 0), _v(0.045, h + 0.012, d + 0.012), 0.0)
		m.done(q[0], &"wood", q[5], 8.0, 9.0, {bounce = 0.18, bits = [[&"bit_cloth", _t(0, 0.3, 0)], [&"bit_cloth", _t(0.05, 0.4, 0, 0.8)], [&"bit_cloth", _t(-0.05, 0.2, 0, 2.0)], [&"bit_panel", _t(0, 0.3, 0.1)]]})
	var m := _n(); m.mat(&"wood", K.WALNUT).lump(_v(0, 0.33, 0), _v(1.05, 0.64, 0.58), 0.02); m.mat(&"steel", K.MUSTARD)
	for x in [-0.5, 0.5]: m.box(_v(x, 0.33, 0), _v(0.06, 0.66, 0.60), 0.0)
	m.box(_v(0, 0.46, 0), _v(1.07, 0.03, 0.60), 0.0).box(_v(0, 0.42, 0.30), _v(0.12, 0.14, 0.03), 0.0); m.done(&"trunk", &"wood", 64.0, 22.0, 12.0, {top = 0.66, bits = [[&"bit_board", _t(0, 0.6, 0)], [&"bit_board", _t(0, 0.3, 0.2)], [&"bit_cloth", _t(0, 0.4, 0)], [&"bit_cloth", _t(0.2, 0.4, 0, 1.0)], [&"bit_cloth", _t(-0.2, 0.4, 0, 2.0)]]})
	# a porter's cart: brass hoop, red carpet, wheels
	m = _n(); m.mat(&"steel", K.MUSTARD)
	for z in [-0.3, 0.3]:
		m.bar(_v(-0.62, 0.22, z), _v(-0.62, 1.55, z), 0.04).bar(_v(0.62, 0.22, z), _v(0.62, 1.55, z), 0.04)
		for k in 6: var a := PI * k / 6; var c := PI * (k + 1) / 6; m.bar(_v(cos(a) * 0.62, 1.55 + sin(a) * 0.32, z), _v(cos(c) * 0.62, 1.55 + sin(c) * 0.32, z), 0.04)
	m.bar(_v(-0.4, 1.80, -0.3), _v(-0.4, 1.80, 0.3), 0.03).bar(_v(0.4, 1.80, -0.3), _v(0.4, 1.80, 0.3), 0.03); m.mat(&"carpet", K.RED).box(_v(0, 0.21, 0), _v(1.36, 0.08, 0.76), 0.02).far(_v(0, 0.21, 0), _v(1.36, 0.1, 0.76)); m.mat(&"metal", K.INK)
	for x in [-0.5, 0.5]: for z in [-0.28, 0.28]: m.tube(_v(x, 0.08, z - 0.02), _v(x, 0.08, z + 0.02), 0.08, 0.08, 10)
	m.solid(_v(0, 0.14, 0), _v(1.36, 0.22, 0.76)).solid(_v(-0.62, 0.95, 0), _v(0.05, 1.4, 0.64)).solid(_v(0.62, 0.95, 0), _v(0.05, 1.4, 0.64)); m.done(&"cart", &"metal", 41.0, 20.0, 15.0, {grip = 0.08, bits = [[&"bit_leg", _t(-0.6, 0.8, 0)], [&"bit_leg", _t(0.6, 0.8, 0)], [&"bit_panel", _t(0, 0.2, 0)]]})
	# a cage on wheels, full of parcels
	m = _n(); m.mat(&"steel", K.GREY).box(_v(0, 0.17, 0), _v(1.15, 0.05, 0.80), 0.0)
	for x in [-0.56, 0.56]:
		for z in [-0.38, 0.38]: m.box(_v(x, 1.0, z), _v(0.04, 1.65, 0.04), 0.0)
		for y in [0.55, 0.95, 1.35, 1.80]: m.box(_v(x, y, 0), _v(0.02, 0.02, 0.76), 0.0)
	for y in [0.35, 0.65, 0.95, 1.25, 1.55, 1.80]: m.box(_v(0, y, -0.38), _v(1.12, 0.02, 0.02), 0.0)
	for x in [-0.28, 0.0, 0.28]: m.box(_v(x, 1.0, -0.38), _v(0.02, 1.62, 0.02), 0.0)
	m.mat(&"metal", K.INK)
	for x in [-0.48, 0.48]: for z in [-0.3, 0.3]: m.tube(_v(x, 0.07, z - 0.02), _v(x, 0.07, z + 0.02), 0.07, 0.07, 8)
	var r := RandomNumberGenerator.new(); r.seed = 14
	for q in [[-0.26, 0.36, 0.52, 0.34], [0.28, 0.32, 0.50, 0.26], [-0.22, 0.70, 0.56, 0.32], [0.32, 0.62, 0.42, 0.32], [0.0, 1.02, 0.70, 0.30], [-0.3, 1.32, 0.40, 0.28], [0.22, 1.30, 0.46, 0.24]]: m.mat(&"plaster", Color(0.62, 0.45, 0.28) * r.randf_range(0.8, 1.15)).box(_v(q[0], q[1], r.randf_range(-0.03, 0.03)), _v(q[2], q[3], 0.62), 0.0); m.mat(&"plaster", K.WHITE).box(_v(q[0] + 0.08, q[1] + 0.03, 0.345), _v(0.14, 0.09, 0.004), 0.0)
	m.mat(&"plaster", Color(0.55, 0.42, 0.28)).far(_v(0, 0.85, 0), _v(1.12, 1.4, 0.72)); m.solid(_v(0, 0.92, 0), _v(1.15, 1.8, 0.80)); m.done(&"cage", &"metal", 148.0, 30.0, 13.0, {grip = 0.10, bits = [[&"box", _t(-0.2, 0.4, 0)], [&"box", _t(0.25, 0.7, 0, 0.3)], [&"box", _t(-0.1, 1.05, 0, 0.1)], [&"box", _t(0.1, 1.4, 0, -0.2)], [&"bit_leg", _t(-0.5, 1.0, 0.3)], [&"bit_leg", _t(0.5, 1.0, -0.3)]]})
	m = _n(); m.mat(&"carpet", Color(0.42, 0.37, 0.26)).lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.34, 0.14), Vector2(0.33, 0.42), Vector2(0.18, 0.66), Vector2(0.10, 0.72), Vector2(0.17, 0.82), Vector2(0.0, 0.80)]), 12, 0.0, TAU, 60.0).far(_v(0, 0.34, 0), _v(0.56, 0.66, 0.56)); m.can(_v(0, 0.36, 0), 0.31, 0.72); m.done(&"sack", &"wood", 26.0, 12.0, 12.0, {act = &"papers", bounce = 0.05, grip = 0.9, bits = [[&"bit_paper", _t(0, 0.3, 0)], [&"bit_paper", _t(0.1, 0.4, 0)], [&"bit_paper", _t(-0.1, 0.5, 0)], [&"bit_cloth", _t(0, 0.2, 0)]]})
	# the sorting belt: rollers on a frame
	m = _n(); m.mat(&"metal", K.TEAL).box(_v(0, 0.80, 0.42), _v(3.4, 0.14, 0.05), 0.0).box(_v(0, 0.80, -0.42), _v(3.4, 0.14, 0.05), 0.0).far(_v(0, 0.80, 0), _v(3.4, 0.16, 0.9))
	for x in [-1.5, 0.0, 1.5]: m.box(_v(x, 0.38, 0.40), _v(0.07, 0.76, 0.07), 0.0).box(_v(x, 0.38, -0.40), _v(0.07, 0.76, 0.07), 0.0).box(_v(x, 0.25, 0), _v(0.05, 0.05, 0.8), 0.0)
	m.mat(&"steel", Color(1.3, 1.3, 1.3))
	for i in 17: m.tube(_v(-1.6 + i * 0.2, 0.83, -0.40), _v(-1.6 + i * 0.2, 0.83, 0.40), 0.055, 0.055, 6, false)
	m.solid(_v(0, 0.80, 0), _v(3.4, 0.18, 0.9))
	for x in [-1.5, 1.5]: m.solid(_v(x, 0.36, 0), _v(0.1, 0.72, 0.86))
	m.done(&"rollers", &"metal", 190.0, 40.0, 13.0, {top = 0.89, bits = [[&"bit_leg", _t(-1.5, 0.4, 0)], [&"bit_leg", _t(1.5, 0.4, 0)], [&"bit_panel", _t(-1.0, 0.8, 0)], [&"bit_panel", _t(0, 0.8, 0)], [&"bit_panel", _t(1.0, 0.8, 0)]]})

# ---- shops under the arches

static func shops() -> void:
	# a stall with a striped roof and papers
	var m := _n(); m.mat(&"wood", K.TEAL * 3.0).lump(_v(0, 0.50, 0.55), _v(2.8, 1.0, 0.5), 0.01).lump(_v(0, 1.25, -0.7), _v(2.8, 2.5, 0.08), 0.0)
	for x in [-1.36, 1.36]: m.box(_v(x, 1.3, 0.70), _v(0.08, 2.6, 0.08), 0.0)
	for i in 7: m.mat(&"plaster", K.RED if i % 2 == 0 else K.CREAM); m.push(Transform3D(Basis(Vector3.RIGHT, 0.24), _v(-1.29 + i * 0.43, 2.62, 0.20))); m.box(Vector3.ZERO, _v(0.43, 0.04, 2.2), 0.0); m.pop()
	m.mat(&"plaster", Color(0.9, 0.42, 0.34)).far(_v(0, 2.62, 0.2), _v(3.0, 0.1, 2.1), Basis(Vector3.RIGHT, 0.24)); var r := RandomNumberGenerator.new(); r.seed = 4; var tone := [K.RED, K.CREAM, K.NAVY, K.MUSTARD, K.TEAL, K.ROSE, K.WHITE, K.ORANGE]
	for i in 24: m.mat(&"plaster", tone[r.randi() % 8]).box(_v(-1.2 + (i % 8) * 0.34, 1.35 + (i / 8) * 0.40, -0.64), _v(0.26, 0.33, 0.02), 0.0)
	for i in 8: m.mat(&"plaster", tone[(i * 3) % 8]).box(_v(-1.2 + i * 0.34, 1.03, 0.55), _v(0.26, 0.06, 0.34), 0.0)
	m.mat(&"plaster", Color(1.0, 0.84, 0.55), 3.0).box(_v(0, 2.36, -0.2), _v(1.6, 0.04, 0.14), 0.0); m.solid(_v(0, 2.62, 0.2), _v(3.0, 0.08, 2.1), Basis(Vector3.RIGHT, 0.24))
	m.done(&"newsstand", &"wood", 410.0, 40.0, 11.0, {act = &"papers", bits = [[&"bit_board", _t(-1.0, 0.7, 0.5)], [&"bit_board", _t(0, 0.7, 0.5)], [&"bit_board", _t(1.0, 0.7, 0.5)], [&"bit_board", _t(-0.8, 2.6, 0.2, 1.57)], [&"bit_board", _t(0.8, 2.6, 0.2, 1.57)], [&"bit_leg", _t(-1.3, 1.5, 0.7)], [&"bit_leg", _t(1.3, 1.5, 0.7)], [&"bit_paper", _t(-0.6, 1.1, 0.5)], [&"bit_paper", _t(0, 1.1, 0.5)], [&"bit_paper", _t(0.6, 1.1, 0.5)], [&"bit_paper", _t(-0.3, 1.6, -0.5)], [&"bit_paper", _t(0.4, 1.8, -0.5)]]})
	# a cafe counter with cakes under glass
	m = _n(); m.mat(&"wood", K.WALNUT).lump(_v(0, 0.50, 0), _v(3.2, 1.0, 0.7), 0.01); m.mat(&"stone", K.WHITE).box(_v(0, 1.02, 0), _v(3.3, 0.05, 0.8), 0.01); m.mat(&"steel", K.MUSTARD).box(_v(0, 0.14, 0.37), _v(3.2, 0.04, 0.04), 0.0); m.mat(&"plaster", Color(1.0, 0.82, 0.50), 2.0).box(_v(-0.7, 1.40, -0.1), _v(1.5, 0.02, 0.06), 0.0)
	for i in 5: m.mat(&"plaster", [K.ROSE, Color(0.35, 0.16, 0.06), K.CREAM, K.MUSTARD, K.RED][i]).tube(_v(-1.25 + i * 0.28, 1.05, 0.02), _v(-1.25 + i * 0.28, 1.15, 0.02), 0.11, 0.11, 10)
	m.mat(&"steel", Color(1.5, 1.5, 1.5)).box(_v(0.95, 1.27, -0.05), _v(0.78, 0.44, 0.44), 0.03).box(_v(0.95, 1.52, -0.05), _v(0.7, 0.05, 0.38), 0.0); m.mat(&"metal", K.RED).box(_v(0.95, 1.30, 0.18), _v(0.7, 0.14, 0.02), 0.0); m.glass(Color(0.6, 0.72, 0.72)).box(_v(-0.7, 1.23, 0.12), _v(1.6, 0.36, 0.5), 0.0)
	m.solid(_v(0, 1.25, 0), _v(3.0, 0.5, 0.5)); m.done(&"cafe", &"wood", 330.0, 38.0, 11.0, {act = &"steam", reach = 3.5, bits = [[&"bit_board", _t(-1.0, 0.6, 0.3)], [&"bit_board", _t(0, 0.6, 0.3)], [&"bit_board", _t(1.0, 0.6, 0.3)], [&"bit_shard", _t(-1.0, 1.3, 0.2)], [&"bit_shard", _t(-0.4, 1.3, 0.2)], [&"bit_plate", _t(-0.6, 1.1, 0)], [&"bit_plate", _t(-0.2, 1.1, 0)], [&"bit_plate", _t(0.2, 1.1, 0)], [&"machine", _t(0.95, 1.05, 0)]]})
	m = _n(); m.mat(&"steel", Color(1.5, 1.5, 1.5)).lump(_v(0, 0.24, 0), _v(0.78, 0.46, 0.44), 0.03); m.mat(&"metal", K.RED).box(_v(0, 0.26, 0.23), _v(0.7, 0.14, 0.02), 0.0); m.done(&"machine", &"metal", 38.0, 1e6, INF, {})
	m = _n(); m.mat(&"steel", K.GREY).tube(_v(0, 0, 0), _v(0, 0.03, 0), 0.2, 0.18, 12).tube(_v(0, 0.03, 0), _v(0, 0.72, 0), 0.03, 0.03, 6, false); m.mat(&"carpet", Color(1, 1, 1)).tube(_v(0, 0.72, 0), _v(0, 0.80, 0), 0.19, 0.19, 14).far(_v(0, 0.76, 0), _v(0.34, 0.08, 0.34)); m.can(_v(0, 0.02, 0), 0.2, 0.05).can(_v(0, 0.40, 0), 0.05, 0.7).can(_v(0, 0.76, 0), 0.19, 0.1); m.done(&"stool", &"metal", 8.0, 8.0, 13.0, {bits = [[&"bit_leg", _t(0, 0.4, 0)], [&"bit_cushion", _t(0, 0.7, 0)]]})
	# a rack of flowers
	m = _n(); m.mat(&"wood", K.PINE); r.seed = 9
	for i in 3: m.box(_v(0, 0.22 + i * 0.32, 0.35 - i * 0.33), _v(1.9, 0.05, 0.36), 0.0)
	for x in [-0.9, 0.9]: m.bar(_v(x, 0, 0.48), _v(x, 0.92, -0.42), 0.06).bar(_v(x, 0, -0.42), _v(x, 0.95, -0.42), 0.06)
	for i in 15:
		var c := _v(-0.76 + (i % 5) * 0.38, 0.25 + (i / 5) * 0.32, 0.35 - (i / 5) * 0.33); m.mat(&"metal", K.GREY).tube(c, c + _v(0, 0.22, 0), 0.10, 0.13, 7, false); var f: Color = [K.RED, K.MUSTARD, K.WHITE, K.ROSE, K.ORANGE, Color(0.35, 0.12, 0.55)][r.randi() % 6]
		for k in 4: var o := c + _v(r.randf_range(-0.12, 0.12), r.randf_range(0.30, 0.46), r.randf_range(-0.1, 0.1)); m.push(Transform3D(Basis.from_euler(_v(r.randf(), r.randf() * 3.0, 0.6)), o)); m.mat(&"plaster", f * r.randf_range(0.8, 1.2)).box(Vector3.ZERO, Vector3.ONE * 0.12, 0.0); m.pop()
		m.mat(&"plaster", Color(0.10, 0.23, 0.075)).box(c + _v(0, 0.26, 0), _v(0.2, 0.12, 0.2), 0.0)
	m.mat(&"plaster", Color(0.7, 0.32, 0.22)).far(_v(0, 0.55, 0), _v(1.8, 0.9, 0.9)); m.solid(_v(0, 0.52, 0), _v(1.9, 1.04, 0.95)); m.done(&"flowers", &"wood", 58.0, 9.0, 8.0, {act = &"dirt", bits = [[&"bit_board", _t(-0.4, 0.5, 0)], [&"bit_board", _t(0.4, 0.8, 0)], [&"bit_pot", _t(-0.6, 0.6, 0.2)], [&"bit_pot", _t(0, 0.8, 0)], [&"bit_pot", _t(0.6, 0.5, 0.2)]]})

## The back of a file on a shelf: only what can be seen of it, its spine and its top.
static func _file(m: InsideMaker, foot: Vector3, w: float, h: float, side: float) -> void:
	var a := w / 2 * side; var p := foot; var up := Vector3(0, h, 0); var x := Vector3(a, 0, 0); var in_ := Vector3(0, 0, -0.24 * side)
	m.quad(p - x + up, p + x + up, p + x, p - x).quad(p - x + up + in_, p + x + up + in_, p + x + up, p - x + up)

# ---- the archive

static func archive() -> void:
	# a wall of files, 3.3 m high: it falls like a domino
	var m := _n(); m.mat(&"wood", K.WALNUT)
	for x in [-1.3, 0.0, 1.3]: m.box(_v(x, 1.65, 0), _v(0.07, 3.3, 0.62), 0.0)
	for i in 7: m.box(_v(0, 0.08 + i * 0.52, 0), _v(2.6, 0.04, 0.60), 0.0)
	var r := RandomNumberGenerator.new(); r.seed = 31; var tone := [Color(0.42, 0.26, 0.14), Color(0.30, 0.17, 0.09), K.CREAM * 0.8, Color(0.36, 0.09, 0.05), Color(0.12, 0.17, 0.13), Color(0.55, 0.42, 0.26)]
	for i in 6:
		for s in [-1.0, 1.0]:
			var x := -1.24
			while x < 1.12:
				if absf(x) < 0.05: x = 0.05
				var w := r.randf_range(0.20, 0.44); m.mat(&"plaster", tone[r.randi() % 6]); _file(m, _v(x + w / 2, 0.10 + i * 0.52, s * 0.28), w - 0.015, r.randf_range(0.30, 0.42), s); x += w + (0.2 if r.randf() < 0.10 else 0.0)
				if x > -0.25 and x < 0.05: x = 0.05
	m.mat(&"plaster", Color(0.30, 0.18, 0.10)).far(_v(0, 1.65, 0), _v(2.64, 3.28, 0.58)); m.solid(_v(0, 1.65, 0), _v(2.66, 3.3, 0.62)); m.done(&"stack", &"wood", 345.0, 46.0, 10.0, {act = &"papers", bits = [[&"bit_board", _t(-0.9, 0.6, 0)], [&"bit_board", _t(0.9, 1.2, 0)], [&"bit_board", _t(-0.9, 2.0, 0)], [&"bit_board", _t(0.9, 2.6, 0)], [&"bit_book", _t(-0.6, 1.0, 0.2)], [&"bit_book", _t(0.0, 1.6, 0.2, 0.5)], [&"bit_book", _t(0.6, 2.2, 0.2, 1.0)], [&"bit_book", _t(0.2, 2.8, 0.2, 1.5)], [&"box", _t(-0.5, 2.4, 0)], [&"box", _t(0.5, 0.8, 0)]]})
	# drawers and drawers of cards
	m = _n(); m.mat(&"wood", Color(0.85, 0.68, 0.52)).lump(_v(0, 0.78, 0), _v(1.5, 1.56, 0.55), 0.02); m.mat(&"steel", K.MUSTARD)
	for i in 5: for j in 6: m.box(_v(-0.6 + i * 0.3, 0.28 + j * 0.235, 0.285), _v(0.09, 0.05, 0.02), 0.0)
	m.mat(&"wood", K.WALNUT * 0.5)
	for i in 6: m.box(_v(-0.75 + i * 0.3, 0.86, 0.277), _v(0.012, 1.4, 0.005), 0.0)
	for j in 7: m.box(_v(0, 0.16 + j * 0.235, 0.277), _v(1.5, 0.012, 0.005), 0.0)
	m.done(&"cards", &"wood", 132.0, 30.0, 11.0, {act = &"papers", top = 1.56, bits = [[&"bit_board", _t(-0.4, 0.5, 0.2)], [&"bit_board", _t(0.4, 0.9, 0.2)], [&"bit_board", _t(0, 1.4, 0)], [&"bit_paper", _t(-0.3, 1.0, 0.2)], [&"bit_paper", _t(0.3, 0.7, 0.2)], [&"bit_paper", _t(0, 1.2, 0.2)]]})
	# a reading table with green lamps
	m = _n(); m.mat(&"wood", Color(0.75, 0.52, 0.38)).box(_v(0, 0.77, 0), _v(2.8, 0.07, 1.2), 0.02).legs(2.6, 1.0, 0.74, 0.10).far(_v(0, 0.75, 0), _v(2.8, 0.12, 1.2)); m.mat(&"plaster", Color(0.06, 0.16, 0.10)).box(_v(0, 0.808, 0), _v(2.5, 0.006, 0.95), 0.0)
	for x in [-0.8, 0.8]: m.mat(&"steel", K.MUSTARD).tube(_v(x, 0.81, 0), _v(x, 0.84, 0), 0.12, 0.10, 10).bar(_v(x, 0.82, 0), _v(x, 1.18, 0), 0.025); m.mat(&"plaster", Color(0.08, 0.55, 0.22), 1.6).tube(_v(x - 0.19, 1.19, 0), _v(x + 0.19, 1.19, 0), 0.085, 0.085, 10); m.mat(&"plaster", Color(1.0, 0.86, 0.55), 5.0).box(_v(x, 1.10, 0), _v(0.30, 0.012, 0.08), 0.0)
	m.mat(&"plaster", K.CREAM).box(_v(-0.2, 0.825, 0.25), _v(0.44, 0.025, 0.30), 0.0).box(_v(0.9, 0.825, -0.3), _v(0.44, 0.025, 0.30), 0.0); m.solid(_v(0, 0.76, 0), _v(2.8, 0.1, 1.2)).solid(_v(-0.8, 1.02, 0), _v(0.3, 0.42, 0.16)).solid(_v(0.8, 1.02, 0), _v(0.3, 0.42, 0.16))
	for x in [-1.25, 1.25]: m.solid(_v(x, 0.36, 0), _v(0.12, 0.7, 1.0))
	m.done(&"reading", &"wood", 96.0, 24.0, 10.0, {bits = [[&"bit_board", _t(-0.8, 0.8, 0.3)], [&"bit_board", _t(0.8, 0.8, -0.3)], [&"bit_board", _t(0, 0.8, 0)], [&"bit_leg", _t(-1.2, 0.4, 0.4)], [&"bit_leg", _t(1.2, 0.4, -0.4)], [&"bit_book", _t(0, 0.9, 0.2)], [&"bit_book", _t(0.5, 0.9, -0.2)]]})
	# a globe as high as a man
	m = _n(); m.mat(&"wood", K.WALNUT).tube(_v(0, 0, 0), _v(0, 0.10, 0), 0.44, 0.40, 14).tube(_v(0, 0.10, 0), _v(0, 0.42, 0), 0.08, 0.05, 8, false); var line := PackedVector2Array()
	for i in 13: var a := -PI / 2 + PI * i / 12; line.append(Vector2(cos(a) * 0.62, 1.10 + sin(a) * 0.62))
	m.mat(&"plaster", Color(0.16, 0.34, 0.40)).lathe(line, 20, 0.0, TAU, 80.0).far(_v(0, 1.10, 0), _v(1.0, 1.0, 1.0)); r.seed = 2; m.mat(&"plaster", Color(0.62, 0.48, 0.24))
	for i in 16: var d := _v(r.randf_range(-1, 1), r.randf_range(-0.7, 0.9), r.randf_range(-1, 1)).normalized(); var x := d.cross(Vector3.UP).normalized(); m.push(Transform3D(Basis(x, d, x.cross(d)), _v(0, 1.10, 0) + d * 0.605)); m.box(Vector3.ZERO, _v(r.randf_range(0.18, 0.36), 0.04, r.randf_range(0.14, 0.32)), 0.015); m.pop()
	m.mat(&"steel", K.MUSTARD)
	for k in 16: var a := TAU * k / 16; var c := TAU * (k + 1) / 16; m.bar(_v(cos(a) * 0.70, 1.10 + sin(a) * 0.70, 0), _v(cos(c) * 0.70, 1.10 + sin(c) * 0.70, 0), 0.035)
	m.ball(_v(0, 1.10, 0), 0.64); m.can(_v(0, 0.10, 0), 0.42, 0.2); m.done(&"globe", &"wood", 74.0, 28.0, 13.0, {bounce = 0.35, bits = [[&"globe_ball", _t(0, 1.1, 0)], [&"bit_leg", _t(0, 0.3, 0)]]})
	m = _n(); m.xf = Transform3D(Basis.IDENTITY, _v(0, -1.10, 0)); m.mat(&"plaster", Color(0.16, 0.34, 0.40)).lathe(line, 18, 0.0, TAU, 80.0).far(_v(0, 1.10, 0), _v(1.0, 1.0, 1.0)); m.ball(_v(0, 1.10, 0), 0.62); m.done(&"globe_ball", &"wood", 48.0, 1e6, INF, {bounce = 0.6, grip = 0.5})
	# a stone head on a pillar
	m = _n(); m.mat(&"stone", K.WHITE).lump(_v(0, 0.08, 0), _v(0.56, 0.16, 0.56), 0.02).box(_v(0, 0.60, 0), _v(0.40, 0.90, 0.40), 0.02).box(_v(0, 1.09, 0), _v(0.52, 0.09, 0.52), 0.02); m.mat(&"stone", Color(1.5, 1.45, 1.35)).box(_v(0, 1.24, 0), _v(0.40, 0.20, 0.24), 0.05).tube(_v(0, 1.30, 0.0), _v(0, 1.46, 0.01), 0.08, 0.07, 8, false).lathe(PackedVector2Array([Vector2(0.0, 1.41), Vector2(0.06, 1.42), Vector2(0.12, 1.53), Vector2(0.135, 1.67), Vector2(0.09, 1.77), Vector2(0.0, 1.80)]), 12, 0.0, TAU, 80.0).box(_v(0, 1.60, 0.13), _v(0.035, 0.09, 0.05), 0.0)
	m.solid(_v(0, 0.62, 0), _v(0.44, 1.0, 0.44)).solid(_v(0, 1.46, 0), _v(0.34, 0.66, 0.26)); m.far(_v(0, 0.62, 0), _v(0.44, 1.0, 0.44)).far(_v(0, 1.46, 0), _v(0.28, 0.66, 0.24)); m.done(&"bust", &"concrete", 205.0, 34.0, 8.5, {bits = [[&"stone_block", _t(0, 0.6, 0, 0.2)], [&"bust_head", _t(0, 1.5, 0)], [&"bit_pot", _t(0.1, 1.1, 0)]]})
	m = _n(); m.mat(&"stone", Color(1.5, 1.45, 1.35)).box(_v(0, -0.26, 0), _v(0.40, 0.20, 0.24), 0.05).tube(_v(0, -0.20, 0.0), _v(0, -0.04, 0.01), 0.08, 0.07, 8, false).lathe(PackedVector2Array([Vector2(0.0, -0.09), Vector2(0.06, -0.08), Vector2(0.12, 0.03), Vector2(0.135, 0.17), Vector2(0.09, 0.27), Vector2(0.0, 0.30)]), 12, 0.0, TAU, 80.0).box(_v(0, 0.10, 0.13), _v(0.035, 0.09, 0.05), 0.0); m.solid(_v(0, 0.0, 0), _v(0.3, 0.62, 0.25)); m.done(&"bust_head", &"concrete", 46.0, 1e6, INF, {})

# ---- the club under the roof

static func club() -> void:
	# billiards: slate under the cloth, 480 kilos
	var m := _n(); m.mat(&"wood", K.WALNUT * 1.2)
	for s in [-1.0, 1.0]: m.box(_v(0, 0.84, s * 0.72), _v(2.9, 0.16, 0.16), 0.02).box(_v(s * 1.40, 0.84, 0), _v(0.16, 0.16, 1.50), 0.02)
	for x in [-1.15, 1.15]: for z in [-0.55, 0.55]: m.tube(_v(x, 0, z), _v(x, 0.70, z), 0.07, 0.13, 8, false)
	m.box(_v(0, 0.70, 0), _v(2.7, 0.18, 1.4), 0.0).far(_v(0, 0.74, 0), _v(2.95, 0.3, 1.58)); m.mat(&"carpet", Color(0.06, 0.42, 0.24)).box(_v(0, 0.80, 0), _v(2.66, 0.06, 1.30), 0.0).far(_v(0, 0.86, 0), _v(2.6, 0.08, 1.3)); m.mat(&"metal", K.INK)
	for x in [-1.31, 0.0, 1.31]: for z in [-0.63, 0.63]: m.tube(_v(x, 0.832, z), _v(x, 0.836, z), 0.075, 0.075, 8)
	var r := RandomNumberGenerator.new(); r.seed = 6
	for i in 11: m.mat(&"plaster", [K.RED, K.MUSTARD, K.WHITE, K.NAVY, K.ORANGE, K.TEAL, K.INK][i % 7]).box(_v(r.randf_range(-1.1, 1.1), 0.862, r.randf_range(-0.5, 0.5)), Vector3.ONE * 0.062, 0.02)
	m.solid(_v(0, 0.77, 0), _v(2.96, 0.32, 1.6))
	for x in [-1.15, 1.15]: m.solid(_v(x, 0.32, 0), _v(0.2, 0.64, 1.2))
	m.done(&"billiards", &"wood", 480.0, 75.0, 12.0, {act = &"balls", bits = [[&"bit_board", _t(-1.0, 0.8, 0.5)], [&"bit_board", _t(1.0, 0.8, -0.5)], [&"slate", _t(-0.7, 0.8, 0)], [&"slate", _t(0.7, 0.8, 0)], [&"bit_leg", _t(-1.1, 0.4, 0.5)], [&"bit_leg", _t(1.1, 0.4, -0.5)]]})
	m = _n(); m.mat(&"stone", K.GREY).box(Vector3.ZERO, _v(1.3, 0.06, 1.25), 0.0).solid(Vector3.ZERO, _v(1.3, 0.08, 1.25)); m.mat(&"carpet", Color(0.06, 0.42, 0.24)).box(_v(0, 0.035, 0), _v(1.28, 0.015, 1.23), 0.0); m.far(Vector3.ZERO, _v(1.3, 0.08, 1.25)); m.done(&"slate", &"concrete", 150.0, 30.0, 9.0, {bits = [[&"bit_pot", _t(-0.4, 0, 0.3)], [&"bit_pot", _t(0.4, 0, 0.2)], [&"bit_pot", _t(0, 0, -0.4)]]})
	m = _n(); m.mat(&"plaster", Color(1, 1, 1)).lathe(PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.035, -0.035), Vector2(0.05, 0.0), Vector2(0.035, 0.035), Vector2(0.0, 0.05)]), 8, 0.0, TAU, 80.0); m.ball(Vector3.ZERO, 0.05); m.done(&"bit_ball", &"concrete", 1.5, 1e6, INF, {is_bit = true, bounce = 0.7, grip = 0.2})
	# the grand piano: the heaviest solo in the house
	m = _n(); m.mat(&"wood", Color(0.10, 0.09, 0.09)); var shape := PackedVector2Array([Vector2(-0.75, 0.0), Vector2(0.75, 0.0), Vector2(0.75, 0.75), Vector2(0.62, 1.12), Vector2(0.30, 1.42), Vector2(0.10, 1.80), Vector2(-0.22, 2.02), Vector2(-0.60, 1.98), Vector2(-0.75, 1.76)])
	m.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), _v(0, 0.0, 0.95))); m.plate(shape, 0.66, 0.98); m.pop(); m.push(Transform3D(Basis(Vector3.BACK, 0.62) * Basis(Vector3.RIGHT, -PI / 2), _v(-0.75, 0.99, 0.95))); m.plate(PackedVector2Array(Array(shape).map(func(p: Vector2) -> Vector2: return p + Vector2(0.75, 0.0))), 0.0, 0.035); m.pop(); m.box(_v(0, 0.70, 1.06), _v(1.5, 0.10, 0.26), 0.0)
	for q in [[-0.62, 0.72], [0.62, 0.72], [-0.35, -0.85]]: m.tube(_v(q[0], 0, q[1]), _v(q[0], 0.66, q[1]), 0.05, 0.09, 8, false)
	m.bar(_v(0.60, 0.98, 0.20), _v(0.38, 1.76, 0.20), 0.03); m.mat(&"plaster", K.WHITE).box(_v(0, 0.757, 1.08), _v(1.30, 0.02, 0.17), 0.0); m.mat(&"metal", K.INK)
	for i in 14: if i % 7 != 2 and i % 7 != 6: m.box(_v(-0.58 + i * 0.09, 0.775, 1.04), _v(0.035, 0.02, 0.09), 0.0)
	m.mat(&"steel", K.MUSTARD).box(_v(0.0, 0.985, 0.1), _v(1.1, 0.01, 1.3), 0.0); m.mat(&"wood", Color(0.10, 0.09, 0.09)).far(_v(-0.05, 0.80, 0.15), _v(1.4, 0.34, 1.7)).far(_v(-0.2, 1.42, 0.15), _v(1.5, 0.05, 1.6), Basis(Vector3.BACK, 0.62)); m.solid(_v(-0.02, 0.80, 0.20), _v(1.46, 0.36, 1.75)).solid(_v(-0.24, 1.40, 0.15), _v(1.5, 0.05, 1.7), Basis(Vector3.BACK, 0.62))
	for q in [[-0.62, 0.72], [0.62, 0.72], [-0.35, -0.75]]: m.solid(_v(q[0], 0.31, q[1]), _v(0.14, 0.62, 0.14))
	m.done(&"grand", &"wood", 425.0, 70.0, 12.0, {act = &"strings", bits = [[&"bit_board", _t(-0.4, 0.8, 0.5)], [&"bit_board", _t(0.4, 0.8, 0.5)], [&"bit_board", _t(-0.3, 1.4, 0)], [&"bit_board", _t(0.2, 1.5, 0.4)], [&"bit_keys", _t(0, 0.8, 1.0)], [&"bit_leg", _t(-0.6, 0.4, 0.7)], [&"bit_leg", _t(0.6, 0.4, 0.7)], [&"bit_leg", _t(-0.3, 0.4, -0.7)], [&"harp", _t(0, 0.8, 0.1)]]})
	m = _n(); m.mat(&"steel", K.MUSTARD).bar(_v(-0.6, 0, -0.8), _v(-0.6, 0, 0.8), 0.07).bar(_v(-0.6, 0, 0.8), _v(0.6, 0, 0.8), 0.07).bar(_v(0.6, 0, 0.8), _v(0.6, 0, 0.1), 0.07).bar(_v(0.6, 0, 0.1), _v(-0.1, 0, -0.8), 0.07).bar(_v(-0.1, 0, -0.8), _v(-0.6, 0, -0.8), 0.07); m.mat(&"steel", Color(1.5, 1.5, 1.5))
	for i in 9: m.bar(_v(-0.5 + i * 0.12, 0.01, 0.75), _v(-0.5 + i * 0.08, 0.01, -0.72 + maxf(0.0, i - 5) * 0.2), 0.012)
	m.far(Vector3.ZERO, _v(1.1, 0.06, 1.5)); m.solid(Vector3.ZERO, _v(1.2, 0.09, 1.6)); m.done(&"harp", &"metal", 160.0, 1e6, INF, {bounce = 0.15})
	# a chandelier
	m = _n(); m.mat(&"steel", K.MUSTARD).bar(Vector3.ZERO, _v(0, -1.1, 0), 0.03).tube(_v(0, -1.0, 0), _v(0, -1.35, 0), 0.05, 0.12, 8).tube(_v(0, -1.35, 0), _v(0, -1.6, 0), 0.12, 0.03, 8)
	for i in 8:
		var a := TAU * i / 8; var d := _v(cos(a), 0, sin(a)); m.mat(&"steel", K.MUSTARD).bar(_v(0, -1.4, 0), d * 0.45 + _v(0, -1.52, 0), 0.025).bar(d * 0.45 + _v(0, -1.52, 0), d * 0.80 + _v(0, -1.30, 0), 0.025).tube(d * 0.80 + _v(0, -1.32, 0), d * 0.80 + _v(0, -1.28, 0), 0.04, 0.08, 8); m.mat(&"plaster", Color(1.0, 0.78, 0.45), 6.0).tube(d * 0.80 + _v(0, -1.28, 0), d * 0.80 + _v(0, -1.10, 0), 0.03, 0.018, 6)
	m.mat(&"plaster", Color(1.0, 0.8, 0.5), 0.6).far(_v(0, -1.3, 0), _v(1.4, 0.16, 1.4)); m.can(_v(0, -1.32, 0), 0.85, 0.42); m.shine(9.0, Color(1.0, 0.78, 0.45), _v(0, -1.2, 0), _v(1.6, 0.3, 1.6)); m.done(&"chandelier", &"metal", 96.0, 18.0, 8.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_leg", _t(0.4, -1.4, 0)], [&"bit_leg", _t(-0.4, -1.4, 0)], [&"bit_leg", _t(0, -1.4, 0.4)], [&"bit_shard", _t(0.6, -1.2, 0.3)], [&"bit_shard", _t(-0.6, -1.2, 0.3)], [&"bit_shard", _t(0, -1.2, -0.6)]]})
	# the bar and what it pours
	m = _n(); m.mat(&"wood", K.WALNUT * 1.3).lump(_v(0, 0.55, 0), _v(3.4, 1.10, 0.62), 0.02); m.mat(&"stone", K.SOOT * 2.0).box(_v(0, 1.13, 0.04), _v(3.55, 0.06, 0.80), 0.02); m.mat(&"steel", K.MUSTARD).box(_v(0, 0.20, 0.40), _v(3.3, 0.04, 0.04), 0.0)
	for i in 4: m.box(_v(-1.2 + i * 0.8, 0.62, 0.315), _v(0.60, 0.70, 0.012), 0.0)
	for i in 7: m.mat(&"plaster", [Color(0.10, 0.30, 0.10), Color(0.50, 0.22, 0.05), K.RED, Color(0.6, 0.6, 0.5)][i % 4], 0.15).tube(_v(-1.3 + i * 0.16, 1.16, -0.1), _v(-1.3 + i * 0.16, 1.36, -0.1), 0.04, 0.04, 7, false).tube(_v(-1.3 + i * 0.16, 1.36, -0.1), _v(-1.3 + i * 0.16, 1.48, -0.1), 0.04, 0.015, 7, false)
	m.mat(&"steel", K.MUSTARD).tube(_v(0.9, 1.16, 0), _v(0.9, 1.52, 0), 0.05, 0.05, 8).box(_v(0.9, 1.55, 0), _v(0.5, 0.07, 0.07), 0.0); m.solid(_v(0, 1.13, 0.04), _v(3.55, 0.06, 0.8)); m.done(&"bar", &"wood", 340.0, 48.0, 11.0, {act = &"water", top = 1.16, bits = [[&"bit_board", _t(-1.2, 0.7, 0.3)], [&"bit_board", _t(0, 0.7, 0.3)], [&"bit_board", _t(1.2, 0.7, 0.3)], [&"bit_board", _t(-0.6, 1.1, 0)], [&"bit_board", _t(0.8, 1.1, 0)], [&"bit_shard", _t(-1.0, 1.3, 0)], [&"bit_shard", _t(-0.6, 1.3, 0)], [&"bit_leg", _t(1.6, 0.6, 0)]]})
	m = _n(); m.mat(&"wood", K.OAK * 0.8).lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.29, 0.0), Vector2(0.35, 0.28), Vector2(0.36, 0.46), Vector2(0.35, 0.64), Vector2(0.29, 0.92), Vector2(0.25, 0.92), Vector2(0.25, 0.88), Vector2(0.0, 0.88)]), 14, 0.0, TAU, 40.0).far(_v(0, 0.46, 0), _v(0.62, 0.9, 0.62)); m.mat(&"metal", K.INK).tube(_v(0, 0.14, 0), _v(0, 0.20, 0), 0.335, 0.345, 14, false).tube(_v(0, 0.72, 0), _v(0, 0.78, 0), 0.345, 0.335, 14, false); m.can(_v(0, 0.46, 0), 0.355, 0.92); m.done(&"cask", &"wood", 118.0, 26.0, 13.0, {act = &"water", grip = 0.5, bits = [[&"bit_board", _t(0.2, 0.4, 0, 1.0)], [&"bit_board", _t(-0.2, 0.5, 0, 2.0)], [&"bit_board", _t(0, 0.6, 0.2)], [&"bit_wheel", _t(0, 0.3, 0)]]})
	# a clock taller than the exo's shoulder
	m = _n(); m.mat(&"wood", K.WALNUT * 1.2).box(_v(0, 0.25, 0), _v(0.60, 0.5, 0.38), 0.02).box(_v(0, 1.05, 0), _v(0.44, 1.1, 0.30), 0.0).box(_v(0, 1.92, 0), _v(0.58, 0.64, 0.38), 0.02).box(_v(0, 2.28, 0), _v(0.40, 0.10, 0.3), 0.02).far(_v(0, 1.15, 0), _v(0.52, 2.3, 0.34)); m.mat(&"plaster", K.CREAM, 0.3).tube(_v(0, 1.92, 0.19), _v(0, 1.92, 0.205), 0.21, 0.21, 16); m.mat(&"metal", K.INK).box(_v(0.03, 1.97, 0.21), _v(0.02, 0.14, 0.006), 0.0).box(_v(-0.04, 1.90, 0.21), _v(0.10, 0.02, 0.006), 0.0); m.mat(&"steel", K.MUSTARD).tube(_v(0, 0.80, 0.155), _v(0, 0.80, 0.17), 0.10, 0.10, 12).bar(_v(0, 0.80, 0.16), _v(0, 1.5, 0.16), 0.015)
	m.solid(_v(0, 1.15, 0), _v(0.56, 2.3, 0.36)); m.done(&"tallclock", &"wood", 78.0, 20.0, 9.0, {act = &"strings", bits = [[&"bit_board", _t(0, 0.6, 0.1, 1.57)], [&"bit_board", _t(0, 1.3, 0.1, 1.57)], [&"bit_shard", _t(0, 1.9, 0.2)], [&"bit_wheel", _t(0, 1.2, 0)]]})
