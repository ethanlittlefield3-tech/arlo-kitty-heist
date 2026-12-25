class_name CityPart extends RefCounted
## One part of a building: which piece, where, and what carries it.

enum { COLUMN, BEAM, SLAB, WALL, GLASS, CORE, STAIR, TRIM, PROP }

var piece: StringName
var xf: Transform3D
var role := PROP
var level := 0
var on := PackedInt32Array()      ## the parts that carry it; empty = stands on the ground
var need := 1                     ## how many of them have to stand
var tint := Color.WHITE
var tag: StringName = &""
