class_name HudHarm
extends HudPart
## What a blow does to the display: a red wedge on the side it came from, the rim of the picture
## flares, and a hard one cracks the glass at that side. The cracks close as the hull is repaired.

const SHOW := 1.1
const RING := 236.0
const HARD := 0.32               ## a blow this big cracks the glass (1 is half the hull at once)

var _blows: Array[Dictionary] = []      # {from, t, amount}
var _cracks: Array[Dictionary] = []     # {lines: Array[PackedVector2Array], t, a}
var _flare := 0.0
var _side := Vector2.ZERO
var _hull := 1.0
var _edge := ColorRect.new()
var _mat := ShaderMaterial.new()
var _sent := -1.0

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
	if amount >= HARD:
		crack(way, amount)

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

func crack(way: float, amount: float) -> void:
	var d := Vector2.from_angle(way + randf_range(-0.35, 0.35))
	var h := size * 0.5
	var far := 1.0 / maxf(absf(d.x) / h.x, absf(d.y) / h.y)
	var root := mid() + d * far * randf_range(0.80, 0.93)
	var lines: Array[PackedVector2Array] = []
	var arms := 5 + int(amount * 5.0)
	for i in arms:
		var a := TAU * i / arms + randf_range(-0.3, 0.3)
		var pts := PackedVector2Array([root])
		var p := root
		var step := randf_range(26.0, 60.0) * (0.7 + amount)
		for j in randi_range(2, 4):
			a += randf_range(-0.45, 0.45)
			p += Vector2.from_angle(a) * step
			step *= randf_range(0.6, 1.0)
			pts.append(p)
			if randf() < 0.4:
				var q := p + Vector2.from_angle(a + (0.8 if randf() > 0.5 else -0.8)) * step * 0.7
				lines.append(PackedVector2Array([p, q]))
		lines.append(pts)
	_cracks.append({lines = lines, a = 1.0, t = 0.0, root = root})
	if _cracks.size() > 5:
		_cracks.pop_front()

func tick(dt: float, s: Dictionary) -> void:
	_hull = clampf(float(s.get("hull", 1.0)), 0.0, 1.0)
	var busy := not _blows.is_empty()
	for b in _blows:
		b.t += dt
	_blows = _blows.filter(func(b: Dictionary) -> bool: return b.t < SHOW)
	for c in _cracks:
		if c.t < 0.2:
			busy = true
		c.t += dt
		if _hull > 0.6 and c.t > 1.5:
			c.a = maxf(c.a - dt * 0.35, 0.0)
			busy = true
	_cracks = _cracks.filter(func(c: Dictionary) -> bool: return c.a > 0.01)
	_flare = maxf(_flare - dt * 1.5, 0.0)
	var low := smoothstep(0.34, 0.0, _hull) if _hull > 0.0 else 1.0
	var show_it := maxf(_flare * _flare * lerpf(0.35, 1.0, Look.flashes()), low * 0.55)
	_edge.visible = show_it > 0.01
	if _edge.visible and absf(show_it - _sent) > 0.004:
		_sent = show_it
		_mat.set_shader_parameter(&"amount", show_it)
		_mat.set_shader_parameter(&"side", _side * minf(_flare * 1.4, 1.0))
	if busy or not _blows.is_empty():
		queue_redraw()

func _draw() -> void:
	ink.clear()
	for c in _cracks:
		var grow := clampf(c.t / 0.12, 0.0, 1.0)
		for l: PackedVector2Array in c.lines:
			var q := l
			if grow < 1.0:
				q = l.duplicate()
				for i in q.size():
					q[i] = (c.root as Vector2).lerp(l[i], grow)
			ink.path(q, 2.2, Color(Look.INK, 0.55 * c.a), 1.2)
	for b in _blows:
		var t: float = b.t / SHOW
		var a := (1.0 - t * t) * lerpf(0.7, 1.0, b.amount)
		var jump := maxf(0.0, 1.0 - b.t / 0.12)
		var way := way_of(b.from)
		var half := lerpf(0.13, 0.30, b.amount)
		var r := RING - 26.0 * jump
		var wide := lerpf(12.0, 24.0, b.amount) * (1.0 + jump * 0.6)
		ink.ring(mid(), r, wide, way - half, way + half, Color(Look.HURT, a), 2.5)
		ink.wedge(mid() + Vector2.from_angle(way) * (r + wide * 0.5 + 16.0), Vector2.from_angle(way), 17.0, 30.0, Color(Look.HURT, a), 2.5)
	ink.put(self)
