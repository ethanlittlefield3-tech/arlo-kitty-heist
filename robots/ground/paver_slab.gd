class_name PaverSlab
extends AnimatableBody3D
## One slab on its way up out of the street. It throws up what stands there, and turns into an
## ordinary wall once it is up.

const TIME := 0.17
const POINTS := 16.0

var walls: PaverWalls
var wait := 0.0
## False: it drops back into the street after a moment.
var stays := true
## Its foot on the street when it is up.
var foot := Transform3D.IDENTITY
## Who was thrown up already by a slab of the same wave: nobody goes up twice.
var been: Array[Node] = []
## How far it comes out, 1 is all of it. One that does not stay is a ripple in the street.
var tall := 1.0

var _t := -1.0
var _look := 0


func _ready() -> void:
	top_level = true
	sync_to_physics = false
	collision_layer = 0
	collision_mask = 0
	set_meta(&"surface", &"concrete")
	_look = randi() % PaverWalls.LOOKS
	var m := MeshInstance3D.new()
	m.mesh = CityKit.piece(PaverWalls.piece(_look)).mesh
	m.set_instance_shader_parameter(&"own_space", 1.0)
	add_child(m)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(PaverWalls.LONG, PaverWalls.HIGH, PaverWalls.THICK)
	c.shape = s
	c.position.y = PaverWalls.HIGH * 0.5
	add_child(c)
	visible = false
	global_transform = foot.translated(Vector3.DOWN * (PaverWalls.HIGH + 0.5))
	reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	wait -= dt
	if wait > 0.0:
		return
	if _t < 0.0:
		_t = 0.0
		visible = true
		collision_layer = Layers.WORLD
		Fx.play(&"paver_wall_up", foot.origin, 1.0, Vector3.UP)
		Fx.hit(foot.origin + Vector3.UP * 0.1, Vector3.UP, 1.8, &"asphalt")
		_throw_up()
	_t += dt / TIME
	var k := clampf(_t, 0.0, 1.0)
	k = (1.0 - (1.0 - k) * (1.0 - k)) * (1.0 if stays else tall)
	if not stays and _t > 1.6:
		# A ripple: back into the street.
		k = tall * (1.0 - smoothstep(1.6, 4.4, _t))
	global_transform = foot.translated(Vector3.DOWN * PaverWalls.HIGH * (1.0 - k))
	if stays and _t >= 1.0:
		if is_instance_valid(walls):
			walls.place(foot, _look)
		queue_free()
	elif _t > 4.4:
		queue_free()


## Whatever stands there goes up with it.
func _throw_up() -> void:
	var s := BoxShape3D.new()
	s.size = Vector3(PaverWalls.LONG + 0.4, 2.4, PaverWalls.THICK + 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = foot.translated(Vector3.UP * 1.3)
	q.collision_mask = Layers.PLAYER | Layers.LOOSE | Layers.ROBOTS
	var maker: Node3D = walls.maker if is_instance_valid(walls) and is_instance_valid(walls.maker) else null
	for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b := r.collider as Node3D
		var who := Phys.owner_of(b)
		if b == null or been.has(who) or (maker and Phys.robot_of(b) == maker):
			continue
		been.append(who)
		# The slab comes up faster than anything can get out of its way: the push below throws a loose
		# thing, the slab goes through it.
		if b is RigidBody3D and Phys.robot_of(b) == null:
			add_collision_exception_with(b)
		# Off to the side it already leans to.
		var side := foot.basis.z * signf((b.global_position - foot.origin).dot(foot.basis.z) + 0.001)
		var at := b.global_position
		at.y = foot.origin.y + 0.4
		if b.is_in_group(&"player"):
			if maker is Vehicle:
				(maker as Vehicle).strike(b, POINTS, at, Vector3.UP + side * 0.35, 450.0 * 11.5, self)
		elif Phys.robot_of(b):
			var kg := Phys.mass(b)
			var h := Hit.make(Hit.SLAM, 45.0, at, Vector3.UP + side * 0.3, maker, self, minf(kg * 8.0, 30000.0), 0.8)
			Hit.deal(b, h)
		elif Phys.movable(b):
			GadgetKit.shove(b as RigidBody3D, (Vector3.UP + side * 0.3) * minf(9.0, 14000.0 / maxf(Phys.mass(b), 1.0)))
