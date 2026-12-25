class_name RipSpot
extends RefCounted
## One thing that comes off when a hand pulls at it: where the hand takes hold, which way it comes
## out, how it is drawn out bolt by bolt, and how it comes off. This one is for the parts of
## robots; a car brings its own kind (car_rip.gd).

## How far from the eye a part may be for the left hand, in metres. The suit takes the last step.
const REACH := 4.6
## So far under the eye he takes hold of something tall.
const CHEST := 0.35
## Heavier than this the arms cannot tear off.
const TOO_HEAVY := 1000.0
## A robot this light is no matter of parts: the hand takes it whole.
const SMALL := 330.0

var on: Node3D                     ## what the hand holds on to: a robot's part, a car
var at := Vector3.ZERO             ## where, in its own space
var out := Vector3.FORWARD         ## the way it comes out, in its own space
var title := "Arm"                 ## for the mark on screen
var way: StringName = &"torn"      ## for the list of ways to win (flow/ways.gd)
var while_guarding := false        ## also comes with the guard already held
var draw_most := 0.34              ## metres it is drawn out before it lets go

var _rest := Transform3D.IDENTITY
var _far := 0.0
var _twist := 0.0
var _palm := Transform3D.IDENTITY  ## how the hand lies on it, in its own space


## What a hand at `eye` could tear off this robot part, or null.
static func of_part(part: RobotPart, eye: Vector3) -> RipSpot:
	if not can_come_off(part):
		return null
	var s := RipSpot.new()
	s.on = part
	s.while_guarding = true
	s.way = &"arm"
	s.title = String(part.id).get_slice("_", 0).capitalize()
	var mark := part.get_node_or_null(^"grip") as Node3D
	if mark:
		s.at = mark.position
		s.out = -mark.basis.z.normalized()
	else:
		s._feel_for_a_grip(part, eye)
	s._rest = part.rest
	return s


## The rule: a sound robot keeps its parts. One that reels, one that is nearly done for and a part
## that is half broken do not. Meta `rip` on a part says &"always" or &"never".
static func can_come_off(part: RobotPart) -> bool:
	if part.loose or part.robot == null or part.robot.dead or part == part.robot.core:
		return false
	var says: StringName = part.get_meta(&"rip", &"")
	if says == &"never" or (says == &"" and not part.breaks) or part.hold != RobotPart.Hold.SERVO:
		return false
	if under(part).reduce(func(kg: float, p: RobotPart) -> float: return kg + p.mass, part.mass) > TOO_HEAVY:
		return false
	return says == &"always" or part.robot.stun_left > 0.0 or part.hp <= part.max_hp * 0.5 or part.robot.hull01() < 0.34


## Everything that hangs on a part, from the nearest to the farthest.
static func under(part: RobotPart) -> Array[RobotPart]:
	var out_: Array[RobotPart] = []
	for q in part.robot.parts:
		if q.holder == part or q.holder in out_:
			out_.append(q)
	return out_


## Its near side, where the eye meets it, and out of its socket towards whoever pulls.
func _feel_for_a_grip(part: RobotPart, eye: Vector3) -> void:
	var mid := part.global_transform * part.center_of_mass
	var hit := Phys.ray(part, eye, mid, Layers.ROBOTS)
	var p: Vector3 = hit.position if not hit.is_empty() and hit.collider == part else mid.move_toward(eye, 0.25)
	at = part.global_transform.affine_inverse() * p
	var from := part.holder.global_transform * part.holder.center_of_mass if part.holder else mid
	var away := (mid - from).normalized() * 0.7 + (eye - p).normalized() * 0.8
	out = (part.global_basis.inverse() * away).normalized()


## Where the hand will lie, for an eye at `eye`. Asked once, as it sets out. A limb is taken by its
## free half, thumb towards the joint: so the rest of it stands up out of the fist when it is off.
func lay_hand(eye: Vector3) -> void:
	var part := on as RobotPart
	var h := HeldPiece.half_of(part)
	var com := part.center_of_mass
	var long := h.max_axis_index()
	var next := maxf(h[(long + 1) % 3], h[(long + 2) % 3])
	if h[long] < next * 1.35:
		_palm = _flat_hand(part.global_transform, eye)
		return
	var free := signf(com[long])
	if absf(com[long]) < h[long] * 0.1:
		var away := part.global_transform * com - (part.holder.global_transform * part.holder.center_of_mass if part.holder else eye)
		free = 1.0 if (part.global_basis.inverse() * away)[long] >= 0.0 else -1.0
	var axis := Vector3.ZERO
	axis[long] = free
	var middle := com + axis * clampf((at - com)[long] * free, h[long] * 0.05, h[long] * 0.55)
	var stands := (part.global_basis * axis).y
	if h[long] > HeldPiece.RAM_LONG and absf(stands) > 0.6:
		# Something that stands higher than he does is taken at the height of his chest.
		var up := (eye.y - CHEST - (part.global_transform * com).y) / stands
		middle = com + axis * clampf(up, -h[long] * 0.9, h[long] * 0.9)
	var p := part.global_transform * middle
	var t := Seen.grip(p, part.global_basis * -axis, eye - p)
	# An arm does not turn any way: the back of the hand is to the left or up.
	var left := Vector3.UP.cross(eye - p).normalized() * -1.0
	if t.basis.y.dot(left + Vector3.UP * 0.7) < -0.3:
		t = Seen.grip(p, part.global_basis * axis, eye - p)
	var back := part.global_basis.inverse() * t.basis.y
	t.origin += t.basis.y * (back.abs().dot(h)) * 0.9
	_palm = part.global_transform.affine_inverse() * t
	at = _palm.origin


## Fingers straight into it, at the grip.
func _flat_hand(xf: Transform3D, _eye: Vector3) -> Transform3D:
	var way_out := (xf.basis * out).normalized()
	return xf.affine_inverse() * Seen.grip(xf * at, Vector3.UP if absf(way_out.y) < 0.95 else xf.basis.x, way_out)


## The hand on it, in the world.
func palm() -> Transform3D:
	return Seen.at(on) * _palm


## And how it lies on the piece that came off, in that piece's space.
func palm_on_piece() -> Transform3D:
	return _palm


func alive() -> bool:
	return is_instance_valid(on) and on.is_inside_tree() and can_come_off(on as RobotPart)


func grip() -> Vector3:
	return on.global_transform * at


func pull_way() -> Vector3:
	return (on.global_basis * out).normalized()


func velocity() -> Vector3:
	return (on as RobotPart).robot.velocity()


## What flies this fast is for the palm, not for the hand that tears.
func too_fast() -> bool:
	return velocity().length() > 16.0


## A hand has closed on it: it cannot get away now.
func grab() -> void:
	(on as RobotPart).robot.stun(0.75)


## How far it has come out, 0 to 1, and how far it is twisted, in radians.
func draw_out(far: float, twist: float) -> void:
	_far = far
	_twist = twist
	var part := on as RobotPart
	var gap := Transform3D(Basis(out, twist), out * far * draw_most)
	part.rest = _rest * gap


## Let go before it came off: it slips back into its place.
func let_go() -> void:
	if is_instance_valid(on):
		(on as RobotPart).rest = _rest


## Off, and the robot feels it. Answers the loose piece.
func come_off(by: Node3D) -> RigidBody3D:
	var part := on as RobotPart
	var robot := part.robot
	var socket := part.holder
	var h := Hit.make(Hit.TEAR, 40.0, grip(), pull_way(), by, part, 900.0, 0.9)
	take_out()
	if not robot.dead and is_instance_valid(socket) and not socket.loose:
		socket.take_hit(h)
	return part


## Off. What hung on it stays on it, so an arm is a whole arm.
func take_out() -> RigidBody3D:
	var part := on as RobotPart
	var limbs := under(part)
	var places: Array[Transform3D] = []
	for q in limbs:
		places.append(part.global_transform.affine_inverse() * q.global_transform)
	part.rest = _rest
	part.break_off()
	for i in limbs.size():
		_weld(part, limbs[i], places[i])
	# It must not go when the robot is cleaned up.
	part.reparent(Game.home())
	Wreck.adopt(part, &"robot")
	return part


## Makes `limb` one piece with `part`. The robot may still ask for the limb by its name, so its
## empty body stays with the robot, out of the world.
func _weld(part: RobotPart, limb: RobotPart, place: Transform3D) -> void:
	for c in limb.get_children():
		var n := c as Node3D
		if n == null:
			continue
		var t := place * n.transform
		n.reparent(part, false)
		n.transform = t
	var kg := part.mass + limb.mass
	part.center_of_mass = (part.center_of_mass * part.mass + place * limb.center_of_mass * limb.mass) / kg
	part.mass = kg
	limb.remove_from_group(&"loose")
	limb.collision_layer = 0
	limb.collision_mask = 0
	limb.freeze = true
	limb.visible = false
