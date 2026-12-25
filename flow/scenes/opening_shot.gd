class_name OpeningShot
extends SceneShot
## The opening. The camera goes into the open back of the suit, the back shuts, it is dark. The
## shutters part and the city is there, the arms wake, four clamps let go and the suit drops on
## the roof. From the dark on it is the exo's own eye that sees, so nothing jumps at the end.
## Who has seen it once since the start of the game gets it from the dark on.

const IN := 2.5                ## the camera is in the helmet
const DARK := 3.35             ## the last plate is shut
const LIGHT := 4.6             ## the shutters begin to part
const ARMS := 5.7
const CLAMPS := 7.3
const DROP := 8.3
const END := 9.2

var short := false
var _cut := 0.0                ## the short one begins here
var _from := Transform3D.IDENTITY
var _fov := 40.0
var _inside := false
var _yaw := 0.0
var _press_pile := false
var _press_plate := false
var _exo: Node3D
var _cradle: SuitCradle

func _init(only_the_end := false) -> void:
	short = only_the_end
	_cut = DARK + 0.5 if short else 0.0
	length = END - _cut

func name() -> String:
	return "opening"

func begin() -> void:
	_exo = scenes.exo()
	_cradle = scenes._cradle()
	scenes.control(false)
	scenes.display(false)
	_cradle.hold(_exo)
	_yaw = _exo.eye.yaw if _exo.get(&"eye") else 0.0
	_from = TitlePicture.view(_cradle, 0.0)
	_fov = TitlePicture.FOV
	if scenes.cam.current:
		_from = scenes.cam.global_transform
		_fov = scenes.cam.fov
	_arms(false)
	Sfx.music(&"calm")
	_cues.clear()
	_at(0.0, func() -> void: Sfx.play(&"suit_open", _cradle.global_position))
	_at(DARK - 0.75, func() -> void: _thump(0.6))
	_at(DARK - 0.42, func() -> void: _thump(0.8))
	_at(DARK - 0.02, func() -> void:
		_thump(1.3)
		Sfx.play(&"suit_shut")
		Sfx.set(&"inside", 1.0))
	_at(DARK + 0.25, func() -> void: Sfx.play(&"pilot_breath"))
	_at(DARK + 0.5, func() -> void: Sfx.play(&"visor_boot"))
	_at(ARMS, func() -> void:
		Sfx.play(&"arm_wake")
		_pile(true))
	_at(ARMS + 0.62, func() -> void: _pile(false))
	_at(ARMS + 0.75, func() -> void: _plate(true))
	_at(ARMS + 1.2, func() -> void: _plate(false))
	for i in 4:
		_at(CLAMPS + i * 0.17, func() -> void: _clamp(i))
	_at(DROP, func() -> void:
		Sfx.play(&"suit_drop")
		_cradle.let_go())
	if short:
		_go_inside()
	else:
		_cradle.body.visible = true
		scenes.take_view(_from, _fov)
	scenes.glass.put(&"bars", 0.0)

## A cue of the whole scene; the short one drops what lies before its beginning.
func _at(t: float, what: Callable) -> void:
	if t >= _cut:
		cue(t - _cut, what)

func frame(raw: float, _dt: float) -> void:
	var t := raw + _cut
	var g := scenes.glass
	if t < DARK:
		_walk_in(t)
	elif not _inside:
		_go_inside()
	g.put(&"bars", ease_in_out(t, 0.0, 0.7) * (1.0 - ease_in_out(t, IN - 0.3, DARK - 0.4)))
	# Inside: the shutters are shut from the moment the head is in the helmet.
	var open := ease_in_out(t, LIGHT, LIGHT + 0.30) * 0.10 + ease_in_out(t, LIGHT + 0.42, LIGHT + 1.15) * 0.90
	g.put(&"lids", (1.0 - open) if t > IN - 0.35 else 0.0)
	g.put(&"dark", 0.0 if t > IN - 0.35 else ease_in_out(t, IN - 0.62, IN - 0.36))
	var seams := 1.0 - 0.4 * part(t, DARK - 0.75, DARK - 0.72) - 0.35 * part(t, DARK - 0.42, DARK - 0.39) - 0.25 * part(t, DARK - 0.02, DARK)
	g.put(&"leak", seams if t > IN - 0.35 else 0.0)
	g.put(&"lamps", clampf((t - DARK - 0.5) * 7.0, 0.0, 5.0))
	g.put(&"glare", fade_from(t, LIGHT + 0.42, 0.22) * ease_in_out(t, LIGHT, LIGHT + 0.42) * 0.9)
	g.put(&"wake", fade_from(t, LIGHT + 0.55, 0.16) * 0.9)
	if t > LIGHT + 0.75:
		scenes.display(true)
	if _inside and _exo.get(&"eye"):
		# The head: down at the hands as they wake, then up over the block.
		var down := ease_in_out(t, ARMS - 0.35, ARMS + 0.25) * (1.0 - ease_in_out(t, ARMS + 1.0, ARMS + 1.6))
		_exo.eye.pitch = -0.20 * down + 0.03 * (1.0 - down)
		_exo.eye.yaw = _yaw + 0.10 * sin(PI * part(t, ARMS - 0.2, ARMS + 0.65)) * -1.0 + 0.10 * sin(PI * part(t, ARMS + 0.65, ARMS + 1.5))

## From the title's place round to the back of the suit and in.
func _walk_in(t: float) -> void:
	_cradle.pose(ease_in_out(t, 0.0, 0.9) - ease_in_out(t, IN - 0.05, DARK))
	var c := _cradle.global_transform
	var eye := Vector3(0, 2.12, 0)
	var a := c.affine_inverse() * _from
	var p := along([[0.0, a.origin], [1.25, Vector3(-0.25, 2.05, 3.0)], [2.05, Vector3(0.0, 2.24, 1.15)], [IN, eye]], t)
	# A person walks: two soft steps before the climb.
	p.y += absf(sin(t * 5.2)) * 0.035 * (1.0 - part(t, 1.3, 1.8))
	var turn := a.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, ease_in_out(t, 0.1, 1.7))
	var cam := scenes.cam
	cam.global_transform = c * Transform3D(Basis(turn), p)
	var last := (_exo.get(&"cam") as Camera3D).fov if _exo.get(&"cam") else 60.0
	cam.fov = lerpf(_fov, last, ease_in_out(t, 0.6, IN))

func _go_inside() -> void:
	_inside = true
	_cradle.pose(0.0)
	_cradle.body.visible = false
	_arms(true)
	scenes.give_back()

func _thump(power: float) -> void:
	Fx.shake(0.25 * power)
	if _inside and _exo.get(&"eye"):
		_exo.eye.push(Vector3(0, -0.3 * power, 0), Vector3(0.12 * power, 0, 0))
	Fx.play(&"suit_plate", _cradle.global_position + Vector3.UP * 1.8, power)

func _clamp(i: int) -> void:
	Sfx.play(&"clamp_off", null, 0.0, 0.94 + i * 0.05)
	_cradle.unclamp(i)
	if _exo.get(&"eye"):
		var side := -1.0 if i % 2 == 0 else 1.0
		_exo.eye.push(Vector3(side * 0.45, -0.22, 0.0), Vector3(-0.10, 0.05 * side, -0.55 * side))

func _arms(yes: bool) -> void:
	if _exo.get(&"arms") is Node3D:
		_exo.arms.visible = yes

## The real arms move by the exo's own rules: for these seconds a script holds its buttons.
func _pile(down: bool) -> void:
	_press_pile = down
	_exo.set(&"brain", _pilot)

func _plate(down: bool) -> void:
	_press_plate = down

func _pilot(inp: ExoInput, _dt: float) -> void:
	inp.clear()
	inp.pile = _press_pile
	inp.plate = _press_plate

func finish() -> void:
	Sfx.set(&"inside", 0.0)
	_exo.set(&"brain", Callable())
	if not _inside:
		_go_inside()
	_cradle.done(_exo, scenes.skipped)
	if _exo.get(&"eye"):
		_exo.eye.yaw = _yaw
		_exo.eye.pitch = 0.0
	scenes.display(true)
	scenes.give_back()
	scenes.control(true)
