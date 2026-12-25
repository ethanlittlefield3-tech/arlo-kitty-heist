class_name CityPreview extends RefCounted
## Stands a plan up as it is: nothing breaks. Used where the destruction code is not there, and
## for looking at a building by itself.

static func build(plan: CityPlan, parent: Node3D) -> Node3D:
	var root := Node3D.new(); root.name = String(plan.id).to_pascal_case(); root.transform = plan.xf
	var by := {}
	for p in plan.parts:
		if not by.has(p.piece): by[p.piece] = []
		by[p.piece].append(p)
	var bodies := {}
	for id in by:
		var piece := CityKit.piece(id); var list: Array = by[id]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = piece.mesh; mm.instance_count = list.size()
		var body: StaticBody3D = bodies.get(piece.stuff)
		if body == null:
			body = StaticBody3D.new(); body.collision_layer = Layers.WORLD; body.collision_mask = 0
			body.set_meta(&"surface", &"metal" if piece.stuff == &"steel" else piece.stuff); bodies[piece.stuff] = body
		var shapes: Array[BoxShape3D] = []
		for s in piece.box_size: var bs := BoxShape3D.new(); bs.size = s; shapes.append(bs)
		for i in list.size():
			var part: CityPart = list[i]
			mm.set_instance_transform(i, part.xf); mm.set_instance_color(i, part.tint)
			if part.role == CityPart.TRIM: continue
			for q in shapes.size():
				var o := body.create_shape_owner(body); body.shape_owner_set_transform(o, part.xf * piece.box_xf[q]); body.shape_owner_add_shape(o, shapes[q])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = String(id)
		if piece.seen > 0.0: mi.visibility_range_end = piece.seen + plan.bounds.size.length() * 0.5
		root.add_child(mi)
	for b in bodies.values(): root.add_child(b)
	parent.add_child(root)
	return root
