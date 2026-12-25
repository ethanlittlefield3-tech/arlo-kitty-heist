class_name CityGarage extends RefCounted
## Kessler Garage: five open decks of parking and a roof, with a round ramp at one corner whose
## middle is a shaft you can fly up. The ramp stands at the west side (-x).

const NX := 6
const NZ := 5
const B := 7.0
const H := 4.6
const LV := 5
const RC := Vector3(-NX * B / 2 - 8.6, 0, 10.5)      # middle of the round ramp
const RO := 8.4
const RI := 3.4
const SEG := 12

static func edge(kind: int) -> StringName:
	var id := StringName("ga_edge_%d" % kind)
	if CityKit.has(id): return id
	var m := CityMesher.new()
	m.mat(&"concrete", CityKit.PALE).block(Vector3(0, 0.30, 0.12), Vector3(6.98, 1.55, 0.30), 0.05); m.sun(Vector3(0, 0.30, 0.12), Vector3(6.98, 1.55, 0.30))
	m.mat(&"concrete", CityKit.WARM).box(Vector3(0, 0.62, 0.28), Vector3(6.4, 0.34, 0.06), 0.02)
	if kind == 1:
		m.mat(&"metal", CityKit.OCHRE)
		for i in 12: m.box(Vector3(-3.2 + i * 0.58, 2.6, 0.34), Vector3(0.10, 3.7, 0.34), 0.0).sun(Vector3(-3.2 + i * 0.58, 2.6, 0.34), Vector3(0.10, 3.7, 0.34))
		m.mat(&"metal", CityKit.DARK).box(Vector3(0, 1.6, 0.2), Vector3(6.9, 0.10, 0.12), 0.0).box(Vector3(0, 3.6, 0.2), Vector3(6.9, 0.10, 0.12), 0.0)
		m.solid(Vector3(0, 2.6, 0.34), Vector3(6.6, 3.7, 0.3))
	return CityKit.put(m.piece(id, &"concrete", 2600.0, 100.0, Vector3i(5, 1, 1)))

## One twelfth of a turn of the ramp, climbing H / 12.
static func ramp() -> StringName:
	var id := &"ga_ramp"
	if CityKit.has(id): return id
	var m := CityMesher.new(); var da := TAU / SEG; var up := H / SEG; var n := 3
	for j in n:
		var a0 := -da / 2 + da * j / n; var a1 := -da / 2 + da * (j + 1) / n; var y0 := up * j / n; var y1 := up * (j + 1) / n
		var p := func(a: float, r: float, y: float) -> Vector3: return Vector3(cos(a) * r, y, -sin(a) * r)
		m.mat(&"concrete", CityKit.DIM).quad(p.call(a0, RI, y0), p.call(a1, RI, y1), p.call(a1, RO, y1), p.call(a0, RO, y0))
		m.mat(&"concrete", CityKit.WARM).quad(p.call(a0, RO, y0 - 0.4), p.call(a1, RO, y1 - 0.4), p.call(a1, RI, y1 - 0.4), p.call(a0, RI, y0 - 0.4))
		m.mat(&"concrete", CityKit.PALE)
		for w in [[RO, RO + 0.28, 1.15, -0.5], [RI - 0.22, RI, 0.95, -0.42]]:
			var r0: float = w[0]; var r1: float = w[1]; var ht: float = w[2]; var lo: float = w[3]
			m.quad(p.call(a0, r1, y0 + ht), p.call(a0, r1, y0 + lo), p.call(a1, r1, y1 + lo), p.call(a1, r1, y1 + ht))
			m.quad(p.call(a1, r0, y1 + ht), p.call(a1, r0, y1 + lo), p.call(a0, r0, y0 + lo), p.call(a0, r0, y0 + ht))
			m.quad(p.call(a0, r0, y0 + ht), p.call(a0, r1, y0 + ht), p.call(a1, r1, y1 + ht), p.call(a1, r0, y1 + ht))
	var rm := (RO + RI) / 2; var ln := 2 * RO * tan(da / 2) + 0.05; var tilt := atan2(up, rm * da)
	var q := Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, 0.0)
	m.solid(Vector3(rm, up / 2 - 0.2, 0), Vector3(RO - RI, 0.4, ln), Basis(Vector3.RIGHT, tilt))
	m.solid(Vector3(RO + 0.1, up / 2 + 0.35, 0), Vector3(0.3, 1.6, ln + 0.1), Basis(Vector3.RIGHT, tilt)).solid(Vector3(RI - 0.1, up / 2 + 0.28, 0), Vector3(0.24, 1.35, 2 * RI * tan(da / 2) + 0.1), Basis(Vector3.RIGHT, tilt))
	return CityKit.put(m.piece(id, &"concrete", 5200.0, 180.0, Vector3i(4, 1, 3)))

static func make() -> CityPlan:
	var st := PackedFloat32Array(); st.resize(LV); st.fill(H)
	var f := CityFrame.new(&"garage", "Kessler Garage", NX, NZ, B, B, st)
	var bands := [CityKit.SAFETY, CityKit.TEAL, CityKit.SIGNAL, CityKit.OCHRE, Color(0.25, 0.35, 0.6)]
	var deck := CityKit.slab(B, B, &"concrete", CityKit.DIM, &"ribs"); var top := CityKit.slab(B, B, &"asphalt", Color(1, 1, 1), &"ribs")
	for l in LV + 1:
		if l > 0:
			for i in NX: for k in NZ: f.floor_bay(i, l, k, top if l == LV else deck)
		if l == LV: break
		for i in NX + 1: for k in NZ + 1: f.pillar(i, l, k, CityKit.column(H, 0.85, 0.85, &"concrete", CityKit.PALE, bands[l]))
	for l in range(0, LV + 1):
		for i in NX: for s in [CityFrame.S, CityFrame.N]:
			if l == 0 and (i == 1 or i == 4): continue
			f.side(i, l, NZ - 1 if s == CityFrame.S else 0, s, edge(1 if l > 0 and l < LV and (i + l) % 2 == 0 else 0))
		for k in NZ: for s in [CityFrame.E, CityFrame.W]:
			if s == CityFrame.W and k >= 3: continue
			if l == 0 and k == 1: continue
			f.side(NX - 1 if s == CityFrame.E else 0, l, k, s, edge(1 if l > 0 and l < LV and (k + l) % 2 == 0 else 0))
	# the round ramp, on a ring of eight fins
	var fins: Array[PackedInt32Array] = []
	var fin := CityKit.wall(2.0, H, 0.5, &"concrete", CityKit.PALE)
	for l in LV:
		var now := PackedInt32Array()
		for q in 6:
			var a := TAU * (q + 0.5) / 6.0
			if cos(a) > 0.8: a += 0.0
			var b := Basis(Vector3.UP, a)
			now.append(f.p.add(fin, Transform3D(b, RC + Vector3(cos(a) * (RO - 0.7), f.ys[l], -sin(a) * (RO - 0.7))), CityPart.COLUMN, l, PackedInt32Array([fins[l - 1][q]]) if l > 0 else PackedInt32Array()))
		fins.append(now)
	var prev := -1
	for l in LV: for s in SEG:
		var a := TAU * s / SEG
		if l == 0 and s < 1: pass
		var on := PackedInt32Array([fins[l][int(floor(float(s) / SEG * 6.0)) % 6]])
		if prev >= 0: on.append(prev)
		prev = f.p.add(ramp(), Transform3D(Basis(Vector3.UP, a), RC + Vector3(0, f.ys[l] + H * s / SEG, 0)), CityPart.SLAB, l, on, 1)
	# landings between the ramp and the decks
	var land := CityKit.slab(3.2, 6.8, &"concrete", CityKit.DIM, &"bare")
	for l in range(1, LV + 1): f.p.add(land, Transform3D(Basis.IDENTITY, Vector3(-NX * B / 2 - 0.9, f.ys[l], RC.z)), CityPart.SLAB, l, PackedInt32Array([f.slab[Vector3i(0, l, 3)], f.slab[Vector3i(0, l, 4)]]), 1)
	CityDraft.add(f.p, RC + Vector3.UP * 0.12, 2.5, LV * H + 4.6)                             # the middle of the ramp: a way up to the roof
	f.p.insides.append(AABB(Vector3(-20.8, 0.2, -17.3), Vector3(41.6, LV * H - 0.6, 34.6)))
	return f.done()
