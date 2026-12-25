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
const BENDS := 0.75                ## radians a flat thing bends open before it lets go
## A robot this light is no matter of parts: the hand takes it whole.
const SMALL := 330.0

var on: Node3D                     ## what the hand holds on to: a robot's part, a car
var at := Vector3.ZERO             ## where, in its own space
var out := Vector3.FORWARD         ## the way it comes out, in its own space
var title := "Arm"                 ## for the mark on screen
var way: StringName = &"torn"      ## for the list of ways to win (flow/ways.gd)
var while_guarding := false        ## also comes with the guard already held
var draw_most := 0.34              ## metres it is drawn out before it lets go

var _palm := Transform3D.IDENTITY  ## how the hand lies on it, in its own space
var _socket: RobotPart             ## what it is torn out of
var _held: Array[RobotPart] = []   ## the part and what hangs on it: in his hand now, no more in the robot's
var _places: Array[Transform3D] = []    ## where they were on the socket as the hand closed
var _straight: Array[Transform3D] = []  ## and where they are on the part when the limb is stretched
var _edge := Vector3.ZERO          ## a plate only: from its middle to the edge in his hand, in its own space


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
	if HeldPiece.kind_of(h) == HeldPiece.Kind.PLATE:
		by_the_edge(part.global_transform, eye)
		return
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


## Something flat is taken by a free edge: the palm on the edge, the fingers round it. Where the
## part's own origin lies, there it hangs. He bends it best by the edge across from there, only not
## by one that is far over his head; else by the nearest.
## `stands`: where it will be as the hand closes.
func by_the_edge(stands: Transform3D, eye: Vector3) -> void:
	var box := HeldPiece.box_round(on as RobotPart)
	var h := box.size * 0.5
	var mid := box.get_center()
	var thin := h.min_axis_index()
	var e := stands.affine_inverse() * eye
	var wrist := HeldPiece.unit(thin, -1.0 if e[thin] < mid[thin] else 1.0)
	var hangs := (mid.abs() - h * 0.6)
	hangs[thin] = -INF
	var hinged := hangs[hangs.max_axis_index()] > 0.0
	var least := INF
	for axis in 3:
		if axis == thin:
			continue
		var along := 3 - axis - thin
		for s: float in [-1.0, 1.0]:
			if -mid[axis] * s > h[axis] * 0.6:
				continue
			var p := mid
			p[axis] += s * h[axis]
			p[along] = clampf(e[along], mid[along] - h[along] * 0.55, mid[along] + h[along] * 0.55)
			var back := HeldPiece.unit(axis, s)
			var thumb := back.cross(wrist)
			var far := p.distance_to(e) + maxf((stands * p).y - eye.y - 0.4, 0.0)
			# A left hand with its thumb down is a hand that nobody has.
			far += maxf(-(stands.basis * thumb).y, 0.0) * 1.2
			if hinged and axis != hangs.max_axis_index():
				far += 0.8
			if far < least:
				least = far
				at = p
				_edge = back * h[axis]
				_palm = Transform3D(Basis(thumb, back, wrist), p)
	var to_him := (e - at).normalized()
	out = (_edge.normalized() * 0.3 + wrist * 0.7 + to_him * 0.5).normalized()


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
	if not is_instance_valid(on) or not on.is_inside_tree():
		return false
	var part := on as RobotPart
	if _held.is_empty():
		return can_come_off(part)
	return not part.loose and part.robot != null and not part.robot.dead and is_instance_valid(_socket) and not _socket.loose


func grip() -> Vector3:
	return on.global_transform * at


func pull_way() -> Vector3:
	return (on.global_basis * out).normalized()


func velocity() -> Vector3:
	return (on as RobotPart).robot.velocity()


## What flies this fast is for the palm, not for the hand that tears.
func too_fast() -> bool:
	return velocity().length() > 16.0


## A hand has closed on it: it cannot get away now. From here on the part is where his hand has it,
## however the robot moves its limbs by itself.
func grab() -> void:
	var part := on as RobotPart
	part.robot.stun(0.75)
	_socket = part.holder
	var back := _socket.global_transform.affine_inverse()
	_held.append(part)
	_held.append_array(under(part))
	_straight = stretched(part, _held)
	for q in _held:
		_places.append(back * q.global_transform)
		q.hold = RobotPart.Hold.FREE


## Where a part and what hangs on it are, in the part's space, when the limb hangs straight down as it
## was built: bent as the robot had it, no hand could hold it.
static func stretched(part: RobotPart, limbs: Array[RobotPart]) -> Array[Transform3D]:
	var at_ := {part: Transform3D.IDENTITY}
	var all: Array[Transform3D] = []
	for q in limbs:
		if q != part:
			at_[q] = (at_[q.holder] as Transform3D) * q.rest
		all.append(at_[q])
	return all


## How far it has come out, 0 to 1, and how far it is twisted, in radians.
func draw_out(far: float, twist: float) -> void:
	if _held.is_empty() or not is_instance_valid(_socket):
		return
	var own := _places[0]
	var gap: Transform3D
	if _edge != Vector3.ZERO:
		# A plate bends open round the edge that he does not have in his hand.
		var hinge := HeldPiece.box_round(on as RobotPart).get_center() - _edge
		var axis := _edge.cross(out).normalized()
		var open := Basis(axis, far * BENDS)
		gap = Transform3D(open, hinge - open * hinge + out * far * draw_most * 0.4)
	else:
		gap = Transform3D(Basis(out, twist), out * far * draw_most)
	var way_out := own * gap * own.affine_inverse()
	for i in _held.size():
		var q := _held[i]
		# It is pulled straight as it comes.
		q.global_transform = _socket.global_transform * way_out * _places[i].interpolate_with(own * _straight[i], far)
		q.linear_velocity = _socket.velocity_at(q.global_transform * q.center_of_mass)
		q.angular_velocity = _socket.angular_velocity


## Let go before it came off: the robot has it back.
func let_go() -> void:
	for q: Variant in _held:
		if is_instance_valid(q) and not (q as RobotPart).loose:
			(q as RobotPart).hold = RobotPart.Hold.SERVO
	_held.clear()
	_places.clear()
	_straight.clear()


## The cables that still hold it as it comes out: from what it is torn out of to the piece.
func tie() -> RipCords:
	return _tie_up(on as RobotPart, _socket)


## Hangs `piece` on `socket` with cables where the two meet: along the edge it bends round if it is
## flat, else in a ring round its joint.
func _tie_up(piece: RigidBody3D, socket: Node3D) -> RipCords:
	var cords := RipCords.new()
	Game.home().add_child(cords)
	var h := HeldPiece.half_of(piece)
	var mid := HeldPiece.box_round(piece).get_center()
	var back := piece.global_transform.affine_inverse()
	var in_it := back * (socket.global_transform * _middle_of(socket))
	var way_out := (back.basis * pull_way()).normalized()
	var places: Array[Vector3] = []
	if HeldPiece.kind_of(h) == HeldPiece.Kind.PLATE:
		var thin := h.min_axis_index()
		var l := back * grip() - mid
		var axis := (thin + 1) % 3
		var along := (thin + 2) % 3
		if absf(l[along]) / h[along] > absf(l[axis]) / h[axis]:
			var other := axis
			axis = along
			along = other
		var side := HeldPiece.unit(thin, signf((in_it - mid)[thin] + 0.0001) * h[thin])
		for k: float in [-0.7, -0.25, 0.2, 0.65]:
			places.append(mid + side - HeldPiece.unit(axis, signf(l[axis]) * h[axis] * 0.45) + HeldPiece.unit(along, h[along] * k))
	else:
		# The joint: its own origin if it hangs away from there, else its side towards the socket.
		var joint := Vector3.ZERO if mid.length() > h.length() * 0.3 else mid + (in_it - mid).normalized() * h.dot((in_it - mid).normalized().abs()) * 0.8
		var x := way_out.cross(Vector3.UP if absf(way_out.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := way_out.cross(x)
		var sizes := [h.x, h.y, h.z]
		sizes.sort()
		var wide := clampf(float(sizes[1]) * 0.6, 0.07, 0.3)
		for i in 4:
			var a := TAU * (i + 0.35) / 4.0
			places.append(joint + (x * cos(a) + y * sin(a)) * wide)
	var fat := clampf(h.length() * 0.9, 0.7, 1.5)
	var body := HeldPiece.box_round(socket as CollisionObject3D)
	for i in places.size():
		var place := places[i]
		var fixed := (socket.global_transform.affine_inverse() * (piece.global_transform * (place - way_out * 0.06))).clamp(body.position, body.end)
		var hose := i % 2 == 0
		var down := (Vector3.DOWN + Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 0.8).normalized()
		cords.add(RipCords.on(socket, fixed), RipCords.on(piece, place),
			(0.026 if hose else 0.013) * fat, (0.2 + 0.055 * i) * fat, down,
			RipCords.RUBBER if hose else (RipCords.RED if i == 1 else RipCords.YELLOW))
	return cords


static func _middle_of(n: Node3D) -> Vector3:
	return (n as RigidBody3D).center_of_mass if n is RigidBody3D else Vector3.ZERO


## Off, and the robot feels it. Answers the loose piece.
func come_off(by: Node3D) -> RigidBody3D:
	var part := on as RobotPart
	var robot := part.robot
	var socket := part.holder
	var h := Hit.make(Hit.TEAR, 40.0, grip(), pull_way(), by, part, 900.0, 0.9)
	take_out()
	if not robot.dead and is_instance_valid(socket) and not socket.loose:
		# If it dies of that, it was done by hand.
		var had: StringName = robot.get_meta(&"way", &"")
		robot.set_meta(&"way", &"finish")
		socket.take_hit(h)
		if is_instance_valid(robot) and not robot.dead:
			if had != &"":
				robot.set_meta(&"way", had)
			else:
				robot.remove_meta(&"way")
	return part


## Off. What hung on it stays on it, so an arm is a whole arm.
func take_out() -> RigidBody3D:
	var part := on as RobotPart
	var limbs := under(part)
	var places := stretched(part, limbs)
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
