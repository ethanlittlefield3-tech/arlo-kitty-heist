class_name HudRim
extends HudPart
## The edge of the helmet's window, seen from inside: dark, too near to be sharp, with cut corners.
## It hangs on the head, not on the picture: it lags when the view turns, drops on a hard landing
## and jumps away from a blow. That is most of what makes this a machine one sits in.

const TOP := 12.0
const SIDE := 8.0
const CUT := 92.0                ## the upper corners
const FOOT_CUT := 64.0
const SOFT := 9.0                ## how blurred its edge is
const SHADE := Color(0.052, 0.045, 0.041)

var alarm := 0.0                 ## 0 to 1: the red lamp in the helmet
var _off := Vector2.ZERO
var _v := Vector2.ZERO
var _turn := 0.0
var _turn_v := 0.0
var _fell := 0.0
var _lit: Array[float] = [0.0, 0.0, 0.0]        # how much evening light the left, upper and right edge catch
var _drawn := ""
var _sun: DirectionalLight3D

## The head is thrown: pixels a second, and radians a second.
func jolt(by: Vector2, turn := 0.0) -> void:
	_v += by
	_turn_v += turn

func tick(dt: float, _s: Dictionary) -> void:
	visible = bool(Settings.get_value(&"helmet"))
	if not visible:
		return
	var feel := clampf(float(Settings.get_value(&"hud_sway")), 0.0, 1.0)
	# A hard landing: the fall ends within one frame.
	var speed: Variant = hud.player.get(&"velocity")
	if speed is Vector3:
		var y: float = speed.y
		if y - _fell > 7.0 and _fell < -7.0:
			jolt(Vector2(randf_range(-40.0, 40.0), minf((y - _fell) * 26.0, 700.0)), randf_range(-0.12, 0.12))
		_fell = y
	_v += (-_off * 260.0 - _v * 19.0) * dt
	_off += _v * dt
	_turn_v += (-_turn * 240.0 - _turn_v * 17.0) * dt
	_turn += _turn_v * dt
	pivot_offset = size * 0.5
	position = (_off - hud._sway * 0.55).limit_length(46.0) * feel
	rotation = clampf(_turn, -0.05, 0.05) * feel
	_light()
	var key := "%s %.2f %s" % [size, alarm, _lit.map(func(l: float) -> int: return int(l * 20.0))]
	if key != _drawn:
		_drawn = key
		queue_redraw()

## Which edge faces the sun. The light itself is the city's; here it is only looked up.
func _light() -> void:
	if not is_instance_valid(_sun) and is_instance_valid(Game.city):
		for l in Game.city.find_children("*", "DirectionalLight3D", true, false):
			_sun = l as DirectionalLight3D
			break
	if not is_instance_valid(_sun) or not is_instance_valid(hud.camera):
		return
	var to := (hud.camera as Camera3D).global_basis.inverse() * _sun.global_basis.z      # where the sun stands, seen from the head
	var front := clampf(-to.z * 0.5 + 0.35, 0.0, 1.0)
	_lit = [clampf(to.x, 0.0, 1.0) * front, clampf(-to.y + 0.55, 0.0, 1.0) * front * 0.8, clampf(-to.x, 0.0, 1.0) * front]

func _outline(by: float) -> PackedVector2Array:
	var a := Vector2(SIDE + by, TOP + by)
	var b := size - Vector2(SIDE + by, -40.0 + by)
	var c := CUT - by * 0.4
	var f := FOOT_CUT - by * 0.4
	return [Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - f - 40.0),
		Vector2(b.x - f, b.y), Vector2(a.x + f, b.y), Vector2(a.x, b.y - f - 40.0), Vector2(a.x, a.y + c)]

func _draw() -> void:
	var p := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var far := 90.0
	var n := 8
	# four rings: far outside, the dark body, the bevel that catches light, and nothing
	var rings: Array[PackedVector2Array] = [_outline(-far), _outline(0.0), _outline(5.0), _outline(5.0 + SOFT)]
	var edge: Array[float] = [_lit[1], _lit[1], _lit[2] * 0.7 + _lit[1] * 0.3, _lit[2], 0.0, 0.0, _lit[0], _lit[0] * 0.7 + _lit[1] * 0.3]
	var red := Color(0.75, 0.05, 0.03)
	for r in 4:
		for k in n:
			p.append(rings[r][k])
			var warm := Color(0.80, 0.52, 0.30)
			var col := SHADE
			var a := 0.97
			if r == 1:
				col = SHADE.lerp(warm, edge[k] * 0.35).lerp(red, alarm * 0.45)
			elif r == 2:
				col = SHADE.lerp(warm, 0.08 + edge[k] * 0.70).lerp(red, alarm * 0.75)
				a = 0.82
			elif r == 3:
				col = SHADE.lerp(warm, edge[k] * 0.70).lerp(red, alarm * 0.75)
				a = 0.0
			c.append(Color(col, a))
	for r in 3:
		for k in n:
			var u := r * n + k
			var v := r * n + (k + 1) % n
			i.append_array([u, v, v + n, u, v + n, u + n])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), i, p, c)
