class_name InsideGlow extends RefCounted
## What gives light in the rooms: tubes, paper lanterns, strings of bulbs, stage lamps, neon. Where
## nothing else is said they are white here: the tint they are put with colors them and their light.

const K := preload("res://city/inside/tints.gd")

const W := Color(1, 1, 1)
const WARM := Color(1.0, 0.76, 0.46)
const PINK := Color(1.0, 0.04, 0.20)
const CYAN := Color(0.03, 0.55, 1.0)
const GREEN := Color(0.06, 1.0, 0.20)
const AMBER := Color(1.0, 0.33, 0.02)
const VIOLET := Color(0.36, 0.08, 1.0)
const RED := Color(1.0, 0.03, 0.015)

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

static func make() -> void:
	ceiling(); strings(); walls(); neon()

# ---- under the ceiling

static func ceiling() -> void:
	# a tube on two wires
	var m := _n(); m.mat(&"steel", K.GREY).bar(_v(-0.55, 0, 0), _v(-0.55, -0.42, 0), 0.015).bar(_v(0.55, 0, 0), _v(0.55, -0.42, 0), 0.015); m.mat(&"metal", K.SOOT).box(_v(0, -0.45, 0), _v(1.72, 0.07, 0.17), 0.0)
	m.mat(&"plaster", W, 2.4).box(_v(0, -0.50, 0), _v(1.62, 0.05, 0.10), 0.0).far(_v(0, -0.49, 0), _v(1.62, 0.07, 0.12)); m.solid(_v(0, -0.47, 0), _v(1.72, 0.13, 0.17)); m.shine(3.2, W, _v(0, -0.52, 0), _v(1.6, 0.05, 0.10))
	m.done(&"tube", &"metal", 8.0, 3.0, 6.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_shard", _t(-0.4, -0.5, 0)], [&"bit_shard", _t(0.4, -0.5, 0)], [&"bit_leg", _t(0, -0.45, 0)]]})
	# a paper lantern
	m = _n(); m.mat(&"metal", K.INK).bar(Vector3.ZERO, _v(0, -0.62, 0), 0.015); var line := PackedVector2Array()
	for i in 7: var a := PI * (0.92 - 0.84 * i / 6.0); line.append(Vector2(sin(a) * 0.38, cos(a) * 0.34 - 0.95))      # from below upwards: a turned shape faces out that way
	m.mat(&"plaster", W, 0.62).lathe(line, 14, 0.0, TAU, 80.0).far(_v(0, -0.95, 0), _v(0.56, 0.56, 0.56)); m.ball(_v(0, -0.95, 0), 0.36); m.shine(3.4, W, _v(0, -0.95, 0), _v(0.6, 0.6, 0.6))
	m.done(&"lantern", &"wood", 3.0, 2.0, 5.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_cloth", _t(0, -0.9, 0)]]})
	# a lamp as they hang in halls: a deep steel shade
	m = _n(); m.mat(&"steel", K.GREY).bar(Vector3.ZERO, _v(0, -0.55, 0), 0.03); m.mat(&"metal", W).lathe(PackedVector2Array([Vector2(0.17, -0.76), Vector2(0.44, -1.03), Vector2(0.46, -1.02), Vector2(0.20, -0.74), Vector2(0.12, -0.62), Vector2(0.06, -0.52)]), 14); m.mat(&"plaster", Color(1.0, 0.84, 0.60), 6.0).tube(_v(0, -0.84, 0), _v(0, -1.0, 0), 0.10, 0.17, 10)
	m.far(_v(0, -0.92, 0), _v(0.6, 0.2, 0.6)); m.can(_v(0, -0.84, 0), 0.42, 0.36); m.shine(7.0, Color(1.0, 0.84, 0.60), _v(0, -1.0, 0), _v(0.4, 0.1, 0.4))
	m.done(&"shade", &"metal", 14.0, 5.0, 7.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_shard", _t(0, -1.0, 0)], [&"bit_leg", _t(0, -0.5, 0)]]})
	# a stage lamp that looks down and forward
	m = _n(); m.mat(&"metal", K.INK).bar(Vector3.ZERO, _v(0, -0.22, 0), 0.05).box(_v(0, -0.24, 0), _v(0.44, 0.04, 0.05), 0.0).box(_v(-0.21, -0.38, 0), _v(0.03, 0.30, 0.05), 0.0).box(_v(0.21, -0.38, 0), _v(0.03, 0.30, 0.05), 0.0)
	m.push(Transform3D(Basis(Vector3.RIGHT, 0.75), _v(0, -0.48, 0))); m.tube(_v(0, 0, -0.26), _v(0, 0, 0.18), 0.12, 0.18, 12, true).box(_v(0, 0.23, 0.27), _v(0.34, 0.015, 0.2), 0.0).box(_v(0, -0.23, 0.27), _v(0.34, 0.015, 0.2), 0.0)
	m.mat(&"plaster", W, 5.0).tube(_v(0, 0, 0.18), _v(0, 0, 0.19), 0.15, 0.15, 12); m.far(_v(0, 0, 0.02), _v(0.3, 0.3, 0.4)); m.solid(Vector3.ZERO, _v(0.4, 0.4, 0.55)); m.pop(); m.shine(6.0, W, _v(0, -0.64, 0.24), _v(0.3, 0.3, 0.3))
	m.done(&"spot", &"metal", 12.0, 5.0, 8.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_shard", _t(0, -0.5, 0.2)], [&"bit_leg", _t(0, -0.3, 0)]]})

## Bulbs on a wire, 6 m from end to end: between two columns, over tables, along the edge of a floor.
static func strings() -> void:
	for q in [[&"bulbs", [Color(1.0, 0.74, 0.42)], 3.4], [&"bulbs_party", [RED, AMBER, GREEN, CYAN], 3.0]]:
		var m := _n(); var last := _v(-3.0, 0, 0)
		for i in range(1, 11):
			var x := -3.0 + i * 0.6; var p := _v(x, -0.5 * (1.0 - x * x / 9.0), 0)
			if i % 2 == 0: m.mat(&"metal", K.INK).bar(last, p, 0.022); last = p
			if i < 10: m.mat(&"plaster", q[1][i % q[1].size()], 4.0).tube(p - _v(0, 0.03, 0), p - _v(0, 0.17, 0), 0.025, 0.052, 5)
		m.mat(&"plaster", q[1][0], 1.0).far(_v(-1.5, -0.38, 0), _v(2.6, 0.09, 0.05), Basis(Vector3.BACK, -0.13)).far(_v(1.5, -0.38, 0), _v(2.6, 0.09, 0.05), Basis(Vector3.BACK, 0.13))
		m.solid(_v(-1.5, -0.36, 0), _v(3.0, 0.16, 0.08), Basis(Vector3.BACK, -0.165)).solid(_v(1.5, -0.36, 0), _v(3.0, 0.16, 0.08), Basis(Vector3.BACK, 0.165)); m.shine(q[2], Color(1.0, 0.74, 0.42), _v(0, -0.45, 0), _v(5.0, 0.3, 0.1))
		m.done(q[0], &"glass", 5.0, 2.0, 5.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_shard", _t(-1.5, -0.4, 0)], [&"bit_shard", _t(1.5, -0.4, 0)]]})

# ---- on walls

static func walls() -> void:
	# a small lamp on a wall
	var m := _n(); m.mat(&"steel", K.MUSTARD).box(_v(0, 0, 0.02), _v(0.14, 0.30, 0.04), 0.0).bar(_v(0, -0.05, 0.02), _v(0, -0.05, 0.14), 0.03); m.mat(&"plaster", WARM, 1.6).tube(_v(0, -0.10, 0.15), _v(0, 0.16, 0.15), 0.08, 0.13, 10, false).far(_v(0, 0.03, 0.12), _v(0.22, 0.3, 0.2))
	m.solid(_v(0, 0.0, 0.12), _v(0.26, 0.32, 0.24)); m.shine(2.0, WARM, _v(0, 0.05, 0.2), _v(0.2, 0.3, 0.2)); m.done(&"sconce", &"glass", 3.0, 3.0, 6.0, {hold = InsideKind.WALL, act = &"spark", bits = [[&"bit_shard", _t(0, 0, 0.1)]]})
	# a fuse box: whoever smashes it lets the current out
	m = _n(); m.mat(&"metal", Color(0.36, 0.40, 0.42)).box(_v(0, 0, 0.12), _v(0.72, 1.0, 0.24), 0.02).far(_v(0, 0, 0.12), _v(0.72, 1.0, 0.24)); m.mat(&"metal", K.INK).box(_v(0.31, 0, 0.245), _v(0.03, 0.16, 0.03), 0.0).box(_v(0, -0.48, 0.12), _v(0.2, 0.06, 0.2), 0.0).bar(_v(-0.2, 0.5, 0.1), _v(-0.2, 1.3, 0.05), 0.05).bar(_v(0.0, 0.5, 0.1), _v(0.0, 1.3, 0.05), 0.05)
	m.mat(&"plaster", K.MUSTARD, 0.35); m.tri(_v(-0.24, -0.12, 0.245), _v(0.0, 0.30, 0.245), _v(0.24, -0.12, 0.245)); m.mat(&"plaster", K.INK); m.quad(_v(0.03, 0.17, 0.248), _v(0.07, 0.17, 0.248), _v(0.01, 0.03, 0.248), _v(-0.06, 0.03, 0.248)).quad(_v(0.0, 0.07, 0.249), _v(0.08, 0.07, 0.249), _v(-0.03, -0.09, 0.249), _v(-0.03, -0.09, 0.249))
	m.mat(&"plaster", GREEN, 4.0).quad(_v(-0.26, 0.42, 0.246), _v(-0.18, 0.42, 0.246), _v(-0.18, 0.38, 0.246), _v(-0.26, 0.38, 0.246)); m.solid(_v(0, 0, 0.12), _v(0.72, 1.0, 0.24))
	m.done(&"fusebox", &"metal", 48.0, 14.0, 9.0, {hold = InsideKind.WALL, act = &"arc", reach = 6.5, bits = [[&"bit_panel", _t(0, 0.1, 0.2, 0.3)], [&"bit_panel", _t(0, -0.2, 0.2)], [&"bit_leg", _t(0.1, 0.3, 0.1)]]})

# ---- neon

## Bent glass on a dark board: a line through `pts`, closed or not.
static func _line(m: InsideMaker, pts: Array, close := false) -> void:
	for i in (pts.size() if close else pts.size() - 1): var a: Vector2 = pts[i]; var b: Vector2 = pts[(i + 1) % pts.size()]; m.bar(_v(a.x, a.y, 0.075), _v(b.x, b.y, 0.075), 0.034)

static func _ring(c: Vector2, r: float, n: int, from := 0.0, to := TAU) -> Array:
	return range(n if to - from >= TAU else n + 1).map(func(i: int) -> Vector2: return c + Vector2.from_angle(from + (to - from) * i / n) * r)

static func _sign(m: InsideMaker, id: String, w: float, h: float, light: Color, much := 3.0) -> void:
	m.mat(&"metal", K.INK).box(_v(0, 0, 0.02), _v(w, h, 0.04), 0.0).solid(_v(0, 0, 0.05), _v(w, h, 0.1)); m.mat(&"plaster", light, 0.8).far(_v(0, 0, 0.06), _v(w * 0.8, h * 0.55, 0.04)); m.shine(much, light, _v(0, 0, 0.14), _v(w * 0.8, h * 0.6, 0.05))
	m.done(StringName("neon_" + id), &"glass", 11.0, 4.0, 6.0, {hold = InsideKind.WALL, act = &"spark", bits = [[&"bit_shard", _t(-w * 0.25, 0, 0.1)], [&"bit_shard", _t(w * 0.25, 0.1, 0.1)], [&"bit_panel", _t(0, 0, 0)]]})

## Words in neon: on a wall (neon_bar), or on two wires from the ceiling, to be read from both sides (hung_bar).
static func _words(id: String, text: String, one: Color, two: Color) -> void:
	var w := CityWords.width(text, 0.6) + 0.52; var x := w / 2 - 0.09
	for hung in [false, true]:
		var m := _n()
		for side in ([0.0, PI] if hung else [0.0]):
			m.push(Transform3D(Basis(Vector3.UP, side), _v(0, -0.95 if hung else 0.0, 0))); m.mat(&"plaster", one, 2.3); CityWords.write(m, text, _v(0, 0, 0.05), 0.56, 0.12, 0.035); m.mat(&"plaster", two, 1.9)
			_line(m, [Vector2(-x + 0.1, 0.43), Vector2(x - 0.1, 0.43), Vector2(x, 0.33), Vector2(x, -0.33), Vector2(x - 0.1, -0.43), Vector2(-x + 0.1, -0.43), Vector2(-x, -0.33), Vector2(-x, 0.33)], true); m.pop()
		if not hung: _sign(m, id, w, 1.06, one.lerp(two, 0.25)); continue
		m.mat(&"steel", K.GREY); for q in [-0.36, 0.36]: m.bar(_v(q * w, 0, 0), _v(q * w, -0.44, 0), 0.02)
		m.mat(&"metal", K.INK).box(_v(0, -0.95, 0), _v(w, 1.06, 0.08), 0.0).solid(_v(0, -0.95, 0), _v(w, 1.06, 0.14)); m.mat(&"plaster", one, 0.8).far(_v(0, -0.95, 0), _v(w * 0.8, 0.6, 0.12)); m.shine(4.0, one.lerp(two, 0.25), _v(0, -0.95, 0), _v(w * 0.8, 0.6, 0.3))
		m.done(StringName("hung_" + id), &"glass", 21.0, 6.0, 6.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_shard", _t(-w * 0.25, -0.9, 0.1)], [&"bit_shard", _t(w * 0.25, -1.0, -0.1)], [&"bit_panel", _t(0, -0.95, 0)]]})

static func neon() -> void:
	for q in [["bar", "BAR", PINK, CYAN], ["open", "OPEN", CYAN, RED], ["live", "LIVE", RED, AMBER], ["gym", "GYM", GREEN, W], ["eat", "EAT", AMBER, PINK], ["play", "PLAY", VIOLET, GREEN], ["club", "CLUB", PINK, VIOLET]]: _words(q[0], q[1], q[2], q[3])
	# pictures of light
	var m := _n(); m.mat(&"plaster", AMBER, 2.8); _line(m, [Vector2(0.20, 0.62), Vector2(-0.30, -0.02), Vector2(-0.02, -0.02), Vector2(-0.16, -0.62), Vector2(0.34, 0.12), Vector2(0.06, 0.12)], true); _sign(m, "bolt", 0.95, 1.5, AMBER)
	m = _n(); m.mat(&"plaster", CYAN, 2.6); _line(m, [Vector2(-0.42, 0.44), Vector2(0.42, 0.44), Vector2(0.0, -0.06)], true); _line(m, [Vector2(0.0, -0.06), Vector2(0.0, -0.52)]); _line(m, [Vector2(-0.24, -0.52), Vector2(0.24, -0.52)]); m.mat(&"plaster", PINK, 3.0); _line(m, _ring(Vector2(0.16, 0.30), 0.09, 8), true); _line(m, [Vector2(0.02, 0.16), Vector2(0.34, 0.60)]); _sign(m, "glass", 1.15, 1.4, CYAN)
	m = _n(); m.mat(&"plaster", GREEN, 2.6); _line(m, [Vector2(-0.34, 0.28), Vector2(-0.24, 0.38), Vector2(0.24, 0.38), Vector2(0.34, 0.28), Vector2(0.34, -0.30), Vector2(0.24, -0.42), Vector2(-0.24, -0.42), Vector2(-0.34, -0.30)], true); _line(m, [Vector2(0, 0.38), Vector2(0, 0.56)]); _line(m, [Vector2(-0.18, -0.22), Vector2(0.18, -0.22)]); _line(m, [Vector2(-0.46, 0.10), Vector2(-0.46, -0.14)]); _line(m, [Vector2(0.46, 0.10), Vector2(0.46, -0.14)])
	m.mat(&"plaster", RED, 3.4); for x in [-0.15, 0.15]: _line(m, _ring(Vector2(x, 0.09), 0.08, 6), true)
	_sign(m, "face", 1.15, 1.3, GREEN)
	m = _n(); m.mat(&"plaster", RED, 2.8); _line(m, [Vector2(-0.62, 0.0), Vector2(0.60, 0.0)]); _line(m, [Vector2(0.24, 0.32), Vector2(0.62, 0.0), Vector2(0.24, -0.32)]); m.mat(&"plaster", AMBER, 2.4); _line(m, [Vector2(-0.62, 0.16), Vector2(0.12, 0.16)]); _line(m, [Vector2(-0.62, -0.16), Vector2(0.12, -0.16)]); _sign(m, "arrow", 1.5, 0.85, RED)
