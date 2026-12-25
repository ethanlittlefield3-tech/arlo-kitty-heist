class_name RipCords
extends MeshInstance3D
## Cables between a thing that is torn out and what it is torn out of. They hang in a bow, go
## taut as the hands pull, and snap one by one: both ends whip back and are gone.

const SIDES := 5
const STEPS := 8
const WHIP := 0.26                 ## seconds the two ends take to whip back
const RUBBER := Color(0.035, 0.034, 0.036)
const BARE := Color(1.0, 0.46, 0.16)    ## the torn ends

class Cord:
	var from: Callable             ## answers where it is fixed, in the world
	var to: Callable               ## and what it hangs on to
	var thick := 0.02
	var long := 0.4                ## metres; a longer way makes it taut
	var bow := Vector3.DOWN        ## the way it hangs while it is slack
	var cut := -1.0                ## seconds since it snapped
	var where := 0.5               ## and where along it

static var _paint: StandardMaterial3D

var cords: Array[Cord] = []

var _im := ImmediateMesh.new()
var _done := false


func _init() -> void:
	mesh = _im
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = paint()
	extra_cull_margin = 4.0


static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.5
	return _paint


func add(from: Callable, to: Callable, thick: float, long: float, bow: Vector3) -> void:
	var c := Cord.new()
	c.from = from
	c.to = to
	c.thick = thick
	c.long = long
	c.bow = bow.normalized()
	c.where = randf_range(0.35, 0.65)
	cords.append(c)


## Cables that still hold.
func whole() -> int:
	return cords.filter(func(c: Cord) -> bool: return c.cut < 0.0).size()


## The next one goes. Answers where, in the world.
func snap() -> Vector3:
	for c in cords:
		if c.cut < 0.0:
			c.cut = 0.0
			return ((c.from.call() as Vector3) + (c.to.call() as Vector3)) * 0.5
	return global_position


## The rest goes too, and then this node does.
func finish() -> void:
	_done = true
	while whole() > 0:
		snap()


func _process(dt: float) -> void:
	global_transform = Transform3D.IDENTITY
	_im.clear_surfaces()
	var alive := false
	for c in cords:
		if c.cut >= 0.0:
			c.cut += dt
			if c.cut > WHIP:
				continue
		alive = true
	if not alive:
		if _done:
			queue_free()
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in cords:
		if c.cut <= WHIP:
			_draw(c)
	_im.surface_end()


func _draw(c: Cord) -> void:
	var a: Vector3 = c.from.call()
	var b: Vector3 = c.to.call()
	if c.cut < 0.0:
		_tube(a, _middle(a, b, c.long, c.bow), b, c.thick, 0.0, 1.0, false)
		return
	# Two ends, each on its own side, curling up as they fly back.
	var gone := c.cut / WHIP
	var left := 1.0 - gone * gone
	var swing := c.bow * sin(gone * 5.0) * c.long * 0.5
	var at := a.lerp(b, c.where)
	_tube(a, a.lerp(at, 0.5 * left) + swing, a.lerp(at, left) + swing * 1.4, c.thick, 0.0, 1.0, true)
	_tube(b, b.lerp(at, 0.5 * left) - swing, b.lerp(at, left) - swing * 1.4, c.thick, 0.0, 1.0, true)


## The point a slack cable bows through.
static func _middle(a: Vector3, b: Vector3, long: float, bow: Vector3) -> Vector3:
	var d := a.distance_to(b)
	return (a + b) * 0.5 + bow * sqrt(maxf(long * long - d * d, 0.0)) * 0.75


func _tube(a: Vector3, mid: Vector3, b: Vector3, thick: float, _u0: float, _u1: float, torn: bool) -> void:
	var last: Array[Vector3] = []
	var last_n: Array[Vector3] = []
	var side := Vector3.UP
	for i in STEPS + 1:
		var k := float(i) / STEPS
		var p := a.lerp(mid, k).lerp(mid.lerp(b, k), k)
		var way := (mid - a).lerp(b - mid, k)
		way = way.normalized() if way.length_squared() > 0.000001 else Vector3.FORWARD
		if absf(way.dot(side)) > 0.95:
			side = Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP
		var x := way.cross(side).normalized()
		var y := way.cross(x)
		var ring: Array[Vector3] = []
		var ns: Array[Vector3] = []
		# A torn end thins out into bare wire.
		var r := thick * (1.0 if not torn or k < 0.7 else lerpf(1.0, 0.35, (k - 0.7) / 0.3))
		for s in SIDES:
			var t := TAU * s / SIDES
			var n := x * cos(t) + y * sin(t)
			ns.append(n)
			ring.append(p + n * r)
		if i > 0:
			var color := BARE if torn and k > 0.8 else RUBBER
			for s in SIDES:
				var u := (s + 1) % SIDES
				_corner(last[s], last_n[s], color)
				_corner(ring[s], ns[s], color)
				_corner(ring[u], ns[u], color)
				_corner(last[s], last_n[s], color)
				_corner(ring[u], ns[u], color)
				_corner(last[u], last_n[u], color)
		last = ring
		last_n = ns


func _corner(p: Vector3, n: Vector3, color: Color) -> void:
	_im.surface_set_color(color)
	_im.surface_set_normal(n)
	_im.surface_add_vertex(p)
