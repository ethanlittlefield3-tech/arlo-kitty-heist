class_name PlayBot
extends Node
## Plays the exo with the real buttons (`Input.action_press`), so everything between the button
## and the blow is tried. It aims by turning the eye at a speed a hand could manage. It is no good
## player on purpose: it changes its mind, misses and mashes.

const TURN := 7.0             ## Radians a second.
const BUTTONS: Array[StringName] = [&"jump", &"thrust", &"grapple", &"pile", &"plate", &"palm", &"tether", &"puck", &"resonator", &"reel_in", &"reel_out", &"cut"]
## What it can have in mind. A run may allow only some.
const PLANS: Array[StringName] = [&"ram", &"jabs", &"swing_at", &"shield", &"car", &"tether", &"puck", &"resonator", &"palm", &"slam", &"wander", &"mash"]

var run: PlayRun
var on := false
var plans: Array[StringName] = PLANS.duplicate()
var enemy: Node3D
var plan: StringName = &""
var plan_t := 0.0
var used := {}                ## plan -> times picked
var stuck_at: Array[Vector3] = []

var _held := {}               # action -> seconds left (INF: until let go)
var _step := 0
var _look := Vector3.INF
var _spot := Vector3.ZERO
var _was_at := Vector3.ZERO
var _still := 0.0
var _side := 1.0
var _free_t := 0.0

func _init() -> void:
	process_physics_priority = -(1 << 18)

func _physics_process(dt: float) -> void:
	for a: StringName in _held.keys():
		_held[a] -= dt
		if _held[a] <= 0.0:
			_held.erase(a)
			Input.action_release(a)
	if not on or not is_instance_valid(Game.exo) or not Game.exo.is_inside_tree() or get_tree().paused:
		return
	if Game.exo.get(&"alive") == false:
		rest()
		return
	_unstick(dt)
	plan_t -= dt
	if plan == &"" or plan_t <= 0.0:
		_pick()
	if _free_t > 0.0:
		_free_t -= dt
	else:
		_play(dt)
	if _look.is_finite():
		turn_to(_look, dt)

# --- hands ------------------------------------------------------------------

func press(action: StringName, secs := 0.06) -> void:
	if not _held.has(action):
		Input.action_press(action)
	_held[action] = secs

func let_go(action: StringName) -> void:
	if _held.has(action):
		_held.erase(action)
		Input.action_release(action)

func holds(action: StringName) -> bool:
	return _held.has(action)

## Lets go of everything.
func rest() -> void:
	for a: StringName in _held:
		Input.action_release(a)
	_held.clear()
	stick(Vector2.ZERO)
	plan = &""

## x right, y forward.
func stick(v: Vector2) -> void:
	for p in [[&"move_right", v.x], [&"move_left", -v.x], [&"move_forward", v.y], [&"move_back", -v.y]]:
		if p[1] > 0.01:
			Input.action_press(p[0], minf(p[1], 1.0))
		elif Input.is_action_pressed(p[0]):
			Input.action_release(p[0])

func eye_at() -> Vector3:
	return Game.exo.global_position + Vector3.UP * 2.12

## Turns toward a point; answers how many radians are left.
func turn_to(at: Vector3, dt: float, speed := TURN) -> float:
	var eye: Object = Game.exo.get(&"eye")
	if eye == null:
		return 0.0
	var d := at - eye_at()
	if d.length() < 0.05:
		return 0.0
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	eye.yaw = rotate_toward(eye.yaw, yaw, speed * dt)
	eye.pitch = clampf(move_toward(eye.pitch, pitch, speed * dt), -1.5, 1.5)
	return absf(angle_difference(eye.yaw, yaw)) + absf(eye.pitch - pitch)

func aim_left(at: Vector3) -> float:
	var eye: Object = Game.exo.get(&"eye")
	return (-(eye.basis_now() as Basis).z).angle_to(at - eye_at()) if eye else 0.0

## The stick toward a point in the world, whatever way the eye looks.
func walk_to(at: Vector3, how := 1.0) -> void:
	var d := at - Game.exo.global_position
	d.y = 0.0
	if d.length() < 0.4:
		stick(Vector2.ZERO)
		return
	var eye: Object = Game.exo.get(&"eye")
	var yaw: float = eye.yaw if eye else 0.0
	var l := Basis(Vector3.UP, -yaw) * d.normalized()
	stick(Vector2(l.x, -l.z) * how)

# --- head -------------------------------------------------------------------

func _unstick(dt: float) -> void:
	var at := Game.exo.global_position
	if at.distance_to(_was_at) > 0.8 or _look == Vector3.INF:
		_was_at = at
		_still = 0.0
		return
	if not (Input.is_action_pressed(&"move_forward") or Input.is_action_pressed(&"move_back") or Input.is_action_pressed(&"move_left") or Input.is_action_pressed(&"move_right")):
		return
	_still += dt
	if _still > 1.2 and _free_t <= 0.0:
		# Any way out: turn aside, hop, burst.
		_side = -1.0 if run.rng.randf() < 0.5 else 1.0
		stick(Vector2(_side, run.rng.randf_range(-1.0, 0.4)).normalized())
		press(&"jump", 0.25)
		if run.rng.randf() < 0.5:
			press(&"thrust")
		_free_t = 0.5
	if _still > 9.0:
		run.note("the exo is stuck: nine seconds of running, jumping and thrusting do not move it", at)
		stuck_at.append(at)
		_still = 0.0
		var p := run.street()
		run.put(p[run.rng.randi() % p.size()] + Vector3.UP * 0.2)

func _pick() -> void:
	for a in BUTTONS:
		let_go(a)
	_step = 0
	enemy = nearest_robot()
	var can := plans.duplicate()
	if enemy == null:
		can = can.filter(func(p: StringName) -> bool: return p in [&"wander", &"mash", &"car", &"resonator", &"tether"])
		if can.is_empty():
			can = [&"wander"]
	plan = can[run.rng.randi() % can.size()]
	used[plan] = used.get(plan, 0) + 1
	plan_t = run.rng.randf_range(4.0, 9.0)
	var a := run.rng.randf() * TAU
	_spot = Game.exo.global_position + Vector3(cos(a), 0, sin(a)) * run.rng.randf_range(15, 60)
	_spot = Vector3(clampf(_spot.x, -110, 110), 0, clampf(_spot.z, -110, 110))
	_side = -1.0 if run.rng.randf() < 0.5 else 1.0

func nearest_robot() -> Node3D:
	var best: Node3D
	var d := INF
	for r: Node3D in Game.robots():
		var l := r.global_position.distance_to(Game.exo.global_position) * run.rng.randf_range(0.8, 1.25)
		if l < d:
			d = l
			best = r
	return best

func heart(r: Node3D) -> Vector3:
	if r.has_method(&"weak_points"):
		var w: Variant = r.call(&"weak_points")
		if (w is Array or w is PackedVector3Array) and w.size() > 0 and w[0] is Vector3:
			return w[0]
	return r.call(&"center") if r.has_method(&"center") else r.global_position + Vector3.UP * 1.2

func loose_near(kg_from: float, kg_to: float, far := 45.0) -> RigidBody3D:
	var best: RigidBody3D
	var d := far
	for b in get_tree().get_nodes_in_group(&"loose"):
		if b is RigidBody3D and b.mass >= kg_from and b.mass <= kg_to:
			var l: float = b.global_position.distance_to(Game.exo.global_position)
			if l < d and l > 2.5:
				d = l
				best = b
	return best

func _play(dt: float) -> void:
	var me := Game.exo.global_position
	if plan != &"wander" and plan != &"mash" and not is_instance_valid(enemy):
		enemy = nearest_robot()
	var foe := heart(enemy) if is_instance_valid(enemy) else _spot + Vector3.UP * 4.0
	var gap := me.distance_to(foe)
	match plan:
		&"wander":
			_look = _spot + Vector3.UP * 6.0
			walk_to(_spot)
			if me.distance_to(Vector3(_spot.x, me.y, _spot.z)) < 4.0:
				plan_t = 0.0
			if run.rng.randf() < dt * 0.8:
				press(&"grapple", run.rng.randf_range(0.5, 2.0))
			if run.rng.randf() < dt * 1.2:
				press(&"jump", 0.2)
			if run.rng.randf() < dt * 0.5:
				press(&"thrust")
		&"mash":
			_look = foe if run.rng.randf() < 0.7 else _look
			if run.rng.randf() < dt * 8.0:
				press(BUTTONS[run.rng.randi() % BUTTONS.size()], run.rng.randf_range(0.03, 1.2))
			if run.rng.randf() < dt * 3.0:
				stick(Vector2.from_angle(run.rng.randf() * TAU))
		&"jabs":
			_close_in(foe, gap, 2.2, dt)
			if gap < 4.5 and not holds(&"pile") and run.rng.randf() < dt * 6.0:
				press(&"pile", 0.05)
		&"ram":
			_close_in(foe, gap, 3.0, dt)
			if gap < 30.0 and _step == 0:
				press(&"pile", 60.0)
				_step = 1
			elif _step == 1 and gap < 9.0 and aim_left(foe) < 0.12:
				let_go(&"pile")
				_step = 0
		&"slam":
			_look = foe
			walk_to(foe)
			if _step == 0 and gap < 16.0:
				press(&"jump", 0.3)
				_step = 1
			elif _step == 1 and not holds(&"jump"):
				press(&"jump", 0.3)
				press(&"pile", 60.0)
				_step = 2
			elif _step == 2:
				_look = Vector3(foe.x, me.y - 6.0, foe.z)
				if Vector2(foe.x - me.x, foe.z - me.z).length() < 2.5 or Game.exo.get(&"velocity").y < -14.0:
					let_go(&"pile")
					_step = 0
		&"swing_at":
			_look = foe if _step == 0 else foe
			walk_to(foe)
			if not holds(&"grapple") and aim_left(foe) < 0.06 and gap < 65.0:
				press(&"grapple", run.rng.randf_range(0.6, 2.5))
			if gap < 6.0:
				let_go(&"grapple")
				press(&"pile", 0.5)
		&"shield":
			_look = foe
			walk_to(foe, 0.6 if gap > 9.0 else 0.0)
			if not holds(&"plate"):
				press(&"plate", run.rng.randf_range(1.0, 3.5))
		&"car":
			var b := loose_near(150.0, 6000.0) if _step == 0 else null
			if _step == 0:
				if b == null:
					plan_t = 0.0
					return
				_look = b.global_position
				walk_to(b.global_position)
				if aim_left(_look) < 0.05 and me.distance_to(_look) < 50.0:
					press(&"grapple", 4.0)
					_step = 1
			elif _step == 1:
				_look = foe
				walk_to(foe, 0.5)
				if run.rng.randf() < dt * 0.6:
					press(&"pile", 1.2)
				if not holds(&"grapple"):
					plan_t = 0.0
		&"tether":
			if _step == 0:
				_look = foe
				if aim_left(foe) < 0.05:
					press(&"tether")
					_step = 1
					var b := loose_near(300.0, 1e9)
					_spot = b.global_position if b else me + Vector3(_side * 12.0, 7.0, 14.0)
			elif _step == 1:
				_look = _spot
				if aim_left(_spot) < 0.05 and not holds(&"tether"):
					press(&"tether", 1.5)
					_step = 2
			else:
				_look = foe
				walk_to(foe, 0.5)
				if run.rng.randf() < dt * 0.7:
					press(&"reel_in")
				if run.rng.randf() < dt * 0.15:
					press(&"cut")
		&"puck":
			_look = foe + Vector3.UP * gap * 0.08
			walk_to(foe, 0.4)
			if aim_left(_look) < 0.08 and not holds(&"puck") and run.rng.randf() < dt * 1.5:
				press(&"puck", 0.1 if run.rng.randf() < 0.6 else 0.8)
		&"resonator":
			if _step == 0:
				var h := Phys.ray(Game.exo, eye_at(), eye_at() + Vector3(cos(plan_t * 3.0), 0.1, sin(plan_t * 3.0)) * 35.0, Layers.WORLD)
				if h:
					_spot = h.position
					_step = 1
			else:
				_look = _spot
				if aim_left(_spot) < 0.06 and _step == 1:
					press(&"resonator")
					_step = 2
				elif _step == 2:
					walk_to(_spot, -1.0)
		&"palm":
			var b := loose_near(20.0, 900.0, 18.0)
			if _step == 0:
				if b:
					_look = b.global_position
					if aim_left(_look) < 0.1:
						press(&"palm", run.rng.randf_range(0.6, 2.0))
						_step = 1
				else:
					_look = foe
					press(&"palm", 1.5)
					_step = 1
			else:
				_look = foe
				if not holds(&"palm"):
					_step = 0

## Runs, bursts, jumps and hooks its way to within `near` metres.
func _close_in(at: Vector3, gap: float, near_m: float, dt: float) -> void:
	_look = at
	if gap > near_m:
		walk_to(at)
	else:
		stick(Vector2(_side, 0.0))
	if gap > 14.0 and run.rng.randf() < dt * 0.7:
		press(&"thrust")
	if (at.y > Game.exo.global_position.y + 4.0 or gap > 25.0) and aim_left(at) < 0.08 and not holds(&"grapple") and run.rng.randf() < dt * 1.5:
		press(&"grapple", run.rng.randf_range(0.5, 1.6))
	if run.rng.randf() < dt * 0.6:
		press(&"jump", 0.2)
