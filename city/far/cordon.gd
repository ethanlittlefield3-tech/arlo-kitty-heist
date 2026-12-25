class_name CityCordon extends Node3D
## The streets are closed: outside the field, at the end of each of them, cars with flashing lamps
## stand behind a row of barriers. Nothing here can be reached. The cars are drawn street by street, so
## that only those cost something that are in the picture: a car has over 6,000 triangles, drawn twice.

## Where a street leaves the block, and which way it goes on.
const ENDS := [[Vector3(-44, 0, -118), Vector3(0, 0, -1)], [Vector3(44, 0, -118), Vector3(0, 0, -1)], [Vector3(-44, 0, 118), Vector3(0, 0, 1)], [Vector3(44, 0, 118), Vector3(0, 0, 1)], [Vector3(118, 0, -55), Vector3(1, 0, 0)], [Vector3(118, 0, 69), Vector3(1, 0, 0)], [Vector3(-118, 0, -55), Vector3(-1, 0, 0)], [Vector3(-118, 0, 69), Vector3(-1, 0, 0)]]
const RED := Color(1.0, 0.07, 0.03)
const BLUE := Color(0.10, 0.22, 1.0)

func _ready() -> void:
	name = &"Cordon"; var r := RandomNumberGenerator.new(); r.seed = 31; var low: Array[Transform3D] = []; var big: Array[Transform3D] = []; var bars: Array[Transform3D] = []; var bar: Array[Transform3D] = []; var lamps := []
	for q in ENDS:
		var b := Basis(Vector3.UP, atan2(-q[1].x, -q[1].z)); var at := func(x: float, z: float, turn: float) -> Transform3D: return Transform3D(b * Basis(Vector3.UP, turn), q[0] + b * Vector3(x, 0, -z))
		for i in 6: bars.append(at.call(-9.0 + i * 3.6 + r.randf_range(-0.2, 0.2), 4.6 + r.randf_range(-0.3, 0.3), r.randf_range(-0.12, 0.12)))
		low.append(at.call(-5.2, 9.0, PI / 2 - 0.45)); low.append(at.call(4.8, 9.6, -PI / 2 + 0.35)); big.append(at.call(-1.0 if r.randf() < 0.5 else 1.6, 16.5, PI / 2 + r.randf_range(-0.2, 0.2)))
	for i in low.size() + big.size():
		var car: Transform3D = low[i] if i < low.size() else big[i - low.size()]; var y := 1.52 if i < low.size() else 2.35; var z := 0.25 if i < low.size() else -1.0; var beat := r.randf(); var pace := r.randf_range(0.95, 1.2)
		bar.append(car.translated_local(Vector3(0, y, z)))
		for s in 2: lamps.append([car * Vector3(-0.42 + 0.84 * s, y + 0.12, z), 6.5, RED if s == 0 else BLUE, Color(beat + 0.5 * s, 0, pace)])
		lamps.append([Vector3(car.origin.x, 0.05, car.origin.z), 17.0, RED, Color(beat, 1, pace)]); lamps.append([Vector3(car.origin.x, 0.06, car.origin.z), 17.0, BLUE, Color(beat + 0.5, 1, pace)])
	for i in big.size(): _cars(&"sedan", low.slice(i * 2, i * 2 + 2), Color(0.80, 0.82, 0.84)); _cars(&"van", big.slice(i, i + 1), Color(0.05, 0.08, 0.16))
	var m := CityMesher.new(); m.mat(&"metal", CityKit.DARK).box(Vector3(0, 0.03, 0), Vector3(1.3, 0.08, 0.34), 0.0); m.mat(&"plaster", RED, 0.5).box(Vector3(-0.36, 0.13, 0), Vector3(0.52, 0.13, 0.28), 0.02); m.mat(&"plaster", BLUE, 0.5).box(Vector3(0.36, 0.13, 0), Vector3(0.52, 0.13, 0.28), 0.02)
	_many(&"Bars", m.mesh(), bar)
	m = CityMesher.new()
	for y in [0.55, 0.98]:
		for i in 6: m.mat(&"plaster", CityKit.SIGNAL if i % 2 == 0 else Color(0.92, 0.91, 0.88)).box(Vector3(-1.0 + i * 0.4, y, 0), Vector3(0.4, 0.26, 0.05), 0.0)
	m.mat(&"metal", CityKit.DIM)
	for x in [-1.05, 1.05]: m.bar(Vector3(x, 0, -0.35), Vector3(x, 1.2, 0), 0.06).bar(Vector3(x, 0, 0.35), Vector3(x, 1.2, 0), 0.06)
	_many(&"Barriers", m.mesh(), bars)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; var pm := PlaneMesh.new(); pm.size = Vector2.ONE; mm.mesh = pm; mm.instance_count = lamps.size()
	for i in lamps.size(): mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(lamps[i][1], 1, lamps[i][1])), lamps[i][0])); mm.set_instance_color(i, lamps[i][2]); mm.set_instance_custom_data(i, lamps[i][3])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = &"Lamps"; var mt := ShaderMaterial.new(); mt.shader = preload("res://city/far/beacon.gdshader"); mt.render_priority = -1; mi.material_override = mt; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _cars(kind: StringName, at: Array[Transform3D], paint: Color) -> void:
	var mi := _many(kind, BigCar.with_wheels(kind, CarLook.of(kind)), at); mi.set_instance_shader_parameter(&"paint", paint); mi.set_instance_shader_parameter(&"gloss", 1.0); mi.set_instance_shader_parameter(&"lights", 1.0)

func _many(what: StringName, mesh: Mesh, at: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i]); mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = what; add_child(mi); return mi
