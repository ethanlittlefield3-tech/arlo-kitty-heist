class_name InsideRows extends RefCounted
## Many of one thing in one draw call. Rows in use are always the first `n`: taking one out moves the
## last into its place, so nothing has to be hidden.

var mm := MultiMesh.new()
var node := MultiMeshInstance3D.new()
var items := PackedInt32Array()       ## row -> item
var n := 0
var room := 0

func _init(mesh: Mesh, rooms: int, parent: Node, title: String) -> void:
	room = rooms
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = room; mm.visible_instance_count = 0
	items.resize(room)
	node.multimesh = mm; node.name = title
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visible = false
	parent.add_child(node)

## Answers the row, or -1 when there is no room left.
func add(item: int, xf: Transform3D, tint: Color) -> int:
	if n >= room: return -1
	items[n] = item
	mm.set_instance_transform(n, xf); mm.set_instance_color(n, tint)
	n += 1; mm.visible_instance_count = n
	if n == 1: node.visible = true
	return n - 1

## Takes a row out. Answers the item that has it from now on, or -1: that one has to be laid down there
## again with `lay` (asking the rows where it was would mean waiting for the graphics card).
func drop(row: int) -> int:
	n -= 1
	var moved := -1
	if row != n: moved = items[n]; items[row] = moved
	mm.visible_instance_count = n
	if n == 0: node.visible = false
	return moved

func lay(row: int, xf: Transform3D, tint: Color) -> void:
	mm.set_instance_transform(row, xf); mm.set_instance_color(row, tint)
