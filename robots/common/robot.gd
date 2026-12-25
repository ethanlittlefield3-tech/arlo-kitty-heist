class_name Robot
extends Node3D
## What every robot of BREACH is: a hull, a set of parts (`RobotPart`), a target, and the ways
## the world gets at it. Ground and air robots build on this and fill in the `_` functions.
##
## Each physics tick: every part reads what was done to it (`measure`), then `_brain`, `_move`
## and `_pose` run, then every part's servo moves it to its `goal`.
##
## The Robot node follows its core, so `global_position` is where the robot is.

signal hurt_taken(hit: Hit)
## Just before a part lets go.
signal part_broken(part: RobotPart)
signal stunned(seconds: float)
## Something threw it out of step: for a moment it can't guard itself (see "an opening" below).
signal opened(why: StringName, seconds: float)
## The opening is over: used by a heavy blow, or the time is up.
signal closed_up(used: bool)
## A taut cable caught its legs, or it fell over something.
signal tripped(at: Vector3, dir: Vector3, power: float)
## Anything that touches a part harder than its `touch_min`, before `_part_hit` deals with it.
signal touched(part: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float)
signal died(hit: Hit)

@export var hud_name := "ROBOT"
@export var max_hull := 300.0
## How big it is, for effects: 0.5 small, 1 Bulwark, 4 Landlord.
@export var size := 1.0

var hull := 300.0
## No blow takes it below this for now (flyer.gd: `chain_most`).
var hull_floor := -INF
var dead := false
## True once it has seen the player.
var alert := false
var core: RobotPart
## In the order they were added: a holder comes before what it holds.
var parts: Array[RobotPart] = []
var target: Node3D
## Seconds it still does nothing.
var stun_left := 0.0
## Seconds its opening still lasts, and what made it: trip, down, stun, guard, jam, tied ...
var open_left := 0.0
var open_why := &""
## The grapple swings it: it goes limp.
var is_hauled := false
## It is not steering itself (swung, thrown, falling): crashes hurt it and what it hits.
var flung := false
var mass_total := 0.0
## 0..1, what the weak spots shine with. `_glow_extra` is added for warnings.
var glow := 1.0
## What it does about what is done to it: cables, rubble, walls in its way (robots/react).
var react: RobotReact
## How heavy it looks while it does all that: sway, flinch, sag, fall (motion/).
var motion: RobotMotion

var _by_id: Dictionary[StringName, RobotPart] = {}
var _hooks: Dictionary[RobotPart, Array] = {}
var _glow_sent := -1.0
var _wreck := 0.0
var _flash := 0.0
var _crash_at := -99            # physics frame it last crashed into something
var _crash_points := 0.0
var _wave_at := -1              # physics frame of the last wave that reached it
var _wave_by := 0
var _wave_kind: StringName = &""
var _wave_paid := 0.0           # what its hull lost by that one
var _down_used := false         # it lies there, and its opening has been used
var _spent := 0.0               # seconds after the big blow in which nothing opens it again
var _was_open := false
var _wary := 0.0
var _from_pile := false         # the stun that comes now is the piledriver's own
var _sent_v := Vector3.ZERO     # how its body went into the step, and where its middle was
var _sent_w := Vector3.ZERO
var _sent_at := Vector3.ZERO


func _init() -> void:
	add_to_group(&"robots")


func _ready() -> void:
	_build()
	hull = max_hull
	for p in parts:
		p.snap(global_transform * _rest_of(p))
	_ready_robot()
	react = RobotReact.of(self)
	add_child(react)
	motion = RobotMotion.of(self)


# --- to fill in ----------------------------------------------------------------------------


## Make the parts here (`add_part`). The first one is the core.
func _build() -> void:
	pass


## After the parts are in the world.
func _ready_robot() -> void:
	pass


## Think: choose what to do. Not called while stunned.
func _brain(_dt: float) -> void:
	pass


## Move the core. Called also while stunned.
func _move(_dt: float) -> void:
	pass


## Set the `goal` of the parts that animate. Parts you leave alone follow their holder.
func _pose(_dt: float) -> void:
	pass


## Something touched a part (rubble, a wall, a robot, the player) with `impulse` N s at `speed`
## m/s. Call `super` for the ordinary damage: two robots that meet hurt each other, and one that
## is thrown (`flung`) hurts itself and what it hits. Rubble (group `loose`) hurts by itself.
func _part_hit(part: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	if dead or other.is_in_group(&"loose") or other.is_in_group(&"player"):
		return
	var from_robot := other is RobotPart
	if not from_robot and not flung:
		return
	# The energy of the two coming together: impulse x speed / 2.
	var points := minf(impulse * speed * 0.5 / 3000.0, 600.0) * part.impact_scale
	if points < part.impact_min:
		return
	# One fall hurts it once, not with every part that bounces after it. What it falls on feels each.
	var now := Engine.get_physics_frames()
	var bounce := not from_robot and now - _crash_at < 27 and points < _crash_points * 1.5
	if not from_robot and not bounce:
		_crash_at = now
		_crash_points = points
	var dir := (part.global_transform * part.center_of_mass - at).normalized()
	var by: Node = other.robot if from_robot else null
	if has_meta(&"by") and is_instance_valid(get_meta(&"by")):
		by = get_meta(&"by")
	var h := Hit.make(Hit.CRUSH, points, at, dir, by, other)
	h.speed = speed
	if not bounce:
		_part_hurt(part, h)
	if not from_robot:
		var back := Hit.make(Hit.CRUSH, points, at, -dir, by if by else self, self, impulse)
		back.speed = speed
		Hit.deal(other, back)


## So much of its hull this blow leaves in any case. For what a robot does to itself: that never
## finishes it, or the player wins by standing on a roof.
func _least_hull(_hit: Hit) -> float:
	return -INF


## A part takes a hit. Returns what the hull lost.
func _part_hurt(part: RobotPart, hit: Hit) -> float:
	if dead:
		return 0.0
	# A wave reaches many of its parts in one tick. Each plate takes it, the whole robot takes it
	# once: one push, and as much as the part lost that it met worst.
	var from := hit.by.get_instance_id() if is_instance_valid(hit.by) else 0
	var again: bool = hit.radius > 0.0 and _wave_at == Engine.get_physics_frames() and _wave_by == from and _wave_kind == hit.kind
	if hit.push > 0.0 and not again:
		_push_of_blow(part, hit.dir * hit.push, hit.at)
	if hit.stun > 0.0:
		_from_pile = hit.kind == Hit.PILE or hit.kind == Hit.SPIKE
		stun(hit.stun)
		_from_pile = false
	var share := part.weak_scale if part.weak else part.armor
	if hit.radius > 2.0:
		# A wide wave finds no weak spot, that takes aim; but it goes round most armour. Not round a
		# shield: what lets next to nothing through does so here too.
		share = 1.0 if part.weak else (part.armor if part.armor < 0.25 else maxf(part.armor, 0.8))
	share = _in_the_opening(part, hit, share)
	var lost := hit.amount * share
	if hit.radius > 0.0:
		var worst := lost
		lost = maxf(lost - _wave_paid, 0.0) if again else lost
		_wave_paid = maxf(_wave_paid, worst) if again else worst
		_wave_at = Engine.get_physics_frames()
		_wave_by = from
		_wave_kind = hit.kind
	part.hp -= hit.amount
	part.set_scorch(clampf(1.0 - part.hp / part.max_hp, 0.0, 1.0))
	hull = maxf(hull - lost, minf(hull, maxf(hull_floor, _least_hull(hit))))
	var power := clampf(hit.amount / 100.0, 0.3, 3.0)
	if part.weak:
		Fx.play(&"robot_weak_hit", hit.at, power, -hit.dir)
	elif lost < hit.amount * 0.12:
		Fx.play(&"robot_blocked", hit.at, power, -hit.dir)
	else:
		Fx.play(&"robot_hit", hit.at, power, -hit.dir)
	_flash = 1.0
	hurt_taken.emit(hit)
	if hull <= 0.0:
		hit.broke = true
		die(hit)
	elif part.hp <= 0.0 and part.breaks and part != core:
		hit.broke = true
		Fx.play(&"robot_part_off", part.global_position, size, hit.dir)
		part.break_off(hit.dir * part.mass * 4.0)
	if hit.in_opening:
		_use_opening()
	return lost


## The push of a blow. It is meant for tons: a light part takes what moves it at `BLOWN_AT` m/s, and
## the robot behind it takes the rest.
const BLOWN_AT := 14.0

func _push_of_blow(part: RobotPart, impulse: Vector3, at: Vector3) -> void:
	var own := impulse.limit_length(part.mass * BLOWN_AT)
	part.push(own, at)
	if part != core and own != impulse and is_instance_valid(core):
		core.push((impulse - own) * core.mass / mass_total, at)


# --- an opening ----------------------------------------------------------------------------
# Mashing at closed armour does little. Something has to throw the robot out of step first: a trip,
# a jam, a stun, its own blow caught on the plate. Then it stands open for a moment, and one heavy
# blow goes through its armour wherever it lands. One blow for one opening.

## What a heavy blow is worth in an opening, armour or not.
const OPEN_HEAVY := 2.6
## What a quick punch is worth on a closed robot. In an opening it finds no armour, and on a glowing
## spot a little more than that, no more: else hammering away would win.
const SHUT_JAB := 0.5
const OPEN_JAB := 1.3
## Seconds after a heavy blow in an opening in which nothing opens it again.
const SHUT_AGAIN := 2.0
## From this many points on a blow of the pile is a heavy one, also when nobody marked it.
const HEAVY_BLOW := 45.0
## A stun shorter than this opens nothing.
const OPENS_FROM := 0.35
## From this weight on (kg) a robot that is in step can not be swung on the hook...
const SWING_KG := 200.0
## ...but with this share of its hull or less left it can.
const NEARLY_DONE := 0.34
## And for so long after it was swung (seconds) it does not let that happen again.
const SWING_REST := 7.0


## It stands open for a moment: a heavy blow counts OPEN_HEAVY times now, wherever it lands.
## Whatever throws a robot out of step calls this; `why` is one word for the display. Right after the
## big blow nothing opens it again (SHUT_AGAIN), or one cable would be two big blows.
func open_up(seconds: float, why: StringName) -> void:
	if dead or seconds <= 0.0 or _spent > 0.0:
		return
	var was := is_open()
	open_left = maxf(open_left, seconds)
	if not was:
		open_why = why
		_say_open(why, seconds)


func is_open() -> bool:
	return not dead and (open_left > 0.0 or (is_down() and not _down_used))


func _say_open(why: StringName, seconds: float) -> void:
	_was_open = true
	if motion == null:                 # RobotMotion shows and sounds it for as long as it lasts
		Fx.play(&"robot_open", center(), size)
	opened.emit(why, seconds)


## A blow of the pile, or a spike driven home: how much of it counts.
func _in_the_opening(part: RobotPart, hit: Hit, share: float) -> float:
	var own := hit.via == hit.by                # his fist or his body, not something he threw
	if own and hit.kind == Hit.SLAM and not hit.heavy and hit.by_player():
		return share if is_open() or hit.radius > 0.0 else share * SHUT_JAB
	var punch := hit.kind == Hit.PILE and own
	if not (punch or hit.kind == Hit.SPIKE) or not hit.by_player():
		return share
	if hit.heavy or hit.amount >= HEAVY_BLOW:
		if not is_open():
			return share
		hit.in_opening = true
		return maxf(OPEN_HEAVY, share * 1.3)
	if not punch:
		return share
	return clampf(share, 1.0, OPEN_JAB) if is_open() else share * SHUT_JAB


## One opening, one heavy blow.
func _use_opening() -> void:
	open_left = 0.0
	_down_used = is_down()
	_spent = SHUT_AGAIN
	_was_open = false
	closed_up.emit(true)


func _mind_opening(dt: float) -> void:
	open_left = maxf(open_left - dt, 0.0)
	_wary = maxf(_wary - dt, 0.0)
	_spent = maxf(_spent - dt, 0.0)
	if not is_down():
		_down_used = false
	elif _spent > 0.0:
		_down_used = true
	elif not _was_open and is_open():
		_say_open(&"down", 1.0)
	if _was_open and not is_open():
		_was_open = false
		closed_up.emit(false)


## A part was pulled harder than it can hold.
func _part_torn(part: RobotPart) -> void:
	if part == core:
		return
	Fx.play(&"robot_part_off", part.global_position, size, part.pull.normalized())
	part.break_off()


## A Resonator shakes a part, every tick, `power` 0..1. It works its way through armour.
func _shaken(part: RobotPart, at: Vector3, power: float, dt: float) -> void:
	part.hp -= power * 45.0 * dt
	part.set_scorch(clampf(1.0 - part.hp / part.max_hp, 0.0, 1.0))
	if part.hp <= 0.0 and part.breaks and part != core:
		Fx.play(&"robot_part_off", at, size)
		part.break_off(Vector3.UP * part.mass * 2.0)


## This many cables are on that part now.
func _tethered(_part: RobotPart, _count: int) -> void:
	pass


## A line or a field took hold of a part, or let it go: "grapple", "tether", "puck", "palm".
func _hooked(_part: RobotPart, _by: Node, _kind: StringName) -> void:
	pass


func _unhooked(_part: RobotPart, _by: Node, _kind: StringName) -> void:
	pass


## What dying looks like. The default is to fall over, or out of the sky, and to come apart there.
func _die(hit: Hit) -> void:
	if motion == null or not motion.go_down(hit):
		drop_dead()


# --- to call -------------------------------------------------------------------------------


## Adds a part. `rest` is its place on the holder (on the robot, for the core). `look` is a mesh,
## or an array of meshes and nodes; `shapes` is an array of shapes or [shape, transform] pairs.
## `made` is for a robot that brings its own kind of RobotPart.
func add_part(id: StringName, mass: float, on: RobotPart, rest: Transform3D, look: Variant = null, shapes: Array = [], made: RobotPart = null) -> RobotPart:
	var p := made if made else RobotPart.new()
	p.name = String(id)
	p.id = id
	p.robot = self
	p.mass = mass
	p.holder = on
	p.rest = rest
	if look is Mesh or look is Node:
		look = [look]
	if look is Array:
		for l in look:
			if l is Mesh:
				var m := MeshInstance3D.new()
				m.mesh = l
				p.add_child(m)
			elif l is Node:
				p.add_child(l)
	var middle := AABB()
	for s in shapes:
		var c := CollisionShape3D.new()
		c.shape = s if s is Shape3D else s[0]
		if not s is Shape3D:
			c.transform = s[1]
		var box: AABB = c.transform * c.shape.get_debug_mesh().get_aabb()
		middle = box if middle.size == Vector3.ZERO else middle.merge(box)
		p.add_child(c)
	p.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	p.center_of_mass = middle.get_center()
	if on == null:
		core = p
		p.hold = RobotPart.Hold.FREE
	for other in parts:
		p.add_collision_exception_with(other)
	parts.append(p)
	_by_id[id] = p
	mass_total += mass
	add_child(p)
	if p.touch_min < INF:
		p.contact_monitor = true
		p.max_contacts_reported = 6
	return p


## Null once it is gone for good: a part that came off is cleared away after a while.
func part(id: StringName) -> RobotPart:
	var p: Variant = _by_id.get(id)
	return p if is_instance_valid(p) else null


## True while that part is still on.
func has(id: StringName) -> bool:
	var p: Variant = _by_id.get(id)
	return is_instance_valid(p) and not (p as RobotPart).loose


func set_target(node: Node3D) -> void:
	target = node


func center() -> Vector3:
	return core.global_transform * core.center_of_mass if is_instance_valid(core) else global_position


func velocity() -> Vector3:
	return core.linear_velocity if is_instance_valid(core) else Vector3.ZERO


## A hit on no part in particular goes to the nearest one.
func take_hit(hit: Hit) -> float:
	return part_near(hit.at).take_hit(hit) if not dead and is_instance_valid(core) else 0.0


## It has its wits about it and nothing that keeps it busy: it can do what it wants. Ask this in
## `_move` too, not `stun_left` alone.
func can_act() -> bool:
	return stun_left <= 0.0 and not (react and react.busy)


## Ask this right before an attack begins: two robots at most attack at the same moment, on the ground
## and in the air together (`RobotTurns`). False: keep moving, and ask again. Not while it stands open.
## `close`: somebody has walked right up to it, and gets an answer whoever else is at it.
func may_attack(close := false) -> bool:
	return not is_open() and (RobotTurns.ask(self) or close)


## The attack is over, or came to nothing: the next one may.
func attack_over() -> void:
	RobotTurns.done(self)


## Water went over it: no more fire, and current finds it for a while.
func douse() -> void:
	if react:
		react.soak()


## Out of action for a moment.
func stun(seconds: float) -> void:
	if dead or seconds <= 0.0:
		return
	if stun_left <= 0.0:
		Fx.play(&"robot_stagger", center(), size)
	stun_left = maxf(stun_left, seconds)
	stunned.emit(seconds)
	if not _from_pile and seconds >= OPENS_FROM:       # or one ram, or its spike, would open it for the next
		open_up(seconds, &"stun")


## A push in N s at a place in the world, for whoever holds the robot and not one part of it.
func push(impulse: Vector3, at := Vector3.INF) -> void:
	if is_instance_valid(core):
		core.push(impulse, at)


func push_mass() -> float:
	return mass_total


## How fast its body as a whole went past that place when the last step began.
func carried_at(at: Vector3) -> Vector3:
	return _sent_v + _sent_w.cross(at - _sent_at)


## Thrown, lying there or on its way up again.
func is_down() -> bool:
	return flung or (react != null and react.feet.off())


func velocity_at(at: Vector3) -> Vector3:
	return core.velocity_at(at) if is_instance_valid(core) else Vector3.ZERO


func shake(at: Vector3, power: float, delta: float) -> void:
	if not dead and is_instance_valid(core):
		_shaken(part_near(at), at, power, delta)


## A taut cable caught its legs. `power` 0..1.
func trip(at: Vector3, dir: Vector3, power: float) -> void:
	tripped.emit(at, dir, power)
	open_up(0.8 + power, &"trip")
	stun(power * 1.5)


func hauled(on: bool) -> void:
	is_hauled = on
	if on:
		flung = true
	elif mass_total >= SWING_KG:
		_wary = SWING_REST


## The hook asks this when it bites, and again while it swings the robot: for how many seconds from
## now. INF: as long as he likes, that is anything light. A heavy one fights the hook as long as it
## is in step: it answers 0, the hook only holds, and he goes to it as to a wall. Out of step, or
## nearly done, it can be swung for a moment before it tears itself loose. And not twice in a row.
func swings_for() -> float:
	if dead or mass_total < SWING_KG:
		return INF
	if hull01() > NEARLY_DONE and (_wary > 0.0 or not is_open()):
		return 0.0
	return clampf(4.8 - mass_total / 310.0, 2.0, 4.0)


func caught_by_puck(_on: bool) -> void:
	pass


## The attached part whose middle is closest to a place.
func part_near(at: Vector3) -> RobotPart:
	var best := core
	var best_d := INF
	for p in parts:
		var d := (p.global_transform * p.center_of_mass).distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = p
	return best


## The grapple, tether, puck and palm say when they take hold of a part, so it can struggle.
func hooked(p: RobotPart, by: Node, kind: StringName) -> void:
	if not _hooks.has(p):
		_hooks[p] = []
	_hooks[p].append([by, kind])
	_hooked(p, by, kind)


func unhooked(p: RobotPart, by: Node, kind: StringName) -> void:
	if _hooks.has(p):
		# One hold of that kind, and only one: the hook and two cables may be on the same leg.
		for i in _hooks[p].size():
			if _hooks[p][i][0] == by and _hooks[p][i][1] == kind:
				_hooks[p].remove_at(i)
				break
		if _hooks[p].is_empty():
			_hooks.erase(p)
	_unhooked(p, by, kind)


func is_hooked(p: RobotPart = null) -> bool:
	return not _hooks.is_empty() if p == null else _hooks.has(p)


func die(hit: Hit = null) -> void:
	if dead:
		return
	hull = 0.0
	dead = true
	alert = false
	remove_from_group(&"robots")
	died.emit(hit)
	Fx.play(&"robot_die_small" if size < 0.8 else (&"robot_die_big" if size > 2.0 else &"robot_die"), center(), size)
	_die(hit)


## Every part lets go and becomes debris. `burst` is the speed (m/s) they fly apart with.
func drop_dead(burst := 3.0) -> void:
	dead = true
	var mid := center()
	for p in parts.duplicate():
		if not is_instance_valid(p) or p.loose:
			continue
		var away: Vector3 = (p.global_position - mid).normalized() + Vector3.UP * 0.6
		p.break_off(away * p.mass * burst * randf_range(0.6, 1.4))


# --- for the display -----------------------------------------------------------------------


func hull01() -> float:
	return clampf(hull / max_hull, 0.0, 1.0)


## The weak spots that are open right now.
func weak_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in parts:
		if p.weak and not p.loose:
			out.append(p.global_transform * p.center_of_mass)
	return out


## The nearest living robot to a place (or anything else in a group).
static func nearest(at: Vector3, tree: SceneTree, group := &"robots", within := INF) -> Node3D:
	var best: Node3D = null
	var best_d := within * within
	for n in tree.get_nodes_in_group(group):
		var d: float = n.global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = n
	return best


# --- the tick ------------------------------------------------------------------------------


func _physics_process(dt: float) -> void:
	if dead:
		if motion and motion.falling(dt):
			return
		_wreck += dt
		if _wreck > 3.0 and not parts.any(func(p: Variant) -> bool: return is_instance_valid(p)):
			queue_free()
		return
	for p in parts.duplicate():
		p.measure(dt)
		if dead:
			return
	if target != null and not is_instance_valid(target):
		target = null
	stun_left = maxf(stun_left - dt, 0.0)
	_mind_opening(dt)
	react.tick(dt)
	if dead:
		return
	if can_act():
		_brain(dt)
	_move(dt)
	if dead:
		return
	react.drive(dt)
	_feel(dt)
	_sent_v = core.linear_velocity
	_sent_w = core.angular_velocity
	_sent_at = core.global_transform * core.center_of_mass
	var next := _core_next(dt)
	for p in parts:
		if p.holder:
			p.goal = p.holder.goal * p.rest
		else:
			p.goal = next
	_pose(dt)
	motion.apply(dt)
	for p in parts.duplicate():
		if not p.loose:
			p.follow(dt)
	global_transform = Transform3D(core.global_basis.orthonormalized(), core.global_position)
	if _flash > 0.0:
		_flash = maxf(_flash - dt * 9.0, 0.0)
		for p in parts:
			p.set_flash(_flash)
	if absf(glow - _glow_sent) > 0.01:
		_glow_sent = glow
		for p in parts:
			p.set_glow(glow)


## What the parts feel is passed on to the core, so a robot is dragged by what drags its leg.
func _feel(_dt: float) -> void:
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	var mid := core.global_transform * core.center_of_mass
	for p in parts:
		if p == core or p.hold != RobotPart.Hold.SERVO or p.knock.length_squared() < 0.0025:
			continue
		var j := p.knock * p.mass
		v += j
		w += (p.global_transform * p.center_of_mass - mid).cross(j)
	if v != Vector3.ZERO:
		core.linear_velocity += v / mass_total
		core.angular_velocity += core.get_inverse_inertia_tensor() * w * (core.mass / mass_total)


## Where the core will be when the coming step is over.
func _core_next(dt: float) -> Transform3D:
	var com := core.global_transform * core.center_of_mass
	var w := core.angular_velocity
	var turn := Basis(w.normalized(), w.length() * dt) if w.length_squared() > 1e-8 else Basis.IDENTITY
	var b := (turn * core.global_basis).orthonormalized()
	return Transform3D(b, com + core.linear_velocity * dt - b * core.center_of_mass)


func _rest_of(p: RobotPart) -> Transform3D:
	return p.rest if p.holder == null else _rest_of(p.holder) * p.rest


## A part has gone: what it held goes with it.
func _lost(p: RobotPart) -> void:
	parts.erase(p)
	_hooks.erase(p)
	mass_total = maxf(mass_total - p.mass, 1.0)
	for q in parts.duplicate():
		if q.holder == p:
			q.break_off(p.linear_velocity * q.mass * 0.2)
	if dead:
		# Kept for the clean-up.
		parts.append(p)
	for q in parts:
		if q != p and is_instance_valid(q):
			q.add_collision_exception_with(p)
