extends FinishMove
## The Paver's own end: it chokes on its own flap. He leaps up beside its hopper, tears the flap on
## his side off, rams it down its throat and nails it in with the pile. It bursts behind him while
## he is on his way down. What he has in his fist already serves as well.
##
## Everything is said in the hopper's own frame as he sees it from his side: X towards him, Y up out
## of the machine, Z to his left, zero in the middle of the hopper at the height of the hull's middle.

const NEAR := 7.6                    ## metres from the eye to its throat, one leap
const HOPPER := Vector3(0, 0, -1.15) ## on the hull
const MOUTH := Vector3(0, 1.05, 0)   ## the upper side of its throat
const HINGE := Vector3(0.95, 0.85, 0)
const OPEN := 0.476                  ## radians a flap hangs out when it is thrown open
const IN := 0.55                     ## metres the pile drives it further in
const COCKED := Vector3(0.40, -0.15, -0.72)     ## the tip of the pile before the blow, as he sees it

const TEAR := 0.27                   ## seconds from the hand closing to the flap in his hand
const OVER := 0.23                   ## and from there to its edge in the throat
const HOP := 0.2                     ## and to the blow
const BURST := 0.22                  ## seconds after his leap it goes off

## How the far end of a piece hangs under the hand that rams it: away from his palm, and how far
## the whole leans towards him.
const LEANS := {HeldPiece.Kind.PLATE: 0.3, HeldPiece.Kind.LUMP: 0.1, HeldPiece.Kind.CLUB: 0.3, HeldPiece.Kind.RAM: 0.6}

var slam_at := 0.0
var stroke_at := 0.0

var _s := 1.0                        ## 1: he is on its right side, -1: on its left
var _flap: RobotPart                 ## the one that he tears off
var _spot: RipSpot
var _cords: RipCords
var _go := 0.2                       ## he is there
var _rip := 0.0
var _load: HeldPiece                 ## what is stuck in its throat
var _place := Transform3D.IDENTITY   ## and where, on the hull
var _drop := Vector3.DOWN            ## the way it goes in, on the hull
var _from := Transform3D.IDENTITY    ## his palm as the flap came off, on the hull
var _sort := HeldPiece.Kind.PLATE    ## what kind of piece it is
var _long := 1.35                    ## metres from his palm to the far end of it
var _goal := Callable()              ## where the pile strikes, in the hopper's frame
var _shut := {}                      ## the flaps -> radians they were shut as it was caught
var _bolts := 0
var _said := -1


static func at_hand(r: Robot, who: Exo) -> Vector3:
	if not r.has(&"throat") or r.core.global_basis.y.y < 0.75:
		return Vector3.INF
	var at := r.core.global_transform * (HOPPER + MOUTH)
	return at if who.eye.eye_now().distance_to(at) < NEAR else Vector3.INF


func _write() -> void:
	title = &"feed"
	tail = BURST + 0.3
	var hull := robot.core
	var l := hull.global_transform.affine_inverse() * exo.eye.eye_now()
	_s = 1.0 if l.x >= 0.0 else -1.0
	var has_one := hands().holding() != null
	if not has_one and not robot.has(_wing(_s)) and robot.has(_wing(-_s)):
		_s = -_s
	_flap = robot.part(_wing(_s)) if not has_one and robot.has(_wing(_s)) else null
	for s: float in [-1.0, 1.0]:
		if robot.has(_wing(s)):
			var p := robot.part(_wing(s))
			_shut[p] = (hull.global_basis.inverse() * p.global_basis).get_euler().z * s
	for id: StringName in [&"fork", &"drum"]:
		puppet.stands(robot.part(id))
	_way_there(l)
	if _flap != null:
		_tear_keys()
	else:
		_rip = _go
		slam_at = _go + 0.14
		key(&"look", 0.0, _at(0.2, 1.1))
	if has_one or _flap != null:
		_ram_keys()
	else:
		_pile_keys()


static func _wing(s: float) -> StringName:
	return &"wing_r" if s > 0.0 else &"wing_l"


func hands() -> RipMoves:
	return exo.moves as RipMoves


# --- where things are ----------------------------------------------------------------------

## The hopper as he sees it from his side.
func _frame() -> Transform3D:
	return Seen.at(robot.core) * Transform3D(Basis(Vector3(_s, 0, 0), Vector3.UP, Vector3(0, 0, _s)), HOPPER)


func _at(x: float, y: float, z := 0.0) -> Callable:
	return func() -> Vector3: return _frame() * Vector3(x, y, z)


## His palm on the upper end of a piece that stands in the hopper: at `at`, leaning towards him,
## and askew by `roll`, so that a corner goes first.
func _palm(at: Vector3, lean: float, roll := 0.0) -> Transform3D:
	var up := Vector3(sin(lean), cos(lean), 0)
	var b: Basis
	match _sort:
		HeldPiece.Kind.CLUB:
			# The far end is on the side of his thumb.
			b = Basis(-up, Vector3.FORWARD, Vector3(up.y, -up.x, 0))
		HeldPiece.Kind.RAM:
			# And here it is ahead of his fingers.
			b = Basis(Vector3.FORWARD, Vector3(-up.y, up.x, 0), up)
		_:
			b = Basis(Vector3.FORWARD, up, Vector3(up.y, -up.x, 0))
	return _frame() * Transform3D(Basis(Vector3.RIGHT, roll) * b, at)


# --- the keys ------------------------------------------------------------------------------

## One leap to the hopper's edge, round the engine if he comes from behind, over the machine if the
## only flap is on the other side.
func _way_there(l: Vector3) -> void:
	var to := robot.core.global_transform.affine_inverse() * (_frame() * Vector3(2.5, 2.5, 0.05))
	var via := Vector3.INF
	if l.x * _s < 0.0 and l.y < 3.5:
		via = Vector3(0, 4.0, HOPPER.z)
	elif l.z > 2.2 and absf(l.x) < 2.6 and l.y < 3.0:
		via = Vector3(2.8 * _s, 1.75, 2.1)
	var far := l.distance_to(to) if via == Vector3.INF else l.distance_to(via) + via.distance_to(to)
	_go = clampf(far / 20.0, 0.15, 0.36)
	key(&"eye", 0.0, exo.eye.eye_now())
	if via != Vector3.INF:
		_go = clampf(far / 21.0, 0.3, 0.46)
		key(&"eye", _go * l.distance_to(via) / far, func() -> Vector3: return Seen.at(robot.core) * via)
	beat(_go, _land)


func _tear_keys() -> void:
	_rip = _go + TEAR
	slam_at = _rip + OVER
	key(&"eye", _go, _at(2.5, 2.5, 0.05))
	key(&"eye", _rip, _at(2.95, 2.1, 0.1))
	_spot = RipSpot.new()
	_spot.on = _flap
	# Where he will take it: by its free edge, as it hangs when it is thrown open.
	var open := _frame() * Transform3D(Basis(Vector3.BACK, -OPEN), HINGE)
	if _s < 0.0:
		open.basis = open.basis * Basis(Vector3.UP, PI)
	var eye: Vector3 = _frame() * Vector3(2.5, 2.4, 0.42)
	_spot.by_the_edge(open, eye)
	key(&"left", 0.0, func() -> Transform3D:
		var p := _spot.palm()
		return p.translated(p.basis.y * 0.45))
	key(&"left", _go, _spot.palm)
	key(&"left", _rip, func() -> Transform3D: return Seen.at(robot.core) * _from if _flap.loose else _spot.palm())
	key(&"grip", 0.0, 0.0)
	key(&"grip", _go, 1.0)
	key(&"look", 0.0, _at(1.25, 1.45))
	key(&"look", _rip, _at(1.5, 1.3))
	for i in 3:
		beat(_go + TEAR * [0.35, 0.62, 0.86][i], _snap)
	beat(_rip, _torn)


## Its far end into the throat, then the pile on its near one.
func _ram_keys() -> void:
	stroke_at = slam_at + HOP
	if _flap == null:
		var h := hands().held
		_sort = h.kind
		_long = h.length()
		key(&"grip", 0.0, RipMoves.GRIP[_sort])
	var lean: float = LEANS[_sort]
	var high := func() -> Vector3:
		# Where his hand is when the far end is in its throat.
		return Vector3(clampf(_long * sin(lean), 0.3, 0.9), clampf(0.5 + _long * cos(lean), 1.3, 2.3), 0.3)
	var hand := func(up: float, out: float, more: float, roll: float) -> Transform3D:
		return _palm((high.call() as Vector3) + Vector3(out, up, 0), lean + more, roll)
	if _flap != null:
		key(&"left", _rip + OVER * 0.55, hand.bind(0.5, 0.8, 0.45, 0.1))
	else:
		key(&"left", 0.0, func() -> Transform3D: return exo.palm_l.global_transform)
		key(&"left", slam_at - 0.09, hand.bind(0.55, 0.35, 0.15, 0.1))
	key(&"left", slam_at, hand.bind(0.0, 0.0, 0.0, 0.16))
	key(&"left", stroke_at + 0.02, hand.bind(0.04, 0.0, 0.0, 0.16))
	key(&"left", stroke_at + 0.05, null)
	var eye := func(back: float, up: float) -> Vector3:
		return _frame() * ((high.call() as Vector3) + Vector3(back, up, -0.2))
	if _flap != null:
		key(&"eye", _rip + OVER * 0.5, eye.bind(1.3, 1.0))
	key(&"eye", slam_at, eye.bind(0.95, 0.9))
	key(&"eye", stroke_at - 0.06, eye.bind(0.75, 1.42))
	key(&"eye", stroke_at + 0.06, eye.bind(0.8, 1.1))
	key(&"look", slam_at, func() -> Vector3: return _frame() * ((high.call() as Vector3) + Vector3(-0.2, -0.2, -0.3)))
	_strike_keys(func() -> Vector3: return (high.call() as Vector3) + Vector3(0.0, 0.03, -0.4 if _sort == HeldPiece.Kind.PLATE else -0.1))
	beat(slam_at, _slam)
	beat(stroke_at, _drive_in)
	_leave_keys(stroke_at + 0.1)


## Nothing to ram in: the pile alone, twice, right into the glow.
func _pile_keys() -> void:
	stroke_at = slam_at + 0.12
	key(&"eye", slam_at, _at(1.45, 2.75))
	key(&"eye", stroke_at + 0.12, _at(1.3, 3.0))
	key(&"eye", stroke_at + 0.24, _at(1.15, 2.6))
	key(&"look", 0.0, _at(0.2, 1.0))
	# The left hand holds on to the hopper's edge.
	key(&"left", 0.0, func() -> Transform3D: return _frame() * Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(1.1, 1.6, 0.6)))
	key(&"left", _go, func() -> Transform3D: return _frame() * Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(0.95, 1.12, 0.6)))
	key(&"grip", 0.0, 0.1)
	key(&"grip", _go, 0.8)
	var goal := func() -> Vector3: return Vector3(0.05, 1.05, -0.1)
	_strike_keys(goal)
	beat(stroke_at, func() -> void: _blow(0.5))
	var again := stroke_at + 0.24
	key(&"right", again - 0.07, _tip.bind(goal, 0.1))
	key(&"right", again, _tip.bind(goal, 1.0))
	beat(again, func() -> void:
		_blow(1.0)
		_choke())
	_leave_keys(again + 0.1)


## The pile, from where he has it drawn back at his shoulder (0) to what it strikes (1).
func _tip(goal: Callable, k: float) -> Transform3D:
	var see := Transform3D(exo.eye.basis_now(), exo.eye.eye_now())
	var from := see * COCKED
	var to: Vector3 = _frame() * (goal.call() as Vector3)
	return Seen.hand(from.lerp(to, k), (to - from).normalized(), see.basis.y)


func _strike_keys(goal: Callable) -> void:
	key(&"right", maxf(slam_at - 0.12, 0.03), _tip.bind(goal, 0.0))
	key(&"right", stroke_at - 0.05, _tip.bind(goal, 0.0))
	key(&"right", stroke_at, _tip.bind(goal, 1.0))
	_goal = goal


func _leave_keys(when: float) -> void:
	key(&"right", when, null)
	long = when + 0.02
	beat(when, _leave)
	beat(when + BURST * 0.4, _splutter)
	beat(when + BURST, _burst)


# --- what happens --------------------------------------------------------------------------

func _land() -> void:
	Sfx.play(&"land", _frame() * Vector3(2.0, -0.1, 0))
	exo.eye.push(Vector3(0, -0.35, 0), Vector3(-0.35, 0, 0))
	if _flap == null:
		return
	_spot.grab()
	_cords = _spot.tie()
	Fx.play(&"grapple_hit", _spot.grip(), 1.3, _spot.pull_way())
	Game.hitstop(0.03)


func _snap() -> void:
	_bolts += 1
	Fx.play(&"metal_snap", _cords.snap(), 0.6 + 0.25 * _bolts, _spot.pull_way())
	exo.eye.push(Vector3(0, 0.05, 0.3), Vector3(0.12, -0.1, 0.14 if _bolts % 2 == 0 else -0.14))


## It is off: from here on it is a piece in his fist like any other, and the hand leads.
func _torn() -> void:
	var at := _spot.grip()
	var way := _spot.pull_way()
	var palm := _spot.palm_on_piece()
	_from = robot.core.global_transform.affine_inverse() * (_flap.global_transform * palm)
	_cords.finish()
	var piece := _spot.take_out()
	hands().take(piece, palm, &"torn")
	Fx.play(&"robot_part_off", at, 1.6, way)
	Game.hitstop(0.05)
	exo.eye.push(Vector3(0, 0.1, 0.9), Vector3(0.5, -0.3, 0.4))
	robot.set(&"_flash", 1.0)


func _slam() -> void:
	var at := _frame() * MOUTH
	Fx.play(&"paver_jam", at, 1.0, Vector3.UP)
	Fx.play(&"metal_groan", at, 1.3, Vector3.UP)
	Fx.play(&"robot_weak_hit", at, 1.2, Vector3.UP)
	Game.hitstop(0.04)
	exo.eye.push(Vector3(0, -0.4, -0.5), Vector3(-0.45, 0.15, 0.2))


func _blow(power: float) -> void:
	var tip := _tip(_goal, 1.0)
	stroke(tip.origin, -tip.basis.z, power)


## The pile on the end that stands out: it goes in to stay.
func _drive_in() -> void:
	var h := hands().held
	if h != null and is_instance_valid(h.body):
		_load = h
		hands().held = null
		var back := robot.core.global_transform.affine_inverse()
		_place = back * h.body.global_transform
		var lean: float = LEANS[h.kind]
		_drop = Vector3(-sin(lean) * _s, -cos(lean), 0)
		h.body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		h.body.reset_physics_interpolation()
	_blow(1.0)
	_choke()


## From here on nothing saves it.
func _choke() -> void:
	seal()
	Fx.play(&"metal_groan", _frame() * MOUTH, 1.8, Vector3.UP)
	Fx.play(&"paver_jam", _frame() * MOUTH, 1.6, Vector3.UP)


## Off its side, backwards: it is in front of his eyes when it goes.
func _leave() -> void:
	keep_apart(0.8)
	exo._leave_floor()
	leave(_frame().basis * Vector3(11.5, 0, -0.5) + Vector3.UP * 4.5)
	exo.eye.push(Vector3(0, -0.3, 0.9), Vector3(0.5, 0.0, 0.1))
	key(&"look", t, func() -> Vector3: return _frame() * Vector3(0.0, 0.7, 0.0))


func _splutter() -> void:
	if is_instance_valid(robot) and not robot.dead:
		Fx.play(&"paver_jam", _frame() * MOUTH, 1.4, Vector3.UP)
		Fx.play(&"metal_groan", _frame() * MOUTH, 1.4, Vector3.UP)


func _burst() -> void:
	if not is_instance_valid(robot) or not is_instance_valid(robot.core):
		_spit(Vector3.UP * 4.0)
		return
	var at := _frame() * (MOUTH + Vector3.UP * 0.3)
	Fx.play(&"paver_burst", at, 2.4, Vector3.UP)
	Game.slowmo(0.4, 0.16)
	for s: float in [-1.0, 1.0]:
		if robot.has(_wing(s)):
			var p := robot.part(_wing(s))
			p.break_off((Vector3.UP * 9.0 + robot.core.global_basis.x * s * 7.0) * p.mass)
	_spit(robot.core.global_basis * Vector3(1.5 * _s, 15.0, -1.0))
	if not robot.dead:
		kill(at, (_frame().basis * Vector3(-1, 0.15, 0)).normalized(), 2500.0)


## What was rammed into it comes out again, the way it went in.
func _spit(v: Vector3) -> void:
	if _load == null or not is_instance_valid(_load.body):
		return
	var b := _load.body
	if b.has_meta(&"rip_blast"):
		b.queue_free()
	else:
		_load.let_go(v, Vector3(randf_range(-4, 4), randf_range(-2, 2), randf_range(4, 8)))
	_load = null


# --- how it is bent ------------------------------------------------------------------------

func _bend(_dt: float) -> void:
	for p: RobotPart in _shut:
		if not is_instance_valid(p) or p.loose or p.hold != RobotPart.Hold.SERVO:
			continue
		# Both flaps spring open under his feet.
		var s := 1.0 if p == robot.part(&"wing_r") else -1.0
		var way := lerpf(_shut[p], -OPEN, rise(0.0, _go * 0.9)) * s
		puppet.pose(p, Transform3D(Basis(Vector3.BACK, way), p.rest.origin))
	if _spot != null and t >= _go and t < _rip:
		var k := (t - _go) / TEAR
		_spot.draw_out(clampf(k * k * 0.6 + 0.4 * _bolts / 3.0, 0.0, 1.0), 0.0)
	var pull := rise(_go, _rip) * (1.0 - rise(_rip, _rip + 0.05)) if _flap != null else 0.0
	var down := 0.07 * knock(_go, 9.0) + 0.1 * knock(slam_at, 9.0) + 0.3 * knock(stroke_at, 7.0)
	var roll := -0.03 * knock(_go, 9.0) - 0.035 * pull + 0.03 * knock(_rip, 8.0) * (1.0 if _flap != null else 0.0) - 0.025 * knock(slam_at, 8.0)
	puppet.lean = Transform3D(Basis(Vector3.BACK, roll * _s) * Basis(Vector3.RIGHT, 0.02 * sin(t * 47.0) * rise(slam_at, stroke_at)), Vector3.DOWN * down)
	_carry_load()
	if hands().held != null:
		hands().held.led = rise(0.0, 0.15)
	var fire := 1.0 + 1.3 * rise(slam_at - 0.02, slam_at) + 2.0 * rise(stroke_at - 0.01, stroke_at + 0.02)
	glow(fire * (0.75 + 0.25 * sin(t * 55.0)))


## What sticks in its throat goes where the machine goes.
func _carry_load() -> void:
	if _load != null and is_instance_valid(_load.body) and is_instance_valid(robot) and is_instance_valid(robot.core):
		var far := IN * smoothstep(0.0, 1.0, clampf((t - stroke_at) / 0.05, 0.0, 1.0))
		_load.body.global_transform = robot.core.global_transform * _place.translated(_drop * far)


func _trail(_dt: float) -> void:
	_carry_load()
	if is_instance_valid(robot) and not robot.dead:
		robot.motion.shiver(1.0)


func stop() -> void:
	if over:
		return
	super()
	if is_instance_valid(_cords):
		_cords.finish()
	if _spot != null and t < _rip:
		_spot.let_go()
	if not sealed:
		_spit(Vector3.UP * 2.0)
