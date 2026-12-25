class_name PieceFlight
extends Node
## Rides on a thrown piece and gives its blow to the first thing in its way. It looks along the
## way the piece will take in the coming tick, so nothing thin is flown through, and it is a
## little wider than the piece, so a throw that looks good is good.

const LAST := 2.5                  ## seconds; after that it is only something that rolls about
const DROPS := 1.2                 ## seconds after its blow in which it hurts nobody again
const BLAST_WIDE := 5.0            ## metres a hot piece reaches when it bursts (its meta `rip_blast`)

var body: RigidBody3D
var by: Node3D
var kind: StringName = &"torn"
var fat := 0.35                    ## metres round its middle that count as the piece, for a robot or a car
var slim := 0.2                    ## and for the ground and the walls: it flies where he aimed
var least := 45.0                  ## points at the least
var most := 260.0
var t := 0.0
var _was := Vector3.ZERO           ## its speed a tick ago, before anything touched it

signal struck(on: Node, h: Hit)


static func start(b: RigidBody3D, who: Node3D, way: StringName) -> PieceFlight:
	var f := PieceFlight.new()
	f.body = b
	f.by = who
	f.kind = way
	f.fat = clampf(GadgetKit.radius(b) * 0.45, 0.25, 0.7)
	var h := HeldPiece.half_of(b)
	f.slim = clampf(minf(h.x, minf(h.y, h.z)) * 0.8, 0.08, f.fat)
	b.max_contacts_reported = maxi(b.max_contacts_reported, 2)
	f._was = b.linear_velocity
	b.add_child(f)
	return f


func _physics_process(dt: float) -> void:
	t += dt
	var bump := _touched()
	if not bump.is_empty():
		_land(bump, _was)
		return
	var v := body.linear_velocity
	_was = v
	if t > LAST or v.length() < 9.0:
		_done()
		return
	var from := body.global_transform * body.center_of_mass
	var hit := _ahead(from, v * dt * 1.15)
	if not hit.is_empty():
		_land(hit, v)


## It turns as it flies: an end can come down while its middle is still high.
func _touched() -> Dictionary:
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	if state == null or state.get_contact_count() == 0 or _was.length() < 9.0:
		return {}
	var on := state.get_contact_collider_object(0) as Node3D
	if on == null or on == by:
		return {}
	return {on = on, at = state.get_contact_collider_position(0), normal = state.get_contact_local_normal(0), shape = state.get_contact_collider_shape(0), far = 0.0}


func _ahead(from: Vector3, way: Vector3) -> Dictionary:
	var a := _cast(fat, Layers.ROBOTS | Layers.LOOSE, from, way)
	var b := _cast(slim, Layers.WORLD, from, way)
	if a.is_empty() or (not b.is_empty() and b.far < a.far):
		return b
	return a


func _cast(wide: float, mask: int, from: Vector3, way: Vector3) -> Dictionary:
	var ball := SphereShape3D.new()
	ball.radius = wide
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = way
	q.collision_mask = mask
	q.exclude = [body.get_rid(), (by as CollisionObject3D).get_rid()]
	var space := body.get_world_3d().direct_space_state
	var part := space.cast_motion(q)
	if part.is_empty() or part[1] >= 1.0:
		return {}
	q.transform.origin += way * part[1]
	q.motion = Vector3.ZERO
	q.margin = 0.06
	var rest := space.get_rest_info(q)
	if rest.is_empty():
		return {}
	var on := instance_from_id(rest.collider_id) as Node3D
	return {on = on, at = rest.point, normal = rest.normal, shape = rest.shape, far = part[1]} if on else {}


func _land(hit: Dictionary, v: Vector3) -> void:
	var on: Node3D = hit.on
	var speed := (v - Phys.velocity_at(on, hit.at)).length()
	var h := Hit.make(Hit.CRUSH, clampf(35.0 + Hit.crush_points(body.mass, speed), least, most), hit.at, v, by, body)
	h.push = body.mass * speed * 0.6
	h.stun = 0.6
	h.speed = speed
	h.shape = hit.shape
	h.radius = 0.6
	# Said here, so the crash of the two bodies in the coming step is not counted once more, nor
	# what it does as it drops down in front of what it hit.
	body.set_meta(&"struck", Wreck.now + DROPS)
	body.set_meta(&"way", kind)
	if Phys.receiver(on) != null:
		Hit.deal(on, h)
	elif Phys.movable(on):
		Phys.push(on, h.dir * h.push, h.at)
	Fx.thud(hit.at, body.mass, speed, on)
	Fx.hit(hit.at, hit.normal, 1.6, on)
	struck.emit(on, h)
	var hot: float = body.get_meta(&"rip_blast", 0.0)
	if hot > 0.0:
		_burst(hit.at + hit.normal * 0.3, hot)
	_done()


## A robot's heart does not survive the throw, and neither does what is near.
func _burst(at: Vector3, points: float) -> void:
	body.collision_layer = 0
	body.collision_mask = 0
	body.hide()
	Game.slowmo(0.35, 0.08)
	Wreck.blast(at, body.get_meta(&"rip_wide", BLAST_WIDE), points, points * 40.0, by)
	body.queue_free()


func _done() -> void:
	set_physics_process(false)
	queue_free()
