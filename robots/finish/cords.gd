class_name RipCords
extends Node3D
## Cables between a thing that is torn out and what it is torn out of. They hang in a bow, go
## taut as the hands pull, and snap one by one: both ends whip back and are gone.

const SIDES := 6
const STEPS := 10
const WHIP := 0.26                 ## seconds the two ends take to whip back
const NEAR := 9.0                  ## metres round its first place in which it is drawn
const RUBBER := Color(0.035, 0.034, 0.036)
const RED := Color(0.52, 0.07, 0.04)
const YELLOW := Color(0.72, 0.47, 0.06)

class Cord:
	var from: Callable             ## answers where it is fixed, in the world
	var to: Callable               ## and what it hangs on to
	var thick := 0.02
	var long := 0.4                ## metres; a longer way makes it taut
	var bow := Vector3.DOWN        ## the way it hangs while it is slack
	var cut := -1.0                ## seconds since it snapped
	var where := 0.5               ## and where along it
	var tubes: Array[MeshInstance3D] = []

static var _paint: ShaderMaterial
static var _unit: ArrayMesh

var cords: Array[Cord] = []

var _done := false


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(&"rip_cords")


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://robots/finish/cords.gdshader")
	return _paint


## An end that stays on a thing, at a place in its own space. Is the thing gone, it stays where it was.
static func on(thing: Node3D, place: Vector3) -> Callable:
	var id := thing.get_instance_id()
	var last := [thing.global_transform * place]
	return func() -> Vector3:
		var n := instance_from_id(id) as Node3D
		if n != null and n.is_inside_tree():
			last[0] = Seen.at(n) * place
		return last[0]


func add(from: Callable, to: Callable, thick: float, long: float, bow: Vector3, color := RUBBER) -> void:
	var c := Cord.new()
	c.from = from
	c.to = to
	c.thick = thick
	c.long = long
	c.bow = bow.normalized()
	c.where = randf_range(0.35, 0.65)
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = _tube()
		m.material_override = paint()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB((from.call() as Vector3) - Vector3.ONE * NEAR, Vector3.ONE * NEAR * 2.0)
		m.visible = i == 0
		m.set_instance_shader_parameter(&"thick", thick)
		m.set_instance_shader_parameter(&"tint", color)
		add_child(m)
		c.tubes.append(m)
	cords.append(c)
	_draw(c)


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
	var alive := false
	for c in cords:
		if c.cut >= 0.0:
			c.cut += dt
		if c.cut <= WHIP:
			alive = true
			_draw(c)
		else:
			for m in c.tubes:
				m.visible = false
	if not alive and _done:
		queue_free()


func _draw(c: Cord) -> void:
	var a: Vector3 = c.from.call()
	var b: Vector3 = c.to.call()
	if c.cut < 0.0:
		_lay(c.tubes[0], a, _middle(a, b, c.long, c.bow), b, false)
		return
	# Two ends, each on its own side, curling up as they fly back.
	var gone := c.cut / WHIP
	var left := 1.0 - gone * gone
	var swing := c.bow * sin(gone * 5.0) * c.long * 0.5
	var at := a.lerp(b, c.where)
	_lay(c.tubes[0], a, a.lerp(at, 0.5 * left) + swing, a.lerp(at, left) + swing * 1.4, true)
	_lay(c.tubes[1], b, b.lerp(at, 0.5 * left) - swing, b.lerp(at, left) - swing * 1.4, true)


func _lay(m: MeshInstance3D, a: Vector3, mid: Vector3, b: Vector3, torn: bool) -> void:
	m.visible = true
	m.set_instance_shader_parameter(&"from_at", a)
	m.set_instance_shader_parameter(&"via_at", mid)
	m.set_instance_shader_parameter(&"to_at", b)
	m.set_instance_shader_parameter(&"torn", 1.0 if torn else 0.0)


## The point a slack cable bows through. As long as its two ends lie together there is nothing of
## it to be seen.
static func _middle(a: Vector3, b: Vector3, long: float, bow: Vector3) -> Vector3:
	var d := a.distance_to(b)
	return (a + b) * 0.5 + bow * minf(sqrt(maxf(long * long - d * d, 0.0)) * 0.75, d * 1.2)


## A straight tube of length and radius 1: the shader bends it.
static func _tube() -> ArrayMesh:
	if _unit != null:
		return _unit
	var points := PackedVector3Array()
	var tris := PackedInt32Array()
	for i in STEPS + 1:
		for s in SIDES:
			var t := TAU * s / SIDES
			points.append(Vector3(cos(t), sin(t), float(i) / STEPS))
			if i > 0:
				var u := (s + 1) % SIDES
				var here := i * SIDES
				tris.append_array([here - SIDES + s, here + s, here + u, here - SIDES + s, here + u, here - SIDES + u])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = points
	all[Mesh.ARRAY_INDEX] = tris
	_unit = ArrayMesh.new()
	_unit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return _unit
