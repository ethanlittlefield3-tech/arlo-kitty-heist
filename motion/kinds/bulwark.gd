class_name BulwarkMotion
extends RobotMotion
## The Bulwark: two legs, and a tonne of shield in its hands. The shield is a weight of its own: it
## comes after the arms that lift it, swings on when they stop, and pulls the body along. The body
## gathers itself before a charge, a slam and a shove, goes into the blow and is thrown back by it.
##
## The Bulwark's own code says where the shield and the body should be, this says how they get there.
## It reads what the robot does from the robot itself. While `BulwarkFall` has it, down or getting up
## again, the posture is all that one's, and only the springs go on.

const HAND := 0.75                ## metres from the middle of the shield to each hand
const LOW := -2.5                 ## metres from there down to its lower edge
const WIDE := 2.2                 ## and to either side of it
const CLEAR := 0.20               ## metres its lower edge stays over the street, so kerbs pass under it

var bot: Bulwark
var _doing := -1
var _was_t := 0.0
var _held := false
var _p := Vector3.ZERO            # the shield in the robot's own axes, and how fast it goes there
var _pv := Vector3.ZERO
var _q := Quaternion.IDENTITY     # how it is turned, and how fast it turns
var _qv := Vector3.ZERO
var _calm := Vector4.ZERO         # the body's spring when nothing much happens,
var _quick := Vector4.ZERO        # and while a blow falls
var _tug := 0.0
var _swung := 1.0                 # the side its shield swings to when it is thrown out of step
var _scrape := 0
var _whom: PhysicsBody3D          # who is not in the shield's way while a blow falls


func _setup() -> void:
	bot = robot as Bulwark
	body_most = 0.55
	body_tilt = 0.44
	body_hz = 1.9
	body_damp = 0.36
	reels = 0.75
	idle = 1.3
	_calm = spring(body_hz, body_damp)
	_quick = spring(4.6, 0.5)
	for id: StringName in [&"upperarm_l", &"upperarm_r", &"forearm_l", &"forearm_r"]:
		var arm := joint(id)             # its hands stay on the shield
		arm.swings = 0.0
		arm.gives = 0.25
		arm.hangs = 0.0
	var plate := joint(&"shield").tune(6.0, 0.16)
	plate.swings = 0.0
	plate.gives = 0.3
	plate.hangs = 0.0
	plate.most = 0.14
	var head := joint(&"head").tune(3.2, 0.26)
	head.swings = 1.5
	head.most = 0.7
	var gun := joint(&"mortar").tune(4.2, 0.24)
	gun.hinge = Vector3.RIGHT
	gun.most = 0.3
	for id: StringName in [&"lid_l", &"lid_r"]:
		var lid := joint(id).tune(5.5, 0.14)
		lid.hinge = Vector3.UP
		lid.swings = 1.8
		lid.most = 0.34


func _on_opened(why: StringName, seconds: float) -> void:
	super(why, seconds)
	# Away from whoever has to get past it.
	var exo := Game.exo
	var side := (exo.global_position - robot.center()).dot(robot.core.global_basis.x) if is_instance_valid(exo) else 0.0
	_swung = -signf(side) if absf(side) > 0.3 else (1.0 if randf() > 0.5 else -1.0)
	_qv.y -= 3.0 * _swung


func apply(dt: float) -> void:
	super(dt)
	if _held and not bot.dead:
		_off_the_street()


func _more(dt: float) -> void:
	if bot.dead:
		return
	var off := _lies()
	if off or bot.flung or bot.is_hauled:
		_k = _calm
		_held = _held and not off
	else:
		_posture()
		_walk_on()
	if not off:
		_carry_shield(dt)
	var falls_on := bot.doing == Bulwark.BASH and absf(bot.t - Bulwark.DRAWN - 0.15) < 0.2 or bot.doing == Bulwark.SLAM and absf(bot.t - Bulwark.RAISED - 0.15) < 0.2
	_let_through(Game.exo as PhysicsBody3D if falls_on else null)
	_was_t = bot.t


## Its own code has it on the ground, or on its way up.
func _lies() -> bool:
	var down: Variant = bot.get(&"fall")
	return down is Object and is_instance_valid(down) and (down as Object).call(&"off")


## This moment of what it does has just come.
func _at(seconds: float) -> bool:
	return bot.t >= seconds and _was_t < seconds


## The blow itself is dealt by the Bulwark's own code. The plate must not run into the player as well:
## a body that does not give way would throw the whole robot round.
func _let_through(who: PhysicsBody3D) -> void:
	if who == _whom:
		return
	var plate := robot.part(&"shield")
	if plate:
		if is_instance_valid(_whom):
			plate.remove_collision_exception_with(_whom)
		if who:
			plate.add_collision_exception_with(who)
	_whom = who


# ------------------------------------------------------------ the body

func _posture() -> void:
	var t := bot.t
	if bot.doing != _doing:
		_doing = bot.doing
		_was_t = 0.0
	_k = _calm
	joint(&"head").aims = Vector3.ZERO
	if bot.aside > 0.0:
		_dragged_round()
		return
	match bot.doing:
		Bulwark.WIND:
			# Like a bull: the rump goes back, the shoulders shake, and it pulls back once more.
			var s := smoothstep(0.0, 0.5, t)
			var more := smoothstep(0.70, Bulwark.WIND_UP, t)
			carry += Vector3(0.0, -0.10 * s - 0.10 * more, 0.30 * s + 0.16 * more)
			carry_turn += Vector3(0.0, 0.07 * sin(t * 11.0) * s * (1.0 - more), 0.0)
			shiver(0.2 + 0.8 * smoothstep(0.3, Bulwark.WIND_UP, t))
		Bulwark.CHARGE:
			if t < 0.3:
				_k = _quick
			bot.gait.thump = 0.95
			joint(&"head").aims = Vector3(-0.22, 0.0, 0.0)
			shiver(0.35)
		Bulwark.BRAKE:
			# It stands on its heels, and what it was doing goes on without it when it stops.
			var s := 1.0 - smoothstep(0.35, 0.6, t)
			carry += Vector3(0.0, -0.08, 0.34) * s
			carry_turn.x += 0.10 * s
			if _at(0.45):
				_ov += Vector3(0.0, 0.3, -1.5)
				_rv.x -= 1.1
		Bulwark.SLAM: _slams(t)
		Bulwark.BASH:
			if t < Bulwark.DRAWN:
				var s := smoothstep(0.0, 0.36, t)
				carry += Vector3(0.10, -0.08, 0.26) * s
				carry_turn += Vector3(0.0, -0.26, 0.0) * s
			else:
				var s := 1.0 - smoothstep(0.24, 0.55, t - Bulwark.DRAWN)
				_k = _quick if s > 0.5 else _calm
				carry += Vector3(-0.06, -0.10, -0.46) * s
				carry_turn += Vector3(-0.07, 0.20, 0.0) * s
		Bulwark.SHELL:
			var s := smoothstep(0.1, 0.6, t) * (1.0 - smoothstep(1.0, 1.4, t))
			carry += Vector3(0.0, -0.16, 0.06) * s
			carry_turn.x += 0.05 * s
			if _at(Bulwark.AIMED):
				_ov += Vector3(0.0, -2.2, 0.8)
				_rv.x += 1.7


func _slams(t: float) -> void:
	if t < Bulwark.RAISED:
		# Up on its toes, back as far as it goes, and there it hangs for a moment.
		var s := smoothstep(0.0, 0.55, t)
		var more := smoothstep(0.66, Bulwark.RAISED, t)
		carry += Vector3(0.0, 0.14 * s + 0.05 * more, 0.18 * s + 0.12 * more)
		carry_turn.x += 0.05 * s + 0.08 * more
		shiver(0.5 * more)
		return
	var on := 1.0 - smoothstep(0.62, 0.95, t - Bulwark.RAISED)
	_k = _quick if t < Bulwark.RAISED + 0.35 else _calm
	carry += Vector3(0.0, -0.18, -0.46) * on
	carry_turn.x -= 0.12 * on
	if _at(Bulwark.RAISED + 0.1):
		# The street stops the shield, not the arms: the rest of it comes down behind it.
		_ov += Vector3(0.0, 1.5, -0.8)
		_rv.x -= 1.5
		_qv += Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-3, 3))
	# It is stuck. Once, and once more with all it has.
	if _at(Bulwark.RAISED + 0.52):
		_wrench(0.55)
	elif _at(Bulwark.RAISED + 0.80):
		_wrench(1.0)


func _wrench(power: float) -> void:
	_ov += Vector3(0.0, 0.9, 2.4) * power
	_rv.x += 2.0 * power
	_pv += Vector3(0.0, 3.0, 0.8) * power
	_qv += Vector3(1.5, 0.0, randf_range(-1.5, 1.5)) * power
	var at := robot.core.goal * (_p + Vector3(0.0, LOW, -0.4))
	Fx.play(&"spark", at, 0.7 * power, Vector3.UP)


## Something has its shield, off to one side: it is pulled round after it, and fights to get it back.
func _dragged_round() -> void:
	var on := smoothstep(0.0, 0.18, bot.aside)
	var side := bot.aside_way
	carry += Vector3(0.24 * side, -0.10, 0.10) * on
	carry_turn += Vector3(0.0, -0.20 * side, -0.13 * side) * on
	_tug -= 1.0 / 60.0
	if _tug <= 0.0:
		_tug = randf_range(0.34, 0.46)
		_pv.x -= side * 3.4
		_pv.y += 1.2
		_ov.x -= side * 1.2
		_rv.z += side * 0.9


## Over one leg and then the other: the hips swing, and it rises over the leg it stands on.
func _walk_on() -> void:
	for f in bot.gait.feet:
		if f.up:
			var s := sin(PI * f.t)
			var side := signf(f.hip.x)
			carry.y += 0.06 * s
			carry_turn.y += 0.055 * side * s
			carry_turn.z -= 0.025 * side * s


# ------------------------------------------------------------ the shield

## How firmly its arms hold the shield now: Hz and damping.
func _firm() -> Vector2:
	if _rag > 0.3:
		return Vector2(1.15, 0.13)
	if bot.aside > 0.0 or _wild > 0.3:
		return Vector2(2.6, 0.28)
	var t := bot.t
	match bot.doing:
		Bulwark.WIND: return Vector2(3.0, 0.45)
		Bulwark.CHARGE: return Vector2(8.0, 0.6)       # it breaks walls with it: no play there
		Bulwark.BRAKE: return Vector2(3.0, 0.36)
		Bulwark.SLAM:
			if t < Bulwark.RAISED:
				return Vector2(2.9, 0.62)
			return Vector2(16.0, 0.95) if t < Bulwark.RAISED + 0.42 else Vector2(2.6, 0.30)
		Bulwark.BASH:
			if t < Bulwark.DRAWN:
				return Vector2(3.0, 0.6)
			return Vector2(9.0, 0.7) if t < Bulwark.DRAWN + 0.26 else Vector2(2.4, 0.32)
	return Vector2(2.0, 0.34)


func _carry_shield(dt: float) -> void:
	var plate := robot.part(&"shield")
	if plate == null or plate.loose or plate.hold != RobotPart.Hold.SERVO:
		_held = false
		return
	var here := robot.core.goal
	var want := here.affine_inverse() * plate.goal
	var to := want.origin
	var turned := want.basis.get_rotation_quaternion()
	if not _held:
		_held = true
		_p = to
		_q = turned
		_pv = Vector3.ZERO
		_qv = Vector3.ZERO
	# Without power its arms give: it leans on the shield, or lets it hang.
	to.y -= 0.34 * _sag * (1.0 - _wild)
	if _rag > 0.0:
		to += Vector3.DOWN * robot.core.global_basis.orthonormalized() * 0.8 * _rag
	if bot.doing == Bulwark.SLAM and bot.t < Bulwark.RAISED:
		to += Vector3(0.0, 0.05, 0.10) * smoothstep(0.66, Bulwark.RAISED, bot.t)
	# Out of step for whatever reason: the shield swings open like a gate, and one hand has lost it.
	var gate := _wild if bot.aside <= 0.0 else 0.0
	if gate > 0.0:
		to += Vector3(1.35 * _swung, 0.12, 0.42) * gate
		turned = Quaternion(Basis.from_euler(Vector3(0.0, -0.85 * _swung, -0.20 * _swung) * gate)) * turned
	var firm := _firm()
	var k := spring(firm.x, firm.y)
	var had := _pv
	var d := _p - to
	_p = to + d * k.x + _pv * k.y
	_pv = d * k.z + _pv * k.w
	if firm.x < 8.0:
		_pv = _pv.limit_length(7.0)          # no faster than its arms can swing a tonne
	var gained := (_pv - had).limit_length(3.0)
	# It stays behind when the body goes.
	if bot.doing != Bulwark.CHARGE:
		_pv -= (_acc + _spin.cross(_p)).limit_length(40.0) * dt
	var off := _by_turn(_q * turned.inverse())
	var turn := off * k.x + _qv * k.y
	_qv = off * k.z + _qv * k.w - Vector3(_acc.z * 0.30, 0.0, -_acc.x * 0.20) * dt
	_q = (Quaternion(_turned(turn)) * turned).normalized()
	# What the arms do to it, it does to the body, unless the street has stopped it.
	if not (bot.doing == Bulwark.SLAM and bot.t > Bulwark.RAISED + 0.06 and bot.t < Bulwark.RAISED + 0.4):
		_ov -= gained * 0.09
		_rv -= _p.cross(gained) * 0.045
	var hold := Transform3D(Basis(_q), _p)
	plate.goal = here * hold
	for s: float in [-1.0, 1.0]:
		var hand := hold * Vector3(HAND * s, 0.0, 0.0)
		if bot.aside > 0.0 and s != bot.aside_way or gate > 0.4 and s != _swung:
			# The other hand has lost it, and grabs after it.
			hand = Vector3(2.0 * s, 1.6 + 0.35 * sin(_round * 1.7), -1.0 - 0.45 * cos(_round * 1.7))
		bot._arm(s, hand)


## Nothing done here may push it into the street: that would turn the whole robot round. Digging its
## heels in it lets the edge down all the way, and strikes sparks.
func _off_the_street() -> void:
	var plate := robot.part(&"shield")
	if plate == null or plate.loose:
		return
	var digs := bot.doing == Bulwark.BRAKE or bot.doing == Bulwark.SLAM and bot.t > Bulwark.RAISED
	var least := bot.gait.height() + (0.06 if digs else (0.28 if bot.doing == Bulwark.CHARGE else CLEAR))
	var low := INF
	var at := Vector3.ZERO
	for x: float in [-WIDE, WIDE]:
		for z: float in [-0.6, 0.1]:
			var c := plate.goal * Vector3(x, LOW, z)
			if c.y < low:
				low = c.y
				at = c
	if low > least + 0.05:
		return
	if low < least:
		plate.goal.origin.y += least - low
		_p.y += least - low
		_pv.y = maxf(_pv.y, 0.0)
	_scrape -= 1
	if digs and _scrape <= 0 and _close:
		var v := robot.core.linear_velocity
		var fast := Vector2(v.x, v.z).length()
		if fast > 2.5:
			_scrape = randi_range(4, 7)
			Fx.play(&"spark", Vector3(at.x, least - 0.05, at.z), clampf(fast / 12.0, 0.3, 0.9), (Vector3.UP * 4.0 + v).normalized())


static func _by_turn(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var a := q.get_angle()
	return q.get_axis() * a if a > 0.0001 else Vector3.ZERO
