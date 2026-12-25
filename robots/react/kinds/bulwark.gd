class_name BulwarkReact
extends RobotReact
## The gate that walks. It has two hands, and both are on its shield. Whatever it has to do with one
## of them, the shield swings out of the way meanwhile, and that is what every gadget is good for
## here, each in its own way: a fork shakes the shield out of its hands, a spike nails its foot to the
## street, a cable takes its legs away when it runs, a thrown car knocks the shield aside, fire
## makes it open the lids over its reactor and water puts the reactor out.
##
## It has no hand free to throw with. What stands in its way it shoves, at the player.

const RINGS := 2.2             ## seconds it holds on to a shield with a fork on it
const NAILED := 3.6            ## seconds until it has torn its foot off a spike
const PULLS_BACK := 24000.0    ## N of a cable against its run that take its legs away
const KNOCKS := 15000.0        ## N s on the shield that its arms do not hold
const MAGNET := 0.55           ## seconds in the open palm until the shield comes along
const COLD := 7.0              ## seconds its reactor needs after a soaking
const BURST := 45.0            ## points: water in there while the lids stand open
const LETS_OFF := 2.3          ## seconds from one letting off of heat to the next, while it burns
const SHOVED := 21.0           ## m/s, a car it shoves

var _rung := false
var _nails := {}               # RailSpike -> seconds it has held a foot
var _nailed := false
var _pulled := 0.0             # seconds a cable has held it back in its run
var _magnet := 0.0
var _heat := 0.0
var _cold := 0.0
var _was_wet := false
var _car: RigidBody3D          # what it is about to shove
var _car_left := 0.0
var _car_wait := 0.6


func _ready() -> void:
	top_speed = Bulwark.PACE
	smash = 210.0
	arms = 1.5
	temper = 1.0
	carries = 0.7
	heaves = 3
	heave_every = 1.0
	heave_speed = 4.5
	whirl = 1.5
	tips_at = 7.5
	gets_up = 1.5
	lifts = 3600.0
	super()


func _gate() -> Bulwark:
	return robot as Bulwark


# ------------------------------------------------------------ what holds it

func _more(dt: float) -> void:
	var b := _gate()
	if not _since.has(&"fork"):
		_rung = false
	if not _since.has(&"palm"):
		_magnet = 0.0
	_mind_nails(b, dt)
	if fire > 0.0:
		_heat -= dt
		if _heat <= 0.0 and b.doing == Bulwark.WALK:
			_heat = LETS_OFF
			b.vent(1.4)
	if wet > 0.0 and not _was_wet:
		_goes_cold(b)
	_was_wet = wet > 0.0
	_cold = maxf(_cold - dt, 0.0)
	if _cold > 0.0:
		# No steam, no run and no shot.
		pace = minf(pace, 0.6)
		b._charge_wait = maxf(b._charge_wait, 0.5)
		b._shell_wait = maxf(b._shell_wait, 0.5)


func _deal_with(what: StringName, seconds: float, dt: float) -> bool:
	var b := _gate()
	match what:
		&"cable":
			if b.doing == Bulwark.CHARGE:
				_run_on_the_leash(b, dt)
		&"fork":
			var on := _forked()
			if on and on.id == &"shield":
				_ring_the_shield(b, seconds)
				return false
		&"palm":
			_shield_in_the_magnet(b, dt)
	# What it has begun it brings to an end first.
	if b.doing != Bulwark.WALK and what != &"rubble":
		return false
	return super(what, seconds, dt)


## An opening of this one is a shield that is out of the way.
func _bare(what: StringName) -> void:
	var before := _bared
	super(what)
	if _bared != before and what != &"fire":
		_gate().guard_off(_other_side(what), BARE[what][0])


## One hand goes to what sits on it, the shield hangs from the other one.
func _other_side(what: StringName) -> Vector3:
	var at := Vector3.INF
	match what:
		&"fork": at = _fork_at()
		&"spike": at = _spike_at()
		&"puck": at = _belt().puck.at if _puck_on_it() else Vector3.INF
		&"cable":
			var l := _worst_cable()
			if l:
				at = (l.a if l.a.robot == robot else l.b).pos()
	var xf := robot.core.global_transform
	if not at.is_finite():
		return Elements.player().global_position if Elements.player() else xf * Vector3(3, 0, 0)
	var x := (xf.affine_inverse() * at).x
	return xf * Vector3(-3.0 if x > 0.0 else 3.0, 0, 0)


## The part a fork sits on.
func _forked() -> RobotPart:
	var belt := _belt()
	if belt and belt.resonator:
		for f in belt.resonator.forks:
			if f.sits and f.grip and f.grip.robot == robot:
				return f.grip.body as RobotPart
	return null


## A ringing plate of a ton in both hands: it holds on as long as it can.
func _ring_the_shield(b: Bulwark, seconds: float) -> void:
	var loud := clampf(seconds / RINGS, 0.15, 1.0)
	_motion(&"shiver", [loud])
	pace = minf(pace, 1.0 - 0.6 * loud)
	if seconds > RINGS and not _rung and b.has(&"shield"):
		_rung = true
		b.guard_off(robot.core.global_transform * Vector3(3.0 if _n % 2 == 0 else -3.0, 0, 0), 2.3)


## The magnet takes hold of what is biggest and nearest: that is the shield, from the front.
func _shield_in_the_magnet(b: Bulwark, dt: float) -> void:
	var p := Elements.player()
	if p == null or not b.has(&"shield") or b.aside > 0.0 or b._tight > 0.0 or absf(b.bearing(p.global_position)) > 0.9:
		return
	_magnet += dt
	b.motion.strain(p.global_position + Vector3.UP, 0.9)
	if _magnet > MAGNET:
		_magnet = 0.0
		b.guard_off(p.global_position, 2.0)


## Tied to something that stands it does not get far: its legs stay behind and the rest goes on.
func _run_on_the_leash(b: Bulwark, dt: float) -> void:
	var l := _worst_cable()
	if l == null:
		return
	var mine := l.a if l.a.robot == robot else l.b
	var other := l.b if mine == l.a else l.a
	if not mine.alive() or not other.alive():
		return
	var toward := (other.pos() - mine.pos()).normalized()
	var firm := other.is_fixed() or other.mass() > 2500.0
	if not firm or l.cable.tension < PULLS_BACK or toward.dot(b._way) > -0.35 or b._flat().length() < 3.0:
		_pulled = maxf(_pulled - dt, 0.0)
		return
	_pulled += dt
	if _pulled < 0.1:
		return
	_pulled = 0.0
	Fx.play(&"tether_link", mine.pos(), 2.2, toward)
	heaved.emit(&"cable", mine.pos(), -toward, 1.0)
	if (mine.body as RobotPart).id == &"shield":
		b.guard_off(other.pos(), 2.2)
	else:
		b.trip(mine.pos(), b._way, 0.9)


# ------------------------------------------------------------ a spike through its foot

func _mind_nails(b: Bulwark, dt: float) -> void:
	var was := _nailed
	_nailed = false
	for s in _spikes():
		var p := s.on as RobotPart
		if not String(p.id).begins_with("foot") and not String(p.id).begins_with("shin"):
			continue
		if feet.off() or robot.flung:
			s.drop()
			continue
		if b.doing == Bulwark.CHARGE and b._flat().length() > 3.5:
			var at := s.head()
			s.drop()
			b.trip(at, b._way, 1.0)
			break
		var before := float(_nails.get(s, 0.0))
		_nails[s] = before + dt
		if before + dt > NAILED:
			Fx.play(&"robot_blocked", s.head(), 1.6, Vector3.UP)
			_nails.erase(s)
			s.drop()
			continue
		_nailed = true
		if fmod(before, 0.9) > fmod(before + dt, 0.9):
			# It tears at it with its whole weight.
			_motion(&"heave", [p.global_position, robot.core.global_basis.z, 0.7])
			Fx.play(&"robot_blocked", s.head(), 0.7, Vector3.UP)
	for s: Variant in _nails.keys():
		if not is_instance_valid(s) or not (s as RailSpike).set_in:
			_nails.erase(s)
	if _nailed:
		pace = 0.0
	if was != _nailed and b.gait:
		b.gait.walks = not _nailed


func _steer(dt: float) -> void:
	super(dt)
	if _nailed:
		# Round the one foot, as far as the leg gives.
		var w := robot.core.angular_velocity
		robot.core.angular_velocity.y = clampf(w.y, -0.14, 0.14)


## A spike it can get at by itself: those in its feet it has to walk off.
func _spike_at() -> Vector3:
	for s in _spikes():
		var id := String((s.on as RobotPart).id)
		if not id.begins_with("foot") and not id.begins_with("shin") and id != "shield":
			return s.head()
	return Vector3.INF


# ------------------------------------------------------------ what flies at its shield

func _on_touched(part: RobotPart, other: Node3D, impulse: float, at: Vector3, speed: float) -> void:
	super(part, other, impulse, at, speed)
	var b := _gate()
	if robot.dead or part.id != &"shield" or impulse < KNOCKS or b.aside > 0.0 or b.is_down() or b._flat().length() > 5.0:
		return
	if Phys.mass(other) == INF or (other is RobotPart and not (other as RobotPart).loose):
		return
	b.guard_off(at, 1.7)


# ------------------------------------------------------------ fire and water

## Cold water on a hot reactor. When the lids stand open it goes right in, and bursts there.
func _goes_cold(b: Bulwark) -> void:
	_cold = COLD
	var r := b.part(&"reactor")
	if r == null:
		return
	var at := r.global_transform * r.center_of_mass
	Fx.play(&"steam", at, 2.5, robot.core.global_basis.z)
	if not r.weak:
		return
	Fx.play(&"blast", at, 0.6, robot.core.global_basis.z)
	var h := Hit.make(Hit.BLAST, BURST, at, -robot.core.global_basis.z, Elements.player())
	h.stun = 1.5
	r.take_hit(h)


## Its lights go down with the reactor.
func _physics_process(_dt: float) -> void:
	if _cold <= 0.0 or robot.dead:
		return
	var dim := clampf(1.0 - _cold / 1.5, 0.0, 1.0) * robot.glow + 0.05 * absf(sin(_t * 17.0)) * float(_n % 23 > 3)
	for p in robot.parts:
		p.set_glow(dim)
	robot._glow_sent = -1.0


# ------------------------------------------------------------ what stands in its way

## It walks up behind a car until that stands between its shield and the player, and shoves.
func _think_of_throwing(dt: float) -> void:
	var b := _gate()
	_car_wait -= dt
	if _car and b.doing == Bulwark.BASH and is_instance_valid(_car):
		_aim_the_shove(b)
		return
	if b.idle or b.calm or b.doing != Bulwark.WALK or b.aside > 0.0 or not is_instance_valid(robot.target):
		_car = null
		return
	if _car == null:
		if _car_wait > 0.0:
			return
		_car_wait = 0.7
		_car = _in_the_way(b)
		_car_left = 6.0
		if _car == null:
			return
	_car_left -= dt
	var goal := robot.target.global_position
	var at := GadgetKit.middle(_car) if is_instance_valid(_car) else Vector3.INF
	if not at.is_finite() or _car_left <= 0.0 or _far(at, goal) < 5.0:
		_car = null
		_car_wait = 3.0
		return
	var way := goal - at
	way.y = 0.0
	way = way.normalized()
	# (A mark nearer than it has to come, or it slows down before it and stops out of reach.)
	var stand := at - way * (GadgetKit.radius(_car) * 0.6 + 2.2)
	var here := robot.center()
	if absf(b.bearing(goal)) < 0.16 and absf(b.bearing(at)) < 0.3 and _far(here, at) < 5.4:
		_car_left = 2.0
		b.begin_bash()
		return
	with = &"shove"
	looks_at = at
	go_to = stand if _far(here, stand) > 0.3 else Vector3.INF
	_turn_to(goal)
	_spin = clampf(_spin, -Bulwark.TURN * 1.2, Bulwark.TURN * 1.2)


static func _far(a: Vector3, c: Vector3) -> float:
	return Vector2(a.x - c.x, a.z - c.z).length()


## Something that weighs, between it and the player, with some street behind it.
func _in_the_way(b: Bulwark) -> RigidBody3D:
	var goal := robot.target.global_position
	var here := robot.center()
	if absf(goal.y - feet_at().y) > 6.0 or _far(here, goal) > 45.0:
		return null
	var best: RigidBody3D = null
	var near := 15.0
	for n in Phys.around(robot, here + b.ahead() * 6.0, 9.0, Layers.LOOSE, 48):
		var c := n as RigidBody3D
		if c == null or c is RobotPart or c.freeze or c.mass < 400.0 or c.mass > lifts or c.linear_velocity.length() > 2.0 or Wreck.is_kept(c):
			continue
		var at := GadgetKit.middle(c)
		var to := at - here
		var on := goal - at
		to.y = 0.0
		on.y = 0.0
		if at.y > here.y or on.length() < 7.0 or to.length() > near or to.angle_to(on) > 0.75:
			continue
		near = to.length()
		best = c
	return best


func feet_at() -> Vector3:
	return robot.core.global_position + Vector3.DOWN * Bulwark.STAND


## The blow has fallen: what stood before the shield goes to the player, in a flat arc.
func _aim_the_shove(b: Bulwark) -> void:
	if not b._done:
		return
	var c := _car
	_car = null
	_car_wait = randf_range(5.0, 8.0)
	if not is_instance_valid(c) or not c.is_inside_tree():
		return                                   # the blow itself broke it
	var at := GadgetKit.middle(c)
	if _far(robot.center(), at) > 6.5 or absf(b.bearing(at)) > 0.8 or not is_instance_valid(robot.target):
		return
	var goal := robot.target.global_position + Vector3.UP * 0.8
	var v := spoil(GadgetKit.lob(at, goal, SHOVED, GadgetKit.gravity()))
	c.set_meta(&"by", robot)
	c.sleeping = false
	c.linear_velocity = v
	c.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 4.0
	Fx.play(&"robot_hit", at, 2.0, v)
	threw.emit(c, goal)
