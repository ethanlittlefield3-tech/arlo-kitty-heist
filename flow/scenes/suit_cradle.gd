class_name SuitCradle
extends Node3D
## The frame on the garage roof that holds the exo by four clamps, and the exo itself as seen from
## outside, with a back that opens. From the opening on the frame is a thing like any other: it can
## be hit, hooked and thrown.
##
## The frame's own axes: feet at x 0, z 0, looking along -Z, y 0 on the ground.

const LIFT := 0.54               ## Feet above the ground while the clamps hold: the drop.
const CLAMPS := 4

var body := Node3D.new()         ## the exo from outside
var step: StaticBody3D           ## what the exo stands on until the clamps let go
var ground := 0.0

var _back: Array[Node3D] = []    ## the plates of the back, as they open
var _arms: Array[Node3D] = []    ## the clamps: 0 left hip, 1 right hip, 2 left shoulder, 3 right shoulder
var _loose: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _frame: StaticBody3D

func _init() -> void:
	name = &"SuitCradle"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func place(start: Transform3D, ground_y: float) -> void:
	ground = ground_y
	global_transform = Transform3D(Basis(Vector3.UP, start.basis.get_euler().y), Vector3(start.origin.x, ground_y, start.origin.z))
	_build()
	pose(0.0)

## Puts the exo where the clamps hold it.
func hold(exo: Node3D) -> void:
	if step == null:
		step = StaticBody3D.new()
		step.collision_layer = Layers.WORLD
		step.collision_mask = 0
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.6, 0.3, 1.6)
		s.shape = b
		s.position.y = LIFT - 0.15
		step.add_child(s)
		add_child(step)
	_put(exo, LIFT + 0.01)
	for i in CLAMPS:
		_loose[i] = 0.0
		_clamp_at(i, 0.0)

func let_go() -> void:
	if step:
		step.queue_free()
		step = null

## Everything as after the opening: clamps open, nothing under the feet, only the frame stays.
func done(exo: Node3D, moved: bool) -> void:
	let_go()
	body.visible = false
	for i in CLAMPS:
		_loose[i] = 1.0
		_clamp_at(i, 1.0)
	if moved:
		_put(exo, 0.14)

func _put(exo: Node3D, height: float) -> void:
	var at := global_transform * Vector3(0, height, 0)
	if exo.has_method(&"respawn"):
		var turn := global_basis.get_euler().y - (float(exo.eye.yaw) if exo.get(&"eye") else 0.0)
		exo.call(&"respawn", Transform3D(Basis(Vector3.UP, turn), at))
	else:
		exo.global_transform = Transform3D(global_basis, at)
	exo.reset_physics_interpolation()

## 0: the back is shut, 1: open.
func pose(open: float) -> void:
	for i in _back.size():
		var p := _back[i]
		var k := clampf(open * 1.5 - i * 0.25, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		p.rotation = (p.get_meta(&"turn") as Vector3) * k
		p.position = (p.get_meta(&"home") as Vector3) + (p.get_meta(&"slide") as Vector3) * k

func unclamp(i: int) -> void:
	var t := create_tween()
	t.tween_method(func(k: float) -> void: _clamp_at(i, k), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _clamp_at(i: int, k: float) -> void:
	_loose[i] = k
	var side := -1.0 if i % 2 == 0 else 1.0
	_arms[i].position.x = side * (0.62 + 0.42 * k)
	_arms[i].rotation.y = side * -0.5 * k

# ---------------------------------------------------------------- shapes (stand-ins until the model is in)

func _build() -> void:
	var white := _paint(Color(0.86, 0.84, 0.79), 0.55, 0.1)
	var orange := _paint(Color(0.93, 0.38, 0.08), 0.5, 0.1)
	var dark := _paint(Color(0.10, 0.10, 0.11), 0.5, 0.6)
	var steel := _paint(Color(0.30, 0.31, 0.33), 0.45, 0.7)
	_frame = StaticBody3D.new()
	_frame.collision_layer = Layers.WORLD
	_frame.collision_mask = 0
	add_child(_frame)
	_solid(Vector3(2.7, 0.12, 2.3), Vector3(0, 0.06, 0.1), steel)
	for s: float in [-1.0, 1.0]:
		_solid(Vector3(0.22, 3.2, 0.30), Vector3(s * 1.22, 1.6, 0.25), steel)
		_box(_frame, Vector3(0.05, 3.0, 0.32), Vector3(s * 1.34, 1.6, 0.25), orange)
	_solid(Vector3(2.66, 0.26, 0.34), Vector3(0, 3.25, 0.25), steel)
	for i in CLAMPS:
		var side := -1.0 if i % 2 == 0 else 1.0
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.62, LIFT + (1.02 if i < 2 else 1.72), 0.12)
		_box(arm, Vector3(0.55, 0.12, 0.16), Vector3(side * 0.32, 0, 0), dark)
		_box(arm, Vector3(0.10, 0.30, 0.34), Vector3(0, 0, 0), orange)
		add_child(arm)
		_arms.append(arm)
	# The exo from outside.
	body.position.y = LIFT
	add_child(body)
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(0.26, 0.12, 0.52), Vector3(s * 0.27, 0.06, -0.06), dark)
		_box(body, Vector3(0.28, 0.52, 0.32), Vector3(s * 0.27, 0.40, 0.0), white)
		_box(body, Vector3(0.25, 0.46, 0.28), Vector3(s * 0.25, 0.92, 0.0), dark)
		_box(body, Vector3(0.36, 0.30, 0.44), Vector3(s * 0.66, 1.74, 0.02), white)
		_box(body, Vector3(0.20, 0.46, 0.22), Vector3(s * 0.68, 1.42, 0.0), dark)
		_box(body, Vector3(0.27, 0.27, 0.66), Vector3(s * 0.68, 1.16, -0.26), white if s < 0.0 else orange)
	_box(body, Vector3(0.62, 0.26, 0.40), Vector3(0, 1.16, 0.0), dark)
	_box(body, Vector3(0.98, 0.52, 0.24), Vector3(0, 1.58, -0.24), white)       # chest
	_box(body, Vector3(0.12, 0.52, 0.44), Vector3(-0.42, 1.58, 0.05), white)
	_box(body, Vector3(0.12, 0.52, 0.44), Vector3(0.42, 1.58, 0.05), white)
	_box(body, Vector3(0.70, 0.46, 0.05), Vector3(0, 1.58, -0.10), dark)        # the seat, seen when open
	_box(body, Vector3(0.44, 0.36, 0.36), Vector3(0, 2.10, -0.10), white)       # helmet, open at the back
	_box(body, Vector3(0.34, 0.12, 0.03), Vector3(0, 2.12, -0.29), dark)
	_plate(Vector3(0.40, 0.50, 0.10), Vector3(-0.24, 1.58, 0.28), Vector3(-0.44, 1.58, 0.28), Vector3(0, -1.9, 0), Vector3.ZERO, white)
	_plate(Vector3(0.40, 0.50, 0.10), Vector3(0.24, 1.58, 0.28), Vector3(0.44, 1.58, 0.28), Vector3(0, 1.9, 0), Vector3.ZERO, white)
	_plate(Vector3(0.46, 0.38, 0.12), Vector3(0, 2.10, 0.14), Vector3(0, 2.28, 0.08), Vector3(-1.75, 0, 0), Vector3(0, 0.06, 0), orange)

func _plate(size: Vector3, at: Vector3, hinge: Vector3, turn: Vector3, slide: Vector3, mat: Material) -> void:
	var p := Node3D.new()
	p.position = hinge
	p.set_meta(&"home", hinge)
	p.set_meta(&"turn", turn)
	p.set_meta(&"slide", slide)
	_box(p, size, at - hinge, mat)
	body.add_child(p)
	_back.append(p)

func _solid(size: Vector3, at: Vector3, mat: Material) -> void:
	_box(_frame, size, at, mat)
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	s.shape = b
	s.position = at
	_frame.add_child(s)

func _box(on: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = at
	on.add_child(m)

static func _paint(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m
