class_name CityPiece extends Resource
## One kind of piece of the city's kit: how it looks, where it is solid, what it is made of.
## Shared by every part that uses it. See BUILDING-FORMAT.md.

@export var id: StringName
@export var mesh: ArrayMesh
@export var box_xf: Array[Transform3D] = []            ## collision boxes: centre and turn
@export var box_size := PackedVector3Array()           ## collision boxes: full size
@export var stuff: StringName = &"concrete"            ## concrete brick glass steel wood plaster dirt
@export var mass := 1000.0
@export var hp := 100.0                                ## 100 = one good piledriver hit
@export var cut := Vector3i.ONE                        ## chunks along x, y, z when it breaks
@export var seen := 0.0                                ## how far away it is worth drawing, 0 = always
@export var loose := false                             ## a free thing from the start
@export var shadow: StringName = &"box"                ## what the sun sees: box (the blocks in `shade`), own (its mesh), none
@export var shade: Array[Transform3D] = []             ## the blocks it is made of: a unit cube, put in its place
@export var panes := []                                ## windows and railings for the sun: [place of a unit sheet, its bars] (CityShade)
@export var paint := Color(0.34, 0.34, 0.33)           ## its color from afar (linear), for the light it throws back
@export var lamps: Array[Array] = []                   ## what glows on it: [middle, size, color, surface, glow]
