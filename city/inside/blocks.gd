class_name InsideBlocks extends RefCounted
## Plain boxes, all in one draw call, lent out in blocks: one block for a thing that is made of one to
## a few boxes. Used for what things look like from afar and for the shadows of what is near.

const HIDDEN := Transform3D(Basis(Vector3(0.001, 0, 0), Vector3(0, 0.001, 0), Vector3(0, 0, 0.001)), Vector3(0, -400, 0))

var mm := MultiMesh.new()
var node := MultiMeshInstance3D.new()
var used := 0                         ## boxes in use
var _end := 0                         # boxes ever lent out: so many are drawn
var _free := {}                       # how many in a row -> where such blocks are free

func _init(mesh: Mesh, rooms: int, area: AABB, colors: bool, parent: Node, title: String) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = colors; mm.mesh = mesh
	mm.instance_count = rooms; mm.visible_instance_count = 0; mm.custom_aabb = area
	node.multimesh = mm; node.name = title; node.custom_aabb = area
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)

## Answers the first of `n` boxes in a row, or -1 when there are none left.
func take(n: int) -> int:
	var free: Array = _free.get_or_add(n, [])
	var first := -1
	if not free.is_empty(): first = free.pop_back()
	elif _end + n <= mm.instance_count: first = _end; _end += n; mm.visible_instance_count = _end
	if first >= 0: used += n
	return first

func give(first: int, n: int) -> void:
	for q in n: mm.set_instance_transform(first + q, HIDDEN)
	(_free[n] as Array).append(first); used -= n
	if used == 0: _free.clear(); _end = 0; mm.visible_instance_count = 0

func lay(first: int, boxes: Array[Transform3D], at: Transform3D) -> void:
	for b in boxes: mm.set_instance_transform(first, at * b); first += 1

func paint(first: int, colors: PackedColorArray, tint: Color) -> void:
	for c in colors: mm.set_instance_color(first, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, 0.0)); first += 1
