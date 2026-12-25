extends RigidBody3D
## A robot for the gadget tests: walks where it is told, can be tripped, swung and hurt.

signal died(hit: Hit)

var hud_name := "Dummy"
var hull := 300.0
var dead := false
var walk := Vector3.ZERO
var hits: Array[Hit] = []
var trips: Array = []
var shaken := 0.0
var limp := false
var lines := 0


func _init() -> void:
	mass = 3000.0
	collision_layer = Layers.ROBOTS
	collision_mask = Layers.ROBOT_MASK
	add_to_group(&"robots")
	set_meta(&"surface", &"robot")
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.2, 3.4, 1.6)
	c.shape = b
	c.position.y = 1.7
	add_child(c)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 1.0, 0)
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = b.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.1, 0.12)
	mat.metallic = 0.5
	mat.roughness = 0.45
	bm.material = mat
	m.mesh = bm
	m.position.y = 1.7
	add_child(m)
	var eye := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(1.3, 0.22, 0.1)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.16, 0.06)
	glow.emission_energy_multiplier = 5.0
	em.material = glow
	eye.mesh = em
	eye.position = Vector3(0.0, 2.8, -0.83)
	add_child(eye)


func hull01() -> float:
	return hull / 300.0


func hauled(on: bool) -> void:
	limp = on
	axis_lock_angular_x = false
	axis_lock_angular_z = false


func tethered(n: int) -> void:
	lines = n


func trip(at: Vector3, dir: Vector3, power: float) -> void:
	trips.append([at, dir, power])
	axis_lock_angular_x = false
	axis_lock_angular_z = false
	apply_impulse(dir * mass * 2.5 * power, Vector3.UP * 3.0)


func shake(_at: Vector3, power: float, delta: float) -> void:
	shaken += power * delta


func take_hit(h: Hit) -> float:
	hits.append(h)
	hull -= h.amount
	Phys.push(self, h.dir * h.push, h.at)
	if hull <= 0.0 and not dead:
		dead = true
		h.broke = true
		died.emit(h)
	return h.amount


func _physics_process(_delta: float) -> void:
	if limp or dead or walk == Vector3.ZERO:
		return
	var dv := walk - linear_velocity
	dv.y = 0.0
	apply_central_force((dv * 6.0).limit_length(16.0) * mass)
