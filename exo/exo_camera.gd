class_name ExoCamera
extends Node3D
## The eye inside the helmet. The aim itself is never smoothed or delayed: the weight of the suit
## comes from springs laid on top of it (landings, footfalls, bursts, leaning into a swing), and
## they all shrink with the player's `shake` setting.

var exo: Exo
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0

var place := ExoSpring.new(2.6, 0.5)      ## metres, in the suit's own axes
var tilt := ExoSpring.new(3.1, 0.42)      ## radians: x nod, y turn, z roll
var lean := ExoSpring.new(1.7, 0.85)      ## slow lean from strafing, turning and swinging
var zoom := ExoSpring.new(3.4, 0.7)       ## x: degrees added to the view
var over := ExoSpring.new(5.0, 0.95)      ## what is left of a step up
var turn_rate := Vector2.ZERO             ## radians a second, smoothed: the arms lag behind it

var _bob := 0.0
var _bob_size := 0.0
var _idle := 0.0
var _last := Vector2.ZERO
var _speed_was := Vector3.ZERO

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
var _pad := 1.0
var _flip := false
var _feel := 1.0

func _read_settings() -> void:
	_wide = float(Settings.get_value(&"fov"))
	_sens = float(Settings.get_value(&"mouse_speed"))
	_pad = float(Settings.get_value(&"pad_speed"))
	_flip = bool(Settings.get_value(&"invert_y"))
	_feel = clampf(float(Settings.get_value(&"shake")), 0.0, 1.0)

## How much of all this the player wants: 0 holds the eye still, 1 is the whole weight.
func feel() -> float:
	return _feel

func reset() -> void:
	pitch = 0.0
	for s: ExoSpring in [place, tilt, lean, zoom, over]:
		s.rest()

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

# --- knocks -----------------------------------------------------------------

func push(at: Vector3, turn: Vector3) -> void:
	place.v += at
	tilt.v += turn

func land(speed: float) -> void:
	var k := clampf(speed / 16.0, 0.12, 2.2)
	place.v.y -= 2.6 * k
	tilt.v.x -= 1.5 * k
	tilt.v.z += (0.5 if randf() > 0.5 else -0.5) * k

func footfall(foot: int, run: float) -> void:
	var side := 1.0 if foot == 1 else -1.0
	place.v += Vector3(side * 0.10, -0.52, 0.0) * run
	tilt.v += Vector3(-0.17, 0.0, -side * 0.20) * run

func burst(local: Vector3) -> void:
	zoom.v.x += 95.0 * maxf(0.25, -local.z)
	place.v += -local * 2.1
	tilt.v += Vector3(-local.z * -1.1 + local.y * -1.4, 0.0, -local.x * 2.2)

func step_over(gone: Vector3) -> void:
	over.x -= gone

func mantle(height: float) -> void:
	place.v += Vector3(0.0, -0.8, 0.3)
	tilt.v += Vector3(-1.1 * clampf(height / 2.0, 0.3, 1.2), 0.0, 0.8)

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
		var stick := Vector2(Input.get_axis(&"look_left", &"look_right"), Input.get_axis(&"look_down", &"look_up"))
		var size := stick.length()
		if size > 0.01:
			stick = stick / size * pow(minf(size, 1.0), 1.7)      # fine near the middle, fast at the rim
			yaw = wrapf(yaw - stick.x * 3.6 * _pad * dt, -PI, PI)
			pitch = clampf(pitch + stick.y * 2.5 * _pad * dt * (-1.0 if _flip else 1.0), -1.5, 1.5)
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
	place.goal = Vector3(0.0, -0.22 if exo.skidding() else 0.0, 0.0)

	zoom.goal.x = clampf((v.length() - 14.0) / 22.0, 0.0, 1.0) * 9.0
	place.step(dt)
	tilt.step(dt)
	lean.step(dt)
	zoom.step(dt)
	over.goal = Vector3.ZERO
	over.step(dt)
	place.x = place.x.limit_length(0.55)

	var k := Engine.get_physics_interpolation_fraction()
	var feet := exo.feet_was.lerp(exo.feet_now, k)
	var aim := basis_now()
	var turn := (tilt.x + nod + breath) * _feel
	var b := aim * Basis.from_euler(Vector3(turn.x, turn.y, turn.z + lean.x.z * _feel + 0.0))
	var at := feet + Vector3.UP * exo.tune.eye + over.x
	at += Basis(Vector3.UP, yaw) * ((place.x + sway) * _feel)
	cam.global_transform = Transform3D(b, at) * _scaled(Fx.shake_transform())
	_keep_out_of_walls(feet)
	cam.fov = _tall(_wide + zoom.x.x * lerpf(0.35, 1.0, _feel))

func _scaled(t: Transform3D) -> Transform3D:
	return t

## The springs may lean the head into a wall: pull it back to the suit.
func _keep_out_of_walls(feet: Vector3) -> void:
	var mid := feet + Vector3.UP * (exo.tune.height * 0.62)
	var at := cam.global_position
	var way := at - mid
	var r := exo.ray(mid, at + way.normalized() * 0.12)
	if not r.is_empty():
		cam.global_position = r.position - way.normalized() * 0.12

## The setting is the width of the view at 16:9; Godot's number is its height.
func _tall(wide: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(clampf(wide, 50.0, 140.0)) * 0.5) * 9.0 / 16.0))
