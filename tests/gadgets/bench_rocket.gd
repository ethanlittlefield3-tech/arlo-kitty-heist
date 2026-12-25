extends RigidBody3D
## A rocket for the gadget tests: flies straight, can be caught and thrown back.

var fly := Vector3.ZERO
var by: Node
var blown := false
var in_hand := false


func _init() -> void:
	mass = 40.0
	gravity_scale = 0.0
	collision_layer = Layers.SHOTS
	collision_mask = Layers.SHOT_MASK
	contact_monitor = true
	max_contacts_reported = 2
	add_to_group(&"catchable")
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.12
	s.height = 0.8
	c.shape = s
	c.rotation.x = PI * 0.5
	add_child(c)
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.12
	cm.height = 0.8
	m.mesh = cm
	m.rotation.x = PI * 0.5
	add_child(m)
	body_entered.connect(_on_hit)


func caught(who: Node) -> void:
	by = who
	in_hand = true


func thrown(who: Node, v: Vector3) -> void:
	by = who
	in_hand = false
	fly = v
	linear_velocity = v


func _physics_process(_delta: float) -> void:
	if not in_hand:
		linear_velocity = fly


func _on_hit(what: Node) -> void:
	if in_hand or blown:
		return
	blown = true
	Hit.deal(what, Hit.make(Hit.BLAST, 80.0, global_position, fly, by, self, 2000.0))
	queue_free()
