class_name CityLot9 extends RefCounted
## Lot 9: a building half built. Raw concrete floors below, bare steel above, a core that is
## ahead of the rest, and gaps everywhere to swing through.

const NX := 4
const NZ := 4
const B := 7.0
const H := 4.6
const LV := 9
const STEEL := 5                      # steel from this storey up
const GAPS := {1: [[1, 2]], 2: [[1, 2], [3, 0]], 3: [[1, 2], [0, 3]], 4: [[1, 2], [2, 3]], 5: [[1, 2], [3, 3]], 6: [[0, 0], [0, 1], [1, 2], [2, 3], [3, 3]], 7: [[0, 0], [0, 1], [0, 2], [1, 2], [2, 3], [3, 1], [3, 3]], 8: [[0, 0], [0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3], [3, 1], [3, 2], [3, 3]], 9: [[0, 0], [0, 1], [0, 2], [0, 3], [1, 0], [1, 2], [1, 3], [2, 0], [2, 2], [2, 3], [3, 0], [3, 1], [3, 2], [3, 3]]}

static func core(i: int, k: int) -> bool: return i == 2 and k == 1

static func make() -> CityPlan:
	var st := PackedFloat32Array(); st.resize(LV); st.fill(H)
	var f := CityFrame.new(&"lot9", "Lot 9", NX, NZ, B, B, st)
	var c := CityKit.column(H, 0.8, 0.8, &"concrete", CityKit.WARM); var s_post := CityKit.post(H)
	var raw := CityKit.slab(B, B, &"concrete", CityKit.WARM, &"bare"); var deck := CityKit.slab(B, B, &"corrugated", CityKit.COOL, &"bare", 0.22, true)
	var ib := CityKit.beam(B, 0.34, 0.55, &"metal", Color(0.62, 0.24, 0.14)); var cw := CityKit.wall(B, H, 0.35, &"concrete", CityKit.WARM); var cd := CityKit.wall(B, H, 0.35, &"concrete", CityKit.WARM, Vector2(3.2, 3.4))
	for l in LV + 1:
		var frame := {}
		if l > STEEL:                                    # steel beams along the grid
			for i in NX: for k in NZ + 1:
				if l == LV and (i + k) % 3 == 0: continue
				frame[Vector3i(i, 0, k)] = f.p.add(ib, Transform3D(Basis.IDENTITY, (f.node(i, k, f.ys[l] - 0.22) + f.node(i + 1, k, f.ys[l] - 0.22)) / 2), CityPart.BEAM, l, PackedInt32Array([f.col[Vector3i(i, l - 1, k)], f.col[Vector3i(i + 1, l - 1, k)]]), 2)
			for i in NX + 1: for k in NZ:
				if l == LV and (i + k) % 3 == 1: continue
				frame[Vector3i(i, 1, k)] = f.p.add(ib, Transform3D(Basis(Vector3.UP, PI / 2), (f.node(i, k, f.ys[l] - 0.22) + f.node(i, k + 1, f.ys[l] - 0.22)) / 2), CityPart.BEAM, l, PackedInt32Array([f.col[Vector3i(i, l - 1, k)], f.col[Vector3i(i, l - 1, k + 1)]]), 2)
		if l > 0:
			for i in NX: for k in NZ:
				if core(i, k) or [i, k] in GAPS.get(l, []): continue
				f.floor_bay(i, l, k, raw if l <= STEEL else deck)
		if l == LV: break
		for i in NX + 1: for k in NZ + 1: f.pillar(i, l, k, c if l < STEEL else s_post)
	var under := {}
	for l in LV + 2:
		for s in 4:
			var on := PackedInt32Array([under[s]]) if under.has(s) else PackedInt32Array()
			var y := l * H; var a: float = [0.0, PI / 2, PI, -PI / 2][s]; var b := Basis(Vector3.UP, a)
			under[s] = f.p.add(cd if s == 0 else cw, Transform3D(b, f.mid(2, 1, y) + b.z * 3.3), CityPart.CORE, l, on)
	f.p.insides.append(AABB(Vector3(-13.6, 0.2, -13.6), Vector3(27.2, STEEL * H - 0.6, 27.2)))
	return f.done()
