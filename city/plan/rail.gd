class_name CityRail extends RefCounted
## The viaduct: T-shaped piers each 14 m, box deck in 7 m lengths, rails on sleepers.
## Its plan is in world space. The stretch inside the station belongs to the station's plan.

const STEP := 7.0

static func pier() -> StringName:
	var id := &"ra_pier"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := CityLayout.RAIL_Y - 1.15
	m.mat(&"concrete", CityKit.PALE)
	m.block(Vector3(0, h / 2 - 0.5, 0), Vector3(1.5, h - 1.0, 2.2), 0.14)
	m.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO))
	m.plate(PackedVector2Array([Vector2(-1.1, h - 2.3), Vector2(1.1, h - 2.3), Vector2(3.1, h - 0.8), Vector2(3.1, h), Vector2(-3.1, h), Vector2(-3.1, h - 0.8)]), -0.85, 0.85)
	m.pop()
	m.solid(Vector3(0, h - 0.55, 0), Vector3(1.7, 1.1, 6.0)).solid(Vector3(0, h - 1.5, 0), Vector3(1.7, 1.4, 3.6))
	m.mat(&"concrete", CityKit.WARM).box(Vector3(0, 0.35, 0), Vector3(2.1, 0.7, 2.8), 0.08)
	return CityKit.put(m.sun_solid().piece(id, &"concrete", 14000.0, 420.0, Vector3i(1, 6, 3)))

static func deck(ground := true) -> StringName:
	var id := &"ra_deck" if ground else &"ra_track"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var l := STEP + 0.06; var y := -0.35                 # y = 0 is the top of the rail
	if ground:
		m.mat(&"concrete", CityKit.PALE)
		m.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO))
		m.plate(PackedVector2Array([Vector2(-1.7, y - 1.15), Vector2(1.7, y - 1.15), Vector2(2.1, y - 0.45), Vector2(3.4, y - 0.25), Vector2(3.4, y), Vector2(-3.4, y), Vector2(-3.4, y - 0.25), Vector2(-2.1, y - 0.45)]), -l / 2, l / 2)
		m.pop()
		m.solid(Vector3(0, y - 0.2, 0), Vector3(l, 0.4, 6.8)).solid(Vector3(0, y - 0.75, 0), Vector3(l, 0.8, 3.8))
		for s in [-1.0, 1.0]: m.mat(&"concrete", CityKit.WARM).block(Vector3(0, y + 0.42, s * 3.26), Vector3(l, 0.95, 0.24), 0.04)
	m.mat(&"gravel", CityKit.WARM).box(Vector3(0, y + 0.06, 0), Vector3(l, 0.12, 3.2), 0.0)
	m.mat(&"concrete", CityKit.DIM)
	for i in 10: m.box(Vector3(-STEP / 2 + 0.35 + i * 0.7, y + 0.12, 0), Vector3(0.26, 0.18, 2.5), 0.0)
	m.mat(&"steel", Color(0.9, 0.86, 0.8))
	for s in [-1.0, 1.0]: m.box(Vector3(0, -0.08, s * 0.75), Vector3(l, 0.16, 0.08), 0.0)
	m.mat(&"metal", CityKit.SIGNAL).box(Vector3(0, y + 0.42, 1.75), Vector3(l, 0.12, 0.16), 0.0)
	m.solid(Vector3(0, y + 0.10, 0), Vector3(l, 0.22, 3.2))
	return CityKit.put(m.sun_solid().piece(id, &"concrete", 16000.0 if ground else 1500.0, 260.0, Vector3i(5, 1, 4)))

static func make() -> CityPlan:
	var p := CityPlan.new(); p.id = &"viaduct"; p.title = "The viaduct"; p.bay = Vector2(STEP * 2, 6.8); p.storey_h = CityLayout.RAIL_Y
	var ex := CityLayout.EXCHANGE; var half := CityExchange.NX * CityExchange.B / 2 + 0.7
	var s := -35 * STEP; var piers := {}
	var idx := 0
	while s < 30 * STEP:
		var c := CityLayout.rail_at(s)
		if idx % 2 == 1 and absf(c.x - ex.x) > half + 0.6:
			var d := CityLayout.rail_dir(s); var at := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), Vector3(c.x, 0, c.z))
			piers[idx] = p.add(pier(), at, CityPart.COLUMN, 0, PackedInt32Array(), 1, Color.WHITE, &"pier")
		s += STEP; idx += 1
	s = -35 * STEP; idx = 0
	while s < 29 * STEP:
		var m := s + STEP / 2; var c := CityLayout.rail_at(m); var d := CityLayout.rail_dir(m)
		if absf(c.x - ex.x) < half: s += STEP; idx += 1; continue            # that stretch is the station's own
		var on := PackedInt32Array()
		for q in [idx, idx + 1]:
			if piers.has(q): on.append(piers[q])
		p.add(deck(), Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), c), CityPart.SLAB, 1, on, 1, Color.WHITE, &"track")
		s += STEP; idx += 1
	p.measure()
	return p
