class_name ChunkShade
extends RefCounted
## What the sun sees of everything that is cut up: one plain box for each chunk, a thousand of them
## in a draw call. The chunks themselves have ragged edges, rough insides and steel that no shadow
## shows, and the sun draws everything two to four times: a house that is shot to pieces used to
## cost the card five times as much as the whole street, for good.
## A box is written once, when its piece is cut up. After that the table of chunks says where it is
## and whether it is gone, as for the chunk itself.

const BLOCK := 1024
const EVERYWHERE := AABB(Vector3(-400, -60, -400), Vector3(800, 400, 800))

class Block extends RefCounted:
	var mm := MultiMesh.new()
	var node := MultiMeshInstance3D.new()
	var buf := PackedFloat32Array()
	var top := 0                 # boxes in use: from the first one to here
	var dirty := false

var _blocks: Array[Block] = []
var _new := 8                    # pictures in which the first block is drawn although it is empty

static var _cube: ArrayMesh

## Everything is made here, behind the loading cover: `rows` is the most chunks there can be.
func make(rows: int, under: Node) -> void:
	while _blocks.size() * BLOCK < rows:
		var b := Block.new()
		b.buf.resize(BLOCK * 16)
		b.mm.transform_format = MultiMesh.TRANSFORM_3D
		b.mm.use_custom_data = true
		b.mm.mesh = _box()
		b.mm.custom_aabb = EVERYWHERE
		b.mm.instance_count = BLOCK
		b.mm.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
		b.mm.buffer = b.buf
		b.mm.visible_instance_count = 1
		b.node.multimesh = b.mm
		b.node.top_level = true
		b.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		b.node.custom_aabb = EVERYWHERE
		b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		b.node.visible = _blocks.is_empty()
		under.add_child(b.node)
		_blocks.append(b)

## The chunks of a piece that has just been cut up; `first` is its first row in the table.
func put(k: WreckPiece, t: Transform3D, first: int) -> void:
	for c in k.n:
		var i := first + c
		var b := _blocks[i / BLOCK]
		var o := (i % BLOCK) * 16
		var h := k.half[c] * 2.0
		var x := t.basis.x * h.x
		var y := t.basis.y * h.y
		var z := t.basis.z * h.z
		var at := t * k.mid[c]
		var buf := b.buf
		buf[o] = x.x; buf[o + 1] = y.x; buf[o + 2] = z.x; buf[o + 3] = at.x
		buf[o + 4] = x.y; buf[o + 5] = y.y; buf[o + 6] = z.y; buf[o + 7] = at.y
		buf[o + 8] = x.z; buf[o + 9] = y.z; buf[o + 10] = z.z; buf[o + 11] = at.z
		buf[o + 12] = i; buf[o + 13] = 1.0 if k.casts or not k.shade.is_empty() else 2.0
		b.buf = buf
		b.top = maxi(b.top, i % BLOCK + 1)
		b.dirty = true

## Once a picture: what is new goes to the card.
func hand_over() -> void:
	for b in _blocks:
		if b.dirty:
			b.dirty = false
			b.mm.buffer = b.buf
			b.mm.visible_instance_count = b.top
			b.node.visible = true
	if _new > 0:
		_new -= 1
		_blocks[0].node.visible = _new > 0 or _blocks[0].top > 0

static func _box() -> ArrayMesh:
	if _cube:
		return _cube
	var from := BoxMesh.new().get_mesh_arrays()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	for i in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		a[i] = from[i]
	_cube = ArrayMesh.new()
	_cube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new()
	m.shader = load("res://destruction/shaders/chunk_shade.gdshader")
	_cube.surface_set_material(0, m)
	return _cube
