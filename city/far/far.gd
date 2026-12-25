class_name CityFar extends Node3D
## What lies outside the field: more city in the haze, the bay in the west with hills behind it,
## and the railway going on. Nothing here is solid.

const SHORE := -176.0

func _ready() -> void:
	name = &"Far"
	_water(); _towers(); _line(); _hills()

func _water() -> void:
	var pm := PlaneMesh.new(); pm.size = Vector2(1500, 3000); var mi := MeshInstance3D.new(); mi.mesh = pm; mi.position = Vector3(SHORE - 749.0, -3.0, 0); mi.name = &"Water"
	var m := ShaderMaterial.new(); m.shader = load("res://city/far/water.gdshader"); m.set_shader_parameter(&"t_grime", load("res://city/textures/grime.png")); mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	var q := CityMesher.new(); q.mat(&"stone", CityKit.COOL).box(Vector3(SHORE - 0.6, -1.4, 0), Vector3(1.6, 3.4, 1500), 0.0)      # the quay
	for z in range(-260, 261, 26): q.mat(&"metal", CityKit.DARK).tube(Vector3(SHORE + 1.2, 0, z), Vector3(SHORE + 1.2, 0.8, z), 0.25, 0.32, 8)
	var k := MeshInstance3D.new(); k.mesh = q.mesh(); k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.name = &"Quay"; add_child(k)

func _towers() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 9; var xs: Array[Transform3D] = []; var cs: Array[Color] = []; var looks: Array[Color] = []
	var tones := [Color(0.60, 0.59, 0.57), Color(0.50, 0.51, 0.53), Color(0.66, 0.60, 0.52), Color(0.46, 0.30, 0.23), Color(0.55, 0.57, 0.59), Color(0.40, 0.42, 0.46), Color(0.58, 0.48, 0.40)]
	var pads: Array[Transform3D] = []
	for gx in range(-2, 8): for gz in range(-5, 6):
		var c := Vector2(gx * 88.0, 7.0 + gz * 124.0)                  # the streets inside go on outside
		if absf(gx) <= 1 and absf(gz) <= 1 and gx > -2: continue
		if gx <= -2: continue
		pads.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0, c.y)))
		for k in 6: _tower(r, c + Vector2(-17.5 + 35 * (k % 2), -34 + 34 * (k / 2)), tones, xs, cs, looks)
	for q in [Vector2(146, -62), Vector2(146, -96), Vector2(147, 14), Vector2(146, 48), Vector2(147, 84), Vector2(146, 118), Vector2(-20, -146), Vector2(17, -147), Vector2(-88, -148), Vector2(70, -146), Vector2(104, -147), Vector2(-68, 148), Vector2(-104, 147), Vector2(-20, 147), Vector2(18, 148), Vector2(66, 147), Vector2(103, 148)]: _tower(r, q, tones, xs, cs, looks, true)
	var box := BoxMesh.new(); box.size = Vector3.ONE; var am := ArrayMesh.new(); var a := box.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i].y += 0.5
	a[Mesh.ARRAY_VERTEX] = v; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new(); m.shader = load("res://city/far/far.gdshader"); m.set_shader_parameter(&"t_grime", load("res://city/textures/grime.png")); am.surface_set_material(0, m)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = am; mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i]); mm.set_instance_color(i, cs[i]); mm.set_instance_custom_data(i, looks[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = &"Towers"; add_child(mi)

	var pv := CityMesher.new(); pv.mat(&"paving", CityKit.WARM).box(Vector3(0, 0.06, 0), Vector3(69, 0.12, 105), 0.0)
	var pm := MultiMesh.new(); pm.transform_format = MultiMesh.TRANSFORM_3D; pm.use_colors = true; pm.mesh = pv.mesh(); pm.instance_count = pads.size()
	for i in pads.size(): pm.set_instance_transform(i, pads[i]); pm.set_instance_color(i, Color.WHITE)
	var pi := MultiMeshInstance3D.new(); pi.multimesh = pm; pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pi.name = &"Pads"; add_child(pi)

func _tower(r: RandomNumberGenerator, o: Vector2, tones: Array, xs: Array[Transform3D], cs: Array[Color], looks: Array[Color], first := false) -> void:
	if not first and absf(o.x) < 137 and absf(o.y) < 137: return
	if not first and r.randf() < 0.10: return
	var dist := o.length(); var w := r.randf_range(24, 33) if not first else r.randf_range(26, 32); var d := r.randf_range(25, 32.5) if not first else r.randf_range(24, 29)
	var tall := r.randf(); var h := lerpf(14.0, 34.0, r.randf())
	if dist > 210 and tall > 0.55: h = lerpf(34, 74, r.randf())
	if dist > 280 and tall > 0.80: h = lerpf(74, 150, r.randf())
	if o.x < -60: h = minf(h, 22.0)                                  # leave the sun its place
	h = roundf(h / 3.6) * 3.6 + 1.4; var tone: Color = tones[r.randi() % tones.size()] * r.randf_range(0.82, 1.08); var look := Color(r.randf(), r.randf_range(1.9, 3.6), 3.6, r.randf_range(0.46, 0.78))
	xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w, h, d)), Vector3(o.x, 0, o.y))); cs.append(tone); looks.append(look)
	if h > 50 and r.randf() < 0.75:
		var up := roundf(h * r.randf_range(0.15, 0.4) / 3.6) * 3.6; xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w * 0.68, up, d * 0.68)), Vector3(o.x, h, o.y))); cs.append(tone); looks.append(look); h += up
	for k in 1 + r.randi() % 3:                                      # lift houses, tanks, plant on the roof
		var s := Vector3(r.randf_range(3, 8), r.randf_range(1.6, 4.2), r.randf_range(3, 8))
		xs.append(Transform3D(Basis.IDENTITY.scaled(s), Vector3(o.x + r.randf_range(-6, 6), h, o.y + r.randf_range(-6, 6)))); cs.append(tone * 0.75); looks.append(Color(0.1, 90, 90, 0))
	if h > 80: xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.5, h * 0.18, 0.5)), Vector3(o.x, h, o.y))); cs.append(Color(0.3, 0.3, 0.32)); looks.append(Color(0.1, 90, 90, 0))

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
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = m.mesh(); mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i]); mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = &"Line"; add_child(mi)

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
