class_name HudHarm
extends HudPart
## What a blow does to the display: a red bow on the side it came from, and the rim of the picture
## flares. The helmet jumps, and a hard blow breaks its glass at that side.

const SHOW := 1.1
const RING := 236.0
const HARD := 0.32               ## a blow this big cracks the glass (1 is half the hull at once)

var _blows: Array[Dictionary] = []      # {from, t, amount}
var _flare := 0.0
var _side := Vector2.ZERO
var _hull := 1.0
var _edge := ColorRect.new()
var _mat := ShaderMaterial.new()
var _sent := -1.0
var _beat := 0.0

func _ready() -> void:
	_mat.shader = preload("res://ui/hud/edge.gdshader")
	_edge.material = _mat
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.visible = false
	_edge.show_behind_parent = true
	add_child(_edge)

func hurt(from: Vector3, amount: float) -> void:
	amount = clampf(amount, 0.05, 1.0)
	var full := amount
	for b in _blows:
		if b.t < 0.25 and (b.from as Vector3).distance_to(from) < 3.0:
			b.amount = minf(b.amount + amount * 0.5, 1.0)
			b.t = 0.0
			amount *= 0.4
			break
	if _blows.size() < 6:
		_blows.append({from = from, t = 0.0, amount = amount})
	_flare = minf(_flare + 0.35 + amount * 0.65, 1.0)
	var way := way_of(from)
	_side = Vector2.from_angle(way)
	hud.helmet.jolt(-_side * (260.0 + 620.0 * amount), -_side.x * 0.5 * amount)
	if full >= HARD:                 # also right behind a light one from the same side
		hud.helmet.crack(way, full)

## The angle on the picture a place lies at: up is ahead, right is right, down is behind.
func way_of(from: Vector3) -> float:
	var cam: Camera3D = hud.camera
	if not is_instance_valid(cam):
		return -PI / 2.0
	var l := cam.global_transform.affine_inverse() * from
	var flat := Vector2(l.x, l.z)
	if flat.length() < 0.8:
		return -PI / 2.0 if l.y > 0.0 else PI / 2.0
	return flat.angle()

func tick(dt: float, s: Dictionary) -> void:
	_hull = clampf(float(s.get("hull", 1.0)), 0.0, 1.0)
	var busy := not _blows.is_empty()
	for b in _blows:
		b.t += dt
	_blows = _blows.filter(func(b: Dictionary) -> bool: return b.t < SHOW)
	_flare = maxf(_flare - dt * 1.5, 0.0)
	var low := smoothstep(0.34, 0.0, _hull) if _hull > 0.0 else 1.0
	var show_it := maxf(_flare * _flare * lerpf(0.35, 1.0, Look.flashes()), low * 0.55)
	hud.helmet.alarm = maxf(low * (0.55 + 0.45 * sin(_beat * TAU)), _flare * _flare)
	_beat = fmod(_beat + dt * 1.3, 1.0)
	_edge.visible = show_it > 0.01
	if _edge.visible and absf(show_it - _sent) > 0.004:
		_sent = show_it
		_mat.set_shader_parameter(&"amount", show_it)
		_mat.set_shader_parameter(&"side", _side * minf(_flare * 1.4, 1.0))
	if busy or not _blows.is_empty():
		queue_redraw()

func _draw() -> void:
	ink.clear()
	for b in _blows:
		var t: float = b.t / SHOW
		var a := (1.0 - t * t) * lerpf(0.7, 1.0, b.amount)
		var jump := maxf(0.0, 1.0 - b.t / 0.12)
		var way := way_of(b.from)
		ink.bow(mid(), RING - 34.0 * jump, lerpf(13.0, 34.0, b.amount) * (1.0 + jump * 0.7), way, lerpf(0.26, 0.50, b.amount), Color(Look.HURT, a), 2.5)
	ink.put(self)
