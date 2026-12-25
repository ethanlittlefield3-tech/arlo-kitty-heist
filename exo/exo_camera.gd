class_name ExoCamera
extends Node3D
## The eye inside the helmet. The aim itself is never smoothed or delayed: the weight of the suit
## comes from springs laid on top of it (landings, footfalls, bursts, leaning into a swing), and
## they all shrink with the player's `shake` setting: at 0 the eye holds still.
##
## How far it goes, whatever happens at once: 6 degrees of roll, 9 of nod, half a metre.

var exo: Exo
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0

var place := ExoSpring.new(2.6, 0.5)      ## metres, in the suit's own axes
var tilt := ExoSpring.new(3.1, 0.42)      ## radians: x nod, y turn, z roll
var lean := ExoSpring.new(1.7, 0.85)      ## slow lean from strafing, turning and swinging
var zoom := ExoSpring.new(3.4, 0.7)       ## x: degrees added to the view
var over := ExoSpring.new(5.0, 0.95)      ## what is left of a step up
var legs := ExoSpring.new(2.6, 0.5)       ## y, metres: the knees give, fast down and slowly up
var down := ExoSpring.new(0.95, 0.72)     ## switched off: y metres, x nod, z roll
var turn_rate := Vector2.ZERO             ## radians a second, smoothed: the arms lag behind it

const NOD := 0.155
const TURN := 0.10
const ROLL := 0.105

var _bob := 0.0
var _bob_size := 0.0
var _idle := 0.0
var _last := Vector2.ZERO
var _speed_was := Vector3.ZERO
var _force := Vector3.ZERO                ## m/s² the pilot feels, smoothed
var _rattle := 0.0                        ## 0..1: thrusters, wind, steel along a wall
var _own := 9.0                           ## seconds since the player turned the view
var _to := Vector3.ZERO                   ## what somebody wants the eye to turn to
var _to_w := 0.0
var _to_t := 9.0

func _init() -> void:
	cam = Camera3D.new()
	cam.name = "Cam"
	cam.near = 0.04
	cam.far = 900.0
	cam.cull_mask = 0xFFFFF & ~(1 << 18)      # layer 19: the suit's own head and arms, kept for its shadow
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)

func _ready() -> void:
	cam.make_current()
	Settings.changed.connect(func(_n: StringName, _v: Variant) -> void: _read_settings())
	_read_settings()

var _wide := 95.0
var _sens := 1.0
var _flip := false
var _feel := 1.0

func _read_settings() -> void:
	_wide = float(Settings.get_value(&"fov"))
	_sens = float(Settings.get_value(&"mouse_speed"))
	_flip = bool(Settings.get_value(&"invert_y"))
	_feel = clampf(float(Settings.get_value(&"shake")), 0.0, 1.0)

## How much of all this the player wants: 0 holds the eye still, 1 is the whole weight.
func feel() -> float:
	return _feel

## Switched on again: the suit gets up from its knees.
func reset() -> void:
	pitch = 0.0
	for s: ExoSpring in [place, tilt, lean, zoom, over, legs, down]:
		s.rest()
	legs.x.y = -0.42
	tilt.x.x = -0.15
	_force = Vector3.ZERO
	_speed_was = Vector3.ZERO
	_to_t = 9.0

# --- where it looks ---------------------------------------------------------

func basis_now() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)

func forward() -> Vector3:
	return -basis_now().z

## The eye at this tick, without the springs: aiming goes from here.
func eye_now() -> Vector3:
	return exo.global_position + Vector3.UP * exo.tune.eye

func _unhandled_input(e: InputEvent) -> void:
	if exo.brain.is_valid() or not exo.input_on or not exo.alive:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var d: Vector2 = e.screen_relative * 0.0021 * _sens
		yaw = wrapf(yaw - d.x, -PI, PI)
		pitch = clampf(pitch + (d.y if _flip else -d.y), -1.5, 1.5)
		if d.length() > 0.002:
			_own = 0.0

## Turns the view softly toward a direction, for as long as it is called every frame or tick:
## 2 radians a second at most. The player's own hand always wins.
func steer(dir: Vector3, weight: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	_to = dir.normalized()
	_to_w = clampf(weight, 0.0, 1.0)
	_to_t = 0.0

func _steer(dt: float) -> void:
	_own += dt
	_to_t += dt
	if _to_t > 0.1 or _own < 0.35:
		return
	var off := Vector2(wrapf(atan2(-_to.x, -_to.z) - yaw, -PI, PI), asin(clampf(_to.y, -1.0, 1.0)) - pitch)
	var most := 2.0 * _to_w * smoothstep(0.35, 0.8, _own) * dt
	var by := (off * (1.0 - exp(-7.0 * dt))).limit_length(most)
	yaw = wrapf(yaw + by.x, -PI, PI)
	pitch = clampf(pitch + by.y, -1.5, 1.5)

# --- knocks -----------------------------------------------------------------

func push(at: Vector3, turn: Vector3) -> void:
	place.v += at
	tilt.v += turn

## The knees give: 14 cm for a drop from a first floor (16 m/s), up to 40 cm for a long fall.
func land(speed: float) -> void:
	var k := speed / 16.0
	legs.v.y -= minf(0.14 * pow(k, 1.35), 0.40) / 0.0335
	k = clampf(k, 0.1, 1.7)
	tilt.v.x -= 1.5 * k
	tilt.v.z += (0.6 if randf() > 0.5 else -0.6) * k

func footfall(foot: int, run: float) -> void:
	var side := 1.0 if foot == 1 else -1.0
	place.v += Vector3(side * 0.10, -0.52, 0.0) * run
	tilt.v += Vector3(-0.17, 0.0, -side * 0.20) * run

func burst(local: Vector3) -> void:
	zoom.v.x += 230.0 * maxf(0.3, -local.z)
	place.v += -local * 2.1
	tilt.v += Vector3(-local.z * -1.1 + local.y * -1.4, 0.0, -local.x * 2.2)

## The blow that goes right through: the view jumps in at it and the head goes after the arm.
func smash(power := 1.0) -> void:
	zoom.v.x -= 360.0 * power
	place.v += Vector3(-0.30, -0.50, -0.9) * power
	tilt.v += Vector3(-0.70, -0.15, 0.60) * power

func step_over(gone: Vector3) -> void:
	over.x -= gone

## Over an edge: the head goes down to the hands, one shoulder first.
func mantle(height: float) -> void:
	var k := clampf(height / 2.0, 0.35, 1.2)
	legs.v.y -= 2.6 * k
	place.v.z -= 0.9 * k
	tilt.v += Vector3(-2.3 * k, 0.0, 1.3 * k)

## A blow from outside throws the head the way it flies.
func knock(dir: Vector3, power: float) -> void:
	var l := basis_now().inverse() * dir
	place.v += l * 2.2 * power
	tilt.v += Vector3(l.z * 3.2 + absf(l.y), 0.0, -l.x * 3.4) * power

# --- every frame ------------------------------------------------------------

func _process(dt: float) -> void:
	if exo == null or dt <= 0.0:
		return
	if not exo.brain.is_valid() and exo.input_on and exo.alive:
		var by := Controls.look(exo, dt)
		yaw = wrapf(yaw - by.x, -PI, PI)
		pitch = clampf(pitch + by.y, -1.5, 1.5)
		if by.length() > 0.001:
			_own = 0.0
	if exo.alive:
		_steer(dt)
	var now := Vector2(yaw, pitch)
	var rate := Vector2(wrapf(now.x - _last.x, -PI, PI), now.y - _last.y) / dt
	_last = now
	turn_rate = turn_rate.lerp(rate.limit_length(14.0), 1.0 - exp(-22.0 * dt))

	var v := exo.velocity
	var right := Basis(Vector3.UP, yaw).x
	var side := v.dot(right)
	var flat := Vector2(v.x, v.z).length()

	# Lean: into a strafe, into a turn at speed, and with the cable in a swing.
	var roll := -clampf(side / exo.tune.run, -1.6, 1.6) * 0.018
	roll += clampf(turn_rate.x, -5.0, 5.0) * clampf(flat / 20.0, 0.0, 1.0) * 0.012
	if exo.grapple.holding():
		roll += exo.grapple.lean(right) * 0.16
	var nose := clampf(-v.y * 0.0012, -0.02, 0.03)
	if exo.grapple.hauling():
		# The weight on the cable drags the head after it.
		var to: Vector3 = exo.grapple.haul.get(&"swing_dir") * float(exo.grapple.haul.get(&"tension"))
		roll += to.dot(right) * 0.05
		nose -= maxf(0.0, to.dot(forward())) * 0.035
	if exo.scrape and not exo.wall.is_empty():
		roll += -exo.wall.normal.dot(right) * 0.10
	lean.goal = Vector3(nose, 0.0, roll)

	# The gait: a slow sway with the stride; the thump itself is a knock on the springs.
	var walking := exo.on_foot and not exo.skidding() and flat > 0.8
	_bob_size = lerpf(_bob_size, clampf(flat / exo.tune.run, 0.0, 1.0) if walking else 0.0, 1.0 - exp(-9.0 * dt))
	_bob = exo.stride() * PI
	_idle += dt
	var sway := Vector3(sin(_bob) * 0.030, absf(cos(_bob)) * -0.026, 0.0) * _bob_size
	var nod := Vector3(cos(_bob * 2.0) * 0.0030, sin(_bob) * 0.0035, sin(_bob) * -0.0060) * _bob_size
	var breath := Vector3(sin(_idle * 1.25) * 0.0011, sin(_idle * 0.8 + 1.0) * 0.0009, 0.0) * (1.0 - _bob_size)

	# The head is a weight on a neck: pushed back by a start, forward by a stop, down at the
	# bottom of a swing, and afloat in a fall.
	var felt := basis_now().inverse() * _force
	place.goal = felt * -0.0021 + Vector3(0.0, -0.22 if exo.skidding() else 0.0, 0.0)
	tilt.goal = Vector3(felt.z * -0.00055 - felt.y * 0.0004, 0.0, felt.x * 0.00045)

	# Speed opens the view, a pile being loaded closes it a little.
	zoom.goal.x = clampf((v.length() - 14.0) / 22.0, 0.0, 1.0) * 9.0
	if exo.pile.state == PileDriver.State.COCK:
		zoom.goal.x -= 1.5 * exo.pile.stage
	place.step(dt)
	tilt.step(dt)
	lean.step(dt)
	zoom.step(dt)
	over.goal = Vector3.ZERO
	over.step(dt)
	place.x = place.x.limit_length(0.5)
	# Fast down and slowly up again: that is what makes it heavy.
	legs.hz = lerpf(1.6, 0.9, clampf(legs.x.y / -0.4, 0.0, 1.0)) if legs.v.y > 0.0 else 2.6
	legs.damp = 0.82 if legs.v.y > 0.0 else 0.5
	legs.step(dt)
	# Switched off it goes down on its knees and hands, and the head hangs.
	down.goal = Vector3.ZERO if exo.alive else Vector3(-0.46 - pitch, -1.0, 0.10)
	down.step(dt)

	var loud := 0.0
	if exo.alive:
		if not exo.on_foot:
			loud = clampf((v.length() - 17.0) / 20.0, 0.0, 0.8)
		if exo.burning:
			loud = maxf(loud, 0.55)
		if exo.scrape:
			loud = maxf(loud, 0.5)
		loud = maxf(loud, clampf(exo.through / 0.35, 0.0, 1.0) * 1.6)
	_rattle = lerpf(_rattle, loud, 1.0 - exp(-14.0 * dt))
	var hum := Vector3(sin(_idle * 83.0), sin(_idle * 71.0 + 1.0), sin(_idle * 97.0 + 2.0)) * _rattle

	var k := Engine.get_physics_interpolation_fraction()
	var feet := exo.feet_was.lerp(exo.feet_now, k)
	var aim := basis_now()
	var turn := tilt.x + lean.x + nod + breath + hum * 0.0019 + Vector3(legs.x.y * 0.15, 0.0, 0.0)
	turn = Vector3(_soft(turn.x, NOD), _soft(turn.y, TURN), _soft(turn.z, ROLL)) * _feel
	var b := aim * Basis.from_euler(turn + Vector3(down.x.x, 0.0, down.x.z * _feel))
	var at := feet + Vector3.UP * (exo.tune.eye + down.x.y) + over.x
	at += Basis(Vector3.UP, yaw) * ((place.x + legs.x + sway + hum * 0.0022) * _feel)
	cam.global_transform = Transform3D(b, at) * Fx.shake_transform()
	_keep_out_of_walls(feet)
	cam.fov = _tall(_wide + zoom.x.x * lerpf(0.35, 1.0, _feel))

## What the legs and the cable do to the pilot, measured where it happens: in the tick.
func _physics_process(dt: float) -> void:
	if exo == null:
		return
	var a := ((exo.velocity - _speed_was) / dt).limit_length(55.0)
	_speed_was = exo.velocity
	if exo.on_foot and absf(a.y) > 1.0:
		a.y = 0.0                              # a landing has its own spring
	_force = _force.lerp(a, 1.0 - exp(-11.0 * dt))

## Goes on like `x` while it is small, and never past `most`.
static func _soft(x: float, most: float) -> float:
	return most * tanh(x / most)

## The springs may lean the head into a wall: it goes from where the eye would be without them as far
## as there is room. Only what stands still counts: a loose piece that flies past between the chest
## and the eye must not pull the view down.
func _keep_out_of_walls(feet: Vector3) -> void:
	var from := feet + Vector3.UP * exo.tune.eye
	var way := cam.global_position - from
	var far := way.length()
	if far < 0.02:
		return
	way /= far
	var r := exo.ray(from, from + way * (far + 0.12), Layers.WORLD)
	if not r.is_empty():
		cam.global_position = from + way * maxf(0.0, float(r.distance) - 0.12)

## The setting is the width of the view at 16:9; Godot's number is its height.
func _tall(wide: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(clampf(wide, 50.0, 140.0)) * 0.5) * 9.0 / 16.0))
