class_name CityStreet extends RefCounted
## What stands along the streets: lamps, traffic lights, trees, benches, fences, signs, a bus stop.
## All of it breaks. One plan in world space, everything on the ground.

const POLE := Color(0.23, 0.25, 0.27)
const LEAF := [Color(0.98, 0.60, 0.15), Color(0.52, 0.52, 0.17), Color(0.96, 0.36, 0.09), Color(0.36, 0.46, 0.15)]
const BARK := Color(0.42, 0.36, 0.32)

static var p: CityPlan
static var lamps := {}                      ## Vector2i(x, z) of a lamp -> its part

static func _has(id: StringName) -> bool: return CityKit.has(id)

# ---- pieces. Front towards +z, standing on y = 0

## A tall street lamp; its arm reaches out towards +z.
static func lamp() -> StringName:
	if _has(&"st_lamp"): return &"st_lamp"
	var m := CityMesher.new(); m.mat(&"concrete", CityKit.PALE).box(Vector3(0, 0.25, 0), Vector3(0.62, 0.5, 0.62), 0.05)
	m.mat(&"metal", POLE).tube(Vector3(0, 0.4, 0), Vector3(0, 8.6, 0), 0.13, 0.08, 8, false).tube(Vector3(0, 0.5, 0), Vector3(0, 1.5, 0), 0.17, 0.16, 8)
	m.bar(Vector3(0, 8.3, 0), Vector3(0, 8.95, 1.1), 0.09).bar(Vector3(0, 8.95, 1.05), Vector3(0, 9.0, 2.5), 0.09).bar(Vector3(0, 7.6, 0), Vector3(0, 8.62, 0.62), 0.05)
	m.box(Vector3(0, 9.02, 2.75), Vector3(0.36, 0.14, 0.95), 0.03); m.mat(&"plaster", CityKit.LAMP, 2.6).box(Vector3(0, 8.94, 2.78), Vector3(0.26, 0.03, 0.75), 0.0)
	m.solid(Vector3(0, 0.25, 0), Vector3(0.62, 0.5, 0.62)).solid(Vector3(0, 4.6, 0), Vector3(0.28, 8.2, 0.28)).solid(Vector3(0, 9.0, 1.8), Vector3(0.36, 0.2, 2.9))
	m.sun(Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6)).sun(Vector3(0, 4.4, 0), Vector3(0.17, 8.0, 0.17)).sun(Vector3(0, 8.63, 0.55), Vector3(0.09, 0.09, 1.3), Basis(Vector3.RIGHT, -0.53)).sun(Vector3(0, 8.99, 2.1), Vector3(0.2, 0.09, 2.2))
	return CityKit.put(m.piece(&"st_lamp", &"steel", 320.0, 45.0))

## Two globes on a shorter post, for the square.
static func globe() -> StringName:
	if _has(&"st_globe"): return &"st_globe"
	var m := CityMesher.new(); m.mat(&"metal", POLE).tube(Vector3.ZERO, Vector3(0, 0.5, 0), 0.24, 0.16, 8).tube(Vector3(0, 0.5, 0), Vector3(0, 4.7, 0), 0.09, 0.07, 8, false)
	m.box(Vector3(0, 4.45, 0), Vector3(1.5, 0.07, 0.07), 0.0)
	for x in [-0.72, 0.72]:
		m.mat(&"metal", POLE).tube(Vector3(x, 4.45, 0), Vector3(x, 4.62, 0), 0.12, 0.14, 8); m.mat(&"plaster", CityKit.LAMP, 2.2)
		var pf := PackedVector2Array()
		for i in 7: var a := -PI / 2 + PI * i / 6; pf.append(Vector2(cos(a) * 0.25, 4.82 + sin(a) * 0.25))
		m.push(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))); m.lathe(pf, 10, 0.0, TAU, 80.0); m.pop()
	m.solid(Vector3(0, 2.4, 0), Vector3(0.24, 4.8, 0.24)).solid(Vector3(0, 4.7, 0), Vector3(2.0, 0.6, 0.45))
	m.sun(Vector3(0, 2.4, 0), Vector3(0.14, 4.7, 0.14)).sun(Vector3(0, 4.45, 0), Vector3(1.5, 0.07, 0.07)).sun(Vector3(0, 0.25, 0), Vector3(0.28, 0.5, 0.28))
	for x in [-0.72, 0.72]: m.sun(Vector3(x, 4.8, 0), Vector3(0.36, 0.42, 0.36))
	return CityKit.put(m.piece(&"st_globe", &"steel", 190.0, 30.0))

## A traffic light on an arm over the road.
static func signal_() -> StringName:
	if _has(&"st_signal"): return &"st_signal"
	var m := CityMesher.new(); m.mat(&"metal", POLE).tube(Vector3.ZERO, Vector3(0, 6.6, 0), 0.16, 0.11, 8).tube(Vector3(0, 0, 0), Vector3(0, 0.4, 0), 0.28, 0.24, 8).bar(Vector3(0, 6.2, 0), Vector3(0, 6.5, 6.2), 0.12)
	for z: float in [0.35, 3.4, 6.0]:
		var y := 3.1 if z < 1.0 else 6.15 + z * 0.02
		m.mat(&"metal", CityKit.DARK).box(Vector3(0, y, z), Vector3(0.34, 1.05, 0.34), 0.04)
		for q in [[0.32, Color(1.0, 0.16, 0.07), 5.0], [0.0, Color(0.5, 0.3, 0.05), 0.0], [-0.32, Color(0.05, 0.3, 0.12), 0.0]]:
			for sx in [-1.0, 1.0]: m.mat(&"plaster", q[1], q[2]).tube(Vector3(sx * 0.15, y + q[0], z), Vector3(sx * 0.185, y + q[0], z), 0.115, 0.115, 8)
	m.solid(Vector3(0, 3.3, 0), Vector3(0.32, 6.6, 0.32)).solid(Vector3(0, 6.3, 3.4), Vector3(0.4, 1.0, 5.8))
	m.sun(Vector3(0, 3.3, 0), Vector3(0.22, 6.6, 0.22)).sun(Vector3(0, 6.35, 3.1), Vector3(0.12, 0.12, 6.2), Basis(Vector3.RIGHT, -0.05))
	for z: float in [0.35, 3.4, 6.0]: m.sun(Vector3(0, 3.1 if z < 1.0 else 6.15 + z * 0.02, z), Vector3(0.33, 1.04, 0.33))
	return CityKit.put(m.piece(&"st_signal", &"steel", 420.0, 50.0))

static func tree(kind: int) -> StringName:
	var id := StringName("st_tree_%d" % kind)
	if _has(id): return id
	var r := RandomNumberGenerator.new(); r.seed = 40 + kind * 7; var m := CityMesher.new(); var h := 3.0 + kind * 0.5
	m.mat(&"tread", CityKit.DIM).box(Vector3(0, 0.01, 0), Vector3(1.7, 0.03, 1.7), 0.0)
	m.mat(&"wood", BARK, 0.0, true).tube(Vector3(0, 0, 0), Vector3(0.06, h, 0.04), 0.20, 0.13, 8, false)
	var tips := []
	for i in 5:
		var a := TAU * i / 5 + r.randf_range(-0.3, 0.3); var tip := Vector3(cos(a) * r.randf_range(1.1, 1.7), h + r.randf_range(0.8, 1.9), sin(a) * r.randf_range(1.1, 1.7))
		m.tube(Vector3(0.05, h - 0.25 - 0.12 * i, 0.03), tip, 0.075, 0.03, 5, false); tips.append(tip)
	m.tube(Vector3(0.06, h, 0.04), Vector3(0.1, h + 2.0, 0), 0.11, 0.04, 6, false); tips.append(Vector3(0.1, h + 2.4, 0)); tips.append(Vector3(0, h + 1.2, 0))
	var heart := Vector3(0.05, h + 1.1, 0)
	for t: Vector3 in tips:
		var s := r.randf_range(1.05, 1.5); CityFoliage.clump(m, t, Vector3(1.0, 0.82, 1.0) * s, 15, 1.25, heart, r)
		m.push(Transform3D(Basis(Vector3(r.randf(), r.randf(), r.randf()).normalized(), r.randf() * TAU).scaled(Vector3(1.0, 0.82, 1.0) * s), t))
		for q in 2: m.sun(Vector3.ZERO, Vector3.ONE * 1.2, Basis(Vector3(1, 1, 0).normalized(), 0.8 * q))
		m.pop()
	for q in 2: CityFoliage.card(m, Vector3(0.3 * q, 0.035 + 0.004 * q, -0.2 * q), Vector3.UP, 3.3, 1.1 * q, Vector3.UP, Color(0.95, 0.95, 0.95, 1.0), 3)
	m.sun(Vector3(0.03, h / 2 + 0.3, 0.02), Vector3(0.24, h + 0.6, 0.24)); m.solid(Vector3(0, h / 2, 0), Vector3(0.36, h, 0.36)).solid(Vector3(0, h + 1.2, 0), Vector3(2.2, 2.4, 2.2))
	return CityKit.put(m.piece(id, &"wood", 380.0, 35.0))

static func bench() -> StringName:
	if _has(&"st_bench"): return &"st_bench"
	var m := CityMesher.new().fine(0.1, 0.1); m.mat(&"concrete", CityKit.PALE)
	for x in [-0.8, 0.8]: m.box(Vector3(x, 0.21, 0), Vector3(0.16, 0.42, 0.55), 0.03)
	m.mat(&"wood", Color(0.9, 0.78, 0.62), 0.0, true)
	for z in [-0.18, 0.0, 0.18]: m.box(Vector3(0, 0.45, z), Vector3(2.1, 0.06, 0.15), 0.0)
	for y in [0.68, 0.86]: m.box(Vector3(0, y, -0.28), Vector3(2.1, 0.13, 0.05), 0.0)
	m.mat(&"metal", POLE)
	for x in [-0.8, 0.8]: m.box(Vector3(x, 0.68, -0.25), Vector3(0.06, 0.55, 0.05), 0.0)
	m.solid(Vector3(0, 0.24, 0), Vector3(2.1, 0.48, 0.55)).solid(Vector3(0, 0.72, -0.27), Vector3(2.1, 0.45, 0.08))
	return CityKit.put(m.piece(&"st_bench", &"wood", 180.0, 22.0, Vector3i.ONE, 110.0))

## A long concrete trough with a hedge in it.
static func planter() -> StringName:
	if _has(&"st_planter"): return &"st_planter"
	var m := CityMesher.new(); m.mat(&"board", CityKit.PALE)
	for z in [-0.6, 0.6]: m.box(Vector3(0, 0.36, z), Vector3(4.0, 0.72, 0.16), 0.03)
	for x in [-1.92, 1.92]: m.box(Vector3(x, 0.36, 0), Vector3(0.16, 0.72, 1.1), 0.03)
	m.mat(&"dirt").box(Vector3(0, 0.55, 0), Vector3(3.7, 0.1, 1.05), 0.0); m.mat(&"leaves", Color(0.16, 0.20, 0.09)).box(Vector3(0, 0.92, 0), Vector3(3.5, 0.75, 0.8), 0.1)
	var r := RandomNumberGenerator.new(); r.seed = 5; CityFoliage.hedge(m, Vector3(0, 0.98, 0), Vector3(3.7, 0.86, 0.96), Color(0.36, 0.48, 0.17), r)
	m.solid(Vector3(0, 0.36, 0), Vector3(4.0, 0.72, 1.36))
	return CityKit.put(m.piece(&"st_planter", &"concrete", 1900.0, 90.0, Vector3i(3, 1, 1)))

static func small(kind: StringName) -> StringName:
	var id := StringName("st_" + kind)
	if _has(id): return id
	var m := CityMesher.new().fine(0.12, 0.07); var mass := 60.0; var hp := 15.0; var stuff := &"steel"; var size := Vector3(0.3, 1.0, 0.3)
	match kind:
		&"bollard":
			m.mat(&"metal", CityKit.DIM).tube(Vector3.ZERO, Vector3(0, 0.95, 0), 0.11, 0.11, 10); m.mat(&"plaster", CityKit.LAMP, 1.8).tube(Vector3(0, 0.80, 0), Vector3(0, 0.86, 0), 0.114, 0.114, 10, false); size = Vector3(0.24, 0.95, 0.24)
		&"bin":
			m.mat(&"metal", CityKit.TEAL).tube(Vector3(0, 0.05, 0), Vector3(0, 0.92, 0), 0.27, 0.31, 10).tube(Vector3(0, 0.92, 0), Vector3(0, 1.02, 0), 0.33, 0.33, 10); m.mat(&"metal", CityKit.DARK).tube(Vector3(0, 1.02, 0), Vector3(0, 1.03, 0), 0.2, 0.2, 10); size = Vector3(0.6, 1.02, 0.6)
		&"hydrant":
			m.mat(&"metal", CityKit.SIGNAL).tube(Vector3.ZERO, Vector3(0, 0.62, 0), 0.13, 0.12, 10).tube(Vector3(0, 0, 0), Vector3(0, 0.08, 0), 0.2, 0.2, 10).tube(Vector3(0, 0.62, 0), Vector3(0, 0.78, 0), 0.16, 0.05, 10).tube(Vector3(-0.24, 0.46, 0), Vector3(0.24, 0.46, 0), 0.07, 0.07, 8).tube(Vector3(0, 0.40, 0), Vector3(0, 0.40, 0.22), 0.09, 0.09, 8); mass = 120.0; size = Vector3(0.36, 0.78, 0.36)
		&"meter":
			m.mat(&"metal", POLE).tube(Vector3.ZERO, Vector3(0, 1.05, 0), 0.04, 0.04, 6).box(Vector3(0, 1.22, 0), Vector3(0.2, 0.36, 0.14), 0.05); m.mat(&"plaster", Color(0.5, 0.8, 0.6), 1.0).box(Vector3(0, 1.28, 0.072), Vector3(0.12, 0.08, 0.01), 0.0); mass = 30.0; size = Vector3(0.16, 1.4, 0.16)
		&"cabinet":
			m.mat(&"concrete", CityKit.PALE).box(Vector3(0, 0.08, 0), Vector3(1.3, 0.16, 0.6), 0.02); m.mat(&"metal", Color(0.44, 0.50, 0.46)).box(Vector3(0, 0.78, 0), Vector3(1.2, 1.3, 0.5), 0.04); m.mat(&"metal", CityKit.DARK).box(Vector3(0, 0.78, 0.255), Vector3(0.02, 1.2, 0.01), 0.0).box(Vector3(0.1, 0.8, 0.26), Vector3(0.05, 0.2, 0.03), 0.0); m.mat(&"metal", CityKit.SAFETY).box(Vector3(-0.3, 1.1, 0.255), Vector3(0.2, 0.2, 0.01), 0.0); mass = 260.0; hp = 30.0; size = Vector3(1.25, 1.43, 0.55)
		&"sign":
			m.mat(&"metal", CityKit.DIM).tube(Vector3.ZERO, Vector3(0, 3.0, 0), 0.04, 0.04, 6); m.mat(&"metal", Color(0.85, 0.12, 0.07)).tube(Vector3(0, 2.65, 0.05), Vector3(0, 2.65, 0.075), 0.40, 0.40, 16); m.mat(&"plaster", Color(0.95, 0.95, 0.93), 0.1).box(Vector3(0, 2.65, 0.08), Vector3(0.52, 0.13, 0.012), 0.0); mass = 40.0; size = Vector3(0.14, 3.0, 0.14)
		&"cone":
			m.mat(&"plaster", CityKit.SIGNAL).tube(Vector3(0, 0.03, 0), Vector3(0, 0.72, 0), 0.17, 0.03, 10).box(Vector3(0, 0.02, 0), Vector3(0.42, 0.04, 0.42), 0.0); m.mat(&"plaster", Color(0.95, 0.95, 0.93)).tube(Vector3(0, 0.34, 0), Vector3(0, 0.46, 0), 0.113, 0.090, 10, false); mass = 6.0; hp = 2.0; stuff = &"plaster"; size = Vector3(0.36, 0.72, 0.36)
	m.solid(Vector3(0, size.y / 2, 0), size)
	return CityKit.put(m.piece(id, stuff, mass, hp, Vector3i.ONE, 90.0))

## Three metres of site fence: ribbed sheets on posts, painted.
static func hoard(tint: Color) -> StringName:
	var id := StringName("st_hoard_" + tint.to_html(false))
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"corrugated", tint).box(Vector3(0, 1.28, 0), Vector3(2.96, 2.3, 0.05), 0.0); m.mat(&"metal", CityKit.DIM)
	for x in [-1.46, 0.0, 1.46]: m.box(Vector3(x, 1.25, -0.08), Vector3(0.08, 2.5, 0.08), 0.0)
	for y in [0.35, 2.2]: m.box(Vector3(0, y, -0.06), Vector3(2.96, 0.08, 0.06), 0.0)
	for x in [-1.46, 1.46]: m.mat(&"concrete", CityKit.DIM).box(Vector3(x, 0.12, -0.35), Vector3(0.4, 0.24, 0.9), 0.02)
	m.solid(Vector3(0, 1.25, -0.03), Vector3(2.96, 2.5, 0.12))
	return CityKit.put(m.piece(id, &"steel", 140.0, 22.0, Vector3i(2, 1, 1)))

## Park railing, 3 m.
static func fence() -> StringName:
	if _has(&"st_fence"): return &"st_fence"
	var m := CityMesher.new(); m.mat(&"metal", CityKit.DARK)
	for i in 11: m.box(Vector3(-1.5 + i * 0.3, 0.68, 0), Vector3(0.035, 1.25, 0.035), 0.0)
	for x in [-1.5, 1.5]: m.box(Vector3(x, 0.72, 0), Vector3(0.09, 1.44, 0.09), 0.0)
	for y in [0.18, 1.22]: m.box(Vector3(0, y, 0), Vector3(3.0, 0.05, 0.05), 0.0)
	m.solid(Vector3(0, 0.7, 0), Vector3(3.0, 1.4, 0.08))
	m.sun(Vector3(0, 1.22, 0), Vector3(3.0, 0.06, 0.06))
	for x in [-1.5, 1.5]: m.sun(Vector3(x, 0.72, 0), Vector3(0.09, 1.44, 0.09))
	return CityKit.put(m.piece(&"st_fence", &"steel", 60.0, 16.0, Vector3i.ONE, 130.0))

static func shelter() -> StringName:
	if _has(&"st_shelter"): return &"st_shelter"
	var m := CityMesher.new().fine(0.1, 0.2); m.mat(&"metal", POLE)
	for x in [-2.4, 0.0, 2.4]: m.box(Vector3(x, 1.3, -0.7), Vector3(0.1, 2.6, 0.1), 0.0)
	for x in [-2.4, 2.4]: m.box(Vector3(x, 1.3, 0.6), Vector3(0.1, 2.6, 0.1), 0.0)
	m.box(Vector3(0, 2.68, 0.05), Vector3(5.4, 0.16, 1.9), 0.04); m.mat(&"plaster", CityKit.LAMP, 1.8).box(Vector3(0, 2.59, 0.1), Vector3(4.4, 0.03, 0.12), 0.0)
	m.mat(&"wood", Color(0.9, 0.78, 0.62), 0.0, true).box(Vector3(-0.4, 0.5, -0.4), Vector3(3.2, 0.07, 0.42), 0.0); m.glass().box(Vector3(-1.2, 1.4, -0.7), Vector3(2.2, 2.0, 0.03), 0.0).box(Vector3(1.2, 1.4, -0.7), Vector3(2.2, 2.0, 0.03), 0.0)
	m.mat(&"metal", CityKit.DARK).box(Vector3(2.4, 1.35, -0.05), Vector3(0.14, 1.9, 1.15), 0.0); m.mat(&"plaster", Color(0.95, 0.62, 0.22), 1.2).box(Vector3(2.48, 1.35, -0.05), Vector3(0.02, 1.7, 1.0), 0.0); m.mat(&"plaster", Color(0.12, 0.16, 0.2), 0.2).box(Vector3(2.492, 1.1, -0.05), Vector3(0.012, 0.9, 0.6), 0.0)
	m.solid(Vector3(0, 1.3, -0.7), Vector3(4.9, 2.6, 0.12)).solid(Vector3(0, 2.68, 0.05), Vector3(5.4, 0.18, 1.9)).solid(Vector3(2.4, 1.3, 0), Vector3(0.16, 2.6, 1.3))
	return CityKit.put(m.piece(&"st_shelter", &"steel", 900.0, 55.0))

## A kiosk with a striped awning.
static func kiosk(tint: Color) -> StringName:
	var id := StringName("st_kiosk_" + tint.to_html(false))
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", Color(0.30, 0.34, 0.34)).block(Vector3(0, 0.55, 0), Vector3(3.2, 1.1, 2.2), 0.05).block(Vector3(0, 1.75, -1.0), Vector3(3.2, 1.4, 0.16), 0.02)
	for x in [-1.52, 1.52]: m.block(Vector3(x, 1.75, 0), Vector3(0.16, 1.4, 2.2), 0.02)
	m.mat(&"wood", Color(0.9, 0.8, 0.66), 0.0, true).box(Vector3(0, 1.12, 1.05), Vector3(3.1, 0.07, 0.7), 0.0)
	m.mat(&"metal", CityKit.DARK).block(Vector3(0, 2.56, 0), Vector3(3.6, 0.24, 2.6), 0.05); m.mat(&"plaster", CityKit.LAMP, 1.8).box(Vector3(0, 2.42, 0.3), Vector3(2.4, 0.03, 0.14), 0.0)
	for i in 8: m.mat(&"plaster", tint if i % 2 == 0 else Color(0.94, 0.92, 0.88)).quad(Vector3(-1.6 + i * 0.4, 2.45, 1.3), Vector3(-1.2 + i * 0.4, 2.45, 1.3), Vector3(-1.2 + i * 0.4, 2.0, 2.3), Vector3(-1.6 + i * 0.4, 2.0, 2.3)).quad(Vector3(-1.6 + i * 0.4, 2.0, 2.3), Vector3(-1.2 + i * 0.4, 2.0, 2.3), Vector3(-1.2 + i * 0.4, 2.43, 1.3), Vector3(-1.6 + i * 0.4, 2.43, 1.3))
	for i in 7: m.mat(&"plaster", [Color(0.8, 0.3, 0.2), Color(0.9, 0.85, 0.7), Color(0.25, 0.4, 0.5), Color(0.85, 0.6, 0.2)][i % 4]).box(Vector3(-1.2 + i * 0.4, 1.8, -0.9), Vector3(0.3, 0.42, 0.04), 0.0)
	return CityKit.put(m.piece(id, &"steel", 1300.0, 70.0, Vector3i(3, 2, 2)))

## A billboard on two legs, 9 x 4.5 m. kind 0 to 2: what is painted on it.
static func board(kind: int) -> StringName:
	var id := StringName("st_board_%d" % kind)
	if _has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", POLE)
	for x in [-3.0, 3.0]: m.block(Vector3(x, 2.6, -0.2), Vector3(0.34, 5.2, 0.34), 0.0).bar(Vector3(x, 0.1, -2.2), Vector3(x, 5.4, -0.3), 0.14)
	m.block(Vector3(0, 7.4, -0.12), Vector3(9.4, 4.9, 0.24), 0.04); m.mat(&"tread", CityKit.DIM).box(Vector3(0, 4.85, 0.45), Vector3(9.0, 0.06, 0.8), 0.0)
	CityWords.picture(m, kind, Vector3(0, 7.4, 0.012), Vector2(9.0, 4.5))
	m.mat(&"metal", CityKit.DARK)
	for x in [-3.2, 0.0, 3.2]: m.bar(Vector3(x, 4.9, 0.8), Vector3(x, 5.1, 1.3), 0.06); m.mat(&"plaster", CityKit.LAMP, 2.0).box(Vector3(x, 5.18, 1.3), Vector3(0.5, 0.06, 0.16), 0.0); m.mat(&"metal", CityKit.DARK)
	return CityKit.put(m.piece(id, &"steel", 1500.0, 80.0, Vector3i(4, 2, 1)))

## A cable that sags between two points, with small lamps on it when `lit`.
static func cable(ln: float, sag: float, lit := true) -> StringName:
	var id := StringName("st_cable_%d_%d_%d" % [roundi(ln * 10), roundi(sag * 10), int(lit)])
	if _has(id): return id
	var m := CityMesher.new(); var n := maxi(6, roundi(ln / 1.8)); var at := func(i: float) -> Vector3: var t := i / n * 2.0 - 1.0; return Vector3(ln / 2 * t, -sag * (1.0 - t * t), 0)
	for i in n:
		m.mat(&"metal", CityKit.DARK).bar(at.call(i), at.call(i + 1), 0.03)
		if lit and i > 0: m.mat(&"plaster", CityKit.LAMP, 3.0).box((at.call(i) as Vector3) - Vector3(0, 0.12, 0), Vector3(0.13, 0.16, 0.13), 0.03)
	return CityKit.put(m.piece(id, &"steel", 20.0, 5.0, Vector3i.ONE, 170.0), &"none")

# ---- where

## Vents that blow you up: x, y, z, how wide, how high. In the middle of the square; behind Halden Court,
## up to its gate; beside the railway, up to the line; in the alley between the shops, up to the roofs.
const VENTS := [[-2.0, 0.12, 22.0, 2.7, 14.0], [79.5, 0.12, 25.0, 2.5, 17.4], [62.5, 0.12, -17.6, 2.2, 12.6], [82.5, 0.12, 95.0, 2.0, 14.6]]
## Stalls on the square, a running jump apart: x, z, turn, what is sold, stripes.
const MARKET := [
	[-9.5, 46.0, PI, 0, Color(0.10, 0.34, 0.16)], [0.0, 46.4, PI, 1, Color(0.86, 0.50, 0.05)], [9.5, 46.0, PI, 2, Color(0.60, 0.09, 0.06)],
	[-19.5, -3.4, 0.0, 2, Color(0.12, 0.26, 0.42)], [-10.0, -3.8, 0.0, 0, Color(0.70, 0.16, 0.07)], [9.5, -3.8, 0.0, 1, Color(0.10, 0.36, 0.34)], [19.0, -3.4, 0.0, 0, Color(0.86, 0.50, 0.05)],
]

static func put(piece: StringName, x: float, z: float, turn := 0.0, tint := Color.WHITE, y := 0.12, role := CityPart.PROP) -> int:
	return p.add(piece, Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z)), role, 0, PackedInt32Array(), 1, tint)

static func light(x: float, z: float, turn: float) -> void: lamps[Vector2i(roundi(x), roundi(z))] = put(lamp(), x, z, turn)

static func string_(a: Vector2, b: Vector2, h := 8.4, sag := 1.3, lit := true) -> void:
	var on := PackedInt32Array()
	for q in [a, b]:
		var k := Vector2i(roundi(q.x), roundi(q.y))
		if lamps.has(k): on.append(lamps[k])
	if on.is_empty(): return
	var d := b - a; var c := (a + b) / 2
	p.add(cable(d.length(), sag, lit), Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(c.x, h, c.y)), CityPart.TRIM, 0, on, on.size())

static func make() -> CityPlan:
	p = CityPlan.new(); p.id = &"street"; p.title = "The streets"; lamps.clear()
	var n := 0.0; var e := PI / 2; var s := PI; var w := -PI / 2            # arm towards +z, +x, -z, -x
	for z in [-14, 12, 38, -78, -104, 92, 110]: light(32, z, e); light(-32, z, w)
	for z in [1, 26, 52, -112, 100]: light(56, z, w)
	for z in [2, 52, -78, -104, 100]: light(-56, z, e)
	for x in [-110, -84, -62, -22, 4, 28, 88, 112]: light(x, -67.4, n)
	for x in [-104, -74, -22, 4, 72, 98]: light(x, 56.8, n)
	for x in [-112, -88, -62, -14, 14, 62, 86, 110]: light(x, 81.4, s)
	for x in [70, 96]: light(x, -17.6, s)
	# strings of lamps over the avenues beside the square
	string_(Vector2(32, 12), Vector2(56, 1)); string_(Vector2(32, 38), Vector2(56, 26)); string_(Vector2(32, 38), Vector2(56, 52)); string_(Vector2(32, 12), Vector2(56, 26))
	string_(Vector2(-32, 12), Vector2(-56, 2)); string_(Vector2(-32, 38), Vector2(-56, 52)); string_(Vector2(4, 56.8), Vector2(14, 81.4)); string_(Vector2(-22, 56.8), Vector2(-14, 81.4)); string_(Vector2(72, 56.8), Vector2(62, 81.4))
	# traffic lights
	for q in [[-31.6, -45.2, w], [31.6, -67.6, e], [-56.4, 56.6, e], [31.6, 56.6, e], [-31.6, 81.4, w], [56.4, 81.4, w], [56.4, -18.2, w], [-56.4, -67.4, e]]: put(signal_(), q[0], q[1], q[2])
	# the square: globes round the wheel, trees, benches
	for i in 8: var a := TAU * (i + 0.5) / 8; put(globe(), -2 + cos(a) * 17.5, 22 + sin(a) * 17.5, a)
	for q in [[30.4, -7.5], [30.4, 15], [30.4, 22], [30.4, 40], [30.4, 47], [-30.4, -4], [-30.4, 4], [-30.4, 15], [-30.4, 47], [-30.4, 54], [-13, 55.4], [13.5, 55.4]]: put(tree(int(absf(q[1])) % 3), q[0], q[1], q[0] + q[1], LEAF[int(absf(q[0] + q[1])) % 4])
	for q in [[28.2, 18.5, w], [28.2, 43.5, w], [-28.2, 0, e], [-28.2, 50.5, e], [0, 54.8, s], [-6, 54.8, s], [18, -13.4, n], [-10, -13.4, n]]: put(bench(), q[0], q[1], q[2])
	for q in [[-15, -11.2, 0.0], [12, -11.2, 0.0], [22, 13.5, 0.0], [21, 31, 0.0]]: put(planter(), q[0], q[1], q[2])
	for i in 9: put(small(&"bollard"), -26 + i * 6.5, 57.0)
	for i in 6: put(small(&"bollard"), 32.2, -6.0 + i * 2.4); put(small(&"bollard"), -32.2, -10.0 + i * 2.4)
	put(kiosk(CityKit.SIGNAL), 23.5, 22.5, w); put(kiosk(CityKit.TEAL), -20, 49.5, PI * 0.8)
	for q in VENTS: CityDraft.add(p, Vector3(q[0], q[1], q[2]), q[3], q[4])
	for q in MARKET: CityCloths.add_stall(p, q[0], q[1], q[2], q[3], q[4])
	put(shelter(), 57.4, 41, w); put(shelter(), -57.4, -6, e)
	# trees elsewhere
	for q in [[-22, 92], [-14, 97], [-24, 104], [-10, 108], [-18, 113], [-8, 89], [10, 90], [19, 95], [26, 103], [12, 106], [22, 114], [8, 115], [-112, -120], [-100, -116], [-88, -121], [-76, -115], [-66, -120], [-112, -94], [-106, -84], [-113, -78], [83.6, 0], [83.6, -10], [83.6, 26], [83.6, 40], [83.6, 50], [-58, -100], [-58, -88], [-112, 60.0 - 6], [62, 112], [80, 116], [104, 112]]: put(tree(int(absf(q[0])) % 3), q[0], q[1], q[0] * 3 + q[1], LEAF[int(absf(q[0] * 2 + q[1])) % 4])
	for q in [[-16, 88, n], [16, 88, n], [-20, 117.0 - 6, e], [8, 98, e], [-104, -90, e], [90, -14.6, n], [104, -14.6, n]]: put(bench(), q[0], q[1], q[2])
	for x in range(-3, 4):
		if x != 0: put(fence(), x * 4.4 - (9 if x < 0 else -9) * 0.3, 84.2, 0.0)
	for i in 8: put(fence(), 87.5 + i * 3.6, 16.6, 0.0)
	# Lot 9 behind its fence, with ways in
	var paints := [Color(0.80, 0.80, 0.78), CityKit.OCHRE, Color(0.80, 0.80, 0.78), Color(0.30, 0.40, 0.42)]
	for i in 12:
		if i not in [4, 5, 9]: put(hoard(paints[i % 4]), -100.5 + i * 3.0, 10.6, s)
		if i not in [2, 7, 8]: put(hoard(paints[(i + 1) % 4]), -100.5 + i * 3.0, 51.0, n)
	for i in 13:
		if i not in [5, 6]: put(hoard(paints[(i + 2) % 4]), -102.3, 12.5 + i * 3.0, w)
	for q in [[-57, 11.5], [-56.6, 13], [-56.8, 47], [-55.4, 24], [-55.4, 28.5], [44, 9], [41, 19], [38.8, 11.4]]: put(small(&"cone"), q[0], q[1], 0.0, Color.WHITE, 0.12 if q[0] < -55.0 else 0.0)
	# small things along the curbs
	for q in [[&"hydrant", 32.3, 4], [&"hydrant", -32.3, 26], [&"hydrant", 56.0, 10], [&"hydrant", -56.0, 40], [&"hydrant", -40, 81.2], [&"hydrant", 30.0, -67.6], [&"bin", 31.6, 10], [&"bin", 31.6, 44], [&"bin", -31.6, 8], [&"bin", -31.6, 51], [&"bin", 57.6, 45], [&"bin", -14.5, -46], [&"bin", 14.5, -46], [&"cabinet", 57, 20], [&"cabinet", -57.4, 8], [&"cabinet", -30.2, -40.8], [&"cabinet", 31, -70], [&"cabinet", -57, -70], [&"sign", 32.4, -16], [&"sign", -32.4, 55], [&"sign", 56, 57], [&"sign", -56, 55], [&"sign", 56, -44.0 + 1.2], [&"sign", -56, -42.8]]:
		put(small(q[0]), q[1], q[2], e if q[1] < 0 else w)
	for i in 6: put(small(&"meter"), 32.4, 17.0 + i * 6.2, e); put(small(&"meter"), 55.8, 5.5 + i * 6.2, w); put(small(&"meter"), -32.4, 14.5 + i * 6.2, w)
	# billboards
	put(board(0), -111, 3, e * 0.86); put(board(1), 113.0, 60.0 - 5.0, -2.3); put(board(2), -46.0 - 14.0, 112, 2.5)
	p.measure()
	return p
