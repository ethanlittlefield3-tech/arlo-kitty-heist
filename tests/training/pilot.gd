class_name CoursePilot
extends RefCounted
## Flies the exo through a row of rings the way a good player might: it looks for something to
## hook, works out where that swing would throw it, and lets go when that is through the ring.
## It proves that a course can be flown and tells about how long it takes.
##   exo.brain = pilot.think

const G := 27.0               ## m/s2 while it coasts: 25 up, 29 down.
const TURN := 9.0             ## Radians a second its eye turns.
const LOOKS := 2.4            ## Seconds of swing it thinks ahead.

var exo: Exo
var goals: Array[Dictionary] = []      ## {at, way, r}
var next := 0
var tries := {}                        ## what it did, counted
var debug := false

var _state: StringName = &"free"       ## free, hook, swing
var _anchor := Vector3.ZERO
var _look := Vector3.ZERO
var _look_hook := false                ## keep looking at the hook (all pull) or at the ring (a swing)
var _aimed := false
var _t := 0.0
var _left := 0.0
var _think := 0.0
var _jump_t := 0.0
var _burst_t := 0.0
var _stuck := 0.0
var _far := INF
var _climb := false
var _down := false                     ## on its way off a roof
var _edge := Vector3.ZERO

func _init(e: Exo) -> void:
	exo = e

func think(inp: ExoInput, dt: float) -> void:
	inp.clear()
	if next >= goals.size():
		return
	var goal: Dictionary = goals[next]
	var at: Vector3 = goal.at
	var p := exo.chest()
	var v := exo.velocity
	_t += dt
	_think -= dt
	_jump_t -= dt
	_burst_t -= dt
	# Not getting anywhere: anything else will do.
	var d := p.distance_to(at)
	if d < _far - 1.0:
		_far = d
		_stuck = 0.0
	else:
		_stuck += dt
	match _state:
		&"free": _free(inp, goal, p, v)
		&"hook":
			_look = _anchor
			# Looks first, then presses: the hook bites what is under the crosshair right then.
			if not _aimed:
				_aimed = exo.eye.forward().angle_to(_anchor - exo.eye.eye_now()) < 0.03
				if _aimed:
					_t = 0.0
			inp.grapple = _aimed
			if exo.grapple.state == ExoGrapple.State.HELD:
				_state = &"swing"
				_t = 0.0
			elif _t > 0.75 or exo.grapple.state == ExoGrapple.State.HAULING:
				_state = &"free"
		&"swing":
			inp.grapple = true
			_look = _anchor if _look_hook or _t < 0.1 else at
			if exo.grapple.state != ExoGrapple.State.HELD:
				_state = &"free"
				inp.grapple = false
			elif _climb:
				_look = _anchor
				if exo.grapple.hanging or _t > 3.0:
					inp.jump = exo.grapple.hanging
					inp.grapple = false
					_climb = false
					_state = &"free"
					_think = 0.3
			else:
				# The same sum again from where it really is: let go when waiting does not make it better.
				var on := swing(p, v, _anchor, goal, _look_hook, true)
				var c := coast(p, v + lift(v), goal)
				var off: float = c.t + c.turn + maxf(0.0, c.miss - goal.r * 0.5) * 0.7
				if not _open(p, v + lift(v), minf(c.t, 1.5)):
					off += 20.0
				if _t > 0.12 and off <= on.cost or _t > 2.6 or exo.grapple.hanging:
					if exo.grapple.hanging:
						inp.jump = true
					inp.grapple = false
					_state = &"free"
					_think = 0.05
	_turn(dt)
	if inp.thrust:
		return
	var push := stick(p, v, at)
	if _down:
		push = Vector3(_edge.x - p.x, 0, _edge.z - p.z).normalized()
	var l := Basis(Vector3.UP, -exo.eye.yaw) * push
	inp.move = Vector2(l.x, -l.z).limit_length()

## Where the stick points, in the world: always toward the ring, and across the way it flies.
func stick(p: Vector3, v: Vector3, at: Vector3) -> Vector3:
	var flat := Vector3(at.x - p.x, 0, at.z - p.z)
	var hv := Vector3(v.x, 0, v.z)
	var want := flat.normalized()
	if hv.length() > 9.0 and flat.length() > 2.0:
		var side := want - hv.normalized() * want.dot(hv.normalized())
		want = (side * 3.0 + want * 0.4).limit_length(1.0)
	return want

## `rings`: [where, the way through, radius] each.
func course(rings: Array) -> void:
	goals.clear()
	next = 0
	for i in rings.size():
		var g := {at = rings[i][0], way = (rings[i][1] as Vector3).normalized(), r = rings[i][2]}
		if i + 1 < rings.size():
			g.then = rings[i + 1][0]
		goals.append(g)

func passed() -> void:
	next += 1
	_down = false
	_far = INF
	_stuck = 0.0
	_think = 0.0

func _count(what: String) -> void:
	tries[what] = tries.get(what, 0) + 1

func _free(inp: ExoInput, goal: Dictionary, p: Vector3, v: Vector3) -> void:
	var at: Vector3 = goal.at
	_look = at
	# On a roof with the ring below: over the nearest edge, best on the side it is flown at from.
	if not _down and exo.on_foot and p.y > at.y + 5.0:
		_edge = _way_off(p, at - (goal.way as Vector3) * 12.0)
		_down = _edge.is_finite()
		if _down:
			_count("off a roof")
	if _down:
		_down = p.y > _edge.y - 3.0 and Vector2(_edge.x - p.x, _edge.z - p.z).length() > 1.5
		_look = Vector3(_edge.x, p.y - 3.0, _edge.z)
		if exo.on_foot and Vector2(v.x, v.z).length() < 3.0 and _jump_t <= 0.0:
			inp.jump = true          # something low stands in the way
			_jump_t = 0.5
		return
	if exo.on_foot and absf(at.y - p.y) < goal.r * 0.85 and _floor_to(p, at):
		return                      # just run through
	var now := coast(p, v, goal)
	if not exo.on_foot and now.miss < goal.r * 0.6 and now.t < 2.5 and _open(p, v, now.t):
		return
	if _think > 0.0:
		return
	_think = 0.12
	var best := {}
	var best_cost := INF
	# Hook something.
	for c in _hooks(p, at):
		for hook_look in [false, true]:
			var s := swing(p, v, c, goal, hook_look)
			var cost: float = s.cost + (0.0 if s.miss < goal.r * 0.6 else 6.0)
			if cost < best_cost:
				best_cost = cost
				best = {do = &"hook", at = c, look = hook_look, t = s.hold, miss = s.miss}
	# Jump again.
	if (exo.on_foot or exo.air_jumps > 0) and _jump_t <= 0.0:
		var up := 9.8 if exo.on_foot else maxf(v.y * 0.35, 0.0) + 11.2
		var flat := Vector3(at.x - p.x, 0, at.z - p.z).normalized()
		var vj := Vector3(v.x, up, v.z) + (flat * 4.5 if not exo.on_foot else Vector3.ZERO)
		var c := coast(p, vj, goal)
		var cost: float = c.t + c.turn + maxf(0.0, c.miss - goal.r * 0.5) * 0.7 + (0.0 if c.miss < goal.r * 0.6 else 6.0) + 0.2
		if exo.on_foot:
			cost -= 1.5             # nothing starts on foot
		if cost < best_cost:
			best_cost = cost
			best = {do = &"jump"}
	# Burst straight at it.
	if exo.charges >= 1.0 and _burst_t <= 0.0:
		var to := (at - p)
		var way := (to + Vector3.UP * minf(to.length() * 0.12, 5.0)).normalized()
		var c := coast(p + way * 3.4, way * 18.0, goal)
		var cost: float = c.t + c.turn + 0.3 + maxf(0.0, c.miss - goal.r * 0.5) * 0.7 + (0.0 if c.miss < goal.r * 0.6 else 6.0)
		if cost < best_cost and _open(p, way * 18.0, minf(c.t, 1.0)):
			best_cost = cost
			best = {do = &"burst", way = way}
	if _stuck > 1.6:
		# Up a wall near the ring first: from there everything is easier.
		_stuck = 0.0
		var high := Vector3.INF
		var good := INF
		for c in _hooks(p, at):
			var cost := absf(c.y - at.y - 7.0) * 1.5 + Vector2(c.x - at.x, c.z - at.z).length() + randf() * 8.0
			if cost < good:
				good = cost
				high = c
		if high.is_finite():
			_count("climb")
			_state = &"hook"
			_aimed = false
			_climb = true
			_anchor = high
			_t = 0.0
			return
	if best.is_empty():
		inp.jump = true
		_jump_t = 0.3
		return
	_count(String(best.do))
	if debug:
		print("  %s ring %d at %s v %s: %s" % [best.do, next + 1, p.snapped(Vector3.ONE * 0.1), v.snapped(Vector3.ONE * 0.1), best])
	match best.do:
		&"hook":
			_state = &"hook"
			_aimed = false
			_climb = false
			_anchor = best.at
			_look_hook = best.look
			_left = best.t
			_t = 0.0
		&"jump":
			inp.jump = true
			_jump_t = 0.28
			_think = 0.1
		&"burst":
			_look = p + best.way * 20.0
			exo.eye.yaw = atan2(-best.way.x, -best.way.z)
			exo.eye.pitch = asin(clampf(best.way.y, -1.0, 1.0))
			inp.move = Vector2(0, 1)
			inp.thrust = true
			_burst_t = 0.45
			_think = 0.18

## Points worth hooking: a fan of rays up and toward the ring.
func _hooks(p: Vector3, at: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var from := exo.eye.eye_now()
	var yaw := atan2(-(at.x - p.x), -(at.z - p.z))
	var space := exo.get_world_3d().direct_space_state
	for a in range(-84, 85, 14):
		for up: float in [-12.0, -3.0, 6.0, 15.0, 26.0, 38.0, 52.0, 70.0]:
			var b := Basis(Vector3.UP, yaw + deg_to_rad(a)) * Basis(Vector3.RIGHT, deg_to_rad(up))
			var q := PhysicsRayQueryParameters3D.create(from, from - b.z * 68.0, Layers.WORLD, [exo.get_rid()])
			var r := space.intersect_ray(q)
			if r and from.distance_to(r.position) > 7.0 and r.position.y > p.y - 14.0 and r.normal.y < 0.5:
				out.append(r.position)
	return out

## The nearest place where the roof under it ends, with nothing high in between; INF for none.
func _way_off(p: Vector3, side: Vector3) -> Vector3:
	var space := exo.get_world_3d().direct_space_state
	var from := p + Vector3.UP * 0.6
	var best := Vector3.INF
	var least := INF
	for i in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		for far in range(2, 42, 2):
			var to := from + way * far
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD, [exo.get_rid()])):
				break
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 7.0, Layers.WORLD, [exo.get_rid()])):
				continue
			var cost := far + Vector2(to.x - side.x, to.z - side.z).length() * 0.7
			if cost < least:
				least = cost
				best = to + way * 3.0
			break
	return best

## There is floor all the way there.
func _floor_to(p: Vector3, at: Vector3) -> bool:
	var space := exo.get_world_3d().direct_space_state
	var flat := Vector3(at.x, p.y, at.z)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(p, flat, Layers.WORLD, [exo.get_rid()])):
		return false
	var n := ceili(p.distance_to(flat) / 3.0)
	for i in n:
		var q := p.lerp(flat, (i + 1.0) / n)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + Vector3.DOWN * 3.2, Layers.WORLD, [exo.get_rid()])):
			return false
	return true

func lift(v: Vector3) -> Vector3:
	return Vector3.UP * 2.6 if v.length() > 9.0 and v.y > -8.0 else Vector3.ZERO

## Let go here: how far past the middle of the ring does it come, and when.
func coast(p: Vector3, v: Vector3, goal: Dictionary) -> Dictionary:
	var n: Vector3 = goal.way
	var a := -0.5 * G * n.y
	var b := v.dot(n)
	var c := (p - (goal.at as Vector3)).dot(n)
	var t := INF
	if absf(a) < 0.01:
		t = -c / b if absf(b) > 0.01 else INF
	else:
		var q := b * b - 4.0 * a * c
		if q >= 0.0:
			for s in [-1.0, 1.0]:
				var x: float = (-b + s * sqrt(q)) / (2.0 * a)
				if x > 0.0 and x < t:
					t = x
	if t <= 0.0 or t > 4.0:
		return {miss = 60.0, t = 4.0, turn = 1.0}
	var hit := p + v * t + Vector3.DOWN * 0.5 * G * t * t
	var off := hit - (goal.at as Vector3)
	var side := maxf(0.0, Vector2(off.x, off.z).length() - 3.0 * t * t)
	var turn := 0.0
	if goal.has("then"):
		var out := v + Vector3.DOWN * G * t
		var to := (goal.then as Vector3) - (goal.at as Vector3)
		turn = 0.5 * (1.0 - Vector2(out.x, out.z).normalized().dot(Vector2(to.x, to.z).normalized())) + clampf((9.0 - out.length()) * 0.1, 0.0, 0.8)
	return {miss = Vector2(side, off.y).length(), t = t, turn = turn}

func _open(p: Vector3, v: Vector3, t: float) -> bool:
	var space := exo.get_world_3d().direct_space_state
	var was := p
	for i in 4:
		var s := t * (i + 1) / 4.0
		var to := p + v * s + Vector3.DOWN * 0.5 * G * s * s
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(was, to, Layers.WORLD, [exo.get_rid()])):
			return false
		was = to
	return true

## Plays a swing on this hook in the head: the best moment to let go, and what that gives.
func swing(p0: Vector3, v0: Vector3, hook: Vector3, goal: Dictionary, look_hook: bool, bitten := false) -> Dictionary:
	var dt := 1.0 / 30.0
	var tune := exo.tune
	var fly := 0.0
	var p := p0
	var v := v0
	var n := (hook - p).normalized()
	var rope := exo.grapple.rope
	var reel := exo.grapple.reeling
	if not bitten:
		fly = p0.distance_to(hook) / tune.hook_speed + absf(angle_difference(exo.eye.yaw, atan2(-(hook.x - p0.x), -(hook.z - p0.z)))) / TURN
		if not exo.on_foot:
			p = p0 + v0 * fly + Vector3.DOWN * 0.5 * G * fly * fly
			v = v0 + Vector3.DOWN * G * fly
		n = (hook - p).normalized()
		v += n * maxf(0.0, tune.tug - maxf(0.0, v.dot(n)) * 0.4)
		rope = p.distance_to(hook)
		reel = 1.0
	var best := {cost = INF, miss = 60.0, hold = 0.6}
	var space := exo.get_world_3d().direct_space_state
	var was := p
	var t := 0.0
	var i := 0
	while t < LOOKS:
		t += dt
		i += 1
		n = (hook - p).normalized()
		var dist := p.distance_to(hook)
		if dist < tune.hang + 0.6:
			break
		var look := n if look_hook else ((goal.at as Vector3) - p).normalized()
		var want := 1.0 if t < 0.16 and not bitten else smoothstep(0.25, 0.78, look.dot(n))
		reel = move_toward(reel, want, dt * 6.0)
		if v.dot(n) < tune.pull_cap:
			v += n * tune.pull * reel * dt
		v -= (v - n * v.dot(n)) * (1.7 * reel * dt)
		var wish := stick(p, v, goal.at)
		v += (wish - n * wish.dot(n)) * tune.swing_push * (1.0 - reel * 0.5) * dt
		v.y -= tune.gravity * lerpf(1.0, 0.3, reel) * dt
		rope = minf(rope, dist)
		if (hook - (p + v * dt)).length() > rope:
			var out := -v.dot(n)
			if out > 0.0:
				var before := v.length()
				v += n * out
				var kept := v.length()
				if kept > 1.0:
					v *= lerpf(kept, before, 0.55) / kept
		p += v * dt
		if i % 4 == 0:
			if p.y < 2.0 or space.intersect_ray(PhysicsRayQueryParameters3D.create(was, p, Layers.WORLD, [exo.get_rid()])):
				break
			was = p
		if t > 0.15:
			var c := coast(p, v + lift(v), goal)
			var cost: float = fly + t + c.t + c.turn + maxf(0.0, c.miss - goal.r * 0.5) * 0.7
			if c.miss > 25.0:
				# It does not come by at all: at least get nearer, and with speed that way.
				var to := (goal.at as Vector3) - p
				cost = fly + t + to.length() / maxf(4.0, v.dot(to.normalized())) + 3.0 + absf(to.y) * 0.05
			if cost < best.cost:
				best = {cost = cost, miss = c.miss, hold = t}
	return best

func _turn(dt: float) -> void:
	var d := _look - exo.eye.eye_now()
	if d.length() < 0.05:
		return
	exo.eye.yaw = rotate_toward(exo.eye.yaw, atan2(-d.x, -d.z), TURN * dt)
	exo.eye.pitch = clampf(rotate_toward(exo.eye.pitch, atan2(d.y, Vector2(d.x, d.z).length()), TURN * dt), -1.5, 1.5)
