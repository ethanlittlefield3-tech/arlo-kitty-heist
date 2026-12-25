class_name SfxSuit
extends Node
## What the body of the suit sounds like while it lives: the wind over the hull, the joints that turn it, the
## scrape along a wall or the ground, the hum of being alive and the double pulse when the hull is nearly gone.
## It only looks at the exo; nobody has to call anything.

const WIND_FROM := 8.0            ## m/s: below this there is no wind
const WIND_FULL := 42.0
const LOW := 0.32                 ## part of the hull left when the pulse begins

var _loops := {}
var _exo: Node3D
var _look := Vector3.FORWARD
var _turn := 0.0
var _speed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(dt: float) -> void:
	var e := Game.exo
	if e != _exo:
		for l: Object in _loops.values():
			l.call(&"stop")
		_loops.clear()
		if is_instance_valid(_exo) and _exo.has_signal(&"stepped") and _exo.is_connected(&"stepped", _leg):
			_exo.disconnect(&"stepped", _leg)
		_exo = e
		if is_instance_valid(e) and e.has_signal(&"stepped"):
			e.connect(&"stepped", _leg)
	if not is_instance_valid(e) or not e.is_inside_tree() or dt <= 0.0:
		return
	if _loops.is_empty():
		for id: StringName in [&"wind", &"servo", &"suit_idle", &"slide", &"hull_low"]:
			if Sfx.knows(id):
				_loops[id] = Sfx.loop(id)
				_loops[id].level = 0.0
	var v: Variant = e.get(&"velocity")
	var velocity: Vector3 = v if v is Vector3 else Vector3.ZERO
	var before := _speed
	_speed = lerpf(_speed, velocity.length(), 1.0 - exp(-dt / 0.08))
	_level(&"wind", pow(clampf((_speed - WIND_FROM) / (WIND_FULL - WIND_FROM), 0.0, 1.0), 0.75))

	# The joints: how fast the view turns, and how hard the body is pushed about.
	var cam := get_viewport().get_camera_3d()
	if cam:
		var f := -cam.global_basis.z
		_turn = lerpf(_turn, f.angle_to(_look) / dt, 1.0 - exp(-dt / 0.05))
		_look = f
	var push := absf(_speed - before) / dt
	_level(&"servo", clampf(_turn / 5.5, 0.0, 1.0) * 0.8 + clampf(push / 90.0, 0.0, 0.35))
	_level(&"suit_idle", 1.0 if e.get(&"alive") != false else 0.0)

	var drags: bool = e.get(&"scrape") == true or e.has_method(&"skidding") and e.call(&"skidding") == true
	_level(&"slide", clampf(_speed / 18.0, 0.0, 1.0) if drags and _speed > 2.0 else 0.0)
	var hull: Variant = e.get(&"hull")
	var left := clampf(float(hull) / 100.0, 0.0, 1.0) if hull != null else 1.0
	_level(&"hull_low", clampf((LOW - left) / LOW * 0.6 + 0.4, 0.0, 1.0) if left < LOW and left > 0.0 else 0.0)


func _level(id: StringName, to: float) -> void:
	if _loops.has(id):
		_loops[id].level = to


func _leg(_foot: int, speed: float, _at: Vector3) -> void:
	Sfx.cue(&"leg", null, clampf(speed / 9.5, 0.4, 1.2))
