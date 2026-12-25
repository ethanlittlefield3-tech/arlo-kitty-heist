class_name ExoGrapple
extends Node
## The hook on the left forearm, for everything where the exo itself moves.
## Hold the button: the hook flies, bites and holds. Look at the hook and the cable reels you in;
## look past it, where you want to go, and it only holds: you swing. Let go to fly.
## When it bites something the exo can swing round itself, the gadgets' Haul takes over.

enum State { READY, FLYING, HELD, HAULING, BACK }

const MASK := Layers.WORLD | Layers.LOOSE | Layers.ROBOTS | Layers.SHOTS | Layers.FIELD
const EDGE := 3.4                    ## metres: a wall that ends this close over the hook is climbed
const ARMS := 2.35                   ## so high over the feet the arms are sure to get an edge
const FROM := 14.0                   ## metres from the hook at which the way over the edge begins
const FULL := 6.0                    ## and where it counts in full

var exo: Exo
var state := State.READY
var grip: RefCounted                 ## a Grip (gadgets), or the plain one below
var haul: Node                       ## the gadgets' Haul, when it is there
var rope := 0.0                      ## metres of cable that are out
var reeling := 0.0                   ## 0 swings, 1 reels
var taut := 0.0                      ## 0 to 1, for sound and the arm
var hanging := false                 ## arrived: holding on at the hook
var can := false                     ## something is in range under (or near) the crosshair
var can_hit := {}
var hook_at := Vector3.ZERO          ## where the hook is drawn
var hook_dir := Vector3.FORWARD

var _t := 0.0
var _fly_time := 0.0
var _from := Vector3.ZERO
var _miss := false
var _wait := 0.0
var _asked := false                  ## the button is down and has not fired yet
var _back_from := Vector3.ZERO
var _loop: Object
var _strain: Object
var _face := Vector3.ZERO            ## the hooked surface's normal, in its body's own space
var _on: Node3D
var _lift := Vector3.ZERO            ## it holds on this far from the hook: over it is an edge
var _held := Vector3.ZERO            ## the part of that which counted a tick ago

func holding() -> bool:
	return state == State.HELD

func out() -> bool:
	return state != State.READY

## Something hangs on the cable: the pile button is for winding it up, and the hook is not free.
func hauling() -> bool:
	return state == State.HAULING or (haul != null and haul.call(&"is_active"))

## What hangs on the cable, or null.
func hangs() -> Node3D:
	if not hauling():
		return null
	var g: Grip = haul.get(&"grip") if haul != null and haul.call(&"is_active") else grip
	return g.body if g != null and is_instance_valid(g.body) else null

func anchor() -> Vector3:
	return grip.pos() if grip != null and grip.alive() else hook_at

## Close to the hook: the arms look for an edge to go over.
func holds(thing: Node) -> bool:
	return state == State.HELD and is_instance_valid(_on) and is_instance_valid(thing) \
		and (_on == thing or (Phys.receiver(_on) != null and Phys.receiver(_on) == Phys.receiver(thing)))

func arriving() -> bool:
	return state == State.HELD and exo.chest().distance_to(anchor()) < 4.2 and reeling > 0.2

func gravity() -> float:
	return 0.0 if hanging else lerpf(1.0, 0.3, reeling)

## Which way the cable leans the head: -1 left, 1 right.
func lean(right: Vector3) -> float:
	if state != State.HELD or hanging:
		return 0.0
	return clampf((anchor() - exo.chest()).normalized().dot(right), -1.0, 1.0) * (1.0 - reeling * 0.55)

func tick(dt: float) -> void:
	_wait -= dt
	if exo._pressed(&"grapple"):
		_asked = true
	elif not exo.inp.grapple:
		_asked = false
	_look()
	match state:
		State.READY:
			if _asked and _wait <= 0.0 and exo.alive and not hauling():
				_fire()
		State.FLYING:
			_fly(dt)
		State.HELD:
			if not exo.inp.grapple:
				let_go(&"release")
			elif not grip.alive():
				_torn_off()
			elif haul != null and grip.is_haulable():
				_start_haul()                    # torn loose, or thrown out of step: now it comes to him
			elif (grip.vel() as Vector3).length() > exo.tune.carry:
				let_go(&"lost")                  # it shoots off or whirls: the hook slips out
			else:
				_pull(dt)
		State.HAULING:
			if not exo.inp.grapple:
				_throw(&"throw")
			elif not haul.call(&"is_active"):
				_go_back(&"lost")
			_follow_haul()
		State.BACK:
			_t += dt
			hook_at = _back_from.lerp(exo.hand_l.global_position, clampf(_t / _fly_time, 0.0, 1.0))
			if _t >= _fly_time:
				state = State.READY
				exo.free_l(&"grapple")

# --- finding something ------------------------------------------------------

func _look() -> void:
	if state != State.READY:
		can = false
		return
	can_hit = find()
	can = not can_hit.is_empty()

## What the hook would bite right now.
func find() -> Dictionary:
	var from := exo.eye.eye_now()
	var f := exo.eye.forward()
	var best := exo.ray(from, from + f * exo.tune.hook_range, MASK)
	if _good(best):
		return best
	best = {}
	# Nothing right under the crosshair: a near miss on an edge still counts. The street does not.
	var b := exo.eye.basis_now()
	for ring: Vector2 in [Vector2(1.6, 6), Vector2(3.4, 8)]:
		for i in int(ring.y):
			var a := TAU * i / ring.y
			var d := (f + (b.x * cos(a) + b.y * sin(a)) * tan(deg_to_rad(ring.x))).normalized()
			var r := exo.ray(from, from + d * exo.tune.hook_range, MASK)
			if not _good(r) or (r.normal.y > 0.7 and r.position.y < exo.global_position.y + 0.5 and not Phys.movable(r.collider)):
				continue
			if best.is_empty() or r.distance < best.distance:
				best = r
		if not best.is_empty():
			break
	return best

func _good(r: Dictionary) -> bool:
	return not r.is_empty() and r.distance > 2.2 and is_instance_valid(r.collider) and not r.collider.has_meta(&"no_hook") \
		and r.collider.collision_layer & Layers.FIELD == 0      # it stops the hook and gives it no hold

func _fire() -> void:
	_asked = false
	state = State.FLYING
	_t = 0.0
	_from = exo.hand_l.global_position
	hook_at = _from
	exo.claim_l(&"grapple")
	_miss = can_hit.is_empty()
	if _miss:
		grip = null
		hook_dir = exo.eye.forward()
		_fly_time = 0.2
	else:
		grip = _grip(can_hit)
		hook_dir = (can_hit.position - _from).normalized()
		_fly_time = maxf(0.05, _from.distance_to(can_hit.position) / exo.tune.hook_speed)
	exo.grapple_fired.emit()
	exo.eye.push(Vector3(-0.15, 0.1, 0.5), Vector3(0.35, 0.12, 0.2))
	Fx.play(&"grapple_fire", _from, 1.0, hook_dir)

func _fly(dt: float) -> void:
	_t += dt
	if not exo.inp.grapple and _t > 0.05 and _miss:
		_go_back(&"missed")
		return
	if _miss:
		hook_at = _from + hook_dir * exo.tune.hook_speed * _t
		if _t < 0.16:
			# Fired a moment too early: what comes under the crosshair now is what was meant.
			var late := find()
			if not late.is_empty():
				can_hit = late
				grip = _grip(late)
				_miss = false
				_from = hook_at if hook_at.distance_to(late.position) < _from.distance_to(late.position) else _from
				_fly_time = maxf(0.03, _from.distance_to(late.position) / exo.tune.hook_speed)
				hook_dir = (late.position - _from).normalized()
				_t = 0.0
				return
		if _t >= _fly_time:
			exo.grapple_missed.emit()
			Fx.play(&"grapple_miss", hook_at, 1.0, hook_dir)
			_go_back(&"missed")
		return
	if not grip.alive():
		_go_back(&"lost")
		return
	var to: Vector3 = grip.pos()
	var k := clampf(_t / _fly_time, 0.0, 1.0)
	hook_at = _from.lerp(to, k)
	hook_dir = (to - _from).normalized()
	if k >= 1.0:
		_bite()

func _bite() -> void:
	var at: Vector3 = grip.pos()
	hook_at = at
	Fx.play(&"grapple_hit", at, 1.0, can_hit.get("normal", Vector3.UP))
	exo.grapple_bit.emit(at, can_hit.get("normal", Vector3.UP), can_hit.get("collider"))
	if not exo.inp.grapple:
		_go_back(&"release")                     # a tap: it bites and comes back
		return
	if haul != null:
		# On its feet the suit is the stronger one: a cracked part of a wall comes to it. A sound
		# one pulls the suit up, or nobody would get off the street.
		if exo.on_foot and grip.call(&"comes_out"):
			var piece: RefCounted = grip.call(&"rip", exo.chest() - at)
			if piece != null:
				grip = piece
		if grip.call(&"is_haulable"):
			_start_haul()
			return
	state = State.HELD
	_t = 0.0
	hanging = false
	_on = can_hit.get("collider") as Node3D
	_face = _on.global_basis.inverse() * (can_hit.normal as Vector3) if _on != null else Vector3.ZERO
	reeling = 1.0
	_lift = _edge_over(at, can_hit.normal)
	_held = _up_to_the_edge(at)
	at += _held
	rope = exo.chest().distance_to(at)
	var n := (at - exo.chest()).normalized()
	var v := exo.velocity - (grip.vel() as Vector3)
	exo.velocity += n * maxf(0.0, exo.tune.tug - maxf(0.0, v.dot(n)) * 0.4)
	if exo.on_foot and n.y > -0.2:
		exo.velocity.y = maxf(exo.velocity.y, 3.2)
		exo._leave_floor()
	exo.eye.push(n * 0.0, Vector3(-0.5, 0.0, 0.0))
	_loop = Fx.loop(&"grapple_reel", exo.hand_l)
	_strain = Fx.loop(&"grapple_strain", exo.hand_l)

# --- something hangs on the cable -------------------------------------------

func _start_haul() -> void:
	state = State.HAULING
	hanging = false
	reeling = 0.0
	_hush()
	haul.call(&"begin", grip)

## The wall gave way under the pull: what came out of it hangs on the hook now.
func _torn_off() -> void:
	var piece: RefCounted = grip.call(&"again", exo) if haul != null else null
	if piece != null and piece.call(&"is_haulable"):
		exo.air_jumps = exo.tune.air_jumps
		grip = piece
		_start_haul()
	else:
		let_go(&"lost")

## Let go of it. Wound up, it stays on the cable for the rest of its round, until it flies the way
## the pilot looks. Whatever else hangs there with no button held is let go of too: the piece that is
## left when the thing broke on that round, or what only then came out of its seat.
func _throw(kind: StringName) -> void:
	if haul.get(&"state") != Haul.Is.SEND:
		var line: Object = haul.get(&"cable")
		haul.call(&"release")
		if line != null and haul.get(&"cable") == null:
			line.set(&"a", null)                     # cut: or the old cable stops the throw this very tick
	if not haul.call(&"is_active"):
		_go_back(kind)

func _follow_haul() -> void:
	var held: RefCounted = haul.get(&"grip")
	if held != null and held.call(&"alive"):
		grip = held
		hook_at = held.call(&"pos")
	taut = haul.get(&"tension")

# --- holding on -------------------------------------------------------------

func _pull(dt: float) -> void:
	_t += dt
	hook_at = grip.pos()
	var a := hook_at + _up_to_the_edge(hook_at)
	var av: Vector3 = grip.vel()
	var to := a - exo.chest()
	var dist := maxf(to.length(), 0.01)
	var n := to / dist
	var tune := exo.tune
	var want := smoothstep(0.25, 0.78, exo.eye.forward().dot(n))
	if _t < 0.16:
		want = 1.0                                   # the first tug always comes
	if Controls.down(&"reel_in") and not exo.brain.is_valid():
		want = 1.0
	reeling = move_toward(reeling, want, dt * 6.0)
	var rel := exo.velocity - av
	var closing := rel.dot(n)
	hanging = (dist < tune.hang + 0.45 and reeling > 0.35) or (hanging and dist < tune.hang + 1.2)
	if hanging:
		# Arrived: the arm holds the suit at the hook. Jump throws it off again.
		var err := _perch(a) - exo.chest()
		rel = rel.lerp(err * 9.0, 1.0 - exp(-14.0 * dt))
		exo.velocity = av + rel
	else:
		if closing < tune.pull_cap:
			exo.velocity += n * tune.pull * reeling * dt
			_strain_wall(-n * tune.pull * reeling * tune.mass, dt)
		# On the way in, what goes past the hook dies away; in a swing nothing does.
		var past := rel - n * closing
		exo.velocity -= past * (1.7 * reeling * dt)
		if exo.wish != Vector3.ZERO:
			var along := exo.wish - n * exo.wish.dot(n)
			exo.velocity += along * tune.swing_push * (1.0 - reeling * 0.5) * dt
	if _loop:
		_loop.set(&"level", clampf(closing / 25.0, 0.0, 1.0) * reeling)

## Where the chest hangs: close against a wall just under the hook, so the arms can reach an edge
## over it, or straight below a hook in a ceiling.
func _perch(a: Vector3) -> Vector3:
	var face := facing()
	if absf(face.y) < 0.5 and face != Vector3.ZERO:
		return a + Vector3(face.x, 0.0, face.z).normalized() * (exo.tune.radius + 0.22) + Vector3.DOWN * 0.45
	if face.y >= 0.5:
		return a + Vector3.UP * (exo.tune.height * 0.6 + 0.1)
	return a + Vector3.DOWN * exo.tune.hang

## When the wall ends a little over the hook, somebody who hooked it there wants to be on top. So
## the suit is pulled up that much further, to where the arms get the edge. The same for a hook in
## the underside of something, close to its rim. Answers how far, from the hook; zero for no edge.
func _edge_over(at: Vector3, normal: Vector3) -> Vector3:
	if normal.y > 0.5:
		return Vector3.ZERO
	var way := -Vector3(normal.x, 0.0, normal.z)
	var back := 0.0
	if normal.y < -0.5:
		way = Vector3(at.x - exo.global_position.x, 0.0, at.z - exo.global_position.z)
		for far: float in [0.4, 0.9, 1.5]:
			var rim := at - way.normalized() * far
			if exo.ray(rim + Vector3.DOWN * 0.2, rim + Vector3.UP * EDGE).is_empty():
				back = far
				break
		if back == 0.0:
			return Vector3.ZERO
	if way.length() < 0.1:
		return Vector3.ZERO
	way = way.normalized()
	for deep: float in [0.15, 0.5]:
		var on := at + way * (deep - back * 0.5)
		var top := exo.ray(on + Vector3.UP * EDGE, on)
		if top.is_empty() or top.normal.y < 0.8:
			continue
		# Inside a wall of many blocks a ray finds edges that are none: over a real one it is free.
		var free := Vector3(at.x, top.position.y + 0.35, at.z) - way * (0.5 + back)
		if not exo.ray(free, free + way * (deep + back + 0.9)).is_empty() or not exo.fits(top.position + Vector3.UP * 0.05 + way * 0.3):
			continue
		if back > 0.0:
			_face = _on.global_basis.inverse() * -way
		return Vector3.UP * maxf(top.position.y - at.y + 0.45 + exo.tune.height * 0.6 - ARMS, 0.0) - way * back
	return Vector3.ZERO

## How much of that counts now: nothing in a swing or from far away, where a hook under an edge pulls
## like any other, all of it for somebody who looks at the hook and has nearly arrived.
func _up_to_the_edge(at: Vector3) -> Vector3:
	if _lift == Vector3.ZERO:
		return _lift
	return _lift * (reeling * (1.0 - smoothstep(FULL, FROM, exo.chest().distance_to(at))))

## The hooked surface's normal now (it may be a robot that turns).
func facing() -> Vector3:
	return (_on.global_basis * _face).normalized() if is_instance_valid(_on) else Vector3.ZERO

## The cable never gets longer. Runs last, just before the suit moves: whatever pulls outward is
## bent round the hook, and most of that speed is kept, so a fall turns into a swing.
func constrain(dt: float) -> void:
	if state == State.HAULING:
		# After the legs had their say: a car going round leans on a suit that stands, too. Only
		# more than its own weight lifts it: less would take the feet off the ground every other tick.
		var lean_on := (haul.get(&"pull_on_exo") as Vector3) / exo.tune.mass
		if exo.on_foot and lean_on.y < exo.tune.gravity:
			lean_on.y = 0.0
		exo.velocity += lean_on * dt
		return
	if state != State.HELD or hanging or grip == null or not grip.alive():
		taut = move_toward(taut, 0.0, dt * 5.0)
		return
	var c := exo.chest()
	var h: Vector3 = grip.pos()
	var a := h + _up_to_the_edge(h)
	var av: Vector3 = grip.vel()
	var dist := c.distance_to(a)
	if _lift != Vector3.ZERO:
		rope += dist - c.distance_to(h + _held)      # the point moves, and that alone is no pull
		_held = a - h
	rope = clampf(minf(rope, dist), exo.tune.hang, exo.tune.hook_range * 1.2)
	if not exo.on_foot and exo.velocity.y < 4.0:
		# Close to the street: wind in a little, so a swing clears the ground instead of dragging.
		var low := exo.ray(exo.global_position + Vector3.UP * 0.4, exo.global_position + Vector3.DOWN * 1.6 + exo.velocity * 0.12, Layers.WORLD)
		if not low.is_empty() and low.normal.y > 0.6 and a.y > c.y + 4.0:
			rope = maxf(exo.tune.hang, rope - 7.0 * dt)
	var n := (a - c) / maxf(dist, 0.01)
	var rel := exo.velocity - av
	var next := (a + av * dt) - (c + exo.velocity * dt)
	var over := next.length() - rope
	if over <= 0.0:
		taut = move_toward(taut, 0.25, dt * 5.0)
		return
	var out := -rel.dot(n)
	var before := rel.length()
	if out > 0.0:
		rel += n * out
		var kept := rel.length()
		if kept > 1.0:
			rel *= lerpf(kept, before, 0.55) / kept
	rel += n * minf(over / dt * 0.5, 14.0)
	exo.velocity = av + rel
	var force := clampf(out, 0.0, 60.0) * exo.tune.mass / dt
	taut = move_toward(taut, clampf(0.35 + force / 90000.0, 0.0, 1.0), dt * 9.0)
	if _strain:
		_strain.set(&"level", taut)
	_strain_wall(-n * force, dt)

## The wall feels the pull too (newtons, toward the suit): a cracked part comes loose.
func _strain_wall(force: Vector3, dt: float) -> void:
	if grip.has_method(&"strain"):
		grip.call(&"strain", force, dt, exo)

func leap() -> void:
	var look := exo.eye.forward()
	var flat := Vector3(look.x, 0.0, look.z).normalized()
	if hanging:
		var n := facing()
		var away := flat if flat.dot(n) > -0.2 else (Vector3(n.x, 0.0, n.z).normalized() * 0.8 + flat * 0.1).normalized()
		exo.velocity = (grip.vel() as Vector3) + away * 9.0 + Vector3.UP * (exo.tune.leap + 1.5)
	else:
		exo.velocity += Vector3.UP * exo.tune.leap + flat * 3.0
	let_go(&"leap")

## release, leap, mantle, slam, ram, finish, lost, dead, respawn
func let_go(kind: StringName) -> void:
	if state == State.HAULING:
		if kind in [&"dead", &"respawn"]:
			haul.call(&"drop")                       # he is down: it falls, it does not fly
			_go_back(kind)
		else:
			_throw(kind)
		return
	if state != State.HELD:
		if state == State.FLYING:
			_go_back(kind)
		return
	exo.air_jumps = exo.tune.air_jumps
	if kind == &"release" and not hanging:
		var sp := exo.velocity.length()
		if sp > 9.0 and exo.velocity.y > -8.0:
			exo.velocity.y += 2.6                      # a small lift, so letting go feels like being thrown
	_go_back(kind)
	Fx.play(&"grapple_release", exo.hand_l.global_position, clampf(exo.velocity.length() / 20.0, 0.3, 1.5))

func _go_back(kind: StringName) -> void:
	state = State.BACK
	hanging = false
	reeling = 0.0
	_t = 0.0
	_back_from = hook_at
	_fly_time = clampf(exo.hand_l.global_position.distance_to(hook_at) / 260.0, 0.06, 0.22)
	_wait = 0.05
	exo.grapple_let_go.emit(kind)
	_hush()

func _hush() -> void:
	for l: Object in [_loop, _strain]:
		if l:
			l.call(&"stop")
	_loop = null
	_strain = null

func hud_state() -> Dictionary:
	var s: StringName = &"ready"
	match state:
		State.FLYING: s = &"flying"
		State.HELD: s = &"hooked"
		State.HAULING: s = &"hauling"
		State.BACK: s = &"wait"
	var kg := 0.0
	if can and not can_hit.is_empty() and is_instance_valid(can_hit.collider):
		var m := Phys.mass(can_hit.collider)
		kg = 0.0 if m == INF else m
	return {state = s, can = can, at = can_hit.get("position", hook_at) if can else hook_at, kg = kg, pull = taut}

func _grip(hit: Dictionary) -> RefCounted:
	if ResourceLoader.exists("res://gadgets/grip.gd"):
		return (load("res://gadgets/grip.gd") as GDScript).call(&"from_hit", hit)
	return PlainGrip.new(hit)

## Until the gadgets are there: a point on a body.
class PlainGrip extends RefCounted:
	var body: Node3D
	var local := Vector3.ZERO

	func _init(hit: Dictionary) -> void:
		body = hit.collider
		local = body.global_transform.affine_inverse() * (hit.position as Vector3)

	func alive() -> bool:
		return is_instance_valid(body) and body.is_inside_tree()

	func pos() -> Vector3:
		return body.global_transform * local

	func vel() -> Vector3:
		if body is AnimatableBody3D:
			return PhysicsServer3D.body_get_state(body.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		return Phys.velocity_at(body, pos())
