class_name TestBrute
extends Robot
## A robot of grey boxes for the tests and pictures of tearing and finishing: a chest, a head, two
## arms of two pieces, two legs, and a glowing heart in its back. It looks at -Z like every robot,
## stands where it was put and turns to nobody.

var stands := true
## With a shield in front of it, plates that stand out round its heart, and bent arms.
var armed := false
var elbow := 0.0                   ## radians its arms are bent forward
var sag := 0.0                     ## and its shield, when it can hold it no longer
var _at := Vector3.ZERO

func _init() -> void:
	super()
	hud_name = "BRUTE"
	max_hull = 300.0

func _build() -> void:
	var c := _piece(&"core", 1800.0, null, Vector3(0, 2.2, 0), Vector3(1.5, 1.3, 1.0), Vector3.ZERO, Color(0.16, 0.17, 0.2))
	var head := _piece(&"head", 160.0, c, Vector3(0, 0.95, -0.1), Vector3(0.5, 0.45, 0.5), Vector3.ZERO, Color(0.2, 0.21, 0.25))
	head.weak = true
	for s: float in [-1.0, 1.0]:
		var side := "l" if s < 0.0 else "r"
		var up := _piece(StringName("arm_" + side), 260.0, c, Vector3(1.0 * s, 0.45, 0), Vector3(0.4, 1.0, 0.45), Vector3(0, -0.4, 0), Color(0.24, 0.25, 0.3))
		_piece(StringName("fist_" + side), 220.0, up, Vector3(0, -0.95, 0), Vector3(0.45, 0.9, 0.5), Vector3(0, -0.4, 0), Color(0.3, 0.3, 0.36))
		var leg := _piece(StringName("leg_" + side), 300.0, c, Vector3(0.45 * s, -0.7, 0), Vector3(0.45, 1.4, 0.55), Vector3(0, -0.7, 0), Color(0.14, 0.15, 0.17))
		leg.set_meta(&"rip", &"never")
	var spine := _piece(&"heart", 60.0, c, Vector3(0, 0.1, 0.6), Vector3(0.5, 0.6, 0.3), Vector3.ZERO, Color(0.3, 0.9, 1.0))
	spine.weak = true
	if armed:
		elbow = 1.3
		var shield := _piece(&"shield", 700.0, c, Vector3(0, -0.4, -1.9), Vector3(3.0, 3.6, 0.4), Vector3.ZERO, Color(0.35, 0.36, 0.4))
		shield.set_meta(&"rip", &"never")
		var ridge := CollisionShape3D.new()
		ridge.shape = BoxShape3D.new()
		(ridge.shape as BoxShape3D).size = Vector3(0.6, 3.4, 0.8)
		ridge.position.z = -0.6
		shield.add_child(ridge)
		for s: float in [-1.0, 1.0]:
			if s > 0.0:
				_piece(&"mortar", 80.0, c, Vector3(0, 1.0, 0.75), Vector3(0.6, 0.7, 0.9), Vector3.ZERO, Color(0.22, 0.23, 0.26))
			_piece(StringName("lid_l" if s < 0.0 else "lid_r"), 60.0, c, Vector3(0.6 * s, 0.1, 1.2), Vector3(0.14, 1.1, 1.5), Vector3.ZERO, Color(0.3, 0.31, 0.34))

func _pose(_dt: float) -> void:
	var shield := part(&"shield")
	if shield != null and not shield.loose:
		shield.goal = core.goal * shield.rest * Transform3D(Basis(Vector3.LEFT, sag), Vector3.ZERO)
	for side: StringName in [&"l", &"r"]:
		var up := part(StringName("arm_" + side))
		var fist := part(StringName("fist_" + side))
		if elbow > 0.0 and up != null and fist != null and not up.loose and not fist.loose:
			fist.goal = up.goal * Transform3D(Basis(Vector3.RIGHT, elbow), fist.rest.origin)

func _piece(id: StringName, kg: float, on: RobotPart, at: Vector3, box: Vector3, mid: Vector3, color: Color) -> RobotPart:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.5
	b.material = mat
	m.mesh = b
	m.position = mid
	var s := BoxShape3D.new()
	s.size = box
	var p := add_part(id, kg, on, Transform3D(Basis.IDENTITY, at), m, [[s, Transform3D(Basis.IDENTITY, mid)]])
	return p

func _ready_robot() -> void:
	_at = core.global_position

func _move(dt: float) -> void:
	if not stands or flung:
		core.gravity_scale = 1.0
		return
	var want := (_at - core.global_position) * 6.0
	core.linear_velocity += (want - core.linear_velocity).limit_length(40.0 * dt)
	core.angular_velocity *= 0.85
	var up := core.global_basis.y.cross(Vector3.UP)
	core.angular_velocity += up * 8.0 * dt
