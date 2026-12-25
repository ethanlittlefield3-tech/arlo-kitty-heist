class_name PlayWatch
extends Node
## Looks at the world while somebody plays and writes down what can never be right: a place that
## is no number, something under the ground or far outside the field, an exo inside a wall, a
## robot that is alive and does nothing, too much awake.

const OUT := 175.0            ## Metres from the middle: well past the field.
const DEEP := -4.0
const FAST := 220.0           ## m/s. Nothing in the game should go this fast.

var run: PlayRun
var _t := 0
var _inside := 0
var _still := {}              # robot id -> [place, seconds]
var most_loose := 0
var most_nodes := 0

func _init() -> void:
	process_physics_priority = 1 << 18
	process_mode = Node.PROCESS_MODE_ALWAYS

func _physics_process(dt: float) -> void:
	if get_tree().paused:
		return
	_t += 1
	_exo()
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
	if v.length() > 90.0:
		run.note("the exo goes over 90 m/s", at, "%.0f m/s" % v.length())
	# The middle of the body in something solid for a third of a second.
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at + Vector3.UP * 1.2
	q.collision_mask = Layers.WORLD
	var hit := e.get_world_3d().direct_space_state.intersect_point(q, 1)
	_inside = 0 if hit.is_empty() else _inside + 1
	if _inside == 20:
		run.note("the exo is inside something solid", at, run.path_of(hit[0].collider))

func _loose() -> void:
	var n := 0
	for b in get_tree().get_nodes_in_group(&"loose"):
		n += 1
		if b is RigidBody3D:
			_body(b, "a loose thing")
	most_loose = maxi(most_loose, n)

func _body(b: RigidBody3D, what: String) -> void:
	# Where its weight is: the origin of a piece of a building can be metres away from it.
	var at := b.to_global(b.center_of_mass)
	if not at.is_finite() or not b.linear_velocity.is_finite():
		run.note(what + "'s place or speed is no number", Vector3.ZERO, run.path_of(b))
	elif at.y < DEEP:
		run.note(what + " fell through the ground", at, run.path_of(b))
	elif Vector2(at.x, at.z).length() > OUT * 1.42 and not b.is_in_group(&"train"):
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
