extends CharacterBody3D
## A stand-in player for tests: stands still, takes hits, can be moved by a test. The same names
## as the real exo (docs/INTERFACES.md), so a robot or a gadget can be tried without it.

signal hurt(hit: Hit)
signal died

var hull := 100.0
var cam: Camera3D
var hand_l := Marker3D.new()
var hand_r := Marker3D.new()
var palm_l := Marker3D.new()
var busy_l: StringName = &""
var input_on := true
var hits: Array[Hit] = []

func _enter_tree() -> void:
	add_to_group(&"player")
	Game.exo = self

func _init() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.PLAYER_MASK
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.55
	s.height = 2.4
	c.shape = s
	c.position.y = 1.2
	add_child(c)
	cam = Camera3D.new()
	cam.position.y = 2.15
	cam.fov = 70.0
	cam.far = 900.0
	add_child(cam)
	cam.add_child(hand_l)
	cam.add_child(hand_r)
	cam.add_child(palm_l)
	hand_l.position = Vector3(-0.4, -0.35, -0.7)
	hand_r.position = Vector3(0.4, -0.35, -0.7)
	palm_l.position = Vector3(-0.35, -0.3, -0.8)

func aim(far := 90.0, mask := Layers.AIM) -> Dictionary:
	var a := cam.global_position
	var r := Phys.ray(self, a, a - cam.global_basis.z * far, mask, [get_rid()])
	if r:
		r.distance = a.distance_to(r.position)
	return r

func add_impulse(j: Vector3) -> void:
	velocity += j / 450.0

func kick(dv: Vector3) -> void:
	velocity += dv

func take_hit(hit: Hit) -> float:
	hits.append(hit)
	hull -= hit.amount
	velocity += hit.dir * hit.push / 450.0
	hurt.emit(hit)
	if hull <= 0.0:
		died.emit()
	return hit.amount

func shake(_amount: float, _from := Vector3.INF) -> void:
	pass

func claim_l(who: StringName) -> bool:
	if busy_l == &"" or busy_l == who:
		busy_l = who
		return true
	return false

func free_l(who: StringName) -> void:
	if busy_l == who:
		busy_l = &""

func pose_l(_pose: StringName) -> void:
	pass

func hud_state() -> Dictionary:
	return {"hull": hull / 100.0, "speed": velocity.length(), "thrust": 2.0, "thrust_max": 2, "jumps": 2}

func _physics_process(dt: float) -> void:
	if not is_on_floor():
		velocity.y -= 12.0 * dt
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * dt)
	move_and_slide()
