class_name SfxSuit
extends Node
## What the exo does not call itself (exo/suit_sounds.gd has the wind, the joints and the low hull): its hull dragged
## along a wall, and something heavy that leaves the hook. It only looks; nobody has to call anything.

const SCRAPE_FROM := 2.0          ## m/s
const SCRAPE_FULL := 18.0

var _exo: Node3D
var _drag: Object
var _belt: Node
var _look_for_belt := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(dt: float) -> void:
	var e := Game.exo
	if e != _exo and _drag:
		_drag.call(&"stop")
		_drag = null
	_exo = e
	if not is_instance_valid(e) or not e.is_inside_tree():
		return
	_look_for_belt -= dt
	if not is_instance_valid(_belt) and _look_for_belt <= 0.0:
		_look_for_belt = 0.5
		_belt = get_tree().get_first_node_in_group(&"gadget_belt")
		if _belt and _belt.has_signal(&"threw"):
			_belt.connect(&"threw", _thrown)
	var v: Variant = e.get(&"velocity")
	var speed := (v as Vector3).length() if v is Vector3 else 0.0
	var drags: bool = e.get(&"scrape") == true and speed > SCRAPE_FROM
	if drags and _drag == null:
		_drag = Sfx.loop(&"slide")
	if _drag:
		if drags:
			_drag.set(&"level", clampf(speed / SCRAPE_FULL, 0.0, 1.0))
		else:
			_drag.call(&"stop")
			_drag = null


## Something heavy leaves the hook.
func _thrown(body: Node3D, speed: float) -> void:
	var kg := (body as RigidBody3D).mass if body is RigidBody3D else 400.0
	Sfx.cue(&"haul_throw", null, clampf(sqrt(kg / 600.0) * speed / 24.0, 0.3, 3.0))
