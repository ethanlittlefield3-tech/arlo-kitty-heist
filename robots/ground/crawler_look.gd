class_name CrawlerLook
extends RefCounted
## The one mesh all crawlers share: the body and six times the same leg, with what the shader needs
## to move each leg (`crawler_skin.gdshader`). Made once.

const MODEL := "res://robots/ground/models/crawler.glb"
const SKIN := "res://robots/ground/crawler_skin.gdshader"
## The leg in the model: its hip, its knee and its foot. It stands out to the right.
const HIP := Vector3(0.24, 0.02, 0.0)
const KNEE := Vector3(0.60, 0.26, 0.0)
const FOOT := Vector3(0.86, -0.44, 0.0)
## Where along the body the three on each side are, and radians each points forward.
const ALONG: Array[float] = [-0.27, 0.0, 0.27]
const FORWARD: Array[float] = [0.66, 0.0, -0.66]

static var _mesh: ArrayMesh
static var _paint: ShaderMaterial


static func make() -> MeshInstance3D:
	if _mesh == null:
		_mesh = _build()
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = load(SKIN)
		_paint.set_shader_parameter(&"grime", load(RobotModel.GRIME))
		var mask := MODEL.get_basename() + "_mask.png"
		if ResourceLoader.exists(mask):
			_paint.set_shader_parameter(&"mask", load(mask))
	var n := MeshInstance3D.new()
	n.name = "Look"
	n.mesh = _mesh
	n.material_override = _paint
	# The legs go farther than the mesh says.
	n.custom_aabb = AABB(Vector3(-1.2, -0.8, -1.2), Vector3(2.4, 1.6, 2.4))
	return n


static func _build() -> ArrayMesh:
	var from := RobotModel.pieces(MODEL) if ResourceLoader.exists(MODEL) else {}
	var out := { v = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(),
			a = PackedFloat32Array(), b = PackedFloat32Array(), i = PackedInt32Array() }
	_add(out, _piece(from, &"body", Vector3(0.6, 0.34, 0.95), Vector3.ZERO, 0.0), Transform3D.IDENTITY, Vector3.ZERO, 0.0, Vector3.ZERO, 0.0)
	var thigh := _piece(from, &"thigh", Vector3(0.44, 0.1, 0.1), (HIP + KNEE) * 0.5, 0.58)
	var shin := _piece(from, &"shin", Vector3(0.75, 0.07, 0.07), (KNEE + FOOT) * 0.5, -1.21)
	for side in 2:
		for k in 3:
			# The left ones are the same leg, turned round.
			var yaw := FORWARD[k] if side == 0 else PI - FORWARD[k]
			var hip := Vector3(HIP.x if side == 0 else -HIP.x, HIP.y, ALONG[k])
			var xf := Transform3D(Basis(Vector3.UP, yaw), hip) * Transform3D(Basis.IDENTITY, -HIP)
			var beat := PI if (k + side) % 2 == 1 else 0.0
			_add(out, thigh, xf, hip, 1.0, xf * KNEE, beat)
			_add(out, shin, xf, hip, 2.0, xf * KNEE, beat)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out.v
	arrays[Mesh.ARRAY_NORMAL] = out.n
	arrays[Mesh.ARRAY_COLOR] = out.c
	arrays[Mesh.ARRAY_TEX_UV] = out.u
	arrays[Mesh.ARRAY_CUSTOM0] = out.a
	arrays[Mesh.ARRAY_CUSTOM1] = out.b
	arrays[Mesh.ARRAY_INDEX] = out.i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return m


## A piece of the model as arrays, in the body's space; a plain box while there is no model.
static func _piece(from: Dictionary, id: StringName, size: Vector3, at: Vector3, roll: float) -> Array:
	var arrays: Array
	var xf := Transform3D(Basis(Vector3.BACK, roll), at)
	if from.has(id):
		arrays = (from[id].mesh as Mesh).surface_get_arrays(0)
		xf = Transform3D(Basis.IDENTITY, from[id].at)
	else:
		var box := BoxMesh.new()
		box.size = size
		arrays = box.get_mesh_arrays()
	return [arrays, xf]


static func _add(out: Dictionary, piece: Array, xf: Transform3D, hip: Vector3, part: float, knee: Vector3, beat: float) -> void:
	var arrays: Array = piece[0]
	var to: Transform3D = xf * (piece[1] as Transform3D)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var base: int = out.v.size()
	out.v.append_array(to * v)
	out.n.append_array(Transform3D(to.basis, Vector3.ZERO) * n)
	if arrays[Mesh.ARRAY_COLOR] != null:
		out.c.append_array(arrays[Mesh.ARRAY_COLOR])
	else:
		var plain := PackedColorArray()
		plain.resize(v.size())
		plain.fill(Color(1.0 / 7.0, 0, 0))
		out.c.append_array(plain)
	if arrays[Mesh.ARRAY_TEX_UV] != null:
		out.u.append_array(arrays[Mesh.ARRAY_TEX_UV])
	else:
		var none := PackedVector2Array()
		none.resize(v.size())
		out.u.append_array(none)
	for j in v.size():
		out.a.append_array([hip.x, hip.y, hip.z, part])
		out.b.append_array([knee.x, knee.y, knee.z, beat])
	for j: int in arrays[Mesh.ARRAY_INDEX]:
		out.i.append(base + j)
