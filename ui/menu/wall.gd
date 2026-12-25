class_name MenuWall
extends CanvasLayer
## The concrete wall between the player and the block: BREACH is cut through it while the block is
## built, the letters fall out when it stands, the menu is written on it, and it breaks when there is
## something to play. It outlives the scene, so it also hides the moment when the block is built again.
##
##   stand()        there at once, uncut                 come_down()    drops into place like a gate, uncut or
##   go_up()        from the end card up to the name                    (END) at the end card, half of it gone
##   saw_to(0.6)    the saw goes on to this part         open()         the letters fall out
##   walk(depth)    looks at the menu's page that deep   ram(at)        cracks run from here
##   give()         breaks, as soon as the game behind it runs smoothly
##
## The wall, its shader, the dust and the pieces are the effects thread's.

signal landed                        ## it has come down, or the eye is up at the name
signal split                         ## the cracks have run through
signal gave_way                      ## it is gone

const DESIGN := Vector2(1920, 1080)
const HOME := Vector2(960, 540)
const WORD := Rect2(30.9, 8.9, 1858.2, 613.3)
const SUN := Vector2(1438, 214)      ## where the light comes from when the real sun is out of the picture
const FALL := 0.24                   ## seconds it takes to come down
const RUN := 0.26                    ## seconds the cracks take
const LETTER := 0.55                 ## seconds until a letter that came loose is down
const PATIENCE := 1.6                ## breaks after this long, smooth or not
const END := 1                       ## the page of the end card: half of the wall has broken away beside it

var up := false                      ## it stands (or falls) between us and the game
var words := ""                      ## a small line on it, while the block is built
var ink := Ink.new()

var _eye := HOME
var _eye_to := HOME
var _nudge := Vector2.ZERO
var _wall := Control.new()           # the wall itself, one mesh or one rectangle
var _over := Control.new()           # sparks, and the words while loading
var _dust := ColorRect.new()
var _mat := ShaderMaterial.new()
var _cut := 1.0
var _cut_to := 1.0
var _hurry := 0.42                   # how much of its way the saw does in a second
var _saw := 0.0
var _fallen := PackedFloat32Array([-1.0, -1.0, -1.0, -1.0, -1.0, -1.0])
var _light := 0.0
var _opened := false
var _coming := -1.0                  # seconds since it began to come down
var _rising := false                 # the eye is on its way up to the name
var _cracked := 0.0
var _hit := HOME
var _burst := -1.0
var _giving := -1.0                  # seconds since it was told to give way
var _smooth := 0
var _jolt := 0.0
var _pieces: ArrayMesh
var _job := -1                       # a thread is cutting the pieces for the next blow
var _next: Array = []
var _next_at := Vector2.ZERO
var _next_size := Vector2.ZERO
var _ready_pieces: Array = []
var _ready_at := Vector2(-1e6, 0.0)
var _ready_size := Vector2.ZERO
var _t := 0.0
var _sparks: Array[Dictionary] = []
var _sun: DirectionalLight3D
var _whine: Object                   # the saw's sound

func _init() -> void:
	layer = 79
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_mat.shader = preload("res://ui/menu/wall.gdshader")
	for part: Control in [_wall, _dust, _over]:
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_wall.material = _mat
	_wall.draw.connect(_draw_wall)
	_over.draw.connect(_draw_over)
	var d := ShaderMaterial.new()
	d.shader = preload("res://ui/menu/dust.gdshader")
	_dust.material = d
	_dust.visible = false

func _ready() -> void:
	_mat.set_shader_parameter(&"word_soft", load("res://ui/menu/wall_word.png"))
	_mat.set_shader_parameter(&"word_raw", load("res://ui/menu/wall_word.png"))
	_mat.set_shader_parameter(&"broken", load("res://ui/menu/wall_hole.png"))
	_mat.set_shader_parameter(&"concrete", load("res://ui/menu/concrete.webp"))
	_mat.set_shader_parameter(&"word", Vector4(WORD.position.x, WORD.position.y, WORD.size.x, WORD.size.y))
	set_process(false)

## What is drawn once behind the loading cover: the wall in pieces, and its dust (core/warm.gd).
static func warm_list() -> Array:
	var flat := CanvasLayer.new()
	flat.layer = -99
	for path: String in ["wall", "dust", "pegs", "medal"]:
		var c := Control.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://ui/menu/%s.gdshader" % path)
		c.material = m
		c.size = Vector2(32, 18)
		var pieces := WallPieces.mesh(WallPieces.arrays(c.size, c.size * 0.5))
		c.draw.connect(func() -> void:
			if path == "wall":
				c.draw_mesh(pieces, null)
			else:
				c.draw_rect(Rect2(Vector2.ZERO, c.size), Color.WHITE))
		flat.add_child(c)
	return [flat]

# ---------------------------------------------------------------- what it can do

## Uncut and dark, with the letters drawn on it.
func stand() -> void:
	up = true
	visible = true
	set_process(true)
	_pieces = null
	_burst = -1.0
	_giving = -1.0
	_cracked = 0.0
	_coming = -1.0
	_cut = 0.0
	_cut_to = 0.0
	_saw = 0.0
	_light = 0.0
	_opened = false
	_fallen.fill(-1.0)
	_rising = false
	_eye = HOME
	_eye_to = HOME
	_wall.position = Vector2.ZERO
	_dust.visible = false
	_mat.set_shader_parameter(&"gap_at", -10.0)
	_wall.queue_redraw()
	_send()

## `depth` is the page one looks at: 0 the name, uncut, END the end card.
func come_down(depth := 0) -> void:
	stand()
	if depth > 0:
		open(true)
		walk(depth)
		_eye = _eye_to
		_mat.set_shader_parameter(&"gap_at", float(END))
	_coming = 0.0
	_place_gate()

## From the end card: back up to the name, which nobody has cut out yet, and the light goes.
func go_up() -> void:
	_cut = 0.0
	_cut_to = 0.0
	_saw = 0.0
	_opened = false
	_fallen.fill(-1.0)
	_rising = true
	walk(0)

func coming() -> bool:
	return _coming >= 0.0

## Told to give way, or breaking.
func going() -> bool:
	return _giving >= 0.0 or _burst >= 0.0

## The saw is through: the letters fall.
func through() -> bool:
	return _opened and _cut >= 1.0

func saw_to(part: float) -> void:
	_cut_to = clampf(part, _cut_to, 1.0)
	_hurry = 0.42

## The letters fall out one after the other, after the saw is through. `now`: they are gone already.
func open(now := false) -> void:
	_opened = true
	_cut_to = 1.0
	_hurry = maxf(0.42, (1.0 - _cut) / 0.7)
	if now:
		_cut = 1.0
		_light = 1.0
		_fallen.fill(5.0)

## How far the pages of the menu lie down the wall: 0 is the title.
func walk(depth: int) -> void:
	_eye_to = HOME + Vector2(0.0, DESIGN.y * depth)

## Where a point of the wall is in the picture. The menu's pages are written on the wall, so they ask here.
func to_screen(w: Vector2) -> Vector2:
	return _wall.size * 0.5 + (w - _eye_now()) * _scale()

## Something hits it at `at` (in the picture), and cracks run from there.
func ram(at: Vector2) -> void:
	if _cracked > 0.0 or not up:
		return
	_hit = at
	_pieces = _made(at)
	_cracked = 0.001
	_cut_to = _cut                       # nobody saws on in a wall that is breaking
	_jolt = 1.0
	Sfx.play(&"wall_crack")
	_wall.queue_redraw()

## A smaller blow, 0 to 1: it shakes and holds.
func knock(power: float) -> void:
	if up:
		_jolt = maxf(_jolt, power)

## How far the eye has moved to the side by the mouse, -1 to 1: what shines on the wall follows it.
func glance() -> Vector2:
	return (_nudge / Vector2(26.0, 17.0)).limit_length(1.0) if up else Vector2.ZERO

## Something may soon hit it there: a thread works out the pieces meanwhile.
func expect(at: Vector2) -> void:
	_finish()
	if at.distance_to(_ready_at) > 1.0 or _wall.size != _ready_size:
		_next_at = at
		_next_size = _wall.size
		_job = WorkerThreadPool.add_task(func() -> void: _next = WallPieces.arrays(_next_size, _next_at))

func _finish() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		_ready_pieces = _next
		_ready_at = _next_at
		_ready_size = _next_size

func _made(at: Vector2) -> ArrayMesh:
	_finish()
	if at.distance_to(_ready_at) > 1.0 or _wall.size != _ready_size:
		_ready_pieces = WallPieces.arrays(_wall.size, at)
	return WallPieces.mesh(_ready_pieces)

func _exit_tree() -> void:
	_finish()

## The game behind it is ready.
func give() -> void:
	if up and _giving < 0.0:
		_giving = 0.0
		_smooth = 0

func _process(dt: float) -> void:
	var late := dt > 0.055
	dt = minf(dt, 0.05)
	_t += dt
	_eye = _eye.lerp(_eye_to, 1.0 - exp(-dt * (13.0 if _rising else 9.0)))
	var mouse := (_wall.get_local_mouse_position() / _wall.size - Vector2(0.5, 0.5)).clampf(-0.5, 0.5) if not Controls.pad else Vector2.ZERO
	_nudge = _nudge.lerp(mouse * Vector2(38.0, 20.0) + Vector2(sin(_t * 0.31), sin(_t * 0.23 + 1.0)) * 7.0, 1.0 - exp(-dt * 3.0))
	_jolt = maxf(_jolt - dt * 2.6, 0.0)
	if _coming >= 0.0:
		_come_on(dt)
	if _rising and _eye.distance_to(HOME) < 8.0:
		_rising = false
		_mat.set_shader_parameter(&"gap_at", -10.0)
		landed.emit()
	_saw_on(dt)
	_open_on(dt)
	_give_on(dt, late)
	_send()
	_over.queue_redraw()

func _come_on(dt: float) -> void:
	_coming += dt
	_place_gate()
	if _coming >= FALL:
		_coming = -1.0
		_jolt = 0.8
		Sfx.play(&"wall_down")
		landed.emit()

func _place_gate() -> void:
	var u := clampf(_coming / FALL, 0.0, 1.0)
	_wall.position.y = -(_wall.size.y + 60.0) * (1.0 - u * u)

func _saw_on(dt: float) -> void:
	var was := _cut
	_cut = move_toward(_cut, _cut_to, dt * _hurry)
	_saw = move_toward(_saw, 1.0 if _cut > was else 0.0, dt * 6.0)
	if _saw > 0.0 and not _whine:
		_whine = Sfx.loop(&"wall_saw")
	elif _saw <= 0.0 and _whine:
		_whine.call(&"stop")
		_whine = null
	if _whine:
		_whine.set(&"level", _saw)
	if _cut > was:
		_throw_sparks(dt)
	for s in _sparks:
		s.t += dt
		s.v.y += 1500.0 * dt
		s.v *= 1.0 - 1.4 * dt
		s.p += s.v * dt
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.t < s.life)

func _open_on(dt: float) -> void:
	if not _opened:
		_light = move_toward(_light, 0.0, dt * 3.0)
		return
	if _cut < 1.0:
		return
	for i in 6:
		if _fallen[i] <= -1.0:
			_fallen[i] = -0.001 - 0.11 * i
		if _fallen[i] < LETTER and _fallen[i] + dt >= LETTER:
			Sfx.play(&"wall_letter", null, 0.0, 1.0 - 0.03 * i)
		_fallen[i] = minf(_fallen[i] + dt, 9.0)
	_light = move_toward(_light, 1.0, dt * 1.3)

func _give_on(dt: float, late: bool) -> void:
	if _cracked > 0.0 and _cracked < 1.0:
		_cracked = minf(_cracked + dt / RUN, 1.0)
		if _cracked >= 1.0:
			split.emit()
	if _giving >= 0.0 and _burst < 0.0:
		_giving += dt
		_smooth = 0 if late else _smooth + 1
		if _cracked <= 0.0:
			ram(_wall.size * Vector2(0.5, 0.56))
		elif _cracked >= 1.0 and (_smooth >= 3 or _giving > PATIENCE):
			_burst = 0.0
			_dust.visible = true
			Sfx.play(&"wall_open")
			_wall.queue_redraw()
	if _burst >= 0.0:
		_burst += dt
		if _burst > 2.2:
			up = false
			visible = false
			_burst = -1.0
			_giving = -1.0
			_pieces = null
			set_process(false)
			gave_way.emit()

# ---------------------------------------------------------------- measures

func _scale() -> float:
	return minf(_wall.size.x / DESIGN.x, _wall.size.y / DESIGN.y)

## The eye on the wall, with the blow still in its bones.
func _eye_now() -> Vector2:
	var j := _jolt * _jolt * 24.0 * float(Settings.get_value(&"shake"))
	return _eye + _nudge + Vector2(sin(_t * 97.0), sin(_t * 121.0 + 1.0)) * j

func _send() -> void:
	var size := _wall.size
	_mat.set_shader_parameter(&"view", size)
	_mat.set_shader_parameter(&"k", _scale())
	_mat.set_shader_parameter(&"fine", maxf(_wall.get_viewport_transform().get_scale().x, 0.1))
	_mat.set_shader_parameter(&"cam", _eye_now())
	_mat.set_shader_parameter(&"sun", _sun_at())
	_mat.set_shader_parameter(&"light", _light)
	_mat.set_shader_parameter(&"cut", _cut)
	_mat.set_shader_parameter(&"saw", _saw)
	_mat.set_shader_parameter(&"head", _head())
	_mat.set_shader_parameter(&"fallen", _fallen)
	_mat.set_shader_parameter(&"burst", _burst)
	_mat.set_shader_parameter(&"hit", _hit)
	_mat.set_shader_parameter(&"cracked", _cracked)
	_mat.set_shader_parameter(&"pieces", 1.0 if _pieces else 0.0)
	_mat.set_shader_parameter(&"t", _t)
	if _dust.visible:
		var m := _dust.material as ShaderMaterial
		m.set_shader_parameter(&"view", size)
		m.set_shader_parameter(&"hit", _hit)
		m.set_shader_parameter(&"sun", _sun_at())
		m.set_shader_parameter(&"flashes", Look.flashes())
		m.set_shader_parameter(&"burst", _burst)

## Where the sun stands in the picture: the block's own if the camera has it behind the word, else a place that suits it.
func _sun_at() -> Vector2:
	var size := _wall.size
	if not is_instance_valid(_sun) and is_instance_valid(Game.city) and Game.city.is_inside_tree():
		for l in Game.city.find_children("*", "DirectionalLight3D", true, false):
			_sun = l as DirectionalLight3D
			break
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	if c and is_instance_valid(_sun) and _sun.is_inside_tree():
		var far := c.global_position + _sun.global_basis.z * 500.0
		if not c.is_position_behind(far):
			var p := c.unproject_position(far)
			if Rect2(size * Vector2(0.06, 0.03), size * Vector2(0.88, 0.6)).has_point(p):
				return p
	return size * 0.5 + (SUN - HOME) * _scale()

func _head() -> Vector2:
	var f := _cut * CutPath.STEPS
	var i := clampi(int(f), 0, CutPath.STEPS - 1)
	var j := mini(i + 1, CutPath.STEPS - 1)
	var a := Vector2(CutPath.XY[i * 2], CutPath.XY[i * 2 + 1])
	var b := Vector2(CutPath.XY[j * 2], CutPath.XY[j * 2 + 1])
	if a.distance_to(b) < 60.0:
		a = a.lerp(b, f - i)
	return WORD.position + a / CutPath.SIZE * WORD.size

# ---------------------------------------------------------------- what is drawn

func _draw_wall() -> void:
	if _pieces:
		_wall.draw_mesh(_pieces, null)
	else:
		_wall.draw_rect(Rect2(Vector2.ZERO, _wall.size), Color.WHITE)

func _throw_sparks(dt: float) -> void:
	var at := to_screen(_head())
	for i in int(ceil(dt * 260.0)):
		if _sparks.size() > 140:
			break
		var a := randf_range(-0.5, 0.9) + (PI if randf() < 0.18 else 0.0)
		_sparks.append({p = at, v = Vector2(cos(a), sin(a)) * randf_range(180, 1100), life = randf_range(0.12, 0.62), t = 0.0, w = randf_range(1.0, 2.4)})

func _draw_over() -> void:
	ink.clear()
	for s in _sparks:
		var left: float = 1.0 - s.t / s.life
		ink.stroke(s.p, s.p - s.v * 0.022, s.w, Color(1.0, 0.45 + 0.45 * left, 0.12 + 0.5 * left * left, left), 0.0)
	if _saw > 0.01:
		var at := to_screen(_head())
		var flick := randf_range(0.8, 1.15)
		for i in 9:                        # many faint rounds make one soft light; the hot point lies on top
			ink.disc(at, (44.0 - 4.4 * i) * flick, Color(1.0, 0.60 + 0.02 * i, 0.26 + 0.03 * i, (0.018 + 0.011 * i) * _saw), 0.0)
		ink.disc(at, 5.0 * flick, Color(1.0, 0.92, 0.74, 0.95 * _saw), 0.0)
	if _coming >= 0.0:                     # the lower edge of the gate, thick and in its own shadow
		var y := _wall.position.y + _wall.size.y
		ink.box(Rect2(0.0, y, _wall.size.x, 20.0), 0.0, Color(0.05, 0.055, 0.065))
		ink.box(Rect2(0.0, y - 5.0, _wall.size.x, 5.0), 0.0, Color(0.42, 0.40, 0.37))
	ink.put(_over)
	if words != "" and _burst < 0.0:
		var at := to_screen(Vector2(MenuPage.X, 650.0)) + Vector2(0.0, _wall.position.y)
		Look.write(_over, words, at, 30, Color(Look.STONE, 1.0 - clampf(_cracked * 2.0, 0.0, 1.0)))
