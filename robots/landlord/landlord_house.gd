class_name LandlordHouse
extends Node3D
## The tenement on the Landlord's back. This is the plain stand-in, a part of its tray: three
## storeys to run through.

const SIZE := Vector3(8.0, 11.2, 9.0)
const STOREY := 3.6

var tray: RobotPart


## Builds it on the tray, before the parts are placed.
func put_on(on: RobotPart) -> void:
	tray = on
	var brick := StandardMaterial3D.new()
	brick.albedo_color = Color(0.42, 0.24, 0.18)
	brick.roughness = 0.9
	var floors := StandardMaterial3D.new()
	floors.albedo_color = Color(0.5, 0.48, 0.44)
	var hx := SIZE.x * 0.5
	var hz := SIZE.z * 0.5
	for i in 4:
		var y := 0.55 + STOREY * i
		if i > 0:
			# A hole in one corner of every floor to climb through.
			var side := 1.0 if i % 2 == 0 else -1.0
			_box(Vector3(SIZE.x - 2.6, 0.3, SIZE.z), Vector3(-1.3 * side, y - 0.15, 0), floors)
			_box(Vector3(2.6, 0.3, SIZE.z - 3.0), Vector3((hx - 1.3) * side, y - 0.15, 1.5 * side), floors)
		if i == 3:
			break
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 0.0, 1.0]:
				_box(Vector3(0.5, STOREY - 0.3, 0.6), Vector3((hx - 0.25) * sx, y + STOREY * 0.5 - 0.15, (hz - 0.3) * sz), brick)
			_box(Vector3(0.3, 1.0, SIZE.z), Vector3((hx - 0.15) * sx, y + 0.5, 0), brick)
		for sz: float in [-1.0, 1.0]:
			for sx: float in [-1.0, 1.0]:
				_box(Vector3(2.4, STOREY - 0.3, 0.3), Vector3((hx - 1.2) * sx, y + STOREY * 0.5 - 0.15, (hz - 0.15) * sz), brick)


func placed() -> void:
	pass


## It hit something hard.
func jolt(_power: float) -> void:
	pass


## Nothing holds it any more.
func let_go(_velocity: Vector3) -> void:
	pass


func _box(size: Vector3, at: Vector3, mat: Material) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	tray.add_child(c)
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	m.mesh = mesh
	m.position = at
	tray.add_child(m)
