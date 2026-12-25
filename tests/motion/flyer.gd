class_name MotionFlyer
extends Robot
## A flying robot of grey boxes: a body, four rotor arms, a gun under it. For the motion kit.

var kg := 900.0
var fly_to := Vector3(0, 8, 0)


func _build() -> void:
	hud_name = "FLYER"
	max_hull = 150.0
	size = 0.9
	var c := _piece(&"core", kg * 0.6, null, Vector3(0, 0, 0), Vector3(1.5, 0.6, 2.0), Vector3.ZERO, Color(0.17, 0.18, 0.21))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_piece(StringName("arm%d%d" % [int(x), int(z)]), kg * 0.06, c, Vector3(0.7 * x, 0.1, 0.8 * z), Vector3(1.5, 0.16, 0.4), Vector3(0.75 * x, 0.05, 0.2 * z), Color(0.26, 0.27, 0.32))
	var gun := _piece(&"gun", kg * 0.1, c, Vector3(0, -0.4, -0.3), Vector3(0.3, 0.3, 1.5), Vector3(0, -0.1, -0.6), Color(0.55, 0.29, 0.13))
	gun.weak = true


func _piece(id: StringName, mass: float, on: RobotPart, at: Vector3, box: Vector3, mid: Vector3, color: Color) -> RobotPart:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	b.material = mat
	m.mesh = b
	m.position = mid
	var s := BoxShape3D.new()
	s.size = box
	return add_part(id, mass, on, Transform3D(Basis.IDENTITY, at), m, [[s, Transform3D(Basis.IDENTITY, mid)]])


func _ready_robot() -> void:
	fly_to = core.global_position


func _move(dt: float) -> void:
	if flung or is_hauled:
		core.gravity_scale = 1.0
		return
	core.gravity_scale = 0.0
	var want := ((fly_to - core.global_position) * 2.0).limit_length(12.0)
	var gain := (want - core.linear_velocity).limit_length(14.0 * dt)
	core.linear_velocity += gain
	# It leans into where it is pushed to, like every quadcopter.
	var up := (Vector3.UP * 9.8 + gain / dt).normalized()
	core.angular_velocity *= exp(-7.0 * dt)
	core.angular_velocity += core.global_basis.y.cross(up) * 40.0 * dt
