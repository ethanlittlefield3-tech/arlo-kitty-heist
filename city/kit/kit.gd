class_name CityKit extends RefCounted
## Every kind of piece the city is built from, made the first time somebody asks for it.

static var _p := {}

static func has(id: StringName) -> bool: return _p.has(id)
static func piece(id: StringName) -> CityPiece: return _p[id]
static func all() -> Array: return _p.values()
## `shadow`: what the sun sees of it: box (its blocks), own (its mesh), none. Left out, the mesher says.
static func put(p: CityPiece, shadow: StringName = &"") -> StringName:
	if shadow != &"": p.shadow = shadow
	_p[p.id] = p
	return p.id

# ---- tints (multiplied into the surface's own color)
const PALE := Color(1.0, 0.985, 0.955)
const WARM := Color(0.93, 0.89, 0.835)
const COOL := Color(0.80, 0.86, 0.92)
const DIM := Color(0.60, 0.60, 0.61)
const DARK := Color(0.20, 0.20, 0.21)
const BRONZE := Color(0.30, 0.22, 0.15)
const TEAL := Color(0.20, 0.42, 0.42)
const OCHRE := Color(0.86, 0.55, 0.16)
const SAFETY := Color(1.0, 0.66, 0.08)
const SIGNAL := Color(0.90, 0.28, 0.10)
const LAMP := Color(1.0, 0.86, 0.66)

static func _n(v: float) -> String: return str(roundi(v * 100))

# ---- frame

## A pillar standing on y = 0.
static func column(h: float, w := 0.9, d := 0.9, look: StringName = &"concrete", tint := PALE, band := Color(0, 0, 0, 0)) -> StringName:
	var id := StringName("col_%s_%s_%s_%s_%s%s" % [look, _n(h), _n(w), _n(d), tint.to_html(false), "" if band.a == 0.0 else band.to_html(false)])
	if has(id): return id
	var m := CityMesher.new()
	m.mat(look, tint).block(Vector3(0, h / 2, 0), Vector3(w, h, d), 0.06)
	if band.a > 0.0:
		m.mat(&"metal", band).box(Vector3(0, 0.75, 0), Vector3(w + 0.03, 1.1, d + 0.03), 0.05)
		m.mat(&"metal", DARK).box(Vector3(0, 1.34, 0), Vector3(w + 0.03, 0.12, d + 0.03), 0.0)
	return put(m.piece(id, &"concrete", 2400.0 * w * d * h * 0.5, 300.0, Vector3i(1, maxi(1, roundi(h / 1.2)), 1)))

## A round pillar.
static func pillar(h: float, r := 0.5, look: StringName = &"concrete", tint := PALE) -> StringName:
	var id := StringName("pil_%s_%s_%s_%s" % [look, _n(h), _n(r), tint.to_html(false)])
	if has(id): return id
	var m := CityMesher.new()
	m.mat(look, tint).tube(Vector3.ZERO, Vector3(0, h, 0), r, r, 16, false)
	m.box(Vector3(0, 0.12, 0), Vector3(r * 2.5, 0.24, r * 2.5), 0.04).box(Vector3(0, h - 0.16, 0), Vector3(r * 2.7, 0.32, r * 2.7), 0.05)
	m.solid(Vector3(0, h / 2, 0), Vector3(r * 1.75, h, r * 1.75))
	return put(m.piece(id, &"concrete", 2400.0 * PI * r * r * h * 0.5, 300.0, Vector3i(1, maxi(1, roundi(h / 1.2)), 1)))

## One bay of floor, its top at y = 0. `under`: &"lights", &"ribs", &"bare".
static func slab(bx: float, bz: float, top: StringName = &"concrete", top_tint := PALE, under: StringName = &"bare", t := 0.45, turn := false) -> StringName:
	var id := StringName("slab_%s_%s_%s_%s_%s_%s%s" % [_n(bx), _n(bz), top, top_tint.to_html(false), under, _n(t), "t" if turn else ""])
	if has(id): return id
	var m := CityMesher.new()
	m.mat(&"concrete", WARM).box(Vector3(0, -t / 2 - 0.02, 0), Vector3(bx, t - 0.04, bz), 0.02)
	m.mat(top, top_tint, 0.0, turn).box(Vector3(0, -0.02, 0), Vector3(bx, 0.04, bz), 0.0)
	m.solid(Vector3(0, -t / 2, 0), Vector3(bx, t, bz))
	match under:
		&"lights":
			for sx in [-1.0, 1.0]:
				m.mat(&"metal", Color(0.5, 0.5, 0.5)).box(Vector3(sx * bx * 0.25, -t - 0.05, 0), Vector3(0.34, 0.10, bz * 0.62), 0.0)
				m.mat(&"plaster", LAMP, 1.6).box(Vector3(sx * bx * 0.25, -t - 0.105, 0), Vector3(0.24, 0.02, bz * 0.60), 0.0)
			m.mat(&"steel", Color(0.8, 0.8, 0.82)).box(Vector3(0, -t - 0.24, 0), Vector3(0.75, 0.46, bz), 0.0)
		&"ribs":
			for k in 3:
				m.mat(&"concrete", WARM).box(Vector3((k - 1) * bx / 3.0, -t - 0.16, 0), Vector3(0.42, 0.34, bz), 0.04)
			m.mat(&"plaster", LAMP, 1.4).box(Vector3(bx / 6.0, -t - 0.05, 0), Vector3(0.16, 0.08, bz * 0.4), 0.0)
	return put(m.piece(id, &"concrete", 2400.0 * bx * bz * t * 0.17, 200.0, Vector3i(roundi(bx / 1.4), 1, roundi(bz / 1.4))))

## A beam along x, its top at y = 0.
static func beam(length: float, w := 0.6, d := 0.9, look: StringName = &"concrete", tint := PALE) -> StringName:
	var id := StringName("beam_%s_%s_%s_%s_%s" % [look, _n(length), _n(w), _n(d), tint.to_html(false)])
	if has(id): return id
	var m := CityMesher.new()
	if look == &"concrete" or look == &"board" or look == &"stone":
		m.mat(look, tint).block(Vector3(0, -d / 2, 0), Vector3(length, d, w), 0.05)
		return put(m.piece(id, &"concrete", 2400.0 * length * w * d * 0.35, 320.0, Vector3i(roundi(length / 1.3), 1, 1)))
	m.mat(look, tint)                                   # an I-beam
	m.box(Vector3(0, -0.03, 0), Vector3(length, 0.06, w), 0.0).box(Vector3(0, -d + 0.03, 0), Vector3(length, 0.06, w), 0.0).box(Vector3(0, -d / 2, 0), Vector3(length, d - 0.1, 0.05), 0.0)
	m.solid(Vector3(0, -d / 2, 0), Vector3(length, d, w))
	return put(m.piece(id, &"steel", 160.0 * length, 260.0))

## An upright I-column.
static func post(h: float, w := 0.42, tint := Color(0.62, 0.24, 0.14)) -> StringName:
	var id := StringName("post_%s_%s_%s" % [_n(h), _n(w), tint.to_html(false)])
	if has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", tint)
	m.box(Vector3(0, h / 2, w / 2 - 0.03), Vector3(w, h, 0.06), 0.0).box(Vector3(0, h / 2, -w / 2 + 0.03), Vector3(w, h, 0.06), 0.0).box(Vector3(0, h / 2, 0), Vector3(0.05, h, w - 0.1), 0.0)
	m.box(Vector3(0, 0.03, 0), Vector3(w + 0.25, 0.06, w + 0.25), 0.0)
	m.solid(Vector3(0, h / 2, 0), Vector3(w, h, w))
	return put(m.piece(id, &"steel", 160.0 * h, 260.0))

# ---- walls. Width along x, standing on y = 0, outside towards +z, middle of the wall at z = 0

## Plain wall; `door` = Vector2(width, height) leaves an opening at x = door_x.
static func wall(w: float, h: float, t: float, look: StringName, tint := PALE, door := Vector2.ZERO, door_x := 0.0, back: StringName = &"", back_tint := PALE) -> StringName:
	var id := StringName("wall_%s_%s_%s_%s_%s_%s_%s_%s_%s%s" % [look, _n(w), _n(h), _n(t), tint.to_html(false), _n(door.x), _n(door.y), _n(door_x), back, back_tint.to_html(false)])
	if has(id): return id
	var m := CityMesher.new()
	var bits: Array = []
	if door.x <= 0.0: bits = [[Vector3(0, h / 2, 0), Vector2(w, h)]]
	else:
		var l := door_x - door.x / 2 + w / 2; var r := w / 2 - door_x - door.x / 2
		if l > 0.02: bits.append([Vector3(-w / 2 + l / 2, h / 2, 0), Vector2(l, h)])
		if r > 0.02: bits.append([Vector3(w / 2 - r / 2, h / 2, 0), Vector2(r, h)])
		if h - door.y > 0.02: bits.append([Vector3(door_x, (h + door.y) / 2, 0), Vector2(door.x, h - door.y)])
	for q in bits:
		if back == &"": m.mat(look, tint).box(q[0], Vector3(q[1].x, q[1].y, t), 0.02)
		else:
			m.mat(look, tint).box(q[0] + Vector3(0, 0, 0.02), Vector3(q[1].x, q[1].y, t - 0.04), 0.02)
			m.mat(back, back_tint).box(q[0] - Vector3(0, 0, t / 2 - 0.02), Vector3(q[1].x, q[1].y, 0.04), 0.0)
		m.solid(q[0], Vector3(q[1].x, q[1].y, t))
	var stuff: StringName = {&"brick": &"brick", &"plaster": &"plaster", &"metal": &"steel", &"corrugated": &"steel", &"wood": &"wood"}.get(look, &"concrete")
	var soft := stuff == &"plaster"
	return put(m.piece(id, stuff, w * h * t * (700.0 if soft else 1500.0), 40.0 if soft else (100.0 if t < 0.32 else 180.0), Vector3i(maxi(1, roundi(w / 1.3)), maxi(1, roundi(h / 1.3)), 1)))

## A sheet of glass in a thin frame.
static func glass(w: float, h: float, nx := 1, ny := 1, frame := BRONZE, tint := Color(0.50, 0.58, 0.58), bar := 0.07) -> StringName:
	var id := StringName("glass_%s_%s_%d_%d_%s_%s_%s" % [_n(w), _n(h), nx, ny, frame.to_html(false), tint.to_html(false), _n(bar)])
	if has(id): return id
	var m := CityMesher.new()
	m.glass(tint).box(Vector3(0, h / 2, 0), Vector3(w - 0.02, h - 0.02, 0.03), 0.0)
	m.mat(&"metal", frame)
	for i in nx + 1: m.box(Vector3(-w / 2 + bar / 2 + (w - bar) * i / nx, h / 2, 0), Vector3(bar, h, 0.12), 0.0)
	for i in ny + 1: m.box(Vector3(0, bar / 2 + (h - bar) * i / ny, 0), Vector3(w - bar, bar, 0.10), 0.0)
	m.solid(Vector3(0, h / 2, 0), Vector3(w, h, 0.12)).sun_bars(Vector3(0, h / 2, 0), w, h, nx, ny, bar + 0.02)
	return put(m.piece(id, &"glass", w * h * 26.0, 1.0, Vector3i(maxi(1, roundi(w / 1.1)), maxi(1, roundi(h / 1.1)), 1)))

## A railing: posts and three bars, or a glass panel.
static func railing(w: float, tint := DARK, glassy := false) -> StringName:
	var id := StringName("rail_%s_%s%s" % [_n(w), tint.to_html(false), "g" if glassy else ""])
	if has(id): return id
	var m := CityMesher.new()
	m.mat(&"metal", tint)
	var n := maxi(1, roundi(w / 1.75))
	for i in n + 1: m.box(Vector3(-w / 2 + w * i / n, 0.55, 0), Vector3(0.06, 1.1, 0.06), 0.0)
	m.box(Vector3(0, 1.1, 0), Vector3(w, 0.07, 0.09), 0.0)
	if glassy: m.glass().box(Vector3(0, 0.55, 0), Vector3(w - 0.06, 0.9, 0.02), 0.0)
	else:
		for y in [0.38, 0.74]: m.box(Vector3(0, y, 0), Vector3(w, 0.04, 0.04), 0.0)
	m.solid(Vector3(0, 0.55, 0), Vector3(w, 1.1, 0.08)).sun_bars(Vector3(0, 0.55, 0), w, 1.14, n, 1 if glassy else 3, 0.07)
	return put(m.piece(id, &"glass" if glassy else &"steel", w * 14.0, 6.0 if glassy else 25.0, Vector3i(maxi(1, roundi(w / 1.75)), 1, 1), 160.0), &"none")

## A straight run of stairs climbing towards -z: `rise` up over `run`, its top step level with y = rise at z = -run/2.
static func stairs(w: float, rise: float, run: float, tint := PALE) -> StringName:
	var id := StringName("stairs_%s_%s_%s_%s" % [_n(w), _n(rise), _n(run), tint.to_html(false)])
	if has(id): return id
	var m := CityMesher.new()
	var n := maxi(2, roundi(rise / 0.23)); var sr := run / n; var sh := rise / n
	for i in n:
		m.mat(&"concrete", tint).box(Vector3(0, sh * (i + 1) - 0.13, run / 2 - sr * (i + 0.5)), Vector3(w, 0.26, sr + 0.05), 0.0)
	var a := atan2(rise, run); var ln := sqrt(rise * rise + run * run)
	m.push(Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, rise / 2 - 0.26, 0)))
	m.box(Vector3.ZERO, Vector3(w - 0.3, 0.22, ln), 0.0)
	m.pop()
	m.solid(Vector3(0, rise / 2 - 0.10, 0) , Vector3(w, 0.24, ln), Basis(Vector3.RIGHT, a))
	m.mat(&"metal", DARK)
	for sx in [-1.0, 1.0]:
		m.bar(Vector3(sx * (w / 2 - 0.05), 1.05, run / 2), Vector3(sx * (w / 2 - 0.05), rise + 1.05, -run / 2), 0.07)
		m.bar(Vector3(sx * (w / 2 - 0.05), 0.0, run / 2), Vector3(sx * (w / 2 - 0.05), 1.05, run / 2), 0.05); m.bar(Vector3(sx * (w / 2 - 0.05), rise, -run / 2), Vector3(sx * (w / 2 - 0.05), rise + 1.05, -run / 2), 0.05)
	return put(m.piece(id, &"concrete", 900.0 * w, 130.0, Vector3i(1, 1, maxi(1, roundi(run / 1.4)))))
