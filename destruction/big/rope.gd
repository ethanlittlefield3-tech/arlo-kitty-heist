class_name BigRope
extends Node3D
## A steel cable from a part of one body to a part of another: it only pulls, never pushes. It
## pulls both ends the same (a crane's arm feels what its load does), and snaps when it has to
## carry too much, or when something heavy flies through it.

signal snapped(at: Vector3)

const SOFT := 0.2             ## Share of what it is too long that it takes back each tick.
const THICK := 0.06

var from: BigPart
var from_at := Vector3.ZERO   ## in the part's own space
var to: BigPart
var to_at := Vector3.ZERO
var length := 10.0
var strongest := 300000.0     ## N
var tension := 0.0
var cut := false
var hp := 80.0

## The winch it hangs on. Its brake holds this much (N): a harder pull draws cable out of it, up to
## `longest`. Left alone it winds the load up again to where it hung. INF: the end is fixed.
var brake := INF
var longest := 0.0
var winds := 2.5              ## m/s, up again

var _home := 0.0
var _calm := 0.0
var _sound: Object             # of the winch: loud while its brake slips, low while it winds up
var _groaned := -1000

var _over := 0
var _line: MeshInstance3D
var _end: MeshInstance3D
var _feel: Area3D
var _shape: CapsuleShape3D


static func between(a: BigPart, a_at: Vector3, b: BigPart, b_at: Vector3) -> BigRope:
	var r := BigRope.new()
	r.from = a
	r.from_at = a_at
	r.to = b
	r.to_at = b_at
	return r


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var s := BigShape.new()
	s.paint(BigShape.STEEL, Color(0.16, 0.16, 0.17))
	for x: float in [-0.3, 0.3]:
		s.round_bar(THICK, 1.0, Vector3(x, 0.5, 0), Vector3.UP, 6, 0.0)
	_line = MeshInstance3D.new()
	_line.mesh = s.mesh()
	add_child(_line)
	# Feels what flies through it. It stops nothing and nobody can stand on it.
	_feel = Area3D.new()
	_feel.collision_layer = 0
	_feel.collision_mask = Layers.LOOSE | Layers.SHOTS | Layers.ROBOTS
	_feel.monitorable = false
	var c := CollisionShape3D.new()
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.45
	c.shape = _shape
	_feel.add_child(c)
	add_child(_feel)
	_feel.body_entered.connect(_flown_through)


func a_point() -> Vector3:
	return from.world(from_at)


func b_point() -> Vector3:
	return to.world(to_at)


func _flown_through(n: Node3D) -> void:
	if cut or n == to.body() or n == from.body():
		return
	var v := Phys.velocity_at(n, n.global_position)
	var side := v - v.project(b_point() - a_point())
	hp -= Hit.crush_points(minf(Phys.mass(n), 5000.0), side.length())
	Fx.play(&"metal_snap", n.global_position, 0.4, side.normalized())
	if hp <= 0.0:
		snap(n.global_position)


func _speeds(b: BigBody) -> Array:
	if b.standing or b.freeze:
		return []
	# The node's copy of its speed is a step old.
	return [PhysicsServer3D.body_get_state(b.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY),
		PhysicsServer3D.body_get_state(b.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)]


func _physics_process(dt: float) -> void:
	if cut:
		return
	var a := from.body()
	var b := to.body()
	if a == null or b == null or a == b:
		snap(a_point())
		return
	var pa := a_point()
	var pb := b_point()
	var d := pb - pa
	var l := d.length()
	_shape.height = maxf(l - 5.0, 1.0)
	if l > 0.1:
		_feel.global_transform = Transform3D(_along(d), (pa + pb) * 0.5)
	tension = 0.0
	_calm += dt
	if _home <= 0.0:
		_home = length
	var up := _calm > 3.0 and length > _home
	if up:
		length = maxf(length - winds * dt, _home)
	_run_winch(0.35 if up else 0.0)
	if l < length or l < 0.01:
		return
	var n := d / l
	var va := _speed_at(a, pa)
	var vb := _speed_at(b, pb)
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var ga := Vector3.ZERO if a.standing else Vector3.DOWN * g * dt
	var apart := (vb + Vector3.DOWN * g * dt - va - ga).dot(n) + (l - length) * SOFT / dt
	if apart <= 0.0:
		return
	var give := _give(a, pa, n) + _give(b, pb, n)
	var j := apart / maxf(give, 0.000001)
	tension = j / dt
	if tension > brake and length < longest:
		# More than the brake holds: cable runs out.
		length = minf(l, longest)
		tension = brake
		j = brake * dt
		if not up:
			_calm = 0.0
			_run_winch(1.0)
	if tension > strongest:
		_over += 1
		if _over > 5:
			snap(pa.lerp(pb, 0.3))
			return
		j = strongest * dt
	else:
		_over = 0
	b.sleeping = false
	PhysicsServer3D.body_apply_impulse(b.get_rid(), -n * j, pb - b.global_position)
	a.push(n * j, pa)


func _run_winch(level: float) -> void:
	if level <= 0.0:
		if _calm > 0.2:
			_quiet()
		return
	if _sound == null:
		_sound = Fx.loop(&"haul", _feel)
	_sound.set(&"level", level)
	var now := Engine.get_physics_frames()
	if level >= 1.0 and now - _groaned > 150:
		_groaned = now
		Fx.play(&"metal_groan", a_point(), 2.0, Vector3.DOWN)


func _quiet() -> void:
	if _sound:
		_sound.call(&"stop")
		_sound = null


func _exit_tree() -> void:
	_quiet()


func _speed_at(b: BigBody, at: Vector3) -> Vector3:
	var s := _speeds(b)
	if s.is_empty():
		return b.velocity_at(at)
	return s[0] + (s[1] as Vector3).cross(at - b.global_transform * b.center_of_mass)


## How easily that point of the body gives way along n (1 / kg).
func _give(b: BigBody, at: Vector3, n: Vector3) -> float:
	if b.standing:
		return 1.0 / b.push_as if b.push_as < INF else 0.0
	var r := at - b.global_transform * b.center_of_mass
	var rn := r.cross(n)
	return 1.0 / b.mass + rn.dot(b.get_inverse_inertia_tensor() * rn)


func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


func _process(_dt: float) -> void:
	if cut:
		return
	var a := from.body()
	var b := to.body()
	if a == null or b == null:
		return
	# Drawn where the bodies are drawn, not where the last tick left them.
	var pa := a.get_global_transform_interpolated() * (from.xf * from_at)
	var pb := b.get_global_transform_interpolated() * (to.xf * to_at)
	var d := pb - pa
	var basis_ := _along(d)
	_line.global_transform = Transform3D(basis_.scaled_local(Vector3(1, d.length(), 1)), pa)


## Lets go. A piece of cable whips from what it hung on.
func snap(at := Vector3.INF) -> void:
	if cut:
		return
	cut = true
	tension = 0.0
	_quiet()
	var where := at if at.is_finite() else a_point()
	Fx.play(&"metal_snap", where, 2.0, Vector3.UP)
	_feel.queue_free()
	_line.queue_free()
	_stub()
	snapped.emit(where)


func _stub() -> void:
	var a := from.body()
	if a == null:
		return
	var s := BigShape.new()
	s.paint(BigShape.STEEL, Color(0.16, 0.16, 0.17))
	for x: float in [-0.3, 0.3]:
		s.round_bar(THICK, 6.0 + x * 5.0, Vector3(x, -3.0 - x * 2.5, 0), Vector3.UP, 5, 0.0)
	_end = MeshInstance3D.new()
	_end.mesh = s.mesh()
	_end.position = from.xf * from_at
	a.add_child(_end)
	var t := _end.create_tween()
	t.tween_property(_end, "rotation:z", 0.9, 0.18).set_ease(Tween.EASE_OUT)
	for k in 5:
		t.tween_property(_end, "rotation:z", 0.5 * pow(-0.6, k + 1), 0.7).set_trans(Tween.TRANS_SINE)
