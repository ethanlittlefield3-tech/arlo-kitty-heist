class_name ArmsRight
extends RefCounted
## The right arm: the piledriver. Cocking is three clicks of the hammer, each a jolt; the blow is
## out within two frames, as far as there is something to hit; then the arm takes the recoil and
## the breech closes on the next spike.
##
## Quick punches come in threes. After the second the arm draws back high by itself, its lamps count
## one, two, and at the third it clicks: that is the moment. Pressed there the big one comes over the
## top and across the picture; mashed, the third is a slap with nothing behind it.

const TIP := 0.735                       ## the spike's tip ahead of the elbow, at rest
const ABOVE := 0.168                     ## the pile over the forearm
const STROKE := 0.62

var a: ExoArms
var arm: ExoArm
var exo: Exo
var pile: PileDriver

var ram: MeshInstance3D
var spike: MeshInstance3D
var inner: MeshInstance3D                ## the pile's second length, for a target further out
var needle: MeshInstance3D
var gauges: Array[StandardMaterial3D] = []

var _was := PileDriver.State.READY
var _t := 0.0                            ## seconds in this state, by the picture's clock
var _back := 0.3
var _out := 0.0                          ## metres the pile is out
var _reach := STROKE
var _ram := ExoSpring.new(15.0, 0.42)    ## x: the hammer behind its yoke
var _needle := ExoSpring.new(5.0, 0.28)
var _heat := 0.0
var _hard := 0.0                         ## how big the last blow was, 0 to 1
var _hit := false
var _empty := 0.0                        ## seconds the breech stays without a spike
var _shot := 9.0                         ## since a blow that is only drawn (strike)
var _lit := [0.0, 0.0, 0.0]
var _push := 0.0                         ## metres the whole arm is thrown forward
var _gift := 0.0                         ## 1: a caught blow sits in the pile, the next one is a full ram
var _pump := 9.0                         ## since it tried its hammer, for want of anything to do
var _wind := 0.0                         ## 0 to 1: drawn back high for the third punch
var _count := 0                          ## lamps lit on the way to the moment for it
var _click := 0.0                        ## 1 as that moment comes, then it dies away
var _big := 9.0                          ## seconds since a third punch in its moment
var _slap := 9.0                         ## seconds since one that was only mashed
var _deep := 0.0                         ## seconds the pile stays in what stood open


func _init(arms: ExoArms) -> void:
	a = arms
	exo = arms.exo
	arm = arms.r
	pile = exo.pile
	ram = _find("pile_ram")
	spike = _find("pile_spike")
	needle = _find("dial_needle")
	for i in 3:
		var g := _find("gauge_%d" % (i + 1))
		var m := arm.glow.duplicate() as StandardMaterial3D
		m.emission_energy_multiplier = 0.0
		if g.mesh != null:
			for k in g.mesh.get_surface_count():
				g.set_surface_override_material(k, m)
		gauges.append(m)
	inner = MeshInstance3D.new()
	inner.mesh = spike.mesh
	inner.visible = false
	arm.fore.add_child(inner)
	ExoArm.dress(inner, arm.skin, arm.glow)
	exo.pile_stage.connect(_on_stage)
	exo.pile_fired.connect(_on_fired)
	exo.pile_hit.connect(func(h: Hit) -> void: _on_hit(h))
	exo.spike_set.connect(func(_s: Node3D) -> void: _empty = 0.24)
	exo.slammed.connect(func(_at: Vector3, level: float) -> void: _on_slam(level))


func _find(called: String) -> MeshInstance3D:
	var n := arm.fore.find_child(called, true, false) as MeshInstance3D
	if n == null:
		n = MeshInstance3D.new()
		n.name = called
		arm.fore.add_child(n)
	return n


func think(dt: float) -> void:
	var s := pile.state
	if s != _was:
		_t = 0.0
		if s == PileDriver.State.BACK:
			_back = maxf(pile.back_time, 0.05)
		_was = s
	_t += dt
	_empty -= dt
	_shot += dt
	_pump += dt
	_big += dt
	_slap += dt
	if _deep > 0.0:
		_deep -= dt
		if _deep <= 0.0:
			_tear_out()
	var w := arm.want
	_loaded(dt)
	_rhythm(dt)
	match s:
		PileDriver.State.COCK:
			a.quiet = 0.0
			var k := smoothstep(0.0, 0.10, _t)
			w.shift(Vector3(-0.03, 0.02, 0.13) * k, Vector3(0.03, 0.10, 0.0) * k)
			w.grip = 1.0
			w.thumb = 1.0
			arm.hz = 9.0
			arm.damp = 0.6
			var c := pile.level
			if c > 0.0:
				# Coiled: the elbow goes back and up, the pile comes in front of the eye.
				w.shift(Vector3(-0.045, 0.062, -0.015) * smoothstep(0.0, 0.8, c), Vector3(-0.03, 0.10, -0.20) * smoothstep(0.0, 0.8, c))
				arm.shiver = 0.0004 + 0.0042 * c * c
				var o := a.l
				if exo.busy_l == &"" and exo.left_pose == &"":
					# The other hand reaches for the target, like a boxer's.
					o.want.mix(ArmPose.make(Vector3(0.36, -0.30, -0.92), Vector3(0.05, 0.16, 0.45), Vector3(0.50, 0.0, 0.0), 0.10, 0.85, 0.05), smoothstep(0.0, 0.5, c))
					o.shiver = 0.0012 * c
		PileDriver.State.LUNGE:
			a.quiet = 0.0
			if _big < 1.0:
				w.take(_high())                      # it flies there with the arm still up
			else:
				w.shift(Vector3(-0.075, 0.085, 0.06), Vector3(-0.02, 0.17, -0.26))
			w.grip = 1.0
			w.thumb = 1.0
			arm.hz = 10.0
			arm.shiver = 0.004
			a.l.want.shift(Vector3(0.10, 0.04, 0.16), Vector3(-0.10, -0.2, 0.0))
		PileDriver.State.SLAM:
			a.quiet = 0.0
			w.shift(Vector3(-0.08, 0.17, 0.08), Vector3(0.16, 0.15, -0.26))
			w.grip = 1.0
			w.thumb = 1.0
			arm.hz = 7.0
			arm.shiver = 0.006
			if exo.busy_l == &"":
				a.l.want.shift(Vector3(0.16, 0.22, 0.05), Vector3(0.55, -0.45, 0.0), Vector3(0.5, 0.0, 0.0))
				a.l.want.grip = 0.05
				a.l.want.spread = 1.0
				a.l.shiver = 0.005
		PileDriver.State.STRIKE:
			a.quiet = 0.0
			if _big < 1.0:
				w.take(_across())
			elif _slap < 1.0:
				w.shift(Vector3(-0.05, -0.02, 0.05), Vector3(-0.16, -0.06, 0.34))
			elif pile.combo == 2:
				# The second comes from the other side of the fist: one, two.
				w.shift(Vector3(-0.15, 0.13, 0.0), Vector3(-0.02, 0.16, -0.62))
			else:
				w.shift(Vector3(-0.17, 0.10, 0.0), Vector3(0.03, 0.10, 0.0))
			w.grip = 1.0
			w.thumb = 1.0
			arm.hz = 16.0
		PileDriver.State.BACK:
			a.quiet = 0.0
			w.grip = 1.0
			w.thumb = 1.0
			if _deep > 0.0:
				w.take(_across())
				arm.hz = 16.0
			elif _big < 1.0:
				_follow()
			elif _slap < 1.0:
				_droop()
			else:
				_recover(dt)
	_blow(dt)


## A blow was caught in the very moment: the hammer flies back by itself, all three lamps are lit
## and the arm shakes with it, until it is let go or lost.
func _loaded(dt: float) -> void:
	var now := pile.gift > 0.0 and (pile.state == PileDriver.State.READY or pile.state == PileDriver.State.BACK)
	if now and _gift <= 0.0:
		_ram.v.x = 4.5
		_needle.v.x += 16.0
		arm.knock(Vector3(0.006, 0.030, 0.085), Vector3(0.10, -0.03, 0.12), Vector3(-0.15, 0.0, 0.0))
	_gift = move_toward(_gift, 1.0 if now else 0.0, dt * (9.0 if now else 5.0))
	if _gift <= 0.0:
		return
	a.quiet = 0.0
	# It fades in the last moment: use it.
	var k := _gift * (0.55 + 0.45 * smoothstep(0.0, 0.35, pile.gift))
	arm.want.shift(Vector3(-0.045, 0.055, 0.055) * k, Vector3(0.02, 0.10, -0.14) * k)
	arm.want.grip = 1.0
	arm.want.thumb = 1.0
	arm.hz = 7.5
	arm.shiver = maxf(arm.shiver, 0.0042 * k)


# --- one, two, and the third in its moment ------------------------------------

## Drawn back beside the head, the pile over the shoulder and its lamps to the eye.
func _high() -> ArmPose:
	return ArmPose.make(Vector3(0.295, -0.085, -0.68), Vector3(0.36, 0.28, 0.40), Vector3(-0.25, 0.0, 0.0), 1.0, 0.0, 1.0, 1.0)


## Over the top and across: where the big one lands.
func _across() -> ArmPose:
	return ArmPose.make(Vector3(0.055, -0.115, -0.80), Vector3(-0.10, 0.30, -0.42), Vector3(0.10, 0.0, 0.0), 1.0, 0.0, 1.0, 0.5)


func _rhythm(dt: float) -> void:
	var s := pile.state
	var idle := s == PileDriver.State.READY or s == PileDriver.State.BACK
	var open := pile.beat_left > 0.0
	var waits := idle and (open or pile.beat_in < INF) and (s == PileDriver.State.READY or _t > 0.05)
	_click = move_toward(_click, 0.0, dt * 4.5)
	if not waits:
		_count = 0
		_wind = move_toward(_wind, 0.0, dt * (5.0 if idle else 30.0))
	else:
		_wind = move_toward(_wind, 1.0, dt * 7.0)
		var n := 3 if open else (2 if pile.beat_in < 0.11 else (1 if pile.beat_in < 0.22 else 0))
		if n > _count:
			_count = n
			_needle.v.x += 5.0
			if n == 3:
				# Now.
				_click = 1.0
				_ram.v.x = 3.6
				arm.knock(Vector3(0.012, 0.030, 0.050), Vector3(0.10, -0.03, 0.16), Vector3(-0.22, 0.0, 0.0))
				a.l.knock(Vector3(0.0, 0.012, 0.012), Vector3(0.04, 0.0, 0.0))
			else:
				arm.knock(Vector3(0.0, 0.006, 0.012), Vector3(0.02, 0.0, 0.03))
	if _wind <= 0.0:
		return
	a.quiet = 0.0
	var k := smoothstep(0.0, 1.0, _wind)
	arm.want.mix(_high(), k)
	arm.hz = lerpf(arm.hz, 6.0, k)
	arm.damp = 0.62
	if open:
		# It wants to go; in the last moment it sinks.
		var left_ := smoothstep(0.0, 0.10, pile.beat_left)
		arm.shiver = 0.0042 * left_
		arm.want.shift(Vector3(0.0, -0.05, 0.0) * (1.0 - left_), Vector3(-0.12, 0.0, 0.0) * (1.0 - left_))
	if a.l.held_w <= 0.0 and exo.busy_l == &"" and exo.left_pose == &"":
		# The other hand goes out in front and takes the measure.
		a.l.want.mix(ArmPose.make(Vector3(0.34, -0.29, -0.90), Vector3(0.06, 0.18, 0.42), Vector3(0.45, 0.0, 0.0), 0.10, 0.85, 0.05), k * 0.8)


## The big one goes on through what it hit, down and across the body; then the arm comes up from
## below and shows its breech.
func _follow() -> void:
	var w := arm.want
	if _t < 0.05:
		w.take(_across())
		arm.hz = 16.0
		return
	var k := clampf(_t / _back, 0.0, 1.0)
	var home := smoothstep(0.42, 0.85, k)
	var rest := ArmPose.new().take(w)
	w.take(ArmPose.make(Vector3(-0.09, -0.40, -0.66), Vector3(-0.34, 0.62, -0.55), Vector3(0.15, 0.0, 0.0), 1.0, 0.0, 1.0, 0.9)).mix(rest, home)
	arm.hz = lerpf(7.0, 5.5, home)
	arm.damp = 0.66


## Nothing behind it: the fist drops off its line and wobbles home.
func _droop() -> void:
	var k := clampf(_t / _back, 0.0, 1.0)
	var off := 1.0 - smoothstep(0.45, 1.0, k)
	arm.want.shift(Vector3(0.02, -0.085, 0.05) * off, Vector3(-0.24, -0.08, 0.30) * off, Vector3(-0.35, 0.0, 0.0) * off)
	arm.hz = 4.2
	arm.damp = 0.34


## Out and back. The way out is two frames long; the picture then stands for as long as the game
## stops on the blow, and the arm comes home with the recoil in it.
func _blow(dt: float) -> void:
	var s := pile.state
	var goal := 0.0
	var fast := 9.0
	if s == PileDriver.State.STRIKE:
		goal = 1.0
		fast = 85.0
	elif s == PileDriver.State.BACK and (_t < 0.035 + 0.03 * _hard or _deep > 0.0):
		goal = 1.0
		fast = 85.0
	elif _shot < 0.075:
		goal = 1.0
		fast = 85.0
	elif s == PileDriver.State.BACK:
		fast = lerpf(21.0, 11.0, _hard)
	_push = lerpf(_push, goal, 1.0 - exp(-fast * dt))
	_out = lerpf(_out, goal * _reach, 1.0 - exp(-(fast * 1.15) * dt))
	if goal == 0.0:
		_out = move_toward(_out, 0.0, dt * 1.6)
	var f := _push * (lerpf(0.30, 0.42, _hard) + (0.12 if _deep > 0.0 else 0.0)) * (0.55 if _slap < 1.0 else 1.0)
	arm.extra = Transform3D(Basis.IDENTITY, Vector3(-0.05 * _push, 0.05 * _push, -f)) * arm.extra


## After a big blow the arm rolls the breech to the eye, pumps the hammer and takes the next spike.
func _recover(_dt: float) -> void:
	if _hard <= 0.05:
		arm.hz = 8.0
		return
	var k := clampf(_t / _back, 0.0, 1.0)
	var show := smoothstep(0.12, 0.34, k) * (1.0 - smoothstep(0.72, 1.0, k))
	arm.want.shift(Vector3(-0.03, 0.045, 0.10) * show, Vector3(0.12, 0.08, 0.42) * show)
	arm.hz = 6.5
	arm.damp = 0.62


func _on_stage(stage: int) -> void:
	# A click: the hammer drops into its next notch and the arm feels it.
	_ram.x.x = maxf(_ram.x.x, 0.05 * (stage - 1))
	_ram.v.x = 2.2
	arm.knock(Vector3(0.004, 0.012, 0.030) * (0.7 + 0.3 * stage), Vector3(0.045, -0.02, 0.06))
	_needle.v.x += 6.0


func _on_fired(level: float) -> void:
	_deep = 0.0
	_big = 0.0 if pile.timed and pile.combo == 3 else 9.0
	_slap = 0.0 if pile.combo == 3 and not pile.timed else 9.0
	fire(-1.0, 0.0 if not pile.ram else lerpf(0.35, 1.0, level))
	if _big < 1.0:
		_hard = maxf(_hard, 0.8)
		_reach = maxf(_reach, 0.45)
		exo.eye.push(Vector3(-0.35, -0.45, -0.7), Vector3(-0.75, 0.45, 0.95))      # the shoulder goes with it
	elif _slap < 1.0:
		_reach *= 0.45
		_heat = 0.0


## The picture of a blow: `far` metres of pile, or as far as there is something in front.
func fire(far: float, hard: float) -> void:
	_hard = hard
	_hit = false
	var most := lerpf(2.2, 2.6, clampf(hard * 1.6, 0.0, 1.0))
	if far < 0.0:
		far = lerpf(0.75, 1.3, hard)
		var there := exo.aim(5.0)
		if not there.is_empty():
			# From the tip of the arm that is thrown forward to what stands there.
			far = float(there.distance) - (absf(arm.want.at.z) - ExoArm.FORE + TIP + lerpf(0.30, 0.42, hard)) + 0.12
	else:
		_shot = 0.0
	_reach = clampf(far, 0.18, most)
	_ram.v.x = 0.0
	_heat = maxf(_heat, 0.35 + hard * 0.65)
	_needle.v.x -= 10.0


func _on_hit(h: Hit) -> void:
	_hit = true
	var k := 0.35 + _hard
	if h.in_opening:
		# Right through: the arm is in it to the elbow, and stays there for a moment.
		_deep = 0.10
		_hard = 1.0
		exo.eye.smash()
		return
	arm.knock(Vector3(0.012, 0.050, 0.11) * k, Vector3(0.17, -0.07, 0.10) * k, Vector3(-0.2, 0.0, 0.0) * k)
	if _hard > 0.05 and exo.busy_l == &"":
		a.l.knock(Vector3(0.03, -0.02, 0.05) * k, Vector3(0.06, -0.10, 0.0) * k)


## Out of it again: that takes the whole body.
func _tear_out() -> void:
	arm.hz = 6.5
	arm.knock(Vector3(0.03, 0.085, 0.20), Vector3(0.34, -0.12, 0.26), Vector3(-0.4, 0.0, 0.0))
	if exo.busy_l == &"":
		a.l.knock(Vector3(0.07, -0.03, -0.05), Vector3(0.08, -0.18, 0.0))
	exo.eye.push(Vector3(0.15, 0.30, 1.5), Vector3(0.95, -0.20, -0.45))


func _on_slam(level: float) -> void:
	fire(1.1, 0.7 + 0.3 * level)
	arm.knock(Vector3(0.02, -0.08, 0.06), Vector3(0.12, 0.0, 0.08))
	a.l.knock(Vector3(0.08, -0.14, 0.03), Vector3(-0.22, -0.10, 0.0))


## The moving parts of the pile, after the arm has moved.
func show(dt: float) -> void:
	var c := pile.level if pile.state == PileDriver.State.COCK else 0.0
	var stage := maxi(pile.stage if pile.state == PileDriver.State.COCK else 0, _count)
	var ahead := _out / maxf(_reach, 0.01)
	if pile.state == PileDriver.State.COCK:
		_ram.goal.x = 0.045 if c <= 0.0 else 0.05 * stage
	elif pile.state == PileDriver.State.LUNGE or pile.state == PileDriver.State.SLAM:
		_ram.goal.x = 0.15
	elif _gift > 0.0:
		_ram.goal.x = 0.15 * _gift
	elif _wind > 0.0:
		_ram.goal.x = 0.05 * _count
	elif pile.state == PileDriver.State.BACK and _hard > 0.05:
		var k := clampf(_t / _back, 0.0, 1.0)
		_ram.goal.x = 0.13 * smoothstep(0.22, 0.40, k) * (1.0 - smoothstep(0.62, 0.70, k))
	elif _pump < 0.75:
		_ram.goal.x = 0.12 * smoothstep(0.0, 0.32, _pump) * (1.0 - smoothstep(0.50, 0.53, _pump))
	else:
		_ram.goal.x = 0.0
	_ram.step(dt)
	# The hammer hits the spike home: during the blow it sits at the front of its rods.
	var back := clampf(_ram.x.x, -0.02, 0.19) * (1.0 - ahead) - 0.045 * ahead
	ram.position = Vector3(0, ABOVE, back)
	var gone := _empty > 0.0
	spike.visible = not gone or _out > 0.05
	inner.visible = _out > STROKE + 0.02 and spike.visible
	var first := minf(_out, STROKE)
	var load_in := clampf(1.0 - (_empty + 0.10) / 0.10, 0.0, 1.0) if _empty > -0.10 else 1.0
	spike.position = Vector3(0, ABOVE, -first + clampf(back, 0.0, 0.2) * 0.55 + (1.0 - load_in) * 0.22)
	if inner.visible:
		# Its foot stays in the first length, its tip is where the blow lands.
		var long := maxf((_out - 0.435) / TIP, 0.3)
		inner.transform = Transform3D(Basis.from_scale(Vector3(0.78, 0.78, long)), Vector3(0, ABOVE, -TIP - _out + TIP * long))
	c = maxf(c, _gift)
	_needle.goal.x = c + (0.12 * sin(a._clock * 47.0) * c * c)
	_needle.step(dt)
	needle.transform = Transform3D(ExoParts.place(&"dial_needle").basis * Basis(Vector3.UP, 2.1 - 4.2 * clampf(_needle.x.x, -0.08, 1.12)), ExoParts.place(&"dial_needle").origin)
	_heat = move_toward(_heat, 0.0, dt * 1.5)
	for i in 3:
		var on := 1.0 if stage > i or _gift > 0.0 else 0.0
		if pile.state == PileDriver.State.LUNGE or pile.state == PileDriver.State.SLAM:
			on = 1.0
		_lit[i] = maxf(on, move_toward(_lit[i], 0.0, dt * (5.0 - i)))
		var flick := 1.0
		if stage == 3 or _gift > 0.0:
			flick = 0.72 + 0.28 * sin(a._clock * 38.0)
		gauges[i].emission_energy_multiplier = 0.08 + (2.1 + 5.0 * _click) * float(_lit[i]) * flick
		gauges[i].emission = ExoParts.GLOW.lerp(Color(1.0, 0.72, 0.36), 0.6 if stage == 3 or _gift > 0.0 else 0.0)


## Tries its hammer, for want of anything to do.
func pump() -> void:
	_pump = 0.0


## The tip of the pile, in the arms' space.
func tip() -> Transform3D:
	var t := arm.fore.transform
	return Transform3D(t.basis, t * Vector3(0, ABOVE, -TIP - _out))
