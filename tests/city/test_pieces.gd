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
