class_name InsideHome extends RefCounted
## Things of Halden Court's flats: kitchens, beds, baths, somebody's piano.

const K := preload("res://city/inside/tints.gd")

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

static func make() -> void:
	bits(); kitchen(); bath(); bedroom(); living()

static func bits() -> void:
	var m := _n(); m.mat(&"plaster", K.WHITE).box(Vector3.ZERO, _v(0.42, 0.05, 0.36), 0.0).solid(Vector3.ZERO, _v(0.42, 0.06, 0.36)); m.done(&"bit_enamel", &"concrete", 9.0, 1e6, INF, {is_bit = true})
	m = _n(); m.mat(&"carpet", Color(1, 1, 1)).box(Vector3.ZERO, _v(0.55, 0.05, 0.42), 0.02).box(_v(0.08, 0.05, 0.02), _v(0.36, 0.05, 0.36), 0.02).solid(Vector3.ZERO, _v(0.5, 0.1, 0.4)); m.done(&"bit_cloth", &"wood", 2.0, 1e6, INF, {is_bit = true, grip = 0.9})
	m = _n(); m.mat(&"plaster", K.WHITE).lathe(PackedVector2Array([Vector2(0.0, 0.012), Vector2(0.09, 0.02), Vector2(0.15, 0.05), Vector2(0.15, 0.04), Vector2(0.08, 0.0), Vector2(0.0, 0.0)]), 10).can(_v(0, 0.02, 0), 0.14, 0.05); m.done(&"bit_plate", &"glass", 1.0, 1e6, INF, {is_bit = true, bounce = 0.2})

# ---- kitchen

static func kitchen() -> void:
	for q in [[&"counter", 2.4, false], [&"counter_sink", 2.4, true], [&"counter_short", 1.2, false]]:
		var w: float = q[1]; var m := _n(); m.mat(&"plaster", Color(1, 1, 1)).lump(_v(0, 0.49, 0), _v(w, 0.84, 0.60), 0.0); m.mat(&"stone", K.CREAM).box(_v(0, 0.935, 0.01), _v(w + 0.02, 0.05, 0.66), 0.01).far(_v(0, 0.93, 0.01), _v(w, 0.07, 0.66)); m.mat(&"metal", K.INK).box(_v(0, 0.05, 0.0), _v(w, 0.09, 0.52), 0.0)
		var n := int(w / 0.6)
		for i in n: var x := -w / 2 + 0.6 * (i + 0.5); m.box(_v(x + 0.298, 0.5, 0.302), _v(0.01, 0.80, 0.006), 0.0).box(_v(x, 0.84, 0.315), _v(0.26, 0.018, 0.02), 0.0)
		if q[2]: m.mat(&"steel", Color(1.5, 1.5, 1.5)).box(_v(-0.3, 0.955, 0.02), _v(0.9, 0.02, 0.46), 0.0); m.mat(&"steel", K.GREY).box(_v(-0.42, 0.957, 0.02), _v(0.5, 0.02, 0.36), 0.0); m.mat(&"steel", Color(1.6, 1.6, 1.6)).bar(_v(-0.42, 0.95, -0.2), _v(-0.42, 1.25, -0.2), 0.03).bar(_v(-0.42, 1.25, -0.2), _v(-0.42, 1.22, 0.02), 0.03)
		else: m.mat(&"plaster", K.RED).tube(_v(-w * 0.3, 0.96, -0.08), _v(-w * 0.3, 1.16, -0.08), 0.09, 0.07, 10); m.mat(&"wood", K.OAK).box(_v(w * 0.2, 0.97, 0.05), _v(0.4, 0.025, 0.28), 0.0)
		m.solid(_v(0, 0.93, 0.01), _v(w, 0.06, 0.66)); var b := []
		for i in n: b.append([&"bit_panel", _t(-w / 2 + 0.6 * (i + 0.5), 0.5, 0.2)]); b.append([&"bit_plate", _t(-w / 2 + 0.6 * (i + 0.5), 0.7, 0.0)])
		b.append([&"bit_board", _t(0, 0.95, 0)]); m.done(q[0], &"wood", 42.0 * w, 22.0, 11.0, {act = &"water" if q[2] else &"", top = 0.96, bits = b})
	# cupboards on the wall
	var m := _n(); m.mat(&"plaster", Color(1, 1, 1)).lump(_v(0, 0, 0.17), _v(1.8, 0.72, 0.34), 0.0); m.mat(&"metal", K.INK)
	for i in 3: m.box(_v(-0.6 + i * 0.6 + 0.298, 0, 0.342), _v(0.01, 0.70, 0.006), 0.0).box(_v(-0.6 + i * 0.6, -0.30, 0.352), _v(0.22, 0.016, 0.02), 0.0)
	m.done(&"cupboard", &"wood", 46.0, 13.0, 8.0, {hold = InsideKind.WALL, bits = [[&"bit_board", _t(-0.4, 0, 0.1)], [&"bit_board", _t(0.4, 0.1, 0.1)], [&"bit_plate", _t(0, 0, 0.1)], [&"bit_plate", _t(0.2, 0, 0.1)], [&"bit_plate", _t(-0.3, 0.1, 0.1)]]})
	# a stove
	m = _n(); m.mat(&"metal", K.WHITE).lump(_v(0, 0.47, 0), _v(0.62, 0.94, 0.62), 0.015); m.mat(&"metal", K.INK).box(_v(0, 0.945, 0.0), _v(0.56, 0.015, 0.54), 0.0).box(_v(0, 0.42, 0.312), _v(0.46, 0.36, 0.01), 0.0).box(_v(0, 1.02, -0.28), _v(0.60, 0.16, 0.04), 0.0)
	for x in [-0.14, 0.14]: for z in [-0.12, 0.14]: m.mat(&"metal", K.SOOT).tube(_v(x, 0.95, z), _v(x, 0.965, z), 0.09, 0.09, 10)
	m.mat(&"metal", K.SOOT).box(_v(0, 0.66, 0.335), _v(0.46, 0.025, 0.025), 0.0); m.mat(&"steel", Color(1.5, 1.5, 1.5)).tube(_v(0.14, 0.965, 0.14), _v(0.14, 1.10, 0.14), 0.10, 0.10, 10).bar(_v(0.14, 1.07, 0.24), _v(0.14, 1.09, 0.44), 0.025)
	m.done(&"stove", &"metal", 72.0, 45.0, 15.0, {act = &"gas", reach = 3.5, top = 0.96, bits = [[&"bit_panel", _t(0, 0.4, 0.3)], [&"bit_panel", _t(0, 0.8, 0)], [&"bit_leg", _t(0.2, 0.5, 0)]]})
	# fridges
	for q in [[&"fridge", K.WHITE, &"metal"], [&"fridge_red", K.RED, &"metal"], [&"fridge_mint", Color(0.42, 0.72, 0.60), &"metal"]]:
		m = _n(); m.mat(q[2], q[1]).lump(_v(0, 0.95, 0), _v(0.76, 1.86, 0.72), 0.05); m.mat(&"metal", K.INK).box(_v(0, 1.30, 0.362), _v(0.75, 0.012, 0.006), 0.0).box(_v(0, 0.04, 0), _v(0.66, 0.06, 0.6), 0.0); m.mat(&"steel", Color(1.6, 1.6, 1.6)).box(_v(-0.28, 1.50, 0.39), _v(0.03, 0.26, 0.035), 0.0).box(_v(-0.28, 1.00, 0.39), _v(0.03, 0.40, 0.035), 0.0)
		if q[0] == &"fridge": m.mat(&"plaster", K.MUSTARD).box(_v(0.12, 1.02, 0.364), _v(0.13, 0.16, 0.005), 0.0); m.mat(&"plaster", K.ROSE).box(_v(-0.05, 0.90, 0.364), _v(0.1, 0.12, 0.005), 0.0)
		m.done(q[0], &"metal", 118.0, 48.0, 16.0, {act = &"cans", bits = [[&"bit_panel", _t(0, 0.6, 0.3)], [&"bit_panel", _t(0, 1.4, 0.3)], [&"bit_panel", _t(0, 1.0, -0.3)], [&"bit_plate", _t(0, 1.0, 0)], [&"bit_plate", _t(0.1, 0.7, 0)]]})
	# a table and its chairs
	m = _n(); m.mat(&"wood", K.PINE).box(_v(0, 0.75, 0), _v(1.6, 0.05, 0.9), 0.02).legs(1.5, 0.8, 0.73, 0.07).box(_v(0, 0.68, 0.38), _v(1.4, 0.09, 0.02), 0.0).box(_v(0, 0.68, -0.38), _v(1.4, 0.09, 0.02), 0.0).far(_v(0, 0.73, 0), _v(1.6, 0.1, 0.9)); m.mat(&"plaster", K.TEAL).tube(_v(0.1, 0.775, 0), _v(0.1, 0.85, 0), 0.10, 0.17, 12); m.mat(&"plaster", K.ORANGE).tube(_v(0.06, 0.80, 0.03), _v(0.06, 0.88, 0.03), 0.05, 0.04, 6).tube(_v(0.15, 0.80, -0.03), _v(0.15, 0.89, -0.03), 0.05, 0.04, 6)
	m.solid(_v(0, 0.73, 0), _v(1.6, 0.09, 0.9))
	for x in [-0.7, 0.7]: m.solid(_v(x, 0.35, 0), _v(0.1, 0.7, 0.8))
	m.done(&"table", &"wood", 36.0, 12.0, 10.0, {top = 0.775, bits = [[&"bit_board", _t(-0.4, 0.75, 0.2)], [&"bit_board", _t(0.4, 0.75, -0.2)], [&"bit_leg", _t(-0.7, 0.4, 0.3)], [&"bit_leg", _t(0.7, 0.4, -0.3)]]})
	m = _n(); m.mat(&"wood", Color(1, 1, 1)).legs(0.44, 0.44, 0.45, 0.045).box(_v(0, 0.46, 0), _v(0.46, 0.04, 0.46), 0.01).far(_v(0, 0.44, 0), _v(0.44, 0.08, 0.44))
	for x in [-0.2, 0.2]: m.box(_v(x, 0.70, -0.2), _v(0.045, 0.5, 0.045), 0.0)
	for y in [0.66, 0.78, 0.90]: m.box(_v(0, y, -0.2), _v(0.4, 0.07, 0.025), 0.0)
	m.far(_v(0, 0.76, -0.2), _v(0.44, 0.4, 0.04)); m.solid(_v(0, 0.24, 0), _v(0.46, 0.48, 0.46)).solid(_v(0, 0.72, -0.2), _v(0.45, 0.48, 0.06)); m.done(&"chair_wood", &"wood", 7.0, 6.0, 9.0, {bits = [[&"bit_leg", _t(-0.2, 0.3, 0)], [&"bit_leg", _t(0.2, 0.4, 0)], [&"bit_leg", _t(0, 0.7, -0.2)]]})

# ---- bathroom

static func bath() -> void:
	# a tub on feet: 120 kilos of cast iron
	var m := _n(); m.mat(&"plaster", K.WHITE); var out := []; var n := 14
	for k in n: var a := TAU * k / n; out.append(Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.7) * 0.86, signf(sin(a)) * pow(absf(sin(a)), 0.7) * 0.40))
	for k in n:
		var p: Vector2 = out[k]; var q: Vector2 = out[(k + 1) % n]; var u := 0.72; var w := 0.90
		m.quad(_v(q.x, 0.60, q.y), _v(p.x, 0.60, p.y), _v(p.x * u, 0.14, p.y * u), _v(q.x * u, 0.14, q.y * u))
		m.quad(_v(p.x * w, 0.60, p.y * w), _v(q.x * w, 0.60, q.y * w), _v(q.x * u * w, 0.22, q.y * u * w), _v(p.x * u * w, 0.22, p.y * u * w))
		m.quad(_v(p.x, 0.60, p.y), _v(q.x, 0.60, q.y), _v(q.x * w, 0.60, q.y * w), _v(p.x * w, 0.60, p.y * w))
	m.box(_v(0, 0.19, 0), _v(1.0, 0.06, 0.46), 0.0); m.mat(&"steel", K.MUSTARD)
	for x in [-0.5, 0.5]: for z in [-0.22, 0.22]: m.box(_v(x, 0.08, z), _v(0.08, 0.17, 0.08), 0.0)
	m.bar(_v(0.80, 0.55, 0), _v(0.80, 0.80, 0), 0.04).bar(_v(0.80, 0.80, 0), _v(0.62, 0.78, 0), 0.04); m.mat(&"plaster", K.WHITE).far(_v(0, 0.36, 0), _v(1.6, 0.46, 0.74)); m.solid(_v(0, 0.33, 0), _v(1.62, 0.54, 0.76)); m.done(&"tub", &"metal", 126.0, 80.0, 19.0, {act = &"water", bits = [[&"bit_enamel", _t(-0.5, 0.4, 0.2)], [&"bit_enamel", _t(0.5, 0.4, -0.2)], [&"bit_enamel", _t(0, 0.3, 0.2)], [&"bit_enamel", _t(0.1, 0.3, -0.2)]]})
	m = _n(); m.mat(&"plaster", K.WHITE).box(_v(0, 0.60, -0.24), _v(0.42, 0.42, 0.20), 0.03).tube(_v(0, 0, 0.02), _v(0, 0.30, 0.04), 0.13, 0.17, 10, false).tube(_v(0, 0.30, 0.06), _v(0, 0.42, 0.08), 0.19, 0.23, 12).box(_v(0, 0.435, 0.07), _v(0.38, 0.03, 0.44), 0.012).far(_v(0, 0.24, 0.05), _v(0.36, 0.44, 0.44)).far(_v(0, 0.6, -0.24), _v(0.42, 0.42, 0.2))
	m.solid(_v(0, 0.23, 0.04), _v(0.40, 0.46, 0.50)).solid(_v(0, 0.60, -0.24), _v(0.42, 0.42, 0.2)); m.done(&"toilet", &"concrete", 34.0, 12.0, 6.5, {act = &"water", bits = [[&"bit_enamel", _t(0, 0.6, -0.2)], [&"bit_enamel", _t(0, 0.3, 0.1)], [&"bit_enamel", _t(0.1, 0.4, 0.2, 1.0)]]})
	m = _n(); m.mat(&"plaster", K.WHITE).tube(_v(0, 0, -0.04), _v(0, 0.72, -0.04), 0.11, 0.08, 10, false).box(_v(0, 0.80, 0), _v(0.62, 0.17, 0.46), 0.04).far(_v(0, 0.8, 0), _v(0.62, 0.17, 0.46)).far(_v(0, 0.36, -0.04), _v(0.2, 0.72, 0.2)); m.mat(&"steel", K.GREY).box(_v(0, 0.887, 0.03), _v(0.42, 0.004, 0.26), 0.0); m.mat(&"steel", Color(1.6, 1.6, 1.6)).bar(_v(0, 0.88, -0.17), _v(0, 1.0, -0.17), 0.03).bar(_v(0, 1.0, -0.17), _v(0, 0.98, -0.02), 0.03)
	m.solid(_v(0, 0.42, 0), _v(0.26, 0.84, 0.26)).solid(_v(0, 0.80, 0), _v(0.62, 0.17, 0.46)); m.done(&"basin", &"concrete", 24.0, 9.0, 6.5, {act = &"water", bits = [[&"bit_enamel", _t(-0.2, 0.8, 0)], [&"bit_enamel", _t(0.2, 0.8, 0)], [&"bit_enamel", _t(0, 0.4, 0)]]})
	m = _n(); m.mat(&"plaster", Color(0.55, 0.66, 0.70), 0.12).box(_v(0, 0, 0.03), _v(0.7, 0.9, 0.04), 0.0); m.mat(&"metal", K.INK).box(_v(0, 0, 0.018), _v(0.74, 0.94, 0.03), 0.0); m.solid(_v(0, 0, 0.03), _v(0.74, 0.94, 0.06)); m.done(&"mirror", &"glass", 9.0, 2.0, 4.0, {hold = InsideKind.WALL, bits = [[&"bit_shard", _t(0, 0.2, 0.05)], [&"bit_shard", _t(0, -0.2, 0.05, 1.0)], [&"bit_shard", _t(0.1, 0, 0.05, 2.0)]]})
	# a washing machine
	m = _n(); m.mat(&"metal", K.WHITE).lump(_v(0, 0.44, 0), _v(0.62, 0.88, 0.60), 0.025); m.mat(&"steel", Color(1.4, 1.4, 1.4)).tube(_v(0, 0.42, 0.30), _v(0, 0.42, 0.325), 0.22, 0.20, 16); m.mat(&"metal", Color(0.05, 0.08, 0.12)).tube(_v(0, 0.42, 0.325), _v(0, 0.42, 0.333), 0.15, 0.14, 14); m.mat(&"metal", K.INK).box(_v(0.12, 0.80, 0.302), _v(0.26, 0.05, 0.01), 0.0); m.mat(&"plaster", Color(0.3, 1.0, 0.5), 3.0).box(_v(-0.2, 0.80, 0.302), _v(0.05, 0.02, 0.01), 0.0)
	m.done(&"washer", &"metal", 82.0, 50.0, 17.0, {act = &"water", top = 0.88, bits = [[&"bit_panel", _t(0, 0.4, 0.2)], [&"bit_panel", _t(0, 0.8, 0)], [&"bit_cloth", _t(0, 0.4, 0)], [&"bit_cloth", _t(0.1, 0.5, 0, 1.0)]]})

# ---- bedroom

static func bedroom() -> void:
	for q in [[&"bed", 1.7, 86.0, 2], [&"bed_single", 1.0, 52.0, 1]]:
		var w: float = q[1]; var m := _n(); m.mat(&"wood", K.OAK).box(_v(0, 0.20, 0.02), _v(w + 0.08, 0.20, 2.10), 0.02).box(_v(0, 0.56, -1.03), _v(w + 0.12, 0.92, 0.08), 0.03).legs(w, 1.9, 0.12, 0.08).far(_v(0, 0.55, -1.03), _v(w + 0.12, 0.9, 0.08)); m.mat(&"carpet", K.WHITE).box(_v(0, 0.40, 0.03), _v(w, 0.22, 2.0), 0.05); m.mat(&"carpet", Color(1, 1, 1)).box(_v(0, 0.47, 0.36), _v(w + 0.10, 0.18, 1.38), 0.05).far(_v(0, 0.33, 0.05), _v(w + 0.08, 0.44, 2.0)); m.mat(&"carpet", K.CREAM)
		for i in q[3]: m.push(Transform3D(Basis(Vector3.RIGHT, 0.25), _v((i - (q[3] - 1) * 0.5) * 0.8, 0.60, -0.74))); m.box(Vector3.ZERO, _v(0.66, 0.15, 0.42), 0.06); m.pop()
		m.solid(_v(0, 0.29, 0.03), _v(w + 0.08, 0.54, 2.10)).solid(_v(0, 0.56, -1.03), _v(w + 0.12, 0.92, 0.08)); var b := [[&"bit_board", _t(-0.3, 0.2, -0.6)], [&"bit_board", _t(0.3, 0.2, 0.6)], [&"bit_cloth", _t(0, 0.6, 0.4)], [&"bit_cushion", _t(0, 0.6, -0.7)], [&"mattress", _t(0, 0.46, 0.05)] if w > 1.5 else [&"bit_cushion", _t(0, 0.5, 0.3)]]
		m.done(q[0], &"wood", q[2], 17.0, 11.0, {bounce = 0.15, top = 0.56, bits = b})
	var m := _n(); m.mat(&"carpet", K.WHITE).box(Vector3.ZERO, _v(1.6, 0.22, 1.95), 0.06).solid(Vector3.ZERO, _v(1.6, 0.22, 1.95)); m.far(Vector3.ZERO, _v(1.6, 0.22, 1.95)); m.done(&"mattress", &"wood", 26.0, 1e6, INF, {bounce = 0.45})
	m = _n(); m.mat(&"wood", Color(1, 1, 1)).lump(_v(0, 0.28, 0), _v(0.5, 0.52, 0.42), 0.01); m.mat(&"metal", K.SOOT).box(_v(0, 0.38, 0.215), _v(0.14, 0.02, 0.02), 0.0).box(_v(0, 0.18, 0.215), _v(0.14, 0.02, 0.02), 0.0); m.mat(&"plaster", K.TEAL).box(_v(0.08, 0.555, 0.05), _v(0.16, 0.03, 0.22), 0.0); m.done(&"nightstand", &"wood", 14.0, 9.0, 9.0, {top = 0.54, bits = [[&"bit_board", _t(0, 0.3, 0)], [&"bit_paper", _t(0, 0.4, 0)]]})
	m = _n(); m.mat(&"wood", Color(1, 1, 1)).lump(_v(0, 1.08, 0), _v(1.7, 2.12, 0.62), 0.02); m.mat(&"metal", K.INK).box(_v(0, 1.08, 0.312), _v(0.012, 2.0, 0.006), 0.0)
	for x in [-0.07, 0.07]: m.box(_v(x, 1.10, 0.33), _v(0.02, 0.28, 0.03), 0.0)
	m.done(&"wardrobe", &"wood", 112.0, 26.0, 9.0, {bits = [[&"bit_board", _t(-0.5, 0.6, 0.3, PI / 2)], [&"bit_board", _t(0.5, 0.6, 0.3, PI / 2)], [&"bit_board", _t(-0.5, 1.5, 0.2)], [&"bit_board", _t(0.5, 1.5, 0.2)], [&"bit_cloth", _t(-0.3, 1.2, 0)], [&"bit_cloth", _t(0.1, 1.3, 0, 0.7)], [&"bit_cloth", _t(0.4, 1.1, 0, 1.4)]]})
	m = _n(); m.mat(&"wood", Color(1, 1, 1)).lump(_v(0, 0.45, 0), _v(1.2, 0.86, 0.5), 0.02); m.mat(&"metal", K.SOOT)
	for y in [0.24, 0.48, 0.72]: m.box(_v(0, y - 0.115, 0.252), _v(1.14, 0.008, 0.006), 0.0).box(_v(-0.3, y, 0.262), _v(0.14, 0.02, 0.02), 0.0).box(_v(0.3, y, 0.262), _v(0.14, 0.02, 0.02), 0.0)
	m.done(&"drawers", &"wood", 48.0, 16.0, 10.0, {top = 0.88, bits = [[&"bit_board", _t(0, 0.8, 0)], [&"bit_board", _t(0, 0.4, 0.2)], [&"bit_cloth", _t(0.2, 0.6, 0)], [&"bit_cloth", _t(-0.2, 0.4, 0)]]})

# ---- living room

static func living() -> void:
	# a television on its bench
	var m := _n(); m.mat(&"wood", K.WALNUT).lump(_v(0, 0.24, 0), _v(1.9, 0.44, 0.45), 0.01); m.mat(&"metal", K.SOOT).box(_v(0, 0.26, 0.228), _v(0.01, 0.38, 0.006), 0.0).box(_v(0, 0.48, 0), _v(0.5, 0.03, 0.25), 0.0); m.mat(&"metal", K.INK).box(_v(0, 0.95, -0.02), _v(1.5, 0.88, 0.06), 0.01).far(_v(0, 0.95, -0.02), _v(1.5, 0.88, 0.06)); m.mat(&"plaster", Color(0.13, 0.24, 0.42), 1.4).quad(_v(-0.72, 1.36, 0.012), _v(0.72, 1.36, 0.012), _v(0.72, 0.55, 0.012), _v(-0.72, 0.55, 0.012)); m.mat(&"plaster", Color(0.95, 0.50, 0.22), 1.6).quad(_v(-0.72, 0.80, 0.014), _v(0.72, 0.92, 0.014), _v(0.72, 0.55, 0.014), _v(-0.72, 0.55, 0.014))
	m.solid(_v(0, 0.92, -0.02), _v(1.5, 0.92, 0.08)); m.done(&"tv", &"wood", 58.0, 12.0, 8.0, {act = &"spark", bits = [[&"bit_shard", _t(-0.4, 1.0, 0)], [&"bit_shard", _t(0.4, 0.9, 0)], [&"bit_panel", _t(0, 1.0, 0)], [&"bit_board", _t(0, 0.3, 0)]]})
	# a wooden bookcase, full
	m = _n(); m.mat(&"wood", Color(1, 1, 1)).box(_v(-0.62, 1.05, 0), _v(0.04, 2.1, 0.34), 0.0).box(_v(0.62, 1.05, 0), _v(0.04, 2.1, 0.34), 0.0).box(_v(0, 1.05, -0.16), _v(1.24, 2.1, 0.02), 0.0)
	for i in 6: m.box(_v(0, 0.05 + i * 0.405, 0), _v(1.24, 0.03, 0.34), 0.0)
	var r := RandomNumberGenerator.new(); r.seed = 21; var tone := [K.RED, K.CREAM, K.NAVY, K.MUSTARD, K.TEAL, K.OLIVE, K.ROSE, K.GREY]
	for i in 5:
		var x := -0.59
		while x < 0.46:
			var w := r.randf_range(0.10, 0.26); m.mat(&"plaster", tone[r.randi() % 8]).box(_v(x + w / 2, 0.065 + i * 0.405 + 0.14, 0.03), _v(w - 0.01, r.randf_range(0.23, 0.31), 0.24), 0.0); x += w + (0.15 if r.randf() < 0.18 else 0.0)
	m.mat(&"plaster", Color(0.40, 0.24, 0.16)).far(_v(0, 1.05, 0), _v(1.28, 2.1, 0.32)); m.solid(_v(0, 1.05, 0), _v(1.28, 2.1, 0.34)); m.done(&"bookcase", &"wood", 94.0, 18.0, 8.0, {bits = [[&"bit_board", _t(-0.6, 0.7, 0, PI / 2)], [&"bit_board", _t(0.6, 1.4, 0, PI / 2)], [&"bit_board", _t(0, 0.9, 0)], [&"bit_book", _t(-0.3, 1.2, 0.1)], [&"bit_book", _t(0.0, 1.5, 0.1, 0.5)], [&"bit_book", _t(0.3, 1.0, 0.1, 1.0)], [&"bit_book", _t(0.1, 0.6, 0.1, 1.5)], [&"bit_book", _t(-0.2, 1.8, 0.1, 2.0)]]})
	m = _n(); m.mat(&"plaster", Color(1, 1, 1)).box(Vector3.ZERO, _v(0.22, 0.05, 0.30), 0.0); m.mat(&"plaster", K.CREAM).box(_v(0.006, 0, 0), _v(0.212, 0.036, 0.304), 0.0); m.solid(Vector3.ZERO, _v(0.24, 0.06, 0.32)); m.done(&"bit_book", &"wood", 2.0, 1e6, INF, {is_bit = true})
	# an upright piano: somebody will miss it
	m = _n(); m.mat(&"wood", Color(1, 1, 1)).lump(_v(0, 0.64, -0.12), _v(1.52, 1.28, 0.40), 0.02).box(_v(0, 0.70, 0.18), _v(1.52, 0.10, 0.30), 0.01).far(_v(0, 0.7, 0.18), _v(1.52, 0.12, 0.3))
	for x in [-0.72, 0.72]: m.box(_v(x, 0.34, 0.26), _v(0.08, 0.68, 0.08), 0.0)
	m.mat(&"plaster", K.WHITE).box(_v(0, 0.757, 0.22), _v(1.30, 0.02, 0.17), 0.0); m.mat(&"metal", K.INK)
	for i in 14: if i % 7 != 2 and i % 7 != 6: m.box(_v(-0.58 + i * 0.09, 0.775, 0.18), _v(0.035, 0.02, 0.09), 0.0)
	m.box(_v(0, 0.60, 0.085), _v(1.36, 0.02, 0.01), 0.0); m.solid(_v(0, 0.72, 0.18), _v(1.52, 0.14, 0.30)).solid(_v(-0.72, 0.34, 0.24), _v(0.1, 0.68, 0.12)).solid(_v(0.72, 0.34, 0.24), _v(0.1, 0.68, 0.12))
	m.done(&"piano", &"wood", 236.0, 60.0, 13.0, {act = &"strings", bits = [[&"bit_board", _t(-0.4, 1.1, 0)], [&"bit_board", _t(0.4, 1.1, 0)], [&"bit_board", _t(-0.4, 0.5, 0)], [&"bit_board", _t(0.4, 0.5, 0)], [&"bit_keys", _t(0, 0.8, 0.2)], [&"bit_leg", _t(-0.7, 0.4, 0.2)], [&"bit_leg", _t(0.7, 0.4, 0.2)]]})
	m = _n(); m.mat(&"plaster", K.WHITE).box(Vector3.ZERO, _v(1.3, 0.05, 0.18), 0.0); m.mat(&"metal", K.INK)
	for i in 14: if i % 7 != 2 and i % 7 != 6: m.box(_v(-0.58 + i * 0.09, 0.03, -0.03), _v(0.035, 0.03, 0.10), 0.0)
	m.solid(Vector3.ZERO, _v(1.3, 0.06, 0.18)); m.done(&"bit_keys", &"wood", 8.0, 1e6, INF, {is_bit = true})
	# a fish tank on a stand
	m = _n(); m.mat(&"wood", K.WALNUT).lump(_v(0, 0.36, 0), _v(1.3, 0.72, 0.46), 0.01); m.mat(&"plaster", Color(0.05, 0.36, 0.46), 1.0).box(_v(0, 1.03, -0.01), _v(1.24, 0.56, 0.40), 0.0).far(_v(0, 1.03, 0), _v(1.26, 0.6, 0.42)); m.mat(&"gravel", K.CREAM).box(_v(0, 0.77, 0.0), _v(1.25, 0.08, 0.42), 0.0); m.mat(&"plaster", Color(0.10, 0.42, 0.10), 0.4)
	for q in [[-0.4, 0.36], [-0.32, 0.26], [0.34, 0.42], [0.44, 0.28]]: m.box(_v(q[0], 0.80 + q[1] / 2, 0.195), _v(0.04, q[1], 0.012), 0.0)
	m.mat(&"plaster", Color(1.0, 0.42, 0.06), 1.4)
	for q in [[-0.12, 1.05], [0.14, 1.16], [0.02, 0.94], [-0.46, 1.2]]: m.box(_v(q[0], q[1], 0.196), _v(0.10, 0.045, 0.012), 0.0).box(_v(q[0] + 0.065, q[1], 0.196), _v(0.03, 0.07, 0.010), 0.0)
	m.mat(&"metal", K.INK).box(_v(0, 1.36, 0), _v(1.3, 0.08, 0.46), 0.0); m.solid(_v(0, 1.05, 0), _v(1.28, 0.68, 0.45)); m.done(&"aquarium", &"glass", 285.0, 14.0, 6.0, {act = &"flood", reach = 4.0, bits = [[&"bit_shard", _t(-0.4, 1.0, 0.2)], [&"bit_shard", _t(0, 1.1, 0.2)], [&"bit_shard", _t(0.4, 1.0, 0.2)], [&"bit_board", _t(0, 0.6, 0)], [&"bit_board", _t(0, 0.3, 0)]]})
	# a bicycle
	m = _n(); m.mat(&"metal", K.INK)
	for x in [-0.52, 0.52]:
		for k in 12: var a := TAU * k / 12; var c := TAU * (k + 1) / 12; m.bar(_v(x + cos(a) * 0.33, 0.34 + sin(a) * 0.33, 0), _v(x + cos(c) * 0.33, 0.34 + sin(c) * 0.33, 0), 0.04)
		m.can(_v(x, 0.34, 0), 0.34, 0.05, Basis(Vector3.RIGHT, PI / 2))
	m.mat(&"steel", Color(1.5, 1.5, 1.5))
	for x in [-0.52, 0.52]: for k in 3: var a := PI * k / 3; m.bar(_v(x - cos(a) * 0.32, 0.34 - sin(a) * 0.32, 0), _v(x + cos(a) * 0.32, 0.34 + sin(a) * 0.32, 0), 0.008)
	m.mat(&"metal", Color(1, 1, 1)); var hub := _v(-0.52, 0.34, 0); var ped := _v(-0.08, 0.30, 0); var sad := _v(-0.22, 0.84, 0); var head := _v(0.36, 0.86, 0)
	for q in [[hub, ped], [hub, sad], [ped, sad], [ped, head], [sad, head], [head, _v(0.52, 0.34, 0)]]: m.bar(q[0], q[1], 0.035)
	m.mat(&"metal", K.INK).box(_v(-0.24, 0.90, 0), _v(0.26, 0.05, 0.12), 0.0).bar(_v(0.36, 0.84, 0), _v(0.33, 1.0, 0), 0.03).bar(_v(0.34, 1.0, -0.26), _v(0.34, 1.0, 0.26), 0.03); m.solid(_v(0.02, 0.62, 0), _v(0.7, 0.5, 0.06)).solid(_v(0.34, 1.0, 0), _v(0.06, 0.05, 0.5)); m.done(&"bicycle", &"metal", 14.0, 14.0, 14.0, {bits = [[&"bit_wheel", _t(-0.5, 0.34, 0)], [&"bit_wheel", _t(0.5, 0.34, 0)], [&"bit_leg", _t(0, 0.6, 0)]]})
	m = _n(); m.mat(&"metal", K.INK)
	for k in 12: var a := TAU * k / 12; var c := TAU * (k + 1) / 12; m.bar(_v(cos(a) * 0.33, sin(a) * 0.33, 0), _v(cos(c) * 0.33, sin(c) * 0.33, 0), 0.04)
	m.mat(&"steel", Color(1.5, 1.5, 1.5))
	for k in 3: var a := PI * k / 3; m.bar(_v(-cos(a) * 0.32, -sin(a) * 0.32, 0), _v(cos(a) * 0.32, sin(a) * 0.32, 0), 0.008)
	m.can(Vector3.ZERO, 0.34, 0.05, Basis(Vector3.RIGHT, PI / 2)); m.done(&"bit_wheel", &"metal", 2.5, 1e6, INF, {is_bit = true, bounce = 0.55})
	# drums
	m = _n(); m.mat(&"plaster", K.RED).tube(_v(0, 0.30, -0.25), _v(0, 0.30, 0.25), 0.30, 0.30, 16, false); m.mat(&"plaster", K.CREAM).tube(_v(0, 0.30, 0.25), _v(0, 0.30, 0.252), 0.29, 0.29, 16).tube(_v(0, 0.30, -0.252), _v(0, 0.30, -0.25), 0.29, 0.29, 16)
	for q in [[-0.26, 0.74, 0.0, 0.17, 0.2], [0.26, 0.74, 0.0, 0.17, 0.2], [0.66, 0.42, -0.35, 0.24, 0.42], [-0.62, 0.56, -0.35, 0.2, 0.14]]: m.mat(&"plaster", K.RED).tube(_v(q[0], q[1] - q[4] / 2, q[2]), _v(q[0], q[1] + q[4] / 2, q[2]), q[3], q[3], 12, false); m.mat(&"plaster", K.CREAM).tube(_v(q[0], q[1] + q[4] / 2 - 0.01, q[2]), _v(q[0], q[1] + q[4] / 2, q[2]), q[3] * 0.98, q[3] * 0.98, 12); m.can(_v(q[0], q[1], q[2]), q[3], q[4])
	m.mat(&"steel", K.MUSTARD)
	for x in [-0.85, 0.85]: m.tube(_v(x, 1.10, 0.05), _v(x, 1.13, 0.05), 0.27, 0.04, 14, false).tube(_v(x, 1.13, 0.05), _v(x, 1.10, 0.05), 0.04, 0.27, 14, false).bar(_v(x, 0.0, 0.05), _v(x, 1.12, 0.05), 0.025)
	m.mat(&"plaster", K.RED).far(_v(0, 0.4, 0), _v(1.3, 0.6, 0.6)); m.solid(_v(0, 0.30, 0), _v(0.6, 0.6, 0.5)).solid(_v(0, 0.55, 0.05), _v(1.75, 0.06, 0.06)); m.done(&"drums", &"metal", 46.0, 13.0, 9.0, {act = &"strings", bits = [[&"bit_drum", _t(-0.3, 0.7, 0)], [&"bit_drum", _t(0.3, 0.7, 0)], [&"bit_drum", _t(0.6, 0.4, -0.3)], [&"bit_leg", _t(-0.8, 0.6, 0)], [&"bit_leg", _t(0.8, 0.6, 0)]]})
	m = _n(); m.mat(&"plaster", K.RED).tube(_v(0, -0.12, 0), _v(0, 0.12, 0), 0.19, 0.19, 12, false); m.mat(&"plaster", K.CREAM).tube(_v(0, 0.115, 0), _v(0, 0.12, 0), 0.185, 0.185, 12).tube(_v(0, -0.12, 0), _v(0, -0.115, 0), 0.185, 0.185, 12).can(Vector3.ZERO, 0.19, 0.24); m.done(&"bit_drum", &"wood", 4.0, 1e6, INF, {is_bit = true, bounce = 0.45})
	# curtains beside a window: cloth, only to look at
	m = _n(); m.mat(&"carpet", Color(1, 1, 1))
	for i in 5: m.quad(_v(-0.4 + i * 0.16, 2.6, 0.05 if i % 2 == 0 else 0.13), _v(-0.24 + i * 0.16, 2.6, 0.13 if i % 2 == 0 else 0.05), _v(-0.24 + i * 0.16, 0.05, 0.13 if i % 2 == 0 else 0.05), _v(-0.4 + i * 0.16, 0.05, 0.05 if i % 2 == 0 else 0.13)); m.quad(_v(-0.24 + i * 0.16, 2.6, 0.13 if i % 2 == 0 else 0.05), _v(-0.4 + i * 0.16, 2.6, 0.05 if i % 2 == 0 else 0.13), _v(-0.4 + i * 0.16, 0.05, 0.05 if i % 2 == 0 else 0.13), _v(-0.24 + i * 0.16, 0.05, 0.13 if i % 2 == 0 else 0.05))
	m.far(_v(0, 1.32, 0.08), _v(0.8, 2.55, 0.06)); m.done(&"curtain", &"wood", 3.0, 1e6, INF, {ghost = true})
	# an easel with a painting, a cat's scratching post, a drying rack
	m = _n(); m.mat(&"wood", K.PINE).bar(_v(-0.35, 0, 0.18), _v(0, 1.75, -0.05), 0.045).bar(_v(0.35, 0, 0.18), _v(0, 1.75, -0.05), 0.045).bar(_v(0, 0, -0.5), _v(0, 1.6, -0.06), 0.045).box(_v(0, 0.70, 0.13), _v(0.8, 0.04, 0.08), 0.0); m.push(Transform3D(Basis(Vector3.RIGHT, -0.13), _v(0, 1.14, 0.09))); m.mat(&"plaster", K.CREAM).box(Vector3.ZERO, _v(0.86, 0.80, 0.03), 0.0).far(Vector3.ZERO, _v(0.86, 0.8, 0.04))
	for q in [[K.ORANGE, -0.15, 0.10, 0.4, 0.3], [K.NAVY, 0.12, -0.12, 0.36, 0.34], [K.TEAL, -0.2, -0.22, 0.3, 0.18], [K.MUSTARD, 0.22, 0.2, 0.2, 0.2]]: m.mat(&"plaster", q[0]).box(_v(q[1], q[2], 0.017), _v(q[3], q[4], 0.004), 0.0)
	m.pop(); m.solid(_v(0, 0.88, 0), _v(0.8, 1.76, 0.3)); m.done(&"easel", &"wood", 9.0, 6.0, 8.0, {bits = [[&"bit_leg", _t(-0.2, 0.8, 0)], [&"bit_leg", _t(0.2, 0.8, 0)], [&"bit_board", _t(0, 1.1, 0)]]})
	m = _n(); m.mat(&"steel", Color(1.5, 1.5, 1.5))
	for z in [-0.3, 0.3]: m.bar(_v(-0.7, 0, z), _v(-0.7, 0.95, -z), 0.025).bar(_v(0.7, 0, z), _v(0.7, 0.95, -z), 0.025).bar(_v(-0.7, 0.95, z), _v(0.7, 0.95, z), 0.02)
	for q in [[K.RED, -0.4, 0.3], [K.CREAM, 0.0, 0.3], [K.NAVY, 0.4, 0.3], [K.MUSTARD, -0.2, -0.3], [K.TEAL, 0.3, -0.3]]: m.mat(&"carpet", q[0]).box(_v(q[1], 0.70, q[2]), _v(0.32, 0.5, 0.025), 0.0)
	m.mat(&"carpet", K.CREAM).far(_v(0, 0.7, 0), _v(1.2, 0.5, 0.6)); m.solid(_v(0, 0.48, 0), _v(1.4, 0.96, 0.62)); m.done(&"drying", &"metal", 8.0, 5.0, 8.0, {bits = [[&"bit_cloth", _t(-0.4, 0.8, 0.2)], [&"bit_cloth", _t(0, 0.8, -0.2)], [&"bit_cloth", _t(0.4, 0.8, 0.1)], [&"bit_leg", _t(0, 0.5, 0)]]})
