class_name ExoParts
extends RefCounted
## The suit's parts, by name, out of one file (exo/model/exo_parts.glb). Until a part is modelled
## a plain shape stands in for it, so nothing waits for the art.

const FILE := "res://exo/model/exo_parts.glb"

static var _meshes := {}
static var _read := false

static func mesh(name: StringName) -> Mesh:
	_open()
	if not _meshes.has(name):
		_meshes[name] = _stand_in(name)
	return _meshes[name]

static func _open() -> void:
	if _read:
		return
	_read = true
	if not ResourceLoader.exists(FILE):
		return
	var root := (load(FILE) as PackedScene).instantiate()
	_collect(root)
	root.free()

static func _collect(n: Node) -> void:
	if n is MeshInstance3D:
		_meshes[n.name] = n.mesh
	for c in n.get_children():
		_collect(c)

static func _stand_in(name: StringName) -> Mesh:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.84, 0.79)
	m.roughness = 0.55
	var b := BoxMesh.new()
	b.size = Vector3(0.18, 0.18, 0.5)
	match name:
		&"rail_spike":
			b.size = Vector3(0.07, 0.07, 0.95)
			m.albedo_color = Color(0.35, 0.33, 0.32)
			m.metallic = 0.8
		&"hook":
			b.size = Vector3(0.12, 0.12, 0.25)
			m.albedo_color = Color(1.0, 0.45, 0.12)
	b.material = m
	return b
