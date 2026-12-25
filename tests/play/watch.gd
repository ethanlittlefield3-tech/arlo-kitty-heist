class_name PlayWatch
extends Node
## Looks at the world while somebody plays and writes down what can never be right: a place that
## is no number, something under the ground or far outside the field, an exo inside a wall, a
## robot that is alive and does nothing, too much awake.

const OUT := 175.0            ## Metres from the middle: well past the field.
const DEEP := -4.0
const FAST := 220.0           ## m/s. Nothing in the game should go this fast.
const SWEEP := 3.0            ## Metres in one tick. Jolt pushes with that speed whatever the solid touches.

var run: PlayRun
var _t := 0
var _inside := 0
var _still := {}              # robot id -> [place, seconds]
var _solids := {}             # bodies the game moves by hand: id -> [body, place a tick ago or null]
var _trail: Array[String] = []  # the exo's last ticks: told when it is flung, that is too rare to play again
var _told := 0
var most_loose := 0
var most_nodes := 0

func _init() -> void:
	process_physics_priority = 1 << 18
	process_mode = Node.PROCESS_MODE_ALWAYS

func _enter_tree() -> void:
	get_tree().node_added.connect(_seen)

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_seen)

func _seen(n: Node) -> void:
	if n is AnimatableBody3D or n is RigidBody3D:
		_solids[n.get_instance_id()] = [n, null]

func _physics_process(dt: float) -> void:
	if get_tree().paused:
		return
	_t += 1
	_exo()
	_swept()
	if _t % 15 == 0:
		_loose()
		_robots(dt * 15.0)
		most_nodes = maxi(most_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))

func _exo() -> void:
	var e := Game.exo
	if not is_instance_valid(e) or not e.is_inside_tree():
		return
	var at := e.global_position
	var v: Vector3 = e.get(&"velocity") if e.get(&"velocity") is Vector3 else Vector3.ZERO
	if not at.is_finite() or not v.is_finite():
		run.note("the exo's place or speed is no number", Vector3.ZERO, "%s %s" % [at, v])
		return
	if at.y < DEEP:
		run.note("the exo fell through the ground", at)
	if Vector2(at.x, at.z).length() > OUT * 1.42 or at.y > 260.0:
		run.note("the exo got out of the block", at)
	_trail.append(_moment(e, at, v))
	if _trail.size() > 30:
		_trail.pop_front()
	if v.length() > 90.0:
		run.note("the exo goes over 90 m/s", at, "%.0f m/s" % v.length())
		if _t > _told:
			_told = _t + 300
			print("FLUNG\n  " + "\n  ".join(_trail))
	# The middle of the body in something solid for a third of a second.
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at + Vector3.UP * 1.2
	q.collision_mask = Layers.WORLD
	var hit := e.get_world_3d().direct_space_state.intersect_point(q, 1)
	_inside = 0 if hit.is_empty() else _inside + 1
	if _inside == 20:
		run.note("the exo is inside something solid", at, run.path_of(hit[0].collider))

## One tick of the exo: how it moves, what the hook does, what it touches and what goes fast near it.
func _moment(e: Node3D, at: Vector3, v: Vector3) -> String:
	var s := "%.2f s at %v speed %v" % [run.time, at.snappedf(0.01), v.snappedf(0.1)]
	var g: Object = e.get(&"grapple")
	if g and g.get(&"state") != 0:
		s += ", hook %s" % [g.get(&"state")]
		var grip: Variant = g.get(&"grip")
		if is_instance_valid(grip) and grip.has_method(&"alive") and grip.alive():
			s += " on %s, %.1f m off, going %v" % [run.path_of(grip.body), e.chest().distance_to(grip.pos()), (grip.vel() as Vector3).snappedf(0.1)]
	var m: Object = e.get(&"moves")
	if m and m.has_method(&"busy") and m.call(&"busy"):
		s += ", hands busy (%s)" % [m.get(&"state")]
	if e.get(&"mantling") == true:
		s += ", climbs"
	if e is CharacterBody3D and e.get(&"on_foot") == true:
		s += ", stands"
		if (e as CharacterBody3D).get_platform_velocity().length() > 1.0:
			s += " on what moves at %v" % [(e as CharacterBody3D).get_platform_velocity().snappedf(0.1)]
	if e is CharacterBody3D:
		for i in (e as CharacterBody3D).get_slide_collision_count():
			var c: Object = (e as CharacterBody3D).get_slide_collision(i).get_collider()
			s += ", touches %s" % run.path_of(c)
	for b: Node in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and b.is_inside_tree() and b.global_position.distance_squared_to(at) < 64.0 and b.linear_velocity.length() + b.angular_velocity.length() * 2.0 > 30.0:
			s += ", near %s %.0f kg speed %v turning %.0f" % [b.name, b.mass, b.linear_velocity.snappedf(0.1), b.angular_velocity.length()]
	return s

func _swept() -> void:
	for id: int in _solids.keys():
		var s: Array = _solids[id]
		var b: Variant = s[0]
		if not is_instance_valid(b):
			_solids.erase(id)
			continue
		var by_hand: bool = b is AnimatableBody3D or (b.freeze and b.freeze_mode == RigidBody3D.FREEZE_MODE_KINEMATIC)
		if not by_hand or not b.is_inside_tree() or b.collision_layer == 0:
			s[1] = null
			continue
		var at: Vector3 = b.global_position
		# A wagon that enters and is put in its place within the same tick shows only by its speed.
		var way: float = at.distance_to(s[1]) if s[1] != null else 0.0
		if b is RigidBody3D:
			way = maxf(way, b.linear_velocity.length() / 60.0)
		if way > SWEEP:
			run.note("a solid is moved far in one tick and shoves what it touches", at, "%s %.0f m" % [run.path_of(b), way])
		s[1] = at

func _loose() -> void:
	var n := 0
	for b in get_tree().get_nodes_in_group(&"loose"):
		n += 1
		if b is RigidBody3D:
			_body(b, "a loose thing")
	most_loose = maxi(most_loose, n)

## Told once for each body: what is out falls on for minutes.
func _gone(b: RigidBody3D) -> bool:
	var known := b.has_meta(&"play_gone")
	b.set_meta(&"play_gone", true)
	return known

func _body(b: RigidBody3D, what: String) -> void:
	# Where its weight is: the origin of a piece of a building can be metres away from it.
	var at := b.to_global(b.center_of_mass)
	if not at.is_finite() or not b.linear_velocity.is_finite():
		run.note(what + "'s place or speed is no number", Vector3.ZERO, run.path_of(b))
	elif at.y < DEEP:
		if _gone(b): return
		run.note(what + " fell through the ground", at, run.path_of(b))
	elif Vector2(at.x, at.z).length() > OUT * 1.42 and not b.is_in_group(&"train"):
		if _gone(b): return
		run.note(what + " is outside the field", at, run.path_of(b))
	elif b.linear_velocity.length() > FAST:
		run.note(what + " goes over %d m/s" % FAST, at, "%s %.0f m/s" % [run.path_of(b), b.linear_velocity.length()])

func _robots(dt: float) -> void:
	for r: Node3D in Game.robots():
		var at := r.global_position
		var what := "a %s" % str(r.get(&"hud_name")).to_lower()
		if not at.is_finite():
			run.note(what + "'s place is no number", Vector3.ZERO)
			continue
		if at.y < DEEP:
			run.note(what + " fell through the ground", at)
		if Vector2(at.x, at.z).length() > OUT * 1.42 or at.y > 260.0:
			run.note(what + " left the block", at)
		if r.get(&"hull01") == null and not r.has_method(&"hull01"):
			run.note(what + " has no hull01()", at)
		var was: Array = _still.get(r.get_instance_id(), [at, 0.0])
		if at.distance_to(was[0]) > 1.0 or float(r.get(&"stun_left") if r.get(&"stun_left") != null else 0.0) > 0.0:
			was = [at, 0.0]
		else:
			was[1] += dt
			if was[1] > 25.0 and was[1] - dt <= 25.0:
				run.note(what + " has not moved for 25 seconds", at)
		_still[r.get_instance_id()] = was
