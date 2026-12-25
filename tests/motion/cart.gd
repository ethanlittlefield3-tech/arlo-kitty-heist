class_name MotionCart
extends Robot
## A machine of grey boxes on two tracks: a hull, a flap on a hinge, a thin pipe. It stands on
## springs that are only sums here: they carry it where the kit says it holds itself.

var tall := 1.6
var drive := 0.0                   ## m/s² it pulls away with; below 0 it brakes.
var open := 0.0                    ## Radians its flap is open.


func _build() -> void:
	hud_name = "CART"
	max_hull = 600.0
	size = 1.6
	var c := _piece(&"hull", 9000.0, null, Vector3(0, tall, 0), Vector3(2.4, 1.2, 4.4), Vector3.ZERO)
	c.center_of_mass = Vector3(0, -0.2, 0)
	for s: float in [-1.0, 1.0]:
		_piece(&"track_l" if s < 0.0 else &"track_r", 900.0, c, Vector3(1.5 * s, -0.8, 0), Vector3(0.7, 1.2, 4.6), Vector3.ZERO)
	_piece(&"flap", 150.0, c, Vector3(-0.8, 0.6, -0.8), Vector3(0.15, 1.1, 1.8), Vector3(0, 0.55, 0))
	_piece(&"pipe", 40.0, c, Vector3(0.7, 0.6, 1.6), Vector3(0.2, 1.4, 0.2), Vector3(0, 0.7, 0))


func _piece(id: StringName, mass: float, on: RobotPart, at: Vector3, box: Vector3, mid: Vector3) -> RobotPart:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	m.mesh = b
	m.position = mid
	var s := BoxShape3D.new()
	s.size = box
	return add_part(id, mass, on, Transform3D(Basis.IDENTITY, at), m, [[s, Transform3D(Basis.IDENTITY, mid)]])


## With the weight of a machine on tracks.
func weigh() -> VehicleMotion:
	var m := VehicleMotion.new()
	m._take(self)
	motion = m
	m.joint(&"flap").hinge = Vector3.BACK
	return m


func _move(dt: float) -> void:
	core.gravity_scale = 0.0
	var st := (motion as VehicleMotion).stance(dt) if motion is VehicleMotion else Vector3.ZERO
	var v := core.linear_velocity
	core.linear_velocity = Vector3(v.x, (tall + st.y - core.global_position.y) * 20.0, v.z - drive * dt)
	var now := core.global_basis.get_euler()
	core.angular_velocity = Vector3(st.x - now.x, 0.0, st.z - now.z) * 20.0


func _pose(_dt: float) -> void:
	var f := part(&"flap")
	if f:
		f.goal = core.goal * Transform3D(Basis(Vector3.BACK, -open), f.rest.origin)
