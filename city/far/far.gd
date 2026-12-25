class_name CityFar extends Node3D
## What lies outside the field: more city in the haze, the bay in the west with hills behind it,
## and the railway going on. Nothing here is solid.

const SHORE := -176.0

func _ready() -> void:
	name = &"Far"
	_water(); _towers(); _line(); _hills(); add_child(CityCordon.new())

func _water() -> void:
	var pm := PlaneMesh.new(); pm.size = Vector2(1500, 3000); var mi := MeshInstance3D.new(); mi.mesh = pm; mi.position = Vector3(SHORE - 749.0, -3.0, 0); mi.name = &"Water"
	var m := ShaderMaterial.new(); m.shader = load("res://city/far/water.gdshader"); m.set_shader_parameter(&"t_grime", load("res://city/textures/grime.png")); mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	var q := CityMesher.new(); q.mat(&"stone", CityKit.COOL).box(Vector3(SHORE - 0.6, -1.4, 0), Vector3(1.6, 3.4, 1500), 0.0)      # the quay
	for z in range(-260, 261, 26): q.mat(&"metal", CityKit.DARK).tube(Vector3(SHORE + 1.2, 0, z), Vector3(SHORE + 1.2, 0.8, z), 0.25, 0.32, 8)
	var k := MeshInstance3D.new(); k.mesh = q.mesh(); k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.name = &"Quay"; add_child(k)

func _towers() -> void:
	var sky := CitySkyline.new(); var pads: Array[Transform3D] = []
	for gx in range(-1, 8): for gz in range(-5, 6):
		var c := Vector2(gx * 88.0, 7.0 + gz * 124.0)                  # the streets inside go on outside
		if absf(gx) <= 1 and absf(gz) <= 1: continue
		pads.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0, c.y)))
		for k in 6:
			var o := c + Vector2(-17.5 + 35 * (k % 2), -34 + 34 * (k / 2))
			if absf(o.x) >= 137 or absf(o.y) >= 137: sky.lot(o)
	for q in [Vector2(146, -62), Vector2(146, -96), Vector2(147, 14), Vector2(146, 48), Vector2(147, 84), Vector2(146, 118), Vector2(-20, -146), Vector2(17, -147), Vector2(-88, -148), Vector2(70, -146), Vector2(104, -147), Vector2(-68, 148), Vector2(-104, 147), Vector2(-20, 147), Vector2(18, 148), Vector2(66, 147), Vector2(103, 148)]: sky.lot(q, true)
	var box := BoxMesh.new(); box.size = Vector3.ONE; var am := ArrayMesh.new(); var a := box.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i].y += 0.5
	a[Mesh.ARRAY_VERTEX] = v; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new(); m.shader = load("res://city/far/far.gdshader"); m.set_shader_parameter(&"t_grime", load("res://city/textures/grime.png")); am.surface_set_material(0, m)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = am; mm.instance_count = sky.at.size()
	for i in sky.at.size(): mm.set_instance_transform(i, sky.at[i]); mm.set_instance_color(i, sky.tints[i]); mm.set_instance_custom_data(i, sky.looks[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = &"Towers"; add_child(mi)
	var tk := CityMesher.new(); tk.mat(&"metal", CityKit.DARK)
	for x in [-1.0, 1.0]: for z in [-1.0, 1.0]: tk.box(Vector3(x, 1.2, z), Vector3(0.2, 2.4, 0.2), 0.0)
	tk.mat(&"wood", Color(0.50, 0.36, 0.26)).tube(Vector3(0, 2.4, 0), Vector3(0, 5.2, 0), 1.62, 1.55, 10, true); tk.mat(&"metal", CityKit.DARK).tube(Vector3(0, 5.2, 0), Vector3(0, 6.3, 0), 1.74, 0.1, 10, false)
	_many(&"Tanks", tk.mesh(), sky.tanks)
	var pv := CityMesher.new(); pv.mat(&"paving", CityKit.WARM).box(Vector3(0, 0.06, 0), Vector3(69, 0.12, 105), 0.0)
	_many(&"Pads", pv.mesh(), pads)

func _many(what: StringName, mesh: Mesh, at: Array[Transform3D]) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i]); mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = what; add_child(mi)

## The viaduct goes on where the plan of the breakable one ends.
func _line() -> void:
	var m := CityMesher.new(); m.mat(&"concrete", CityKit.PALE)
	for q in [[Vector3(0, -0.9, 0), Vector3(14.1, 1.1, 4.2)], [Vector3(0, -0.45, 0), Vector3(14.1, 0.3, 6.8)], [Vector3(0, 0.05, 3.26), Vector3(14.1, 0.95, 0.24)], [Vector3(0, 0.05, -3.26), Vector3(14.1, 0.95, 0.24)]]: m.box(q[0], q[1], 0.0)
	m.box(Vector3(0, -6.0, 0), Vector3(1.6, 9.4, 2.4), 0.0); m.mat(&"gravel", CityKit.WARM).box(Vector3(0, -0.28, 0), Vector3(14.1, 0.1, 3.2), 0.0); m.mat(&"steel")
	for s in [-1.0, 1.0]: m.box(Vector3(0, -0.08, s * 0.75), Vector3(14.1, 0.16, 0.08), 0.0)
	var at: Array[Transform3D] = []
	for i in range(-60, 60):
		var s := i * 14.0 + 7.0
		if s > -35 * CityRail.STEP and s < 29 * CityRail.STEP: continue
		var c := CityLayout.rail_at(s); var d := CityLayout.rail_dir(s); at.append(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), c))
	_many(&"Line", m.mesh(), at)

func _hills() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new()
	for ring in 2:
		r.seed = 21 + ring; var rad := 1040.0 + ring * 130.0; var n := 72; var hs := PackedFloat32Array()
		for i in n + 1: hs.append((16.0 + ring * 20.0) * (0.55 + 0.45 * sin(i * 0.31 + ring * 2.0) + 0.35 * sin(i * 0.83 + ring) + 0.25 * r.randf()))
		for i in n:
			var a0 := lerpf(PI * 0.52, PI * 1.48, float(i) / n); var a1 := lerpf(PI * 0.52, PI * 1.48, float(i + 1) / n); var p0 := Vector3(cos(a0) * rad, -4, sin(a0) * rad); var p1 := Vector3(cos(a1) * rad, -4, sin(a1) * rad)
			for v in [p0, p1, p1 + Vector3.UP * (hs[i + 1] + 4), p0, p1 + Vector3.UP * (hs[i + 1] + 4), p0 + Vector3.UP * (hs[i] + 4)]: st.set_normal(-Vector3(v.x, -300, v.z).normalized()); st.add_vertex(v)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.16, 0.17, 0.19); m.roughness = 1.0; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.metallic_specular = 0.0
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = &"Hills"; add_child(mi)
