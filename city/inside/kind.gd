class_name InsideKind extends RefCounted
## One kind of thing that stands, hangs or lies in a room: how it looks, what it weighs, how it
## breaks, and what it does when it does. Made once by InsideMaker, shared by every one of them.

enum { FLOOR, TOP, WALL, CEILING }    ## what holds it: the floor, another thing, a wall, the ceiling

var id: StringName
var mesh: ArrayMesh
var mass := 20.0
var hp := 10.0                        ## points of a Hit it takes (100 = one good piledriver hit)
var snap := 8.0                       ## m/s: what stops it harder than this breaks it. INF: only dents
var stuff: StringName = &"wood"       ## wood metal glass plaster concrete ...: sound and chips
var hold := FLOOR
var shapes: Array = []                ## [Shape3D, Transform3D]
var stand: Array[Transform3D] = []    ## plain boxes (a unit cube each): its look from afar and its shadow
var stand_tint := PackedColorArray()
var bits: Array = []                  ## what it breaks into: [kind, Transform3D]
var act: StringName = &""             ## what happens when it breaks: see InsideActs
var reach := 0.0                      ## how far that goes, m
var cling := 1.6                      ## m/s a push has to give it before it comes off its wall or ceiling
var bounce := 0.05
var grip := 0.7                       ## friction
var ghost := false                    ## only to look at: a rug, papers. Never a body
var is_bit := false                   ## a piece of something else: cleaned up after a while
var top := 0.0                        ## height of its upper side, for what stands on it
var foot := 0.0                       ## how far its origin is over its lowest point (boxes, a mattress)
var half := Vector3.ONE * 0.3         ## half its size, and
var radius := 0.4                     ## the ball round it: the gadgets ask for both
var girth := 0.4                      ## half as wide as it is, the way it goes through a wall
var casts := true                     ## big enough for a shadow
var lamp: Array = []                  ## what glows on it as one lamp: [middle, size, light], for the light volume
var room := 0                         ## how many can be drawn at once
