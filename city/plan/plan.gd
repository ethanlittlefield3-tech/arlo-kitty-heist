class_name CityPlan extends RefCounted
## A building as data: nothing here is in the scene yet.

var id: StringName
var title := ""
var xf := Transform3D.IDENTITY    ## where it stands in the world
var parts: Array[CityPart] = []
var bounds := AABB()              ## in its own space
var storey_h := 4.6
var bay := Vector2(7, 7)
var marks: Dictionary = {}        ## name -> Vector3 in its own space
var nodes: Array[Dictionary] = [] ## {part: int, node: Callable, xf: Transform3D}: lamps, signs, steam that belong to a part
var insides: Array[AABB] = []     ## rooms, for sound and light

func add(piece: StringName, at: Transform3D, role: int, level := 0, on := PackedInt32Array(), need := 1, tint := Color.WHITE, tag: StringName = &"") -> int:
	assert(CityKit.has(piece), "no such piece: " + piece)
	var p := CityPart.new()
	p.piece = piece; p.xf = at; p.role = role; p.level = level; p.on = on
	p.need = 0 if on.is_empty() else mini(need, on.size())
	p.tint = tint; p.tag = tag
	parts.append(p)
	return parts.size() - 1

func measure() -> void:
	var first := true
	for p in parts:
		var b: AABB = p.xf * CityKit.piece(p.piece).mesh.get_aabb()
		bounds = b if first else bounds.merge(b)
		first = false
