class_name CityWater extends RefCounted
## The water tower on Foundry Square: four legs, a ring of walkway, a round tank. About 30 m tall.

const LEG := 16.0                       # height of the legs
const SPREAD := 5.0                     # legs at (+-SPREAD, +-SPREAD) on the ground
const HEAD := 4.0                       # and here at the tank
const R := 6.2
const TANK := 8.0

static func leg(low: bool) -> StringName:
	var id := &"wt_leg_low" if low else &"wt_leg_high"
	if CityKit.has(id): return id
	# one leg of the +x +z corner, half its height, leaning in
	var m := CityMesher.new(); var d := (SPREAD - HEAD) / LEG; var h := LEG / 2
	m.mat(&"metal", CityKit.COOL)
	m.tube(Vector3.ZERO, Vector3(-d * h, h, -d * h), 0.46, 0.46, 12)
	m.tube(Vector3(-d * h * 0.98, h - 0.35, -d * h * 0.98), Vector3(-d * h, h, -d * h), 0.62, 0.62, 12)
	if low: m.mat(&"concrete", CityKit.WARM).box(Vector3(0, 0.3, 0), Vector3(2.2, 0.9, 2.2), 0.08)
	m.solid(Vector3(-d * h / 2, h / 2, -d * h / 2), Vector3(0.95, h, 0.95))
	return CityKit.put(m.piece(id, &"steel", 2600.0, 260.0))

static func braces(low: bool) -> StringName:
	var id := &"wt_brace_low" if low else &"wt_brace_high"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var d := (SPREAD - HEAD) / LEG; var h := LEG / 2; var a := SPREAD if low else SPREAD - d * h; var c := a - d * h
	m.mat(&"metal", CityKit.COOL)
	m.bar(Vector3(-a, 0.4, a), Vector3(c, h - 0.4, c), 0.12); m.bar(Vector3(a, 0.4, a), Vector3(-c, h - 0.4, c), 0.12)
	m.bar(Vector3(-c, h, c), Vector3(c, h, c), 0.32)
	return CityKit.put(m.piece(id, &"steel", 400.0, 90.0))

static func tank() -> StringName:
	var id := &"wt_tank"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	var body := Color(0.72, 0.86, 0.84); var band := Color(0.88, 0.36, 0.14)
	m.mat(&"metal", body)
	m.lathe(PackedVector2Array([Vector2(0.9, -2.6), Vector2(2.6, -2.3), Vector2(4.4, -1.5), Vector2(5.6, -0.5), Vector2(R, 0.6), Vector2(R, 2.4)]), 32)
	m.mat(&"metal", band).lathe(PackedVector2Array([Vector2(R + 0.02, 2.4), Vector2(R + 0.02, 4.4)]), 32)
	m.mat(&"metal", body).lathe(PackedVector2Array([Vector2(R, 4.4), Vector2(R, TANK)]), 32)
	m.mat(&"metal", CityKit.COOL).lathe(PackedVector2Array([Vector2(R, TANK), Vector2(R + 0.35, TANK), Vector2(R + 0.35, TANK + 0.25), Vector2(R, TANK + 0.4), Vector2(3.2, TANK + 2.1), Vector2(0.7, TANK + 2.9), Vector2(0.7, TANK + 3.5), Vector2(0.0, TANK + 3.8)]), 32)
	for y in [0.62, 2.4, 4.4, 6.2]: m.mat(&"metal", CityKit.COOL).lathe(PackedVector2Array([Vector2(R, y - 0.07), Vector2(R + 0.07, y - 0.07), Vector2(R + 0.07, y + 0.07), Vector2(R, y + 0.07)]), 32)
	# walkway
	m.mat(&"tread").lathe(PackedVector2Array([Vector2(R, 0.42), Vector2(R + 1.1, 0.42), Vector2(R + 1.1, 0.56), Vector2(R, 0.56)]), 32)
	m.mat(&"metal", CityKit.DARK)
	for i in 24:
		var a := TAU * i / 24; var d := Vector3(cos(a), 0, sin(a)); m.box(d * (R + 1.05) + Vector3(0, 1.1, 0), Vector3(0.07, 1.1, 0.07), 0.0)
	for y in [1.15, 1.65]: m.lathe(PackedVector2Array([Vector2(R + 1.0, y - 0.03), Vector2(R + 1.1, y - 0.03), Vector2(R + 1.1, y + 0.03), Vector2(R + 1.0, y + 0.03), Vector2(R + 1.0, y - 0.03)]), 24)
	m.mat(&"steel", CityKit.DIM)
	for q in 4: var a := PI / 4 + q * PI / 2; m.bar(Vector3(cos(a) * HEAD * 1.41, -2.0, sin(a) * HEAD * 1.41), Vector3(cos(a) * R * 0.98, 0.7, sin(a) * R * 0.98), 0.5)
	m.solid(Vector3(0, 4.0, 0), Vector3(R * 1.85, TANK + 0.6, R * 1.25)).solid(Vector3(0, 4.0, 0), Vector3(R * 1.25, TANK + 0.6, R * 1.85)).solid(Vector3(0, 4.0, 0), Vector3(R * 1.6, TANK + 0.6, R * 1.6))
	m.solid(Vector3(0, -0.9, 0), Vector3(R * 1.35, 2.6, R * 1.35)).solid(Vector3(0, TANK + 1.2, 0), Vector3(R * 1.1, 2.2, R * 1.1)).solid(Vector3(0, 0.49, 0), Vector3(R * 1.7 + 0.8, 0.14, R * 1.7 + 0.8))
	return CityKit.put(m.piece(id, &"steel", 60000.0, 900.0))

static func riser() -> StringName:
	var id := &"wt_riser"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := LEG - 0.5
	m.mat(&"metal", CityKit.COOL).tube(Vector3.ZERO, Vector3(0, h, 0), 0.55, 0.55, 14)
	m.mat(&"steel", CityKit.DIM).tube(Vector3(0, 0, 0), Vector3(0, 0.4, 0), 1.1, 1.1, 14)
	m.solid(Vector3(0, h / 2, 0), Vector3(1.0, h, 1.0))
	return CityKit.put(m.piece(id, &"steel", 900.0, 160.0))

static func make() -> CityPlan:
	var p := CityPlan.new(); p.id = &"water_tower"; p.title = "Water tower"
	var d := (SPREAD - HEAD) / LEG; var h := LEG / 2; var tops := PackedInt32Array()
	for q in 4:
		var b := Basis(Vector3.UP, -q * PI / 2)
		var lo := p.add(leg(true), Transform3D(b, b * Vector3(SPREAD, 0, SPREAD)), CityPart.COLUMN, 0, PackedInt32Array(), 1, Color.WHITE, &"leg")
		var s := SPREAD - d * h
		var hi := p.add(leg(false), Transform3D(b, b * Vector3(s, h, s)), CityPart.COLUMN, 1, PackedInt32Array([lo]), 1, Color.WHITE, &"leg"); tops.append(hi)
		p.add(braces(true), Transform3D(b, Vector3.ZERO), CityPart.TRIM, 0, PackedInt32Array([lo])); p.add(braces(false), Transform3D(b, Vector3(0, h, 0)), CityPart.TRIM, 1, PackedInt32Array([hi]))
	p.add(riser(), Transform3D.IDENTITY, CityPart.PROP, 0)
	p.add(tank(), Transform3D(Basis.IDENTITY, Vector3(0, LEG + 2.0, 0)), CityPart.CORE, 2, tops, 3, Color.WHITE, &"tank")
	p.marks = {"tank_centre": Vector3(0, LEG + 6.0, 0)}
	p.measure()
	return p
