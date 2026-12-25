class_name CityClock extends Node3D
## The hands of the station clock, on both of its faces. It is twenty to seven, and time goes on.

var _hands: Array[Node3D] = []
var _t := 18.0 * 3600.0 + 40.0 * 60.0
var _next := 0.0

func _ready() -> void:
	for s in 2:
		var face := Node3D.new(); face.transform = Transform3D(Basis(Vector3.UP, PI * s), Vector3(0, 0, 0.56 if s == 0 else -0.56)); add_child(face)
		for q in [[0.13, 1.15, -0.02], [0.09, 1.72, 0.0]]:
			var m := CityMesher.new(); m.mat(&"metal", CityKit.DARK).box(Vector3(0, q[1] * 0.42, q[2]), Vector3(q[0], q[1] * 1.16, 0.03), 0.0)
			var mi := MeshInstance3D.new(); mi.mesh = m.mesh(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 220.0; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; face.add_child(mi); _hands.append(mi)
	_turn()

func _process(dt: float) -> void:
	_t += dt; _next -= dt
	if _next <= 0.0: _next = 5.0; _turn()

func _turn() -> void:
	for i in _hands.size():
		var a := TAU * fmod(_t / (43200.0 if i % 2 == 0 else 3600.0), 1.0); _hands[i].rotation.z = -a
