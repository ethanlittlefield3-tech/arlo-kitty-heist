class_name InsideMaker extends CityMesher
## The city's mesher with what a thing in a room needs on top: plain boxes for its look from afar
## (`far`), and `done`, which makes the kind. Front towards +z. Origin: the middle of its foot;
## for what hangs its highest point; for what sits on a wall the middle of its back.

## What each surface looks like from afar, times the tint: the average of its texture.
const FLAT := {
	&"concrete": Color(0.34, 0.35, 0.34), &"board": Color(0.28, 0.29, 0.30), &"plaster": Color(0.60, 0.58, 0.54), &"brick": Color(0.22, 0.08, 0.05), &"stone": Color(0.47, 0.39, 0.28),
	&"metal": Color(0.60, 0.60, 0.60), &"steel": Color(0.32, 0.33, 0.34), &"rust": Color(0.11, 0.03, 0.01), &"corrugated": Color(0.49, 0.50, 0.48), &"asphalt": Color(0.05, 0.04, 0.04),
	&"paving": Color(0.22, 0.23, 0.22), &"gravel": Color(0.08, 0.07, 0.06), &"tiles": Color(0.42, 0.39, 0.33), &"wood": Color(0.27, 0.13, 0.05), &"carpet": Color(0.28, 0.27, 0.28),
	&"rubble": Color(0.30, 0.28, 0.24), &"dirt": Color(0.12, 0.08, 0.04), &"roof": Color(0.08, 0.07, 0.07), &"leaves": Color(0.36, 0.32, 0.14), &"tread": Color(0.14, 0.15, 0.15),
}
const WHITE := 0.60                   ## the plain box is painted plaster: its own average
const SHINES := 0.6                   ## Light times area from which a lamp lights more than itself.

var stand: Array[Transform3D] = []
var stand_tint := PackedColorArray()
var round_: Array = []                ## [Shape3D, Transform3D]: what is not a box
var _lit: Array = []                  # its lamp, given by hand

func far(c: Vector3, s: Vector3, turn := Basis.IDENTITY) -> InsideMaker:
	stand.append(xf * Transform3D(turn.scaled_local(s), c))
	var name_: StringName = LAYER.find_key(int(fmod(_layer, 32.0)))
	var f: Color = FLAT.get(name_, Color(0.5, 0.5, 0.5)); var g := 1.0 + _glow * 1.5
	stand_tint.append(Color(f.r * _col.r * g / WHITE, f.g * _col.g * g / WHITE, f.b * _col.b * g / WHITE))
	return self

## A box that is seen from near and far and is solid.
func lump(c: Vector3, s: Vector3, bevel := 0.02) -> InsideMaker:
	box(c, s, bevel); solid(c, s); far(c, s)
	return self

func ball(c: Vector3, r: float) -> InsideMaker:
	var s := SphereShape3D.new(); s.radius = r; round_.append([s, xf * Transform3D(Basis.IDENTITY, c)])
	return self

## A solid roller or can: its axis along y, turned by `turn`.
func can(c: Vector3, r: float, h: float, turn := Basis.IDENTITY) -> InsideMaker:
	var s := CylinderShape3D.new(); s.radius = r; s.height = h; round_.append([s, xf * Transform3D(turn, c)])
	return self

## Four legs under a plate.
func legs(w: float, d: float, h: float, t := 0.05) -> InsideMaker:
	for x in [-1.0, 1.0]: for z in [-1.0, 1.0]: box(Vector3(x * (w - t) / 2, h / 2, z * (d - t) / 2), Vector3(t, h, t), 0.0)
	return self

## How much light it throws (light times area), and from where: for lamps whose bulb is too small to
## say so by itself. A paper lantern is about 3, a chandelier 8.
func shine(much: float, color: Color, c: Vector3, s: Vector3) -> InsideMaker:
	var k := much / maxf(s.x * s.y + s.y * s.z + s.z * s.x, 0.0001)
	_lit = [c, s, Color(color.r * k, color.g * k, color.b * k)]
	return self

## Everything that glows on it, as one lamp for the light volume. Empty when it is too weak to see by.
func _shine() -> Array:
	if not _lit.is_empty(): return _lit
	if lamps.is_empty(): return []
	var all := AABB(); var sum := Color(0, 0, 0)
	for l in lamps:
		var s: Vector3 = l[1]; var c: Color = (l[2] as Color) * LightVolume.SURFACE[l[3]] * (l[4] as float * 2.2 * (s.x * s.y + s.y * s.z + s.z * s.x))
		all = AABB(l[0] - s / 2, s) if sum.a == 0.0 else all.merge(AABB(l[0] - s / 2, s)); sum += Color(c.r, c.g, c.b, 1.0)
	if maxf(sum.r, maxf(sum.g, sum.b)) < SHINES: return []
	var a := all.size; var light := sum / maxf(a.x * a.y + a.y * a.z + a.z * a.x, 0.0001)
	return [all.get_center(), a, Color(light.r, light.g, light.b)]

func done(id: StringName, stuff: StringName, mass: float, hp: float, snap: float, more := {}) -> InsideKind:
	var k := InsideKind.new()
	k.id = id; k.mesh = mesh(); k.stuff = stuff; k.mass = mass; k.hp = hp; k.snap = snap
	k.stand = stand; k.stand_tint = stand_tint; k.lamp = _shine()
	var all := AABB(); var first := true
	for i in box_size.size():
		var s := BoxShape3D.new(); s.size = box_size[i]; s.margin = 0.01
		k.shapes.append([s, box_xf[i]])
		var b: AABB = box_xf[i] * AABB(-box_size[i] / 2, box_size[i])
		all = b if first else all.merge(b); first = false
	for q in round_:
		var h: Vector3 = Vector3.ONE * q[0].radius if q[0] is SphereShape3D else Vector3(q[0].radius, q[0].height / 2, q[0].radius)
		var b: AABB = (q[1] as Transform3D) * AABB(-h, h * 2)
		k.shapes.append(q); all = b if first else all.merge(b); first = false
	if first: all = k.mesh.get_aabb() if k.mesh.get_surface_count() > 0 else AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2)
	k.half = all.size / 2; k.radius = maxf(0.15, k.half.length() * 0.85); k.top = all.end.y; k.foot = maxf(0.0, -all.position.y) if all.position.y < -0.02 else 0.0
	var long := [k.half.x, k.half.y, k.half.z]; long.sort(); k.girth = clampf(long[1], 0.3, 2.2)
	k.casts = not stand.is_empty() and long[2] > 0.26
	for key: String in more: k.set(key, more[key])
	return InsideKit.keep(k)
