class_name RobotMotion
extends RefCounted
## Weight for every robot. The robot's own code says what it does; this lays on top how heavy it
## is while it does it: the body leans when it starts and stops and dips when it lands, what hangs
## on it swings after it, a struck part gives way, a stunned robot sags, one on the grapple hangs
## like a rag.
##
## It only shifts the `goal` of the parts and the look of the core, after `_pose`. The core's own
## place and speed are never touched, so nothing here changes the rules.
##
## Every robot has one: `robot.motion`. What a kind does differently is in
## `motion/kinds/<class name in snake_case>.gd`, which fills in `_setup`. A kind without a file of
## its own takes that of the class it extends (`vehicle.gd` for everything on tracks or wheels).

# ------------------------------------------------------------ numbers of its kind

## False: this robot does all of it by itself.
var on := true
## False: the body stays exactly where its own code puts it (somebody stands on it), only what
## hangs on it moves.
var moves_body := true
## Radians the body leans back for each m/s² it speeds up with. Below 0 it leans into it.
var lean := 0.007
## Metres the body stays behind for each m/s². A soft suspension is 0.004.
var slack := 0.0012
## How much it sways while it stands about.
var idle := 1.0
## How far blows throw it. 1 is a robot of 8 tonnes.
var gives := 1.0
## Hz and damping of the body on its legs.
var body_hz := 2.0
var body_damp := 0.34
## The farthest the body goes from where its own code puts it.
var body_most := 0.22        # metres, times the robot's size
var body_tilt := 0.20        # radians
## Falls over when it dies. False: it comes apart where it is.
var falls := true
## It stands on tracks or wheels: it does not fall over like a tree, it is thrown up by what bursts
## inside it and comes down on its belly.
var rolls := false
## Thrown out of step it stands open for a moment (docs/INTERFACES.md, "Openings"), and that has to be
## seen at a glance: its lights flare in beats, and what is bolted on it springs off the body and
## rattles, this far, metres times its size. It rears and reels with its limbs out; one that is stunned
## hangs its head instead. All of it snaps shut as the moment ends.
var springs := 0.13
## How far it reels meanwhile. 1 is a robot on two legs.
var reels := 1.0
## Killed in the air it goes round and round on what is left of its lift. False: nothing holds it up
## any more, it drops like a stone.
var spins := true

# ------------------------------------------------------------ how it is doing

var robot: Robot
var joints: Array[Joint] = []
## What the body is shifted by in this tick, in the robot's own axes. For legs that are worked
## out by the robot itself: the hip is at `core * body_now() * hip`.
var body := Transform3D.IDENTITY
var fall: RobotFall
## Where the legs carry the body to, in its own axes: metres and radians. `Gait` writes it.
var carry := Vector3.ZERO
var carry_turn := Vector3.ZERO
## How open it stands, 0..1.
var open := 0.0
## What the air does to its limbs when they hang loose, m/s² in its own axes.
var wind := Vector3.ZERO
## Works out the legs from where the body is, without taking a step. `Gait` sets it. While the
## robot falls it is called instead of `_pose`, so the feet stay down and the knees fold.
var legs := Callable()

const STANDS: Array[String] = ["leg", "thigh", "shin", "foot", "feet", "toe", "track", "wheel", "ankle", "knee", "hip"]
const LOOKS: Array[String] = ["head", "eye", "skull"]
const G := 9.8

var _by := {}                      # RobotPart -> Joint
var _look: Node3D                  # holds what the core is drawn with, and is shifted by `body`
var _pivot := Vector3.ZERO
var _k := Vector4.ZERO             # the body's spring
var _r := Vector3.ZERO             # the body: turned by, and how fast
var _rv := Vector3.ZERO
var _o := Vector3.ZERO             # moved by, and how fast
var _ov := Vector3.ZERO
var _was_v := Vector3.ZERO
var _was_w := Vector3.ZERO
var _acc := Vector3.ZERO           # m/s², in its own axes, smoothed: all of it,
var _own := Vector3.ZERO           # what it did by itself,
var _ext := Vector3.ZERO           # and what was done to it
var _spin := Vector3.ZERO
var _t := 0.0
var _n := 0
var _rag := 0.0                    # 0..1 limp
var _rag_on := false
var _sag := 0.0
var _sag_ask := 0.0
var _shake := 0.0
var _pull := Vector3.ZERO          # what drags it: which way, with how much
var _gaze := Vector3.INF
var _gaze_w := 0.0
var _gaze_ask := 0.0
var _near := true
var _close := true
var _rest := true                  # nothing has moved for a while
var _bobs: Array[Bob] = []
var _ajar := 0.0                   # how far its armour has sprung off, 1 is `springs`; on a spring
var _ajar_v := 0.0
var _round := 0.0                  # where it is in its reeling
var _wild := 0.0                   # how much it reels, 0..1: little when it is only stunned
var _glow_own := 1.0               # how its own code wants its lights,
var _glow_set := -1.0              # and what they were set to here
var _leak: RefCounted              # sparks and steam for as long as it stands open
var _struck_at := Vector3.ZERO     # the last blow it took, and which way it came out again
var _struck_out := Vector3.UP


## One part and the spring it hangs on.
class Joint extends RefCounted:
	var part: RobotPart
	var up: Joint                  # what holds it, null on the core
	## Stands on the ground, or its own code needs it exactly where it puts it.
	var still := false
	## How far a blow throws it, and how much it stays behind.
	var gives := 1.0
	var swings := 1.0
	## Radians it can turn before it hits its stop.
	var most := 0.42
	## Share of `look` it turns with: 1 the head.
	var gaze := 0.0
	## How far it hangs down when the power is gone, 0..1.
	var hangs := 1.0
	## A flap or a fork turns about this and nothing else, in the robot's axes. ZERO: every way.
	var hinge := Vector3.ZERO
	## Radians its kind wants it turned by, in the robot's axes: it gets there on its spring.
	var aims := Vector3.ZERO
	var hz := 3.0
	var damp := 0.32
	var arm := Vector3.ZERO        # from its joint to its middle, in its own space
	var far := 1.0                 # the length of that
	var r := Vector3.ZERO          # turned by, in the robot's axes, and how fast
	var rv := Vector3.ZERO
	var o := Vector3.ZERO
	var ov := Vector3.ZERO
	var d := Transform3D.IDENTITY  # how this tick changed it, for what it holds
	var k := Vector4.ZERO
	var soft := Vector4.ZERO

	func tune(stiff: float, damping: float) -> Joint:
		hz = stiff
		damp = damping
		k = RobotMotion.spring(hz, damp)
		soft = RobotMotion.spring(clampf(hz * 0.34, 0.6, 1.3), 0.17)
		return self


## What only hangs there: a lamp, a chain, a hose, a strap. Any mesh of a part named `swing_...`,
## with its origin where it hangs, hanging down from there.
class Bob extends RefCounted:
	var node: Node3D
	var part: RobotPart
	var body := false              # it hangs on the body, which is drawn a little beside the core
	var at := Transform3D.IDENTITY # on the part
	var far := 1.0                 # from where it hangs to where its weight is
	var end := Vector3.ZERO        # where its weight is, and was a tick ago
	var was := Vector3.ZERO
	var set := false


# ------------------------------------------------------------ making one

## The one for this robot: its kind's own, that of what its kind is made from, or the plain one.
static func of(r: Robot) -> RobotMotion:
	var m: RobotMotion
	var script := r.get_script() as Script
	while script and m == null:
		var called := String(script.get_global_name()).to_snake_case()
		var path := "res://motion/kinds/%s.gd" % called
		if called != "" and ResourceLoader.exists(path):
			m = (load(path) as GDScript).new()
		script = script.get_base_script()
	if m == null:
		m = RobotMotion.new()
	m._take(r)
	return m


func _take(r: Robot) -> void:
	robot = r
	var kg := maxf(r.mass_total, 50.0)
	gives = clampf(pow(8000.0 / kg, 0.3), 0.35, 1.9)
	body_hz = clampf(2.0 * pow(8000.0 / kg, 0.18), 1.0, 4.5)
	_t = randf() * 20.0
	for p in r.parts:
		if p == r.core:
			continue
		var j := Joint.new()
		j.part = p
		j.up = _by.get(p.holder)
		j.arm = p.center_of_mass
		j.far = maxf(j.arm.length(), 0.25)
		var id := String(p.id).to_lower()
		j.still = STANDS.any(func(w: String) -> bool: return w in id) or (j.up != null and j.up.still)
		j.gaze = 1.0 if LOOKS.any(func(w: String) -> bool: return w in id) and j.up == null else 0.0
		j.tune(clampf(3.6 / sqrt(maxf(j.far, 0.3)), 1.7, 5.0) * clampf(pow(8000.0 / kg, 0.1), 0.7, 1.4), 0.32)
		joints.append(j)
		_by[p] = j
	for p in r.parts:
		for n in p.find_children("swing_*", "VisualInstance3D", true, false):
			var h := Bob.new()
			h.node = n
			h.part = p
			h.body = p == r.core
			h.at = p.global_transform.affine_inverse() * (n as Node3D).global_transform
			h.far = maxf(-(n as VisualInstance3D).get_aabb().position.y * 0.65, 0.2)
			_bobs.append(h)
	_pivot = r.core.center_of_mass
	_setup()
	if moves_body:
		_take_look(r.core)
	_k = spring(body_hz, body_damp)
	_was_v = r.core.linear_velocity
	r.hurt_taken.connect(_on_hurt)
	r.stunned.connect(_on_stunned)
	r.tripped.connect(func(at: Vector3, dir: Vector3, power: float) -> void: flinch(at, dir, 0.6 + power))
	r.opened.connect(_on_opened)
	r.closed_up.connect(_on_closed)
	if r.react:
		r.react.heaved.connect(func(_what: StringName, at: Vector3, dir: Vector3, power: float) -> void: heave(at, dir, power))
		r.react.startled.connect(func(at: Vector3, power: float) -> void: flinch(at, (r.center() - at).normalized(), power * 0.35))


## What the core is drawn with goes on a node of its own, so the body can be shifted while the
## robot's own code goes on moving those pieces in the core's space.
func _take_look(core: RobotPart) -> void:
	_look = Node3D.new()
	_look.name = "Look"
	core.add_child(_look)
	for c in core.get_children():
		if c != _look and c is Node3D and not (c is CollisionObject3D or c is CollisionShape3D or c is Joint3D or c is AudioStreamPlayer3D):
			c.reparent(_look, false)


## To fill in by a kind: its numbers, and what each part is like (`joint(id)`).
func _setup() -> void:
	pass


## To fill in by a kind: every tick, before anything is shifted.
func _more(_dt: float) -> void:
	pass


## To fill in by a kind: every tick while it falls dead, when its parts have their goals. What its
## own code moved stands still now: rotors run down here, arms flail, wings fold.
func dying(_dt: float) -> void:
	pass


func joint(id: StringName) -> Joint:
	return _by.get(robot.part(id), Joint.new())


## Is that one of the parts it stands on?
func stands(p: RobotPart) -> bool:
	var j: Joint = _by.get(p)
	return j != null and j.still


## How a weight on a spring gets from one tick to the next, worked out once: its place from the
## place and the speed (x, y), its speed from the same two (z, w).
static func spring(hz: float, damp: float, dt := 1.0 / 60.0) -> Vector4:
	var w := TAU * hz
	var z := clampf(damp, 0.0, 0.999)
	var wd := w * sqrt(1.0 - z * z)
	var e := exp(-z * w * dt)
	var c := cos(wd * dt)
	var s := sin(wd * dt)
	return Vector4(e * (c + z * w / wd * s), e * s / wd, -e * w * w / wd * s, e * (c - z * w / wd * s))


# ------------------------------------------------------------ what can be asked of it

## A blow. `power` 1 is a good hit with the piledriver on a robot of 8 tonnes. The struck part gives
## most, what holds it less, everything else rattles.
func flinch(at: Vector3, dir: Vector3, power: float) -> void:
	if not on or power <= 0.0:
		return
	_wake()
	var b := robot.core.global_basis.orthonormalized()
	var way := dir.normalized() * b
	var hard := minf(power, 2.5) * gives
	var arm := (at - robot.core.global_transform * _pivot) * b
	_rv += arm.limit_length(1.5).cross(way) * 1.6 * hard + Vector3(way.z, 0.0, -way.x) * 1.7 * hard
	_ov += way * 2.0 * hard * minf(robot.size, 1.5)
	var j: Joint = _by.get(robot.part_near(at))
	var share := 1.0
	while j:
		if not j.still:
			var lever := ((at - j.part.global_position) * b).limit_length(1.5)
			var turn := lever.cross(way)
			if turn.length() < 0.3:
				turn = Vector3(way.z, way.x * 0.5, -way.x) * 0.5
			j.rv += turn * 14.0 * hard * j.gives * share
			j.ov += way * 2.6 * hard * j.gives * share
		share *= 0.5
		j = j.up
	for q in joints:
		if not q.still:
			q.rv += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.6 * hard * q.gives


## It throws its own weight somewhere: a heave at a cable, a shove.
func heave(at: Vector3, dir: Vector3, power: float) -> void:
	_wake()
	var b := robot.core.global_basis.orthonormalized()
	var way := dir.normalized() * b
	_ov += way * 3.0 * power * minf(robot.size, 1.6)
	_rv += Vector3(way.z, 0.0, -way.x) * 2.6 * power
	for q in joints:
		if not q.still:
			q.rv += q.arm.normalized().cross(-way) * 5.0 * power * q.swings
	if at.is_finite():
		look(at, 0.6)


## A part jumps: the recoil of a gun, the slap of a hand. Metres and radians it is thrown, world axes.
func kick(id: StringName, by: Vector3, turn := Vector3.ZERO) -> void:
	var j: Joint = _by.get(robot.part(id))
	var b := robot.core.global_basis.orthonormalized()
	_wake()
	if j == null:
		_ov += by * b * TAU * body_hz * 1.8
		_rv += turn * b * TAU * body_hz * 1.8
		return
	j.ov += by * b * TAU * j.hz * 1.7
	j.rv += turn * b * TAU * j.hz * 1.7


## The whole robot comes down on something, m/s. A step of a heavy one is 0.6.
func bump(speed: float, side := 0.0) -> void:
	_wake()
	_ov.y -= speed
	_rv += Vector3(-0.20 * speed, 0.0, -0.35 * side * speed)
	for q in joints:
		if not q.still:
			q.rv += q.arm.normalized().cross(Vector3.DOWN) * speed * 1.6 * q.swings


## Every tick for as long as it lasts: something drags it toward a place, it leans away and trembles.
func strain(toward: Vector3, power: float) -> void:
	_wake()
	var b := robot.core.global_basis.orthonormalized()
	_pull = ((toward - robot.center()) * b).normalized() * clampf(power, 0.0, 1.0)


## Every tick: it trembles, 0..1.
func shiver(power: float) -> void:
	_wake()
	_shake = maxf(_shake, clampf(power, 0.0, 1.0))


## Every tick: the power goes, 0..1. A stunned robot does this by itself.
func sag(amount: float) -> void:
	_wake()
	_sag_ask = maxf(_sag_ask, clampf(amount, 0.0, 1.0))


## Hangs like a rag until it is told otherwise. On the grapple it does so by itself.
func limp(yes: bool) -> void:
	_wake()
	_rag_on = yes


## Every tick: the head turns to a place.
func look(at: Vector3, weight := 1.0) -> void:
	_wake()
	_gaze = at
	_gaze_ask = maxf(_gaze_ask, clampf(weight, 0.0, 1.0))


## It has died: it falls over, or out of the sky. False: this kind just comes apart.
func go_down(hit: Hit) -> bool:
	if not on or not falls or fall != null or not is_instance_valid(robot.core):
		return false
	fall = RobotFall.start(robot, hit)
	return true


## A dead robot calls this every tick. True while it is still falling.
func falling(dt: float) -> bool:
	return fall != null and fall.tick(dt)


# ------------------------------------------------------------ every tick

## Called by the robot between `_pose` and the servos.
func apply(dt: float) -> void:
	if not on:
		return
	_t += dt
	_n += 1
	var core := robot.core
	var b := core.global_basis.orthonormalized()
	if _n % 20 == 0:
		_look_round()
	_measure(core, b, dt)
	_more(dt)
	var limp_now := _rag_on or robot.is_hauled or robot.flung
	_rag = move_toward(_rag, 1.0 if limp_now else 0.0, dt * (5.0 if limp_now else 1.6))
	_sag_ask = maxf(_sag_ask, clampf(robot.stun_left * 4.0, 0.0, 1.0))
	_sag = move_toward(_sag, _sag_ask, dt * (6.0 if _sag_ask > _sag else 3.0))
	_gaze_w = move_toward(_gaze_w, _gaze_ask, dt * 5.0)
	_stand_open(dt)
	_body(b, dt)
	_parts(core, b, dt)
	dangle(dt)
	_sag_ask = 0.0
	_gaze_ask = 0.0
	_pull = _pull.move_toward(Vector3.ZERO, dt * 9.0)
	_shake = maxf(_shake - dt * 6.0, 0.0)


func _wake() -> void:
	_rest = false


## Far away or behind the player only the body moves.
func _look_round() -> void:
	var cam := robot.get_viewport().get_camera_3d() if robot.is_inside_tree() else null
	var far := cam.global_position.distance_to(robot.global_position) if cam else 0.0
	_near = far < 90.0
	_close = far < 45.0 + robot.size * 6.0


func _measure(core: RobotPart, b: Basis, dt: float) -> void:
	var seen := core._seen_v
	var own := (core.linear_velocity - seen) / dt
	var ext := (seen - _was_v) / dt
	var w := (core.angular_velocity - _was_w) / dt
	_was_v = core.linear_velocity
	_was_w = core.angular_velocity
	_own = _own.lerp((own * b).limit_length(40.0), 0.35)
	_ext = _ext.lerp((ext * b).limit_length(70.0), 0.35)
	_acc = _own + _ext
	_spin = _spin.lerp((w * b).limit_length(40.0), 0.35)
	if _acc.length_squared() > 1.0 or _spin.length_squared() > 1.0:
		_rest = false


## Out of step. It gathers itself in the last quarter of a second, so the armour is shut when the
## moment is over: whoever comes too late sees it close.
func _stand_open(dt: float) -> void:
	var to := 0.0
	if robot.is_open() and _rag < 0.5:
		to = smoothstep(0.0, 0.25, robot.open_left) if robot.open_left > 0.0 else 1.0
	open = move_toward(open, to, dt * 10.0)
	_wild = open * (0.25 if robot.open_why in [&"stun", &"down"] else 1.0)
	_flare(dt)
	if _leak and not robot.is_open():
		_leak.call(&"stop")
		_leak = null
	if open <= 0.0 and absf(_ajar) < 0.004 and absf(_ajar_v) < 0.05:
		_ajar = 0.0
		return
	_rest = false
	const K := TAU * 5.0
	_ajar_v += ((open - _ajar) * K * K - _ajar_v * 2.0 * 0.32 * K) * dt
	_ajar = clampf(_ajar + _ajar_v * dt, 0.0, 2.2)
	if _ajar <= 0.0:
		_ajar_v = maxf(_ajar_v, 0.0)


## Everything on it that glows flares up in beats: its own lights, never a wash over the whole of it.
func _flare(dt: float) -> void:
	if robot.glow != _glow_set:
		_glow_own = robot.glow             # its own code has said how its lights are
	if open <= 0.0:
		if robot.glow == _glow_set and _glow_set != _glow_own:
			robot.glow = _glow_own
		_glow_set = -1.0
		return
	_round += dt * lerpf(4.0, 6.5, open)
	var beat := pow(0.5 + 0.5 * sin(_round * 2.6), 3.0)
	_glow_set = maxf(_glow_own, open * (2.0 + 5.0 * beat))
	robot.glow = _glow_set


func _body(b: Basis, dt: float) -> void:
	if not moves_body:
		return
	var size := minf(robot.size, 2.0)
	var up := 1.0 - _rag
	# It stays behind what it does itself, and goes with what is done to it: its feet stand.
	var r := (Vector3(-_own.z, 0.0, _own.x) * lean - Vector3(-_ext.z, 0.0, _ext.x) * 0.006) * up
	var o := -_own * slack
	if up > 0.0:
		r += carry_turn * up
		o += carry * up
	if idle > 0.0 and _sag < 1.0:
		# The engine breathes: never quite still, never the same twice.
		var calm := idle * up * (1.0 - _sag) * (1.0 - open)
		r += Vector3(sin(_t * 1.1), 0.0, sin(_t * 0.73 + 1.7)) * 0.007 * calm
		o.y += sin(_t * 1.35) * 0.011 * calm * size
	if _sag > 0.0:
		var low := _sag * up * (1.0 - _wild)
		r += Vector3(-0.075 + sin(_t * 3.1) * 0.02, 0.0, sin(_t * 2.3) * 0.045) * low
		o.y -= 0.12 * size * low
	if _wild > 0.0:
		# Back on its heels, chest up, and round and round.
		var w := _wild * reels * up
		r += Vector3(0.13 + sin(_round) * 0.07, cos(_round * 0.5) * 0.06, cos(_round) * 0.11) * w
		o += Vector3(cos(_round) * 0.07, 0.02, 0.09 + sin(_round) * 0.05) * size * w
	if _pull != Vector3.ZERO:
		var p := _pull.length()
		r += Vector3(-_pull.z, 0.0, _pull.x) * 0.12
		o -= Vector3(_pull.x, absf(_pull.y) * 0.5 + 0.25 * p, _pull.z) * 0.10 * size
		_shake = maxf(_shake, p * 0.5)
	var dr := _r - r
	var d0 := _o - o
	_r = r + dr * _k.x + _rv * _k.y
	_rv = dr * _k.z + _rv * _k.w
	_o = o + d0 * _k.x + _ov * _k.y
	_ov = d0 * _k.z + _ov * _k.w
	var most := body_most * size
	if _o.length_squared() > most * most:
		_o = _o.limit_length(most)
		_ov *= 0.6
	var tilt := body_tilt * (1.0 + 0.5 * open)
	if _r.length_squared() > tilt * tilt:
		_r = _r.limit_length(tilt)
		_rv *= 0.6
	var turn := _r
	if _shake > 0.01:
		turn += Vector3(sin(_t * 57.0), 0.0, sin(_t * 49.0 + 1.0)) * 0.006 * _shake
	var rot := _turned(turn)
	body = Transform3D(rot, _pivot - rot * _pivot + _o)
	if is_instance_valid(_look):
		_look.transform = body


func _parts(core: RobotPart, b: Basis, dt: float) -> void:
	var here := core.goal
	var all := here * body * here.affine_inverse()
	var mid := here * _pivot
	# What everything on it feels: gravity, and that it stays behind.
	var felt := Vector3.DOWN * G * b - _acc + wind
	var gone := maxf(_rag, _sag * 0.42)
	var gaze_at := (_gaze - mid) * b if _gaze.is_finite() and _gaze_w > 0.0 else Vector3.ZERO
	for i in range(joints.size() - 1, -1, -1):
		if not is_instance_valid(joints[i].part) or joints[i].part.loose:
			_by.erase(joints[i].part)
			joints.remove_at(i)
	for j in joints:
		var p := j.part
		if p.hold != RobotPart.Hold.SERVO or (j.still and _rag <= 0.0):
			j.d = Transform3D.IDENTITY
			continue
		var posed := p.goal
		var g := (j.up.d if j.up else all) * posed
		if j.still:
			# Its legs let go of the ground: from where they stood to hanging on the body.
			var loose := j.up.part.goal * p.rest if j.up else here * body * p.rest
			g = g.interpolate_with(loose, smoothstep(0.0, 0.7, _rag))
		if _near:
			_swing(j, g, b, mid, felt, gone, gaze_at, dt)
			var turn := j.r
			if _shake > 0.01:
				turn += Vector3(sin(_t * 61.0 + j.far * 9.0), sin(_t * 47.0), sin(_t * 53.0 + j.far * 5.0)) * 0.018 * _shake
			if turn.length_squared() > 1e-7:
				g.basis = _turned(b * turn) * g.basis
			g.origin += b * j.o
			if _ajar > 0.0 and j.up == null and not j.still:
				# Off the body, and it rattles there.
				var off := (g * j.arm - mid).normalized()
				g.origin += off * springs * minf(robot.size, 2.5) * _ajar * (1.0 + 0.22 * sin(_t * 47.0 + j.far * 17.0))
		p.goal = g
		j.d = g * posed.affine_inverse()


## The loose bits swing. `apply` does this; a robot that is dead and still moves its parts by its
## own code calls it itself.
func dangle(dt: float) -> void:
	if not _close:
		return
	for h in _bobs:
		if not is_instance_valid(h.part) or h.part.loose or not is_instance_valid(h.node):
			continue
		var hangs := h.part.goal * body if h.body else h.part.goal
		var hook := hangs * h.at
		var from := hook.origin
		var down := -hook.basis.y.normalized()
		if not h.set or h.end.distance_squared_to(from) > 25.0 * h.far * h.far + 4.0:
			h.set = true
			h.end = from + down * h.far
			h.was = h.end
		var v := (h.end - h.was) * (1.0 - 1.5 * dt)
		h.was = h.end
		var way := (h.end + v + Vector3.DOWN * G * dt * dt - from).normalized()
		# It hangs under something: it goes no farther up than that.
		var angle := down.angle_to(way)
		if angle > 1.25:
			way = down.slerp(way, 1.25 / angle)
			h.was = from + way * h.far
		h.end = from + way * h.far
		var to := hangs.basis.orthonormalized().inverse()
		h.node.basis = Basis(Quaternion(to * down, to * way)) * h.at.basis


## One part on its spring, in the robot's own axes.
func _swing(j: Joint, g: Transform3D, b: Basis, mid: Vector3, felt: Vector3, gone: float, gaze_at: Vector3, dt: float) -> void:
	var arm := (g.basis * j.arm) * b
	var to := j.aims * (1.0 - gone)
	if _wild > 0.0 and j.hangs > 0.0:
		# Its limbs fly out from the body, and hang in the air.
		var side := g.origin - robot.core.goal * _pivot
		var away := arm.cross((side * b).normalized())
		if away.length_squared() > 1e-4:
			to += away.normalized() * (0.34 + 0.12 * sin(_round + j.far * 3.0)) * _wild
	var drag := -(_acc + _spin.cross((g.origin - mid) * b)).limit_length(60.0)
	j.rv += arm.cross(drag) * (0.75 * j.swings / maxf(j.far * j.far, 0.2) * dt)
	if gone > 0.01 and j.hangs > 0.0:
		var axis := arm.cross(felt)
		var len := axis.length()
		if len > 0.001:
			to += axis / len * minf(arm.angle_to(felt), 1.5) * gone * j.hangs
	if j.gaze > 0.0 and _gaze_w > 0.0 and gone < 0.5:
		var now := -g.basis.z * b
		var want := gaze_at - (g.origin - mid) * b
		var ax := now.cross(want)
		if ax.length_squared() > 1e-6:
			to += ax.normalized() * minf(now.angle_to(want), 0.9) * _gaze_w * j.gaze
	var most := lerpf(j.most, 1.5, gone)
	to = to.limit_length(most)
	var k := j.k if _rag < 0.5 else j.soft
	var d := j.r - to
	j.r = to + d * k.x + j.rv * k.y
	j.rv = d * k.z + j.rv * k.w
	if j.hinge != Vector3.ZERO:
		j.r = j.hinge * j.r.dot(j.hinge)
		j.rv = j.hinge * j.rv.dot(j.hinge)
	if j.r.length_squared() > most * most:
		j.r = j.r.limit_length(most)      # against its stop: it bounces a little
		j.rv *= -0.25
	if j.ov != Vector3.ZERO or j.o != Vector3.ZERO:
		var was := j.o
		j.o = was * j.k.x + j.ov * j.k.y
		j.ov = was * j.k.z + j.ov * j.k.w
		if j.o.length_squared() > 0.09:
			j.o = j.o.limit_length(0.3)
			j.ov *= 0.5
		if j.o.length_squared() < 1e-8 and j.ov.length_squared() < 1e-6:
			j.o = Vector3.ZERO
			j.ov = Vector3.ZERO


static func _turned(by: Vector3) -> Basis:
	var a := by.length()
	return Basis(by / a, a) if a > 0.0001 else Basis.IDENTITY


# ------------------------------------------------------------ what happens to it

func _on_hurt(h: Hit) -> void:
	var way := h.dir if h.dir != Vector3.ZERO else (robot.center() - h.at).normalized()
	_struck_at = h.at
	_struck_out = -way
	flinch(h.at, way, clampf(maxf(h.amount / 100.0, h.push / 12000.0), 0.12, 2.2))


func _on_stunned(_seconds: float) -> void:
	_wake()
	for j in joints:
		if not j.still:
			j.rv += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.0


## Thrown out of step: up it goes, everything flies out, the armour springs off.
func _on_opened(_why: StringName, _seconds: float) -> void:
	_wake()
	_round = 0.0
	_ajar_v += 26.0
	Fx.play(&"robot_open", robot.center(), clampf(robot.size, 0.5, 3.0), Vector3.UP)
	if _leak == null:
		_leak = Fx.loop(&"robot_open", robot.core, robot.core.center_of_mass)
	if robot.open_why in [&"stun", &"down"]:
		return
	_rv.x += 2.6 * reels * minf(gives, 1.3)
	_ov += Vector3(0.0, 0.9, 1.3) * minf(robot.size, 1.6) * reels
	for j in joints:
		if not j.still:
			j.rv += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.4


## Shut again: with a clap, or by a blow that went right through it.
func _on_closed(used: bool) -> void:
	_wake()
	if used:
		Fx.play(&"robot_open_hit", _struck_at, clampf(robot.size, 0.7, 2.0), _struck_out)
		_ajar_v += 40.0
		_rv.x += 4.5 * minf(gives, 1.3)
		_ov += Vector3(0.0, 0.5, 3.0) * minf(robot.size, 1.6)
	else:
		_ov.y -= 0.8 * minf(robot.size, 1.6)
		Fx.play(&"robot_blocked", robot.center(), 0.5, Vector3.UP)
