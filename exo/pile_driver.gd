class_name PileDriver
extends Node
## The right arm: a piledriver that drives rail spikes.
## Tap: a quick punch. Hold: it cocks; let go: the suit throws itself at what is under the crosshair
## and the pile goes in. A hard enough ram leaves the spike standing in the target, where it goes on
## doing harm. Hit the spike again and it is driven home: the second, bigger blow.
## Let go in the air while looking down: the slam. Punch the street: it throws you up.
##
## Two quick punches that land, and the arm draws back: `beat_in` counts down to the moment in which
## the next press is the heavy third, `beat_left` says how long that lasts. The third staggers a robot,
## and a staggered robot stands open for a ram. Who only clicks as fast as he can gets weak punches
## until he rests for a moment.

enum State { READY, COCK, LUNGE, STRIKE, BACK, SLAM }

const THIRD := 0.4                   ## how strong the heavy third looks beside a ram: its `power`
const REEL := 1.6                    ## metres a second a robot goes back from the third
const REEL_OPEN := 3.4               ## and from a big blow into an opening
const REEL_MOST := 42000.0           ## newton seconds: more than that nobody has in the arm

var exo: Exo
var state := State.READY
var level := 0.0                     ## how far it is cocked, 0 to 1
var stage := 0
var ram := false                     ## this blow was charged
var spikes: Array[RailSpike] = []
var power := 0.0                     ## the level of the blow under way
var t := 0.0                         ## seconds in this state (the arms read it)
var back_time := 0.3
var hit_something := false

var gift := 0.0                      ## seconds in which the next click is a full ram

var combo := 0                       ## the punch under way or just thrown: 1, 2, 3; 0 when the chain is over
var beat_in := INF                   ## seconds until the moment for the third; 0 while it is there, INF when none is due
var beat_left := 0.0                 ## seconds that moment still lasts; 0 when it is not there
var timed := false                   ## this third was pressed in the moment: the heavy one

var _aim := {}
var _goal: Node3D
var _goal_at := Vector3.ZERO         ## in the goal's own space
var _loop: Object
var _fresh := true                   ## the button was let go since something was in hand
var _queued := 0.0                   ## a click that came while the arm was still busy
var _held := 0.0                     ## seconds the button has been down
var _came := Vector3.ZERO            ## the speed the suit brought into this blow
var _row := 0                        ## quick punches that have landed in this chain
var _since := INF                    ## seconds since the last of them landed
var _mashed := 0.0                   ## seconds in which a quick punch still counts as mashed
var _early := false                  ## this press came too soon after the second punch

func reset() -> void:
	_go(State.READY)
	level = 0.0
	stage = 0
	gift = 0.0
	_queued = 0.0
	_mashed = 0.0
	_end_chain()
	_quiet()

func _go(s: State) -> void:
	state = s
	t = 0.0

func charging() -> bool:
	return state == State.COCK and t > exo.tune.tap

func tick(dt: float) -> void:
	t += dt
	for i in range(spikes.size() - 1, -1, -1):
		# A spike goes with what it stood in: what is left in the list then is no spike any more.
		if not is_instance_valid(spikes[i]) or spikes[i].is_queued_for_deletion():
			spikes.remove_at(i)
	gift = maxf(0.0, gift - dt)
	_held = _held + dt if exo.inp.pile else 0.0
	_queued = maxf(0.0, _queued - dt)
	if exo.hands_full():
		_fresh = false                           # the button is for what is in hand: throw it
		_queued = 0.0
	elif not exo.inp.pile:
		_fresh = true
	_keep_time(dt)
	if _fresh and exo.alive and exo._pressed(&"pile"):
		if _row == 2 and beat_in <= exo.tune.beat_early and gift <= 0.0 and (state == State.READY or state == State.BACK):
			_third()
		elif state != State.READY:
			_queued = exo.tune.early
	match state:
		State.READY:
			if _fresh and exo.alive and (exo.inp.pile or _queued > 0.0):
				_go(State.COCK)
				t = minf(_held, 0.2)             # time the button was already down counts
				_early = _row == 2 or _mashed > 0.0
				_queued = 0.0
				level = 0.0
				stage = 0
		State.COCK:
			_cock(dt)
		State.LUNGE:
			_lunge(dt)
		State.STRIKE:
			if t >= (0.05 if ram else 0.034):
				_land_blow()
		State.BACK:
			if t >= back_time:
				_go(State.READY)
		State.SLAM:
			exo.velocity.x = move_toward(exo.velocity.x, 0.0, 30.0 * dt)
			exo.velocity.z = move_toward(exo.velocity.z, 0.0, 30.0 * dt)
			exo.velocity.y = minf(exo.velocity.y, -44.0)
			if t > 2.5:
				_go(State.READY)

func _cock(_dt: float) -> void:
	if not exo.alive:
		reset()
		return
	var tune := exo.tune
	level = clampf((t - tune.tap) / tune.charge_time, 0.0, 1.0)
	if level > 0.0:
		if _row > 0:
			_end_chain()                         # held: this is a ram, and no failed third
		exo.slow = minf(exo.slow, lerpf(1.0, 0.82, level))
		exo.pile_charge.emit(level)
		if _loop == null:
			_loop = Fx.loop(&"driver_charge", exo.hand_r)
		_loop.set(&"level", level)
		var now := 3 if level >= 1.0 else int(level * 3.0) + 1
		if now != stage:
			stage = now
			exo.pile_stage.emit(stage)
			Fx.play(&"driver_stage", exo.hand_r.global_position, stage / 3.0)
			exo.eye.push(Vector3(0.04, 0, 0.12) * stage, Vector3(0.05, -0.04, 0.05) * stage)
	if exo.inp.pile:
		return
	_quiet()
	ram = t >= tune.tap + 0.06
	power = level if ram else 0.0
	if gift > 0.0:
		ram = true
		power = 1.0
		gift = 0.0
	level = 0.0
	stage = 0
	exo.pile_charge.emit(0.0)
	timed = false
	if ram:
		_end_chain()
	elif _early:
		# Pressed again before the arm had drawn back, and let go at once: that is mashing.
		_mashed = tune.mash_rest
		_end_chain()
		combo = 3
	else:
		combo = _row + 1
	if ram and not exo.on_foot and exo.eye.pitch < -0.72 and height() > 3.0:
		_go(State.SLAM)
		exo.cut_thrust()
		exo.grapple.let_go(&"slam")
		exo.velocity.y = minf(exo.velocity.y, -30.0)
		Fx.play(&"thrust_burst", exo.chest() + Vector3.UP, 1.4, Vector3.UP)
		return
	_let_go(tune.lunge * lerpf(0.55, 1.0, power) if ram else 1.6)

## The blow goes off: at once, or with a leap at what stands up to `leap` metres out of reach.
func _let_go(leap: float) -> void:
	var tune := exo.tune
	_came = exo.velocity
	_goal = null
	_aim = find(tune.reach + leap)
	if _aim.is_empty() or _aim.distance <= tune.reach - 0.5 or not _worth(_aim):
		_strike()
	else:
		_goal = _aim.collider
		_goal_at = _goal.global_transform.affine_inverse() * (_aim.position as Vector3)
		# Let go in time counts: a robot that is open now does not shut before the blow lands.
		var r := Phys.robot_of(_goal)
		if r and r.has_method(&"is_open") and r.call(&"is_open"):
			r.call(&"open_up", 0.6, r.get(&"open_why"))
		if not exo.grapple.holds(_goal):
			exo.grapple.let_go(&"ram")           # the cable would hold it back
		_go(State.LUNGE)
		exo.eye.burst(Vector3(0, 0, -0.7))
		if exo.on_foot:
			exo._leave_floor()
		Fx.play(&"thrust_burst", exo.chest(), 0.7, -exo.eye.forward())

# --- the rhythm -------------------------------------------------------------

## The moment is there: press now.
func now() -> bool:
	return beat_left > 0.0

func _keep_time(dt: float) -> void:
	_since += dt
	_mashed = maxf(0.0, _mashed - dt)
	if _row == 0:
		if combo != 0 and state == State.READY and _mashed <= 0.0:
			combo = 0
		return
	var tune := exo.tune
	if _row == 1:
		if _since > tune.row_keep and state == State.READY:
			_end_chain()
		return
	if state == State.COCK or state == State.LUNGE or state == State.STRIKE:
		return                                   # a ram is on its way, or the punch that came too soon
	var was := now()
	beat_in = maxf(0.0, tune.beat - _since)
	beat_left = clampf(tune.beat + tune.beat_window - _since, 0.0, tune.beat_window) if beat_in <= 0.0 else 0.0
	if now() and not was:
		exo.pile_beat.emit(3)
		exo.pile_stage.emit(3)
		Fx.play(&"driver_stage", exo.hand_r.global_position)
	elif was and not now():
		_end_chain()

func _end_chain() -> void:
	var had := _row > 0
	_row = 0
	_since = INF
	beat_in = INF
	beat_left = 0.0
	combo = 0
	if had:
		exo.pile_beat.emit(0)

## A quick punch has landed on something.
func _count() -> void:
	if _mashed > 0.0:
		return
	_row += 1
	_since = 0.0
	if _row == 2:
		beat_in = exo.tune.beat
		beat_left = 0.0
	exo.pile_beat.emit(_row)

## The heavy third: it goes off with the press. Held on, the pile cocks for a ram right after it.
func _third() -> void:
	_row = 0
	_since = INF
	beat_in = INF
	beat_left = 0.0
	combo = 3
	timed = true
	ram = true
	power = THIRD
	_queued = 0.0
	_let_go(exo.tune.third_leap)

func _quiet() -> void:
	if _loop:
		_loop.call(&"stop")
	_loop = null

## A lunge is for something that can be hurt or moved, or a wall straight ahead: never into thin air,
## and never at the street one happens to look at.
func _worth(a: Dictionary) -> bool:
	if Phys.receiver(a.collider) != null and Phys.receiver(a.collider) != exo:
		return a.normal.y < 0.7 or a.collider.collision_layer & Layers.WORLD == 0
	return Phys.movable(a.collider)

func height() -> float:
	var r := exo.ray(exo.global_position + Vector3.UP * 0.5, exo.global_position + Vector3.DOWN * 40.0)
	return 40.0 if r.is_empty() else r.distance - 0.5

## What the pile would meet within `far` metres: straight ahead first, then a little round it.
func find(far: float) -> Dictionary:
	var from := exo.eye.eye_now()
	var f := exo.eye.forward()
	var straight := exo.ray(from, from + f * far, Exo.SOLID | Layers.SHOTS)
	if not straight.is_empty() and (straight.distance <= exo.tune.reach or Phys.receiver(straight.collider) != null or Phys.movable(straight.collider)):
		return straight
	var b := exo.eye.basis_now()
	var best := straight
	var best_off := INF
	for ring: Vector2 in [Vector2(4.0, 6), Vector2(8.5, 8)]:
		for i in int(ring.y):
			var a := TAU * i / ring.y
			var d := (f + (b.x * cos(a) + b.y * sin(a)) * tan(deg_to_rad(ring.x))).normalized()
			var r := exo.ray(from, from + d * far, Layers.ROBOTS | Layers.LOOSE | Layers.SHOTS)
			if r.is_empty():
				continue
			if not exo.ray(from, r.position - d * 0.15, Layers.WORLD).is_empty():
				continue
			if ring.x < best_off or (ring.x == best_off and r.distance < best.distance):
				best = r
				best_off = ring.x
		if best_off < INF:
			break
	return best

## What it lunged at, when that is still there: something low is under the crosshair no more once the
## suit has come close.
func _on_goal(far: float) -> Dictionary:
	if not is_instance_valid(_goal) or not _goal.is_inside_tree():
		return {}
	var from := exo.eye.eye_now()
	var to := _goal.global_transform * _goal_at - from
	if to.length() > far or to.normalized().dot(exo.eye.forward()) < 0.6:
		return {}
	var r := exo.ray(from, from + to.normalized() * (to.length() + 0.4), Exo.SOLID | Layers.SHOTS)
	return r if not r.is_empty() and r.collider == _goal else {}

func _lunge(_dt: float) -> void:
	if not is_instance_valid(_goal) or not _goal.is_inside_tree():
		_goal = null
		_strike()
		return
	var at: Vector3 = _goal.global_transform * _goal_at
	var to := at - exo.eye.eye_now()
	var d := to.length()
	if d <= exo.tune.reach - 0.9 or t > 0.42:
		exo.velocity *= 0.55
		_strike()
		return
	var sp := maxf(30.0, exo.velocity.dot(to / d))
	exo.velocity = to / d * sp
	exo.cut_thrust()
	exo._no_snap = 0.05

func _strike() -> void:
	_go(State.STRIKE)
	exo.pile_fired.emit(power)
	Fx.play(&"driver_fire", exo.hand_r.global_position, 0.5 + power * 1.5, exo.eye.forward())
	exo.eye.push(Vector3(-0.1, 0.0, -0.8 - power * 1.2), Vector3(-0.25, 0.35 + power * 0.5, -0.4))

## The pile is out: whatever is in front of it now takes the blow.
func _land_blow() -> void:
	var tune := exo.tune
	var f := exo.eye.forward()
	back_time = (0.26 if timed else lerpf(0.34, 0.62, power)) if ram else 0.17
	hit_something = false
	var spike := _spike_ahead()
	if spike != null:
		_drive(spike)
		_go(State.BACK)
		return
	var a := _on_goal(tune.reach + 0.5)
	if a.is_empty():
		a = find(tune.reach + 0.5)
	if a.is_empty():
		_go(State.BACK)
		return
	hit_something = true
	var theirs := Phys.velocity_at(a.collider, a.position)
	var into := maxf(0.0, maxf((exo.velocity - theirs).dot(f), (_came - theirs).dot(f)))
	if _goal != null:
		into = maxf(tune.lunge_speed, (_came - theirs).dot(f))
	var mashed := not ram and combo == 3
	var bonus := 1.0 if mashed else momentum(into)
	var limp := tune.mash_robot if Phys.robot_of(a.collider) != null else tune.mash_damage
	var points := lerpf(tune.ram_low, tune.ram_high, power) if ram else (limp if mashed else tune.jab_damage)
	var h := Hit.make(Hit.PILE, (tune.third if timed else points) * bonus, a.position, f, exo, exo)
	h.push = (lerpf(3500.0, 11000.0, power) if ram else (400.0 if mashed else 1100.0)) * bonus
	h.stun = lerpf(0.4, 1.4, power) if ram else (0.0 if mashed else 0.12)
	h.radius = lerpf(0.5, 1.5, power) if ram else 0.0
	h.speed = into
	h.heavy = ram
	h.shape = a.get("shape", -1)
	if a.collider is RigidBody3D and f.y > -0.8 and Phys.robot_of(a.collider) == null:
		# What lies on the street goes along it, not into it.
		h.dir = Vector3(f.x, maxf(f.y, 0.22), f.z).normalized()
		h.push = minf(h.push, Phys.mass(a.collider) * 45.0)
	var gave := _give_back(h, a.collider)
	deal(a.collider, h)
	if not ram and gave <= 0.0:
		_count()
	_stagger(h, a.collider)
	exo.pile_hit.emit(h)
	var size := ((0.9 + power * 2.0) if ram else (0.3 if mashed else 0.45)) + gave
	Fx.play(&"driver_hit", a.position, size, a.normal)
	Fx.hit(a.position, a.normal, size, a.collider)
	if h.in_opening:
		_enormous(h, a)
	else:
		Game.hitstop(lerpf(0.05, 0.11, power) if ram else (0.0 if mashed else 0.028))
	var wall: bool = not is_instance_valid(a.collider) or Phys.mass(a.collider) == INF
	if ram and h.broke and wall:
		_go_through(f, h.amount)
	else:
		_recoil(a, f)
	if ram and power >= 0.45 and not h.broke and is_instance_valid(a.collider):
		_set_spike(a, f)
	_go(State.BACK)

## A robot that the third has thrown out of step stands open for a moment, and reels.
func _stagger(h: Hit, thing: Object) -> void:
	var r := Phys.robot_of(thing) as Robot
	if r == null or r.dead:
		return
	if h.in_opening:
		_throw_back(r, h, REEL_OPEN)
	elif timed:
		r.open_up(exo.tune.stagger, &"stagger")
		_throw_back(r, h, REEL)

## Back it goes, whatever it weighs up to a truck: `speed` metres a second.
func _throw_back(r: Robot, h: Hit, speed: float) -> void:
	var way := Vector3(h.dir.x, 0.0, h.dir.z).normalized()
	r.push(way * minf(r.push_mass() * speed, REEL_MOST), r.center())

## A big blow into an opening: everything about it is more.
func _enormous(h: Hit, a: Dictionary) -> void:
	Fx.play(&"robot_weak_hit", h.at, 1.8, a.normal)
	Fx.play(&"spike_blast", h.at, 1.2 + power, a.normal)
	Game.hitstop(0.14)
	Game.slowmo(0.3, 0.2)
	exo.eye.push(Vector3(0.0, 0.0, -1.5), Vector3(-0.7, 0.5, 0.6))

## What the plate has kept goes into this blow: it comes back in the fist.
func _give_back(h: Hit, thing: Object) -> float:
	if Phys.receiver(thing) == null and not Phys.movable(thing):
		return 0.0
	var p := exo.plate.spend()
	if p > 0.0:
		h.amount += exo.tune.fist_back * p
		h.push += 9000.0 * p
		h.stun = maxf(h.stun, p)
		h.radius = maxf(h.radius, 1.4 * p)
		Fx.play(&"plate_release", h.at, 0.4 + p, h.dir)
	return p

## The wall is gone: out on the far side, with everything in hand for what comes next.
func _go_through(f: Vector3, points: float) -> void:
	var tune := exo.tune
	exo.body.follow(f, points * 0.75)
	var out := f
	if absf(f.y) < 0.35:
		out = Vector3(f.x, maxf(f.y, 0.0), f.z).normalized()
	# Straight up it has to be enough for the next floor.
	exo.velocity = out * maxf(tune.through * lerpf(0.7, 1.0, power) * lerpf(1.0, 1.25, maxf(out.y, 0.0)), _came.dot(f))
	exo.through = 0.35
	exo.air_jumps = tune.air_jumps
	exo.give_dash()
	if not exo.on_foot or f.y > 0.2:
		exo._leave_floor()

## Going in fast makes it worse for them: up to twice the harm at 30 m/s.
func momentum(speed: float) -> float:
	return 1.0 + clampf((speed - 8.0) / 22.0, 0.0, 1.0)

static func deal(thing: Object, h: Hit) -> void:
	var r := Phys.receiver(thing)
	if r != null:
		r.call(&"take_hit", h)
	elif Phys.movable(thing):
		Phys.push(thing, h.dir * h.push, h.at)

## What does not give way throws the exo back: off a wall, or up from the street.
func _recoil(a: Dictionary, f: Vector3) -> void:
	var m := Phys.mass(a.collider) if is_instance_valid(a.collider) else 0.0
	var firm := 1.0 if m == INF else clampf(m / 6000.0, 0.0, 1.0)
	if not ram:
		if firm > 0.5 and not exo.on_foot:
			exo.kick(-f * 2.0)
		return
	var down := f.dot(-a.normal)
	if a.normal.y > 0.6 and f.y < -0.6:
		var up := lerpf(8.0, 17.5, power)
		exo.velocity.y = maxf(exo.velocity.y, 0.0) * 0.3 + up
		exo._leave_floor()
		exo.air_jumps = exo.tune.air_jumps
		exo.jumped.emit(&"pile")
	else:
		exo.velocity = exo.velocity.lerp(-f * lerpf(3.0, 8.0, power) * down, firm)

# --- spikes -----------------------------------------------------------------

func _set_spike(a: Dictionary, f: Vector3) -> void:
	var s := RailSpike.new()
	s.exo = exo
	s.plant(a.collider, a.position, f, a.get("shape", -1))
	spikes.append(s)
	if spikes.size() > 8:
		spikes[0].drop()
	exo.spike_set.emit(s)
	Fx.play(&"spike_set", a.position, 0.6 + power, a.normal)

## A spike in reach near the crosshair: the next blow goes to its head.
func _spike_ahead() -> RailSpike:
	var from := exo.eye.eye_now()
	var f := exo.eye.forward()
	var best: RailSpike = null
	var near := 1.15
	for s in spikes:
		if not s.set_in:
			continue
		var to := s.head() - from
		var along := to.dot(f)
		if along < 0.2 or along > exo.tune.reach + 0.7:
			continue
		var off := (to - f * along).length()
		if off < near:
			near = off
			best = s
	return best

func _drive(s: RailSpike) -> void:
	hit_something = true
	var tune := exo.tune
	var f := exo.eye.forward()
	var bonus := momentum(maxf(0.0, exo.velocity.dot(f)))
	var h := Hit.make(Hit.SPIKE, tune.spike_drive * lerpf(0.65, 1.0, power) * bonus, s.global_position, s.dir(), exo, s)
	h.push = lerpf(6000.0, 14000.0, power) * bonus
	h.stun = 1.6
	h.radius = 2.2
	h.heavy = true
	h.speed = exo.velocity.length()
	h.shape = s.shape
	var on := s.on
	_give_back(h, on)
	s.drive_home()
	spikes.erase(s)
	if is_instance_valid(on):
		deal(on, h)
		_stagger(h, on)
	exo.spike_driven.emit(s)
	exo.pile_hit.emit(h)
	Fx.play(&"spike_blast", h.at, 1.6 + power, -h.dir)
	Fx.hit(h.at, -h.dir, 2.5, on)
	Game.hitstop(0.12)
	exo.eye.push(Vector3(0, 0, 1.4), Vector3(0.9, 0.2, 0.5))
	if not exo.on_foot:
		exo.velocity = exo.velocity * 0.2 - f * 5.0 + Vector3.UP * 5.0
		exo.air_jumps = tune.air_jumps

# --- the slam ---------------------------------------------------------------

func on_land(speed: float) -> void:
	if state != State.SLAM:
		return
	var tune := exo.tune
	var force := clampf(speed / 44.0, 0.5, 1.4)
	var at := exo.global_position
	var under := exo.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.6)
	var radius := lerpf(5.0, 9.0, power) * force
	exo.blast(at + Vector3.UP * 0.4, radius, lerpf(4000.0, 9000.0, power) * force, lerpf(45.0, 95.0, power) * force, Hit.SLAM,
		Vector3.ZERO, PI, true)
	if not under.is_empty():
		var h := Hit.make(Hit.SLAM, lerpf(90.0, 180.0, power) * force, under.position, Vector3.DOWN, exo, exo, 9000.0 * force, 1.2)
		h.heavy = true
		h.radius = 1.8
		h.speed = speed
		h.shape = under.get("shape", -1)
		deal(under.collider, h)
		Fx.hit(under.position, under.normal, 2.0, under.collider)
	exo.slammed.emit(at, power)
	Fx.play(&"driver_hit", at, 2.2 + power, Vector3.UP)
	Game.hitstop(0.09)
	exo.velocity.y = tune.jump * 0.62
	exo._leave_floor()
	exo.air_jumps = tune.air_jumps
	back_time = 0.4
	hit_something = true
	_go(State.BACK)

func hud_state() -> Dictionary:
	var ready := 1.0
	if state == State.BACK:
		ready = clampf(t / back_time, 0.0, 1.0)
	return {ready = ready, charge = 1.0 if gift > 0.0 else level, spikes = spikes.size()}
