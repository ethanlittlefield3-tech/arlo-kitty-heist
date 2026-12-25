class_name InsideRooms extends RefCounted
## Fills the rooms of one building. Everything is said in the building's own space: x and z on the
## floor of the storey chosen with `storey`, turned with the front towards 0 = +z, PI / 2 = +x.

const S := 0.0
const E := PI / 2
const N := PI
const W := -PI / 2

var inside: CityInside
var f: CityFrame
var h := 0
var base := Transform3D.IDENTITY
var r := RandomNumberGenerator.new()
var y := 0.0                          ## the floor being filled
var top := 4.15                       ## its ceiling, over the floor

func _init(who: CityInside, plan_id: StringName, seed_: int) -> void:
	inside = who; f = CityFrame.made[plan_id]; base = f.p.xf; h = inside.house(plan_id); r.seed = seed_

func storey(l: int) -> void: y = f.ys[l]

## How high the ground lies in here: pavement in the tower and the arcades, asphalt or dirt elsewhere.
func ground(z: float) -> float:
	match f.p.id:
		&"exchange": return CityGround.UP if absf(z) > 8.05 else 0.0
		&"garage", &"lot9": return CityGround.UP + 0.02
	return CityGround.UP

func put(id: StringName, x: float, z: float, turn := 0.0, color := Color.WHITE, up := 0.0) -> int:
	if y == 0.0: up += ground(z)
	return inside.put(id, base * Transform3D(Basis(Vector3.UP, turn), Vector3(x, y + up + InsideKit.kind(id).foot, z)), h, color)

## A little crooked, the way people leave things.
func drop(id: StringName, x: float, z: float, turn := 0.0, color := Color.WHITE, by := 0.25) -> int:
	return put(id, x + r.randf_range(-by, by) * 0.4, z + r.randf_range(-by, by) * 0.4, turn + r.randf_range(-by, by), color)

## On top of another thing; x and z in that thing's own space.
func on(what: int, id: StringName, x := 0.0, z := 0.0, turn := 0.0, color := Color.WHITE) -> int:
	return inside.put(id, inside.at[what] * Transform3D(Basis(Vector3.UP, turn), Vector3(x, inside.kind[what].top + InsideKit.kind(id).foot, z)), h, color, what)

## On a wall: the middle of its back at (x, up, z).
func wall(id: StringName, x: float, up: float, z: float, turn: float, color := Color.WHITE) -> int:
	return inside.put(id, base * Transform3D(Basis(Vector3.UP, turn), Vector3(x, y + up, z)), h, color)

## From the ceiling, or from `up` over the floor.
func hang(id: StringName, x: float, z: float, turn := 0.0, color := Color.WHITE, up := -1.0) -> int:
	return inside.put(id, base * Transform3D(Basis(Vector3.UP, turn), Vector3(x, y + (top if up < 0.0 else up), z)), h, color)

## `n` of a kind side by side, `step` apart, seen from their front.
func line(id: StringName, x: float, z: float, n: int, step: float, turn := 0.0, color := Color.WHITE, loose_ := 0.0) -> void:
	var b := Basis(Vector3.UP, turn)
	for i in n: var p := Vector3(x, 0, z) + b * Vector3((i - (n - 1) * 0.5) * step, 0, 0); drop(id, p.x, p.z, turn, color, loose_)

## A heap of one thing round a point.
func heap(id: StringName, x: float, z: float, n: int, wide: float, color := Color.WHITE) -> void:
	for i in n: var a := TAU * i / n + r.randf(); var d := wide * sqrt((i + 0.6) / n); put(id, x + sin(a) * d, z + cos(a) * d, r.randf() * TAU, color)

func pick(list: Array) -> Variant: return list[r.randi() % list.size()]
func maybe(p: float) -> bool: return r.randf() < p

# ---- groups that come back in more than one building

## A desk somebody works at, the sitter on the side of `turn`.
func desk(x: float, z: float, turn: float, cloth: Color, id: StringName = &"desk") -> int:
	var b := Basis(Vector3.UP, turn); var d := put(id, x, z, turn)
	on(d, &"screen", -0.28 + r.randf_range(-0.06, 0.06), -0.08, r.randf_range(-0.12, 0.12))
	if maybe(0.5): on(d, &"lamp_desk", 0.72, -0.2, r.randf_range(-0.5, 0.5))
	if maybe(0.6): on(d, &"trays", 0.42, 0.1, r.randf_range(-0.2, 0.2))
	var c := Vector3(x, 0, z) + b * Vector3(-0.25, 0, 0.86 + r.randf_range(0.0, 0.25)); put(&"chair", c.x, c.z, turn + PI + r.randf_range(-0.5, 0.5), cloth)
	return d

## Desks back to back with a screen of cloth between them, `n` side by side.
func pod(x: float, z: float, n: int, cloth: Color, along_z := false, id: StringName = &"desk") -> void:
	for i in n:
		var a := (i - (n - 1) * 0.5) * 1.86
		if along_z:
			desk(x + 0.47, z + a, E, cloth, id); desk(x - 0.47, z + a, W, cloth, id); put(&"divider", x, z + a, E, cloth)
		else:
			desk(x + a, z + 0.47, S, cloth, id); desk(x + a, z - 0.47, N, cloth, id); put(&"divider", x + a, z, S, cloth)

## A long table with chairs round it.
func meeting(x: float, z: float, turn: float, cloth: Color) -> void:
	var b := Basis(Vector3.UP, turn); put(&"table_long", x, z, turn)
	for i in 3: for s in [-1.0, 1.0]:
		var p := Vector3(x, 0, z) + b * Vector3((i - 1) * 1.15, 0, s * 1.12); drop(&"chair", p.x, p.z, turn + (PI if s > 0 else 0.0), cloth)

func lounge(x: float, z: float, turn: float, cloth: Color, two := true) -> void:
	var b := Basis(Vector3.UP, turn); var at := func(px: float, pz: float) -> Vector3: return Vector3(x, 0, z) + b * Vector3(px, 0, pz)
	put(&"rug", x, z, turn, cloth.lerp(Color.WHITE, 0.45)); var p: Vector3 = at.call(0.0, 0.0); put(&"table_low", p.x, p.z, turn)
	p = at.call(0.0, -1.35); put(&"sofa", p.x, p.z, turn, cloth)
	if two: p = at.call(0.0, 1.35); put(&"sofa", p.x, p.z, turn + PI, cloth)
	else: p = at.call(-0.8, 1.35); drop(&"armchair", p.x, p.z, turn + PI, cloth); p = at.call(0.9, 1.35); drop(&"armchair", p.x, p.z, turn + PI, cloth)

## A side of the boxing ring; the ring itself is 4.9 m wide, four floors with a side for each edge.
func boxing(x: float, z: float) -> void:
	var f4: Array[int] = []
	for i in 4: f4.append(put(&"ring_floor", x + (1.225 if i % 2 else -1.225), z + (1.225 if i > 1 else -1.225)))
	for q in [[0, 1.075, -1.075, S], [1, 1.075, 1.075, W], [3, -1.075, 1.075, N], [2, -1.075, -1.075, E]]: on(f4[q[0]], &"ring_side", q[1], q[2], q[3])

## The same lamp a few times in a line, `step` apart along x (or along z with `turn` = E).
func lamps(id: StringName, x: float, z: float, n: int, step: float, turn := 0.0, light := Color.WHITE, up := 4.1, each := 0.0) -> void:
	var b := Basis(Vector3.UP, turn)
	for i in n: var p := Vector3(x, 0, z) + b * Vector3((i - (n - 1) * 0.5) * step, 0, 0); hang(id, p.x, p.z, turn + each, light, up)

## A round table and seats.
func cafe_table(x: float, z: float, n: int, color := Color.WHITE) -> void:
	put(&"table_round", x, z); var a := r.randf() * TAU
	for i in n: var q := a + TAU * i / n; drop(&"seat", x + sin(q) * 0.92, z + cos(q) * 0.92, q + PI, color)
