class_name TestRipCar
extends RigidBody3D
## A box with two doors that come off by the calls a real car answers: rip_spots and rip_off.

var doors := {&"door_l": -1.0, &"door_r": 1.0}

func _init() -> void:
	mass = 1400.0
	collision_layer = Layers.LOOSE
	collision_mask = Layers.LOOSE_MASK
	add_to_group(&"loose")
	add_to_group(&"car")
	_box(self, Vector3(1.8, 1.0, 4.4), Color(0.7, 0.2, 0.1))

static func _box(b: Node3D, size: Vector3, color: Color) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var g := BoxMesh.new()
	g.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	g.material = mat
	m.mesh = g
	b.add_child(m)

func rip_spots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in doors:
		out.append({id = id, at = Vector3(0.95 * doors[id], 0.1, 0.4), out = Vector3(doors[id], 0, 0), kg = 90.0})
	return out

func rip_off(id: StringName, _by: Node3D) -> RigidBody3D:
	if not doors.has(id):
		return null
	var side: float = doors[id]
	doors.erase(id)
	var d := RigidBody3D.new()
	d.mass = 90.0
	_box(d, Vector3(0.09, 0.7, 1.1), Color(0.8, 0.3, 0.2))
	Game.home().add_child(d)
	d.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.95 * side, 0.1, -0.1))
	d.set_meta(&"rip_way", &"cardoor")
	Wreck.adopt(d, &"metal")
	return d
