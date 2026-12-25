class_name CityRoofs extends RefCounted
## What stands on the roofs and hangs on the walls: big letters, tanks, plant, masts, glass roofs,
## ledges with ladders, scaffolding, a cleaning cradle. Things to hook, to stand on, to tear off.

const STEEL := Color(0.40, 0.42, 0.44)
const GALV := Color(0.62, 0.64, 0.66)
const WHITE := Color(1.0, 0.95, 0.86)

static func dress(f: CityFrame) -> void:
	match f.p.id:
		&"tower": _tower(f)
		&"exchange": _exchange(f)
		&"halden": _halden(f)
		&"garage": _garage(f)
		&"lot9": _lot9(f)
		&"shops": _shops(f)
		&"fuel": _fuel(f)

# ================================================================ pieces. Front towards +z, standing on y = 0

static func _has(id: StringName) -> bool: return CityKit.has(id)
static func _n(v: float) -> int: return roundi(v * 100)

## One big letter that stands free.
static func letter(ch: String, h: float, tint: Color, glow := 1.1) -> StringName:
	var id := StringName("let_%s_%d_%s" % [ch, _n(h), tint.to_html(false)])
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"plaster", tint, glow)
	CityWords.write(m, ch, Vector3(0, h / 2, 0.16), h * 0.9, 0.17, 0.32, 1.0, Color(0.16, 0.17, 0.18))
	var w := CityWords.width(ch, h * 0.9) + 0.17 * h * 0.9; m.solid(Vector3(0, h / 2, 0.32), Vector3(w, h, 0.34))
	return CityKit.put(m.piece(id, &"steel", 60.0 * h, 30.0, Vector3i(2, 2, 1)))

## The steel behind the letters: a post, two rails, a strut down to the roof.
static func rack(w: float, h: float) -> StringName:
	var id := StringName("rack_%d_%d" % [_n(w), _n(h)])
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", STEEL)
	m.box(Vector3(0, h / 2 - 0.95, 0), Vector3(0.14, h + 1.9, 0.16), 0.0).bar(Vector3(0, h * 0.8, -0.05), Vector3(0, -1.4, -h * 0.55), 0.11)
	for y in [0.22, 0.52, 0.82]: m.box(Vector3(0, h * y, 0.1), Vector3(w, 0.10, 0.08), 0.0)
	m.solid(Vector3(0, h / 2, 0), Vector3(0.3, h, 0.2)).solid(Vector3(0, h * 0.52, 0.1), Vector3(w, h * 0.7, 0.1))
	return CityKit.put(m.piece(id, &"steel", 90.0 * h, 45.0), &"none")

## A wooden water tank on steel legs.
static func tank() -> StringName:
	if _has(&"rf_tank"): return &"rf_tank"
	var m := CityMesher.new(); m.mat(&"metal", STEEL)
	for x in [-1.05, 1.05]:
		for z in [-1.05, 1.05]: m.block(Vector3(x, 1.2, z), Vector3(0.16, 2.4, 0.16), 0.0)
	for s in 4: m.push(Transform3D(Basis(Vector3.UP, PI / 2 * s), Vector3.ZERO)); m.bar(Vector3(-1.05, 0.15, 1.05), Vector3(1.05, 2.2, 1.05), 0.06); m.box(Vector3(0, 2.38, 1.05), Vector3(2.4, 0.18, 0.14), 0.0); m.pop()
	m.mat(&"wood", Color(0.66, 0.50, 0.38)).tube(Vector3(0, 2.46, 0), Vector3(0, 5.2, 0), 1.62, 1.55, 18, true); m.mat(&"metal", CityKit.DARK)
	for y in [2.75, 3.4, 4.05, 4.75]: m.tube(Vector3(0, y, 0), Vector3(0, y + 0.07, 0), 1.645, 1.645, 18, false)
	m.mat(&"metal", STEEL).tube(Vector3(0, 5.2, 0), Vector3(0, 6.3, 0), 1.74, 0.08, 18, true); m.tube(Vector3(0.9, 0, 0), Vector3(0.9, 2.5, 0), 0.09, 0.09, 6, false)
	m.solid(Vector3(0, 3.85, 0), Vector3(2.75, 2.8, 2.75)).solid(Vector3(0, 5.65, 0), Vector3(1.7, 0.9, 1.7))
	return CityKit.put(m.piece(&"rf_tank", &"wood", 2600.0, 80.0, Vector3i(3, 4, 3)))

## An air plant box with two fans on top.
static func unit() -> StringName:
	if _has(&"rf_unit"): return &"rf_unit"
	var m := CityMesher.new(); m.mat(&"metal", GALV).block(Vector3(0, 1.0, 0), Vector3(3.2, 1.7, 1.9), 0.05)
	m.mat(&"metal", CityKit.DARK).box(Vector3(0, 0.08, 0), Vector3(3.3, 0.16, 1.7), 0.0)
	for x in [-0.8, 0.8]:
		m.mat(&"metal", STEEL).tube(Vector3(x, 1.84, 0), Vector3(x, 2.04, 0), 0.68, 0.68, 14, false); m.mat(&"metal", CityKit.DARK).tube(Vector3(x, 1.84, 0), Vector3(x, 1.90, 0), 0.66, 0.66, 14); m.mat(&"metal", GALV).box(Vector3(x, 1.97, 0), Vector3(1.24, 0.03, 0.16), 0.0).box(Vector3(x, 1.97, 0), Vector3(0.16, 0.03, 1.24), 0.0)
	m.mat(&"metal", STEEL)
	for y in 5: m.box(Vector3(0, 0.55 + y * 0.24, 0.96), Vector3(2.7, 0.09, 0.05), 0.0)
	m.mat(&"metal", CityKit.SAFETY).box(Vector3(1.605, 1.1, 0.4), Vector3(0.012, 0.5, 0.5), 0.0)
	return CityKit.put(m.piece(&"rf_unit", &"steel", 950.0, 60.0, Vector3i(2, 1, 1), 230.0))

## Six metres of air duct on feet.
static func duct(ln := 6.0) -> StringName:
	var id := StringName("rf_duct_%d" % _n(ln))
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", GALV).block(Vector3(0, 0.82, 0), Vector3(ln, 0.75, 0.95), 0.03)
	for i in roundi(ln / 1.5) + 1: m.box(Vector3(-ln / 2 + 0.05 + (ln - 0.1) * i / roundf(ln / 1.5), 0.82, 0), Vector3(0.07, 0.83, 1.03), 0.0)
	m.mat(&"metal", STEEL)
	for x in [-ln * 0.35, ln * 0.35]: m.box(Vector3(x, 0.22, 0), Vector3(0.1, 0.44, 0.9), 0.0)
	return CityKit.put(m.piece(id, &"steel", 70.0 * ln, 35.0, Vector3i(roundi(ln / 1.5), 1, 1), 200.0))

static func vent() -> StringName:
	if _has(&"rf_vent"): return &"rf_vent"
	var m := CityMesher.new(); m.mat(&"metal", GALV).tube(Vector3.ZERO, Vector3(0, 0.9, 0), 0.32, 0.32, 10, false).tube(Vector3(0, 0.95, 0), Vector3(0, 1.45, 0), 0.46, 0.38, 10).tube(Vector3(0, 0.85, 0), Vector3(0, 0.95, 0), 0.34, 0.5, 10, false).box(Vector3(0, 0.05, 0), Vector3(0.95, 0.1, 0.95), 0.0)
	m.solid(Vector3(0, 0.72, 0), Vector3(0.7, 1.44, 0.7))
	return CityKit.put(m.piece(&"rf_vent", &"steel", 70.0, 14.0, Vector3i.ONE, 140.0), &"none")

## A lattice mast with a red lamp on top.
static func mast(h: float) -> StringName:
	var id := StringName("rf_mast_%d" % _n(h))
	if _has(id): return id
	var m := CityMesher.new(); var w := 0.55; var n := roundi(h / 1.5)
	m.mat(&"metal", CityKit.SIGNAL)
	for q in 3:
		var a := TAU * q / 3; var b := TAU * (q + 1) / 3; var pa := Vector3(cos(a), 0, sin(a)) * w; var pb := Vector3(cos(b), 0, sin(b)) * w
		m.bar(pa, pa * 0.45 + Vector3.UP * h, 0.10); m.sun_bar(pa, pa * 0.45 + Vector3.UP * h, 0.12)
		for i in n:
			var k0 := lerpf(1.0, 0.45, float(i) / n); var k1 := lerpf(1.0, 0.45, float(i + 1) / n)
			m.bar((pa if i % 2 == 0 else pb) * k0 + Vector3.UP * h * i / n, (pb if i % 2 == 0 else pa) * k1 + Vector3.UP * h * (i + 1) / n, 0.05)
	m.mat(&"metal", WHITE).tube(Vector3(0, h, 0), Vector3(0, h + 3.2, 0), 0.05, 0.03, 6); m.mat(&"plaster", Color(1.0, 0.13, 0.05), 6.0).box(Vector3(0, h + 0.2, 0), Vector3(0.3, 0.34, 0.3), 0.06)
	m.mat(&"metal", WHITE).tube(Vector3(0.35, h * 0.62, 0.35), Vector3(0.62, h * 0.62, 0.62), 0.7, 0.62, 14); m.tube(Vector3(-0.3, h * 0.80, 0.2), Vector3(-0.62, h * 0.80, 0.42), 0.45, 0.40, 12)
	for q in 5: m.sun(Vector3(0, h * (q + 0.5) / 5.0, 0), Vector3.ONE * 0.36 * (1.0 - 0.1 * q), Basis(Vector3.UP, q * 0.7))
	m.sun(Vector3(0, h + 1.6, 0), Vector3(0.09, 3.2, 0.09)); m.solid(Vector3(0, h / 2, 0), Vector3(0.95, h, 0.95))
	return CityKit.put(m.piece(id, &"steel", 110.0 * h, 60.0, Vector3i(1, roundi(h / 2.5), 1)))

static func dish() -> StringName:
	if _has(&"rf_dish"): return &"rf_dish"
	var m := CityMesher.new(); m.mat(&"metal", STEEL).tube(Vector3.ZERO, Vector3(0, 1.3, 0), 0.14, 0.10, 8).box(Vector3(0, 0.05, 0), Vector3(1.0, 0.1, 1.0), 0.0)
	m.push(Transform3D(Basis(Vector3.RIGHT, 0.85), Vector3(0, 1.75, 0.1))); m.mat(&"metal", WHITE)
	m.lathe(PackedVector2Array([Vector2(1.35, 0.42), Vector2(1.0, 0.20), Vector2(0.55, 0.06), Vector2(0.01, 0.0)]), 18, 0.0, TAU, 80.0).lathe(PackedVector2Array([Vector2(0.01, -0.05), Vector2(0.55, 0.0), Vector2(1.0, 0.14), Vector2(1.37, 0.40), Vector2(1.35, 0.42)]), 18, 0.0, TAU, 80.0)
	m.mat(&"metal", CityKit.DARK).bar(Vector3(0, 0.05, 0), Vector3(0, 0.95, 0), 0.05).box(Vector3(0, 0.98, 0), Vector3(0.16, 0.16, 0.16), 0.0)
	for q in 2: m.sun(Vector3(0, 0.05, 0), Vector3(1.9, 0.12, 1.9), Basis(Vector3.UP, PI / 4 * q))
	m.pop(); m.sun(Vector3(0, 0.7, 0), Vector3(0.2, 1.4, 0.2))
	m.solid(Vector3(0, 1.4, 0.2), Vector3(2.2, 2.0, 1.6))
	return CityKit.put(m.piece(&"rf_dish", &"steel", 240.0, 24.0, Vector3i.ONE, 260.0))

## A ledge of steel on a wall, 1.9 m deep, with a rail and a ladder up to the next one.
static func ledge(up: float, left: bool, w := 5.2) -> StringName:
	var id := StringName("rf_ledge_%d_%d%s" % [_n(up), _n(w), "l" if left else "r"])
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"tread", CityKit.DIM).box(Vector3(0, -0.05, 0.98), Vector3(w, 0.08, 1.9), 0.0); m.mat(&"metal", CityKit.DARK)
	m.box(Vector3(0, -0.10, 1.90), Vector3(w, 0.2, 0.08), 0.0).box(Vector3(0, -0.10, 0.08), Vector3(w, 0.2, 0.08), 0.0)
	for x in [-w / 2 + 0.05, 0.0, w / 2 - 0.05]: m.bar(Vector3(x, -0.12, 1.8), Vector3(x, -1.5, 0.06), 0.08); m.box(Vector3(x, 0.52, 1.88), Vector3(0.06, 1.04, 0.06), 0.0)
	for y in [0.52, 1.04]:
		m.box(Vector3(0, y, 1.88), Vector3(w, 0.05, 0.05), 0.0)
		for x in [-w / 2 + 0.03, w / 2 - 0.03]: m.box(Vector3(x, y, 0.98), Vector3(0.05, 0.05, 1.84), 0.0)
	if up > 0.1:
		var x0 := (-w / 2 + 0.7) * (1.0 if left else -1.0)
		for x in [x0 - 0.26, x0 + 0.26]: m.box(Vector3(x, up / 2, 0.16), Vector3(0.05, up, 0.05), 0.0)
		for i in int(up / 0.42): m.box(Vector3(x0, 0.3 + i * 0.42, 0.16), Vector3(0.5, 0.035, 0.035), 0.0)
	m.solid(Vector3(0, -0.09, 0.98), Vector3(w, 0.18, 1.9)).solid(Vector3(0, 0.52, 1.88), Vector3(w, 1.04, 0.08))
	return CityKit.put(m.piece(id, &"steel", 420.0, 40.0, Vector3i(2, 1, 1)))

## One bay of scaffolding, 7 m wide, a storey high, its deck at y = 0. `cloth`: 0 none, 1 plain, 2 printed.
static func scaffold(h: float, cloth: int) -> StringName:
	var id := StringName("rf_scaf_%d_%d" % [_n(h), cloth])
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", GALV)
	for x in [-3.45, 0.0, 3.45]:
		for z in [0.12, 1.72]: m.box(Vector3(x, h / 2, z), Vector3(0.07, h, 0.07), 0.0)
		m.box(Vector3(x, -0.08, 0.92), Vector3(0.06, 0.06, 1.7), 0.0)
	for y in [-0.08, 0.95]: m.box(Vector3(0, y, 1.72), Vector3(7.0, 0.05, 0.05), 0.0)
	m.box(Vector3(0, 0.5, 1.74), Vector3(7.0, 0.04, 0.04), 0.0); m.bar(Vector3(-3.4, 0.1, 1.77), Vector3(0, h - 0.1, 1.77), 0.05).bar(Vector3(0, 0.1, 1.77), Vector3(3.4, h - 0.1, 1.77), 0.05)
	m.mat(&"wood", Color(0.86, 0.70, 0.48), 0.0, true)
	for i in 4: m.box(Vector3(0, -0.02, 0.30 + i * 0.41), Vector3(6.96, 0.06, 0.38), 0.0)
	m.box(Vector3(0, 0.12, 1.68), Vector3(6.96, 0.2, 0.04), 0.0)
	if cloth > 0:
		m.mat(&"plaster", Color(0.93, 0.91, 0.86) if cloth == 1 else CityKit.SIGNAL, 0.03).box(Vector3(0, h / 2, 1.86), Vector3(6.9, h - 0.1, 0.02), 0.0)
		if cloth == 2: m.mat(&"plaster", Color(0.97, 0.95, 0.90), 0.1); CityWords.write(m, "LOT 9", Vector3(0, h * 0.60, 1.88), 1.9, 0.19); CityWords.write(m, "WE BUILD UP", Vector3(0, h * 0.24, 1.88), 0.62, 0.16)
	m.solid(Vector3(0, -0.06, 0.92), Vector3(7.0, 0.14, 1.7)).solid(Vector3(0, 0.5, 1.74), Vector3(7.0, 1.0, 0.08))
	m.sun(Vector3(0, -0.02, 0.92), Vector3(6.96, 0.06, 1.62))
	for x in [-3.45, 0.0, 3.45]: m.sun(Vector3(x, h / 2, 1.72), Vector3(0.08, h, 0.08))
	if cloth > 0: m.solid(Vector3(0, h / 2, 1.86), Vector3(6.9, h - 0.1, 0.08)).sun(Vector3(0, h / 2, 1.86), Vector3(6.9, h - 0.1, 0.02))
	return CityKit.put(m.piece(id, &"steel", 480.0, 30.0, Vector3i(3, 1, 1)))

## The cradle of the window cleaners, and the arm on the roof it hangs from.
static func cradle(drop: float) -> StringName:
	var id := StringName("rf_cradle_%d" % _n(drop))
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"tread", GALV).box(Vector3(0, 0.05, 0), Vector3(6.0, 0.1, 1.5), 0.0); m.mat(&"metal", CityKit.SAFETY)
	for z in [-0.75, 0.75]: m.box(Vector3(0, 0.35, z), Vector3(6.0, 0.7, 0.05), 0.0); m.box(Vector3(0, 1.05, z), Vector3(6.0, 0.07, 0.07), 0.0)
	for x in [-3.0, 3.0]: m.box(Vector3(x, 0.55, 0), Vector3(0.06, 1.1, 1.5), 0.0)
	m.mat(&"metal", CityKit.DARK)
	for x in [-2.6, 2.6]: m.box(Vector3(x, 1.2, 0), Vector3(0.1, 2.4, 0.1), 0.0).box(Vector3(x, 1.5, 0.0), Vector3(0.5, 0.45, 0.5), 0.03); m.box(Vector3(x, 2.4 + (drop - 2.4) / 2, 0), Vector3(0.035, drop - 2.4, 0.035), 0.0)
	m.solid(Vector3(0, 0.05, 0), Vector3(6.0, 0.14, 1.5)).solid(Vector3(0, 0.55, 0.75), Vector3(6.0, 1.1, 0.08)).solid(Vector3(0, 0.55, -0.75), Vector3(6.0, 1.1, 0.08))
	return CityKit.put(m.piece(id, &"steel", 620.0, 45.0, Vector3i(3, 1, 1)))

static func davit() -> StringName:
	if _has(&"rf_davit"): return &"rf_davit"
	var m := CityMesher.new(); m.mat(&"metal", CityKit.SAFETY)
	for x in [-2.6, 2.6]: m.box(Vector3(x, 1.6, -0.7), Vector3(0.24, 3.2, 0.24), 0.03).bar(Vector3(x, 3.1, -0.7), Vector3(x, 3.3, 1.9), 0.20).bar(Vector3(x, 1.9, -0.7), Vector3(x, 3.15, 0.7), 0.12).box(Vector3(x, 0.15, -0.9), Vector3(0.8, 0.3, 1.8), 0.03)
	m.box(Vector3(0, 0.6, -1.0), Vector3(5.2, 0.14, 0.14), 0.0); m.mat(&"concrete", CityKit.DIM).box(Vector3(0, 0.35, -1.7), Vector3(4.0, 0.7, 0.8), 0.04)
	for x in [-2.6, 2.6]: m.solid(Vector3(x, 1.7, -0.6), Vector3(0.36, 3.4, 0.5)).solid(Vector3(x, 3.2, 0.7), Vector3(0.3, 0.4, 2.6))
	m.solid(Vector3(0, 0.35, -1.7), Vector3(4.0, 0.7, 0.8))
	return CityKit.put(m.piece(&"rf_davit", &"steel", 1400.0, 70.0))

## A sloping field of roof glass, w wide, climbing `rise` over `run` towards -z. Its foot is at z = 0.
static func skylight(w: float, run: float, rise: float, frame := CityKit.TEAL) -> StringName:
	var id := StringName("rf_sky_%d_%d_%d" % [_n(w), _n(run), _n(rise)])
	if _has(id): return id
	var m := CityMesher.new(); var a := atan2(rise, run); var ln := sqrt(run * run + rise * rise)
	m.push(Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, rise / 2, -run / 2))); m.glass(Color(0.62, 0.62, 0.55)).box(Vector3.ZERO, Vector3(w - 0.04, 0.03, ln), 0.0); m.mat(&"metal", frame)
	var n := roundi(w / 1.75)
	for i in n + 1: m.box(Vector3(-w / 2 + 0.04 + (w - 0.08) * i / n, 0.0, 0), Vector3(0.09, 0.18, ln), 0.0)
	for k in 5: m.box(Vector3(0, 0.02, -ln / 2 + 0.05 + (ln - 0.1) * k / 4.0), Vector3(w, 0.12, 0.08), 0.0)
	m.solid(Vector3.ZERO, Vector3(w, 0.14, ln)); m.pop()
	return CityKit.put(m.piece(id, &"glass", w * ln * 30.0, 1.0, Vector3i(roundi(w / 1.4), 1, roundi(ln / 1.4))))

## The three-cornered end of a glass roof: 2 * run wide, rise high in the middle.
static func gable(run: float, rise: float, frame := CityKit.TEAL) -> StringName:
	var id := StringName("rf_gable_%d_%d" % [_n(run), _n(rise)])
	if _has(id): return id
	var m := CityMesher.new(); m.glass(Color(0.62, 0.62, 0.55)).plate(PackedVector2Array([Vector2(-run, 0), Vector2(run, 0), Vector2(0, rise)]), -0.02, 0.02, false); m.mat(&"metal", frame)
	m.box(Vector3(0, 0.05, 0), Vector3(2 * run, 0.12, 0.12), 0.0).bar(Vector3(-run, 0, 0), Vector3(0, rise, 0), 0.12).bar(Vector3(run, 0, 0), Vector3(0, rise, 0), 0.12)
	for i in range(-3, 4): var x := run * i / 4.0; m.box(Vector3(x, rise * (1.0 - absf(x) / run) / 2, 0), Vector3(0.08, rise * (1.0 - absf(x) / run), 0.1), 0.0)
	m.solid(Vector3(0, rise * 0.28, 0), Vector3(run * 1.3, rise * 0.56, 0.12))
	return CityKit.put(m.piece(id, &"glass", 300.0, 1.0, Vector3i(6, 2, 1)))

## The station clock: a round stone frame with a face; the hands are a node of their own.
static func clock() -> StringName:
	if _has(&"rf_clock"): return &"rf_clock"
	var m := CityMesher.new(); var r := 2.0
	m.mat(&"stone", CityKit.PALE).block(Vector3(0, 0.5, 0), Vector3(6.4, 1.0, 1.1), 0.06); m.block(Vector3(0, 1.4, 0), Vector3(5.2, 0.9, 0.9), 0.05)
	for x in [-2.35, 2.35]: m.block(Vector3(x, 2.6, 0), Vector3(0.6, 2.6, 0.8), 0.05); m.box(Vector3(x, 4.05, 0), Vector3(0.85, 0.34, 1.0), 0.05)
	m.tube(Vector3(0, 3.3, -0.42), Vector3(0, 3.3, 0.40), r + 0.32, r + 0.32, 28); m.mat(&"metal", CityKit.BRONZE).tube(Vector3(0, 3.3, 0.40), Vector3(0, 3.3, 0.50), r + 0.14, r + 0.10, 28)
	for s in [1.0, -1.0]:
		m.mat(&"plaster", Color(1.0, 0.93, 0.78), 1.1).tube(Vector3(0, 3.3, s * 0.42), Vector3(0, 3.3, s * 0.52), r, r, 28); m.mat(&"metal", CityKit.DARK)
		for i in 12: var a := TAU * i / 12; m.push(Transform3D(Basis(Vector3.BACK, a), Vector3(0, 3.3, s * 0.53))); m.box(Vector3(0, r - 0.26, 0), Vector3(0.14 if i % 3 == 0 else 0.07, 0.40 if i % 3 == 0 else 0.26, 0.02), 0.0); m.pop()
	m.solid(Vector3(0, 3.3, 0), Vector3(3.6, 3.6, 0.9)).solid(Vector3(0, 3.3, 0), Vector3(3.3, 3.3, 0.88), Basis(Vector3.BACK, PI / 4))
	return CityKit.put(m.piece(&"rf_clock", &"concrete", 6200.0, 160.0, Vector3i(4, 4, 1)))

## A tall sign that stands out from a wall: PARK, from top to bottom, on both sides. Its wall is at x = 0.
static func blade() -> StringName:
	if _has(&"rf_blade"): return &"rf_blade"
	var m := CityMesher.new(); m.mat(&"metal", Color(0.12, 0.26, 0.30)).block(Vector3(1.7, 5.0, 0), Vector3(2.4, 10.4, 0.5), 0.06); m.mat(&"metal", STEEL)
	for y in [1.0, 5.0, 9.0]: m.box(Vector3(0.25, y, 0), Vector3(0.6, 0.22, 0.22), 0.0)
	for s in 2:
		m.push(Transform3D(Basis(Vector3.UP, PI * s), Vector3(1.7, 0, 0))); m.mat(&"plaster", Color(1.0, 0.72, 0.25), 1.6)
		for i in 4: CityWords.write(m, "PARK"[i], Vector3(0, 8.9 - i * 1.85, 0.265), 1.45, 0.19)
		m.quad(Vector3(-0.7, 1.7, 0.265), Vector3(0.7, 1.7, 0.265), Vector3(0.0, 0.7, 0.265), Vector3(0.0, 0.7, 0.265)); m.pop()
	return CityKit.put(m.piece(&"rf_blade", &"steel", 1300.0, 70.0, Vector3i(2, 6, 1)))

# ================================================================ where

static var _f: CityFrame

static func _on(i: int, l: int, k: int) -> PackedInt32Array: return _f.under(i, l, k)

static func put(piece: StringName, l: int, x: float, z: float, turn := 0.0, up := 0.0, tint := Color.WHITE) -> int:
	return _f.put(l, x, z, piece, turn, CityPart.PROP, tint, up)

## A word in big letters along a line; `at` is the middle of the word on the roof, `turn` where it looks.
static func sign_(word: String, l: int, at: Vector3, turn: float, h: float, tint: Color, glow := 1.1, gap := 1.0) -> void:
	var b := Basis(Vector3.UP, turn); var step := h * 0.9 * 5.6 / 6.0 * gap; var n := word.length()
	for i in n:
		if word[i] == " ": continue
		var o := at + b.x * (i - (n - 1) * 0.5) * step
		var r := _f.put(l, o.x, o.z, rack(step, h), turn, CityPart.PROP, Color.WHITE, at.y)
		_f.p.add(letter(word[i], h, tint, glow), Transform3D(b, Vector3(o.x, _f.ys[l] + at.y, o.z)), CityPart.PROP, l, PackedInt32Array([r]))

## A light screen on a roof, on masts of its own.
static func screen(l: int, at: Vector2, turn: float, w: float) -> void:
	var foot := put(CityScreen.stand(w), l, at.x, at.y, turn); var b := Basis(Vector3.UP, turn)
	_f.p.add(CityScreen.piece(w, 0.5), Transform3D(b, Vector3(at.x, _f.ys[l] + w * 0.25 + 1.9, at.y)), CityPart.PROP, l, PackedInt32Array([foot]))

static func _tower(f: CityFrame) -> void:
	_f = f; var t := CityTower.LV; var y := f.ys[t]
	sign_("MERIDIAN", t, Vector3(-3.5, 1.9, 5.7), 0.0, 3.4, WHITE)
	# on the roof of the house, and round it
	var lid: PackedInt32Array = [f.slab[Vector3i(2, t + 1, 1)]]
	f.p.add(mast(13.0), Transform3D(Basis.IDENTITY, f.mid(2, 1, y + 5.05) + Vector3(-1.6, 0, -1.4)), CityPart.PROP, t + 1, lid)
	f.p.add(dish(), Transform3D(Basis(Vector3.UP, 0.7), f.mid(3, 1, y + 5.05) + Vector3(0.6, 0, 1.2)), CityPart.PROP, t + 1, PackedInt32Array([f.slab[Vector3i(3, t + 1, 1)]]))
	for q in [[-14.0, -10.8, 0.0], [-9.6, -10.8, 0.0], [5.0, -11.0, 0.0]]: put(unit(), t, q[0], q[1], q[2])
	put(duct(), t, -11.8, -8.2); put(vent(), t, -15.4, -4.0); put(vent(), t, -15.4, -1.0); put(vent(), t, 0.4, -11.8)
	# the cradle on the south side, hung from the terrace
	var s := CityTower.STEP
	var arm := put(davit(), s, -10.5, 12.6, 0.0)
	f.p.add(cradle(17.0), Transform3D(Basis.IDENTITY, Vector3(-10.5, f.ys[s] + 3.2 - 17.0, 14.0 + 1.75)), CityPart.PROP, 5, PackedInt32Array([arm]))
	for q in [[13.0, -10.0], [13.0, 2.0]]: put(unit(), s, q[0], q[1], PI / 2)
	put(tank(), s, 14.6, -4.0)
	# a light screen over the avenue, on four walls of the third and fourth storey
	var hold := PackedInt32Array()
	for l in [3, 4]: for k in [1, 2]: hold.append(f.wall[Vector4i(CityTower.NX - 1, l, k, CityFrame.E)])
	f.p.add(CityScreen.piece(12.4, 0.95), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(17.5 + 1.95, f.ys[4] + 0.2, 0)), CityPart.PROP, 3, hold, 2)

static func _exchange(f: CityFrame) -> void:
	_f = f; var t := CityExchange.LV
	# a glass roof over the well
	for i in [2, 3]:
		var x := f.mid(i, 0).x
		f.p.add(skylight(7.0, 7.0, 3.0), Transform3D(Basis.IDENTITY, Vector3(x, f.ys[t] + 0.1, 7.0)), CityPart.GLASS, t, _on(i, t, 3))
		f.p.add(skylight(7.0, 7.0, 3.0), Transform3D(Basis(Vector3.UP, PI), Vector3(x, f.ys[t] + 0.1, -7.0)), CityPart.GLASS, t, _on(i, t, 0))
	for e in 2: f.p.add(gable(7.0, 3.0), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-7.0 + 14.0 * e, f.ys[t] + 0.1, 0)), CityPart.GLASS, t, _on(1 + 3 * e, t, 1))
	# the clock over the middle of the front, the name on both sides of it
	var c := f.p.add(clock(), f.side_xf(2, t, 3, CityFrame.S, 0.15, 1.3).translated(Vector3(3.5, 0, 0)), CityPart.WALL, t, PackedInt32Array([f.wall[Vector4i(2, t, 3, CityFrame.S)], f.wall[Vector4i(3, t, 3, CityFrame.S)]]), 1)
	f.p.nodes.append({part = c, node = func() -> Node3D: return CityClock.new(), xf = Transform3D(Basis.IDENTITY, Vector3(0, f.ys[t] + 1.3 + 3.3, 14.15))})
	sign_("UNION", t, Vector3(-11.4, 1.9, 13.4), 0.0, 3.0, WHITE); sign_("EXCHANGE", t, Vector3(12.9, 1.9, 13.4), 0.0, 2.6, WHITE, 1.1, 0.92)
	# ledges with ladders up the north side and the east end
	var ys := [9.2, 13.8, 18.4, 23.0, 27.6]
	for side in [[1, 0, CityFrame.N], [4, 0, CityFrame.N], [5, 3, CityFrame.E], [0, 0, CityFrame.W]]:
		for n in ys.size():
			var l := roundi(ys[n] / 4.6); var w: int = l if l != 3 else 2; var key := Vector4i(side[0], w, side[1], side[2])
			if not f.wall.has(key): continue
			var up := 4.6 if n < ys.size() - 1 else 5.7
			f.p.add(ledge(up, n % 2 == 0), f.side_xf(side[0], l, side[1], side[2], 0.62), CityPart.STAIR, l, PackedInt32Array([f.wall[key]]))
	for q in [[-17.4, -10.0, 0.0], [-13.2, -10.0, 0.0], [16.0, 3.0, PI / 2]]: put(unit(), t, q[0], q[1], q[2])
	put(tank(), t, 16.8, -9.6, 0.4); put(tank(), t, -16.8, 6.4, 1.0); put(duct(), t, -15.2, -7.2); put(vent(), t, 10.0, -10.0); put(vent(), t, 12.0, -10.0); put(vent(), t, -10.6, 8.0)

static func _halden(f: CityFrame) -> void:
	_f = f; var t := CityHalden.LV
	sign_("HALDEN", t, Vector3(0, 1.5, 6.2), 0.0, 4.8, Color(1.0, 0.62, 0.24), 1.5)
	put(tank(), t, -23.5, 0.5, 0.3); put(tank(), t, 23.0, -1.0, 0.8)
	for q in [[-15.0, -3.6, 0.0], [-10.6, -3.6, 0.0], [10.8, -3.6, 0.0]]: put(unit(), t, q[0], q[1], q[2])
	put(duct(), t, -3.6, -4.6); put(duct(), t, 2.6, -4.6)
	for x in [-19.0, -6.4, 7.0, 15.6, 19.0]: put(vent(), t, x, 0.4)

static func _garage(f: CityFrame) -> void:
	_f = f; var t := CityGarage.LV
	screen(t, Vector2(5.0, -14.6), 0.0, 9.6); put(CityStreet.board(0), t, 17.6, 1.0, -PI / 2)
	for q in [[-3.5, 3.0, 0.0], [10.5, 3.0, 0.0]]: put(CityStreet.globe(), t, q[0], q[1], q[2])
	put(unit(), t, -8.0, -13.6); put(unit(), t, -12.4, -13.6); put(vent(), t, -16.0, -13.6)
	var w: Variant = f.wall.get(Vector4i(0, 3, CityGarage.NZ - 1, CityFrame.S))
	if w != null: f.p.add(blade(), Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-18.6, f.ys[2] + 1.2, 17.9)), CityPart.PROP, 2, PackedInt32Array([w]))

static func _lot9(f: CityFrame) -> void:
	_f = f
	# scaffolding up the side of the avenue, and half of the south side
	for q in [[CityFrame.E, [0, 1, 2, 3], 6], [CityFrame.S, [0, 1], 4]]:
		for b: int in q[1]:
			var below := -1
			for l: int in range(1, int(q[2]) + 1):
				var i: int = CityLot9.NX - 1 if q[0] == CityFrame.E else b; var k: int = b if q[0] == CityFrame.E else CityLot9.NZ - 1
				var cloth := 0
				if q[0] == CityFrame.E: cloth = 2 if (b == 1 and l == 4) else (1 if (b * 3 + l * 2) % 5 == 0 else 0)
				var on := PackedInt32Array([below]) if below >= 0 else PackedInt32Array()
				if below < 0: below = f.p.add(_legs(), f.side_xf(i, 0, k, q[0], 0.55), CityPart.STAIR, 0); on = PackedInt32Array([below])
				below = f.p.add(scaffold(4.6, cloth), f.side_xf(i, l, k, q[0], 0.55), CityPart.STAIR, l, on)
	# the work platform on the eighth floor, where the game begins: a tongue of steel to leap from, boards round the edge
	var d := CityLot9.DECK
	f.p.add(tongue(), f.side_xf(3, d, 0, CityFrame.N), CityPart.STAIR, d, f.under(3, d, 0)); f.p.add(kerb(), f.side_xf(3, d, 0, CityFrame.E), CityPart.PROP, d, f.under(3, d, 0))
	for q in [[2, 0, CityFrame.N], [1, 0, CityFrame.N], [3, 1, CityFrame.E], [3, 1, CityFrame.S]]: f.p.add(guard(6.9), f.side_xf(q[0], d, q[1], q[2], -0.12), CityPart.PROP, d, f.under(q[0], d, q[1]))
	for z in [-2.9, 2.9]:
		var x := f.side_xf(3, d, 0, CityFrame.N, -0.12); x.origin += x.basis.x * z; f.p.add(guard(1.1), x, CityPart.PROP, d, f.under(3, d, 0))
	put(flood(), d, -5.6, -4.4, -2.3); put(flood(), d, 12.6, -1.0, -0.9)

## A loading platform that sticks out of a floor: runs out along +z, its plate level with the floor.
static func tongue() -> StringName:
	if _has(&"rf_tongue"): return &"rf_tongue"
	var m := CityMesher.new(); m.mat(&"metal", CityKit.SAFETY)
	for s in [-1.0, 1.0]:
		m.box(Vector3(s * 2.15, -0.17, 2.35), Vector3(0.20, 0.36, 4.7), 0.02)
		for z in [0.12, 1.55, 3.0, 4.55]: m.box(Vector3(s * 2.15, 0.56, z), Vector3(0.07, 1.12, 0.07), 0.0)
		for y in [0.42, 0.78, 1.12]: m.box(Vector3(s * 2.15, y, 2.34), Vector3(0.05, 0.05, 4.5), 0.0)
		m.bar(Vector3(s * 2.0, -0.35, 4.0), Vector3(s * 2.0, -3.6, 0.1), 0.14)
	m.mat(&"metal", CityKit.DARK)
	for z in [0.4, 1.8, 3.2, 4.5]: m.box(Vector3(0, -0.20, z), Vector3(4.1, 0.24, 0.14), 0.0)
	m.mat(&"tread", CityKit.COOL).box(Vector3(0, -0.02, 2.35), Vector3(4.12, 0.06, 4.7), 0.0)
	for i in 14: m.mat(&"plaster", CityKit.SAFETY if i % 2 == 0 else Color(0.03, 0.03, 0.035)).box(Vector3(-1.95 + 0.3 * i, 0.012, 4.5), Vector3(0.3, 0.02, 0.36), 0.0)
	for s in [-1.0, 1.0]: m.mat(&"plaster", Color(0.70, 0.13, 0.03)).box(Vector3(s * 2.16, 0.66, 2.34), Vector3(0.02, 0.62, 2.7), 0.0)
	m.solid(Vector3(0, -0.17, 2.35), Vector3(4.4, 0.36, 4.7)).solid(Vector3(-2.15, 0.56, 2.35), Vector3(0.1, 1.12, 4.6)).solid(Vector3(2.15, 0.56, 2.35), Vector3(0.1, 1.12, 4.6))
	return CityKit.put(m.piece(&"rf_tongue", &"steel", 1400.0, 120.0, Vector3i(2, 1, 2)))

## An edge without boards: a striped sill, low enough to look and to leap over.
static func kerb() -> StringName:
	if _has(&"rf_kerb"): return &"rf_kerb"
	var m := CityMesher.new()
	for i in 14: m.mat(&"plaster", Color(0.80, 0.42, 0.03) if i % 2 == 0 else Color(0.03, 0.03, 0.035)).box(Vector3(-3.25 + 0.5 * i, 0.07, -0.12), Vector3(0.5, 0.14, 0.2), 0.0)
	m.solid(Vector3(0, 0.07, -0.12), Vector3(7.0, 0.14, 0.2))
	return CityKit.put(m.piece(&"rf_kerb", &"wood", 40.0, 10.0, Vector3i(4, 1, 1), 160.0))

## Boards on posts along an open edge.
static func guard(w: float) -> StringName:
	var id := StringName("rf_guard_%d" % roundi(w * 100))
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", GALV); var n := maxi(1, roundi(w / 2.3))
	for i in n + 1: m.box(Vector3(-w / 2 + 0.05 + (w - 0.1) * i / n, 0.6, 0), Vector3(0.05, 1.2, 0.05), 0.0)
	m.mat(&"wood", Color(0.86, 0.70, 0.48), 0.0, true)
	for y in [0.10, 0.62, 1.12]: m.box(Vector3(0, y, -0.045), Vector3(w, 0.18, 0.035), 0.0)
	for i in n: m.mat(&"plaster", Color(0.70, 0.13, 0.03) if i % 2 == 0 else Color(0.62, 0.60, 0.56)).box(Vector3(-w / 2 + w * (i + 0.5) / n, 1.12, -0.066), Vector3(w / n * 0.5, 0.18, 0.01), 0.0)
	m.solid(Vector3(0, 0.6, 0), Vector3(w, 1.2, 0.1))
	return CityKit.put(m.piece(id, &"wood", 9.0 * w, 8.0, Vector3i(n, 1, 1), 160.0))

## A site lamp on three legs: two heads, looking along +z and a little down.
static func flood() -> StringName:
	if _has(&"rf_flood"): return &"rf_flood"
	var m := CityMesher.new().fine(0.09, 0.06); m.mat(&"metal", CityKit.SAFETY)
	for i in 3: m.bar(Vector3(0, 1.3, 0), Vector3(cos(TAU * i / 3) * 0.75, 0.0, sin(TAU * i / 3) * 0.75), 0.05)
	m.tube(Vector3(0, 0.4, 0), Vector3(0, 3.0, 0), 0.05, 0.04, 8).box(Vector3(0, 3.0, 0), Vector3(1.2, 0.06, 0.06), 0.0)
	for x in [-0.4, 0.4]:
		m.push(Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(x, 3.05, 0.05))); m.mat(&"metal", CityKit.DARK).box(Vector3(0, 0, 0.05), Vector3(0.62, 0.42, 0.22), 0.03); m.mat(&"plaster", Color(1.0, 0.93, 0.80), 5.0).box(Vector3(0, 0, 0.165), Vector3(0.52, 0.32, 0.01), 0.0); m.pop()
	m.solid(Vector3(0, 1.5, 0), Vector3(0.5, 3.0, 0.5))
	return CityKit.put(m.piece(&"rf_flood", &"steel", 60.0, 12.0, Vector3i.ONE, 160.0))

## The feet of the scaffolding: the storey on the ground.
static func _legs() -> StringName:
	if _has(&"rf_legs"): return &"rf_legs"
	var m := CityMesher.new(); m.mat(&"metal", GALV)
	for x in [-3.45, 0.0, 3.45]:
		for z in [0.12, 1.72]: m.block(Vector3(x, 2.3, z), Vector3(0.07, 4.6, 0.07), 0.0); m.box(Vector3(x, 0.03, z), Vector3(0.3, 0.06, 0.3), 0.0)
	m.bar(Vector3(-3.4, 0.2, 1.77), Vector3(0, 4.4, 1.77), 0.05).bar(Vector3(3.4, 0.2, 0.08), Vector3(0, 4.4, 0.08), 0.05)
	return CityKit.put(m.piece(&"rf_legs", &"steel", 300.0, 35.0))

static func _shops(f: CityFrame) -> void:
	_f = f
	screen(1, Vector2(-7.0, 3.6), 0.0, 9.6); put(unit(), 1, -10.0, -3.6); put(vent(), 1, -3.0, -4.6)
	put(unit(), 2, -24.0, -3.4); put(duct(), 2, -17.6, -4.6); put(vent(), 2, -19.0, 2.0)
	put(tank(), 3, 17.6, -3.2, 0.5); put(unit(), 3, 10.6, 2.4); put(dish(), 3, 9.2, -3.4, 0.8); put(unit(), 2, 24.4, 2.6); put(vent(), 2, 25.0, -3.6)
	for q in [[5, 1, 1, CityFrame.W, true], [5, 2, 1, CityFrame.W, false]]: f.p.add(ledge(4.6, q[4]), f.side_xf(q[0], q[1], q[2], q[3], 0.24), CityPart.STAIR, q[1], PackedInt32Array([f.wall[Vector4i(q[0], q[1], q[2], q[3])]]))

static func _fuel(f: CityFrame) -> void:
	_f = f
	put(unit(), 1, 3.0, 0.4); put(vent(), 1, -3.4, 0.6); put(vent(), 1, -1.8, 0.6)
