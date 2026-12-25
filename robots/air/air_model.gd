class_name AirModel
extends RefCounted
## The drawn pieces of an air robot, out of `models/<id>.glb`. Every file is opened once; one
## material for all pieces of a kind, so a robot costs one draw call for each piece that moves.

static var _files: Dictionary[StringName, Dictionary] = {}
static var _paint: Dictionary[StringName, ShaderMaterial] = {}


## New nodes on every call, each with its paint on, under the names they have in the model.
static func pieces(id: StringName) -> Dictionary[StringName, MeshInstance3D]:
	var out: Dictionary[StringName, MeshInstance3D] = {}
	for piece: StringName in _open(id):
		out[piece] = one(id, piece)
	return out


## One piece alone, for what is made again and again in a fight: a rocket, a bomb.
static func one(id: StringName, piece: StringName) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = String(piece)
	m.mesh = _open(id)[piece][0]
	m.material_override = material(id)
	return m


## Where a piece rests in the model.
static func at(id: StringName, piece: StringName) -> Transform3D:
	return _open(id)[piece][1]


static func material(id: StringName) -> ShaderMaterial:
	if not _paint.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://robots/air/robot_skin.gdshader")
		m.set_shader_parameter(&"mask", load("res://robots/air/models/%s_mask.png" % id))
		m.set_shader_parameter(&"grime", load("res://robots/air/models/grime.png"))
		_paint[id] = m
	return _paint[id]


## Piece name -> [mesh, place].
static func _open(id: StringName) -> Dictionary:
	if not _files.has(id):
		var root := (load("res://robots/air/models/%s.glb" % id) as PackedScene).instantiate()
		var all := {}
		_walk(root, Transform3D.IDENTITY, all)
		_files[id] = all
		root.free()
	return _files[id]


static func _walk(n: Node, holder: Transform3D, all: Dictionary) -> void:
	var here := holder * (n as Node3D).transform if n is Node3D else holder
	if n is MeshInstance3D:
		all[StringName(n.name)] = [(n as MeshInstance3D).mesh, here]
	for c in n.get_children():
		_walk(c, here, all)
