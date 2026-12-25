extends RigidBody3D
## A grey stand-in robot: walks at the player, can be hurt, thrown and tethered. For tests, and
## for a robot whose scene is not merged yet.

signal died(hit: Hit)
signal hurt_taken(hit: Hit)

var hud_name := "Stand-in"
var max_hull := 150.0
var hull := 150.0
var dead := false
var target: Node3D
var alert := true

func _init() -> void:
	mass = 2500.0
	collision_layer = Layers.ROBOTS
	collision_mask = Layers.ROBOT_MASK
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.4, 3.6, 2.4)
	c.shape = s
	c.position.y = 1.8
	add_child(c)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.14, 0.17)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.1)
	mat.emission_energy_multiplier = 0.3
	b.material = mat
	m.mesh = b
	m.position.y = 1.8
	add_child(m)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.9, 0)
	add_to_group(&"robots")
	set_meta(&"surface", &"robot")

func set_target(t: Node3D) -> void:
	target = t

func hull01() -> float:
	return hull / max_hull

func weak_points() -> Array[Vector3]:
	return [global_position + Vector3.UP * 3.4] as Array[Vector3]

func take_hit(hit: Hit) -> float:
	if dead:
		return 0.0
	hull -= hit.amount
	Phys.push(self, hit.dir * hit.push, hit.at)
	hurt_taken.emit(hit)
	if hull <= 0.0:
		dead = true
		died.emit(hit)
		get_tree().create_timer(6.0).timeout.connect(queue_free)
	return hit.amount

func _physics_process(_dt: float) -> void:
	if dead or not is_instance_valid(target):
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() > 5.0 and linear_velocity.length() < 5.0 and global_basis.y.y > 0.8:
		apply_central_force(to.normalized() * mass * 9.0)
