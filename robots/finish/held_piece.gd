class_name HeldPiece
extends RefCounted
## A torn-off piece in the left fist: how it sits there, how heavy it swings, what it still stops.
## It stays a real body, frozen and out of everybody's way, and is drawn in front of the eye.

## How it is held, by its shape.
enum Kind {
	PLATE,  ## flat: a door, a hatch. Held by its edge, a shield
	CLUB,   ## long: an arm, a rotor, a pipe. Held by one end
	LUMP,   ## anything else: held from below
}

const SHIELD := 120.0              ## points it stops before it is used up
const LEAN := 0.16                 ## seconds from hanging low to held up

## Where the fist is, in front of the eye (x right, y up, -z ahead), and how the piece lies in it.
## Its own axes are the thing's: y along its longest side, z through its thinnest.
const FIST := {
	Kind.PLATE: {
		low = [Vector3(-0.60, -0.46, -0.86), Vector3(8, 62, 10)],
		up = [Vector3(-0.40, -0.40, -0.80), Vector3(0, 6, 3)],
		back = [Vector3(-0.86, -0.20, -0.52), Vector3(-14, 100, 30)],
	},
	Kind.CLUB: {
		low = [Vector3(-0.60, -0.50, -0.86), Vector3(-58, 34, 0)],
		up = [Vector3(-0.66, -0.52, -0.98), Vector3(-24, 14, -72)],
		back = [Vector3(-0.80, -0.10, -0.46), Vector3(16, 30, 10)],
	},
	Kind.LUMP: {
		low = [Vector3(-0.66, -0.56, -1.0), Vector3(0, 30, 0)],
		up = [Vector3(-0.42, -0.50, -1.15), Vector3(0, 0, 0)],
		back = [Vector3(-0.86, 0.0, -0.6), Vector3(20, 30, 0)],
	},
}

var body: RigidBody3D
var kind := Kind.LUMP
var hp := SHIELD
var way: StringName = &"torn"     ## for the list of ways to win
var half := Vector3.ONE * 0.4
var kg := 100.0
var heft := 0.2                    ## 0 light, 1 as heavy as it gets
## The place in the body that lies in the fist.
var hold_at := Vector3.ZERO
## Turns the body so that its longest side is y and its thinnest z.
var fit := Basis.IDENTITY

var up := 0.0                      ## 0 hangs low, 1 held up in front
var back := 0.0                    ## 1: drawn back for the throw
var fresh := 1.0                   ## 1 as it comes off, 0 when it has settled in the hand

var _from := Transform3D.IDENTITY
var _lag := ExoSpring.new(2.4, 0.55)
var _turn := ExoSpring.new(2.0, 0.5)


## Takes a loose body into the fist, by the place `at` in its own space.
func take(b: RigidBody3D, at: Vector3, cam: Transform3D) -> void:
	body = b
	kg = b.mass
	heft = clampf(sqrt(kg / 900.0), 0.0, 1.0)
	half = GadgetKit.half(b)
	var axes := [0, 1, 2]
	axes.sort_custom(func(i: int, j: int) -> bool: return half[i] < half[j])
	var thin: float = half[axes[0]]
	var mid: float = half[axes[1]]
	var long: float = half[axes[2]]
	kind = Kind.PLATE if thin < mid * 0.42 and long < mid * 2.2 else (Kind.CLUB if long > mid * 1.5 else Kind.LUMP)
	var z := Vector3.ZERO
	var y := Vector3.ZERO
	z[axes[0]] = 1.0
	y[axes[2]] = 1.0
	var com := b.center_of_mass if b.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM else Vector3.ZERO
	hold_at = _where_to_hold(at, com, y, z, long, mid, thin)
	# The long side points away from the fist, whichever end it holds.
	if (com - hold_at).dot(y) < 0.0:
		y = -y
	fit = Basis(y.cross(z), y, z).inverse()
	_from = cam.affine_inverse() * b.global_transform
	fresh = 1.0
	Wreck.keep(b, true)
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _where_to_hold(at: Vector3, com: Vector3, y: Vector3, z: Vector3, long: float, _mid: float, thin: float) -> Vector3:
	match kind:
		Kind.CLUB:
			# The end that was torn off, a little way in.
			var end := signf((at - com).dot(y))
			if end == 0.0:
				end = 1.0
			return com + y * end * long * 0.72
		Kind.PLATE:
			return com + (at - com).limit_length(long * 0.8) - z * z.dot(at - com)
	return com - Vector3.UP * thin * 0.8


## Every frame, after the eye has moved: the piece follows the fist, late by its weight.
func draw(cam: Transform3D, turn_rate: Vector2, dt: float) -> void:
	if not is_instance_valid(body):
		return
	fresh = move_toward(fresh, 0.0, dt / 0.22)
	_lag.goal = Vector3(-turn_rate.x, turn_rate.y, 0.0) * -0.035 * (0.5 + heft)
	_lag.step(dt)
	_turn.goal = Vector3(turn_rate.y, turn_rate.x, turn_rate.x * 0.6) * -0.05 * (0.5 + heft)
	_turn.step(dt)
	body.global_transform = (cam * in_view()).orthonormalized()


## Where the body is in the eye's space right now.
func in_view() -> Transform3D:
	var f := fist()
	var t := f * Transform3D(fit, -(fit * hold_at))
	if fresh > 0.0:
		t = _from.interpolate_with(t, ease(1.0 - fresh, 0.35))
	return t


## The fist in the eye's space: its middle, and the way the piece lies.
func fist() -> Transform3D:
	var p: Dictionary = FIST[kind]
	var a := _pose(p.low).interpolate_with(_pose(p.up), smoothstep(0.0, 1.0, up))
	a = a.interpolate_with(_pose(p.back), back)
	a.origin += _lag.x
	a.basis = Basis.from_euler(_turn.x) * a.basis
	return a


static func _pose(p: Array) -> Transform3D:
	var deg: Vector3 = p[1]
	return Transform3D(Basis.from_euler(deg * (PI / 180.0)), p[0])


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
