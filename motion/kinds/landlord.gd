class_name LandlordMotion
extends RobotMotion
## The weight of the Landlord: ninety tonnes on four legs, with a house on top.
##
## Its own code says where the feet go and what it is up to. This says how the deck gets there: on
## springs that every step, shot and blow kicks, over the feet that stand like a mast on a ball, and
## by falling where it falls. With somebody on that deck or in that house it is gentler: it never
## jumps, and while it only walks it stays within 0.25 m, 4 degrees and 1.5 m/s of a level deck.
##
## `Landlord._move` calls `ride` once a tick and puts the core at `high` and `tip`, and
## `Landlord._pose` tips the house by `sway` more than the deck.

const DROP := Landlord.STAND - Landlord.KNELT
const FALL := 12.0                ## m/s², how a corner goes down when its knee has given
const HIP := 5.3                  ## metres from the middle of the deck to its front and hind hips

## The deck over the ground its feet stand on, and how fast that changes.
var high := Landlord.STAND
var high_v := 0.0
## Pitch (nose up) and roll (right side up), radians.
var tip := Vector2.ZERO
var tip_v := Vector2.ZERO
## The house on its columns, over the deck's own.
var sway := Vector2.ZERO

var boss: Landlord
var _sway_v := Vector2.ZERO
var _y := 0.0                     # the deck on its springs: metres over where its legs carry it
var _yv := 0.0
var _l := Vector2.ZERO
var _lv := Vector2.ZERO
var _tall := Landlord.STAND
var _hz := 0.85
var _damping := 0.42
var _lift := 0.0
var _kl := Vector4.ZERO
var _ky := Vector4.ZERO
var _ks := Vector4.ZERO
var _plunge := 0.0                # rad/s² it throws its front down with, 0 when it does not
var _rears := 0.0                 # 0..1: the front feet are in the air, it stands on the hind ones
var _down: Array[float] = [0.0, 0.0, 0.0, 0.0]     # how far each corner is down, metres
var _down_v: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _give: Array[float] = [0.0, 0.0, 0.0, 0.0]     # seconds until that knee gives
var _kneels := false
var _ridden := 0.0                # 0..1: somebody is on it
var _s := Vector2.ZERO
var _was_lv := Vector2.ZERO
var _was_flat := Vector3.ZERO
var _jerk := Vector3.ZERO


func _setup() -> void:
	boss = robot as Landlord
	moves_body = false
	falls = false
	for j in joints:
		j.still = not String(j.part.id).begins_with("chimney")
		if not j.still:
			j.gives = 0.5
			j.swings = 1.6
			j.most = 0.14
			j.hangs = 0.0
			j.tune(1.7, 0.16)
	poise()
	_ky = spring(0.95, 0.40)
	_ks = spring(0.52, 0.20)


# ------------------------------------------------------------ what its own code asks for

## How it carries itself from now on: how quickly it takes up a lean and how it settles, and how
## many metres higher or lower it stands than it walks.
func poise(hz := 0.85, damping := 0.42, lift := 0.0) -> void:
	if hz != _hz or damping != _damping or _kl == Vector4.ZERO:
		_hz = hz
		_damping = damping
		_kl = spring(hz, damping)
	_lift = lift


## It lets its front fall, faster and faster, until its feet are down.
func plunge(speeding: float) -> void:
	_plunge = speeding


## A foot has come down. 1 is a step, 2.6 one of the two of a slam.
func trod(l: LandlordLeg, power: float) -> void:
	var to := toward(l.home)
	if l.broken:
		power *= 1.7                  # it can't catch itself on that one
	if power < 2.0:
		power *= _soft()
		_yv -= 0.62 * power
		_lv += to * 0.08 * power
		return
	# All of it comes down with that foot: most of the fall goes into the street, the rest into its knees.
	_lv = _lv * 0.45 + to * 0.05 * power
	_yv = minf(_yv, 0.0) - 0.95 * power
	_plunge = 0.0


## Something knocks it off balance: it lurches that way (over the street), and a foot has to catch it.
func lurch(way: Vector3, power: float) -> void:
	var at := Basis(Vector3.UP, boss._yaw).inverse() * way.slide(Vector3.UP).normalized()
	power *= _soft()
	_lv += toward(at) * 0.42 * power
	_yv -= 1.2 * power


## A mortar went off in that chimney.
func recoil(tube: RobotPart) -> void:
	_yv -= 0.35
	_lv += toward(tube.rest.origin) * 0.05


## Its knees give, one after the other: first the one beside `at`.
func buckle(at: Vector3) -> void:
	if _kneels:
		return
	_kneels = true
	var here := boss.core.global_transform.affine_inverse() * at if at.is_finite() else Vector3(-1, 0, -2)
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool:
		return _hip(a).distance_squared_to(here) < _hip(b).distance_squared_to(here))
	for k in 4:
		_give[order[k]] = 0.12 * k


## Up again: the hind legs push first.
func rise() -> void:
	if not _kneels:
		return
	_kneels = false
	for i in 4:
		_give[i] = 0.25 if i >= 2 else 0.55


func is_folded() -> bool:
	return _down.all(func(d: float) -> bool: return d >= DROP)


## How much of a knock it lets through to who stands on it.
func _soft() -> float:
	return 1.0 - 0.6 * _ridden


## The lean that lowers the side of the deck a place is on (x to the right, z to the back).
static func toward(at: Vector3) -> Vector2:
	var flat := Vector2(at.z, -at.x)
	return flat.normalized() if flat.length_squared() > 1.0 else flat


# ------------------------------------------------------------ every tick

## Works out where the deck is when this tick is over.
func ride(dt: float) -> void:
	var core := boss.core
	var turned := Basis(Vector3.UP, boss._yaw)
	var mid := Vector3.ZERO
	var stand := 0
	var lost := 0
	for l in boss.legs:
		if l.state == LandlordLeg.Is.STANDS:
			mid += l.at
			stand += 1
		if l.broken:
			lost += 1
	_rears = move_toward(_rears, 1.0 if boss.legs[0].state == LandlordLeg.Is.HELD and boss.legs[1].state == LandlordLeg.Is.HELD else 0.0, dt * 6.0)

	_ridden = move_toward(_ridden, 1.0 if boss.aboard_t > 0.0 else 0.0, dt)
	# Over the feet that stand it is a mast on a ball: it falls to the side it is on.
	var to := boss._lean
	var y := _lift - 0.9 * lost
	if stand > 0 and stand < 4 and _rears <= 0.0:
		var off := (core.global_position - mid / stand) * turned
		off.y = 0.0
		off = off.limit_length(3.0)
		to += Vector2(off.z, -off.x) * 0.010 * _soft()
		y -= off.length_squared() / 28.0 * _soft()
	for l in boss.legs:
		if l.broken:
			to += toward(l.home) * 0.045
	# Its engines turn over, and it is never quite still.
	var calm := 1.0 if stand == 4 and boss._lean == Vector2.ZERO else 0.3
	to += Vector2(sin(_t * 0.9), sin(_t * 0.61 + 1.0)) * 0.0045 * calm
	y += sin(_t * 1.25) * 0.05 * calm
	if boss.stun_left > 0.0:
		var out := clampf(boss.stun_left * 2.0, 0.0, 1.0)
		to += Vector2(-0.02 + 0.022 * sin(_t * 2.3), 0.03 * sin(_t * 1.7)) * out
		y -= 0.75 * out

	_tall = move_toward(_tall, Landlord.STAND, dt)
	var d := _l - to
	if _plunge > 0.0:
		_lv.x -= _plunge * dt
		_l += _lv * dt
	else:
		_l = to + d * _kl.x + _lv * _kl.y
		_lv = d * _kl.z + _lv * _kl.w
	var dy := _y - y
	_y = y + dy * _ky.x + _yv * _ky.y
	_yv = dy * _ky.z + _yv * _ky.w

	_knees(dt)
	var front := (_down[0] + _down[1]) * 0.5
	var back := (_down[2] + _down[3]) * 0.5
	var side := (_down[0] + _down[2] - _down[1] - _down[3]) * 0.5
	var front_v := (_down_v[0] + _down_v[1]) * 0.5
	var back_v := (_down_v[2] + _down_v[3]) * 0.5
	var side_v := (_down_v[0] + _down_v[2] - _down_v[1] - _down_v[3]) * 0.5
	tip = _l + Vector2(back - front, side) / (2.0 * HIP)
	tip_v = _lv + Vector2(back_v - front_v, side_v) / (2.0 * HIP)
	# With its front in the air it turns about its hind hips, so its middle goes up.
	var up := _rears * HIP
	high = Landlord.STAND + _y - (front + back) * 0.5 + up * sin(maxf(_l.x, 0.0))
	high_v = _yv - (front_v + back_v) * 0.5 + (up * _lv.x if _l.x > 0.0 else 0.0)
	_house(turned, dt)


func _knees(dt: float) -> void:
	for i in 4:
		_give[i] = maxf(_give[i] - dt, 0.0)
		if _give[i] > 0.0:
			continue
		if _kneels:
			if _down[i] >= DROP:
				continue
			_down_v[i] += FALL * dt
			_down[i] += _down_v[i] * dt
			if _down[i] >= DROP:
				_crash(i, _down_v[i])
				_down[i] = DROP
				_down_v[i] = 0.0
		elif _down[i] > 0.0:
			# Slow to start, and it arrives softly.
			_down_v[i] = move_toward(_down_v[i], -minf(4.4, _down[i] * 2.8 + 0.2), 7.0 * dt)
			_down[i] += _down_v[i] * dt
			if _down[i] <= 0.0:
				_down[i] = 0.0
				_yv += 0.12
				_down_v[i] = 0.0


## One corner has hit the bottom.
func _crash(i: int, speed: float) -> void:
	var l := boss.legs[i]
	_yv -= speed * 0.13
	_lv += toward(l.home) * speed * 0.011
	Fx.play(&"landlord_step", l.at, speed * 0.14)
	var last := true
	for k in 4:
		last = last and (k == i or _down[k] >= DROP)
	if last:
		_yv -= speed * 0.08
		Fx.play(&"landlord_tilt", boss.tray.global_position, 1.6)
		boss.house.jolt(0.3)


## The house lags behind whatever the deck does, and creaks back.
func _house(turned: Basis, dt: float) -> void:
	var v := boss.core.linear_velocity
	var flat := Vector3(v.x, 0.0, v.z)
	var acc := ((flat - _was_flat) / dt * turned).limit_length(25.0)
	_was_flat = flat
	var turn := (_lv - _was_lv) / dt
	_was_lv = _lv
	_jerk = _jerk.lerp(Vector3(-acc.z * 0.012 - turn.x * 0.26, 0.0, acc.x * 0.012 - turn.y * 0.26), 0.4)
	_sway_v += Vector2(_jerk.x, _jerk.z).limit_length(4.0) * dt
	var was := _s
	_s = was * _ks.x + _sway_v * _ks.y
	_sway_v = was * _ks.z + _sway_v * _ks.w
	# The farther it goes the harder its columns push: about 3 degrees and no more.
	sway = _s / sqrt(1.0 + _s.length_squared() / 0.0032)


func _hip(i: int) -> Vector3:
	return boss.legs[i].home
