class_name MotionStrider
extends Robot
## A walking robot of grey boxes: a chest on two legs, a head, two arms of two pieces, a mast. It is
## what the motion kit is tried on, and an example of how a robot uses it.

var kg := 8000.0
var tall := 3.3
var walk := Vector3.ZERO
var face := Vector3.INF
var gait: Gait
var steps := 0


func _build() -> void:
	hud_name = "STRIDER"
	max_hull = 600.0
	var c := _piece(&"core", kg * 0.55, null, Vector3(0, tall, 0), Vector3(2.2, 1.7, 1.8), Vector3(0, 0.45, 0), Color(0.62, 0.63, 0.66))
	var head := _piece(&"head", kg * 0.03, c, Vector3(0, 1.45, -0.45), Vector3(0.8, 0.55, 0.9), Vector3(0, 0.15, -0.25), Color(0.85, 0.45, 0.15))
	head.weak = true
	_piece(&"mast", kg * 0.005, c, Vector3(0.7, 1.3, 0.5), Vector3(0.10, 1.7, 0.10), Vector3(0, 0.85, 0), Color(0.5, 0.45, 0.3))
	# A lamp on a cord: a mesh named `swing_...`, its origin where it hangs. The kit swings it.
	var lamp := MeshInstance3D.new()
	lamp.name = "swing_lamp"
	var cord := ArrayMesh.new()
	var rod := BoxMesh.new()
	rod.size = Vector3(0.12, 0.9, 0.12)
	var st := SurfaceTool.new()
	st.append_from(rod, 0, Transform3D(Basis.IDENTITY, Vector3(0, -0.45, 0)))
	st.commit(cord)
	lamp.mesh = cord
	lamp.position = Vector3(0.0, -0.4, -0.7)
	c.add_child(lamp)
	for s: float in [-1.0, 1.0]:
		var side := "l" if s < 0.0 else "r"
		var up := _piece(StringName("arm_" + side), kg * 0.05, c, Vector3(1.45 * s, 0.95, 0), Vector3(0.6, 1.4, 0.7), Vector3(0, -0.55, 0), Color(0.45, 0.47, 0.52))
		_piece(StringName("fist_" + side), kg * 0.06, up, Vector3(0, -1.2, 0), Vector3(0.75, 1.4, 0.8), Vector3(0, -0.6, -0.1), Color(0.85, 0.45, 0.15))
		var thigh := _piece(StringName("thigh_" + side), kg * 0.05, c, Vector3(0.75 * s, -0.35, 0), Vector3(0.6, 1.5, 0.75), Vector3(0, -0.7, 0), Color(0.40, 0.42, 0.46))
		var shin := _piece(StringName("shin_" + side), kg * 0.05, thigh, Vector3(0, -1.55, 0), Vector3(0.5, 1.5, 0.6), Vector3(0, -0.75, 0), Color(0.55, 0.57, 0.6))
		_piece(StringName("foot_" + side), kg * 0.03, shin, Vector3(0, -1.55, 0), Vector3(0.9, 0.35, 1.5), Vector3(0, -0.17, -0.25), Color(0.3, 0.31, 0.34))


func _piece(id: StringName, mass: float, on: RobotPart, at: Vector3, box: Vector3, mid: Vector3, color: Color) -> RobotPart:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.4
	mat.roughness = 0.5
	b.material = mat
	m.mesh = b
	m.position = mid
	var s := BoxShape3D.new()
	s.size = box
	return add_part(id, mass, on, Transform3D(Basis.IDENTITY, at), m, [[s, Transform3D(Basis.IDENTITY, mid)]])


func _ready_robot() -> void:
	gait = Gait.new(self)
	gait.add(&"thigh_l", &"shin_l", &"foot_l", Vector3(-0.85, 0, 0), 0, Vector3.FORWARD, 0.34)
	gait.add(&"thigh_r", &"shin_r", &"foot_r", Vector3(0.85, 0, 0), 1, Vector3.FORWARD, 0.34)
	gait.stepped.connect(func(_f: Gait.Foot, at: Vector3, power: float) -> void:
		steps += 1
		Fx.play(&"robot_step", at, power))


func _move(dt: float) -> void:
	if flung or is_hauled:
		core.gravity_scale = 1.0
		return
	core.gravity_scale = 0.0
	var want := (walk if can_act() else Vector3.ZERO) + Vector3.UP * clampf((gait.height() + tall - core.global_position.y) * 8.0, -9.0, 5.0)
	core.linear_velocity += (want - core.linear_velocity).limit_length(14.0 * dt)
	core.angular_velocity *= exp(-6.0 * dt)
	core.angular_velocity += core.global_basis.y.cross(Vector3.UP) * 30.0 * dt
	if can_act() and face.is_finite():
		var l := core.global_transform.affine_inverse() * face
		core.angular_velocity.y += clampf(-atan2(l.x, -l.z) * 2.0, -1.0, 1.0) * 6.0 * dt


func _pose(dt: float) -> void:
	gait.walk(dt)
