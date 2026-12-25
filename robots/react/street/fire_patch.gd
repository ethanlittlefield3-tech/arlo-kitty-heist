class_name FirePatch
extends Node3D
## Fuel that burns on the street: what is left where a car or a gas bottle went up, and the trail
## behind a machine that burns. Robots that walk through it catch fire, cars that stand in it go up
## next, and it hurts the player who stays in it. Water puts it out.

const MOST := 12               ## the oldest goes out when there are more
const LASTS := 9.0
const EVERY := 10              ## ticks between two looks round
const POINTS := 4.0            ## what the player loses each half second in it

static var all: Array[FirePatch] = []

static var _mesh: ArrayMesh
static var _shader: Shader

## Metres from its middle to its edge.
var wide := 1.8
var left := LASTS
## Who gets the credit, and the machine it came from, which is not hurt by its own fire.
var by: Node
var from: Robot

var _t := 0.0
var _n := 0
var _mat: ShaderMaterial
var _loop: RefCounted
var _hot := {}                 # a car that stands in it -> seconds


## On whatever is under `at`. Close to one that burns already it only feeds that one. Null: there is
## nothing to burn on, or water.
static func start(at: Vector3, big := 1.8, seconds := LASTS, who: Node = null, of: Robot = null) -> FirePatch:
	for p in all:
		if p.global_position.distance_to(at) < p.wide * 0.8:
			p.left = maxf(p.left, seconds)
			p.wide = maxf(p.wide, big)
			return p
	var home := Game.home()
	var under := Phys.ray(home, at + Vector3.UP * 0.5, at + Vector3.DOWN * 3.5, Layers.WORLD)
	if under.is_empty() or (under.normal as Vector3).y < 0.7 or _is_wet(under.position):
		return null
	if all.size() >= MOST:
		all[0].left = minf(all[0].left, 0.0)
		all.remove_at(0)
	var f := FirePatch.new()
	f.position = under.position
	f.wide = big
	f.left = seconds
	f.by = who
	f.from = of
	home.add_child(f)
	f.reset_physics_interpolation()
	return f


static func _is_wet(at: Vector3) -> bool:
	for j in WaterJet.all:
		if j.wets(at):
			return true
	return false


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	_n = randi() % EVERY
	_mat = ShaderMaterial.new()
	_mat.shader = look().shader
	_mat.set_shader_parameter(&"seed", randf() * 50.0)
	var m := MeshInstance3D.new()
	m.mesh = flames()
	m.material_override = _mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-3.5, -0.2, -3.5), Vector3(7, 4, 7))
	add_child(m)
	_show()
	# One sound for every few of them: a trail is one fire.
	var alone := true
	for p in all:
		if p != self and p._loop and p.global_position.distance_to(global_position) < 9.0:
			alone = false
	if alone:
		_loop = Fx.loop(&"fire", self, Vector3.UP * 0.3)


## 1 while it burns well, 0 when it is out.
func strong() -> float:
	return clampf(_t / 0.35, 0.0, 1.0) * clampf(left / 1.8, 0.0, 1.0)


func _show() -> void:
	_mat.set_shader_parameter(&"strong", strong())
	_mat.set_shader_parameter(&"wide", wide)


func _process(_dt: float) -> void:
	_show()


func _physics_process(dt: float) -> void:
	_t += dt
	_n += 1
	left -= dt
	if left <= 0.0:
		if _loop:
			_loop.call(&"stop")
		queue_free()
		return
	if _loop:
		_loop.set(&"level", 0.55 * strong())
	if _n % EVERY == 0 and strong() > 0.3:
		_look_round(dt * EVERY)


## Is somebody whose lowest place is there in it? `more` is how wide he is himself, `high` how far
## over the street he may be: a robot on legs carries its body well above it.
func reaches(low: Vector3, more := 0.0, high := 1.3) -> bool:
	var d := low - global_position
	return d.y > -0.8 and d.y < high and Vector2(d.x, d.z).length() < wide + more


func _look_round(dt: float) -> void:
	var at := global_position
	if _is_wet(at) or Phys.ray(self, at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.6, Layers.WORLD).is_empty():
		left = 0.0             # water, or the floor it burnt on is gone
		return
	var who: Node = by if is_instance_valid(by) else null
	for n in get_tree().get_nodes_in_group(&"robots"):
		var r := n as Robot
		if r and r != from and r.react and not r.dead and r.react.walks and r.react.fire <= 0.0 and reaches(r.react.foot(), r.react.reach() * 0.6, 2.4):
			r.react.burn(5.0, who)
	var exo := Game.exo as Exo
	if is_instance_valid(exo) and exo.alive and _n % (EVERY * 3) == 0 and reaches(exo.global_position, -0.2):
		exo.take_hit(Hit.make(Hit.BURN, POINTS, at, Vector3.UP, who))
	for c in get_tree().get_nodes_in_group(&"car"):
		var car := c as BigCar
		if car == null or car.state != BigCar.FINE or not reaches(GadgetKit.middle(car) + Vector3.DOWN * 0.7, 1.0):
			_hot.erase(c)
			continue
		_hot[car] = float(_hot.get(car, 0.0)) + dt
		if _hot[car] > 2.0:
			_hot.erase(car)
			car._burn(3.0, who)


# ------------------------------------------------------------ how it looks

static func look() -> ShaderMaterial:
	if _shader == null:
		_shader = preload("res://robots/react/street/fire_patch.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	return m


## A disc on the ground (COLOR.r 0) and flames that stand in it (COLOR.r 1), one metre wide and
## high. A flame is four corners in one place: the shader turns it to whoever looks. UV is the
## corner, UV2 its own number and its size.
static func flames() -> ArrayMesh:
	if _mesh:
		return _mesh
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	v.append(Vector3(0, 0.03, 0))
	c.append(Color(0, 0, 0))
	uv.append(Vector2.ZERO)
	uv2.append(Vector2.ZERO)
	var round := 20
	for i in round:
		var a := TAU * i / round
		v.append(Vector3(cos(a) * 1.15, 0.03, sin(a) * 1.15))
		c.append(Color(0, 0, 0))
		uv.append(Vector2(cos(a), sin(a)) * 1.15)
		uv2.append(Vector2.ZERO)
		idx.append_array([0, 1 + (i + 1) % round, 1 + i])
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 7
	var many := 11
	for i in many:
		# Tall ones in the middle, low ones at the edge.
		var far := sqrt(float(i) / many) * 0.86
		var a := i * 2.399 + rnd.randf() * 0.6
		var tall := lerpf(1.25, 0.6, far) * rnd.randf_range(0.8, 1.15)
		var first := v.size()
		for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(cos(a) * far, 0.0, sin(a) * far))
			c.append(Color(1, 0, 0))
			uv.append(k)
			uv2.append(Vector2(i * 7.31, tall))
		idx.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh
