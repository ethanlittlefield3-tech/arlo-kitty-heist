class_name HornetReact
extends FlyerReact
## A machine that hangs on four rotors has a weak side for everything. Water chokes them and it
## drops; current sets its gun off; fire gets into the rocket tubes. A fork shakes the hatch over
## its battery open until it rolls the thing off. And whoever lands on its back stays there, with
## that hatch wide open before him.

const CHOKES := 0.52           ## seconds its rotors stand still when water gets into them,
const CATCHES := 1.3           ## how long they then howl to catch the fall: about five metres in all
const HOWL := 15.0             ## m/s² of that
const COOKS := 2.2             ## seconds of fire until its rockets go off in their tubes
const COOKED := 60.0           ## points
const JITTER := 0.11           ## seconds between two rounds while the current is in its gun
const RATTLES := 0.7           ## seconds until a fork on its body has the hatch open,
const ROLLS := 3.0             ## and until it has had enough and rolls,
const ROLL := 1.75             ## and how long that takes to throw the thing off
const STUCK := 5.0             ## seconds it lets a rail spike in its back be
const PULLS := 3.0             ## times it throws itself against a cable until that gives

var _tubes := INF              # seconds until the rockets go
var _current := 0.0            # seconds its gun still goes off by itself
var _round := 0.0
var _rolling := -1.0           # seconds it has been rolling something off, below 0: it is not
var _was_pulling := false
var _catches := 0.0


func _ready() -> void:
	top_speed = 13.0
	# A cable is its own business (`Hornet._yank`): here is only counted how often it pulled.
	patience = INF
	limps_at = 0.3
	super()


func _more(dt: float) -> void:
	super(dt)
	_cook(dt)
	_go_off(dt)
	_count_pulls()
	_catches -= dt
	if _catches > 0.0 and robot.velocity().y < -2.0 and robot.call(&"rotors_running") > 2:
		robot.core.apply_central_force(Vector3.UP * robot.mass_total * HOWL)


# ------------------------------------------------------------ fire, water, current

func _notice(what: StringName) -> void:
	if what == &"fire":
		_tubes = COOKS


## Its rockets sit in the flames. Once they are out in time, nothing happens.
func _cook(dt: float) -> void:
	if fire <= 0.0:
		_tubes = INF
		return
	_tubes -= dt
	if _tubes > 0.0 or _tubes == INF:
		return
	_tubes = INF
	var burns := fire
	var side := 1.0 if randf() < 0.5 else -1.0
	var at := robot.core.global_transform * Vector3(0.72 * side, -0.24, -0.35)
	Fx.play(&"rocket_blast", at, 0.7)
	var h := Hit.make(Hit.BLAST, COOKED / robot.core.armor, at, robot.core.global_basis.x * -side, _fire_by if is_instance_valid(_fire_by) else null)
	h.push = robot.mass_total * 5.0
	robot.core.take_hit(h)
	if robot.dead:
		return
	# Its own blast does not set it alight all over again.
	fire = minf(fire, burns)
	_call(&"_jam_rotor", [0 if side < 0.0 else 1, 1.4, at])


func soak(seconds := WETS) -> void:
	var dry := wet <= 0.0
	super(seconds)
	if dry and not robot.dead:
		_bare(&"water")
		_catches = CHOKES + CATCHES
		for i in 4:
			_call(&"_jam_rotor", [i, CHOKES * randf_range(0.85, 1.1), robot.center()])


func zap(points: float, by: Node = null) -> void:
	super(points, by)
	_current = clampf(points / 60.0, 0.4, 1.2)


## The current is in its gun: it goes off at whatever it happens to point at, its own friends too.
func _go_off(dt: float) -> void:
	if _current <= 0.0:
		return
	_current -= dt
	_round -= dt
	if _round > 0.0 or not robot.has(&"Turret") or not robot.has_method(&"gun_dir"):
		return
	_round = JITTER
	var dir: Vector3 = robot.call(&"gun_dir")
	_call(&"_shoot", [(dir + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.4), randf_range(-1, 1))).normalized(), 0.05, 4.2])


# ------------------------------------------------------------ what sits on it

func _own_way(what: StringName, seconds: float, dt: float) -> bool:
	match what:
		&"fork":
			var on := _part_of_fork()
			if on != robot.core and on != robot.part(&"Battery"):
				return false       # on a rotor: that one is lost, and rolling does not help
			if seconds > RATTLES and seconds < ROLLS:
				_open_hatch()
			return _roll_off(what, seconds > ROLLS, dt, _drop_fork)
		&"spike":
			return _roll_off(what, seconds > STUCK, dt, _pull_spike)
	return false


func _part_of_fork() -> Node3D:
	var belt := _belt()
	for f in belt.resonator.forks if belt and belt.resonator else []:
		if f.sits and f.grip and f.grip.robot == robot:
			return f.grip.body
	return null


func _open_hatch() -> void:
	if robot.get(&"doing") != Hornet.Do.COOL and robot.get(&"doing") != Hornet.Do.SHAKE:
		_call(&"attack_over")
		_call(&"_begin", [Hornet.Do.COOL])


## It rolls from side to side until what sits on it has let go. Its own brain does the flying.
func _roll_off(what: StringName, now: bool, dt: float, off: Callable) -> bool:
	if not now or _call_it(&"limping") or _call_it(&"falling"):
		_rolling = -1.0
		return false
	if _rolling < 0.0:
		_rolling = 0.0
		_call(&"attack_over")
		_call(&"_begin", [Hornet.Do.SHAKE])
	_rolling += dt
	if _rolling > ROLL:
		_rolling = -1.0
		heaved.emit(what, robot.center(), Vector3.UP, 0.8)
		off.call(_fork_at() if off == _drop_fork else _spike_at())
	return false


func _call_it(what: StringName) -> bool:
	return robot.has_method(what) and robot.call(what) == true


## Each time it has thrown itself against a cable the hook sits looser. It feels where one pulls that
## hangs on an arm or a rotor; where one is that sits on its body, it has to be told.
func _count_pulls() -> void:
	if _n % 10 == 0 and robot.get(&"_leash") is Vector3:
		var c := _worst_cable()
		if c and (c.a if c.a.robot == robot else c.b).body == robot.core:
			var far := (c.b if c.a.robot == robot else c.a).last - robot.center()
			robot.set(&"_leash", far.normalized())
	var pulls := float(robot.get(&"_yank_t")) > 1.3 if robot.get(&"_yank_t") != null else false
	if _was_pulling and not pulls:
		var l := _worst_cable()
		if l:
			l.wear += 1.0 / PULLS
			var at := (l.a if l.a.robot == robot else l.b).pos()
			heaved.emit(&"cable", at, Vector3.UP, 1.0)
			if l.wear >= 0.999:
				_belt().tether.snap(l, at)
	_was_pulling = pulls


# ------------------------------------------------------------ the player on it

func _carries_him(part: RobotPart) -> bool:
	return part == robot.core or part.id == &"Battery"


## Both feet on its back: the hatch springs open under him.
func _run_down(part: RobotPart, _speed: float, stomp: bool) -> void:
	if stomp and _carries_him(part):
		_open_hatch()
