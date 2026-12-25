extends TestCase
## The pieces the city is made of, each by itself: no window, no world.

func run() -> void:
	CityPlans.all()
	CityThings.kinds()
	var bad: Array[StringName] = []
	for p: CityPiece in CityKit.all():
		if p.mesh == null: continue
		for s in p.mesh.get_surface_count():
			var m := p.mesh.surface_get_material(s)
			if m and m.resource_name == &"foliage": continue              # cards are seen from both sides
			if inside_out(p.mesh.surface_get_arrays(s)): bad.append(p.id)
	check(bad.is_empty(), "Every piece shows its outside, none is inside out" + ("" if bad.is_empty() else ": %s" % [bad]))
	var wrong: Array[StringName] = []; var all := 0; var afar := 0
	for plan in CityPlans.all():
		var many := {}
		for p in plan.parts: many[p.piece] = int(many.get(p.piece, 0)) + 1
		for id: StringName in many:
			var m := CityKit.piece(id).mesh as ArrayMesh; var lods: Array = m.get_meta(&"far", []); var had: Array = m.get_meta(&"surfaces", [])
			for s in had.size():
				var a: Array = had[s]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var last := ix; var box := size_of(a, ix)
				for off: float in (lods[s] as Dictionary if s < lods.size() else {}):
					last = lods[s][off]; var now := size_of(a, last); var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = last
					if not box.grow(0.01).encloses(now) or not now.grow(off + 0.01).encloses(box) or inside_out(b): wrong.append(id)
				all += ix.size() / 3 * int(many[id]); afar += last.size() / 3 * int(many[id])
	check(wrong.is_empty(), "From afar every piece keeps its size and shows its outside" + ("" if wrong.is_empty() else ": %s" % [wrong]))
	check(afar < all * 0.45, "From afar the block costs less than half the triangles (%d of %d)" % [afar, all])
	var dark := dark_stairs()
	check(dark.is_empty(), "Every flight of stairs inside a house has a lamp by it" + ("" if dark.is_empty() else ": %d in the dark, the first at %s" % [dark.size(), dark[0]]))

static func size_of(a: Array, ix: PackedInt32Array) -> AABB:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var box := AABB(v[ix[0]], Vector3.ZERO) if not ix.is_empty() else AABB()
	for i in ix: box = box.expand(v[i])
	return box

## The flights of stairs in the houses that no lamp shines on: none within reach, or a wall between.
static func dark_stairs() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for plan in CityPlans.all():
		if plan.insides.is_empty(): continue
		var lamps: Array[Vector3] = []; var walls: Array[CityPart] = []; var flights: Array[Vector3] = []
		for p in plan.parts:
			for l in CityKit.piece(p.piece).lamps: lamps.append(p.xf * (l[0] as Vector3))
			if p.role == CityPart.WALL or p.role == CityPart.CORE: walls.append(p)
			if String(p.piece).begins_with("stairs_"): flights.append(p.xf * (CityKit.piece(p.piece).mesh.get_aabb().get_center() + Vector3.UP * 0.6))
		for at in flights:
			if not lamps.any(func(l: Vector3) -> bool: return l.distance_to(at) < 4.6 and not _wall_between(walls, at, l)): out.append(plan.xf * at)
	return out

static func _wall_between(walls: Array[CityPart], a: Vector3, b: Vector3) -> bool:
	for p in walls:
		if p.xf.origin.distance_squared_to(a) > 144.0: continue
		var piece := CityKit.piece(p.piece)
		for i in piece.box_size.size():
			var t := (p.xf * piece.box_xf[i]).affine_inverse(); var s := piece.box_size[i]
			if AABB(-s / 2, s).intersects_segment(t * a, t * b): return true
	return false

## True when a closed body in it has its front faces on the inside.
static func inside_out(a: Array) -> bool:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var same := {}; var up := PackedInt32Array(); var at := PackedInt32Array(); at.resize(v.size())
	for i in v.size():                                                   # corners at the same place are one
		var k := Vector3i((v[i] * 500.0).round())
		if not same.has(k): same[k] = up.size(); up.append(up.size())
		at[i] = same[k]
	for t in range(0, ix.size(), 3):                                     # faces that share a corner are one body
		var r := _top(up, at[ix[t]])
		for j in [1, 2]: up[_top(up, at[ix[t + j]])] = r
	var sums := {}; var areas := {}; var room := {}
	for t in range(0, ix.size(), 3):
		var r := _top(up, at[ix[t]]); var n := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]])      # front faces run clockwise
		sums[r] = sums.get(r, Vector3.ZERO) + n; areas[r] = areas.get(r, 0.0) + n.length(); room[r] = room.get(r, 0.0) + n.dot(v[ix[t]]) / 6.0
	for r: int in sums:
		if (sums[r] as Vector3).length() < 0.02 * float(areas[r]) and float(room[r]) < -0.0005: return true
	return false

static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i: i = up[i]
	return i
