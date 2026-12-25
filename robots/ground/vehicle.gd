class_name Vehicle
extends Robot
## A robot on wheels or tracks: the Paver and the Hive Truck. It stands on springs that push only
## where something is under them, and its tyres hold only so much: it squats when it pulls away,
## leans in a bend, slides when it is too fast, rides up on rubble, and goes over when something
## hits it hard enough from the side. `_brain` says how fast (`gas`) and which way (`turn`), or just
## `drive_to(place, speed, dt)`; everything else follows from that.

## What it has just begun to do, by name. For looks, sounds and the reactions.
signal acted(what: StringName)

const G := 12.0
const CLIMB := 0.6             ## A wheel rides up on things this high.
const TOO_STRONG: Array[StringName] = [&"iron_ball", &"beams"]
const SITS_FLAT := 2000.0      ## Kilograms of a thing that gives way once it sits on it with all its weight.
const OPEN_MOST := 2.5         ## Seconds it stands open for one heavy blow, at most.
const WRECKS := 2              ## So many dead ones lie about whole, for the player to throw.
const BETWEEN := 2.2           ## Seconds between two of its blows at the player: time to get up and go.
const ONE_RUN := 4.0           ## Seconds after it ran him over at full speed: once in one run is enough.
const BEARS := 2.4             ## Seconds it puts up with somebody on its back.
const WIDE := 2.0              ## Metres: a blow that reaches further is a wave.
const OWN_FAULT := 0.45        ## What it feels of a blast that it set off itself, and its parts of what it knocked over.
const LOOKS := 14.0            ## Metres ahead that it steers by.
const SWINGS := 1.1            ## Seconds it backs up at a time where it has no room to turn round.
const SEEKS := 3.0             ## Seconds it looks for water when it burns.
const JOLTED := 4.0            ## Seconds without current until the next jolt can daze it again.
const SHRUGS := 0.7            ## Seconds: a shorter stun (a street lamp it tore down) does not end what it is doing.

static var _dead: Array = []

## A place where a wheel or a stretch of track carries the body.
class Foot extends RefCounted:
	var part: RobotPart         ## Once it is gone, nothing carries the body here.
	var hub := Vector3.ZERO     ## Its middle at rest, in the core's space.
	var radius := 0.8           ## From there down to the street.
	var side := 0.0             ## -1 left, 1 right.
	var steers := false
	var locks := false          ## The handbrake works on it.
	var touches := false
	var at := Vector3.ZERO      ## What it stands on, in the world.
	var up := Vector3.UP
	var on: Object
	var gap := 0.0              ## Metres it hangs lower than at rest; below 0 it is pressed up.
	var floor_y := 0.0          ## Where the street counts for its spring: it comes up over an edge, it does not jump.
	var lift := 0.0             ## Metres it sits above its place just now, eased for the eye.
	var load := 0.0             ## What it carries: 1 is its share of a body at rest.
	var slip := 0.0             ## m/s it slides over the street.
	var stuck := 0.0            ## Seconds it still can not turn.
	var spin := 0.0             ## Radians it has turned.

# ------------------------------------------------------------ numbers of its kind

## m/s² it can speed up with, brake with, and hold in a bend.
var power := 6.0
var brakes := 12.0
var grip := 11.0
## Its springs: swings a second, and how soon they come to rest (1: at once).
var bounce := 1.6
var damp := 0.35
## Metres a wheel drops when nothing is under it.
var droop := 0.3
## Share of a slide that its tyres stop in one tick, sideways and along.
var holds_side := 0.3
var holds_along := 0.45
## It turns by driving its two sides at different speeds.
var skids := false
## Most it turns: radians a second on tracks, radians its front wheels go round on wheels.
var turns := 0.9
## From the front wheels to the back wheels, or from track to track.
var base := 4.0
## Rubble up to this many kilograms, and this large round, is gravel under it.
var grinds := 700.0
var grinds_round := 1.1
## Where it grinds: from the street up to its belly, in the core's space.
var belly := AABB(Vector3(-1.6, -1.3, -5.4), Vector3(3.2, 0.9, 9.6))
## Parts that come down on the street by themselves (a ramp, legs): the street does not push them.
var on_street: Array[StringName] = []
## How hard it is to turn over: the square of its girth (m²) about its cross, upright and long axis.
var girth := Vector3(6.0, 7.0, 2.4)

# ------------------------------------------------------------ what it wants

## m/s; below 0 it backs up.
var gas := 0.0
## -1 to 1: 1 is all the way to its left.
var turn := 0.0
var handbrake := false
## It has stopped for something it does standing still, and is not to be called away.
var parked := false
## For tests and films: it does nothing by itself, or only drives to this place.
var idle := false
var sent_to := Vector3.INF
## Where steam comes out of it when it is thrown out of step, in the core's space.
var vents: Array[Vector3] = []

# ------------------------------------------------------------ how it is doing

var feet: Array[Foot] = []
## How many of them touch something.
var stands_on := 0
## m/s forwards.
var pace_now := 0.0
## m/s its left and right side go over the street, for tracks and wheels.
var belt := Vector2.ZERO
## Where the wheels or the two sides are turned to just now, -1 to 1.
var wheel := 0.0
## Seconds it still does nothing of its own: something threw it out of step.
var reels := 0.0
## 0 to 1: it stands open for a heavy blow, and shows it. Its lamps stutter with this.
var alarm := 0.0

var _ask := PhysicsRayQueryParameters3D.new()
var _tipped := 0.0
var _way := PackedVector3Array()
var _leg := 0
var _way_to := Vector3.INF
var _way_left := 0.0
var _stuck := 0.0
var _backs := 0.0
var _back_turn := 0.0
var _slick := 0.0
var _own_kg := 0.0
var _phase := randi() % 4
var _broke := 0
var _hung := 0.0
var _solid := true
var _under := PhysicsShapeQueryParameters3D.new()
var _wound_at := -99           # physics frame a cable was last being wound up on it
var _slump := Vector3.ZERO     # how it hangs on its springs while it stands open: nose up, higher, right side up
var _puffs := 0.0
var _alarm_sent := 0.0
var _shed: Array = []          # what came off it while it lived
var _hit_wait := 0.0           # seconds until it may hurt the player again
var _nudged := 0.0
var _ridden := 0.0             # seconds somebody has been standing on it
var _jolted := 0.0
var _seeks := 0.0
var _worst: RobotPart          # the piece that a wave met worst in this tick
var _worst_dir := Vector3.UP


func _ready() -> void:
	super()
	DriveMap.of(self)
	_ask.collision_mask = Layers.WORLD | Layers.LOOSE
	var box := BoxShape3D.new()
	box.size = belly.size
	_under.shape = box
	_under.collision_mask = Layers.LOOSE
	_own_kg = core.mass
	_weigh()
	# The suit is no wall for ten tonnes: it is hit and thrown (`_run_over`), and gets out of the way.
	for p in parts:
		p.collision_mask &= ~Layers.PLAYER
		# So much weight comes down hard on everything. It is built for that.
		p.impact_scale = 0.1
		p.impact_min = 20.0
	part_broken.connect(_on_lets_go)
	opened.connect(_on_opened)
	closed_up.connect(_on_closed_up)
	# The plain reactions know nothing of a machine that weighs this much.
	if react.get_script() == RobotReact:
		_tune_react()


## The blow that tears a piece off was meant for the whole machine: alone, a piece of a hundred
## kilograms would leave with it like a shot. What is too much for it the body gets.
func _on_lets_go(p: RobotPart) -> void:
	if p == core or not is_instance_valid(p) or not is_instance_valid(core):
		return
	var over := p.linear_velocity - core.linear_velocity
	var keeps := over.limit_length(9.0)
	p.linear_velocity = core.linear_velocity + keeps
	p.angular_velocity = p.angular_velocity.limit_length(9.0)
	core.apply_central_impulse((over - keeps) * p.mass)


## A blow at the player. Whoever just had one is only pushed out of the way.
func strike(who: Node3D, points: float, at: Vector3, dir: Vector3, push_: float, via: Node) -> bool:
	if _hit_wait <= 0.0:
		_hit_wait = BETWEEN
		_nudged = 0.5
		Hit.deal(who, Hit.make(Hit.SLAM, points, at, dir, self, via, push_))
		return true
	if _nudged <= 0.0:
		_nudged = 0.5
		Phys.push(who, dir.normalized() * push_ * 0.6, at)
	return false


## A blast reaches nearly every piece of a thing this long at once. It scorches them all, but only
## the one it met worst comes off: a barrel of fuel does not take a truck to pieces. And what it did
## to itself, driving over a barrel or a kiosk, costs it no wheel.
func _part_hurt(p: RobotPart, hit: Hit) -> float:
	if hit.kind == Hit.SHOCK and hit.stun > 0.0:
		# Current that jumps to it again and again does not hold it there: it drives out of it.
		if _jolted > 0.0:
			hit.stun = 0.0
		_jolted = JOLTED
	var own := hit.by == self
	var wave := hit.radius > WIDE
	if not (own or wave) or p == core or dead:
		return super(p, hit)
	if own and wave:
		hit.amount *= OWN_FAULT
	var may := p.breaks
	var had := p.hp
	p.breaks = false
	var lost := super(p, hit)
	p.breaks = may
	if own and not wave:
		p.hp = lerpf(had, p.hp, OWN_FAULT)
	if may and p.hp <= 0.0 and not dead:
		hit.broke = true
		var spared := p
		if not is_instance_valid(_worst):
			spared = null
		elif p.hp / p.max_hp < _worst.hp / _worst.max_hp:
			spared = _worst
		if spared != p:
			_worst = p
			_worst_dir = hit.dir
		if spared:
			# It hangs on by a thread: the next blow takes it.
			spared.hp = spared.max_hp * 0.1
	return lost


## The one piece that the last wave takes with it.
func _let_go() -> void:
	var p := _worst
	_worst = null
	if not is_instance_valid(p) or p.loose:
		return
	Fx.play(&"robot_part_off", p.global_position, size, _worst_dir)
	p.break_off(_worst_dir * p.mass * 4.0)


## The body carries everything that hangs on it: a push on it moves the whole machine.
func _weigh() -> void:
	core.mass = _own_kg if core.loose else mass_total
	core.inertia = girth * core.mass


func _lost(p: RobotPart) -> void:
	super(p)
	if not dead:
		_shed.append(p)
	if is_instance_valid(core):
		_weigh()


func die(hit: Hit = null) -> void:
	if not dead:
		if is_instance_valid(core):
			for p in parts:
				_on_lets_go(p)
		_dead.append(self)
	super(hit)


func _physics_process(dt: float) -> void:
	super(dt)
	if _wreck > 0.0 and Engine.get_physics_frames() % 20 == _phase:
		_clear_away()


## Of an older wreck a piece goes whenever nobody looks, also what came off it while it lived.
func _clear_away() -> void:
	for i in range(_dead.size() - 1, -1, -1):
		if not is_instance_valid(_dead[i]):
			_dead.remove_at(i)
	if _dead.size() - _dead.find(self) <= WRECKS:
		return
	parts.append_array(_shed.filter(is_instance_valid))      # `Litter` may have taken one already
	_shed.clear()
	for p: Variant in parts:
		if is_instance_valid(p) and (p as RobotPart).loose and not Wreck.is_kept(p) and OutOfSight.is_there(self, (p as RobotPart).global_position, 4.0):
			(p as RobotPart).queue_free()
			return


# ------------------------------------------------------------ out of step


## What stops it dead was on the cable that it wound up: then that is why.
func open_up(seconds: float, why: StringName) -> void:
	if why == &"stun" and Engine.get_physics_frames() - _wound_at < 4:
		why = &"tied"
	if why == &"stun" and seconds < SHRUGS:
		return
	super(minf(seconds, OPEN_MOST), why)


## To fill in by its kind: it was thrown out of step, and leaves what it was doing.
func _out_of_step(_why: StringName) -> void:
	pass


## Which side it sinks to: -1 its left, 1 its right.
func _sinks_to() -> float:
	return signf(randf() - 0.5)


func _on_opened(why: StringName, seconds: float) -> void:
	_slump = Vector3(randf_range(-0.035, 0.02), -0.17, -_sinks_to() * 0.065)
	if why == &"guard":
		# Its own blow came back at it.
		core.linear_velocity *= 0.3
		core.push((Vector3.UP * 1.5 - ahead() * 2.2) * core.mass)
		core.angular_velocity += core.global_basis.x * 0.9
	if why not in [&"down", &"jam"]:
		reels = maxf(reels, seconds)
	_puffs = 0.0
	for i in vents.size():
		_steam(i, 1.0)
	_out_of_step(why)


## It has its balance back.
func _collect() -> void:
	pass


## Hit hard while it stood open it needs a moment, but not all of the time it had left.
func _on_closed_up(used: bool) -> void:
	if used and reels > 0.0:
		reels = clampf(reels, 0.7, 1.1)


func _steam(i: int, power: float) -> void:
	var v := vents[i]
	Fx.play(&"steam", core.global_transform * v, power, (core.global_basis * Vector3(v.x, 0.9, v.z * 0.25)).normalized())


## It hangs on its springs, its lamps stutter and steam comes out of it for as long as it stands open.
func _show_open(dt: float) -> void:
	reels = maxf(reels - dt, 0.0)
	# While something keeps its head busy (it burns, it tears at a cable) `_brain` waits, and nobody
	# would let go of the brakes.
	if reels <= 0.0 and stun_left <= 0.0 and react and react.busy:
		_collect()
	var now := is_open()
	alarm = move_toward(alarm, 1.0 if now else 0.0, dt * (9.0 if now else 5.0))
	if absf(alarm - _alarm_sent) > 0.02 or (alarm != _alarm_sent and alarm in [0.0, 1.0]):
		_alarm_sent = alarm
		for p in parts:
			p._uniform(p, &"alarm", alarm)
	if (now or reels > 0.0) and motion is VehicleMotion and not is_down():
		(motion as VehicleMotion).poise(_slump.x, _slump.y, _slump.z, 1.5)
	if now and not vents.is_empty():
		_puffs -= dt
		if _puffs <= 0.0:
			_puffs = randf_range(0.18, 0.34)
			_steam(randi() % vents.size(), randf_range(0.45, 0.8))


# ------------------------------------------------------------ parts


## Numbers for the plain reactions, until its kind has its own.
func _tune_react() -> void:
	pass


func foot(part: RobotPart, hub: Vector3, radius: float, steers := false, locks := false) -> Foot:
	var f := Foot.new()
	f.part = part
	f.hub = hub
	f.radius = radius
	f.side = signf(hub.x)
	f.steers = steers
	f.locks = locks
	feet.append(f)
	return f


## Where a hand takes hold of a part, and the way it comes out.
func _grip(p: RobotPart, at: Vector3, out: Vector3) -> void:
	var m := Marker3D.new()
	m.name = &"grip"
	m.transform = Transform3D(Basis.IDENTITY, at).looking_at(at + out, Vector3.BACK if absf(out.y) > 0.9 else Vector3.UP)
	p.add_child(m)


# ------------------------------------------------------------ where things are


## Radians to a place from straight ahead; its left is above 0.
func bearing(at: Vector3) -> float:
	var l := core.global_transform.affine_inverse() * at
	return atan2(-l.x, -l.z)


## Metres to a place over the street.
func far(at: Vector3) -> float:
	return Vector2(at.x - core.global_position.x, at.z - core.global_position.z).length()


func ahead() -> Vector3:
	var f := -core.global_basis.z
	return Vector3(f.x, 0, f.z).normalized()


func target_at() -> Vector3:
	return target.global_position if is_instance_valid(target) else core.global_position + ahead() * 20.0


# ------------------------------------------------------------ driving


func stop() -> void:
	gas = 0.0
	turn = 0.0


## Drives to a place, round what stands in the way. Answers how far it still is.
func drive_to(to: Vector3, speed: float, dt: float) -> float:
	var at := core.global_position
	if _backs > 0.0:
		_backs -= dt
		gas = -minf(speed, 5.0)
		turn = _back_turn
		return far(to)
	var map := DriveMap.of(self)
	if not map.ready_:
		stop()
		return far(to)
	_way_left -= dt
	if _way_left <= 0.0 or _way_to.distance_squared_to(to) > 50.0:
		_way_left = randf_range(1.0, 1.5)
		_way_to = to
		_way = map.way(at, to)
		_leg = 0
	var aim := to
	var after := to
	if not _way.is_empty() and not map.clear(at, to):
		while _leg < _way.size() - 1 and (far(_way[_leg]) < 5.0 + absf(pace_now) * 0.35 or (_leg + 1 < _way.size() and map.clear(at, _way[_leg + 1]))):
			_leg += 1
		aim = _way[_leg]
		after = _way[mini(_leg + 2, _way.size() - 1)]
	# It slows down for the bend after this one.
	var bend := absf(wrapf(bearing(after) - bearing(aim), -PI, PI)) if after != aim else 0.0
	if bend > 0.5:
		speed = minf(speed, sqrt(30.0 + 2.0 * brakes * 0.5 * maxf(far(aim) - 4.0, 0.0)))
	steer_at(aim, speed)
	if not skids and gas > 0.0 and absf(turn) >= 1.0 and _turns_into_a_wall(aim):
		_backs = SWINGS
		_back_turn = -turn
	_mind_being_stuck(dt)
	return far(to)


## With its wheels hard over it would drive its nose into a wall before it looks at that place, and
## behind it there is room: it turns round in several goes, as any driver would.
func _turns_into_a_wall(aim: Vector3) -> bool:
	var map := DriveMap.of(self)
	var xf := core.global_transform
	var nose := 2.0 - belly.position.z
	if map.is_shut(xf * Vector3(0, 0, nose + 1.5)):
		return false
	var l := xf.affine_inverse() * aim
	var r := base / tan(turns)
	var side := signf(turn)
	for i in range(1, 12):
		var a := i * 0.25
		var way := Vector3(-side * sin(a), 0, -cos(a))
		var at := Vector3(-side * r * (1.0 - cos(a)), 0, -r * sin(a))
		if map.is_shut(xf * (at + way * nose)):
			return true
		if way.dot(Vector3(l.x - at.x, 0, l.z - at.z).normalized()) > 0.93:
			return false
	return false


## Turns towards a place and goes there straight, as fast as the bend allows.
func steer_at(aim: Vector3, speed: float) -> void:
	var b := bearing(aim)
	handbrake = false
	if skids:
		turn = clampf(b * 2.0, -1.0, 1.0)
		gas = speed * clampf(1.35 - absf(b), 0.0, 1.0)
		return
	var d := maxf(far(aim), 3.0)
	# A place far off asks for no wider bend than one at `LOOKS`: it turns round first, then it goes.
	var bend := 2.0 * sin(b) / minf(d, LOOKS)
	if absf(b) > 1.9 and d < 16.0:
		# It lies behind: back up with the wheels the other way.
		gas = -5.0
		turn = -signf(b)
		return
	turn = clampf((atan(bend * base) if absf(b) < 1.57 else signf(b) * turns) / turns, -1.0, 1.0)
	var tight := absf(tan(turn * turns)) / base
	gas = minf(speed, sqrt(grip * 0.7 / maxf(tight, 0.004)))


func _mind_being_stuck(dt: float) -> void:
	var wants := absf(gas) > 1.0
	var goes := absf(pace_now) > 0.5 or absf(core.angular_velocity.y) > 0.25
	_stuck = _stuck + dt if wants and not goes else maxf(_stuck - dt * 2.0, 0.0)
	if _stuck > 1.0 or react.pressed() > 1.5:
		if _stuck > 1.0 and gas > 0.0:
			_break_what_stops_it()
		back_off(1.3)


## What lies in front of it and does not give way is broken up, and next time it goes round.
func _break_what_stops_it() -> void:
	var front := core.global_position + ahead() * (-belly.position.z + 1.0)
	DriveMap.of(self).shun(front)
	for b in Phys.around(self, front, 3.0, Layers.LOOSE, 12):
		if b is Debris and not (b as Debris).fading:
			(b as Debris).take_hit(Hit.make(Hit.CRUSH, 220.0, b.global_position, ahead(), self, self))


## Its tyres lose their hold for so long: wet concrete, oil, a slab that tips under them.
func skid(seconds: float) -> void:
	_slick = maxf(_slick, seconds)


## The track or wheel of a part can not turn for so long: a spike through it, a cable wound round it.
func block(id: StringName, seconds: float) -> void:
	for f in feet:
		if is_instance_valid(f.part) and f.part.id == id:
			f.stuck = maxf(f.stuck, seconds)


## Wheels, or places on its tracks, that it still has.
func feet_left() -> int:
	var n := 0
	for f in feet:
		n += int(is_instance_valid(f.part) and not f.part.loose)
	return n


## Where the reactions send it: to water when it burns, to what it wants to throw. INF: nowhere.
func called_to() -> Vector3:
	if idle and sent_to.is_finite():
		return sent_to
	if _burns_on():
		return Vector3.INF
	var to: Variant = react.get(&"go_to")
	return to if to is Vector3 else Vector3.INF


func can_act() -> bool:
	return super() or _burns_on() and stun_left <= 0.0


## Water that it did not reach in a few seconds lies inside its own turn: it forgets about it and
## fights on, burning.
func _burns_on() -> bool:
	return _seeks > SEEKS and react != null and react.busy and react.with == &"fire"


## Goes back for a moment, in a bend, and looks for another way.
func back_off(seconds: float) -> void:
	_stuck = 0.0
	_backs = seconds
	_way_left = 0.0
	_back_turn = -signf(bearing(target_at())) if randf() < 0.7 else signf(randf() - 0.5)


## Out of its daze with its nose against a wall or in the field: first back, then on.
func _from_the_wall() -> void:
	var nose := core.global_position + ahead() * (2.0 - belly.position.z)
	if not Phys.ray(self, core.global_position, nose, Layers.WORLD | Layers.FIELD).is_empty():
		back_off(1.4)


# ------------------------------------------------------------ springs and tyres


func _move(dt: float) -> void:
	var xf := core.global_transform
	var b := xf.basis.orthonormalized()
	var com := xf * core.center_of_mass
	var v := core.linear_velocity + Vector3.DOWN * G * dt
	var w := core.angular_velocity
	var inv := _light()
	# Called away it drives even while the reactions keep its head busy.
	var awake := stun_left <= 0.0 and not flung and not is_hauled and (can_act() or called_to().is_finite())
	if not awake:
		handbrake = false
	elif not parked and called_to().is_finite():
		drive_to(called_to(), react.top_speed, dt)
	if react is VehicleReact and (react as VehicleReact).winder.winds():
		_wound_at = Engine.get_physics_frames()
	_hit_wait -= dt
	_nudged -= dt
	_jolted -= dt
	_seeks = _seeks + dt if react.fire > 0.0 and react.with == &"fire" else maxf(_seeks - dt, 0.0)
	if _worst:
		_let_go()
	_show_open(dt)
	if reels > 0.0:
		stop()
	_slick -= dt
	var hold := grip * (0.33 if _slick > 0.0 else 1.0)
	wheel = move_toward(wheel, turn if awake else 0.0, dt * (4.0 if skids else 3.2))
	var go := gas * maxf(react.pace, 0.12) if awake else 0.0
	var stiff := TAU * bounce * TAU * bounce
	var rub := 2.0 * damp * TAU * bounce
	var n := maxf(feet.size(), 1.0)
	var dv := Vector3.ZERO
	var dw := Vector3.ZERO
	# How it holds itself on its springs just now: nose up, higher, right side up.
	var st := (motion as VehicleMotion).stance(dt) if motion is VehicleMotion else Vector3.ZERO
	stands_on = 0
	for f in feet:
		f.stuck -= dt
		_look_under(f, xf, b, dt)
		f.slip = 0.0
		f.load = 0.0
		if not f.touches:
			continue
		stands_on += 1
		var r := f.at - com
		var under := Phys.velocity_at(f.on, f.at) if f.on is RigidBody3D else Vector3.ZERO
		var vf := v + w.cross(r) - under
		var high := clampf(st.y - f.hub.z * st.x + f.hub.x * st.z, -0.28, droop - 0.03)
		var push := G - stiff * (f.gap - high) - rub * vf.dot(f.up)
		if f.gap < -0.3:
			push += stiff * 3.0 * (-0.3 - f.gap)
		push = clampf(push, 0.0, G * 5.0)
		f.load = push / G
		var j := f.up * push * dt
		if f.on is RigidBody3D:
			_lean_on(f, push * dt / n)
		var fwd := -b.z
		if f.steers:
			fwd = fwd.rotated(b.y, wheel * turns)
		fwd = (fwd - f.up * fwd.dot(f.up)).normalized()
		var side := fwd.cross(f.up)
		var along := vf.dot(fwd)
		var across := vf.dot(side)
		if skids:
			# Turning on the spot drags both ends of a track over the street: that brakes the turn far
			# less than it holds the whole machine from sliding away sideways.
			across = lerpf((v - under).dot(side), across, 0.3)
		var want := _goes(f, go)
		var held := hold * f.load * dt * (0.45 if flung or is_hauled else 1.0)
		var slack := brakes if want * along < 0.0 or absf(want) < absf(along) else power
		if skids:
			slack += absf(wheel) * 9.0
		elif not awake:
			slack *= 0.5
		var t := Vector3.ZERO
		if handbrake and f.locks or f.stuck > 0.0:
			# It stands still: it slides, and holds less than one that rolls.
			t = (-fwd * along - side * across) * holds_side
			held *= 0.5
		else:
			t = fwd * clampf((want - along) * holds_along, -slack * dt, slack * dt) - side * across * holds_side
		if t.length() > held:
			f.slip = Vector2(across, along - want if skids or f.stuck > 0.0 or (handbrake and f.locks) else 0.0).length()
			t = t.normalized() * held
		j = (j + t) / n
		dv += j
		dw += inv * r.cross(j)
	core.linear_velocity = v + dv
	core.angular_velocity = (w + dw).limit_length(9.0)
	pace_now = v.dot(-b.z)
	if not skids and awake and not handbrake and stands_on > 0:
		# Two axles in a row at the back fight every bend. Its driver knows how to bring it round.
		var most := hold * 0.9 / maxf(absf(pace_now), 2.0)
		var round_ := clampf(pace_now * tan(wheel * turns) / base, -most, most)
		var has_ := core.angular_velocity.dot(b.y)
		core.angular_velocity += b.y * clampf((round_ - has_) * 0.25, -8.0 * dt, 8.0 * dt) * (stands_on / n)
	var spin := core.angular_velocity.dot(b.y)
	belt = Vector2(pace_now - spin * base * 0.5, pace_now + spin * base * 0.5)
	_mind_wheels(b)
	_mind_tipping(b, dt)
	_mind_hanging(dt, awake)
	_grind()
	if awake and not idle:
		_mind_rider(dt)


## On its back nobody would ever be hit: it bears that for a moment, rocks, and throws him off.
func _mind_rider(dt: float) -> void:
	var who := target
	if not is_instance_valid(who) or not who.is_in_group(&"player"):
		return
	var l := core.global_transform.affine_inverse() * who.global_position
	var on := absf(l.x) < 2.9 and l.y > belly.position.y + 1.0 and l.y < 4.8 and l.z > belly.position.z - 0.6 and l.z < belly.end.z + 0.8
	_ridden = _ridden + dt if on else maxf(_ridden - dt * 2.0, 0.0)
	if _ridden < BEARS * 0.6:
		return
	if motion is VehicleMotion:
		(motion as VehicleMotion).poise(0.0, 0.0, 0.09 * signf(sin(_ridden * 14.0)), 3.0)
	if _ridden < BEARS:
		return
	_ridden = 0.0
	var side := core.global_basis.x * (signf(l.x) if absf(l.x) > 0.1 else 1.0)
	core.push(Vector3.UP * core.mass * 2.0)
	core.angular_velocity += core.global_basis.z * signf(side.dot(core.global_basis.x)) * 0.9
	Fx.play(&"robot_step", who.global_position, 1.8, Vector3.UP)
	_hit_wait = 0.0
	strike(who, 10.0, who.global_position, side + Vector3.UP * 0.5, 450.0 * 11.0, core)


## What a turning push of one N m a kilogram does to its spin, in the world.
func _light() -> Basis:
	var b := core.global_basis.orthonormalized()
	return b * Basis.from_scale(Vector3.ONE / girth) * b.transposed()


## How fast a foot wants to go over the street.
func _goes(f: Foot, go: float) -> float:
	# Tracks have to drag their ends sideways through a bend: they pull nearly twice as hard for it.
	return go + f.side * wheel * turns * base * 0.5 * 1.9 if skids else go


func _look_under(f: Foot, xf: Transform3D, b: Basis, dt: float) -> void:
	var stood := f.touches
	f.touches = false
	f.gap = droop
	if not is_instance_valid(f.part) or f.part.loose:
		return
	var hub := xf * f.hub
	var space := get_world_3d().direct_space_state
	var way := signf(pace_now) if absf(pace_now) > 0.4 else signf(gas)
	var near := droop
	# Under its middle, and under its rim on the side it rolls to: so it meets an edge where a round
	# thing meets it, and is on its way up before its middle gets there.
	for k: float in [0.0, 0.62] if way != 0.0 else [0.0]:
		var short := f.radius * (1.0 - sqrt(1.0 - k * k))
		var from := hub - b.z * (way * k * f.radius)
		_ask.from = from + b.y * CLIMB
		_ask.to = from - b.y * (f.radius - short + droop)
		var r := space.intersect_ray(_ask)
		if r.is_empty() or r.normal.dot(b.y) < 0.3:
			continue
		var gap := (from - (r.position as Vector3)).dot(b.y) - f.radius + short
		if gap < near:
			near = gap
			f.touches = true
			f.up = r.normal
			f.on = r.collider
	if not f.touches:
		return
	f.at = hub - b.y * (f.radius + near)
	f.floor_y = minf(f.at.y, f.floor_y + clampf(absf(pace_now) * 0.5, 0.8, 4.0) * dt) if stood else f.at.y
	f.gap = (hub - Vector3(f.at.x, f.floor_y, f.at.z)).dot(b.y) - f.radius


## While it drives, its wheels and tracks feel the street only with their rays: nothing they roll
## against holds them back or tears them off, and loose things are pushed aside. When it lies on its
## side it lies on them.
func _mind_wheels(b: Basis) -> void:
	var solid := react.feet.off() or is_hauled or b.y.y < 0.7
	if solid == _solid:
		return
	_solid = solid
	for f in feet:
		if is_instance_valid(f.part) and not f.part.loose:
			f.part.collision_mask = Layers.ROBOT_MASK & ~(Layers.PLAYER if solid else Layers.PLAYER | Layers.WORLD | Layers.LOOSE)
			# Lying on them with all its weight does not tear them off.
			if not f.part.has_meta(&"tears_at"):
				f.part.set_meta(&"tears_at", f.part.tear_force)
			f.part.tear_force = f.part.get_meta(&"tears_at") * (4.0 if solid else 1.0)
	for id in on_street:
		var p := part(id)
		if p and not p.loose:
			p.collision_mask = Layers.ROBOT_MASK & ~(Layers.PLAYER if solid else Layers.PLAYER | Layers.WORLD)


## Its weight on what it stands on, when that is loose.
func _lean_on(f: Foot, dv: float) -> void:
	var on := f.on as RigidBody3D
	if on.freeze or on.mass < 60.0:
		return
	Phys.push(on, -f.up * minf(dv * mass_total, on.mass * 0.5), f.at)


## What lies under a machine of that weight does not hold it up: small rubble is ground to dust, a
## larger block breaks. So it does not sit on the heap it has made.
func _grind() -> void:
	if (Engine.get_physics_frames() + _phase) % 4 != 0 or (absf(gas) < 0.5 and absf(pace_now) < 0.5) or stands_on == 0 and core.linear_velocity.length() > 3.0:
		return
	var xf := core.global_transform.orthonormalized()
	if _stuck > 0.6 and Engine.get_physics_frames() - _broke > 20:
		# It sits on what still stands: that gives way too.
		_broke = Engine.get_physics_frames()
		Wreck.crush(belly, xf, react.smash, Vector3.DOWN * 2.0)
	_under.transform = xf * Transform3D(Basis.IDENTITY, belly.get_center())
	var dust := false
	for r in get_world_3d().direct_space_state.intersect_shape(_under, 24):
		var d := r.collider as Debris
		if d == null:
			_press(r.collider as RigidBody3D, xf)
			continue
		if d.fading or d.house == null or Wreck.is_kept(d):
			continue
		var at := d.global_position
		if d.kg <= grinds and (d.reach <= grinds_round or _stuck > 0.4):
			if not dust:
				dust = true
				Fx.play(&"dust_fall", at, clampf(d.reach, 0.3, 1.0), Vector3.UP)
			Wreck.retire(d)
		elif Engine.get_physics_frames() - _broke > 15:
			_broke = Engine.get_physics_frames()
			d.take_hit(Hit.make(Hit.CRUSH, 130.0, at, Vector3.DOWN, self, self))


## A barrel, a barrier: flat as a plate. What is too strong for that is squeezed out at its side.
func _press(b: RigidBody3D, xf: Transform3D) -> void:
	if b == null or b.freeze or b is RobotPart and not (b as RobotPart).loose:
		return
	if b is InsideThing:
		(b as InsideThing).take_hit(Hit.make(Hit.CRUSH, 200.0, b.global_position, Vector3.DOWN, self, self))
		return
	# With its wheels in the air all of its weight lies on that one thing.
	var most := SITS_FLAT if _stuck > 0.4 or _hung > 0.2 else grinds
	if b is CityThing and b.mass <= most and (b as CityThing).kind not in TOO_STRONG:
		var c := b as CityThing
		if c.bang > 0.0 or not c.bits.is_empty():
			c.take_hit(Hit.make(Hit.CRUSH, 200.0, c.global_position, Vector3.DOWN, self, self))
		else:
			PressedFlat.press(c, self)
	elif b.mass < 5000.0:
		var side := signf((xf.affine_inverse() * b.global_position).x)
		GadgetKit.shove(b, xf.basis.x * (side if side != 0.0 else 1.0) * 1.2)


## Off its wheels: it lies until it has gathered itself (the feet of the reactions do that).
func _mind_tipping(b: Basis, dt: float) -> void:
	if b.y.y > 0.55 or react.feet.off():
		_tipped = 0.0
		return
	_tipped += dt
	if _tipped > 0.35:
		_tipped = 0.0
		react.feet.throw_off()
		acted.emit(&"tip")


## It sits on its belly with its wheels in the air, or has none left: it throws itself off, a hop at
## a time, the way it wants to go.
func _mind_hanging(dt: float, awake: bool) -> void:
	var left := 0
	for f in feet:
		if is_instance_valid(f.part) and not f.part.loose:
			left += 1
	if not awake or absf(gas) < 1.0 or stands_on * 2 > maxi(left, 2) or core.linear_velocity.length() > 1.5 or react.feet.off():
		_hung = maxf(_hung - dt * 2.0, 0.0)
		return
	_hung += dt
	if _hung < (1.0 if left > 1 else 1.8):
		return
	_hung = 0.0
	_backs = 0.0
	_stuck = 0.0
	var to := _way[mini(_leg, _way.size() - 1)] if not _way.is_empty() else target_at()
	var off := to - core.global_position
	off.y = 0.0
	# Half of it the way it faces: it slides off along its wheels more easily than across them.
	off = (off.normalized() + ahead() * signf(ahead().dot(off) + 0.01)).normalized()
	core.push(off * core.mass * 2.6 + Vector3.UP * core.mass * 3.4)
	core.angular_velocity += core.global_basis.y.cross(Vector3.UP) * 1.5
	Fx.play(&"robot_step", core.global_position + Vector3.DOWN * 0.8, 1.6, Vector3.UP)
	acted.emit(&"hop")


## What its parts feel is passed on to the body. A part that is pressed against the street or a
## wall only stops the body there: a tight servo that pushes back would throw 20 tonnes in the air.
func _feel(_dt: float) -> void:
	var com := core.global_transform * core.center_of_mass
	var inv := _light()
	for p in parts:
		if p == core or p.hold != RobotPart.Hold.SERVO or p.knock.length_squared() < 0.0025:
			continue
		var j := p.knock * (p.mass / mass_total)
		var r := p.global_transform * p.center_of_mass - com
		var on := _pressed_at(p)
		if on.is_finite():
			# Where it touches: a track that stands on its nose does not hold the tail up.
			r = on - com
			var n := j.normalized()
			var goes := (core.linear_velocity + core.angular_velocity.cross(r)).dot(n)
			# What one metre a second of that costs, turning included.
			var give := 1.0 + n.dot((inv * r.cross(n)).cross(r))
			j = n * minf(j.length(), maxf(0.25 - goes, 0.0) / give)
		core.linear_velocity += j
		core.angular_velocity += inv * r.cross(j)


## The middle of where something that will not move out of the way touches it. INF: nothing does.
func _pressed_at(p: RobotPart) -> Vector3:
	if not p.contact_monitor:
		return Vector3.INF
	var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
	var sum := Vector3.ZERO
	var n := 0
	for i in st.get_contact_count():
		var b := st.get_contact_collider_object(i)
		if b is StaticBody3D or (b is RigidBody3D and ((b as RigidBody3D).freeze or (b as RigidBody3D).mass > mass_total * 0.5)):
			sum += st.get_contact_collider_position(i)
			n += 1
	return sum / n if n > 0 else Vector3.INF


## Metres each foot sits above its place, eased: at once up, slowly down.
func ease_feet(dt: float) -> void:
	for f in feet:
		var to := clampf(-f.gap, -droop, 0.4)
		f.lift = to if to > f.lift else move_toward(f.lift, to, 5.0 * dt)
