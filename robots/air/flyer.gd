class_name Flyer
extends Robot
## What the four robots of the air share: where they want to go, the way round the houses, where the
## player is and will be, and whose turn it is to attack.
##
## A brain says what it wants (`fly_to`, `fly_at`, `brake`, `face`); `_move` makes a wished change of
## speed of it, and the kind's own `_thrust` and `_turn` make forces of that: rotors, gas, wings. So
## whatever pulls on one of them pulls against real lift.

## How far out and how high they go: the block with its force field.
static var arena := AABB(Vector3(-112.0, 0.0, -112.0), Vector3(224.0, 90.0, 224.0))

# What a kind sets in `_init`.
## Its most lift, in its own weights.
var lift := 2.4
## m/s2 it can change its speed with, sideways and up or down.
var agility := 9.0
var climb := 7.0
## m/s it sinks with while it stands open.
var sags := 5.0
## How hard it goes for the speed it wants: m/s2 for each m/s that is missing.
var gain := 2.0
## Metres from its middle to where it would touch, and where that middle is on the core.
var reach := 3.0
var middle := Vector3.ZERO
## Not lower than this over the ground while it cruises.
var lowest := 6.0
## Radians a second.
var turn_rate := 2.0
## It works out `control` and `flung` by itself.
var steers_itself := false

## One opening and all that comes of it (the blow, the swing, the crash, the fall) costs it at most
## this share of its hull. It counts anew when it was in step for a second. 1: no such limit.
var chain_most := 1.0

# How it is doing.
## 0..1: how well it holds itself in the air. Nothing on the grapple's hook, back within a second.
var control := 1.0
## It can see the player. Looked up a few times a second.
var sight := false
## Seconds that it stays where it is while it is out cold, instead of sinking to the street: free
## play's robots that are asleep.
var dozes := 0.0
## What the brain wants: metres a second, and the way its front should point.
var want_vel := Vector3.ZERO
var want_dir := Vector3.FORWARD

## Yaw and pitch of the ways it tries when the straight one is shut.
const _FLY_WAYS: Array[Vector2] = [Vector2(0.45, 0.0), Vector2(-0.45, 0.0), Vector2(0.9, 0.0), Vector2(-0.9, 0.0),
	Vector2(1.4, 0.0), Vector2(-1.4, 0.0), Vector2(2.0, 0.0), Vector2(-2.0, 0.0), Vector2(0.0, 0.7), Vector2(0.0, 1.3)]
const _FLY_LOOK := 7           ## ticks between two looks for a way

var _fly_wait := 0
var _fly_goal := Vector3.INF
var _fly_dir := Vector3.ZERO   # the way round; ZERO: straight on
var _fly_side := 1.0           # the side it goes round on, so it does not change its mind half way
var _fly_near := INF           # the closest it came on this way round, and when
var _fly_near_at := 0
var _fly_probe: PhysicsShapeQueryParameters3D
var _fly_eye := randf() * 0.15
var _stood := 9.0              # seconds in step without a break or a hard blow
var _hull_was := 0.0


func _init() -> void:
	super()
	_fly_side = 1.0 if randf() < 0.5 else -1.0


func _ready() -> void:
	super()
	react.walks = false


func _ready_robot() -> void:
	super()
	want_dir = -global_basis.z


# --- for the brain -------------------------------------------------------------------------


## Flies there, round what stands in the way. True when it is closer than `slack`.
func fly_to(point: Vector3, speed: float, slack := 3.0) -> bool:
	var me := core.global_position
	point = point.clamp(arena.position, arena.end)
	var to := point - me
	var d := to.length()
	if d < 0.05:
		want_vel = Vector3.ZERO
		return true
	# As fast as it can still stop from.
	var fast := minf(speed, minf(d * 1.2, sqrt(1.6 * agility * d)))
	want_vel = to / d * fast
	if d < slack:
		_fly_dir = Vector3.ZERO
		return true
	_fly_wait -= 1
	if _fly_wait <= 0 or _fly_goal.distance_squared_to(point) > 16.0:
		_fly_wait = _FLY_LOOK
		_fly_goal = point
		_fly_dir = _way_round(me + core.global_basis * middle, to / d, d, speed)
	if _fly_dir != Vector3.ZERO:
		want_vel = _fly_dir * speed
	return false


## At this speed, whatever is there.
func fly_at(v: Vector3) -> void:
	want_vel = v


func brake() -> void:
	want_vel = Vector3.ZERO


## Which way its front should point.
func face(dir: Vector3) -> void:
	want_dir = dir


## The middle of what it is after.
func aim_point() -> Vector3:
	return target.global_position + Vector3.UP * 1.3 if is_instance_valid(target) else center()


func target_velocity() -> Vector3:
	return Phys.velocity_at(target, target.global_position) if is_instance_valid(target) else Vector3.ZERO


## Where to aim so that something at `speed` meets a target that goes on like this. `drop` is what
## pulls the thing down on its way, m/s2.
func lead(from: Vector3, speed: float, drop := 0.0) -> Vector3:
	var p := aim_point()
	var v := target_velocity()
	var t := from.distance_to(p) / maxf(speed, 1.0)
	t = from.distance_to(p + v * t) / maxf(speed, 1.0)
	return p + v * t + Vector3.UP * 0.5 * drop * t * t


## The height of the ground, a roof or a bridge below a place.
func ground_at(p: Vector3) -> float:
	var r := Phys.ray(self, p, p + Vector3.DOWN * 200.0, Layers.WORLD)
	return r.position.y if r else 0.0


## Nothing that stands is between the two.
func clear(a: Vector3, b: Vector3) -> bool:
	return Phys.ray(self, a, b, Layers.WORLD).is_empty()


## The same for its eyes: a pane of glass hides nobody, and the first shot takes it out.
func sees(a: Vector3, b: Vector3) -> bool:
	var from := a
	for n in 6:
		var r := Phys.ray(self, from, b, Layers.WORLD)
		if r.is_empty():
			return true
		var w := r.collider as BreakBody
		if w == null or w.house == null or int(r.shape) >= w.el.size() or w.house.role[w.el[r.shape] >> 6] != Breakable.GLASS:
			return false
		from = (r.position as Vector3) + (b - a).normalized() * 0.15
	return false


## No house within `free` metres of a place: it can be there.
func fits(at: Vector3, free: float) -> bool:
	var q := _fly_ball(free)
	q.transform.origin = at
	q.motion = Vector3.ZERO
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## How far a ball `thick` metres wide on each side gets, up to `far`. A ray goes in at any window.
func room_to(from: Vector3, way: Vector3, far: float, thick: float) -> float:
	var q := _fly_ball(thick)
	q.transform.origin = from
	q.motion = way * far
	return get_world_3d().direct_space_state.cast_motion(q)[0] * far


## What the target lost.
func hurt_target(amount: float, kind: StringName, at: Vector3, dir: Vector3, push_ := 0.0) -> float:
	return Hit.deal(target, Hit.make(kind, amount, at, dir, self, self, push_)) if is_instance_valid(target) else 0.0


# --- to fill in ----------------------------------------------------------------------------


## Makes forces of a wished change of speed (m/s2, without its weight). Called every tick, also
## while it hangs on the hook: `control` says how much it may do.
func _thrust(accel: Vector3, _dt: float) -> void:
	core.apply_central_force(((accel + Vector3.UP * _gravity()) * core.mass).limit_length(lift * core.mass * _gravity() * control))


## Turns it toward `want_dir`.
func _turn(_dt: float) -> void:
	pass


# --- the tick ------------------------------------------------------------------------------


func _physics_process(dt: float) -> void:
	if not dead:
		_fly_eye -= dt
		if _fly_eye <= 0.0 and is_instance_valid(core):
			_fly_eye = 0.15
			sight = is_instance_valid(target) and sees(core.global_position, aim_point())
		var hard := hull < _hull_was - max_hull * 0.2
		_hull_was = hull
		_stood = 0.0 if hard or is_open() or is_hauled or flung else _stood + dt
		if chain_most < 1.0 and _stood > 1.0:
			hull_floor = hull - max_hull * chain_most if hull01() > NEARLY_DONE else -INF
	super(dt)


func _move(dt: float) -> void:
	if not steers_itself:
		control = move_toward(control, 0.0 if is_hauled else 1.0, dt * (9.0 if is_hauled else 1.0))
		flung = is_hauled or control < 0.6
	var want := want_vel * react.pace
	dozes = maxf(dozes - dt, 0.0)
	if stun_left > 0.0 and not is_hauled:
		want = _reel() if out_cold() else Vector3.ZERO
	var grip := 1.0
	if stun_left <= 0.0 and is_open() and not is_hauled:
		want = _falter(want)
		grip = 0.5
	var a := (want - core.linear_velocity) * gain
	var flat := Vector3(a.x, 0.0, a.z).limit_length(agility * grip)
	_thrust(Vector3(flat.x, clampf(a.y, -climb, climb), flat.z), dt)
	_turn(dt)


## It cannot hold itself up there: stunned, and not just asleep.
func out_cold() -> bool:
	return stun_left > 0.0 and dozes <= 0.0


## Out cold it sinks until it nearly touches the street and staggers about there: low enough for
## somebody who has no hook left.
func _reel() -> Vector3:
	var me := core.global_position
	var t := Engine.get_physics_frames() / 60.0
	return Vector3(sin(t * 2.3) * 1.3, clampf((ground_at(me) + reach * 0.4 + 1.6 - me.y) * 1.4, -6.0, 3.0), cos(t * 1.7) * 1.3)


## Out of step (`open_up`) it lurches about and loses height, down into reach of somebody who stands
## in the street. That is how a flyer shows it, and what makes the moment worth something.
func _falter(want: Vector3) -> Vector3:
	var me := core.global_position
	var t := Engine.get_physics_frames() / 60.0
	return Vector3(want.x * 0.3 + sin(t * 5.3) * 1.5, clampf((ground_at(me) + reach * 0.4 + 2.2 - me.y) * 1.3, -sags, 1.0), want.z * 0.3 + cos(t * 4.1) * 1.5)


## m/s2 it has to hold itself up against.
func _gravity() -> float:
	return 12.0


# --- the way round -------------------------------------------------------------------------


## ZERO: straight on. Else the best of a dozen ways: the shortest that is open, with what is behind it
## looked at too. It keeps to one side of a house, and tries the other when it gets no nearer.
func _way_round(me: Vector3, ahead: Vector3, d: float, speed: float) -> Vector3:
	var wide := reach + 0.4
	if not fits(me, wide):
		return _way_out(me, ahead, wide)
	var far := minf(d, clampf(speed * 1.3, 8.0, 22.0) + reach)
	if room_to(me, ahead, far, wide) > far - 0.3:
		_fly_near = INF
		return Vector3.ZERO
	var now := Engine.get_physics_frames()
	if d < _fly_near - 1.0:
		_fly_near = d
		_fly_near_at = now
	elif now - _fly_near_at > 240:
		_fly_side = -_fly_side
		_fly_near = d
		_fly_near_at = now
	var goal := me + ahead * d
	var flat := Vector3(ahead.x, 0.0, ahead.z)
	if flat.length_squared() < 0.04:
		flat = -core.global_basis.z * Vector3(1, 0, 1)
	flat = flat.normalized()
	var across := flat.cross(Vector3.UP)
	var best := Vector3.UP
	var least := INF
	for w in _FLY_WAYS:
		var way := flat.rotated(Vector3.UP, w.x)
		way = (way * cos(w.y) + Vector3.UP * (sin(w.y) + (clampf(ahead.y, -0.35, 0.35) if w.y == 0.0 else 0.0))).normalized()
		var open := room_to(me, way, far, wide)
		if open < 1.5:
			continue
		var there := me + way * open
		var cost := open + there.distance_to(goal)
		if open < far - 0.3:
			cost += 5.0 + (far - open)
		if not clear(there, goal):
			cost += 7.0
		if w.x != 0.0 and signf(w.x) != _fly_side:
			cost += 9.0
		if there.y > arena.end.y:
			cost += 60.0
		if cost < least:
			least = cost
			best = way
	if absf(best.dot(across)) > 0.1:
		_fly_side = -signf(best.dot(across))
	return best


## A wall is nearer than it is wide: it is in a gap, under a roof, between two floors. First of all it
## goes where there is room for all of it.
func _way_out(me: Vector3, ahead: Vector3, wide: float) -> Vector3:
	var thin := wide * 0.6
	while thin > 0.5 and not fits(me, thin):
		thin *= 0.6
	var best := Vector3.UP
	var most := -INF
	for i in 14:
		var way := Vector3.UP if i == 12 else Vector3.DOWN
		if i < 12:
			var a := TAU * i / 12.0
			way = Vector3(cos(a), [0.0, 0.45, -0.3][(i + _fly_wait) % 3], sin(a)).normalized()
		var open := room_to(me, way, 14.0, thin)
		var there := me + way * maxf(open - 0.3, 0.0)
		var good := open * 0.5 + 4.0 * way.dot(ahead) + 3.0 * way.dot(_fly_dir)
		# How soon there is room.
		for t: float in [0.35, 0.65, 1.0]:
			if open > 2.0 and fits(me.lerp(there, t), wide):
				good += 22.0 - 14.0 * t
				break
		if good > most:
			most = good
			best = way
	return best


func _fly_ball(wide: float) -> PhysicsShapeQueryParameters3D:
	if _fly_probe == null:
		_fly_probe = PhysicsShapeQueryParameters3D.new()
		_fly_probe.shape = SphereShape3D.new()
		_fly_probe.collision_mask = Layers.WORLD
	(_fly_probe.shape as SphereShape3D).radius = wide
	return _fly_probe
