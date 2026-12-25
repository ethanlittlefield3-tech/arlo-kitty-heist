class_name HelmetFrame
extends Node3D
## The helmet one looks out of, as a real thing in front of the eye: the window's rim, two slim
## pillars, a low console that carries the display's row, a spirit level on it, and an inspection
## tag on a cord. Built from numbers in the picture's own measure (1 is half its height), so it
## hugs the edges whatever the window's shape. It is drawn with a fixed view of its own: it
## stays where it is while the exo's view widens, and never cuts into a wall.
## `HudHelmet` moves it. (The effects thread's, fitted to this display.)

const T := 0.57735027            ## tangent of half of the frame's own view (60 degrees)
const WHITE := Color("#E6DFD2")
const ORANGE := Color("#E9661C")
const RUBBER := Color("#171513")
const PANEL := Color("#17171A")
const DARK := Color("#35312C")
const STEEL := Color("#5E5A54")

const SIDE := 0.052              ## how much of the picture the pillars take, and the rim at the top
const TOP := 0.038
const CORNER := Vector2(0.17, 0.30)
const CONSOLE := Vector2(0.88, 0.185)      ## half its width, and how high it stands, for a display of size 1

var paint := ShaderMaterial.new()
var oil := ShaderMaterial.new()
var shown := true                ## what the display wants; it is never drawn for another camera
var _aspect := 0.0
var _big := 1.0
var _body: MeshInstance3D
var _vial: MeshInstance3D
var _tag := Node3D.new()
var _tag_mesh: MeshInstance3D
var _bubble := 0.0
var _bubble_v := 0.0
var _sway := Vector2.ZERO        # the tag's swing, radians: sideways, to and fro
var _sway_v := Vector2.ZERO

var _v: PackedVector3Array
var _n: PackedVector3Array
var _c: PackedColorArray
var _uv: PackedVector2Array
var _uv2: PackedVector2Array
var _pivot := Vector3.ZERO       # taken off every point: the tag turns round its own nail

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF       # moved in every picture
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1100
	paint.shader = preload("res://ui/hud/helmet.gdshader")
	oil.shader = preload("res://ui/hud/level.gdshader")
	_body = _part(paint, self)
	_vial = _part(oil, self)
	add_child(_tag)
	_tag_mesh = _part(paint, _tag)

func _part(mat: Material, on: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.extra_cull_margin = 4.0
	on.add_child(m)
	return m

## It would lie over everything another camera sees, so it is there for its own alone.
func _process(_dt: float) -> void:
	visible = shown and get_viewport().get_camera_3d() == get_parent()

## Builds everything for a window of this shape (width by height) and a display of this size.
func fit(aspect: float, big := 1.0) -> void:
	if absf(aspect - _aspect) < 0.002 and absf(big - _big) < 0.002:
		return
	_aspect = aspect
	_big = big
	_start()
	_arch()
	_console()
	_body.mesh = _done()
	_start()
	_tube(Vector2(0.0, _lip() + 0.0145), 0.088, 0.0165, 0.560)
	_vial.mesh = _done()
	var nail := Vector2(aspect - 0.40, 1.0 - TOP + 0.006)
	_pivot = at(nail.x, nail.y, 0.56)
	_tag.position = _pivot
	_start()
	_hang_tag(nail)
	_tag_mesh.mesh = _done()
	_pivot = Vector3.ZERO

## Every frame. push: how the exo is thrown about, seen from the inside, in m/s2 (x right, y up, z back).
func swing(dt: float, push: Vector3, roll: float) -> void:
	dt = minf(dt, 0.033)
	# the bubble floats up to the high side and runs with the push
	var want := clampf(push.x * 0.045 + sin(roll) * 2.4, -1.0, 1.0)
	_bubble_v += ((want - _bubble) * 60.0 - _bubble_v * 7.0) * dt
	_bubble = clampf(_bubble + _bubble_v * dt, -1.0, 1.0)
	if absf(_bubble) >= 1.0:
		_bubble_v *= -0.25
	oil.set_shader_parameter(&"bubble", _bubble)
	# the tag is a pendulum in the same push
	var pull := Vector2(-push.x, push.z)
	var g := 9.8 + clampf(push.y, -9.0, 40.0)
	_sway_v += (-(g * _sway) * 9.0 + pull * 7.0 - _sway_v * 1.9) * dt
	_sway += _sway_v * dt
	var most := Vector2(1.25, 0.8)
	if absf(_sway.x) > most.x:
		_sway.x = signf(_sway.x) * most.x
		_sway_v.x *= -0.3
	if absf(_sway.y) > most.y:
		_sway.y = signf(_sway.y) * most.y
		_sway_v.y *= -0.3
	_tag.rotation = Vector3(_sway.y, _sway_v.x * 0.05, _sway.x - roll * 0.6)

## sun: how much of it falls in here, 0 in shade; alarm: how red the warning lamp glows.
func light(sun: float, alarm: float) -> void:
	for m: ShaderMaterial in [paint, oil]:
		m.set_shader_parameter(&"sun_seen", sun)
		m.set_shader_parameter(&"alarm", alarm)

## Where a point of the console is in the picture now, both in half its height, y up.
func seen(p: Vector2) -> Vector2:
	var q := transform * at(p.x, p.y, 0.59)
	return Vector2(q.x, q.y) / (-q.z * T)

## Everything it is made of: for the loading cover, which draws each thing once.
static func parts() -> Array:
	var f := HelmetFrame.new()
	f.fit(1.777)
	var all: Array = [f._body, f._vial]
	for m: MeshInstance3D in all:
		f.remove_child(m)
	f.free()
	return all

# ---------------------------------------------------------------- building

## A point that shows at (x, y) in the picture, z metres in front of the eye.
func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * T * z, y * T * z, -z) - _pivot

## Where the console's upper edge is.
func _lip() -> float:
	return -1.0 + CONSOLE.y * _big

func _start() -> void:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()

func _done() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## wear: how much paint is gone at each corner. matte: roughness and metal. sky: how much of it reaches in there.
func _tri(p: Array[Vector3], wear: Array[float], color: Color, matte: Vector2, sky: float) -> void:
	var n := (p[2] - p[0]).cross(p[1] - p[0])
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	var flip := n.dot(-(p[0] + _pivot)) < 0.0        # every face one can see looks at the eye
	if flip:
		n = -n
	var lin := color.srgb_to_linear()
	for k: int in ([0, 2, 1] if flip else [0, 1, 2]):
		_v.append(p[k])
		_n.append(n)
		_c.append(Color(lin.r, lin.g, lin.b, wear[k]))
		_uv.append(matte)
		_uv2.append(Vector2(sky, 0.0))

func _quad(p: Array[Vector3], wear: Array[float], color: Color, matte: Vector2, sky := 1.0) -> void:
	_tri([p[0], p[1], p[2]], [wear[0], wear[1], wear[2]], color, matte, sky)
	_tri([p[0], p[2], p[3]], [wear[0], wear[2], wear[3]], color, matte, sky)

## One strip along an edge: how far outward, how deep, how worn, at its inner and its outer side.
class Band:
	var inner: Vector3
	var outer: Vector3
	var color: Color
	var matte: Vector2
	var sky: float
	var tint: bool               # takes the colour the edge has at that place
	func _init(i: Vector3, o: Vector3, c: Color, m: Vector2, s: float, t := false) -> void:
		inner = i
		outer = o
		color = c
		matte = m
		sky = s
		tint = t

## Runs the bands along an edge. edge: points in the picture; out: which way is outward at each (mitred).
## orange: the pieces of the edge that are painted orange.
func _sweep(edge: PackedVector2Array, out: PackedVector2Array, bands: Array[Band], orange: Array[int]) -> void:
	for i in edge.size() - 1:
		for b in bands:
			var c := ORANGE if b.tint and i in orange else b.color
			var p0 := edge[i] + out[i] * b.inner.x
			var p1 := edge[i + 1] + out[i + 1] * b.inner.x
			var q0 := edge[i] + out[i] * b.outer.x
			var q1 := edge[i + 1] + out[i + 1] * b.outer.x
			_quad([at(p0.x, p0.y, b.inner.y), at(p1.x, p1.y, b.inner.y), at(q1.x, q1.y, b.outer.y), at(q0.x, q0.y, b.outer.y)],
				[b.inner.z, b.inner.z, b.outer.z, b.outer.z], c, b.matte, b.sky)

func _mitre(edge: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in edge.size():
		var a := (edge[i] - edge[i - 1]).normalized() if i > 0 else (edge[1] - edge[0]).normalized()
		var b := (edge[i + 1] - edge[i]).normalized() if i < edge.size() - 1 else a
		var na := Vector2(-a.y, a.x)
		var m := (na + Vector2(-b.y, b.x)).normalized()
		out.append(m / maxf(m.dot(na), 0.3))
	return out

func _arch() -> void:
	var x := _aspect - SIDE
	var y := 1.0 - TOP
	var edge := PackedVector2Array([
		Vector2(-x + 0.012, -1.25), Vector2(-x, -0.30), Vector2(-x, y - CORNER.y), Vector2(-x + CORNER.x, y),
		Vector2(x - CORNER.x, y), Vector2(x, y - CORNER.y), Vector2(x, -0.30), Vector2(x - 0.012, -1.25)])
	var bands: Array[Band] = [
		Band.new(Vector3(0.0, 0.640, 0.0), Vector3(0.010, 0.615, 0.0), RUBBER, Vector2(0.75, 0.0), 0.7),
		Band.new(Vector3(0.010, 0.615, 0.72), Vector3(0.030, 0.565, 0.84), WHITE, Vector2(0.42, 0.0), 1.0, true),
		Band.new(Vector3(0.030, 0.565, 0.55), Vector3(0.42, 0.500, 0.0), DARK, Vector2(0.55, 0.0), 0.7)]
	_sweep(edge, _mitre(edge), bands, [2, 4])
	for s: float in [-1.0, 1.0]:                 # bolts down the pillars, and one in each corner brace
		for by: float in [-0.62, -0.08, 0.46]:
			_bolt(Vector2(s * (_aspect - 0.0165), by), 0.0098, 0.535)
		_bolt(Vector2(s * (_aspect - 0.062), 0.925), 0.0125, 0.530)

func _console() -> void:
	var y := _lip()
	var x := CONSOLE.x * _big
	var foot := -1.0 - 0.12 * _big
	var edge := PackedVector2Array([Vector2(-x - 0.24, foot), Vector2(-x - 0.115, y - 0.012), Vector2(-x, y),
		Vector2(x, y), Vector2(x + 0.115, y - 0.012), Vector2(x + 0.24, foot)])
	var out := _mitre(edge)
	for i in out.size():
		out[i] = -out[i] if out[i].y > 0.0 else out[i]
	var bands: Array[Band] = [
		Band.new(Vector3(0.0, 0.660, 0.80), Vector3(0.017, 0.600, 0.72), WHITE, Vector2(0.42, 0.0), 1.0, true),
		Band.new(Vector3(0.017, 0.600, 0.80), Vector3(0.026, 0.590, 0.5), WHITE, Vector2(0.45, 0.0), 0.75, true),
		Band.new(Vector3(0.026, 0.590, 0.0), Vector3(0.42, 0.500, 0.0), PANEL, Vector2(0.40, 0.0), 0.50)]
	_sweep(edge, out, bands, [0, 1, 3, 4])
	for s: float in [-1.0, 1.0]:
		# painted ends over the dark panel
		_quad([at(s * (x + 0.002), y - 0.027, 0.578), at(s * (x + 0.108), y - 0.040, 0.578), at(s * (x + 0.33), -1.45, 0.460), at(s * (x + 0.012), -1.45, 0.460)],
			[0.75, 0.55, 0.1, 0.3], ORANGE, Vector2(0.46, 0.0), 0.72)
		_bolt(Vector2(s * (x + 0.062), y - 0.070), 0.0125, 0.552)
		# the two blocks that hold the level
		_block(Vector2(s * 0.101, y + 0.0135), Vector2(0.0145, 0.026), 0.575, WHITE)

func _bolt(c: Vector2, r: float, z: float) -> void:
	var top: Array[Vector3] = []
	var low: Array[Vector3] = []
	for k in 6:
		var a := TAU * k / 6.0 + 0.3 + c.y * 5.0
		top.append(at(c.x + cos(a) * r * 0.80, c.y + sin(a) * r * 0.80, z - 0.008))
		low.append(at(c.x + cos(a) * r, c.y + sin(a) * r, z))
	var mid := at(c.x, c.y, z - 0.008)
	for k in 6:
		var j := (k + 1) % 6
		_quad([low[k], low[j], top[j], top[k]], [0.3, 0.3, 0.6, 0.6], STEEL, Vector2(0.38, 0.75), 0.9)
		_tri([mid, top[k], top[j]], [0.0, 0.5, 0.5], STEEL, Vector2(0.40, 0.75), 0.9)

func _block(c: Vector2, h: Vector2, z: float, color: Color) -> void:
	var b := h - Vector2(0.006, 0.006)
	var f: Array[Vector3] = []
	var g: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		f.append(at(c.x + s.x * b.x, c.y + s.y * b.y, z - 0.012))
		g.append(at(c.x + s.x * h.x, c.y + s.y * h.y, z))
	_quad(f, [0.35, 0.35, 0.35, 0.35], color, Vector2(0.45, 0.0), 0.8)
	for k in 4:
		var j := (k + 1) % 4
		_quad([g[k], g[j], f[j], f[k]], [0.5, 0.5, 0.9, 0.9], color, Vector2(0.42, 0.0), 0.95)

func _tube(c: Vector2, half: float, r: float, z: float) -> void:
	var rows := 8
	for k in rows:
		var row: Array[Vector2] = []
		for e in 2:
			var a := PI * (k + e) / rows
			row.append(Vector2(cos(a), sin(a)))
		for i: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var w := row[i[1]]
			_v.append(at(c.x + half * (2.0 * i[0] - 1.0), c.y + w.x * r, z - w.y * r * T * z))
			_n.append(Vector3(0, w.x, w.y))
			_c.append(Color.WHITE)
			_uv.append(Vector2(i[0], (1.0 - w.x) * 0.5))
			_uv2.append(Vector2.ONE)

func _hang_tag(nail: Vector2) -> void:
	var z := 0.56
	var w := 0.0035                               # the cord
	_quad([at(nail.x - w, nail.y, z), at(nail.x + w, nail.y, z), at(nail.x + w, nail.y - 0.062, z), at(nail.x - w, nail.y - 0.062, z)],
		[0.0, 0.0, 0.0, 0.0], ORANGE, Vector2(0.8, 0.0), 0.9)
	var top := nail.y - 0.050                     # a plate with cut shoulders
	var hw := 0.0285
	var h := 0.088
	var cut := 0.013
	var o := PackedVector2Array([Vector2(-hw + cut, 0), Vector2(hw - cut, 0), Vector2(hw, -cut), Vector2(hw, -h), Vector2(-hw, -h), Vector2(-hw, -cut)])
	var mid := Vector2(0, -h * 0.5)
	for k in 6:
		var a := o[k]
		var b := o[(k + 1) % 6]
		var ai := mid + (a - mid) * 0.90
		var bi := mid + (b - mid) * 0.90
		_tri([at(nail.x + mid.x, top + mid.y, z - 0.006), at(nail.x + ai.x, top + ai.y, z - 0.006), at(nail.x + bi.x, top + bi.y, z - 0.006)],
			[0.0, 0.55, 0.55], WHITE, Vector2(0.5, 0.0), 0.95)
		_quad([at(nail.x + a.x, top + a.y, z), at(nail.x + b.x, top + b.y, z), at(nail.x + bi.x, top + bi.y, z - 0.006), at(nail.x + ai.x, top + ai.y, z - 0.006)],
			[0.7, 0.7, 0.9, 0.9], WHITE, Vector2(0.45, 0.0))
	var l := hw * 0.88                            # an orange foot and the hole
	_quad([at(nail.x - l, top - h * 0.70, z - 0.0066), at(nail.x + l, top - h * 0.70, z - 0.0066), at(nail.x + l, top - h * 0.93, z - 0.0066), at(nail.x - l, top - h * 0.93, z - 0.0066)],
		[0.2, 0.2, 0.4, 0.4], ORANGE, Vector2(0.5, 0.0), 0.95)
	var hole := Vector2(nail.x, top - 0.013)
	for k in 8:
		var a := hole + Vector2.from_angle(TAU * k / 8.0) * 0.0055
		var b := hole + Vector2.from_angle(TAU * (k + 1) / 8.0) * 0.0055
		_tri([at(hole.x, hole.y, z - 0.0070), at(a.x, a.y, z - 0.0070), at(b.x, b.y, z - 0.0070)], [0.0, 0.0, 0.0], RUBBER, Vector2(0.9, 0.0), 0.3)
