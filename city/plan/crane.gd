class_name CityCrane extends RefCounted
## The tower crane beside Lot 9. Its long arm reaches over Foundry Square with a container on the hook.

const TOP := 58.0                      # the turning ring
const JIB := 52.0
const MAST := 5.8                      # one length of mast
const ARM := 0.10                      # which way the arm points (0 = +x, towards the square)
const REACH := 39.0                    # how far out the hook hangs

static func _lattice(m: CityMesher, w: float, ln: float, n: int, col: Color, thick := 0.16) -> void:
	# a square lattice along +y from 0 to ln
	m.mat(&"metal", col)
	for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]: m.box(Vector3(sx * w / 2, ln / 2, sz * w / 2), Vector3(thick, ln, thick), 0.0)
	var s := ln / n
	for i in n:
		for q in 4:
			var a: Vector3 = [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)][q] * w / 2; var c: Vector3 = [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1), Vector3(-1, 0, 1)][q] * w / 2
			if i % 2 == 1: var z := a; a = c; c = z
			m.bar(a + Vector3(0, s * i, 0), c + Vector3(0, s * (i + 1), 0), thick * 0.62)
			m.bar(a + Vector3(0, s * i, 0), c + Vector3(0, s * i, 0), thick * 0.5)

static func mast() -> StringName:
	var id := &"cr_mast"
	if CityKit.has(id): return id
	var m := CityMesher.new(); _lattice(m, 2.1, MAST, 3, CityKit.SAFETY, 0.2)
	m.solid(Vector3(0, MAST / 2, 0), Vector3(2.3, MAST, 2.3))
	return CityKit.put(m.piece(id, &"steel", 2600.0, 380.0))

static func jib(tip := false) -> StringName:
	var id := &"cr_jib_tip" if tip else &"cr_jib"
	if CityKit.has(id): return id
	# along +x, 6.5 m, three-cornered, walkway height at y = 0
	var m := CityMesher.new(); var ln := 6.5; var w := 1.5; var ht := 1.6 if not tip else 1.2; var n := 3
	m.mat(&"metal", CityKit.SAFETY)
	for sz in [-1.0, 1.0]: m.box(Vector3(ln / 2, 0, sz * w / 2), Vector3(ln, 0.17, 0.17), 0.0)
	m.box(Vector3(ln / 2, ht, 0), Vector3(ln, 0.19, 0.19), 0.0)
	for i in n:
		var x0 := ln * i / n; var x1 := ln * (i + 1) / n; var xm := (x0 + x1) / 2
		for sz in [-1.0, 1.0]: m.bar(Vector3(x0, 0, sz * w / 2), Vector3(xm, ht, 0), 0.09); m.bar(Vector3(xm, ht, 0), Vector3(x1, 0, sz * w / 2), 0.09)
		m.bar(Vector3(x0, 0, -w / 2), Vector3(x1, 0, w / 2), 0.08); m.bar(Vector3(x0, 0, -w / 2), Vector3(x0, 0, w / 2), 0.08)
	if tip: m.mat(&"metal", CityKit.SIGNAL, 2.0).box(Vector3(ln, ht + 0.2, 0), Vector3(0.25, 0.25, 0.25), 0.0)
	m.solid(Vector3(ln / 2, ht / 2, 0), Vector3(ln, ht + 0.2, w))
	return CityKit.put(m.piece(id, &"steel", 1300.0, 260.0))

static func head() -> StringName:
	var id := &"cr_head"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.DARK).tube(Vector3(0, 0, 0), Vector3(0, 0.7, 0), 1.6, 1.6, 16)
	m.mat(&"metal", CityKit.SAFETY).box(Vector3(0, 1.3, 0), Vector3(2.6, 1.2, 2.4), 0.05)
	for sz in [-1.0, 1.0]: m.bar(Vector3(-1.1, 1.8, sz * 1.0), Vector3(-0.2, 9.0, sz * 0.2), 0.22); m.bar(Vector3(1.1, 1.8, sz * 1.0), Vector3(-0.2, 9.0, sz * 0.2), 0.22)
	for y in [3.6, 5.4, 7.2]: m.bar(Vector3(-0.8, y, -0.7), Vector3(0.6, y, 0.7), 0.1); m.bar(Vector3(-0.8, y, 0.7), Vector3(0.6, y, -0.7), 0.1)
	m.box(Vector3(-0.2, 9.1, 0), Vector3(0.7, 0.5, 0.9), 0.0)
	# the cab
	m.mat(&"metal", Color(0.92, 0.90, 0.86)).box(Vector3(1.6, 0.95, 2.1), Vector3(2.3, 0.3, 1.7), 0.04).box(Vector3(1.6, 3.0, 2.1), Vector3(2.3, 0.25, 1.7), 0.04).box(Vector3(0.6, 1.95, 2.1), Vector3(0.3, 2.0, 1.7), 0.03)
	m.glass(Color(0.4, 0.55, 0.55)).box(Vector3(1.7, 1.95, 2.1), Vector3(2.0, 1.8, 1.55), 0.0)
	m.solid(Vector3(0, 1.0, 0), Vector3(2.8, 2.0, 2.6)).solid(Vector3(-0.1, 5.6, 0), Vector3(1.2, 7.2, 1.2)).solid(Vector3(1.6, 2.0, 2.1), Vector3(2.3, 2.3, 1.7))
	return CityKit.put(m.piece(id, &"steel", 9000.0, 520.0))

static func counter() -> StringName:
	var id := &"cr_counter"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.SAFETY)
	for sz in [-1.0, 1.0]: m.box(Vector3(-7.0, 0, sz * 0.9), Vector3(14.0, 0.34, 0.24), 0.0)
	for i in 7: m.box(Vector3(-1.0 - i * 2.0, 0, 0), Vector3(0.16, 0.2, 1.8), 0.0)
	m.mat(&"tread").box(Vector3(-6.0, 0.2, 0), Vector3(12.0, 0.06, 1.5), 0.0)
	m.mat(&"metal", CityKit.DARK).box(Vector3(-8.4, 1.0, 0), Vector3(2.2, 1.6, 1.7), 0.06)
	m.solid(Vector3(-7.0, 0.05, 0), Vector3(14.0, 0.4, 2.0)).solid(Vector3(-8.4, 1.0, 0), Vector3(2.2, 1.6, 1.7))
	return CityKit.put(m.piece(id, &"steel", 5200.0, 360.0))

static func weight() -> StringName:
	var id := &"cr_weight"
	if CityKit.has(id): return id
	var m := CityMesher.new(); m.mat(&"concrete", CityKit.DIM).block(Vector3(0, -1.5, 0), Vector3(0.85, 3.4, 2.5), 0.06)
	m.mat(&"metal", CityKit.SAFETY).box(Vector3(0, -1.0, 1.27), Vector3(0.5, 0.8, 0.03), 0.0)
	return CityKit.put(m.piece(id, &"concrete", 4200.0, 300.0, Vector3i(1, 3, 2)))

static func trolley() -> StringName:
	var id := &"cr_trolley"
	if CityKit.has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", CityKit.DARK).block(Vector3(0, -0.25, 0), Vector3(1.8, 0.36, 1.9), 0.04)
	return CityKit.put(m.piece(id, &"steel", 600.0, 160.0))

static func hook(cable: float) -> StringName:
	var id := &"cr_hook"
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", CityKit.SAFETY).block(Vector3(0, 0.9, 0), Vector3(0.9, 1.5, 0.6), 0.08)
	m.mat(&"metal", CityKit.DARK).tube(Vector3(-0.36, 1.1, 0), Vector3(0.36, 1.1, 0), 0.62, 0.62, 14)
	m.mat(&"steel", CityKit.DIM).tube(Vector3(0, 0.2, 0), Vector3(0, -0.3, 0), 0.12, 0.12, 8)
	for sx in [-0.3, 0.3]: m.mat(&"steel", CityKit.DARK).tube(Vector3(sx, 1.6, 0), Vector3(sx, cable, 0), 0.035, 0.035, 5, false)
	return CityKit.put(m.piece(id, &"steel", 900.0, 200.0))

## A 20-foot shipping container, middle of its floor at the origin.
static func container(tint := Color(0.78, 0.30, 0.12)) -> StringName:
	var id := StringName("container_" + tint.to_html(false))
	if CityKit.has(id): return id
	var m := CityMesher.new(); var s := Vector3(6.06, 2.6, 2.44)
	m.mat(&"corrugated", tint).box(Vector3(0, s.y / 2, 0), s - Vector3(0.12, 0.12, 0.12), 0.0)
	m.mat(&"metal", tint * Color(0.8, 0.8, 0.8))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: m.box(Vector3(sx * (s.x / 2 - 0.08), s.y / 2, sz * (s.z / 2 - 0.08)), Vector3(0.16, s.y, 0.16), 0.0)
		for y in [0.09, s.y - 0.09]:
			m.box(Vector3(0, y, sx * (s.z / 2 - 0.06)), Vector3(s.x, 0.18, 0.12), 0.0); m.box(Vector3(sx * (s.x / 2 - 0.06), y, 0), Vector3(0.12, 0.18, s.z), 0.0)
	for z in [-0.75, -0.3, 0.3, 0.75]: m.mat(&"steel", CityKit.DIM).tube(Vector3(s.x / 2 + 0.03, 0.15, z), Vector3(s.x / 2 + 0.03, s.y - 0.15, z), 0.03, 0.03, 5)
	m.solid(Vector3(0, s.y / 2, 0), s)
	return CityKit.put(m.piece(id, &"steel", 3800.0, 320.0, Vector3i.ONE, 0.0, true))

static func make() -> CityPlan:
	var p := CityPlan.new(); p.id = &"crane"; p.title = "The crane"
	var m := CityMesher.new(); m.mat(&"concrete", CityKit.WARM).block(Vector3(0, 0.7, 0), Vector3(6.4, 1.4, 6.4), 0.1)
	if not CityKit.has(&"cr_base"): CityKit.put(m.piece(&"cr_base", &"concrete", 40000.0, 900.0, Vector3i(4, 1, 4)))
	var last := p.add(&"cr_base", Transform3D.IDENTITY, CityPart.CORE)
	var y := 1.4; var n := 0
	while y < TOP - 0.1:
		last = p.add(mast(), Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), CityPart.COLUMN, n, PackedInt32Array([last]), 1, Color.WHITE, &"mast"); y += MAST; n += 1
	var arm := Basis(Vector3.UP, ARM); var top := Vector3(0, y, 0)
	var hd := p.add(head(), Transform3D(arm, top), CityPart.CORE, n, PackedInt32Array([last]), 1, Color.WHITE, &"head")
	var j := hd; var at := top + Vector3(0, 1.6, 0); var on_jib := hd
	for i in 8:
		j = p.add(jib(i == 7), Transform3D(arm, at + arm.x * (1.2 + i * 6.5)), CityPart.BEAM, n, PackedInt32Array([j]), 1, Color.WHITE, &"jib")
		if REACH >= 1.2 + i * 6.5 and REACH < 1.2 + (i + 1) * 6.5: on_jib = j
	var ct := p.add(counter(), Transform3D(arm, at - arm.x * 1.2), CityPart.BEAM, n, PackedInt32Array([hd]), 1, Color.WHITE, &"counter")
	for i in 4: p.add(weight(), Transform3D(arm, at - arm.x * (11.6 + i * 0.95)), CityPart.PROP, n, PackedInt32Array([ct]), 1, Color.WHITE, &"counterweight")
	# the tie bars
	var tie := CityMesher.new(); tie.mat(&"metal", CityKit.SAFETY)
	tie.bar(Vector3(-0.2, 9.1, 0), Vector3(22.0, 3.3, 0), 0.12).bar(Vector3(-0.2, 9.1, 0), Vector3(43.0, 3.1, 0), 0.12).bar(Vector3(-0.2, 9.1, 0), Vector3(-13.0, 1.9, 0.8), 0.14).bar(Vector3(-0.2, 9.1, 0), Vector3(-13.0, 1.9, -0.8), 0.14)
	if not CityKit.has(&"cr_ties"): CityKit.put(tie.piece(&"cr_ties", &"steel", 500.0, 100.0))
	p.add(&"cr_ties", Transform3D(arm, top), CityPart.TRIM, n, PackedInt32Array([hd]), 1, Color.WHITE, &"ties")
	var tr := at + arm.x * REACH; var floor_y := 8.0; var ch := 3.2
	p.add(trolley(), Transform3D(arm, tr), CityPart.PROP, n, PackedInt32Array([on_jib]), 1, Color.WHITE, &"trolley")
	var hk := p.add(hook(tr.y - floor_y - ch), Transform3D(arm, Vector3(tr.x, floor_y + ch, tr.z)), CityPart.PROP, n, PackedInt32Array([on_jib]), 1, Color.WHITE, &"hook")
	var sl := CityMesher.new(); sl.mat(&"steel", CityKit.DARK)
	for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]: sl.tube(Vector3(sx * 2.9, 2.6, sz * 1.1), Vector3(0, ch - 0.2, 0), 0.03, 0.03, 4, false)
	if not CityKit.has(&"cr_sling"): CityKit.put(sl.piece(&"cr_sling", &"steel", 60.0, 60.0))
	var load_ := p.add(container(), Transform3D(arm, Vector3(tr.x, floor_y, tr.z)), CityPart.PROP, n, PackedInt32Array([hk]), 1, Color.WHITE, &"hook_load")
	p.add(&"cr_sling", Transform3D(arm, Vector3(tr.x, floor_y, tr.z)), CityPart.TRIM, n, PackedInt32Array([hk]), 1, Color.WHITE, &"sling")
	p.marks = {"slew": top + Vector3(0, 0.35, 0), "cable_top": tr + Vector3(0, -0.4, 0), "hook": Vector3(tr.x, floor_y + ch, tr.z), "load": Vector3(tr.x, floor_y + 1.3, tr.z), "jib_dir": arm.x}
	p.measure()
	return p
