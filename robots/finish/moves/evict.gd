extends FinishMove
## The Landlord's own end. The pile breaks its heart open, the left hand goes in up to the elbow
## and pulls what burns in there out of it, cable by cable. Then away from there, backwards, and
## the house comes down on the empty place.

const CENTER := Vector3(0, 1.4, 0)   ## of the glowing ball, on the heart
const BALL := 1.05                   ## its radius
const NEAR := 6.0                    ## metres from the eye to it: his arms do the last step

const BREAK := 0.3
const HAND := 0.52
const JERKS: Array[float] = [0.76, 0.98, 1.18]
const OUT := 1.3
const LEAVE := 1.42
const CLEAR := 23.0                  ## metres a second he leaves with

var _boss: Landlord
var _to := Vector3.BACK              ## flat, from the heart to him
var _side := Vector3.RIGHT           ## to his right
var _hole := Vector3.ZERO            ## in the ball's skin, on the heart
var _in := Vector3.FORWARD           ## the way in, on the heart
var _core: HeartCore
var _cords: RipCords
var _ball: BrokenBall
var _jerk := 0


## Where he would lay hands on it, or INF when he cannot from here.
static func at_hand(r: Robot, who: Exo) -> Vector3:
	var boss := r as Landlord
	var p := boss.heart.global_transform * CENTER
	var y := boss.on_deck(who).y
	return p if y > -0.5 and y < 3.0 and who.eye.eye_now().distance_to(p) < NEAR else Vector3.INF


func _write() -> void:
	title = &"evict"
	long = LEAVE + 0.02
	strings = false
	_boss = robot as Landlord
	_boss.hold_still(4.0)
	var h := _boss.heart
	var d := exo.eye.eye_now() - h.global_transform * CENTER
	_to = Vector3(d.x, 0.0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.1 else -exo.facing()
	_side = Vector3.UP.cross(_to)
	var out := (_to + Vector3.UP * 0.25).normalized()
	_in = -(h.global_basis.inverse() * out).normalized()
	_hole = CENTER - _in * BALL
	var eye := func(away: float) -> Vector3:
		var at := Seen.at(h) * CENTER + _to * (BALL + away)
		at.y = Seen.at(h).origin.y + exo.tune.eye
		return at
	key(&"eye", 0.0, exo.eye.eye_now())
	key(&"eye", 0.2, eye.bind(1.15))
	key(&"eye", HAND, eye.bind(0.82))
	key(&"eye", OUT, eye.bind(1.3))
	key(&"look", 0.0, on(h, _hole))
	var tip := func(back: float) -> Transform3D:
		return Seen.hand(Seen.at(h) * _hole - _way() * back + _side * 0.04, _way())
	var hip := func(back: float, aside: float, low: float) -> Transform3D:
		var goal := Seen.at(h) * _hole
		var at := goal - _way() * back + _side * aside + Vector3.DOWN * low
		return Seen.hand(at, (goal - at).normalized())
	# From the hip, so that the pile does not stand in front of what it is going to break.
	key(&"right", 0.04, hip.bind(0.85, 0.55, 0.5))
	key(&"right", BREAK - 0.07, hip.bind(0.72, 0.36, 0.34))
	key(&"right", BREAK, tip.bind(-0.1))
	# Then it is set against the ball beside the hole, and pushes.
	var brace := func() -> Transform3D:
		var on_it := (_way() * -1.0 + _side * 0.95 + Vector3.DOWN * 0.1).normalized() * BALL
		return Seen.hand(Seen.at(h) * CENTER + on_it, (-on_it.normalized() + _way()).normalized())
	key(&"right", HAND, brace)
	key(&"right", OUT, null)
	key(&"left", 0.0, func() -> Transform3D: return Seen.hand(Seen.at(h) * _hole - _way() * 0.7 - _side * 0.4, _way(), _palm_back()))
	key(&"left", BREAK + 0.05, func() -> Transform3D: return Seen.hand(Seen.at(h) * _hole - _way() * 0.45 - _side * 0.2, _way(), _palm_back()))
	key(&"left", HAND, func() -> Transform3D: return Seen.hand(_heart_at(), _way(), _palm_back()))
	key(&"left", OUT, null)
	key(&"grip", 0.0, 0.0)
	key(&"grip", HAND - 0.05, 0.0)
	key(&"grip", HAND + 0.04, 0.75)
	beat(BREAK, _break_open)
	beat(HAND, _take_hold)
	for at in JERKS:
		beat(at, _jerk_it)
	beat(OUT, _out)
	beat(LEAVE, _leave)


## The way in, in the world.
func _way() -> Vector3:
	return (Seen.at(_boss.heart).basis * _in).normalized()


func _palm_back() -> Vector3:
	return (Vector3.UP * 0.6 - _side).normalized()


## Where the thing in his hand is: deep inside, a hand's width nearer with every cable.
func _heart_at() -> Vector3:
	var far := 0.42 - 0.2 * _jerk - 0.1 * rise(HAND, OUT)
	far += 0.09 * knock(JERKS[_jerk - 1], 12.0) if _jerk > 0 else 0.0
	return Seen.at(_boss.heart) * _hole + _way() * far + Vector3.UP * 0.02 * sin(t * 61.0) * rise(HAND, HAND + 0.1)


func _break_open() -> void:
	var at := Seen.at(_boss.heart) * _hole
	stroke(at, _way(), 0.8)
	Fx.play(&"glass_break", at, 1.6, -_way())
	_boss.house.jolt(0.35)
	Game.slowmo(0.4, 0.1)
	for c in _boss.heart.get_children():
		if c is MeshInstance3D:
			_ball = BrokenBall.open(c, (c as Node3D).transform.affine_inverse() * CENTER, BALL, _in)
			break
	_lay_bare()


## What burns in there can be seen now, and what it hangs on.
func _lay_bare() -> void:
	_core = HeartCore.new()
	_core.freeze = true
	_core.collision_layer = 0
	_core.collision_mask = 0
	_core.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.home().add_child(_core)
	_core.global_position = _heart_at()
	_cords = RipCords.new()
	Game.home().add_child(_cords)
	for i in 6:
		var a := TAU * i / 6.0
		var off := Vector3(cos(a), sin(a), 0.0)
		var root := CENTER + _in * 0.1 + Basis.looking_at(_in, Vector3.UP) * off * 0.5
		_cords.add(func() -> Vector3: return Seen.at(_boss.heart) * root,
			func() -> Vector3: return _core.global_transform * (off * 0.2 + Vector3.DOWN * 0.18) if is_instance_valid(_core) else Vector3.ZERO,
			0.03 + 0.012 * (i % 2), 0.75 + 0.09 * i, Vector3(off.x, off.y - 0.8, 0.0))


func _take_hold() -> void:
	Fx.play(&"grapple_hit", _heart_at(), 1.4, _to)
	Fx.play(&"kite_zap", _heart_at(), 0.9, _to)
	Game.hitstop(0.04)
	exo.eye.push(Vector3(0, -0.05, -0.7), Vector3(-0.15, 0.25, 0.15))


func _jerk_it() -> void:
	_jerk += 1
	for i in 2:
		Fx.play(&"metal_snap", _cords.snap(), 0.7 + 0.3 * _jerk, _to)
	Fx.play(&"kite_zap", _heart_at(), 0.6 + 0.2 * _jerk, _to)
	Fx.play(&"landlord_tilt" if _jerk == 2 else &"dust_fall", _boss.tray.global_position, 1.0 + 0.4 * _jerk)
	_boss.house.jolt(0.25 + 0.12 * _jerk)
	Game.hitstop(0.025)
	exo.eye.push(Vector3(0, 0.08, 0.55), Vector3(0.28, -0.12, 0.2 if _jerk % 2 == 0 else -0.2))


func _out() -> void:
	_cords.finish()
	Fx.play(&"robot_part_off", _heart_at(), 2.4, _to)
	Fx.play(&"landlord_stagger", _boss.center(), 2.0)
	Game.hitstop(0.08)
	Game.slowmo(0.3, 0.2)
	exo.eye.push(Vector3(0, 0.15, 1.8), Vector3(0.8, -0.3, 0.45))
	_core.set_meta(&"by", exo)
	Wreck.adopt(_core, &"robot")
	var on_it := _core.global_transform.affine_inverse() * Seen.hand(_core.global_position, _way(), _palm_back())
	(exo.moves as RipMoves).take(_core, on_it, &"heart")


## Backwards out between two columns, the shortest way he came from.
func _leave() -> void:
	kill(Seen.at(_boss.heart) * CENTER, -_to, 0.0)
	var deck := _boss.core.global_basis
	var way := deck.inverse() * _to
	way = Vector3(signf(way.x), 0, 0) if absf(way.x) * 1.15 > absf(way.z) else Vector3(0, 0, signf(way.z))
	# What still stands of it does not catch him on his way out.
	keep_apart(0.7)
	exo._leave_floor()
	leave((deck * way).slide(Vector3.UP).normalized() * CLEAR + Vector3.UP * 2.2)
	exo.eye.push(Vector3(0, -0.2, 1.2), Vector3(0.35, 0.0, 0.1))


## What only the picture needs, every frame: the thing is where the hand is, the ball flickers.
func _draw(clock: float) -> void:
	if is_instance_valid(_core) and clock < OUT:
		var palm := exo.palm_l.global_transform
		var held := Transform3D(palm.basis.orthonormalized(), palm.origin - palm.basis.y.normalized() * HeartCore.R * 0.5)
		# Until the fist has it, it hangs where it always hung.
		var hung := Transform3D(Seen.at(_boss.heart).basis.orthonormalized(), _heart_at())
		_core.global_transform = hung.interpolate_with(held, rise(HAND - 0.06, HAND + 0.04))
	if is_instance_valid(_ball):
		_ball.fire(_core.global_position if is_instance_valid(_core) else Vector3.ZERO, 1.4 if is_instance_valid(_core) and clock < OUT + 0.12 else 0.0)
	var level := 1.0 + 0.5 * sin(clock * 9.0)
	if clock > BREAK:
		level = lerpf(1.6, 0.5, clampf((clock - BREAK) / (OUT - BREAK), 0.0, 1.0)) * (0.65 + 0.35 * sin(clock * 53.0)) + 1.6 * knock(BREAK, 10.0)
	if clock > OUT:
		level = 0.03
	_boss.heart.set_glow(level)
	_boss._shine.light_energy = level * 2.4


func stop() -> void:
	if over:
		return
	super()
	if is_instance_valid(_cords):
		_cords.finish()
	if is_instance_valid(_core) and (exo.moves as RipMoves).holding() != _core:
		_core.queue_free()

