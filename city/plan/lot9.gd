class_name CityLot9 extends RefCounted
## Lot 9: a building half built. Raw concrete floors below, bare steel above, a core that is
## ahead of the rest, and gaps everywhere to swing through.

const NX := 4
const NZ := 4
const B := 7.0
const H := 4.6
const LV := 9
const STEEL := 5                      # steel from this storey up
const GAPS := {1: [[1, 2]], 2: [[1, 2], [3, 0]], 3: [[1, 2], [0, 3]], 4: [[1, 2], [2, 3]], 5: [[1, 2], [3, 3]], 6: [[0, 0], [0, 1], [1, 2], [2, 3], [3, 3]], 7: [[0, 0], [0, 1], [0, 2], [1, 2], [2, 3], [3, 1], [3, 3]], 8: [[0, 0], [0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3], [3, 2], [3, 3]], 9: [[0, 0], [0, 1], [0, 2], [0, 3], [1, 0], [1, 2], [1, 3], [2, 0], [2, 1], [2, 2], [2, 3], [3, 0], [3, 1], [3, 2], [3, 3]]}

const NETS := [[3, 4, 0, CityFrame.N], [2, 4, 0, CityFrame.N], [0, 2, 0, CityFrame.N], [1, 2, 0, CityFrame.N], [0, 3, 1, CityFrame.W], [0, 3, 2, CityFrame.W], [2, 3, 3, CityFrame.S], [3, 1, 3, CityFrame.S]]      # bay, storey, bay, side: where no scaffolding stands
const DECK := 8                       # the work platform where the game begins: open to the sky, the sun behind it

static func core(i: int, k: int) -> bool: return i == 2 and k == 2
## The steel of the last storey is not there yet over the north-east corner of the platform.
static func bare(i: int, l: int, k: int) -> bool: return l == DECK and i >= 3 and k <= 1

static func make() -> CityPlan:
	var st := PackedFloat32Array(); st.resize(LV); st.fill(H)
	var f := CityFrame.new(&"lot9", "Lot 9", NX, NZ, B, B, st)
	var c := CityKit.column(H, 0.8, 0.8, &"concrete", CityKit.WARM); var s_post := CityKit.post(H)
	var raw := CityKit.slab(B, B, &"concrete", CityKit.WARM, &"bare"); var deck := CityKit.slab(B, B, &"wood", Color(0.80, 0.62, 0.42), &"bare", 0.22, true)
	var ib := CityKit.beam(B, 0.34, 0.55, &"metal", Color(0.62, 0.24, 0.14)); var cw := CityKit.wall(B, H, 0.35, &"concrete", CityKit.WARM); var cd := CityKit.wall(B, H, 0.35, &"concrete", CityKit.WARM, Vector2(3.2, 3.4))
	for l in LV + 1:
		var frame := {}
		if l > STEEL:                                    # steel beams along the grid
			for i in NX: for k in NZ + 1:
				if l == LV and ((i + k) % 3 == 0 or bare(i, l - 1, k) or bare(i + 1, l - 1, k)): continue
				frame[Vector3i(i, 0, k)] = f.p.add(ib, Transform3D(Basis.IDENTITY, (f.node(i, k, f.ys[l] - 0.22) + f.node(i + 1, k, f.ys[l] - 0.22)) / 2), CityPart.BEAM, l, PackedInt32Array([f.col[Vector3i(i, l - 1, k)], f.col[Vector3i(i + 1, l - 1, k)]]), 2)
			for i in NX + 1: for k in NZ:
				if l == LV and ((i + k) % 3 == 1 or bare(i, l - 1, k) or bare(i, l - 1, k + 1)): continue
				frame[Vector3i(i, 1, k)] = f.p.add(ib, Transform3D(Basis(Vector3.UP, PI / 2), (f.node(i, k, f.ys[l] - 0.22) + f.node(i, k + 1, f.ys[l] - 0.22)) / 2), CityPart.BEAM, l, PackedInt32Array([f.col[Vector3i(i, l - 1, k)], f.col[Vector3i(i, l - 1, k + 1)]]), 2)
		if l > 0:
			for i in NX: for k in NZ:
				if core(i, k) or [i, k] in GAPS.get(l, []): continue
				f.floor_bay(i, l, k, raw if l <= STEEL or l == DECK else deck)
		if l == LV: break
		for i in NX + 1: for k in NZ + 1:
			if not bare(i, l, k): f.pillar(i, l, k, c if l < STEEL else s_post)
	var under := {}
	for l in LV + 2:
		for s in 4:
			var on := PackedInt32Array([under[s]]) if under.has(s) else PackedInt32Array()
			var y := l * H; var a: float = [0.0, PI / 2, PI, -PI / 2][s]; var b := Basis(Vector3.UP, a)
			under[s] = f.p.add(cd if s == 0 else cw, Transform3D(b, f.mid(2, 2, y) + b.z * 3.3), CityPart.CORE, l, on)
			if l == LV + 1: f.p.add(form(), Transform3D(b, f.mid(2, 2, y) + b.z * 3.48), CityPart.PROP, l, PackedInt32Array([under[s]]))
	# safety nets: whoever falls off the site, or down the gap in the middle of it, comes back up
	for q in NETS: CityCloths.add_fan(f, q[0], q[1], q[2], q[3])
	CityCloths.add_over(f.p, f.mid(1, 2, f.ys[1] - 0.1), 6.1, PackedInt32Array([f.col[Vector3i(1, 0, 2)], f.col[Vector3i(2, 0, 2)], f.col[Vector3i(1, 0, 3)], f.col[Vector3i(2, 0, 3)]]), 1)
	f.p.insides.append(AABB(Vector3(-13.6, 0.2, -13.6), Vector3(27.2, STEEL * H - 0.6, 27.2)))
	return f.done()

## The climbing form round the top of the core: steel frames and boards, a walk to stand on, bare rods above.
static func form() -> StringName:
	var id := &"l9_form"
	if CityKit.has(id): return id
	var m := CityMesher.new(); m.mat(&"metal", Color(0.10, 0.24, 0.42)); m.box(Vector3(0, 2.5, 0.06), Vector3(7.3, 4.9, 0.10), 0.0)
	for i in 8: m.box(Vector3(-3.55 + i * 7.1 / 7.0, 2.5, 0.20), Vector3(0.12, 4.9, 0.20), 0.0)
	m.mat(&"metal", CityKit.SAFETY)
	for y in [0.9, 2.5, 4.1]: m.box(Vector3(0, y, 0.36), Vector3(7.3, 0.20, 0.12), 0.0)
	m.mat(&"wood", Color(0.86, 0.70, 0.48), 0.0, true).box(Vector3(0, 0.02, 1.05), Vector3(8.2, 0.08, 1.3), 0.0); m.mat(&"metal", CityKit.SAFETY)
	for i in 5: m.box(Vector3(-4.0 + i * 2.0, 0.58, 1.66), Vector3(0.06, 1.1, 0.06), 0.0); m.bar(Vector3(-4.0 + i * 2.0, -1.5, 0.05), Vector3(-4.0 + i * 2.0, -0.04, 1.6), 0.08)
	for y in [0.6, 1.1]: m.box(Vector3(0, y, 1.66), Vector3(8.1, 0.06, 0.06), 0.0)
	m.mat(&"rust", Color.WHITE)
	for i in 12: m.box(Vector3(-3.3 + i * 0.6, 5.35, -0.12 - 0.12 * (i % 2)), Vector3(0.05, 1.1, 0.05), 0.0)
	m.solid(Vector3(0, 2.5, 0.2), Vector3(7.3, 4.9, 0.4)).solid(Vector3(0, 0.0, 1.05), Vector3(8.2, 0.12, 1.3)).solid(Vector3(0, 0.58, 1.66), Vector3(8.1, 1.1, 0.08))
	return CityKit.put(m.piece(id, &"steel", 1900.0, 140.0, Vector3i(3, 2, 1)))
