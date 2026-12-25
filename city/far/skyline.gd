class_name CitySkyline extends RefCounted
## The houses beyond the field: boxes put together, drawn by far.gdshader. Each lot throws its own
## dice, so a change to one house leaves all the others as they were.

enum { HOLES, RIBS, BANDS, PAIRS, GLASS, BALCONIES, GRID, BRACED, PLAIN, MAST }

const BRICK := [Color(0.34, 0.13, 0.075), Color(0.27, 0.10, 0.06), Color(0.40, 0.23, 0.13), Color(0.22, 0.13, 0.10), Color(0.44, 0.34, 0.23)]
const STONE := [Color(0.46, 0.41, 0.33), Color(0.40, 0.38, 0.35), Color(0.52, 0.45, 0.35), Color(0.30, 0.29, 0.28)]
const BETON := [Color(0.36, 0.36, 0.35), Color(0.52, 0.51, 0.49), Color(0.27, 0.23, 0.19), Color(0.44, 0.40, 0.35)]
const PLASTER := [Color(0.54, 0.48, 0.40), Color(0.45, 0.30, 0.20), Color(0.34, 0.39, 0.40), Color(0.56, 0.54, 0.50)]
const PANES := [Color(0.30, 0.42, 0.50), Color(0.26, 0.38, 0.36), Color(0.44, 0.35, 0.24), Color(0.20, 0.24, 0.29), Color(0.38, 0.46, 0.52)]
const CLOTHES := {HOLES: BRICK, RIBS: STONE, BANDS: BETON, PAIRS: STONE, GLASS: PANES, BALCONIES: PLASTER, GRID: BETON, BRACED: PANES}

var at: Array[Transform3D] = []
var tints: Array[Color] = []
var looks: Array[Color] = []
var tanks: Array[Transform3D] = []       ## water tanks on the older roofs
var r := RandomNumberGenerator.new()
var _dusk := 0.0                          ## how high the shadow of the houses in front reaches, in metres

func box(p: Vector3, s: Vector3, tint: Color, kind: int, bay := 3.0, high := 3.6, glass := 0.6) -> void:
	at.append(Transform3D(Basis.IDENTITY.scaled(s), p)); tints.append(Color(tint.r, tint.g, tint.b, clampf(_dusk / 100.0, 0.0, 1.0)))
	looks.append(Color(kind + r.randf() * 0.998, bay, high, glass))

## A lot, 35 x 34 m, `o` its middle. `near`: in the first row, right behind the field.
func lot(o: Vector2, near := false) -> void:
	r.seed = hash(Vector2i(o)); var dist := o.length()
	if not near and r.randf() < 0.08: return
	var low := o.x < -60.0                                           # the sun needs its place
	_dusk = 0.0 if near or dist > 420.0 else (r.randf_range(9.0, 24.0) if not low else 7.0)
	var what := r.randf(); var w := r.randf_range(26.0, 32.0); var d := r.randf_range(25.0, 29.0 if near else 32.0); var c := Vector3(o.x, 0, o.y)
	if not low and dist > 285.0 and what > 0.76: _tall(c, w, d, r.randf_range(80.0, 168.0))
	elif not low and dist > 200.0 and what > 0.42: _mid(c, w, d, r.randf_range(34.0, 76.0))
	elif dist < 330.0 and what > 0.16: _row(c, w, d, near, 22.0 if low else 34.0)
	else: _low(c, w, d, r.randf_range(14.0, 22.0 if low else 34.0), dist)

func _tone(kind: int) -> Color:
	var some: Array = CLOTHES[kind]; var c: Color = some[r.randi() % some.size()]; return c * r.randf_range(0.88, 1.12)

func _floors(h: float, high: float) -> float: return roundf(h / high) * high

## One plain house.
func _low(c: Vector3, w: float, d: float, h: float, dist: float) -> void:
	var kind: int = [HOLES, BANDS, PAIRS, BALCONIES, GRID, RIBS, HOLES][r.randi() % 7]; var high := r.randf_range(3.2, 4.0)
	_house(c, w, d, _floors(h, high) + 5.0 + 1.0, kind, _tone(kind), high, dist)

## Two or three narrow houses side by side, along the street that shows more of them.
func _row(c: Vector3, w: float, d: float, near: bool, most: float) -> void:
	var along_x := r.randf() < 0.5 if not near else absf(c.z) > absf(c.x); var whole := w if along_x else d; var n := 2 + r.randi() % 2; var from := -whole * 0.5; var was := -1
	for i in n:
		var part := whole / n * r.randf_range(0.86, 1.14) if i < n - 1 else whole * 0.5 - from
		var kind: int = [HOLES, PAIRS, BALCONIES, BANDS, HOLES, GRID, RIBS][r.randi() % 7]
		if kind == was: kind = PAIRS if was == HOLES else HOLES
		was = kind; var high := r.randf_range(3.1, 3.9); var h := _floors(r.randf_range(13.0, most), high) + 6.0; var mid := from + part * 0.5; from += part
		var back := r.randf_range(0.0, 1.6)                              # some stand a step back from the street
		if along_x: _house(c + Vector3(mid, 0, 0), part - 0.05, d - back, h, kind, _tone(kind), high, 0.0)
		else: _house(c + Vector3(0, 0, mid), w - back, part - 0.05, h, kind, _tone(kind), high, 0.0)

func _house(c: Vector3, w: float, d: float, h: float, kind: int, tone: Color, high: float, dist: float) -> void:
	var glass := r.randf_range(0.42, 0.68); var bay := r.randf_range(2.2, 3.4) if kind != BALCONIES else r.randf_range(4.2, 6.0)
	if kind == GRID: bay = r.randf_range(4.0, 5.5)
	box(c, Vector3(w, h, d), tone, kind, bay, high, glass)
	if dist > 300.0: return
	if kind in [HOLES, PAIRS]:                                        # an old house: a cornice, a ledge over the shops, a tank
		box(c + Vector3(0, h - 1.5, 0), Vector3(w + 1.1, 0.55, d + 1.1), tone * 1.25, PLAIN); box(c + Vector3(0, 4.75, 0), Vector3(w + 0.5, 0.4, d + 0.5), tone * 1.2, PLAIN)
		if r.randf() < 0.45: tanks.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), c + Vector3(r.randf_range(-0.28, 0.28) * w, h, r.randf_range(-0.28, 0.28) * d)))
	elif kind == BALCONIES and r.randf() < 0.7: box(c + Vector3(0, h - 2.2, 0), Vector3(w + 1.6, 0.35, d + 1.6), tone * 1.15, PLAIN)
	_roof(c + Vector3(0, h, 0), w, d, tone)

## Lift house, plant and boxes on a roof.
func _roof(c: Vector3, w: float, d: float, tone: Color) -> void:
	var lift := Vector3(r.randf_range(3.0, 5.0), r.randf_range(2.6, 4.4), r.randf_range(3.0, 6.0))
	box(c + Vector3(r.randf_range(-0.2, 0.2) * w, 0, r.randf_range(-0.2, 0.2) * d), lift, tone * 0.85, PLAIN)
	for i in 1 + r.randi() % 4: box(c + Vector3(r.randf_range(-0.38, 0.38) * w, 0, r.randf_range(-0.38, 0.38) * d), Vector3(r.randf_range(1.2, 2.6), r.randf_range(0.9, 1.8), r.randf_range(1.2, 3.4)), Color(0.34, 0.35, 0.36) * r.randf_range(0.6, 1.3), PLAIN)
	if r.randf() < 0.3: box(c + Vector3(r.randf_range(-0.3, 0.3) * w, 0, r.randf_range(-0.3, 0.3) * d), Vector3(0.14, r.randf_range(5, 11), 0.14), Color(0.2, 0.2, 0.2), PLAIN)

## An office house: a broad foot, a narrower body, or a body with its lift tower standing out of it.
func _mid(c: Vector3, w: float, d: float, h: float) -> void:
	var kind: int = [RIBS, BANDS, GRID, GLASS, HOLES, GLASS, RIBS][r.randi() % 7]; var tone := _tone(kind); var high := r.randf_range(3.5, 4.1); var bay := r.randf_range(1.7, 3.0) if kind != GRID else r.randf_range(4.0, 6.0); var glass := r.randf_range(0.5, 0.72)
	var foot := _floors(r.randf_range(8, 17), high) + 5.0; var how := r.randi() % 3; var body := _floors(h, high)
	if how == 0:                                                     # foot and body
		var base := GRID if kind == GLASS else kind; box(c, Vector3(w, foot, d), tone if base == kind else _tone(base), base, bay, high, glass)
		var a := r.randf_range(0.62, 0.8); box(c + Vector3(0, foot, 0), Vector3(w * a, body, d * a), tone, kind, bay, high, glass); _roof(c + Vector3(0, foot + body, 0), w * a, d * a, tone)
	elif how == 1:                                                   # a lift tower at one side
		box(c, Vector3(w * 0.86, body, d), tone, kind, bay, high, glass); var s := -1.0 if r.randf() < 0.5 else 1.0
		box(c + Vector3(s * w * 0.40, 0, 0), Vector3(w * 0.22, body + 6.0, d * 0.42), tone * (0.8 if kind != GLASS else 1.0) if kind != GLASS else Color(0.36, 0.34, 0.31), PLAIN); _roof(c + Vector3(0, body, 0), w * 0.7, d * 0.9, tone)
	else:                                                            # two steps back towards the top
		box(c, Vector3(w, foot + body * 0.45, d), tone, kind, bay, high, glass); box(c + Vector3(0, foot + body * 0.45, 0), Vector3(w * 0.8, body * 0.35, d * 0.8), tone, kind, bay, high, glass)
		var top := foot + body * 0.8; box(c + Vector3(0, top, 0), Vector3(w * 0.56, body * 0.2, d * 0.56), tone, kind, bay, high, glass); _roof(c + Vector3(0, top + body * 0.2, 0), w * 0.5, d * 0.5, tone)

## A tower that the skyline is known by.
func _tall(c: Vector3, w: float, d: float, h: float) -> void:
	var how := r.randi() % 5; var high := r.randf_range(3.7, 4.2); h = _floors(h, high)
	if how == 0:                                                     # stone, stepping in, with a spire
		var tone := _tone(RIBS); var y := 0.0
		for q in [[1.0, 0.34], [0.80, 0.30], [0.62, 0.22], [0.40, 0.14]]: box(c + Vector3(0, y, 0), Vector3(w * q[0], h * q[1], d * q[0]), tone, RIBS, 2.0, high, 0.55); y += h * q[1]
		box(c + Vector3(0, y, 0), Vector3(w * 0.16, h * 0.06, d * 0.16), tone, PLAIN); box(c + Vector3(0, y, 0), Vector3(0.7, h * 0.22, 0.7), Color(0.3, 0.3, 0.32), MAST)
	elif how == 1:                                                   # glass, two halves of different height
		var tone := _tone(GLASS); var g := Vector3(w * 0.40, h, d * 0.80)
		box(c + Vector3(-w * 0.20, 0, 0), g, tone, GLASS, 1.6, high); box(c + Vector3(w * 0.21, 0, d * 0.06), Vector3(w * 0.38, h * r.randf_range(0.72, 0.9), d * 0.72), tone, GLASS, 1.6, high)
		box(c + Vector3(-w * 0.20, h, 0), Vector3(w * 0.3, 5.0, d * 0.5), Color(0.2, 0.21, 0.23), PLAIN); box(c + Vector3(-w * 0.26, h, 0), Vector3(0.5, h * 0.14, 0.5), Color(0.3, 0.3, 0.32), MAST)
	elif how == 2:                                                   # dark glass with crosses of steel
		box(c, Vector3(w * 0.82, h, d * 0.82), Color(0.17, 0.20, 0.24), BRACED, 1.7, high); box(c + Vector3(0, h, 0), Vector3(w * 0.6, 7.0, d * 0.6), Color(0.08, 0.085, 0.095), PLAIN)
		for s in [-1.0, 1.0]: box(c + Vector3(s * w * 0.16, h, 0), Vector3(0.7, h * 0.2, 0.7), Color(0.35, 0.35, 0.36), MAST)
	elif how == 3:                                                   # a white grid on a dark foot
		var tone := Color(0.58, 0.57, 0.54); box(c, Vector3(w, 14.0, d), Color(0.16, 0.15, 0.14), GRID, 5.0, 4.4); box(c + Vector3(0, 14.0, 0), Vector3(w * 0.72, h, d * 0.72), tone, GRID, r.randf_range(2.6, 4.0), high); box(c + Vector3(0, 14.0 + h, 0), Vector3(w * 0.5, 6.0, d * 0.5), tone * 0.6, PLAIN)
		box(c + Vector3(w * 0.1, 20.0 + h, 0), Vector3(0.5, 16.0, 0.5), Color(0.3, 0.3, 0.32), MAST)
	else:                                                            # glass with a stone back, a slanting row of tops
		var tone := _tone(GLASS); var back: Color = STONE[r.randi() % STONE.size()]; box(c + Vector3(0, 0, -d * 0.36), Vector3(w * 0.66, h + 9.0, d * 0.16), back, PLAIN)
		for i in 3: box(c + Vector3((i - 1) * w * 0.27, 0, d * 0.02), Vector3(w * 0.26, h * (1.0 - 0.11 * i), d * 0.62), tone, GLASS, 1.5, high)
		box(c + Vector3(0, h + 9.0, -d * 0.36), Vector3(0.6, 20.0, 0.6), Color(0.3, 0.3, 0.32), MAST)
