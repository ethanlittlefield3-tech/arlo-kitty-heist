class_name CityNet extends Node3D
## A net or an awning: whoever comes down on it is thrown up again, the longer the fall the higher,
## with the double jump and a dash back. It hangs on a part of a house and goes when that goes.
## Flat in its own x and z, y is the side that throws. The first one in the block looks after the
## exo for all of them, once a tick, before the exo moves: so it never hits what lies under the cloth.

const SOFT := 2.5                     ## m/s: slower than this and you just stand on it
const LEAST := 12.0                   ## m/s up, from a small hop
const MOST := 20.0                    ## and from as high as you like
const DENTS := 4

static var all: Array[CityNet] = []
static var _cloth: ShaderMaterial
static var _mesh: ShaderMaterial
static var _dents := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
static var _ages := PackedFloat32Array([99.0, 99.0, 99.0, 99.0])

var size := Vector2(6, 6)
var _back := Transform3D.IDENTITY     # from the world into its own space
var _far := 0.0


static func make(s: Vector2) -> CityNet:
	var n := CityNet.new()
	n.size = s
	n._far = s.length() * 0.5 + 3.0
	return n


func _enter_tree() -> void:
	process_physics_priority = -5
	all.append(self)
	_first()


func _exit_tree() -> void:
	all.erase(self)
	_first()


func _ready() -> void:
	_back = global_transform.affine_inverse()


static func _first() -> void:
	for n in all:
		n.set_physics_process(n == all[0])
		n.set_process(n == all[0])


func _process(dt: float) -> void:
	if _ages[0] > 3.0 and _ages[1] > 3.0 and _ages[2] > 3.0 and _ages[3] > 3.0:
		return
	for i in DENTS:
		_ages[i] += dt
	for m: ShaderMaterial in [cloth(), mesh()]:
		m.set_shader_parameter(&"dent_age", _ages)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.exo) or not Game.exo is Exo:
		return
	var e: Exo = Game.exo
	if not e.alive or e.on_foot or e.velocity.y > -SOFT:
		return
	var at := e.global_position
	for n in all:
		if n._catches(at, e.velocity * dt):
			n._throw(e)
			return


## Does somebody whose feet are there come through it within this step?
func _catches(at: Vector3, way: Vector3) -> bool:
	if at.distance_squared_to(global_position) > (_far + way.length()) ** 2:
		return false
	var a := _back * at
	var b := a + _back.basis * way
	return a.y > -0.25 and b.y < 0.35 and absf(b.x) < size.x * 0.5 + 0.35 and absf(b.z) < size.y * 0.5 + 0.35


func _throw(e: Exo) -> void:
	var fall := -e.velocity.y
	var at := e.global_position
	at.y = (global_transform * Vector3((_back * at).x, 0.0, (_back * at).z)).y
	e.velocity.y = 0.0
	e.bounce(clampf(fall * 0.42 + 8.6, LEAST, MOST))
	dent(at, clampf(fall / 18.0, 0.35, 1.1))
	e.shake(clampf(fall / 90.0, 0.05, 0.25))
	Sfx.play(&"thud_soft", at, 4.0, 1.25)
	Sfx.play(&"tether_link", at, clampf(fall * 0.25 - 6.0, -5.0, 3.0), clampf(1.35 - fall * 0.012, 0.75, 1.3))


## Pushes the cloth down there, metres deep. It swings back by itself.
static func dent(at: Vector3, deep: float) -> void:
	var k := 0
	for i in DENTS:
		if _ages[i] > _ages[k]:
			k = i
	_dents[k] = Vector4(at.x, at.y, at.z, deep)
	_ages[k] = 0.0
	for m: ShaderMaterial in [cloth(), mesh()]:
		m.set_shader_parameter(&"dents", _dents)
		m.set_shader_parameter(&"dent_age", _ages)


# ------------------------------------------------------------ what they are made of

## Canvas: the color is the corner's.
static func cloth() -> ShaderMaterial:
	if _cloth == null:
		_cloth = _new(preload("res://city/life/awning.gdshader"))
	return _cloth


## Rope: see-through, with cords every quarter of a metre.
static func mesh() -> ShaderMaterial:
	if _mesh == null:
		_mesh = _new(preload("res://city/life/net.gdshader"))
	return _mesh


static func _new(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter(&"dents", _dents)
	m.set_shader_parameter(&"dent_age", _ages)
	return CityWind.join(m)
