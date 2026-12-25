class_name ExoArms
extends Node3D
## What the pilot sees of the suit: two heavy arms that carry the body's weight.
##
## Every frame: how the body moves decides how both arms are held (_carry), the right arm's own
## file does the pile (ArmsRight), the left arm's own file the plate, the hook and the gadgets
## (ArmsLeft), and what has to lie on the world (an edge, a wall, a robot that is being torn) comes
## last. The arms are springs (ExoArm), so nothing here ever jumps unless it is told to.
##
## It only draws. Nothing in the game waits for an animation, and nothing is decided here, but the
## markers `hand_l`, `hand_r` and `palm_l` on the exo follow what is drawn.

const REST_R := [Vector3(0.335, -0.335, -0.70), Vector3(0.10, 0.10, 0.06)]
const REST_L := [Vector3(0.345, -0.345, -0.70), Vector3(0.12, 0.11, 0.10)]
const PIVOT := Vector3(0.0, -0.40, 0.10)     ## the shoulders: the arms swing round here

var exo: Exo
var r: ExoArm
var l: ExoArm
var right: ArmsRight
var left: ArmsLeft

var skin: StandardMaterial3D
var glow: StandardMaterial3D

## What the body does, for both arms' files.
var speed := 0.0                         ## along the ground
var pace := 0.0                          ## 0 stands, 1 runs flat out, more: skids
var air := 0.0                           ## 0 on its feet, 1 in the air, eased
var quiet := 0.0                         ## seconds since anything happened
var view_v := Vector3.ZERO               ## the suit's speed as the eye sees it

var _lag := ExoSpring.new(2.7, 0.52)     ## the arms come after the look
var _mass := ExoSpring.new(2.3, 0.46)    ## and stay behind when the suit speeds up
var _swing := 0.0                        ## how much of the run is in the arms
var _was_v := Vector3.ZERO
var _clock := 0.0
var _kick := 0.0                         ## seconds left of a hand pushing off a wall
var _kick_side := 1.0
var _wake := 9.0                         ## seconds since it was switched on
var _carry_r := ArmPose.new()
var _carry_l := ArmPose.new()
var _leads := {}                         ## "l", "r": what the finishing moves want of a hand
var _grab := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skin = paint(ExoParts.hull())
	glow = paint(ExoParts.light())
	r = ExoArm.new()
	r.name = "Right"
	add_child(r)
	l = ExoArm.new()
	l.name = "Left"
	add_child(l)
	_rest()
	r.setup(true, skin, glow)
	l.setup(false, skin, glow)
	right = ArmsRight.new(self)
	left = ArmsLeft.new(self)
	exo.jumped.connect(_on_jump)
	exo.landed.connect(_on_land)
	exo.stepped.connect(_on_step)
	exo.thrusted.connect(_on_thrust)
	exo.hurt.connect(_on_hurt)
	exo.died.connect(func() -> void: quiet = 0.0)
	exo.respawned.connect(func() -> void: _wake = 0.0; _was_v = Vector3.ZERO)
	_was_v = exo.velocity


## The arms never go into a wall the pilot stands at: they are drawn a little nearer than they are.
static func paint(m: StandardMaterial3D) -> StandardMaterial3D:
	var c := m.duplicate() as StandardMaterial3D
	c.use_z_clip_scale = true
	c.z_clip_scale = 0.42
	return c


func _rest() -> void:
	r.want.at = REST_R[0]
	r.want.turn = REST_R[1]
	r.want.grip = 0.62
	r.want.thumb = 0.55
	l.want.at = REST_L[0]
	l.want.turn = REST_L[1]
	l.want.grip = 0.34
	l.want.thumb = 0.3


# --- what others may ask for -------------------------------------------------

## Take the left hand (the finishing moves): call it for as long as it is wanted. `hand`: the
## palm's middle, -Z where the fingers point, +Y the back of the hand. in_view: a place in the
## camera's space, which sways with the arms; otherwise a place in the world, exact.
func lead_l(hand: Transform3D, weight: float, grip: float, in_view: bool, elbow := 0.0) -> void:
	_leads["l"] = {at = hand, w = weight, grip = grip, view = in_view, elbow = elbow, t = 0.0}


## The same for the right arm; there the place is the tip of the pile and -Z runs along it.
func lead_r(tip: Transform3D, weight: float, grip: float, in_view: bool, elbow := 0.0) -> void:
	_leads["r"] = {at = tip, w = weight, grip = grip, view = in_view, elbow = elbow, t = 0.0}


## The pile shoots out this far and comes back: only the picture of a blow.
func strike(reach := 1.2, hard := 0.6) -> void:
	right.fire(reach, hard)


# --- every frame --------------------------------------------------------------

func _process(dt: float) -> void:
	if dt <= 0.0 or exo == null:
		return
	dt = minf(dt, 0.05)
	_clock += dt
	_wake += dt
	quiet += dt
	_feel(dt)
	_carry(dt)
	r.want.take(_carry_r)
	l.want.take(_carry_l)
	r.hz = 4.6
	r.damp = 0.66
	l.hz = 4.9
	l.damp = 0.66
	r.shiver = 0.0
	l.shiver = 0.0
	r.extra = Transform3D.IDENTITY
	l.extra = Transform3D.IDENTITY
	r.held_w = 0.0
	l.held_w = 0.0
	right.think(dt)
	left.think(dt)
	_on_the_world(dt)
	if not exo.alive:
		_limp()
	elif _wake < 1.1:
		_boot()
	_led(dt)
	r.step(dt)
	l.step(dt)
	right.show(dt)
	left.show(dt)
	_mark()


## What the suit does, in the pilot's own axes.
func _feel(dt: float) -> void:
	var v := exo.velocity
	var look := exo.eye.basis_now()
	view_v = look.inverse() * v
	speed = Vector2(v.x, v.z).length()
	pace = speed / exo.tune.run
	var on := exo.on_foot or exo.mantling
	air = move_toward(air, 0.0 if on else 1.0, dt * (9.0 if on else 3.6))
	# A change of speed leaves the arms behind. A knock far beyond what legs can do counts less.
	var dv := (look.inverse() * (v - _was_v)).limit_length(16.0)
	_was_v = v
	_mass.v -= dv * Vector3(0.11, 0.13, 0.10)
	_mass.step(dt)
	_mass.x = _mass.x.limit_length(0.17)
	var turning := exo.eye.turn_rate
	_lag.goal = Vector3(clampf(-turning.y * 0.030, -0.15, 0.15), clampf(-turning.x * 0.034, -0.19, 0.19), clampf(turning.x * 0.016, -0.09, 0.09))
	_lag.step(dt)
	# The head moves on its springs, the arms hang on the body: they keep a part of the difference.
	var nod := exo.eye.tilt.x * exo.eye.feel()
	var dip := exo.eye.place.x * exo.eye.feel()
	var b := Basis.from_euler(_lag.x - nod * 0.42)
	var at := PIVOT - b * PIVOT + _mass.x - dip * 0.34
	transform = Transform3D(b, at)


## How both arms are held by what the legs do: standing, running, skidding, flying, falling.
func _carry(dt: float) -> void:
	var a := _carry_r
	var b := _carry_l
	a.at = REST_R[0]
	a.turn = REST_R[1]
	a.hand = Vector3(-0.10, 0.0, 0.0)
	a.grip = 0.62
	a.thumb = 0.55
	a.spread = 0.0
	a.elbow = 0.0
	b.at = REST_L[0]
	b.turn = REST_L[1]
	b.hand = Vector3(-0.16, 0.06, 0.0)
	b.grip = 0.34
	b.thumb = 0.3
	b.spread = 0.1
	b.elbow = 0.0
	var skid := exo.skidding()
	var walk := exo.on_foot and not skid and speed > 0.8
	_swing = lerpf(_swing, clampf(pace, 0.0, 1.0) if walk else 0.0, 1.0 - exp(-8.0 * dt))
	# Standing: the suit breathes. Hydraulics settle, the hands are never quite still.
	var still := (1.0 - clampf(pace * 3.0, 0.0, 1.0)) * (1.0 - air)
	var slow := sin(_clock * 1.25)
	a.shift(Vector3(0.0, 0.0045 * slow, 0.0) * still, Vector3(0.010 * slow, 0.006 * sin(_clock * 0.7), 0.0) * still)
	b.shift(Vector3(0.0, 0.0045 * sin(_clock * 1.25 - 0.5), 0.0) * still, Vector3(0.010 * sin(_clock * 1.25 - 0.4), 0.006 * sin(_clock * 0.61 + 1.0), 0.0) * still)
	# Running: each arm goes with the other side's foot, out and up in front, back past the hip.
	if _swing > 0.01:
		var ph := exo.stride() * PI
		var s := sin(ph)
		var c := cos(ph)
		var w := _swing
		var lift := absf(c)
		a.shift(Vector3(-0.030 * s, -0.022 + 0.040 * lift - 0.020 * s, 0.085 * s + 0.03) * w, Vector3(-0.10 * s, 0.06 * s, 0.05 * c) * w)
		b.shift(Vector3(0.030 * s, -0.022 + 0.040 * lift + 0.020 * s, -0.085 * s + 0.03) * w, Vector3(0.10 * s, -0.06 * s, -0.05 * c) * w)
		a.grip = lerpf(a.grip, 0.85, w)
		b.grip = lerpf(b.grip, 0.75, w)
	if skid:
		var k := clampf((pace - 1.2) * 1.4, 0.3, 1.0)
		a.shift(Vector3(0.07, 0.03, 0.06) * k, Vector3(0.10, -0.22, -0.12) * k)
		b.shift(Vector3(0.13, 0.05, -0.03) * k, Vector3(0.22, -0.30, 0.10) * k, Vector3(0.30, 0.0, 0.0) * k)
		b.grip = lerpf(b.grip, 0.08, k)
		b.spread = lerpf(b.spread, 0.8, k)
	if air > 0.01:
		# Up: the arms hang behind. Down: they float, and the wind gets hold of them.
		var up := clampf(exo.velocity.y / 12.0, -1.0, 1.0)
		var fall := clampf(-exo.velocity.y / 26.0, 0.0, 1.0)
		var fly := Vector3(0.035, -0.035 * maxf(up, 0.0), 0.02) * air
		a.shift(fly, Vector3(-0.10 * maxf(up, 0.0), -0.05, -0.06) * air)
		b.shift(fly * 1.2, Vector3(-0.10 * maxf(up, 0.0), -0.10, 0.02) * air)
		a.shift(Vector3(0.09, 0.10, 0.04) * fall * air, Vector3(0.26, -0.18, -0.10) * fall * air)
		b.shift(Vector3(0.13, 0.13, 0.02) * fall * air, Vector3(0.34, -0.26, 0.08) * fall * air, Vector3(0.35, 0.0, 0.0) * fall * air)
		b.grip = lerpf(b.grip, 0.10, fall * air)
		b.spread = lerpf(b.spread, 0.9, fall * air)
		r.shiver = maxf(r.shiver, 0.0016 * fall * air)
		l.shiver = maxf(l.shiver, 0.0020 * fall * air)
	if exo.bursting > 0.0:
		# Thrown by the thrusters: the arms are dragged after the suit.
		var way := (exo.eye.basis_now().inverse() * exo.burst_dir)
		a.shift(Vector3(-way.x * 0.10, -way.y * 0.12, -way.z * 0.13), Vector3(-0.12 * absf(way.z), 0.0, 0.0))
		b.shift(Vector3(way.x * 0.10, -way.y * 0.12, -way.z * 0.15), Vector3(-0.12 * absf(way.z), 0.0, 0.0))
	# Sideways: the outer arm opens, the inner one tucks in.
	var side := clampf(view_v.x / exo.tune.run, -1.2, 1.2)
	a.shift(Vector3(-0.016 * side, 0.0, 0.0), Vector3(0.0, 0.0, -0.05 * side))
	b.shift(Vector3(0.016 * side, 0.0, 0.0), Vector3(0.0, 0.0, 0.05 * side))


# --- on the world -------------------------------------------------------------

## A place in the world as this node sees it.
func to_view(at: Transform3D) -> Transform3D:
	return global_transform.affine_inverse() * at


func _on_the_world(dt: float) -> void:
	_kick -= dt
	if exo.mantling:
		_grab = minf(1.0, _grab + dt * 16.0)
		_climb()
		return
	_grab = maxf(0.0, _grab - dt * 7.0)
	if exo.scrape and not exo.wall.is_empty():
		_slide()


## Both hands lie on the edge while the suit goes over it.
func _climb() -> void:
	var m: Dictionary = exo._mantle
	if m.is_empty():
		return
	var k := clampf(m.t / m.time, 0.0, 1.0)
	var f: Vector3 = m.f
	var side := f.cross(Vector3.UP).normalized()
	var edge: Vector3 = m.to - f * 0.36 - Vector3.UP * 0.05
	var let := smoothstep(0.70, 1.0, k)
	for arm: ExoArm in [r, l]:
		if arm == l and exo.busy_l == &"plate":
			continue
		var at := edge + side * 0.36 * arm.side + Vector3.UP * 0.055
		var b := Basis.looking_at((f - side * 0.25 * arm.side).normalized(), Vector3.UP)
		arm.held = to_view(Transform3D(b, at))
		arm.held_w = _grab * (1.0 - let)
		arm.want.grip = 0.30
		arm.want.thumb = 0.0
		arm.want.spread = 0.5
		arm.want.shift(Vector3(0.02, -0.10, 0.05), Vector3(-0.30, 0.0, 0.0))
		arm.want.elbow = 0.6
		arm.hz = 9.0


## The near hand drags along the wall it slides down.
func _slide() -> void:
	var n: Vector3 = exo.wall.normal
	var rt := Basis(Vector3.UP, exo.eye.yaw).x
	var s := n.dot(rt)
	var arm := r if s < -0.45 else l
	if arm == l and exo.busy_l != &"":
		return
	var eye := exo.cam.global_position
	var along := Vector3.UP.cross(n).normalized()
	if along.dot(exo.facing()) < 0.0:
		along = -along
	var off := (eye - (exo.wall.at as Vector3)).dot(n)
	var at := eye - n * (off - 0.05) + along * (0.42 if absf(s) > 0.45 else 0.0) + Vector3.DOWN * 0.10
	if absf(s) <= 0.45:
		at += rt * -0.24
	var up := (Vector3.UP + along * 0.55).normalized()
	arm.held = to_view(Transform3D(Basis.looking_at(up, n), at))
	arm.held_w = 0.92
	arm.want.grip = 0.16
	arm.want.spread = 1.0
	arm.want.thumb = 0.0
	arm.want.elbow = 0.5
	arm.shiver = 0.004
	arm.hz = 12.0


# --- knocks -------------------------------------------------------------------

func _on_jump(kind: StringName) -> void:
	quiet = 0.0
	match kind:
		&"jump":
			r.knock(Vector3(0.05, -0.75, 0.10), Vector3(-1.6, 0.0, 0.0))
			l.knock(Vector3(0.05, -0.75, 0.10), Vector3(-1.6, 0.0, 0.0))
		&"double":
			# Thrusters under the hands: both arms are driven down and out, then come up.
			r.knock(Vector3(0.85, -1.55, 0.55), Vector3(-3.6, -1.6, 0.0))
			l.knock(Vector3(0.95, -1.65, 0.55), Vector3(-3.8, -2.0, 0.0), Vector3(4.0, 0.0, 0.0))
		&"wall":
			var n: Vector3 = exo.wall.get("normal", Vector3.ZERO)
			var s := n.dot(Basis(Vector3.UP, exo.eye.yaw).x)
			_kick = 0.16
			_kick_side = signf(-s) if absf(s) > 0.3 else 0.0
			for arm: ExoArm in [r, l]:
				var near := 1.0 if _kick_side == 0.0 or arm.side == _kick_side else 0.25
				arm.knock(Vector3(2.4 * near if _kick_side != 0.0 else 0.4, -0.5, -1.6 * near), Vector3(1.2 * near, -3.0 * near, 0.0), Vector3(6.0 * near, 0.0, 0.0))
		&"leap", &"pile":
			r.knock(Vector3(0.3, -1.1, 0.4), Vector3(-2.0, 0.0, 0.0))
			l.knock(Vector3(0.3, -1.1, 0.4), Vector3(-2.0, 0.0, 0.0))


func _on_land(fall: float) -> void:
	quiet = 0.0
	var k := clampf(fall / 16.0, 0.10, 1.9)
	r.knock(Vector3(0.10, -1.7, -0.25) * k, Vector3(-3.4, 0.5, 0.0) * k, Vector3(-3.0, 0.0, 0.0) * k)
	l.knock(Vector3(0.16, -1.9, -0.25) * k, Vector3(-3.8, 0.6, 0.0) * k, Vector3(-5.0, 0.0, 0.0) * k)


func _on_step(foot: int, _speed: float, _at: Vector3) -> void:
	quiet = 0.0
	var k := clampf(pace, 0.3, 1.0)
	var here := r if foot == 1 else l
	var there := l if foot == 1 else r
	here.knock(Vector3(0.0, -0.30, 0.0) * k, Vector3(-0.9, 0.0, 0.0) * k, Vector3(-1.6, 0.0, 0.0) * k)
	there.knock(Vector3(0.0, -0.15, 0.0) * k, Vector3(-0.4, 0.0, 0.0) * k)


func _on_thrust(dir: Vector3, _n: int) -> void:
	quiet = 0.0
	var way := exo.eye.basis_now().inverse() * dir
	r.knock(Vector3(-way.x * 1.2, -way.y * 1.0, -way.z * 1.5), Vector3(way.y * -1.5 + way.z * 1.4, 0.0, 0.0))
	l.knock(Vector3(way.x * 1.2, -way.y * 1.0, -way.z * 1.6), Vector3(way.y * -1.5 + way.z * 1.4, 0.0, 0.0))


func _on_hurt(h: Hit) -> void:
	quiet = 0.0
	var k := clampf(h.amount / 30.0, 0.25, 1.6)
	var way := exo.eye.basis_now().inverse() * (h.dir if h.dir != Vector3.ZERO else Vector3.DOWN)
	r.knock(Vector3(way.x, way.y - 0.4, way.z) * 1.7 * k, Vector3(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0)) * k)
	l.knock(Vector3(-way.x, way.y - 0.4, way.z) * 1.7 * k, Vector3(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0)) * k)


# --- off and on ---------------------------------------------------------------

func _limp() -> void:
	r.want.mix(ArmPose.make(Vector3(0.36, -0.86, -0.52), Vector3(-0.95, 0.25, -0.5), Vector3(-0.7, 0, 0), 0.25, 0.0, 0.2), 1.0)
	l.want.mix(ArmPose.make(Vector3(0.38, -0.90, -0.50), Vector3(-1.05, 0.35, 0.4), Vector3(-0.8, 0, 0), 0.20, 0.1, 0.2), 1.0)
	r.hz = 1.5
	l.hz = 1.35
	r.damp = 0.8
	l.damp = 0.8
	r.shiver = 0.0
	l.shiver = 0.0


## Switched on again: the arms come up, the hands close and open once.
func _boot() -> void:
	var up := smoothstep(0.05, 0.55, _wake)
	for arm: ExoArm in [r, l]:
		var late := smoothstep(0.05, 0.55, _wake - (0.10 if arm == l else 0.0))
		arm.want.at.y -= 0.42 * (1.0 - late)
		arm.want.turn.x -= 0.7 * (1.0 - late)
		arm.hz = lerpf(2.4, 5.5, up)
		var fist := sin(clampf((_wake - 0.42) / 0.5, 0.0, 1.0) * PI)
		arm.want.grip = lerpf(arm.want.grip, 1.0, fist)
		arm.want.turn.z += 0.35 * fist


## The finishing moves hold a hand.
func _led(dt: float) -> void:
	for tag: String in _leads.keys():
		var d: Dictionary = _leads[tag]
		d.t += dt
		var arm := l if tag == "l" else r
		if d.t > 0.045:
			d.w -= dt / 0.15                         # the calls have stopped: ease home
			if d.w <= 0.0:
				_leads.erase(tag)
				continue
		quiet = 0.0
		var at: Transform3D = d.at
		if not d.view:
			at = to_view(at)
		if tag == "r":
			# The tip of the pile is given: the palm lies a fixed way behind it.
			at = Transform3D(at.basis, at * Vector3(0.0, -0.168 + ExoArm.PALM.y, ArmsRight.TIP - ExoArm.FORE + ExoArm.PALM.z))
		arm.held = at
		arm.held_w = clampf(d.w, 0.0, 1.0)
		arm.want.grip = d.grip
		arm.want.thumb = d.grip
		arm.want.elbow = d.elbow
		arm.hold.hz = 14.0


func _mark() -> void:
	var mine := transform
	exo.hand_r.transform = mine * right.tip()
	exo.palm_l.transform = mine * l.palm()
	exo.hand_l.transform = mine * left.muzzle()
