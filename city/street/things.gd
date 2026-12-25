class_name CityThings extends RefCounted
## The kinds of heavy loose things, and where they lie. `put` makes one anywhere:
##   CityThings.put(&"barrel", Transform3D(Basis.IDENTITY, at), Game.home())

static var _kinds := {}

const RED := Color(0.72, 0.10, 0.06)
const BLUE := Color(0.16, 0.27, 0.40)

static func kinds() -> Dictionary:
	if _kinds.is_empty(): _make()
	return _kinds

static func put(kind: StringName, at: Transform3D, parent: Node) -> CityThing:
	var k: Dictionary = kinds()[kind]
	var t := CityThing.new(); t.kind = kind; t.mass = k.mass; t.hp = k.hp; t.stuff = k.stuff; t.bang = k.get("bang", 0.0); t.bits = k.get("bits", [])
	for q in k.shapes: var o := t.create_shape_owner(t); t.shape_owner_set_transform(o, q[1]); t.shape_owner_add_shape(o, q[0])
	var pm := PhysicsMaterial.new(); pm.friction = 0.75; pm.bounce = 0.05; t.physics_material_override = pm
	var mi := MeshInstance3D.new(); mi.mesh = k.mesh; mi.set_instance_shader_parameter(&"own_space", 1.0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 240.0; t.add_child(mi)
	t.add_child(CityShade.body(kind, CityShade.boxes_of(k.shapes), 200.0 if k.mass > 2000.0 else 80.0))
	t.transform = at; t.name = String(kind).capitalize().replace(" ", "")
	t.can_sleep = true; t.sleeping = true; t.angular_damp = 0.4
	Wreck.adopt(t, k.stuff)
	parent.add_child(t, true)
	return t

static func _kind(id: StringName, m: CityMesher, stuff: StringName, mass: float, hp: float, shapes: Array, more := {}) -> void:
	var d := {mesh = m.mesh(), stuff = stuff, mass = mass, hp = hp, shapes = shapes}
	d.merge(more); _kinds[id] = d

static func _bs(at: Vector3, size: Vector3, b := Basis.IDENTITY) -> Array: var s := BoxShape3D.new(); s.size = size; return [s, Transform3D(b, at)]
static func _cy(at: Vector3, r: float, h: float, b := Basis.IDENTITY) -> Array: var s := CylinderShape3D.new(); s.radius = r; s.height = h; return [s, Transform3D(b, at)]

static func _make() -> void:
	# steel drums, 0.9 m
	for q in [[&"barrel", BLUE, 130.0, 0.0], [&"fuel_barrel", RED, 160.0, 5.0]]:
		var m := CityMesher.new(); m.mat(&"metal", q[1])
		m.lathe(PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.29, 0.02), Vector2(0.31, 0.0), Vector2(0.31, 0.29), Vector2(0.33, 0.31), Vector2(0.31, 0.33), Vector2(0.31, 0.58), Vector2(0.33, 0.60), Vector2(0.31, 0.62), Vector2(0.31, 0.92), Vector2(0.29, 0.90), Vector2(0.0, 0.90)]), 14)
		if q[3] > 0.0: m.mat(&"metal", Color(0.95, 0.72, 0.10)).tube(Vector3(0, 0.37, 0), Vector3(0, 0.53, 0), 0.316, 0.316, 14, false)
		_kind(q[0], m, &"metal", q[2], 30.0 if q[3] > 0.0 else 1000.0, [_cy(Vector3(0, 0.46, 0), 0.32, 0.92)], {bang = q[3]})
	# bricks on a pallet
	var bk := CityMesher.new(); bk.mat(&"brick").box(Vector3.ZERO, Vector3(0.55, 0.42, 0.5), 0.02)
	_kind(&"brick_block", bk, &"brick", 130.0, 1000.0, [_bs(Vector3.ZERO, Vector3(0.55, 0.42, 0.5))])
	var pl := CityMesher.new(); pl.mat(&"wood", Color(0.9, 0.85, 0.78))
	for z in [-0.45, 0.0, 0.45]: pl.box(Vector3(0, 0.07, z), Vector3(1.2, 0.1, 0.12), 0.0)
	for x in [-0.5, -0.25, 0.0, 0.25, 0.5]: pl.box(Vector3(x, 0.13, 0), Vector3(0.18, 0.03, 1.05), 0.0)
	pl.mat(&"brick").box(Vector3(0, 0.57, 0), Vector3(1.12, 0.84, 1.0), 0.02)
	pl.mat(&"metal", CityKit.DARK).box(Vector3(-0.3, 0.57, 0), Vector3(0.04, 0.86, 1.02), 0.0).box(Vector3(0.3, 0.57, 0), Vector3(0.04, 0.86, 1.02), 0.0)
	var bits := []
	for x in [-0.28, 0.28]: for y in [0.36, 0.78]: for z in [-0.25, 0.25]: bits.append([&"brick_block", Transform3D(Basis.IDENTITY, Vector3(x, y, z))])
	_kind(&"bricks", pl, &"brick", 1050.0, 90.0, [_bs(Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 1.05))], {bits = bits})
	# a concrete pipe lying on its side, along x
	var pp := CityMesher.new(); pp.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.8, 0))); pp.mat(&"concrete", CityKit.PALE)
	pp.lathe(PackedVector2Array([Vector2(0.62, 1.25), Vector2(0.62, -1.25), Vector2(0.76, -1.25), Vector2(0.76, 0.95), Vector2(0.80, 1.0), Vector2(0.80, 1.25), Vector2(0.62, 1.25)]), 18); pp.pop()
	var ps := []
	for i in 8: var b := Basis(Vector3.RIGHT, TAU * i / 8); ps.append(_bs(Vector3(0, 0.8, 0) + b * Vector3(0, 0.71, 0), Vector3(2.5, 0.16, 0.64), b))
	_kind(&"pipe", pp, &"concrete", 1500.0, 1000.0, ps)
	# a diesel generator on a skid
	var gn := CityMesher.new(); gn.mat(&"metal", CityKit.OCHRE).box(Vector3(0, 0.86, 0), Vector3(2.3, 1.2, 1.1), 0.06)
	gn.mat(&"metal", CityKit.DARK).box(Vector3(0, 0.13, 0), Vector3(2.5, 0.26, 1.2), 0.03).box(Vector3(0.95, 1.56, 0.25), Vector3(0.14, 0.4, 0.14), 0.0)
	for i in 6: gn.box(Vector3(-0.85 + i * 0.17, 0.95, 0.56), Vector3(0.09, 0.7, 0.03), 0.0).box(Vector3(-0.85 + i * 0.17, 0.95, -0.56), Vector3(0.09, 0.7, 0.03), 0.0)
	gn.mat(&"metal", Color(0.85, 0.84, 0.80)).box(Vector3(0.62, 0.98, 0.56), Vector3(0.6, 0.5, 0.03), 0.0); gn.mat(&"metal", Color(0.3, 0.9, 0.4), 3.0).box(Vector3(0.8, 1.1, 0.58), Vector3(0.06, 0.06, 0.02), 0.0)
	_kind(&"generator", gn, &"metal", 1500.0, 90.0, [_bs(Vector3(0, 0.74, 0), Vector3(2.5, 1.48, 1.2))], {bang = 5.5})
	# road barriers
	var jb := CityMesher.new(); jb.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)); jb.mat(&"concrete", CityKit.PALE)
	jb.plate(PackedVector2Array([Vector2(-0.32, 0.0), Vector2(0.32, 0.0), Vector2(0.32, 0.1), Vector2(0.15, 0.36), Vector2(0.10, 0.9), Vector2(-0.10, 0.9), Vector2(-0.15, 0.36), Vector2(-0.32, 0.1)]), -1.5, 1.5); jb.pop()
	jb.mat(&"metal", CityKit.SIGNAL)
	for x in [-1.0, 0.0, 1.0]: jb.box(Vector3(x, 0.72, 0.13), Vector3(0.5, 0.16, 0.02), 0.0).box(Vector3(x, 0.72, -0.13), Vector3(0.5, 0.16, 0.02), 0.0)
	_kind(&"barrier", jb, &"concrete", 900.0, 1000.0, [_bs(Vector3(0, 0.12, 0), Vector3(3.0, 0.24, 0.62)), _bs(Vector3(0, 0.56, 0), Vector3(3.0, 0.68, 0.24))])
	# a skip for rubbish
	var dp := CityMesher.new(); dp.mat(&"metal", CityKit.TEAL)
	dp.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)); dp.plate(PackedVector2Array([Vector2(-0.55, 0.14), Vector2(0.55, 0.14), Vector2(0.75, 1.15), Vector2(0.55, 1.42), Vector2(-0.70, 1.28)]), -1.0, 1.0); dp.pop()
	dp.mat(&"metal", CityKit.DARK).box(Vector3(-0.5, 1.38, 0.0), Vector3(0.92, 0.05, 1.3), 0.0).box(Vector3(0.5, 1.38, 0.0), Vector3(0.92, 0.05, 1.3), 0.0)
	for x in [-1.05, 1.05]: dp.box(Vector3(x, 0.85, 0.1), Vector3(0.12, 0.18, 0.7), 0.0)
	for x in [-0.8, 0.8]: for z in [-0.4, 0.4]: dp.tube(Vector3(x - 0.05, 0.09, z), Vector3(x + 0.05, 0.09, z), 0.09, 0.09, 8)
	_kind(&"skip", dp, &"metal", 480.0, 1000.0, [_bs(Vector3(0, 0.72, 0), Vector3(2.05, 1.4, 1.3))])
	# a bundle of steel beams, 6 m
	var ib := CityMesher.new()
	for q in [[-0.24, 0.17], [0.24, 0.17], [0.0, 0.52]]:
		ib.mat(&"metal", Color(0.62, 0.24, 0.14)); var c := Vector3(0, q[1], q[0])
		ib.box(c + Vector3(0, 0.15, 0), Vector3(6, 0.04, 0.4), 0.0).box(c - Vector3(0, 0.15, 0), Vector3(6, 0.04, 0.4), 0.0).box(c, Vector3(6, 0.28, 0.05), 0.0)
	ib.mat(&"metal", CityKit.SAFETY)
	for x in [-1.9, 1.9]: ib.box(Vector3(x, 0.35, 0), Vector3(0.08, 0.76, 0.96), 0.0)
	_kind(&"beams", ib, &"metal", 1700.0, 1000.0, [_bs(Vector3(0, 0.17, 0), Vector3(6, 0.34, 0.9)), _bs(Vector3(0, 0.52, 0), Vector3(6, 0.36, 0.42))])
	# the iron ball of the demolition crew
	var ball := CityMesher.new(); ball.mat(&"rust", Color(0.75, 0.72, 0.72)); var pf := PackedVector2Array()
	for i in 13: var a := -PI / 2 + PI * i / 12; pf.append(Vector2(cos(a) * 0.95, sin(a) * 0.95))
	ball.lathe(pf, 24, 0.0, TAU, 80.0); ball.mat(&"steel", CityKit.DARK).tube(Vector3(0, 0.9, 0), Vector3(0, 1.12, 0), 0.22, 0.18, 10)
	var sp := SphereShape3D.new(); sp.radius = 0.95
	_kind(&"iron_ball", ball, &"metal", 3200.0, 5000.0, [[sp, Transform3D.IDENTITY]])
	# a big wooden cable drum, lying on its rim (axis along x)
	var dr := CityMesher.new(); dr.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.9, 0)))
	for y in [-0.5, 0.5]: dr.mat(&"wood", Color(0.95, 0.9, 0.82)).tube(Vector3(0, y - 0.05, 0), Vector3(0, y + 0.05, 0), 0.9, 0.9, 20)
	dr.mat(&"metal", CityKit.DARK).tube(Vector3(0, -0.45, 0), Vector3(0, 0.45, 0), 0.62, 0.62, 16, false); dr.mat(&"steel", CityKit.DIM).tube(Vector3(0, -0.6, 0), Vector3(0, 0.6, 0), 0.09, 0.09, 8); dr.pop()
	_kind(&"drum", dr, &"wood", 520.0, 1000.0, [_cy(Vector3(0, 0.9, 0), 0.9, 1.1, Basis(Vector3.BACK, PI / 2))])
	# a wooden crate
	var cr := CityMesher.new(); cr.mat(&"wood", Color(0.92, 0.84, 0.74)).box(Vector3(0, 0.6, 0), Vector3(1.1, 1.1, 1.1), 0.0)
	for s in [-1.0, 1.0]: for q in 2:
		cr.box(Vector3(s * 0.52 if q == 0 else 0.0, 0.6, s * 0.57 if q == 1 else 0.0), Vector3(0.12, 1.2, 1.2) if q == 0 else Vector3(1.2, 0.14, 0.05), 0.0).box(Vector3(s * 0.57 if q == 0 else 0.0, 0.09, s * 0.57 if q == 1 else 0.0), Vector3(0.05, 0.14, 1.2) if q == 0 else Vector3(1.2, 0.14, 0.05), 0.0).box(Vector3(s * 0.57 if q == 0 else 0.0, 1.11, s * 0.57 if q == 1 else 0.0), Vector3(0.05, 0.14, 1.2) if q == 0 else Vector3(1.2, 0.14, 0.05), 0.0)
	_kind(&"crate", cr, &"wood", 160.0, 45.0, [_bs(Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.2))], {bits = [[&"plank", Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.4, 0))], [&"plank", Transform3D(Basis.IDENTITY, Vector3(0.3, 0.4, 0))], [&"plank", Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0.3))]]})
	var pk := CityMesher.new(); pk.mat(&"wood", Color(0.92, 0.84, 0.74)).box(Vector3.ZERO, Vector3(0.22, 0.08, 1.15), 0.0)
	_kind(&"plank", pk, &"wood", 22.0, 1000.0, [_bs(Vector3.ZERO, Vector3(0.22, 0.08, 1.15))])
	# a petrol pump: it is full
	var pu := CityMesher.new(); pu.mat(&"metal", CityKit.PALE).box(Vector3(0, 0.95, 0), Vector3(1.0, 1.9, 0.62), 0.05); pu.mat(&"metal", CityKit.SIGNAL).box(Vector3(0, 1.98, 0), Vector3(1.06, 0.3, 0.68), 0.05).box(Vector3(0, 0.12, 0), Vector3(1.1, 0.24, 0.72), 0.03)
	for s in [-1.0, 1.0]:
		pu.mat(&"metal", CityKit.DARK).box(Vector3(0, 1.38, s * 0.312), Vector3(0.74, 0.56, 0.02), 0.0); pu.mat(&"plaster", Color(1.0, 0.72, 0.25), 2.0).box(Vector3(0, 1.48, s * 0.325), Vector3(0.52, 0.12, 0.01), 0.0).box(Vector3(0, 1.28, s * 0.325), Vector3(0.36, 0.08, 0.01), 0.0)
		pu.mat(&"metal", CityKit.DARK).tube(Vector3(0.56, 1.5, s * 0.12), Vector3(0.62, 0.5, s * 0.18), 0.03, 0.03, 6).tube(Vector3(0.62, 0.5, s * 0.18), Vector3(0.54, 1.0, s * 0.02), 0.03, 0.03, 6).box(Vector3(0.56, 1.12, s * 0.14), Vector3(0.1, 0.34, 0.12), 0.02)
	_kind(&"pump", pu, &"metal", 340.0, 30.0, [_bs(Vector3(0, 1.06, 0), Vector3(1.06, 2.12, 0.68))], {bang = 7.0})
	# shipping containers, 6 m
	for q in [[&"container_red", Color(0.55, 0.16, 0.10)], [&"container_blue", Color(0.14, 0.26, 0.38)], [&"container_ochre", Color(0.80, 0.50, 0.14)]]:
		var co := CityMesher.new(); co.mat(&"corrugated", q[1])
		for s in [-1.0, 1.0]: co.box(Vector3(0, 1.3, s * 1.19), Vector3(5.86, 2.34, 0.05), 0.0)
		co.box(Vector3(-2.98, 1.3, 0), Vector3(0.05, 2.34, 2.3), 0.0); co.mat(&"corrugated", q[1], 0.0, true).box(Vector3(0, 2.56, 0), Vector3(5.9, 0.05, 2.36), 0.0)
		co.mat(&"metal", (q[1] as Color) * 0.8)
		for y in [0.09, 2.52]:
			for s in [-1.0, 1.0]: co.box(Vector3(0, y, s * 1.17), Vector3(6.06, 0.16, 0.14), 0.0)
			for s in [-1.0, 1.0]: co.box(Vector3(s * 2.96, y, 0), Vector3(0.14, 0.16, 2.44), 0.0)
		for x in [-2.96, 2.96]: for z in [-1.15, 1.15]: co.box(Vector3(x, 1.3, z), Vector3(0.18, 2.6, 0.18), 0.02)
		for s in [-1.0, 1.0]: co.box(Vector3(3.0, 1.3, s * 0.57), Vector3(0.06, 2.3, 1.1), 0.02)
		co.mat(&"metal", CityKit.DIM)
		for z in [-0.85, -0.28, 0.28, 0.85]: co.box(Vector3(3.06, 1.3, z), Vector3(0.05, 2.3, 0.05), 0.0).box(Vector3(3.08, 1.1, z + 0.12), Vector3(0.05, 0.06, 0.26), 0.0)
		co.mat(&"metal", CityKit.DARK).box(Vector3(0, 0.06, 0), Vector3(5.9, 0.06, 2.3), 0.0); co.mat(&"plaster", Color(0.92, 0.90, 0.85)); CityWords.write(co, {&"container_red": "HALDEN", &"container_blue": "UNION", &"container_ochre": "LOT 9"}[q[0]], Vector3(-1.2, 1.75, 1.222), 0.62, 0.17)
		_kind(q[0], co, &"metal", 2300.0, 1000.0, [_bs(Vector3(0, 1.3, 0), Vector3(6.06, 2.6, 2.44))])
	# gas bottles in a cage
	var gb := CityMesher.new(); gb.mat(&"metal", CityKit.DIM)
	for x in [-0.6, 0.6]: for z in [-0.45, 0.45]: gb.box(Vector3(x, 0.8, z), Vector3(0.06, 1.6, 0.06), 0.0)
	for y in [0.06, 0.9, 1.58]:
		for z in [-0.45, 0.45]: gb.box(Vector3(0, y, z), Vector3(1.24, 0.05, 0.05), 0.0)
		for x in [-0.6, 0.6]: gb.box(Vector3(x, y, 0), Vector3(0.05, 0.05, 0.94), 0.0)
	for x in [-0.35, 0.0, 0.35]: for z in [-0.2, 0.2]: gb.mat(&"metal", Color(0.86, 0.86, 0.82) if z < 0 else CityKit.SIGNAL).tube(Vector3(x, 0.08, z), Vector3(x, 1.15, z), 0.15, 0.15, 10).tube(Vector3(x, 1.15, z), Vector3(x, 1.34, z), 0.14, 0.05, 10)
	_kind(&"gas", gb, &"metal", 420.0, 40.0, [_bs(Vector3(0, 0.8, 0), Vector3(1.26, 1.6, 0.98))], {bang = 7.0})

## Where they lie from the start: [kind, x, y, z, turn].
static func layout() -> Array:
	var out := []
	var add := func(kind: StringName, x: float, z: float, turn := 0.0, y := 0.14) -> void: out.append([kind, x, y, z, turn])
	var heap := func(kind: StringName, x: float, z: float, n: int, gap: float, turn := 0.0) -> void:
		for i in n: out.append([kind, x + cos(turn) * gap * i, 0.14, z - sin(turn) * gap * i, turn + (i % 3) * 0.13])
	# Foundry Square, its edges: the first fight's ammunition
	heap.call(&"bricks", -27.0, 34.0, 3, 1.7, PI / 2); add.call(&"generator", -29.0, 24.0, 1.4); add.call(&"pipe", -24.5, 40.5, 0.1); add.call(&"pipe", -24.4, 42.3, 0.05); add.call(&"pipe", -24.2, 41.4, 0.08, 1.56)
	heap.call(&"barrel", 27.0, 6.0, 4, 0.8, 0.4); add.call(&"fuel_barrel", 26.2, 7.0); add.call(&"fuel_barrel", 28.6, 7.3); heap.call(&"barrier", 24.0, -1.5, 3, 3.2, 0.0); add.call(&"skip", 30.0, 30.0, PI / 2)
	add.call(&"drum", -14.0, 52.0, 0.5); add.call(&"drum", -11.0, 53.4, 1.1); heap.call(&"crate", 6.0, 53.0, 3, 1.5, 0.1); add.call(&"crate", 6.7, 53.0, 0.4, 1.36)
	# West Avenue below the crane, Lot 9
	add.call(&"iron_ball", -60.0, 24.0, 0.0, 1.10); heap.call(&"beams", -66.0, 47.0, 2, 1.4, PI / 2); add.call(&"beams", -100.0, 26.0, PI / 2); heap.call(&"pipe", -99.0, 47.0, 3, 1.8, PI / 2)
	heap.call(&"bricks", -64.0, 17.0, 4, 1.6, 0.0); add.call(&"generator", -99.2, 14.5, 0.0); add.call(&"gas", -98.0, 38.0, 0.3); heap.call(&"fuel_barrel", -65.0, 41.0, 3, 0.8, 0.9); add.call(&"skip", -56.8, 45.0, 0.2)
	heap.call(&"barrier", -57.2, 14.0, 3, 3.2, -PI / 2)
	# the yard under the viaduct
	heap.call(&"barrel", -92.0, -8.0, 5, 0.8, 0.2); heap.call(&"fuel_barrel", -88.0, -30.5, 3, 0.8, 1.2); heap.call(&"crate", -72.0, -30.0, 4, 1.4, 0.0); add.call(&"drum", -66.0, -9.0, 0.3); add.call(&"generator", -104.0, -30.0, 0.8); add.call(&"skip", -61.5, -33.0, PI / 2)
	# round the station and Rail Street
	heap.call(&"barrier", 56.5, -29.0, 2, 3.2, PI / 2); add.call(&"skip", 31.4, -15.0, 1.5); add.call(&"gas", 29.0, -40.5, 0.0); heap.call(&"barrel", 70.0, -38.0, 3, 0.8, 0.0); add.call(&"bricks", 84.0, -22.0, 0.2); add.call(&"bricks", 86.0, -21.4, 0.5)
	# the garage's roof
	for q in [[&"barrel", 84.0, -92.0], [&"barrel", 85.0, -91.6], [&"fuel_barrel", 84.4, -91.0], [&"crate", 96.0, -78.0], [&"generator", 103.0, -98.0], [&"bricks", 78.0, -98.0], [&"drum", 92.0, -72.6]]: add.call(q[0], q[1], q[2], 0.4, 23.03)
	# the work platform on the building site, where the game begins
	for q in [[&"container_blue", -86.6, 26.6, 0.0], [&"bricks", -80.6, 28.6, 0.1], [&"bricks", -78.9, 28.4, 0.0], [&"barrel", -71.0, 28.3, 0.0], [&"barrel", -70.2, 27.6, 0.0], [&"fuel_barrel", -71.1, 27.3, 0.0], [&"drum", -76.4, 27.6, 0.4], [&"beams", -83.0, 17.6, 0.02], [&"generator", -87.6, 18.6, 1.3], [&"crate", -78.6, 17.4, 0.2]]: add.call(q[0], q[1], q[2], q[3], 36.82)
	# the back court, the south side
	add.call(&"skip", 82.5, 18.0, PI / 2); add.call(&"skip", 82.5, 20.6, PI / 2 + 0.1); heap.call(&"crate", 90.0, 18.6, 3, 1.4, 0.0); add.call(&"gas", -70.0, 114.0, 0.0); heap.call(&"barrel", -64.0, 90.0, 4, 0.8, 0.7); add.call(&"generator", 84.4, 107.0, 0.0); heap.call(&"bricks", 70.0, 84.0, 2, 1.7, 0.0)
	# the filling station and the alley of Mill Row
	for x in [-90.7, -81.3]: for z in [96.2, 99.8]: add.call(&"pump", x, z, PI / 2, 0.32)
	heap.call(&"fuel_barrel", -96.0, 112.5, 3, 0.8, 0.0); add.call(&"skip", 84.6, 96.5, PI / 2); add.call(&"gas", 80.6, 98.6, 0.0); heap.call(&"crate", 80.4, 90.0, 2, 1.4, PI / 2); heap.call(&"barrel", 64.0, 102.4, 3, 0.8, 0.0)
	# containers in the yard: steps up to the viaduct, and something heavy to swing
	add.call(&"container_red", -111.0, -28.5, 0.05); add.call(&"container_blue", -103.6, -28.2, -0.04); add.call(&"container_ochre", -107.4, -28.4, 0.02, 2.76)
	add.call(&"container_blue", -79.0, -5.4, 0.3); add.call(&"container_red", -71.0, -5.0, -0.06); add.call(&"container_ochre", -71.2, -7.7, -0.03); add.call(&"container_red", -71.0, -6.4, 0.03, 2.76)
	return out

static func place(parent: Node3D) -> Node3D:
	var root := Node3D.new(); root.name = &"Things"; parent.add_child(root)
	for q in layout(): put(q[0], Transform3D(Basis(Vector3.UP, q[4]), Vector3(q[1], q[2], q[3])), root)
	return root
