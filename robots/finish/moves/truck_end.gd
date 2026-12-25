extends FinishMove
## What the Hive Truck's own ends share: the way round it, and what he has in his fist already goes
## in first.
##
## Places are said in the truck's own space as it stands on the street: X to its right, Y up, Z to
## its tail, zero under its middle.

const STREET := Vector3(0, -1.3, 0)  ## on its chassis
const EATEN := 0.13                  ## seconds from his hand into the truck

var _fed: RigidBody3D                ## what goes in first
var _fed_at := 0.0
var _fed_from := Transform3D.IDENTITY
var _fed_to := Vector3.ZERO          ## where to


static func space(r: Robot) -> Transform3D:
	return Seen.at(r.core) * Transform3D(Basis.IDENTITY, STREET)


## Where he is in its space, or INF when it does not stand on its wheels.
static func he_is_at(r: Robot, who: Exo) -> Vector3:
	return space(r).affine_inverse() * who.eye.eye_now() if r.core.global_basis.y.y > 0.75 else Vector3.INF


func hands() -> RipMoves:
	return exo.moves as RipMoves


func at(x: float, y: float, z: float) -> Callable:
	return func() -> Vector3: return space(robot) * Vector3(x, y, z)


## One leap to `to`, by way of `corner` (on his side of the truck) or over `edge` when he stands on its
## roof. Answers the second he is there.
func leap(to: Vector3, corner: Vector3, edge: Vector3) -> float:
	var from := space(robot).affine_inverse() * exo.eye.eye_now()
	var via := Vector3.INF
	if from.y > 4.0:
		via = edge
	elif absf(from.x) > 2.1:
		# Where his way crosses the line of its flank.
		var k := (absf(from.x) - 2.1) / absf(from.x - to.x)
		if absf(lerpf(from.z, to.z, k)) < absf(corner.z) - 0.4:
			via = corner * Vector3(signf(from.x), 1, 1)
	elif absf(from.z) < absf(corner.z) - 0.4 and signf(from.z) == signf(corner.z):
		via = corner * Vector3(signf(from.x + 0.01), 1, 1)
	var far := from.distance_to(to) if via == Vector3.INF else from.distance_to(via) + via.distance_to(to)
	var there := clampf(far / 21.0, 0.13, 0.4)
	key(&"eye", 0.0, exo.eye.eye_now())
	if via != Vector3.INF:
		key(&"eye", there * from.distance_to(via) / far, at(via.x, via.y, via.z))
	return there


## What he has in his fist flies in there and is gone; the hand is free for the rest.
func throw_in(to: Vector3) -> void:
	var h := hands().held
	if h == null or not is_instance_valid(h.body):
		return
	_fed = h.body
	_fed_at = t
	_fed_to = to
	hands().held = null
	h.let_go(Vector3.ZERO, Vector3.ZERO)
	_fed.freeze = true
	_fed.collision_layer = 0
	_fed.collision_mask = 0
	_fed_from = space(robot).affine_inverse() * _fed.global_transform
	exo.arms.lead_l(Transform3D.IDENTITY, 0.0, 0.0, true)
	exo.pose_l(&"throw")
	Fx.play(&"magnet_throw", _fed.global_position, 1.0, space(robot) * to - _fed.global_position)


func _bend(_dt: float) -> void:
	if not is_instance_valid(_fed):
		return
	var k := clampf((t - _fed_at) / EATEN, 0.0, 1.0)
	var turn := Basis(Vector3(1, 0.4, 0).normalized(), 4.0 * k)
	_fed.global_transform = space(robot) * Transform3D(turn * _fed_from.basis, _fed_from.origin.lerp(_fed_to, k))
	if k >= 1.0:
		_eaten()


## It is in there.
func _eaten() -> void:
	var where := space(robot) * _fed_to
	Fx.hit(where, exo.eye.eye_now() - where, 1.8, &"metal")
	Game.hitstop(0.03)
	_fed.queue_free()
	_fed = null


func stop() -> void:
	super()
	if is_instance_valid(_fed):
		_fed.queue_free()
		_fed = null
