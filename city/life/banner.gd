class_name CityBanner extends RefCounted
## A long cloth hung from a short pole, 1.3 x 4.6 m, that moves in the wind. For plan.nodes.

static var _mesh := {}

static func make(kind: int) -> Node3D:
	var mi := MeshInstance3D.new(); mi.mesh = _cloth(kind); mi.visibility_range_end = 220.0; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return mi

static func _cloth(kind: int) -> ArrayMesh:
	if _mesh.has(kind): return _mesh[kind]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var w := 1.3; var h := 4.6; var rows := 12
	var base: Color = [Color(0.10, 0.27, 0.30), Color(0.62, 0.16, 0.08)][kind]; var band := Color(0.92, 0.62, 0.22); var pale := Color(0.93, 0.90, 0.82)
	for i in rows:
		var y0 := float(i) / rows; var y1 := float(i + 1) / rows; var c := pale if i in [2, 3, 4] else (band if i in [9] else base)
		for q in [[0.0, y0], [1.0, y0], [1.0, y1], [0.0, y0], [1.0, y1], [0.0, y1]]:
			st.set_color(c); st.set_uv(Vector2(q[0], q[1])); st.set_normal(Vector3.BACK); st.add_vertex(Vector3((q[0] - 0.5) * w, -q[1] * h, 0))
	# a wheel in the pale field, the sign of the line
	for i in 16:
		var a0 := TAU * i / 16; var a1 := TAU * (i + 1) / 16; var m := Vector3(0, -h * 3.5 / rows, 0.012)
		for q in [[a0, 0.44], [a1, 0.44], [a1, 0.30], [a0, 0.44], [a1, 0.30], [a0, 0.30]]:
			var p: Vector3 = m + Vector3(cos(q[0]), sin(q[0]), 0) * float(q[1]); st.set_color(base); st.set_uv(Vector2(p.x / w + 0.5, -p.y / h)); st.set_normal(Vector3.BACK); st.add_vertex(p)
	var mesh := st.commit(); var mt := ShaderMaterial.new(); mt.shader = load("res://city/life/cloth.gdshader"); CityWind.join(mt); mesh.surface_set_material(0, mt)
	_mesh[kind] = mesh
	return mesh
