extends Node
## Which pieces cost the most triangles: ... --headless res://tests/city/count.tscn
func _ready() -> void:
	var rows := []; var all := 0
	for plan in CityPlans.all():
		var by := {}
		for p in plan.parts: by[p.piece] = by.get(p.piece, 0) + 1
		var sum := 0
		for id in by:
			var m := CityKit.piece(id).mesh; var t := 0
			for s in m.get_surface_count(): t += m.surface_get_array_index_len(s) / 3
			rows.append([t * by[id], t, by[id], String(plan.id) + " " + String(id)]); sum += t * by[id]
		print("%8d  %s (%d parts)" % [sum, plan.id, plan.parts.size()]); all += sum
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("%8d  all" % all)
	for r in rows.slice(0, 32): print("%8d = %4d x %4d  %s" % r)
	get_tree().quit()
