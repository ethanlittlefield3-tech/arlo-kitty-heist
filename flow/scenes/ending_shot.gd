class_name EndingShot
extends SceneShot
## The ending. In the helmet: the eye goes up from the wreck to the sky, and the force field that
## has held the block shut goes out from the top down. A blink, and the camera stands behind the
## suit and rises over the block and over everything that was broken. It never quite stops: the
## picture goes on behind the card with the numbers (LastLook).

const BLINK := 2.35            ## The lids are shut: from here on the camera is outside.
const OPEN_FROM := 0.45
const OPEN_TO := 6.8
const END := 7.2
const LOST := 4.6              ## Without the field, only the look from outside.

var won := true

var _exo: Node3D
var _cut := 0.0                ## the lost one begins here
var _field: Node
var _yaw := 0.0
var _up := 0.52
var _out: LastLook

func _init(yes: bool) -> void:
	won = yes
	_cut = 0.0 if won else BLINK
	length = END if won else LOST
	hold = 0.6

func name() -> String:
	return "ending"

func begin() -> void:
	_exo = scenes.exo()
	scenes.control(false)
	scenes.display(false)
	_yaw = _exo.eye.yaw
	if is_instance_valid(Game.city):
		_field = Game.city.get(&"field") as Node
	_out = LastLook.new()
	_out.scenes = scenes
	_out.look(_exo, scenes.wreck)
	if not won:
		return
	_up = _sky()
	# It shudders first, right over the wreck, then it tears.
	for i in 4:
		cue(0.12 + i * 0.22, func() -> void: _touch(i))
	cue(OPEN_FROM - 0.1, func() -> void:
		Sfx.play(&"field_off")
		Fx.shake(0.25))
	cue(BLINK - 0.14, func() -> void: Sfx.play(&"visor_shut"))

## How far the head has to go back to see the sky over the roofs that way.
func _sky() -> float:
	var eye := _exo.global_position + Vector3.UP * SceneSpot.EYE
	for up: float in [0.42, 0.54, 0.66, 0.8]:
		var way := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, up) * Vector3.FORWARD
		if Phys.ray(_exo, eye, eye + way * 160.0, Layers.WORLD).is_empty():
			return up
	return 0.9

func _touch(i: int) -> void:
	if _field and _field.has_method(&"touch"):
		var a := _yaw + i * 2.1
		var mid := _exo.global_position - Vector3(sin(_yaw), 0, cos(_yaw)) * 55.0
		_field.call(&"touch", Vector3(mid.x + sin(a) * 26.0, 96.0, mid.z + cos(a) * 26.0), 3.0)

## Slow while the roof of it burns off, then faster and faster down the walls.
static func opened(t: float) -> float:
	return 0.09 * part(t, OPEN_FROM, 1.9) + 0.91 * pow(part(t, 1.7, OPEN_TO), 1.35)

func frame(raw: float, dt: float) -> void:
	var t := raw + _cut
	var g := scenes.glass
	if won and _field and _field.has_method(&"open"):
		_field.call(&"open", opened(t))
	if t < BLINK:
		var k := 1.0 - exp(-dt * 2.6)
		_exo.eye.pitch = lerpf(_exo.eye.pitch, _up, k * ease_in_out(t, 0.15, 0.8))
	else:
		_go_out()
		_out.show_at(t - BLINK)
	g.put(&"lids", ease_in_out(t, BLINK - 0.13, BLINK) if t < BLINK else 1.0 - ease_in_out(t, BLINK + 0.05, BLINK + 0.42))
	g.put(&"bars", ease_in_out(raw, 0.0, 0.5) * (1.0 - ease_in_out(raw, length - 1.0, length)))

func _go_out() -> void:
	if _out.is_inside_tree():
		return
	scenes.add_child(_out)
	if won:
		_out.burn(_exo, scenes.wreck)
	_exo.eye.pitch = 0.0

func finish() -> void:
	if won and _field and _field.has_method(&"open"):
		_field.call(&"open", 1.0)
	_go_out()
	_out.go_on(length + _cut - BLINK)
