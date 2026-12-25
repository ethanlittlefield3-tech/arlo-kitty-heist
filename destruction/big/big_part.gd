class_name BigPart
extends RefCounted
## One part of a big thing (a mast section, a tank, a train car's body): its look, its boxes, what
## it weighs and how much it takes. Data only; `BigBody` makes a set of them live.

var n := 0                                ## Number, unique inside one thing.
var tag: StringName = &""                 ## mast, slew, jib, counterweight, leg, tank, ...
var xf := Transform3D.IDENTITY            ## Its place in the body it is on.
var mesh: Mesh
var box_xf: Array[Transform3D] = []       ## Collision boxes, in the part's own space.
var box_size := PackedVector3Array()
var mass := 500.0
var hp := 300.0                           ## 100 = one good piledriver hit.
var max_hp := 300.0
var links := PackedInt32Array()           ## Numbers of the parts it is bolted to.
var grounded := false                     ## Stands on the ground by itself.
var tint := Color.WHITE
var holder: WeakRef                       ## The BigBody it is on now.

static func make(a_n: int, a_tag: StringName, a_mesh: Mesh, a_xf: Transform3D, kg: float, a_hp: float) -> BigPart:
	var p := BigPart.new()
	p.n = a_n
	p.tag = a_tag
	p.mesh = a_mesh
	p.xf = a_xf
	p.mass = kg
	p.hp = a_hp
	p.max_hp = a_hp
	return p

func box(size: Vector3, at := Vector3.ZERO, turn := Basis.IDENTITY) -> BigPart:
	box_xf.append(Transform3D(turn, at))
	box_size.append(size)
	return self

func link(other: BigPart) -> BigPart:
	if other and not links.has(other.n):
		links.append(other.n)
		other.links.append(n)
	return self

## The body it is on now, or null.
func body() -> BigBody:
	return holder.get_ref() if holder else null

## A point of the part (in the part's own space) in the world.
func world(at: Vector3) -> Vector3:
	var b := body()
	return b.global_transform * (xf * at) if b else at

## Middle of its boxes, in its own space.
func middle() -> Vector3:
	var sum := Vector3.ZERO
	var kg := 0.0
	for i in box_xf.size():
		var v := box_size[i].x * box_size[i].y * box_size[i].z
		sum += box_xf[i].origin * v
		kg += v
	return sum / kg if kg > 0.0 else Vector3.ZERO

## How far a point (in the body's space) is from its boxes: 0 inside.
func distance_to(at: Vector3) -> float:
	var q := xf.affine_inverse() * at
	var best := INF
	for i in box_xf.size():
		var l := (box_xf[i].affine_inverse() * q).abs() - box_size[i] * 0.5
		best = minf(best, l.max(Vector3.ZERO).length())
	return best
