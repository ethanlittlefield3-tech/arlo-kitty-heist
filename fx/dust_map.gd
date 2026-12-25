extends Node
## What is left when the big clouds have gone: a pale coat on the street, on cars, on rubble. A small picture of the
## block seen from above says how much of it lies where; every material reads it (fx/dust.gdshaderinc).
##
## Dust settles, it does not appear: each fall is laid on in thin layers over a few seconds, under its own cloud.

const PIXELS := 256
const SIDE := 256.0                                 ## metres: a pixel is a metre
const WIDE: Array[int] = [5, 8, 12, 17, 23]         ## how far a brush reaches, in metres
const LAYER := 0.17                                 ## how much one layer covers in the middle
const EVERY := 0.32                                 ## seconds between two layers
const MOST := 28

var image := Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGBA8)
var texture: ImageTexture

var _brush: Array[Image] = []
var _falls: Array[Vector4] = []      # x, z, which brush, layers still to come
var _next := 0
var _wait := 0.0
var _new := false

func _ready() -> void:
	texture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set(&"dust_map", texture)
	for i in WIDE.size() * 2:
		_brush.append(_make(WIDE[i / 2], i * 17.0))

## Dust comes down round `at`, `wide` metres to each side. amount: 1 leaves nothing of the street to be seen.
func fall(at: Vector3, wide: float, amount: float) -> void:
	var b := 0
	while b < WIDE.size() - 1 and WIDE[b] < wide * 0.85:
		b += 1
	var layers := ceilf(clampf(amount, 0.05, 1.0) * 11.0)
	for i in _falls.size():
		var f := _falls[i]
		if int(f.z) / 2 >= b and Vector2(f.x - at.x, f.y - at.z).length() < WIDE[int(f.z) / 2] * 0.5:
			_falls[i].w = minf(maxf(f.w, layers) + 1.0, 14.0)       # it falls there already
			return
	if _falls.size() < MOST:
		_falls.append(Vector4(at.x, at.z, b * 2 + (randi() & 1), layers))

func clear() -> void:
	_falls.clear()
	image.fill(Color(0, 0, 0, 0))
	texture.update(image)

func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or _falls.is_empty():
		return
	# Four a picture, so that nothing of it is felt.
	for k in 4:
		if _next >= _falls.size():
			_next = 0
			_wait = EVERY
			for i in range(_falls.size() - 1, -1, -1):
				if _falls[i].w <= 0.0:
					_falls.remove_at(i)
			if _new:
				texture.update(image)
				_new = false
			return
		var f := _falls[_next]
		var brush := _brush[int(f.z)]
		var half := brush.get_width() / 2
		var at := Vector2i(roundi((f.x / SIDE + 0.5) * PIXELS + randf_range(-1.5, 1.5)) - half, roundi((f.y / SIDE + 0.5) * PIXELS + randf_range(-1.5, 1.5)) - half)
		image.blend_rect(brush, Rect2i(Vector2i.ZERO, brush.get_size()), at)
		_falls[_next].w -= 1.0
		_new = true
		_next += 1

## A soft, uneven spot. Its green says how high its cloud stands: a wide one stands higher.
func _make(wide: int, seed_: float) -> Image:
	var n := wide * 2
	var b := PackedByteArray()
	b.resize(n * n * 4)
	var noise := FastNoiseLite.new()
	noise.seed = int(seed_)
	noise.frequency = 0.9 / wide
	noise.fractal_octaves = 3
	var top := int(clampf((3.0 + wide * 0.75) / 80.0, 0.0, 1.0) * 255.0)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - wide, y + 0.5 - wide).length() / wide
			var k := clampf(1.0 - smoothstep(0.35, 1.0, d + 0.45 * noise.get_noise_2d(x, y)), 0.0, 1.0)
			var i := (y * n + x) * 4
			b[i] = 255
			b[i + 1] = top
			b[i + 3] = int(k * LAYER * 255.0)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, b)
