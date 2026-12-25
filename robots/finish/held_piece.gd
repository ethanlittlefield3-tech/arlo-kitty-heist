class_name HeldPiece
extends RefCounted
## A torn-off piece in the left fist: how it sits there, how heavy it swings, what it still stops.
## It stays a real body, frozen and out of everybody's way. The hand leads and the piece hangs in
## it, so whatever the arm does (a landing, a turn, a throw), the two are one.

## How it is held, by its shape.
enum Kind {
	PLATE,  ## flat: a door, a hatch. The fist has its edge, it stands in front like a shield
	CLUB,   ## long: an arm, a rotor, a pipe. The fist is round it, the long end up
	LUMP,   ## anything else: it hangs on the open palm, which is a magnet
	RAM,    ## long and thick, like a chimney: it lies under his arm, the hand flat on top of it
}

const SHIELD := 120.0              ## points it stops before it is used up
const LEAN := 0.16                 ## seconds from hanging low to held up
const SETTLE := 0.24               ## seconds from coming off to lying right in the hand

## The hand in front of the eye (x right, y up, -z ahead): where the palm is, where the thumb and
## where the fingers point, and how far the piece is turned round the thumb, in degrees.
const POSE := {
	Kind.PLATE: {
		low = [Vector3(-0.66, -0.42, -0.74), Vector3(-0.34, 0.94, -0.10), Vector3(0.0, 0.0, -1.0), 72.0],
		up = [Vector3(-0.54, -0.24, -0.80), Vector3(0.06, 1.0, 0.04), Vector3(0.10, 0.0, -1.0), -6.0],
		back = [Vector3(-0.78, -0.02, -0.44), Vector3(-0.85, 0.5, 0.1), Vector3(-0.2, 0.1, -1.0), 0.0],
	},
	Kind.CLUB: {
		low = [Vector3(-0.64, -0.46, -0.78), Vector3(-0.46, 0.80, 0.34), Vector3(0.30, 0.10, -1.0), 0.0],
		up = [Vector3(-0.56, -0.52, -0.86), Vector3(0.92, 0.34, -0.16), Vector3(0.0, 0.0, -1.0), 0.0],
		back = [Vector3(-0.60, 0.04, -0.42), Vector3(-0.35, 0.55, 0.76), Vector3(0.1, 0.8, -0.6), 0.0],
	},
	Kind.LUMP: {
		low = [Vector3(-0.46, -0.36, -0.62), Vector3(1.0, 0.0, 0.06), Vector3(0.05, 0.50, -0.86), 0.0],
		up = [Vector3(-0.20, -0.32, -0.58), Vector3(1.0, 0.05, 0.0), Vector3(0.0, 0.95, -0.30), 0.0],
		back = [Vector3(-0.60, -0.02, -0.38), Vector3(0.9, 0.2, 0.3), Vector3(-0.1, 0.95, 0.2), 0.0],
	},
	Kind.RAM: {
		low = [Vector3(-0.38, -0.42, -0.95), Vector3(0.93, -0.35, 0.09), Vector3(0.10, 0.0, -1.0), 0.0],
		up = [Vector3(-0.38, -0.36, -0.95), Vector3(0.78, -0.10, 0.62), Vector3(0.62, 0.0, -0.78), 0.0],
		back = [Vector3(-0.44, -0.06, -0.30), Vector3(0.93, -0.35, 0.05), Vector3(0.05, 0.02, -1.0), 0.0],
	},
}
## Longer and thicker than this (half of it, in metres) is no club any more.
const RAM_LONG := 1.4
const RAM_THICK := 0.28

var body: RigidBody3D
var kind := Kind.LUMP
var hp := SHIELD
var way: StringName = &"torn"     ## for the list of ways to win
var half := Vector3.ONE * 0.4
var kg := 100.0
var heft := 0.2                    ## 0 light, 1 as heavy as it gets
var window := false                ## a plate with a hole in its upper half, like the door of a car
## The place in the body that lies in the palm, and how the palm lies on it (in the body's space).
var hold_at := Vector3.ZERO
var palm := Transform3D.IDENTITY

var up := 0.0                      ## 0 hangs low, 1 held up in front
var back := 0.0                    ## 1: drawn back for the throw
var led := 0.0                     ## 1: a finishing move leads the hand, and it lies straight in there
var fresh := 1.0                   ## 1 as it comes off, 0 when it has settled in the hand
var settle := SETTLE               ## seconds that takes: what is long and heavy comes round slowly

var _from := Transform3D.IDENTITY  ## the palm as it came off: in the eye's space
var _palm := Transform3D.IDENTITY  ## and on the body
var _above := 0.0                  ## metres it stands up over the hand
var _lag := ExoSpring.new(2.4, 0.55)
var _turn := ExoSpring.new(2.0, 0.5)
var _hand_round := OneWay.new()    ## which way round the hand comes to its pose,
var _piece_round := OneWay.new()   ## and the piece in the hand


## Takes a loose body into the fist. `on_it`: how the palm lies on it, in its own space.
func take(b: RigidBody3D, on_it: Transform3D, cam: Transform3D) -> void:
	body = b
	kg = b.mass
	heft = clampf(sqrt(kg / 900.0), 0.0, 1.0)
	half = half_of(b)
	_palm = on_it.orthonormalized()
	_from = (cam.affine_inverse() * b.global_transform * _palm).orthonormalized()
	var com := b.center_of_mass if b.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM else Vector3.ZERO
	palm = _lie(com, b.global_basis.inverse() * cam.basis)
	settle = 0.5 if kind == Kind.RAM else SETTLE
	var mid := box_round(body).get_center()
	var tall := palm.basis.x.abs().dot(half)
	if kind == Kind.PLATE:
		window = _see_through(palm.basis, mid)
		if not window:
			# He holds it near its upper corner, so that he looks over it.
			palm.origin += palm.basis.x * (tall * 0.45 - (palm.origin - mid).dot(palm.basis.x))
	_above = tall - (palm.origin - mid).dot(palm.basis.x)
	hold_at = palm.origin
	fresh = 1.0
	# He turns it over in his hand: its far end comes past in front of him, never past his face.
	var half_way := _from.interpolate_with(pose(), 0.5)
	var far := palm * (beyond() * length())
	_piece_round.choose(_palm.affine_inverse(), palm.affine_inverse(), func(at: Transform3D) -> float: return -(half_way * at * far).z)
	Wreck.keep(b, true)
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## What kind of thing it is, by half its length along each axis.
static func kind_of(h: Vector3) -> Kind:
	var s := [h.x, h.y, h.z]
	s.sort()
	if s[0] < s[1] * 0.42 and s[2] < s[1] * 2.2:
		return Kind.PLATE
	if s[2] <= s[1] * 1.5:
		return Kind.LUMP
	return Kind.RAM if s[2] > RAM_LONG and s[0] > RAM_THICK else Kind.CLUB


## How the palm lies on it once it has settled: the thumb is X, the back of the hand Y.
func _lie(com: Vector3, eye: Basis) -> Transform3D:
	var axes := [0, 1, 2]
	axes.sort_custom(func(i: int, j: int) -> bool: return half[i] < half[j])
	var thin: int = axes[0]
	var mid: int = axes[1]
	var long: int = axes[2]
	kind = kind_of(half)
	var off := _palm.origin - com
	var sky := eye.y
	match kind:
		Kind.RAM:
			# Its upper end comes down forwards; the side that faced him is on top then. He has it a
			# little behind its middle.
			var ahead := unit(long, 1.0 if (sky - eye.z)[long] >= 0.0 else -1.0)
			var top := _nearest(sky * 0.6 + eye.z, [thin, mid])
			return Transform3D(Basis(top.cross(-ahead), top, -ahead), com - ahead * half[long] * 0.12 + top * absf(top.dot(half)) * 0.96)
		Kind.CLUB:
			# Where the hand already is, only never quite at the end. The rest of it is thumb side. Taken
			# by its middle the hand slides down on it: it never turns end for end.
			var at := clampf(off[long], -half[long] * 0.8, half[long] * 0.8)
			if absf(at) < half[long] * 0.25:
				at = half[long] * 0.5 * (1.0 if _palm.basis.x[long] < 0.0 else -1.0)
			var x := unit(long, -signf(at))
			var y := _nearest(_palm.basis.y, [thin, mid])
			return Transform3D(Basis(x, y, x.cross(y)), com + unit(long, at) + y * absf(y.dot(half)) * 0.92)
		Kind.PLATE:
			# The edge that he pulled at; the rest of it goes away from the palm.
			var edge := mid if absf(off[mid]) / half[mid] > absf(off[long]) / half[long] else long
			var side := long if edge == mid else mid
			var y := unit(edge, 1.0 if off[edge] >= 0.0 else -1.0)
			var x := unit(side, 1.0 if sky[side] >= 0.0 else -1.0)
			return Transform3D(Basis(x, y, x.cross(y)), com + y * half[edge] * 0.96 + unit(side, clampf(off[side], -half[side] * 0.5, half[side] * 0.5)))
	var under := _nearest(off, [0, 1, 2])
	var out := _nearest(under.cross(_palm.basis.z), [0, 1, 2].filter(func(i: int) -> bool: return absf(under[i]) < 0.5))
	return Transform3D(Basis(out, under, out.cross(under)), com + under * absf(under.dot(half)) * 0.94)


## Nine lines across its upper half, against its shapes: most of them go through a window. (Never
## against its mesh: reading one back stops the picture.)
func _see_through(b: Basis, mid: Vector3) -> bool:
	var free := 0
	var across := b.z * (b.z.abs().dot(half) + 0.3)
	for u: float in [0.3, 0.55, 0.8]:
		for v: float in [-0.5, 0.0, 0.5]:
			var p := mid + b.x * b.x.abs().dot(half) * u + b.y * b.y.abs().dot(half) * v
			if not _in_the_way(p - across, p + across):
				free += 1
	return free >= 5


func _in_the_way(from: Vector3, to: Vector3) -> bool:
	for id in body.get_shape_owners():
		var back := body.shape_owner_get_transform(id).affine_inverse()
		for i in body.shape_owner_get_shape_count(id):
			if _box_of(body.shape_owner_get_shape(id, i)).intersects_segment(back * from, back * to):
				return true
	return false


## The box round all shapes of a body, in its own space.
static func box_round(b: CollisionObject3D) -> AABB:
	var all := AABB()
	for id in b.get_shape_owners():
		for i in b.shape_owner_get_shape_count(id):
			var box := b.shape_owner_get_transform(id) * _box_of(b.shape_owner_get_shape(id, i))
			all = box if all.size == Vector3.ZERO else all.merge(box)
	return all if all.size != Vector3.ZERO else AABB(Vector3.ONE * -0.4, Vector3.ONE * 0.8)


## Half its length along each of its own axes.
static func half_of(b: Node3D) -> Vector3:
	return box_round(b as CollisionObject3D).size * 0.5 if b is CollisionObject3D else GadgetKit.half(b)


static func _box_of(s: Shape3D) -> AABB:
	if s is BoxShape3D:
		return AABB((s as BoxShape3D).size * -0.5, (s as BoxShape3D).size)
	if s is CylinderShape3D or s is CapsuleShape3D:
		var r: float = s.get(&"radius")
		var h: float = s.get(&"height")
		return AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	if s is SphereShape3D:
		return AABB(Vector3.ONE * -(s as SphereShape3D).radius, Vector3.ONE * (s as SphereShape3D).radius * 2.0)
	if s is ConvexPolygonShape3D:
		var points := (s as ConvexPolygonShape3D).points
		var box := AABB(points[0], Vector3.ZERO)
		for q in points:
			box = box.expand(q)
		return box
	return AABB(Vector3.ONE * -0.4, Vector3.ONE * 0.8)


static func unit(axis: int, much: float) -> Vector3:
	var v := Vector3.ZERO
	v[axis] = much
	return v


## The one of these axes, either way round, that a direction comes closest to.
static func _nearest(way: Vector3, axes: Array) -> Vector3:
	var best: int = axes[0]
	for i: int in axes:
		if absf(way[i]) > absf(way[best]):
			best = i
	return unit(best, -1.0 if way[best] < 0.0 else 1.0)


## Every frame: where the palm has to be, in the eye's space.
func want(turn_rate: Vector2, dt: float) -> Transform3D:
	fresh = move_toward(fresh, 0.0, dt / settle)
	_lag.goal = Vector3(-turn_rate.x, turn_rate.y, 0.0) * -0.022 * (0.3 + heft)
	_lag.step(dt)
	_turn.goal = Vector3(turn_rate.y, turn_rate.x, turn_rate.x * 0.7) * -0.04 * (0.3 + heft)
	_turn.step(dt)
	var to := pose()
	to.origin += _lag.x
	to.basis = Basis.from_euler(_turn.x) * to.basis
	return _hand_round.between(_from, to, _settled()) if fresh > 0.0 else to


## After the hand has moved: the piece hangs in it, wherever it is. `at`: the palm in the world.
func draw(at: Transform3D) -> void:
	if is_instance_valid(body):
		body.global_transform = (at * in_palm()).orthonormalized()


## How the piece lies in the palm right now.
func in_palm() -> Transform3D:
	var t := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(_mix(3)) * (1.0 - led)), Vector3.ZERO) * palm.affine_inverse()
	return _piece_round.between(_palm.affine_inverse(), t, _settled()) if fresh > 0.0 else t


## Quick at first, since it comes off with a swing, but never a jump.
func _settled() -> float:
	return 1.0 - fresh * fresh


func pose() -> Transform3D:
	var p: Dictionary = POSE[kind]
	var a := _hand(p.low).interpolate_with(_hand(p.up), smoothstep(0.0, 1.0, up))
	a = a.interpolate_with(_hand(p.back), back)
	# A thick one is carried further out and lower: he looks past it, not at it.
	var thick := clampf(absf(palm.basis.y.dot(half)) - 0.12, 0.0, 0.5)
	match kind:
		Kind.PLATE:
			if not window:
				a.origin.y = minf(a.origin.y, lerpf(0.0, -0.12, up) - _above)
		Kind.CLUB:
			a.origin += Vector3(-0.9, -0.25, 0.0) * thick * (1.0 - up)
		Kind.LUMP:
			a.origin += Vector3(-0.4, -0.5, 0.0) * thick
		Kind.RAM:
			# However thick it is, its upper side stays as far under his eye.
			a.origin += Vector3(-0.62, -0.13, 0.0) * absf(palm.basis.y.dot(half))
	return a


static func _hand(p: Array) -> Transform3D:
	return Seen.grip(p[0], p[1], -(p[2] as Vector3))


func _mix(i: int) -> float:
	var p: Dictionary = POSE[kind]
	return lerpf(lerpf(p.low[i], p.up[i], smoothstep(0.0, 1.0, up)), p.back[i], back)


## A plate leaves the hand flat, like a disc: how the body has to be turned for that.
func flat(eye: Basis) -> Basis:
	var on_edge := Basis(eye.z, eye.x, eye.y)       # thumb, back of the hand, wrist
	return (on_edge * palm.basis.inverse()).orthonormalized()


## A long one leaves it like a spear, along `way`.
func spear(way: Vector3) -> Basis:
	return (Basis.looking_at(way, Vector3.UP) * palm.basis.inverse()).orthonormalized()


## How far it reaches from its middle to its end.
func reach() -> float:
	return half[half.max_axis_index()]


## The way it goes on from the palm, in the palm's space: what he strikes with is at that end.
func beyond() -> Vector3:
	match kind:
		Kind.CLUB:
			return Vector3.RIGHT
		Kind.RAM:
			return Vector3.FORWARD
	return Vector3.DOWN


## Metres from the palm to that end.
func length() -> float:
	var box := box_round(body)
	var far := 0.0
	for i in 8:
		far = maxf(far, beyond().dot(palm.affine_inverse() * box.get_endpoint(i)))
	return far


## Does it stand in the way of a blow that travels along `dir`, for someone who looks along `look`?
func covers(dir: Vector3, look: Vector3) -> bool:
	if up > 0.4:
		return (-dir).angle_to(look) < deg_to_rad(72.0)
	# Hanging low it still covers the left side.
	var left := look.rotated(Vector3.UP, deg_to_rad(38.0))
	return (-dir).angle_to(left) < deg_to_rad(26.0)


## Out of the fist again: an ordinary loose thing, moving at `v`.
func let_go(v: Vector3, spin: Vector3) -> void:
	if not is_instance_valid(body):
		return
	var at := body.global_transform
	body.freeze = false
	body.collision_layer = Layers.LOOSE
	body.collision_mask = Layers.LOOSE_MASK
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	body.global_transform = at
	body.reset_physics_interpolation()
	body.sleeping = false
	body.linear_velocity = v
	body.angular_velocity = spin
	Wreck.keep(body, false)
	body = null
