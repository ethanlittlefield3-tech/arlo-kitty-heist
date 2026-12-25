class_name HudHelmet
extends HudPart
## The helmet one looks out of. The frame is a real thing on the camera (helmet_frame.gd), lit by the
## block's own sun; the glass has dust one sees against the light, and cracks that grow as the hull
## goes. It hangs on the head, not on the picture: it comes late when the view turns, drops on a
## hard landing and jumps away from a blow, and the whole display hangs with it (`lag`, `tilt`).
## That is most of what makes this a machine one sits in.

const PICTURES := 4              ## as many breaks at once, each with a drawing of its own
const EYE_CUT := 40.0            ## radians a second: the camera was put somewhere else, not turned

var alarm := 0.0                 ## 0 to 1: the red lamp in the helmet
var frame: HelmetFrame
var lag := Vector2.ZERO          ## how far everything in the helmet hangs behind the head, in canvas units
var tilt := 0.0                  ## and how far it is turned, radians
var sunny := 0.0                 ## how much sun falls on the glass
var dusty := 0.0                 ## dust on the glass, 0 to 1; it blows off by itself

var _hang := Vector3.ZERO        # x right, y up in half heights, z roll in radians
var _hang_v := Vector3.ZERO
var _was := Basis.IDENTITY
var _had := false
var _speed := Vector3.ZERO
var _push := Vector3.ZERO        # m/s2, felt inside
var _shut := 1.0
var _glass := ColorRect.new()
var _breaks := Control.new()
var _broken: Array[Dictionary] = []     # {pic, at, big, turn, grown, want}
var _sun: DirectionalLight3D
var _free := false
var _drawn := ""

func _ready() -> void:
	var film := ShaderMaterial.new()
	film.shader = preload("res://ui/hud/glass.gdshader")
	film.set_shader_parameter(&"smear", preload("res://ui/hud/smear.png"))
	_glass.material = film
	_glass.visible = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/hud/crack.gdshader")
	m.set_shader_parameter(&"cracks", preload("res://ui/hud/crack.png"))
	_breaks.material = m
	_breaks.draw.connect(_draw_breaks)
	for c: Control in [_glass, _breaks]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	if Wreck.has_signal(&"landed"):
		Wreck.connect(&"landed", _on_landed)

func _exit_tree() -> void:
	if is_instance_valid(frame):
		frame.queue_free()
	frame = null

## The head is thrown: canvas units a second, and radians a second.
func jolt(by: Vector2, turn := 0.0) -> void:
	_hang_v += Vector3(by.x, -by.y, 0.0) / maxf(size.y * 0.5, 1.0) + Vector3(0.0, 0.0, turn)

## The visor comes down.
func shut() -> void:
	_shut = 0.0

## Something big came down close by.
func dust(much: float) -> void:
	dusty = clampf(dusty + much, 0.0, 1.0)

func _on_landed(at: Vector3, kg: float, speed: float) -> void:
	if is_instance_valid(hud.camera) and kg > 1500.0 and speed > 5.0:
		var near := 1.0 - (hud.camera as Camera3D).global_position.distance_to(at) / 34.0
		if near > 0.0:
			dust(near * near * clampf(kg / 14000.0, 0.05, 0.4))

## The glass breaks near the edge a blow came from (an angle on the picture), or breaks further there.
func crack(way: float, much: float) -> void:
	var d := Vector2.from_angle(way + randf_range(-0.35, 0.35))
	var h := Vector2(size.x / maxf(size.y, 1.0), 1.0)
	var root := d / maxf(absf(d.x) / h.x, absf(d.y) / h.y) * randf_range(0.80, 0.93)
	for b in _broken:
		if (b.at as Vector2).distance_to(root) < 0.45:
			b.want = minf(b.want + 0.25 + much * 0.4, 1.0)
			return
	if _broken.size() >= PICTURES:
		_broken[0].want = minf(_broken[0].want + much * 0.5, 1.0)
		return
	var free := range(PICTURES).filter(func(i: int) -> bool: return _broken.all(func(b: Dictionary) -> bool: return b.pic != i))
	_broken.append({pic = free.pick_random(), at = root, big = randf_range(1.0, 1.35), turn = randf() * TAU, grown = 0.0, want = clampf(0.30 + much * 0.65, 0.0, 1.0)})

## How far the glass is broken, all together.
func broken() -> float:
	var n := 0.0
	for b in _broken:
		n += float(b.grown)
	return n

func framed() -> bool:
	return is_instance_valid(frame) and bool(Settings.get_value(&"helmet"))

## Fixes something that is drawn from the middle of the lower edge onto the console.
func fix(part: Control) -> void:
	part.pivot_offset = Vector2(size.x * 0.5, size.y)
	if not framed():
		part.position = lag
		part.rotation = tilt
		part.scale = Vector2.ONE
		return
	var half := size.y * 0.5
	var l := frame.seen(Vector2(-0.5, -1.0))
	var r := frame.seen(Vector2(0.5, -1.0))
	var m := (l + r) * 0.5
	part.position = Vector2(m.x, -m.y - 1.0) * half
	part.rotation = -(r - l).angle()
	part.scale = Vector2.ONE * (r - l).length()

func tick(dt: float, s: Dictionary) -> void:
	var cam: Camera3D = hud.camera
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return
	if not is_instance_valid(frame) or frame.get_parent() != cam:
		if is_instance_valid(frame):
			frame.queue_free()
		frame = HelmetFrame.new()
		cam.add_child(frame)
	_feel(dt, cam)
	_light(dt, cam)
	_crack_on(dt, clampf(float(s.get("hull", 1.0)), 0.0, 1.0))
	var there := framed()
	frame.shown = there and hud.visible
	frame.visible = frame.shown and get_viewport().get_camera_3d() == cam
	if there:
		frame.fit(size.x / maxf(size.y, 1.0), k())
		frame.light(sunny, alarm)

## Where the helmet would like to hang: behind the turn, and away from the push.
func _feel(dt: float, cam: Camera3D) -> void:
	var b := cam.global_basis.orthonormalized()
	var spin := (_was.inverse() * b).get_euler() / maxf(dt, 0.001) if _had else Vector3.ZERO
	_was = b
	_had = true
	if spin.length() > EYE_CUT:
		spin = Vector3.ZERO
	var v: Variant = hud.player.get(&"velocity")
	var now: Vector3 = v if v is Vector3 else Vector3.ZERO
	if now.distance_to(_speed) > 60.0:
		_speed = now
	var stop := now.y - _speed.y
	if stop > 7.0 and _speed.y < -7.0:                  # a hard landing: the fall ends within one picture
		jolt(Vector2(randf_range(-40.0, 40.0), minf(stop * 26.0, 700.0)), randf_range(-0.12, 0.12))
	_push = _push.lerp(b.inverse() * ((now - _speed) / maxf(dt, 0.001)).limit_length(120.0), 1.0 - exp(-dt * 14.0))
	_speed = now
	var want := Vector3(
		clampf(spin.y * 0.0085, -0.040, 0.040) - clampf(_push.x * 0.00035, -0.018, 0.018),
		-clampf(spin.x * 0.0085, -0.034, 0.034) - clampf(_push.y * 0.00040, -0.012, 0.030),
		clampf(spin.z * 0.012, -0.03, 0.03) - clampf(spin.y * 0.004, -0.018, 0.018))
	var step := minf(dt, 0.033)
	_hang_v += ((want - _hang) * 210.0 - _hang_v * 16.0) * step
	_hang = (_hang + _hang_v * step).clamp(Vector3(-0.07, -0.07, -0.05), Vector3(0.07, 0.07, 0.05))
	var feel := clampf(float(Settings.get_value(&"hud_sway")), 0.0, 1.0)
	lag = Vector2(_hang.x, -_hang.y) * size.y * 0.5 * feel
	tilt = _hang.z * feel
	_shut = minf(_shut + dt * 2.2, 1.0)
	var open := pow(1.0 - _shut, 3.0)
	frame.position = Vector3(0.0, 0.0, 0.10 * open - clampf(_push.z * 0.00022, -0.012, 0.012) * feel)
	frame.scale = Vector3(1.0 + 0.55 * open, 1.0 + 0.55 * open, 1.0)
	frame.rotation = Vector3(_hang.y * HelmetFrame.T, -_hang.x * HelmetFrame.T, -_hang.z) * feel
	frame.swing(dt, _push * (0.25 + 0.75 * feel), b.get_euler().z)

## Is the sun on us? Asked ten times a second.
func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 6 != 0 or not is_instance_valid(hud.camera) or not is_instance_valid(_sun):
		return
	var from: Vector3 = (hud.camera as Camera3D).global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + _sun.global_basis.z * 400.0, Layers.WORLD)
	if hud.player is CollisionObject3D:
		q.exclude = [(hud.player as CollisionObject3D).get_rid()]
	_free = (hud.camera as Camera3D).get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _light(dt: float, cam: Camera3D) -> void:
	if not is_instance_valid(_sun):
		_sun = get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	sunny = move_toward(sunny, 1.0 if _free else 0.0, dt * 3.5)
	dusty = maxf(dusty - dt * 0.05, 0.0)
	var shine := 0.0
	if is_instance_valid(_sun):
		var to := cam.global_basis.orthonormalized().inverse() * _sun.global_basis.z
		shine = sunny * smoothstep(-0.1, 0.35, -to.z)
		if shine > 0.01 or dusty > 0.01:
			var p := cam.get_camera_projection()
			var m := _glass.material as ShaderMaterial
			m.set_shader_parameter(&"sun", to)
			m.set_shader_parameter(&"sun_color", _sun.light_color)
			m.set_shader_parameter(&"seen", shine)
			m.set_shader_parameter(&"reach", Vector2(1.0 / p.x.x, 1.0 / p.y.y))
			m.set_shader_parameter(&"drift", lag / maxf(size.y * 0.5, 1.0))
			m.set_shader_parameter(&"grime", dusty)
			m.set_shader_parameter(&"big", k() if framed() else 0.0)
	_glass.visible = shine > 0.01 or dusty > 0.01

func _crack_on(dt: float, hull: float) -> void:
	for b in _broken:
		if hull > 0.6:                       # mended, and the glass with it
			b.want = 0.0
		else:
			b.want = maxf(b.want, smoothstep(0.6, 0.1, hull) * 0.9)
		b.grown = move_toward(b.grown, b.want, dt * (6.0 if b.want > b.grown else 0.6))
	_broken = _broken.filter(func(b: Dictionary) -> bool: return b.grown > 0.01 or b.want > 0.0)
	_breaks.visible = not _broken.is_empty()
	if not _breaks.visible:
		return
	_breaks.pivot_offset = size * 0.5
	_breaks.position = lag
	_breaks.rotation = tilt
	var m := _breaks.material as ShaderMaterial
	m.set_shader_parameter(&"screen", size)
	m.set_shader_parameter(&"big", k() if framed() else 0.0)
	var key := "%s %.1f %s" % [size, sunny, _broken.map(func(b: Dictionary) -> int: return int(b.grown * 200.0))]
	if key != _drawn:
		_drawn = key
		_breaks.queue_redraw()

func _draw_breaks() -> void:
	var half := size.y * 0.5
	for b in _broken:
		var c: Vector2 = size * 0.5 + (b.at as Vector2) * half
		var uv := Vector2(b.pic & 1, b.pic >> 1) * 0.5
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			pts.append(c + q.rotated(b.turn) * float(b.big) * half * 0.5)
			uvs.append(uv + (q + Vector2.ONE) * 0.25)
		var col := Color(b.grown, sunny, 0.0)
		_breaks.draw_polygon(pts, [col, col, col, col], uvs)
