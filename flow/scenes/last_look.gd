class_name LastLook
extends Node
## The view from outside at the end: from behind the suit's shoulder up over the block, slower and
## slower, without ever standing still. Stays until the block is built again.

const FOV := 58.0
const SLOWS := 3.0             ## seconds in which it has gone two thirds of the way
## Behind the suit, in its own axes (it looks along -Z, x is to the side the camera takes).
const NEAR := Vector3(0.95, 2.40, 3.1)
const OVER := Vector3(2.6, 3.4, 12.0)
const HIGH := Vector3(6.5, 23.0, 27.0)
## The card with the numbers is written on a wall that is broken open on its right (ui/menu/wall.gd): the
## view turns this far to the left (radians), so that what there is to see stands in the hole.
const ASIDE := 0.50
const TURNS := 1.1             ## seconds that takes

var scenes: Scenes
var body: Node3D

var _at := Transform3D.IDENTITY    ## the suit, looking at the wreck
var _path: Array[Vector3] = []
var _to := Vector3.ZERO
var _t := 0.0
var _alone := false
var _card := 0.0               ## seconds since the card came
var _helmet: Node3D

func _init() -> void:
	name = &"LastLook"
	process_mode = Node.PROCESS_MODE_ALWAYS

## Finds the way up that nothing stands in.
func look(exo: Node3D, wreck: Vector3) -> void:
	var feet := exo.global_position
	var under := Phys.ray(exo, feet + Vector3.UP, feet + Vector3.DOWN * 4.0, Layers.WORLD | Layers.LOOSE)
	if under:
		feet.y = under.position.y
	var yaw: float = exo.eye.yaw
	_to = feet - Vector3(sin(yaw), 0, cos(yaw)) * 26.0
	if wreck != Vector3.INF and Vector2(wreck.x - feet.x, wreck.z - feet.z).length() < 90.0:
		_to = wreck
		yaw = atan2(feet.x - wreck.x, feet.z - wreck.z)
	_at = Transform3D(Basis(Vector3.UP, yaw), feet)
	for size: float in [1.0, 0.72, 0.5]:
		for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.25, -1.25]:
			for side: float in [1.0, -1.0]:
				_path.clear()
				for p: Vector3 in [NEAR, OVER, HIGH]:
					var q := Vector3(p.x * side, p.y, p.z) if p == NEAR else Vector3(p.x * side, p.y, p.z) * Vector3(size, size, size)
					_path.append(_at * (Basis(Vector3.UP, turn if p != NEAR else turn * 0.5) * q))
				if _free(exo):
					return

func _free(node: Node3D) -> bool:
	var s := SphereShape3D.new()
	s.radius = 0.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = Layers.WORLD
	var space := node.get_world_3d().direct_space_state
	var was := _at.origin + Vector3.UP * 2.0
	for i in 11:
		var p := _point(i / 10.0)
		q.transform = Transform3D(Basis.IDENTITY, was)
		q.motion = p - was
		var r := space.cast_motion(q)
		if r.is_empty() or r[0] < 1.0:
			return false
		was = p
	return true

func _point(u: float) -> Vector3:
	return _path[0].lerp(_path[1], u).lerp(_path[1].lerp(_path[2], u), u)

func _ready() -> void:
	body = _suit()
	var e := scenes.exo()
	if e and e.get(&"arms") is Node3D:
		e.arms.visible = false
	scenes.take_view(view(0.0), FOV)

## The suit itself. The one from the opening is still there; else a new one.
func _suit() -> Node3D:
	var b: Node3D
	if is_instance_valid(scenes.cradle) and is_instance_valid(scenes.cradle.body):
		b = scenes.cradle.body
		scenes.cradle.pose(0.0)
		b.reparent(self)
	else:
		b = SuitModel.suit()
		add_child(b)
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	b.global_transform = _at
	b.visible = true
	_helmet = b.find_child("helmet", true, false) as Node3D
	return b

func view(t: float) -> Transform3D:
	var u := 1.0 - exp(-t * t / (t + 1.1) / SLOWS)      # it starts from rest, too
	var p := _point(u)
	var sway := Vector3(sin(t * 0.21) * 0.5, sin(t * 0.13) * 0.35, 0) * u
	var ahead := (_to - _at.origin) * Vector3(1, 0, 1)
	var to := (_at.origin + ahead.normalized() * 12.0 + Vector3.UP * 2.6).lerp(_at.origin + ahead * 0.8 + Vector3.UP * 3.0, u)
	return Transform3D(Basis.IDENTITY, p + _at.basis * sway).looking_at(to, Vector3.UP)

func show_at(t: float) -> void:
	_t = t
	scenes.cam.global_transform = view(t).rotated_local(Vector3.UP, ASIDE * smoothstep(0.0, TURNS, _card))
	if _helmet:
		# Its head is still up at the sky, comes down to the wreck, and then looks round a little.
		_helmet.rotation = Vector3(lerpf(0.34, -0.03, smoothstep(0.9, 2.6, t)), 0.16 * sin(maxf(t - 3.0, 0.0) * 0.45), 0)

## The scene is over; the picture goes on.
func go_on(from: float) -> void:
	_alone = true
	show_at(from)

func _process(dt: float) -> void:
	if _alone:
		_card += minf(dt, 0.1)
		show_at(_t + minf(dt, 0.1))
