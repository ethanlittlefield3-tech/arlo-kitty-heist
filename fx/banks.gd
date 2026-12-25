extends MeshInstance3D
## The big clouds: what a falling house leaves in the air. Not pictures on cards but a true volume, drawn in one go
## (shaders/bank.gdshader): one sees into it, things fade in its depth, the sun shines through its rim and not
## through its heart, and whoever stands inside stands in fog. The puffs of fx.gd are its crisp edge.
##
## It costs one pass over the part of the view it is in, however thick it is, and nothing when the air is clear.

const MOST := 8
const RUNNERS := 4             # of them at most so many run down the street
const WIDEST := 32.0
const TALLEST := 17.0
const THICKEST := 0.34
const SIDE := 64                 ## The cube of noise.

class Bank:
	var at := Vector3.ZERO       # the middle of its foot
	var go := Vector3.ZERO       # how it runs, metres a second
	var runs := false
	var wide := 1.0              # this far out there is a third of it left
	var tall := 1.0
	var to_wide := 1.0           # what it grows to
	var to_tall := 1.0
	var thick := 0.0             # what a metre of its heart takes away from the light, now
	var most := 0.0
	var left := 1.0              # seconds until it is gone
	var span := 1.0
	var old := 0.0               # 0: all heads, 1: a soft veil

var all: Array[Bank] = []
var looks: Array[ShaderMaterial] = []      ## All that must know where they are.

var _look: ShaderMaterial
var _none := true

func _init() -> void:
	name = "Banks"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false

func dress(look: ShaderMaterial) -> void:
	_look = look
	material_override = look
	looks.append(look)
	var strip := (load("res://fx/tex/billow.png") as Texture2D).get_image()
	strip.convert(Image.FORMAT_RG8)
	var slices: Array[Image] = []
	for i in SIDE:
		slices.append(strip.get_region(Rect2i(i % 8 * SIDE, i / 8 * SIDE, SIDE, SIDE)))
	var cube := ImageTexture3D.new()
	cube.create(Image.FORMAT_RG8, SIDE, SIDE, SIDE, false, slices)
	look.set_shader_parameter(&"billow", cube)

## Dust for the air. `wide` and `tall`: what it grows to. `thick`: what a metre of its heart takes from the light;
## 0.2 is a dense cloud. With `go` it runs off that way. What falls into a cloud that is there makes it bigger.
func add(at: Vector3, wide: float, tall: float, thick: float, seconds: float, go := Vector3.ZERO) -> void:
	var runs := go.length_squared() > 1.0
	var into: Bank
	var best := 1.0
	for b in all:
		if b.runs != runs or (runs and b.go.dot(go) < 0.6 * b.go.length() * go.length()):
			continue
		var d := Vector2(b.at.x - at.x, b.at.z - at.z).length() / (0.6 * (b.to_wide + wide))
		if d < best:
			best = d
			into = b
	if into:
		# The bigger one gives the size and the place, the smaller one a little more of it.
		var part := wide * wide / (wide * wide + into.to_wide * into.to_wide)
		into.go += (at - into.at) * part
		into.to_wide = minf(sqrt(maxf(wide, into.to_wide) ** 2 + 0.06 * minf(wide, into.to_wide) ** 2), WIDEST)
		into.to_tall = minf(maxf(tall, into.to_tall) + 0.03 * minf(tall, into.to_tall), TALLEST)
		into.most = minf(maxf(thick, into.most) + 0.04 * minf(thick, into.most), THICKEST)
		into.left = maxf(into.left, seconds)
		into.span = maxf(into.span, into.left)
		return
	var b: Bank
	if all.size() < MOST and (not runs or _running() < RUNNERS):
		b = Bank.new()
		all.append(b)
	else:
		# The weakest gives way, by what it is going to be: one that has just begun is still thin. And what runs
		# down the street never takes the place of a heap, or a falling tower would lose its cloud to its own edges.
		for o in all:
			if (o.runs or not runs) and (b == null or _worth(o) < _worth(b)):
				b = o
		if b == null or _worth(b) >= thick * wide:
			return
		b.thick = 0.0
	b.at = at
	b.go = go
	b.runs = runs
	b.to_wide = minf(wide, WIDEST)
	b.to_tall = minf(tall, TALLEST)
	b.wide = b.to_wide * 0.35
	b.tall = b.to_tall * 0.35
	b.most = minf(thick, THICKEST)
	b.left = seconds
	b.span = seconds
	b.old = 0.0

func _running() -> int:
	return all.reduce(func(n: int, b: Bank) -> int: return n + int(b.runs), 0)

func _worth(b: Bank) -> float:
	return b.most * b.to_wide * clampf(b.left / b.span * 1.5, 0.0, 1.0)

## Which way is out of the fall that goes on here; nothing when none does.
func out_of(at: Vector3) -> Vector3:
	for b in all:
		if not b.runs and b.old < 0.5 and b.to_wide > 9.0:
			var d := Vector3(at.x - b.at.x, 0.0, at.z - b.at.z)
			if d.length() < b.to_wide * 1.2:
				return d.normalized()
	return Vector3.ZERO

func clear() -> void:
	all.clear()
	run(0.0)

func run(dt: float) -> void:
	if all.is_empty() and _none:
		return
	_none = all.is_empty()
	for i in range(all.size() - 1, -1, -1):
		var b := all[i]
		b.left -= dt
		if b.left <= 0.0:
			all.remove_at(i)
			continue
		b.at += b.go * dt
		b.go *= exp(-1.0 * dt)
		var k := 1.0 - exp(-dt * 1.7)
		b.wide += (b.to_wide - b.wide) * k
		b.tall += (b.to_tall - b.tall) * k
		b.to_wide += dt * 0.30                                    # it spreads and sinks
		b.to_tall = maxf(b.to_tall - dt * 0.35, b.to_wide * 0.22)
		var goal := b.most * smoothstep(0.0, 0.75, b.left / b.span)
		b.thick += (goal - b.thick) * (1.0 - exp(-dt * 6.0))
		b.old = move_toward(b.old, 1.0 - smoothstep(0.15, 0.7, b.left / b.span), dt)
	var at := PackedVector4Array()
	var is_ := PackedVector4Array()
	for b in all:
		at.append(Vector4(b.at.x, b.at.y, b.at.z, b.wide))
		is_.append(Vector4(b.tall, b.thick, b.old, 0.0))
	at.resize(MOST)
	is_.resize(MOST)
	for m in looks:
		m.set_shader_parameter(&"banks", all.size())
		m.set_shader_parameter(&"bank_at", at)
		m.set_shader_parameter(&"bank_is", is_)
	visible = not all.is_empty()
	if visible and _look:
		_look.set_shader_parameter(&"frame", _part_of_view(get_viewport().get_camera_3d()))

## Only the part of the view they are in is drawn: left, bottom, right, top, each -1 to 1.
func _part_of_view(cam: Camera3D) -> Vector4:
	const WHOLE := Vector4(-1, -1, 1, 1)
	if cam == null:
		return WHOLE
	var eye := cam.global_position
	var see := cam.get_camera_projection() * Projection(cam.get_camera_transform().affine_inverse())
	var lo := Vector2.ONE
	var hi := -Vector2.ONE
	for b in all:
		var half := Vector3(b.wide, b.tall, b.wide) * 2.5
		var box := AABB(b.at - half, half * 2.0)
		if box.grow(1.0).has_point(eye):
			return WHOLE
		for i in 8:
			var e := box.get_endpoint(i)
			var c := see * Vector4(e.x, e.y, e.z, 1.0)
			if c.w < 0.1:
				return WHOLE
			var s := Vector2(c.x, c.y) / c.w
			lo = lo.min(s)
			hi = hi.max(s)
	lo = (lo - Vector2.ONE * 0.06).clampf(-1.0, 1.0)
	hi = (hi + Vector2.ONE * 0.06).clampf(-1.0, 1.0)
	return Vector4(lo.x, lo.y, hi.x, hi.y)
