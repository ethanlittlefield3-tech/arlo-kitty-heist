class_name WallPieces
## Cuts the title's wall into about a hundred pieces, small near the blow and large far from it, as one mesh.
## Two neighbours share a ragged edge, made from both their numbers, so the wall is whole until they move.
## Each corner carries the middle of its piece (UV), four dice (COLOR), and how far it is from the edge and
## which way that edge looks (CUSTOM0). Takes some thirty milliseconds, so the wall lets a thread do it.
## (The effects thread's.)

## The mesh's arrays for a picture of this size, struck at `at`.
static func arrays(size: Vector2, at: Vector2) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var full := Rect2(Vector2.ZERO, size).grow(size.y * 0.02)
	var seeds := PackedVector2Array()
	for ring in 7:
		var r := size.y * (0.07 + 0.045 * ring + 0.030 * ring * ring)
		var n := 6 + ring * 3
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.32, 0.32)) / n + ring * 0.6
			var p := at + Vector2(cos(a), sin(a)) * r * rng.randf_range(0.82, 1.18)
			if full.has_point(p):
				seeds.append(p)
	for i in 26:
		seeds.append(full.position + full.size * Vector2(rng.randf(), rng.randf()))
	var verts := PackedVector2Array()
	var mids := PackedVector2Array()
	var dice := PackedColorArray()
	var more := PackedFloat32Array()
	var order := _by_distance(seeds, at)
	order.reverse()                                     # the near ones are drawn last: they fly in front
	for o in order:
		var i := int(o.y)
		var cell := PackedVector2Array([full.position, Vector2(full.end.x, full.position.y), full.end, Vector2(full.position.x, full.end.y)])
		var who := PackedInt32Array([-1, -1, -1, -1])   # who lives beyond each edge
		var wide := INF
		for near in _by_distance(seeds, seeds[i]):
			var j := int(near.y)
			if i == j:
				continue
			if near.x > 2.0 * wide or cell.size() < 3:
				break
			_keep_side(cell, who, (seeds[i] + seeds[j]) * 0.5, seeds[j] - seeds[i], j)
			wide = 0.0
			for p in cell:
				wide = maxf(wide, p.distance_to(seeds[i]))
		if cell.size() < 3:
			continue
		var edge := PackedVector2Array()
		var mid := Vector2.ZERO
		for n in cell.size():
			edge.append(cell[n])
			edge.append_array(_ragged(cell[n], cell[(n + 1) % cell.size()], i, who[n], size.y))
			mid += cell[n] / cell.size()
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		for n in edge.size():
			var a := edge[n]
			var b := edge[(n + 1) % edge.size()]
			if a.distance_squared_to(b) < 0.01:
				continue
			var out := (b - a).orthogonal().normalized()
			if out.dot(a - mid) < 0.0:
				out = -out
			verts.append_array([mid, a, b])
			mids.append_array([mid, mid, mid])
			dice.append_array([c, c, c])
			more.append_array([maxf(0.0, out.dot(a - mid)), out.x, out.y, 0.0, 0.0, out.x, out.y, 0.0, 0.0, out.x, out.y, 0.0])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = verts
	all[Mesh.ARRAY_TEX_UV] = mids
	all[Mesh.ARRAY_COLOR] = dice
	all[Mesh.ARRAY_CUSTOM0] = more
	return all

static func mesh(from: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

## (distance, which one), nearest first.
static func _by_distance(some: PackedVector2Array, from: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(some.size())
	for i in some.size():
		out[i] = Vector2(some[i].distance_to(from), i)
	out.sort()
	return out

## The corners between a and b of the edge that pieces i and j share: the same ones whoever asks.
static func _ragged(a: Vector2, b: Vector2, i: int, j: int, high: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var long := a.distance_to(b)
	var n := clampi(int(long / (high * 0.022)), 1, 9)
	if j < 0 or n < 2:
		return pts
	if i > j:
		var other := a
		a = b
		b = other
	var rng := RandomNumberGenerator.new()
	rng.seed = mini(i, j) * 1000 + maxi(i, j)
	var side := (b - a).orthogonal().normalized()
	var way := 0.0
	for k in range(1, n):
		way = way * 0.45 + rng.randf_range(-1.0, 1.0)
		pts.append(a.lerp(b, (k + rng.randf_range(-0.3, 0.3)) / n) + side * way * minf(long * 0.075, high * 0.010) * minf(1.0, 2.4 * mini(k, n - k) / n))
	if i > j:
		pts.reverse()
	return pts

## Cuts off what lies beyond the line through `on`; `j` lives there.
static func _keep_side(poly: PackedVector2Array, who: PackedInt32Array, on: Vector2, out: Vector2, j: int) -> void:
	var keep := PackedVector2Array()
	var names := PackedInt32Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := (a - on).dot(out)
		var db := (b - on).dot(out)
		if da <= 0.0:
			keep.append(a)
			names.append(who[i])
			if db > 0.0:
				keep.append(a.lerp(b, da / (da - db)))
				names.append(j)
		elif db <= 0.0:
			keep.append(a.lerp(b, da / (da - db)))
			names.append(who[i])
	poly.clear()
	poly.append_array(keep)
	who.clear()
	who.append_array(names)
