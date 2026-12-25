class_name ArmsLeft
extends RefCounted
## The left arm: the hook and its reel, the Rebound Plate that unfolds over the chest, the open
## palm behind it, and what the hand does when it sends a gadget off: the tether is shot over the
## fist, the puck goes out flat like a plate, the resonator overhand like a dart. A gadget leaves
## the hand in the tick its button goes down, so the arm is at the end of its throw at once and what
## follows is the follow-through.

const REEL := 0.066                      ## metres, the drum the cable winds on
const HINGE := Vector3(-0.115, 0.115, -0.285)
const MOUTH := Vector3(0.0, 0.140, -0.505)

## How the hand sends something off. Written like every pose for the right arm, +X outward.
class Send extends RefCounted:
	var now: ArmPose                     ## the hand in the moment it leaves
	var then: ArmPose                    ## where the arm swings on to
	var v := Vector3.ZERO                ## how fast it goes in that moment, metres and radians a second
	var w := Vector3.ZERO
	var jump := 0.72                     ## how much of the way to `now` the arm is there at once
	var on := Vector2(0.05, 0.19)        ## the seconds in which it swings on,
	var home := Vector2(0.20, 0.42)      ## and in which it comes home
	var hz := Vector2(11.0, 5.0)

	static func make(at_now: ArmPose, at_then: ArmPose, speed: Vector3, spin: Vector3) -> Send:
		var s := Send.new()
		s.now = at_now
		s.then = at_then
		s.v = speed
		s.w = spin
		return s

	func timed(swings_on: Vector2, comes_home: Vector2, how_much := 0.72) -> Send:
		on = swings_on
		home = comes_home
		jump = how_much
		return self


var a: ExoArms
var arm: ExoArm
var exo: Exo
var grapple: ExoGrapple
var plate: ReboundPlate

var hook: MeshInstance3D                 ## in the launcher
var hook_out: MeshInstance3D             ## on its way, or biting
var drum: MeshInstance3D
var cable: Node3D
var cells: Array[StandardMaterial3D] = []
var coil: StandardMaterial3D

var _slabs: Array[MeshInstance3D] = []
var _k := PackedFloat32Array()           ## how far each leaf is out of the stack
var _kv := PackedFloat32Array()
var _board: Node3D
var _claws: Array[Node3D] = []
var _claw := 0.0
var _line := 0.0                         ## metres of cable that are drawn
var _wound := 0.0
var _guard := 0.0                        ## 1: the plate is in front
var _flash := 0.0
var _burst := 0.0                        ## the leaves fly apart when the plate lets go
var _flick := 9.0                        ## seconds since something left the hand
var _sent: Send                          ## and how it left
var _side_arm := false
var _sends := {}
var _was := ExoGrapple.State.READY
var _held := 0
var _slack := 0.0
var _yank := 0.0


func _init(arms: ExoArms) -> void:
	a = arms
	exo = arms.exo
	arm = arms.l
	grapple = exo.grapple
	plate = exo.plate
	hook = _find("hook")
	drum = _find("reel_drum")
	hook_out = ExoParts.tree(&"hook")
	hook_out.name = "HookOut"
	hook_out.top_level = true
	hook_out.visible = false
	hook_out.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arms.add_child(hook_out)
	for i in 3:
		var c := hook_out.find_child("claw_%d" % (i + 1), true, false) as Node3D
		if c != null:
			_claws.append(c)
	_board = Node3D.new()
	_board.name = "Plate"
	_board.position = HINGE
	arm.fore.add_child(_board)
	for i in 6:
		var m := arm.glow.duplicate() as StandardMaterial3D
		cells.append(m)
		var s := ExoParts.tree(StringName("slab_%d" % (i + 1)))
		ExoArm.dress(s, arm.skin, m)
		_board.add_child(s)
		_slabs.append(s)
		_k.append(0.0)
		_kv.append(0.0)
	coil = arm.glow.duplicate() as StandardMaterial3D
	var pc := arm.hand.find_child("palm_coil", true, false) as MeshInstance3D
	if pc != null:
		ExoArm.dress(pc, arm.skin, coil)
	if ResourceLoader.exists("res://gadgets/cable.gd"):
		cable = (load("res://gadgets/cable.gd") as GDScript).new() as Node3D
		cable.name = "HookCable"
		cable.set(&"thickness", 0.022)
		arms.add_child(cable)
	_learn_to_throw()
	exo.grapple_fired.connect(_on_fired)
	exo.grapple_missed.connect(func() -> void: arm.knock(Vector3(0.01, -0.03, 0.06), Vector3(-0.10, 0.0, 0.06), Vector3(-0.25, 0.0, 0.0)))
	exo.grapple_bit.connect(func(_at: Vector3, _n: Vector3, _thing: Node) -> void: _on_bite())
	exo.grapple_let_go.connect(func(kind: StringName) -> void: _on_let_go(kind))
	exo.plate_up.connect(func() -> void: arm.knock(Vector3(-0.05, 0.02, 0.02), Vector3(0.0, 0.10, 0.0)))
	exo.plate_ate.connect(_on_ate)
	exo.plate_let_go.connect(func(_at: Vector3, _dir: Vector3, power: float) -> void: _on_release(power))


func _find(called: String) -> MeshInstance3D:
	var n := arm.fore.find_child(called, true, false) as MeshInstance3D
	if n == null:
		n = MeshInstance3D.new()
		n.name = called
		arm.fore.add_child(n)
	return n


func palm() -> Object:
	return exo.belt.get(&"palm") if exo.belt != null else null


func haul() -> Object:
	return grapple.haul


# --- how the arm is held ------------------------------------------------------

func think(dt: float) -> void:
	_flick += dt
	_flash = move_toward(_flash, 0.0, dt * 2.6)
	_burst = move_toward(_burst, 0.0, dt * 3.2)
	_yank = move_toward(_yank, 0.0, dt * 5.0)
	if exo.left_pose != &"" and exo.left_pose != &"palm":
		var what := exo.left_pose
		exo.left_pose = &""
		_send(what)
	var w := arm.want
	var swings := grapple.hauling()
	var on_line := grapple.state == ExoGrapple.State.FLYING or grapple.state == ExoGrapple.State.HELD or swings
	var covers := plate.up and plate.covers()
	_guard = move_toward(_guard, 1.0 if covers else 0.0, dt * (13.0 if covers else 7.0))
	if plate.up:
		a.quiet = 0.0
		if on_line:
			_hold_low(w)
		_shield(w, _guard)
	if on_line and not plate.up:
		_along_the_line(w)
	elif _sent != null and _flick < _sent.home.y:
		_follow_through(w)
	elif not plate.up and palm() != null and bool(palm().get(&"on")):
		_open_palm(w)
	if exo.through > 0.0 and not plate.up:
		# Through a wall that has just burst: the forearm comes up in front of the eyes.
		var k := smoothstep(0.0, 0.12, exo.through)
		w.mix(ArmPose.make(Vector3(-0.02, -0.10, -0.46), Vector3(0.50, 0.95, 0.0), Vector3(-0.3, 0, 0), 0.9, 0.0, 0.8, 0.5), k)
		arm.hz = 14.0
	_was = grapple.state


## Over the chest, its leaves toward whatever comes; the hand behind it open, palm out.
func _shield(w: ArmPose, k: float) -> void:
	var soak := clampf(1.0 - plate.last_eat * 5.0, 0.0, 1.0)
	var full := plate.level()
	var p := ArmPose.make(Vector3(-0.285, -0.385 + 0.04 * soak, -0.62 + 0.05 * soak), Vector3(0.03, 1.46, 0.04 + 0.10 * soak), Vector3(0.0, -0.10, 1.45), 0.06, 0.8, 0.0, 0.7)
	# Aside, while the pile strikes past it.
	var off := ArmPose.make(Vector3(0.33, -0.30, -0.58), Vector3(0.10, 0.42, 0.25), Vector3(0.3, 0.0, 0.6), 0.2, 0.5, 0.1)
	w.mix(off.mix(p, smoothstep(0.0, 1.0, k)), 1.0)
	arm.hz = 9.5 if k < 0.95 else 6.5
	arm.damp = 0.62
	arm.shiver = 0.0006 + 0.0022 * full * full
	# The head of the pile looks out beside it.
	a.r.want.shift(Vector3(0.085, -0.02, 0.05) * k, Vector3(0.0, -0.06, 0.0) * k)


## A cable under load while the plate is up: the arm stays low and lets the reel do it.
func _hold_low(w: ArmPose) -> void:
	w.shift(Vector3(0.04, -0.06, 0.04))


func _way_to(at: Vector3) -> Vector3:
	var from := a.global_transform * Vector3(-0.36, -0.34, -0.10)
	var d := at - from
	if d.length_squared() < 0.01:
		return Vector3.FORWARD
	return (a.global_basis.inverse() * d).normalized()


## The forearm points where the cable goes. What pulls from behind the eye pulls the arm to the
## edge of the view, not round the back of the head.
func _along_the_line(w: ArmPose) -> void:
	a.quiet = 0.0
	var way := _way_to(grapple.hook_at)
	var h := haul()
	var spin := false
	if grapple.hauling() and h != null:
		way = (a.global_basis.inverse() * (h.get(&"swing_dir") as Vector3)).normalized()
		spin = int(h.get(&"state")) >= 3
	var off := way.angle_to(Vector3.FORWARD)
	var most := 0.95
	if off > most:
		var axis := Vector3.FORWARD.cross(way)
		way = Vector3.FORWARD.rotated(axis.normalized(), most) if axis.length_squared() > 0.0001 else Vector3.FORWARD
	var pull := clampf(grapple.taut, 0.0, 1.0)
	var pitch := asin(clampf(way.y, -1.0, 1.0))
	var yaw := atan2(way.x, -way.z)
	var out := Vector3(-0.31, -0.395, -0.05) + way * 0.78
	if grapple.state == ExoGrapple.State.FLYING:
		arm.hz = 13.0
		pull = 0.3
	elif grapple.hanging:
		# Holding on right at the hook: the arm is bent and carries the suit.
		out = Vector3(-0.20, 0.02, -0.56) + way * Vector3(0.12, 0.10, 0.0)
		pitch = maxf(pitch, 0.55)
		arm.hz = 5.0
	else:
		arm.hz = 7.5
	if spin:
		# Winding it up: the arm goes round with it, low enough to look over.
		out = Vector3(-0.27, -0.33, -0.74) + way * Vector3(0.17, 0.12, 0.10)
		pitch = clampf(pitch + 0.12, 0.05, 0.42)
		yaw = clampf(yaw, -0.6, 0.7)
		arm.hz = 9.0
	w.at = Vector3(-out.x, out.y, out.z)
	w.turn = Vector3(pitch, yaw, 0.16 * pull)
	w.hand = Vector3(-0.05, 0.0, 0.0)
	w.grip = 1.0
	w.thumb = 1.0
	w.elbow = 0.0
	arm.shiver = 0.0005 + 0.0042 * pull * pull
	arm.damp = 0.6
	var rest := a.r.want
	if exo.pile.state != PileDriver.State.READY:
		return
	if grapple.state == ExoGrapple.State.HELD:
		if grapple.hanging:
			rest.shift(Vector3(0.03, -0.07, 0.05), Vector3(-0.2, 0.0, 0.0))
		else:
			# In a swing the free arm is the balance: out to the side, trailing.
			var fast := clampf(exo.velocity.length() / 24.0, 0.0, 1.0)
			rest.shift(Vector3(0.10, 0.03, 0.10) * fast, Vector3(0.16, -0.30, -0.22) * fast)
	elif grapple.hauling() and h != null:
		# Something heavy: the right hand comes to the reel and helps to hold.
		var heavy := clampf(float(h.get(&"tension")) * 1.3 + (0.5 if spin else 0.0), 0.0, 1.0)
		if heavy > 0.05:
			var to := w.at
			rest.mix(ArmPose.make(Vector3(clampf(0.30 - to.x * 0.25, 0.16, 0.34), minf(to.y - 0.06, -0.36), to.z + 0.10), Vector3(pitch * 0.5, 0.34, -0.25), Vector3(0.0, 0.25, 0.0), 0.85, 0.0, 0.8), smoothstep(0.0, 0.6, heavy))
			a.r.shiver = arm.shiver
			a.r.hz = arm.hz * 0.9


func _open_palm(w: ArmPose) -> void:
	a.quiet = 0.0
	var n: int = (palm().get(&"held") as Array).size()
	w.take(ArmPose.make(Vector3(0.23, -0.27, -0.66), Vector3(0.62, 0.10, 0.10), Vector3(0.82, 0.0, 0.0), -0.05, 1.0, 0.0, 0.3))
	arm.hz = 8.0
	arm.shiver = 0.0008 + 0.0009 * n


func _learn_to_throw() -> void:
	# What the palm held: over the top, across and down.
	_sends[&"throw"] = Send.make(
		ArmPose.make(Vector3(0.19, -0.29, -0.95), Vector3(0.03, 0.22, 0.12), Vector3(-0.35, 0.10, 0.0), 0.02, 0.9, 0.0),
		ArmPose.make(Vector3(0.03, -0.47, -0.74), Vector3(-0.02, 0.62, 0.60), Vector3(-0.60, 0.0, 0.0), 0.15, 0.5, 0.1),
		Vector3(-1.4, -0.5, -2.6), Vector3(-3.0, 5.0, 2.0))
	# The clamp is shot out over the fist, and the arm takes the kick.
	_sends[&"tether"] = Send.make(
		ArmPose.make(Vector3(0.25, -0.255, -0.90), Vector3(0.04, 0.17, 0.10), Vector3(0.06, 0.0, 0.0), 1.0, 0.0, 1.0),
		ArmPose.make(Vector3(0.30, -0.215, -0.63), Vector3(0.30, 0.12, 0.22), Vector3(-0.12, 0.0, 0.0), 0.95, 0.0, 0.9),
		Vector3(0.1, 0.5, 2.6), Vector3(2.4, 0.0, 0.8)).timed(Vector2(0.0, 0.10), Vector2(0.16, 0.46), 0.80)
	# Flat out from the chest, palm down, the wrist last.
	_sends[&"puck"] = Send.make(
		ArmPose.make(Vector3(0.12, -0.235, -0.80), Vector3(0.22, 0.50, 0.05), Vector3(0.10, 0.25, 0.0), 0.15, 0.4, 0.2),
		ArmPose.make(Vector3(0.44, -0.225, -0.84), Vector3(0.20, -0.16, -0.30), Vector3(0.12, -0.45, 0.0), 0.0, 0.9, 0.0),
		Vector3(3.4, 0.1, -0.9), Vector3(0.0, -7.0, -2.0)).timed(Vector2(0.0, 0.10), Vector2(0.18, 0.50), 0.85)
	# It flies and is told to stay: the hand shuts round it from afar.
	_sends[&"stay"] = Send.make(
		ArmPose.make(Vector3(0.23, -0.23, -0.86), Vector3(0.42, 0.14, 0.10), Vector3(0.55, 0.0, 0.0), 0.0, 0.9, 0.0),
		ArmPose.make(Vector3(0.24, -0.25, -0.68), Vector3(0.40, 0.20, 0.10), Vector3(0.10, 0.0, 0.0), 1.0, 0.0, 1.0),
		Vector3(0.0, 0.3, -0.8), Vector3.ZERO).timed(Vector2(0.06, 0.18), Vector2(0.30, 0.60), 0.6)
	# It pulls and is told to push: the fist turns over and springs open.
	_sends[&"flip"] = Send.make(
		ArmPose.make(Vector3(0.24, -0.25, -0.76), Vector3(0.36, 0.20, -0.9), Vector3(0.10, 0.0, 0.0), 1.0, 0.0, 1.0),
		ArmPose.make(Vector3(0.24, -0.24, -0.90), Vector3(0.22, 0.12, 0.55), Vector3(0.45, 0.0, 0.0), 0.0, 1.0, 0.0),
		Vector3(0.0, 0.2, -0.6), Vector3(0.0, 0.0, 9.0)).timed(Vector2(0.03, 0.14), Vector2(0.26, 0.54), 0.55)
	# Over the shoulder like a dart.
	_sends[&"resonator"] = Send.make(
		ArmPose.make(Vector3(0.20, -0.215, -0.93), Vector3(0.27, 0.20, -0.10), Vector3(-0.25, 0.0, 0.0), 0.10, 0.5, 0.1),
		ArmPose.make(Vector3(0.13, -0.45, -0.86), Vector3(-0.10, 0.32, 0.12), Vector3(-0.60, 0.0, 0.0), 0.15, 0.5, 0.1),
		Vector3(-0.2, -1.6, -2.4), Vector3(-3.5, 0.5, 0.0)).timed(Vector2(0.03, 0.15), Vector2(0.20, 0.46), 0.80)


## The hand is already at the end of the throw; from here it goes on.
func _send(what: StringName) -> void:
	a.quiet = 0.0
	if what == &"puck" and exo.belt != null:
		# The button was pressed: it has just been thrown, told to stay where it is, or turned round.
		var puck := exo.belt.get(&"puck") as GravityPuck
		if puck != null and puck.state == GravityPuck.Is.PULL:
			what = &"stay"
		elif puck != null and puck.state == GravityPuck.Is.REST:
			what = &"flip"
	_sent = _sends.get(what, _sends[&"throw"])
	_flick = 0.0
	_side_arm = not _side_arm
	var p := _sent.now
	arm.at.x = arm.at.x.lerp(arm._mirror(p.at), _sent.jump)
	arm.turn.x = arm.turn.x.lerp(arm._mirror_turn(p.turn + Vector3(0, 0, 0.23 if _side_arm else -0.22) * float(what == &"throw")), _sent.jump)
	arm.bend.x = arm._mirror_turn(p.hand)
	arm.at.v = arm._mirror(_sent.v)
	arm.turn.v = arm._mirror_turn(_sent.w)
	arm.hold.x = Vector3(p.grip, p.spread, p.thumb)
	a.r.knock(Vector3(0.02, -0.01, 0.04), Vector3(0.0, -0.06, 0.0))


func _follow_through(w: ArmPose) -> void:
	var p := ArmPose.new().take(_sent.now)
	p.mix(_sent.then, smoothstep(_sent.on.x, _sent.on.y, _flick))
	w.mix(p, 1.0 - smoothstep(_sent.home.x, _sent.home.y, _flick))
	arm.hz = lerpf(_sent.hz.x, _sent.hz.y, smoothstep(_sent.on.y * 0.5, _sent.home.y, _flick))
	arm.damp = 0.7


# --- knocks -------------------------------------------------------------------

func _on_fired() -> void:
	arm.knock(Vector3(0.0, 0.045, 0.14), Vector3(0.22, 0.0, 0.05), Vector3(-0.2, 0.0, 0.0))
	_slack = 0.5


func _on_bite() -> void:
	arm.knock(Vector3(-0.015, 0.015, -0.12), Vector3(-0.10, 0.0, 0.0))
	a.r.knock(Vector3(0.01, -0.01, 0.05))
	_yank = 1.0
	if cable != null:
		cable.set(&"shake", 0.10)


func _on_let_go(kind: StringName) -> void:
	if kind == &"throw":
		# What hung on the cable is on its way: the arm whips after it.
		arm.knock(Vector3(-0.05, -0.05, -0.20), Vector3(-0.28, 0.10, 0.0))
		a.r.knock(Vector3(0.02, -0.03, -0.12), Vector3(-0.12, 0.0, 0.0))
	else:
		arm.knock(Vector3(0.01, 0.05, 0.07), Vector3(0.14, 0.0, 0.0))


func _on_ate(amount: float, _at: Vector3, perfect: bool) -> void:
	var k := clampf(amount / 32.0, 0.25, 1.7)
	arm.knock(Vector3(0.01, 0.040, 0.12) * k, Vector3(0.10, -0.05, randf_range(-0.10, 0.10)) * k)
	a.r.knock(Vector3(0.01, -0.02, 0.05) * k)
	_flash = 1.0
	if perfect:
		_flash = 1.5
		_burst = maxf(_burst, 0.35)


func _on_release(power: float) -> void:
	arm.knock(Vector3(0.0, 0.03, -0.20 - 0.16 * power), Vector3(0.08, 0.0, 0.0))
	a.r.knock(Vector3(0.03, 0.01, 0.06 + 0.06 * power), Vector3(0.06, -0.05, 0.0))
	_flash = 1.6
	_burst = 0.55 + 0.6 * power
	_guard = 1.0


## For want of anything to do: the leaves of the plate rattle through once, the reel turns to and
## fro.
func ripple() -> void:
	for i in 6:
		_kv[i] += 5.5 + 1.2 * i


func spin(by: float) -> void:
	_wound += by


# --- the moving parts ---------------------------------------------------------

func show(dt: float) -> void:
	_leaves(dt)
	_reel(dt)
	var p := palm()
	var on := p != null and bool(p.get(&"on"))
	var n: int = (p.get(&"held") as Array).size() if p != null else 0
	if n > _held and _held >= 0:
		arm.knock(Vector3(0.0, 0.01, 0.06), Vector3(0.06, 0.0, 0.0), Vector3(0.12, 0.0, 0.0))
	_held = n
	var want := 0.15 + (1.3 + 0.35 * n + 0.4 * sin(a._clock * 23.0) if on else 0.0) + (2.4 * (1.0 - _flick * 4.0) if _flick < 0.25 else 0.0)
	coil.emission_energy_multiplier = lerpf(coil.emission_energy_multiplier, want, 1.0 - exp(-18.0 * dt))


## Six leaves out of the stack on the forearm: each a little after the last, a little too far, and
## back into line.
func _leaves(dt: float) -> void:
	var goal := plate.open if plate.up else 0.0
	if not plate.up and _burst > 0.12:
		goal = 1.0                               # the shock goes out before the leaves fold
	var lit := plate.level()
	for i in 6:
		var col := i % 3
		var row := i / 3
		var start := (0.10 * absf(col - 1) + 0.12 * row)
		var g := clampf((goal - start) / (1.0 - start), 0.0, 1.0)
		var w := TAU * (8.5 if goal > 0.5 else 6.5)
		var z := 0.50 if goal > 0.5 else 0.80
		var left := dt
		while left > 0.0:                        # small steps: stiff springs, and a picture may take long
			var h := minf(left, 0.006)
			_kv[i] += (-w * w * (_k[i] - g) - 2.0 * z * w * _kv[i]) * h
			_k[i] += _kv[i] * h
			left -= h
		var k := _k[i]
		var out := clampf(k, 0.0, 1.25)
		var stowed := Vector3(-0.014 - 0.0225 * i, -HINGE.y, 0.0)
		var spread := 1.0 + 0.16 * _burst
		var open := Vector3(-0.030 - 0.045 * _burst, (0.118 if row == 0 else -0.118) * spread, (1 - col) * 0.286 * spread)
		var s := _slabs[i]
		s.position = stowed.lerp(open, out) + Vector3(-0.07 * sin(clampf(k, 0.0, 1.0) * PI), 0.0, 0.0)
		# The outer leaves lean back a little, so the wall is a shallow bowl round the pilot.
		var bowl := (1 - col) * 0.15 * out
		var tip := (1.0 if row == 0 else -1.0) * 0.07 * out
		s.basis = Basis.from_euler(Vector3((1.0 - clampf(k, 0.0, 1.0)) * clampf(k, 0.0, 1.0) * 1.6 * (1.0 if row == 0 else -1.0), -bowl, tip))
		var full := clampf(lit * 6.0 - i, 0.0, 1.0)
		var beat := 1.0 + (0.35 * sin(a._clock * 17.0) if lit >= 0.99 else 0.0)
		cells[i].emission_energy_multiplier = 0.10 + out * 0.22 + 1.7 * full * beat + 3.4 * _flash * out
		cells[i].emission = ExoParts.GLOW.lerp(Color(1.0, 0.90, 0.72), clampf(_flash * 0.8 + (0.35 if lit >= 0.99 else 0.0), 0.0, 1.0))


## The cable, the drum it winds on and the hook at the other end.
func _reel(dt: float) -> void:
	var out := grapple.out()
	hook.visible = not out
	hook_out.visible = out
	_slack = move_toward(_slack, 0.0, dt * 1.6)
	var was := _line
	var from := a.global_transform * (arm.fore.transform * MOUTH)
	if out:
		var to := grapple.hook_at
		var d := from.distance_to(to)
		_line = d
		var way := (to - from) / d if d > 0.05 else a.global_basis * Vector3.FORWARD
		var up := Vector3.UP if absf(way.y) < 0.97 else Vector3.RIGHT
		var face := Basis.looking_at(way, up)
		if grapple.state == ExoGrapple.State.FLYING:
			face = face * Basis(Vector3.BACK, a._clock * 26.0)
		hook_out.global_transform = Transform3D(face, to - way * 0.05)
		if cable != null:
			if grapple.hauling():
				cable.call(&"hide_cable")            # the gadgets draw that one
			else:
				if grapple.state == ExoGrapple.State.FLYING:
					cable.set(&"coil", 0.16)
				cable.set(&"tension", grapple.taut * 160000.0)
				var hang := 0.0
				if grapple.state == ExoGrapple.State.HELD:
					hang = maxf(0.0, (1.0 - grapple.taut * 2.5)) * (1.0 - grapple.reeling) * d * 0.02
				elif grapple.state == ExoGrapple.State.BACK:
					hang = d * 0.05
				cable.call(&"show_between", from, to, hang)
	else:
		_line = 0.0
		if cable != null:
			cable.call(&"hide_cable")
	_wound += clampf((_line - was) / REEL, -55.0 * dt, 55.0 * dt)
	drum.basis = ExoParts.place(&"reel_drum").basis * Basis(Vector3.RIGHT, _wound)
	var open := 0.0
	if grapple.state == ExoGrapple.State.FLYING:
		open = 0.95
	elif out and grapple.state != ExoGrapple.State.BACK:
		open = 0.34
	_claw = lerpf(_claw, open, 1.0 - exp(-26.0 * dt))
	for i in _claws.size():
		_claws[i].transform = ExoParts.place(StringName("claw_%d" % (i + 1))) * Transform3D(Basis(Vector3.RIGHT, _claw), Vector3.ZERO)


## Where the cable leaves the arm; with nothing on the line, the wrist: what the hand holds hangs there.
func muzzle() -> Transform3D:
	var t := arm.fore.transform
	if grapple.out():
		return Transform3D(t.basis, t * MOUTH)
	return Transform3D(t.basis, arm.wrist_at())
