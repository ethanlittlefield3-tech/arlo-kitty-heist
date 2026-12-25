extends Node
## Which pieces cost the most triangles: ... --headless res://tests/city/count.tscn
func _ready() -> void:
	var rows := []; var all := 0
	for plan in CityPlans.all():
		var by := {}
		for p in plan.parts: by[p.piece] = by.get(p.piece, 0) + 1
		var sum := 0
		for id in by:
			var m := CityKit.piece(id).mesh; var t := 0; var far: Array = m.get_meta(&"far", []); var less := [0, 0]
			for s in m.get_surface_count():
				var n: int = m.surface_get_array_index_len(s) / 3; t += n
				for q in 2:
					var off: float = [CityMesher.FAR, CityMesher.FARTHER][q]
					if s < far.size() and far[s].has(off): n = (far[s][off] as PackedInt32Array).size() / 3
					less[q] += n
			rows.append([t * by[id], less[0] * by[id], less[1] * by[id], t, by[id], String(plan.id) + " " + String(id)]); sum += t * by[id]
		print("%8d  %s (%d parts)" % [sum, plan.id, plan.parts.size()]); all += sum
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("%8d  all" % all)
	print("    near       far   farther   one   how many")
	for r in rows.slice(0, 40): print("%8d  %8d  %8d  %4d x %4d  %s" % r)
	for q in 3: rows.sort_custom(func(a: Array, b: Array) -> bool: return a[q] > b[q]); print("all: %d" % rows.reduce(func(n: int, r: Array) -> int: return n + r[q], 0))
	get_tree().quit()
