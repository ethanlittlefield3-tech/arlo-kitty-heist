class_name RobotModel
extends RefCounted
## Reads a robot's model (a GLB from the Blender kit) as separate pieces by name, and dresses them
## in the robots' shared paint. Each file is read once.

const SKIN := "res://robots/air/robot_skin.gdshader"
const GRIME := "res://robots/air/models/grime.png"

static var _read: Dictionary[String, Dictionary] = {}
static var _paint: Dictionary[String, ShaderMaterial] = {}


## Name of the piece -> { mesh, at }: `at` is its hinge in the robot's own space.
static func pieces(path: String) -> Dictionary:
	if not _read.has(path):
		var out := {}
		var scene := (load(path) as PackedScene).instantiate()
		_collect(scene, Transform3D.IDENTITY, out)
		scene.free()
		_read[path] = out
	return _read[path]


## The paint for a model: one material for all its pieces.
static func paint(path: String) -> ShaderMaterial:
	if not _paint.has(path):
		var m := ShaderMaterial.new()
		m.shader = load(SKIN)
		m.set_shader_parameter(&"grime", load(GRIME))
		var mask := path.get_basename() + "_mask.png"
		if ResourceLoader.exists(mask):
			m.set_shader_parameter(&"mask", load(mask))
		_paint[path] = m
	return _paint[path]


## One piece, painted, ready to be a child of a `RobotPart`.
static func look(path: String, piece: StringName) -> MeshInstance3D:
	var p: Dictionary = pieces(path).get(piece, {})
	if p.is_empty():
		push_warning("%s has no piece '%s'" % [path, piece])
		return MeshInstance3D.new()
	var n := MeshInstance3D.new()
	n.name = String(piece)
	n.mesh = p.mesh
	n.material_override = paint(path)
	return n


## Where the hinge of a piece is, in the robot's own space.
static func at(path: String, piece: StringName) -> Vector3:
	return pieces(path)[piece].at if pieces(path).has(piece) else Vector3.ZERO


## A collision shape that wraps a piece.
static func wrap(path: String, piece: StringName) -> ConvexPolygonShape3D:
	var p: Dictionary = pieces(path)[piece]
	if not p.has("shape"):
		p.shape = (p.mesh as Mesh).create_convex_shape(true, true)
	return p.shape


static func _collect(n: Node, xf: Transform3D, out: Dictionary) -> void:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D:
		out[StringName(n.name)] = { mesh = n.mesh, at = here.origin }
	for c in n.get_children():
		_collect(c, here, out)
