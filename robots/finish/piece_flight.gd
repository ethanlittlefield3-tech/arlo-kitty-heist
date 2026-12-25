class_name PieceFlight
extends Node
## Rides on a thrown piece and gives its blow to the first thing in its way. It looks along the
## way the piece will take in the coming tick, so nothing thin is flown through, and it is a
## little wider than the piece, so a throw that looks good is good.

const LAST := 2.5                  ## seconds; after that it is only something that rolls about

var body: RigidBody3D
var by: Node3D
var kind: StringName = &"torn"
var fat := 0.35                    ## metres round its middle that count as the piece
var least := 45.0                  ## points at the least
var most := 260.0
var t := 0.0

signal struck(on: Node, h: Hit)


static func start(b: RigidBody3D, who: Node3D, way: StringName) -> PieceFlight:
	var f := PieceFlight.new()
	f.body = b
	f.by = who
	f.kind = way
	f.fat = clampf(GadgetKit.radius(b) * 0.45, 0.25, 0.7)
	b.add_child(f)
	return f


func _physics_process(dt: float) -> void:
	t += dt
	var v := body.linear_velocity
	if t > LAST or v.length() < 9.0:
		_done()
		return
	var from := body.global_transform * body.center_of_mass
	var hit := _ahead(from, v * dt * 1.15)
	if not hit.is_empty():
		_land(hit, v)


func _ahead(from: Vector3, way: Vector3) -> Dictionary:
	var ball := SphereShape3D.new()
	ball.radius = fat
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = way
	q.collision_mask = Layers.WORLD | Layers.ROBOTS | Layers.LOOSE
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
	return {on = on, at = rest.point, normal = rest.normal, shape = rest.shape} if on else {}


func _land(hit: Dictionary, v: Vector3) -> void:
	var on: Node3D = hit.on
	var speed := (v - Phys.velocity_at(on, hit.at)).length()
	var h := Hit.make(Hit.CRUSH, clampf(35.0 + Hit.crush_points(body.mass, speed), least, most), hit.at, v, by, body)
	h.push = body.mass * speed * 0.6
	h.stun = 0.6
	h.speed = speed
	h.shape = hit.shape
	h.radius = 0.6
	# Said here, so the crash of the two bodies in the coming step is not counted once more.
	body.set_meta(&"struck", Wreck.now + 0.4)
	body.set_meta(&"way", kind)
	if Phys.receiver(on) != null:
		Hit.deal(on, h)
	elif Phys.movable(on):
		Phys.push(on, h.dir * h.push, h.at)
	Fx.thud(hit.at, body.mass, speed, on)
	Fx.hit(hit.at, hit.normal, 1.6, on)
	struck.emit(on, h)
	_done()


func _done() -> void:
	set_physics_process(false)
	queue_free()
