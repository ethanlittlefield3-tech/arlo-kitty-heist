class_name ThingSpot
extends RipSpot
## A piece of anything that says itself what comes off it, with two calls:
##   rip_spots() -> Array[Dictionary]     {id, at, out, kg} in its own space, only what is still on
##   rip_off(id, by) -> RigidBody3D       the piece, loose, in its place in the world
## A car has doors, a hood, wheels. The piece is loose as soon as the hand closes; the hand then
## bends it out of its hinges.

const NAMES := {&"cardoor": "Door", &"torn": "Tear"}

var id: StringName = &""
var _loose: RigidBody3D
var _start := Transform3D.IDENTITY
var _grip := Vector3.ZERO          ## the grip, in the loose piece's own space
var _out := Vector3.FORWARD        ## the way out, in the world, as the hand closed
var _hinge := Vector3.UP           ## it bends round this, in the world
var _far_edge := Vector3.ZERO      ## through here


## The spot of `thing` nearest to where the eye looks, or null.
static func nearest(thing: Node3D, eye: Vector3, look: Vector3, most: float) -> ThingSpot:
	var best: ThingSpot = null
	var least := most
	for d: Dictionary in thing.call(&"rip_spots"):
		var p: Vector3 = thing.global_transform * (d.at as Vector3)
		var way: Vector3 = (thing.global_basis * (d.out as Vector3)).normalized()
		var to := p - eye
		# Only from its own side, never through the car.
		if to.length() > REACH or to.normalized().dot(way) > -0.15:
			continue
		var off := look.angle_to(to)
		if off < least:
			least = off
			best = ThingSpot.new()
			best.on = thing
			best.id = d.id
			best.at = d.at
			best.out = d.out
			best.way = d.get("way", &"cardoor" if String(d.id).contains("door") else &"torn")
			best.title = String(d.id).get_slice("_", 0).capitalize()
			best.draw_most = 0.42
	return best


func alive() -> bool:
	if _loose != null:
		return is_instance_valid(_loose) and _loose.is_inside_tree()
	return is_instance_valid(on) and on.is_inside_tree()


func grip() -> Vector3:
	return _loose.global_transform * _grip if is_instance_valid(_loose) else on.global_transform * at


func pull_way() -> Vector3:
	return _out if _loose != null else (on.global_basis * out).normalized()


## Once the hand has closed it is the loose piece that counts, and that stands still in his grip,
## wherever the car goes.
func velocity() -> Vector3:
	return Phys.velocity_at(on, grip()) if _loose == null and is_instance_valid(on) else Vector3.ZERO


func too_fast() -> bool:
	return velocity().length() > 7.0


func lay_hand(eye: Vector3) -> void:
	_palm = _flat_hand(on.global_transform, eye)


func palm() -> Transform3D:
	return Seen.at(_loose if is_instance_valid(_loose) else on) * _palm


func grab() -> void:
	var p := on.global_transform * at
	_out = (on.global_basis * out).normalized()
	_loose = on.call(&"rip_off", id, null)
	if _loose == null:
		return
	_loose.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_loose.freeze = true
	_loose.collision_layer = 0
	_loose.collision_mask = 0
	_start = _loose.global_transform
	_grip = _start.affine_inverse() * p
	_palm = _start.affine_inverse() * on.global_transform * _palm
	way = _loose.get_meta(&"rip_way", way)
	# It bends round the edge farthest from the hand.
	var far := _start.origin * 2.0 - p
	var arm := (p - far).normalized()
	_hinge = arm.cross(_out).normalized() if arm.cross(_out).length() > 0.1 else Vector3.UP
	_far_edge = far


## First it swings open round its hinges, then they go and it comes straight out.
func draw_out(far: float, twist: float) -> void:
	if _loose == null:
		return
	var open := Basis(_hinge, minf(far * 1.5, 1.0) * 0.95)
	var bent := Transform3D(open, _far_edge - open * _far_edge) * _start
	var free := maxf(far - 0.55, 0.0) / 0.45
	bent.origin += _out * free * draw_most * 0.6
	bent.basis = Basis(_out, twist * free) * bent.basis
	_loose.global_transform = bent


func tie() -> RipCords:
	return _tie_up(_loose, on) if is_instance_valid(_loose) else null


func let_go() -> void:
	if not is_instance_valid(_loose):
		return
	_loose.freeze = false
	_loose.collision_layer = Layers.LOOSE
	_loose.collision_mask = Layers.LOOSE_MASK
	_loose.reset_physics_interpolation()


func come_off(_by: Node3D) -> RigidBody3D:
	return _loose
