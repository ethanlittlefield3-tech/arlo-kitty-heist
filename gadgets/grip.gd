class_name Grip
extends RefCounted
## A place on something that a cable, a puck, a resonator or a hand holds on to: a body and a
## point on it. A wall, a car, a chunk of rubble, a robot and the exo all answer the same few
## questions, so every gadget works on all of them. What was freed answers too: it is gone (null).

const SPIKED := 2.6          ## how much better a rail spike holds than a claw
const LEAN := 0.4            ## a robot feels who hangs on it with so much of its own weight at most,
const TUG := 3500.0          ## and with so many newtons: a light one dips, a heavy one hardly notices

var body: Node3D:
	get: return body if is_instance_valid(body) else null
var rb: RigidBody3D:         ## the same body, when physics moves it
	get: return rb if is_instance_valid(rb) else null
var actor: Node:             ## who answers for it: the nearest one that can take a hit
	get: return actor if is_instance_valid(actor) else null
var robot: Node3D:           ## the robot it is a part of, when it is
	get: return robot if is_instance_valid(robot) else null
var shape := 0
var local := Vector3.ZERO    ## the point, in the body's own space
var local_normal := Vector3.UP
var last := Vector3.ZERO     ## where it was when somebody last asked

var firm := 1.0              ## how deep it sits: a wall is torn at so many times less

var _last_n := Vector3.UP
var _in_parts := false
var _life := 0.0
var _rider: Node3D           ## set when this rides on the exo
var _torn := 0.0


## From what a ray or a shape found: {collider, position, normal, shape}. Null for nothing.
static func from_hit(hit: Dictionary) -> Grip:
	if hit.is_empty() or not (hit.get("collider") is Node3D) or not (hit.collider as Node3D).is_inside_tree():
		return null
	return Grip.on(hit.collider, hit.position, hit.get("normal", Vector3.UP), hit.get("shape", 0))


static func on(node: Node3D, point: Vector3, normal := Vector3.UP, shape_index := 0) -> Grip:
	var g := Grip.new()
	g.body = node
	g.rb = node as RigidBody3D
	g.actor = Phys.owner_of(node)
	g.robot = GadgetKit.robot_of(node)
	g.shape = shape_index
	g.last = point
	g._last_n = normal
	g._in_parts = node.has_method(&"has_part")
	g._life = GadgetKit.life(node)
	var inv := node.global_transform.affine_inverse()
	g.local = inv * point
	g.local_normal = (inv.basis * normal).normalized()
	return g


## The head of a rail spike under the crosshair: the best place for a cable there is. Null for none.
static func on_a_spike(exo: Node3D, reach: float) -> Grip:
	var pile: Object = exo.get(&"pile")
	if not pile is PileDriver:
		return null
	var eye := GadgetKit.eye(exo)
	for s in (pile as PileDriver).spikes:
		if not is_instance_valid(s) or not s.set_in or not is_instance_valid(s.on):
			continue
		var to := s.head() - eye.origin
		var far := to.length()
		if far > reach or (-eye.basis.z).angle_to(to) > maxf(0.3 / far, 0.022):
			continue
		var hit := Phys.ray(exo, eye.origin, s.head(), Layers.WORLD | Layers.LOOSE | Layers.ROBOTS)
		if hit.is_empty() or hit.collider == s.on:
			var g := Grip.on(s.on, s.head(), -s.dir(), maxi(s.shape, 0))
			g.firm = SPIKED
			return g
	return null


## Rides on the exo: follows a node, moves as fast as the exo, and nothing pulls it away (the
## exo feels its share through Haul.pull_on_exo).
static func on_exo(node: Node3D, exo: Node3D) -> Grip:
	var g := Grip.new()
	g.body = node
	g._rider = exo
	return g


## Still in the scene. A piece that broke or went back to the pool leaves it a moment before anybody
## is told: then the last place it was is the answer, never the middle of the map.
func here() -> bool:
	return body != null and body.is_inside_tree()


func alive() -> bool:
	if not here() or body.is_queued_for_deletion():
		return false
	if GadgetKit.life(body) != _life:
		return false
	# One body can hold many parts of a building: is ours still standing?
	return not _in_parts or body.has_part(shape)


## The body is still the one that was gripped, whatever happened to the place on it.
func same() -> bool:
	return here() and GadgetKit.life(body) == _life


## Where it is now, by the physics. For drawing use seen().
func pos() -> Vector3:
	if here():
		last = body.global_transform * local
	return last


## Where it is on this drawn frame, between two physics steps.
func seen() -> Vector3:
	return body.get_global_transform_interpolated() * local if here() else last


func normal() -> Vector3:
	if here():
		_last_n = (body.global_transform.basis * local_normal).normalized()
	return _last_n


func seen_normal() -> Vector3:
	return (body.get_global_transform_interpolated().basis * local_normal).normalized() if here() else _last_n


func vel() -> Vector3:
	if _rider:
		return _rider.get(&"velocity")
	if is_rigid():
		var st := PhysicsServer3D.body_get_direct_state(rb.get_rid())
		if st:
			return st.get_velocity_at_local_position(pos() - rb.global_position)
	if body is AnimatableBody3D:
		return PhysicsServer3D.body_get_state((body as AnimatableBody3D).get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	return Phys.velocity_at(body, pos())


func mass() -> float:
	return INF if _rider else Phys.mass(body)


## Physics moves it, and nothing else has a say: a part of a robot only once it is off.
func is_rigid() -> bool:
	return rb != null and not rb.freeze and (not rb is RobotPart or (rb as RobotPart).loose)


## Nothing we do moves it: a wall, the ground, a robot too big to care.
func is_fixed() -> bool:
	return _rider != null or not Phys.movable(body)


## Light and loose enough to be pulled to the exo and swung on the cable.
func is_haulable() -> bool:
	return alive() and not is_fixed() and mass() <= GadgetKit.SWING_MAX and swings_for() > 0.0


## For how many seconds it can be swung: a robot in step not at all, one that is out of step for a
## while, and everything else as long as you like.
func swings_for() -> float:
	return robot.call(&"swings_for") if is_robot() and robot.has_method(&"swings_for") else INF


## Light enough to be whirled about, but a living robot of some weight: its engines hold against
## whatever pulls at it, in step or not.
func holds_out() -> bool:
	return is_robot() and mass() <= GadgetKit.SWING_MAX and swings_for() < INF


func is_robot() -> bool:
	return body != null and robot != null and robot.is_in_group(&"robots") and body.get(&"loose") != true


## A part of a building that comes out at one pull: it has cracks there, or only stands there. A
## sound wall does not, it carries whoever hangs on it.
func comes_out() -> bool:
	if not alive() or is_rigid() or not body.has_method(&"rip"):
		return false
	return not body.has_method(&"loose_at") or body.loose_at(pos())


func push(impulse: Vector3) -> void:
	Phys.push(body, impulse, pos())


## A taut cable pulls here with this force (newtons) for this long. Something that stands still
## feels it as a tearing blow: a cracked wall comes loose, and much pull takes a sound one too. A
## robot in step only leans: it carries whoever hangs on it.
func strain(force: Vector3, delta: float, by: Node = null) -> void:
	if is_robot() and not is_fixed():
		var most := minf(LEAN * mass() * GadgetKit.gravity(), TUG)
		# A push at the core moves the core alone, a push at any other part the whole robot.
		if body == robot.get(&"core"):
			most *= rb.mass / mass()
		push(force.limit_length(most) * delta)
		return
	if not is_fixed() or _rider or not here():
		return
	_torn += maxf(force.length() - 20000.0 * firm, 0.0) / firm * delta
	if _torn > 9000.0:
		var h := Hit.make(Hit.TEAR, _torn / 850.0, pos(), force, by)
		h.shape = shape
		_torn = 0.0
		Hit.deal(body, h)


## The wall it held on to is gone: hold on to the piece that came loose there instead.
## Null when there is none close by.
func again(from: Node3D, reach := 1.8) -> Grip:
	var best: Node3D = null
	var near := INF
	for thing in Phys.around(from, last, reach, Layers.LOOSE):
		if thing == body or thing.is_queued_for_deletion():
			continue
		var away := maxf(GadgetKit.middle(thing).distance_to(last) - GadgetKit.radius(thing), 0.0)
		if away < near:
			near = away
			best = thing
	if best == null:
		return null
	var mid := GadgetKit.middle(best)
	var out := last - mid
	return Grip.on(best, mid + out.limit_length(GadgetKit.radius(best) * 0.8), out.normalized() if out.length() > 0.01 else Vector3.UP)


## Tear a cracked piece out of what it holds on to. Null when that is still sound.
func rip(toward: Vector3) -> Grip:
	if not alive() or not body.has_method(&"rip"):
		return null
	var at := pos()
	var out := normal()
	var chunk: RigidBody3D = body.rip(at, toward)      # with its last piece the wall itself is gone
	return Grip.on(chunk, at, out) if chunk else null
