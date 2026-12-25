class_name Bullseye
extends StaticBody3D
## A round sign on a post, to be hit with whatever you throw. It springs up, and when something
## hits it the disc flies off, spinning.

signal struck(at: Vector3)

const R := 1.5
const DEEP := 1.4                   ## metres its box goes back behind the disc: a barrel flies a metre a tick

var tall := 3.0                     ## metres from its foot to the middle of the disc
var up := false

var _turn := Node3D.new()
var _disc: MeshInstance3D
var _t := 0.0

static var _made := {}

## `at` is its foot. It looks towards `to`.
static func make(at: Vector3, high: float, to: Vector3) -> Bullseye:
	var b := Bullseye.new()
	b.tall = high
	var way := (to - at) * Vector3(1, 0, 1)
	b.transform = Transform3D(Basis.looking_at(-way.normalized(), Vector3.UP), at)
	return b

func _init() -> void:
	collision_layer = 0
	collision_mask = 0
	set_meta(&"surface", &"metal")
	add_to_group(&"breakable")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _made.is_empty():
		_build()

func _ready() -> void:
	add_child(_turn)
	_show(_made.foot)
	var post := _show(_made.post)
	post.scale.y = tall
	_disc = _show(_made.disc)
	_disc.position = Vector3(0, tall, 0.12)
	var c := CollisionShape3D.new()
	var b := CylinderShape3D.new()
	b.radius = R + 0.1               # a little kind: what grazes it counts
	b.height = DEEP
	c.shape = b
	c.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, tall, 0.24 - DEEP * 0.5))
	add_child(c)
	_lie(1.0)

func _show(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.set_instance_shader_parameter(&"own_space", 1.0)
	_turn.add_child(mi)
	return mi

func stand() -> void:
	up = true
	_t = 0.0
	_disc.show()
	collision_layer = Layers.WORLD
	Fx.play(&"spike_set", global_position, 0.6, Vector3.UP)

func lie_down() -> void:
	up = false
	_t = 0.0
	collision_layer = 0

func middle() -> Vector3:
	return global_transform * Vector3(0, tall, 0.12)

func _process(dt: float) -> void:
	_t += dt
	if up:
		# up it goes, a little too far, and back
		var x := minf(_t / 0.34, 1.0)
		_lie(1.0 - (1.0 + 2.7 * pow(x - 1.0, 3.0) + 1.7 * pow(x - 1.0, 2.0)))
	elif _t > 0.5:
		_lie(clampf((_t - 0.5) / 0.3, 0.0, 1.0))

## 0 stands, 1 lies on its back.
func _lie(k: float) -> void:
	_turn.rotation.x = -k * PI * 0.49
	_turn.visible = k < 0.98

func take_hit(hit: Hit) -> float:
	if not up or hit.amount < 1.0:
		return 0.0
	hit.broke = true
	var at := _disc.global_transform
	lie_down()
	_disc.hide()
	Fx.play(&"robot_weak_hit", at.origin, 1.6, -hit.dir)
	Fx.play(&"metal_snap", at.origin, 0.8, hit.dir)
	var p := BigPart.make(0, &"", _made.disc, Transform3D.IDENTITY, 70.0, 400.0).box(Vector3(R * 1.7, R * 1.7, 0.16))
	var b := BigBody.make([p] as Array[BigPart], false)
	b.transform = at.orthonormalized()
	Game.home().add_child(b)
	b.reset_physics_interpolation()
	b.let_go(hit.dir * 13.0 + Vector3.UP * 6.0, global_basis.x * randf_range(9, 15) + Vector3.UP * randf_range(-6, 6))
	get_tree().create_timer(7.0, false).timeout.connect(_gone.bind(weakref(b)))
	struck.emit(at.origin)
	return hit.amount

static func _gone(what: WeakRef) -> void:
	var b := what.get_ref() as Node
	if b:
		b.queue_free()

static func _build() -> void:
	var s := BigShape.new()
	for q: Array in [[R, 0.10, GadgetModels.WHITE], [R * 0.76, 0.15, GadgetModels.ORANGE], [R * 0.52, 0.20, GadgetModels.WHITE], [R * 0.28, 0.25, GadgetModels.ORANGE]]:
		s.paint(BigShape.TRIM, q[2]).round_bar(q[0], q[1], Vector3.ZERO, Vector3.BACK, 28)
	_made.disc = s.mesh()
	s = BigShape.new()
	s.paint(BigShape.STEEL, Color(0.36, 0.36, 0.38)).round_bar(0.09, 1.0, Vector3(0, 0.5, 0), Vector3.UP, 8)
	_made.post = s.mesh()
	s = BigShape.new()
	s.paint(BigShape.TRIM, Color(0.06, 0.06, 0.065)).box(Vector3(1.1, 0.14, 1.1), Vector3(0, 0.07, 0))
	_made.foot = s.mesh()
