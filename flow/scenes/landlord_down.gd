class_name LandlordDown
extends SceneShot
## The Landlord's fall, seen by the one who did it. Time runs slow. Whoever is on it or under it is
## thrown clear in an arc, eyes on it, while its house drops on its own heart and the legs slide
## away. It lies in the street, the dust rolls over the visor. When the exo is too far away or
## behind a house, a camera in the street sees it instead.

enum From { STAY, LEAP, STREET }

const HEART_SLOW := 0.32       ## How time runs until the house has hit the heart,
const FALL_SLOW := 0.60        ## and from there until it lies.
const AFTER := 2.3             ## Seconds that are left once it lies.
const MOST := 7.0
const NEAR := 19.0             ## Closer to its middle than this nobody stays.
const FAR := 52.0

var boss: Node3D
var from := From.STAY
var seat := Vector3.INF

var _exo: Node3D
var _spot := Vector3.ZERO
var _mask := 0
var _harm := false
var _start := Vector3.ZERO
var _rise := 2.0
var _long := 1.2               ## seconds of the flight, in the world's own time
var _air := 0.0
var _flying := false
var _hit := -1.0               ## when the house hit the heart
var _lies := -1.0
var _flash: OmniLight3D
var _seen_at := Transform3D.IDENTITY

func _init(who: Node3D) -> void:
	boss = who
	length = MOST
	hold = 0.6
	in_play = true

func name() -> String:
	return "landlord_falls"

func begin() -> void:
	_exo = scenes.exo()
	_spot = Vector3(boss.core.global_position.x, 0, boss.core.global_position.z)
	scenes.wreck = _spot
	scenes.control(false)
	scenes.display(false)
	_harm = _exo.get(&"no_harm") == true
	_exo.set(&"no_harm", true)
	if boss.get(&"_falling") >= 0.0:
		boss.connect(&"down", _on_down, CONNECT_ONE_SHOT)
	else:
		_lies = 0.0
	_choose()
	if from == From.LEAP:
		_leap()
	elif from == From.STREET:
		_seen_at = _street(0.0)
		scenes.take_view(_seen_at, 62.0)
	Fx.play(&"building_groan", boss.core.global_position + Vector3.UP * 6.0, 3.0)
	Sfx.play(&"landlord_dies", boss.core.global_position)

## Where it is seen from.
func _choose() -> void:
	var at := _exo.global_position
	var off := Vector3(at.x - _spot.x, 0, at.z - _spot.z)
	var far := off.length()
	var out := off.normalized() if far > 0.6 else Vector3(sin(_exo.eye.yaw), 0, cos(_exo.eye.yaw))
	if _exo.get(&"alive") == false:
		out = -out
	elif far > NEAR and far < FAR and _exo.get(&"on_foot") and SceneSpot.sees(boss, at + Vector3.UP * SceneSpot.EYE, _spot):
		from = From.STAY
		return
	elif far < FAR:
		var lean: Vector2 = boss.get(&"_fall_lean")
		var house_goes: Vector3 = (boss.core.global_basis * Vector3(-signf(lean.y), 0, 0.5 * signf(lean.x))).normalized()
		_rise = 2.2 if at.y < 6.0 else 1.4
		seat = SceneSpot.find(boss, _spot, out, at, _rise, house_goes)
		if seat != Vector3.INF:
			from = From.LEAP
			return
	seat = SceneSpot.find(boss, _spot, out)
	from = From.STREET if seat != Vector3.INF else From.STAY

# ---------------------------------------------------------------- thrown clear

func _leap() -> void:
	if _exo.get(&"moves") != null and _exo.moves.call(&"busy"):
		_exo.moves.call(&"reset")
	if _exo.get(&"grapple") and _exo.grapple.call(&"holding"):
		_exo.grapple.call(&"let_go", &"moved")
	if _exo.has_method(&"cut_thrust"):
		_exo.call(&"cut_thrust")
	_exo.set(&"mantling", false)
	_start = _exo.global_position
	var drop := maxf(_start.y - seat.y, 0.0)
	_long = clampf(maxf(_start.distance_to(seat) / 19.0, sqrt(2.0 * drop / 22.0)), 1.0, 1.6)
	_mask = _exo.collision_mask
	_exo.collision_mask = 0
	_flying = true
	_exo.kick(Vector3.UP * 2.0)
	var way := (seat - _start).normalized()
	if _exo.has_signal(&"jumped"):
		_exo.emit_signal(&"jumped", &"leap")
	_exo.eye.push(Vector3(0, -1.2, 1.4), Vector3(-0.7, 0, 1.1))
	Fx.play(&"thrust_burst", _start + Vector3.UP * 1.2, 1.4, -way)
	Fx.shake(0.5)

## Runs before the exo's own step: the arc says how fast it has to be.
func tick(dt: float) -> void:
	if not _flying:
		return
	_air += dt
	var k := minf(_air / _long, 1.0)
	if k < 1.0:
		_exo.velocity = (SceneSpot.arc(_start, seat + Vector3.UP * 0.5, _rise, k) - _exo.global_position) / dt
		return
	_flying = false
	_exo.collision_mask = _mask
	var way := Vector3(seat.x - _start.x, 0, seat.z - _start.z).normalized()
	_exo.velocity = way * 7.0 + Vector3.DOWN * 13.0

# ---------------------------------------------------------------- the clock

func _on_down() -> void:
	_lies = scenes._t
	length = _lies + AFTER
	Fx.shake(1.0)
	if from != From.STREET:
		var side := 1.0 if _spot.x > _exo.global_position.x else -1.0
		_exo.eye.push(Vector3(0.2 * side, 1.3, 0.7), Vector3(0.5, 0.0, -0.9 * side))

func frame(t: float, dt: float) -> void:
	if not is_instance_valid(boss):
		length = t
		return
	if _hit < 0.0 and (boss.get(&"_crushed") or _lies >= 0.0):
		_hit = t
		_burst()
	var speed := HEART_SLOW
	if _lies >= 0.0:
		speed = lerpf(FALL_SLOW, 1.0, part(t, _lies, _lies + 0.3))
	elif _hit >= 0.0:
		speed = lerpf(HEART_SLOW, FALL_SLOW, ease_in_out(t, _hit + 0.15, _hit + 0.9))
	if speed < 0.99:
		Game.slowmo(speed, 0.1)
	var out := part(t, length - 0.28, length - 0.05)
	if from == From.STREET:
		scenes.cam.global_transform = _street(t) * Fx.shake_transform()
	else:
		_look(t, dt)
	if _flash:
		_flash.light_energy = 26.0 * fade_from(t, _hit, 0.22)
	var g := scenes.glass
	g.put(&"bars", ease_in_out(t, 0.0, 0.35) * (1.0 - ease_in_out(t, length - 0.6, length)))
	g.put(&"glare", 0.55 * fade_from(t, _hit, 0.12) if _hit >= 0.0 else 0.0)
	if from == From.STREET:
		g.put(&"cut", maxf(1.0 - part(t, 0.04, 0.2), out))
	var eye := seat if seat != Vector3.INF else _exo.global_position
	var comes := _lies + eye.distance_to(_spot) / 55.0
	var dust := 0.0
	if _lies >= 0.0 and t > comes:
		dust = 0.56 * part(t, comes, comes + 0.25) * (fade_from(t, comes + 0.3, 0.38) if t > comes + 0.3 else 1.0)
	g.put(&"dust", dust)

## The last light of the heart, thrown out between the deck and the house.
func _burst() -> void:
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.62, 0.96, 1.0)
	_flash.omni_range = 46.0
	_flash.omni_attenuation = 1.4
	_flash.shadow_enabled = false
	_flash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.home().add_child(_flash)
	_flash.global_position = boss.heart.global_position + Vector3.UP * 0.8
	Fx.shake(0.7)

## The head follows it down.
func _look(_t: float, dt: float) -> void:
	var tall: float = boss.core.global_position.y + 5.5 if _lies < 0.0 else 4.6
	var eye := _exo.global_position + Vector3.UP * SceneSpot.EYE
	var to := Vector3(boss.core.global_position.x, tall, boss.core.global_position.z) - eye
	var flat := Vector2(to.x, to.z).length()
	var k := 1.0 - exp(-dt * 6.5)
	if flat > 2.0:
		_exo.eye.yaw = lerp_angle(_exo.eye.yaw, atan2(-to.x, -to.z), k)
	_exo.eye.pitch = lerpf(_exo.eye.pitch, clampf(atan2(to.y, flat), -0.9, 0.75), k)

func _street(t: float) -> Transform3D:
	var tall: float = boss.core.global_position.y + 6.0 if is_instance_valid(boss) and _lies < 0.0 else 5.0
	var eye := seat + Vector3(sin(t * 1.7) * 0.05, 1.65 + sin(t * 2.3) * 0.04, 0)
	return Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(_spot.x, tall, _spot.z), Vector3.UP)

func finish() -> void:
	if is_instance_valid(boss) and boss.is_connected(&"down", _on_down):
		boss.disconnect(&"down", _on_down)
	if _flash:
		_flash.queue_free()
	if from == From.LEAP:
		if _flying:
			_flying = false
			_exo.collision_mask = _mask
			_exo.velocity = Vector3.ZERO
			_exo.put(Transform3D(Basis.IDENTITY, seat + Vector3.UP * 0.05))
		var to := Vector3(_spot.x, 6.0, _spot.z) - (_exo.global_position + Vector3.UP * SceneSpot.EYE)
		if scenes.skipped:
			_exo.eye.yaw = atan2(-to.x, -to.z)
			_exo.eye.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.7)
	_exo.set(&"no_harm", _harm)
	scenes.give_back()
	scenes.display(true)
	scenes.control(true)
