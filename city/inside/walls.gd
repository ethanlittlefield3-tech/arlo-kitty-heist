class_name InsideWalls extends RefCounted
## Light walls between the rooms: plasterboard, glass, wood, sheet metal. They carry nothing and break
## by the piece: a jab goes through, and so does whoever is thrown at one. Added to the plans of the
## buildings before these are built (CityPlans.all). Every room keeps a way out of 3 m.

const T := preload("res://city/inside/tints.gd")
const DOOR := 3.0
const HIGH := 3.35                    ## over a door

static func add(p: CityPlan) -> void:
	var f: CityFrame = CityFrame.made.get(p.id)
	if f == null or f.p != p: return
	match p.id:
		&"tower": _tower(f)
		&"exchange": _exchange(f)
		&"halden": _halden(f)
		&"garage": _garage(f)
		&"lot9": _lot9(f)

# ---- the pieces

static func board(w: float, h: float, door := 0.0, look: StringName = &"plaster") -> StringName:
	var id := StringName("in_%s_%d_%d_%d" % [look, roundi(w * 100), roundi(h * 100), roundi(door * 100)])
	if CityKit.has(id): return id
	var m := CityMesher.new(); var s := (w - door) / 2
	var bits := [[Vector3(0, h / 2, 0), Vector3(w, h, 0.13)]] if door <= 0.0 else [[Vector3(-door / 2 - s / 2, h / 2, 0), Vector3(s, h, 0.13)], [Vector3(door / 2 + s / 2, h / 2, 0), Vector3(s, h, 0.13)], [Vector3(0, (h + HIGH) / 2, 0), Vector3(door, h - HIGH, 0.13)]]
	for q in bits: m.mat(look).block(q[0], q[1], 0.0)
	m.mat(&"wood", T.WALNUT)
	for q in bits.slice(0, 1 if door <= 0.0 else 2): m.box(Vector3((q[0] as Vector3).x, 0.08, 0), Vector3((q[1] as Vector3).x + 0.01, 0.16, 0.18), 0.0)
	if door > 0.0: for x in [-1.0, 1.0]: m.box(Vector3(x * (door / 2 + 0.05), HIGH / 2, 0), Vector3(0.10, HIGH, 0.19), 0.0)
	var stuff: StringName = {&"plaster": &"plaster", &"wood": &"wood", &"corrugated": &"steel"}.get(look, &"plaster")
	return CityKit.put(m.piece(id, stuff, w * h * 20.0, 40.0 if stuff == &"steel" else 17.0, Vector3i(maxi(2, roundi(w / 1.2)), 3, 1)), &"none")

static func pane(w: float, h: float, door := 0.0) -> StringName:
	var id := StringName("in_glass_%d_%d_%d" % [roundi(w * 100), roundi(h * 100), roundi(door * 100)])
	if CityKit.has(id): return id
	var m := CityMesher.new(); var s := (w - door) / 2
	var bits := [[0.0, w]] if door <= 0.0 else [[-door / 2 - s / 2, s], [door / 2 + s / 2, s]]
	for q in bits:
		m.glass(Color(0.66, 0.76, 0.76)).box(Vector3(q[0], h / 2, 0), Vector3(q[1], h, 0.025), 0.0); m.solid(Vector3(q[0], h / 2, 0), Vector3(q[1], h, 0.1))
		m.mat(&"metal", T.SOOT)
		for i in (roundi(q[1] / 1.5) + 1): m.box(Vector3(q[0] - q[1] / 2 + 0.03 + (q[1] - 0.06) * i / roundi(q[1] / 1.5), h / 2, 0), Vector3(0.05, h, 0.08), 0.0)
		m.box(Vector3(q[0], 0.05, 0), Vector3(q[1], 0.1, 0.09), 0.0)
	if door > 0.0: m.box(Vector3(0, HIGH, 0), Vector3(w, 0.08, 0.09), 0.0)
	return CityKit.put(m.piece(id, &"glass", w * h * 14.0, 1.0, Vector3i(maxi(2, roundi(w / 1.1)), 3, 1)), &"none")

## A wall on one side of a bay, on the floor of level l.
static func _side(f: CityFrame, i: int, l: int, k: int, side: int, piece: StringName, tint := Color.WHITE, glass := false) -> void:
	f.p.add(piece, f.side_xf(i, l, k, side, 0.0, 0.13 if l == 0 else 0.0), CityPart.GLASS if glass else CityPart.PROP, l, f.under(i, l, k), 1, tint)

# ---- the buildings

static func _tower(f: CityFrame) -> void:
	var w := f.bx - 0.95; var h := 4.1
	for i in [0, 4]: _side(f, i, 0, 1, CityFrame.S, board(w, h, DOOR, &"wood"), T.WALNUT * 2.2)
	_side(f, 1, 0, 1, CityFrame.S, board(w, h, 0.0, &"wood"), T.WALNUT * 2.2)
	for l in range(2, 13):
		var paint: Color = [T.CREAM, T.WHITE, T.SKY.lerp(T.WHITE, 0.45), T.WHITE, T.ROSE.lerp(T.WHITE, 0.4)][l % 5]
		for k in 4: for i in 5:
			var a := InsideTower.code(l, i, k)
			if a == "#" or not f.slab.has(Vector3i(i, l, k)): continue
			for side in [CityFrame.E, CityFrame.S]:
				var i2 := i + (1 if side == CityFrame.E else 0); var k2 := k + (1 if side == CityFrame.S else 0); var b := InsideTower.code(l, i2, k2)
				if i2 > 4 or k2 > 3 or b == "#" or not f.slab.has(Vector3i(i2, l, k2)): continue
				var door := DOOR if side == CityFrame.S else 0.0
				if a == "M" or b == "M": _side(f, i, l, k, side, pane(w, h, door), Color.WHITE, true)
				elif a != b and (a in "RPB" or b in "RPB"): _side(f, i, l, k, side, board(w, h, door), paint)
				elif a == "P": _side(f, i, l, k, side, board(w, h, door), paint)

static func _exchange(f: CityFrame) -> void:
	var w := f.bx - 0.9; var h := 4.1; var rail := CityKit.railing(6.0, CityKit.TEAL)
	for i in 6:
		_side(f, i, 1, 0, CityFrame.S, pane(w, h, DOOR if i % 3 == 1 else 0.0), Color.WHITE, true)      # the station's offices look down on the street
		_side(f, i, 1, 3, CityFrame.N, rail)
		for k in [0, 3]: _side(f, i, 3, k, CityFrame.S if k == 0 else CityFrame.N, rail)
	for i in [1, 3]: _side(f, i, 1, 0, CityFrame.E, board(w, h, DOOR), T.TEAL.lerp(T.WHITE, 0.55))
	for i in [1, 3]: for k in [0, 3]: _side(f, i, 6, k, CityFrame.E, board(w, h, DOOR, &"wood"), T.WALNUT * 1.6)
	_side(f, 0, 4, 0, CityFrame.E, board(w, h, DOOR), T.CREAM); _side(f, 4, 4, 0, CityFrame.E, board(w, h, DOOR), T.CREAM)

## In every flat the bath is a small room of its own beside the kitchen, and a wall stands half way.
static func _halden(f: CityFrame) -> void:
	var h := 4.12; var half := board(2.6, h); var cell := board(2.45, h); var short := board(1.15, h)
	for l in range(1, 9): for i in 9:
		if CityHalden.gate(i, l): continue
		var s := 1.0 if (i + l) % 2 == 0 else -1.0; var x := f.mid(i, 0).x; var y := f.ys[l]; var on := f.under(i, l, 0)
		var paint: Color = (T.CLOTH[(i * 3 + l * 2 + 1) % 10] as Color).lerp(T.WHITE, 0.62)
		f.p.add(half, Transform3D(Basis.IDENTITY, Vector3(x - s * 1.4, y, 0.0)), CityPart.PROP, l, on, 1, paint)
		f.p.add(cell, Transform3D(Basis.IDENTITY, Vector3(x - s * 1.62, y, -2.38)), CityPart.PROP, l, on, 1, T.WHITE)
		f.p.add(short, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x - s * 0.42, y, -1.75)), CityPart.PROP, l, on, 1, T.WHITE)

static func _garage(f: CityFrame) -> void:
	var w := f.bx - 0.85; var h := 4.05
	for k in [2, 3, 4]:
		_side(f, 1, 0, k, CityFrame.E, board(w, h, DOOR if k == 3 else 0.0, &"corrugated"), T.TEAL * 1.8)
		_side(f, 3, 0, k, CityFrame.E, board(w, h, DOOR if k == 2 else 0.0, &"corrugated"), T.TEAL * 1.8)
	_side(f, 5, 0, 3, CityFrame.W, pane(w, h, DOOR), Color.WHITE, true); _side(f, 5, 0, 2, CityFrame.W, pane(w, h), Color.WHITE, true); _side(f, 5, 0, 1, CityFrame.S, pane(w, h), Color.WHITE, true)
	for k in [2, 3]: _side(f, 1, 3, k, CityFrame.E, board(w, h, DOOR if k == 2 else 0.0), T.ROSE)
	for i in [2, 3]: _side(f, i, 3, 3, CityFrame.S, board(w, h, DOOR if i == 3 else 0.0), T.OLIVE * 1.8)
	for i in [2, 3]: _side(f, i, 4, 4, CityFrame.N, board(w, h, DOOR if i == 2 else 0.0, &"corrugated"), T.RED * 1.4)

static func _lot9(f: CityFrame) -> void:
	var w := f.bx - 0.8; var raw := Color(0.52, 0.66, 0.60)
	for q in [[0, 1, 0, CityFrame.E, 0.0], [1, 1, 0, CityFrame.S, DOOR], [2, 1, 2, CityFrame.E, DOOR], [0, 2, 3, CityFrame.E, DOOR], [0, 2, 1, CityFrame.S, 0.0], [2, 2, 2, CityFrame.S, DOOR], [1, 3, 0, CityFrame.E, DOOR], [2, 3, 3, CityFrame.E, 0.0], [0, 3, 1, CityFrame.E, DOOR], [0, 4, 2, CityFrame.S, DOOR], [2, 4, 2, CityFrame.E, 0.0]]:
		if f.slab.has(Vector3i(q[0], q[1], q[2])): _side(f, q[0], q[1], q[2], q[3], board(w, 4.1, q[4]), raw)
