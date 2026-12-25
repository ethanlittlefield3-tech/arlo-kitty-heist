class_name InsideShop extends RefCounted
## The car wash on the garage's first deck, and what is painted on its floors.

const K := preload("res://city/inside/tints.gd")
const G := preload("res://city/inside/kit_glow.gd")
const W := Color(1, 1, 1)

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

static func make() -> void:
	wash(); paint()

# ---- the car wash: water and current in one room

static func wash() -> void:
	# a brush as tall as an exo, on its shaft; it takes the tint
	var m := _n(); m.mat(&"steel", K.GREY).tube(_v(0, 0.0, 0), _v(0, 2.52, 0), 0.06, 0.06, 6).tube(_v(0, 0.0, 0), _v(0, 0.06, 0), 0.24, 0.24, 10)
	for j in 6: for i in 10:                             # strips of felt, each ring a little further round
		var a := TAU * (i + j * 0.37) / 10.0; var c := a + 0.42; var y := 0.16 + j * 0.365; m.mat(&"carpet", W if (i + j) % 3 else Color(1.6, 1.6, 1.5))
		var q := [_v(cos(a) * 0.05, y + 0.42, sin(a) * 0.05), _v(cos(c) * 0.46, y + 0.40, sin(c) * 0.46), _v(cos(c) * 0.52, y, sin(c) * 0.52), _v(cos(a) * 0.05, y, sin(a) * 0.05)]
		m.quad(q[0], q[1], q[2], q[3]).quad(q[1], q[0], q[3], q[2])
	m.mat(&"carpet", W).far(_v(0, 1.2, 0), _v(0.8, 2.1, 0.8)); m.can(_v(0, 1.24, 0), 0.44, 2.48); m.done(&"brush", &"carpet", 64.0, 26.0, 14.0, {bounce = 0.72, grip = 0.9, bits = [[&"bit_cloth", _t(0.2, 0.6, 0)], [&"bit_cloth", _t(-0.2, 1.0, 0)], [&"bit_cloth", _t(0, 1.6, 0.2)], [&"bit_leg", _t(0, 0.6, 0)], [&"bit_leg", _t(0, 1.8, 0, 0.6)]]})
	# the arch a car drives through: a curtain of felt between two legs full of water
	m = _n(); m.mat(&"metal", K.CREAM)
	for s in [-1.0, 1.0]: m.box(_v(s * 1.80, 1.35, 0), _v(0.36, 2.7, 0.78), 0.04).far(_v(s * 1.80, 1.35, 0), _v(0.36, 2.7, 0.78)).solid(_v(s * 1.80, 1.35, 0), _v(0.36, 2.7, 0.78))
	m.box(_v(0, 2.92, 0), _v(3.96, 0.44, 0.86), 0.05).solid(_v(0, 2.92, 0), _v(3.96, 0.44, 0.86)).far(_v(0, 2.92, 0), _v(3.96, 0.44, 0.86)); m.mat(&"metal", K.NAVY * 1.6)
	for s in [-1.0, 1.0]: m.box(_v(s * 1.80, 0.5, 0), _v(0.375, 0.34, 0.80), 0.0)
	for i in 11: m.mat(&"carpet", K.SKY if i % 2 else K.NAVY * 1.8).box(_v(-1.45 + i * 0.29, 2.05 + (i % 3) * 0.08, 0.10 if i % 2 else -0.10), _v(0.25, 1.40, 0.02), 0.0)
	m.mat(&"carpet", K.SKY).far(_v(0, 2.1, 0), _v(3.1, 1.3, 0.05)); m.mat(&"plaster", G.CYAN, 2.2)
	for z in [0.0, PI]: m.push(Transform3D(Basis(Vector3.UP, z), Vector3.ZERO)); CityWords.write(m, "CAR WASH", _v(0, 2.92, 0.44), 0.26, 0.2, 0.012); m.pop()
	m.shine(4.0, G.CYAN, _v(0, 2.9, 0), _v(2.4, 0.3, 1.1)); m.done(&"wash_arch", &"metal", 465.0, 60.0, 10.0, {act = &"flood", reach = 4.0, bits = [[&"bit_panel", _t(-1.8, 0.6, 0)], [&"bit_panel", _t(1.8, 0.6, 0)], [&"bit_panel", _t(-1.8, 1.6, 0)], [&"bit_panel", _t(1.8, 1.6, 0)], [&"bit_panel", _t(-0.9, 2.9, 0)], [&"bit_panel", _t(0.9, 2.9, 0)], [&"bit_cloth", _t(-0.8, 2.0, 0)], [&"bit_cloth", _t(0, 2.0, 0)], [&"bit_cloth", _t(0.8, 2.0, 0)], [&"bit_leg", _t(0, 2.9, 0.2)]]})
	# a drum of soap: whoever it hits is wet, and then the chargers find him
	m = _n(); m.mat(&"metal", W).tube(_v(0, 0.02, 0), _v(0, 0.86, 0), 0.285, 0.285, 12, false).tube(_v(0, 0.0, 0), _v(0, 0.04, 0), 0.295, 0.295, 12)
	for y in [0.30, 0.58, 0.86]: m.tube(_v(0, y - 0.018, 0), _v(0, y + 0.018, 0), 0.297, 0.297, 12, false)
	m.mat(&"steel", K.GREY).tube(_v(0, 0.84, 0), _v(0, 0.852, 0), 0.28, 0.28, 12); m.mat(&"plaster", K.CREAM).box(_v(0, 0.44, 0.27), _v(0.17, 0.18, 0.036), 0.0); m.mat(&"metal", W).far(_v(0, 0.44, 0), _v(0.52, 0.88, 0.52)); m.can(_v(0, 0.44, 0), 0.295, 0.88)
	m.done(&"drum", &"metal", 118.0, 20.0, 12.0, {act = &"slosh", bounce = 0.15, top = 0.88, bits = [[&"bit_panel", _t(-0.1, 0.3, 0)], [&"bit_panel", _t(0.1, 0.6, 0)], [&"bit_tin", _t(0, 0.9, 0)]]})
	m = _n(); m.mat(&"plaster", K.MUSTARD)
	for s in [-1.0, 1.0]: m.push(Transform3D(Basis(Vector3.RIGHT, s * -0.28), _v(0, 0.34, s * 0.10))); m.box(Vector3.ZERO, _v(0.34, 0.68, 0.02), 0.0); m.pop()
	m.mat(&"plaster", K.INK).push(Transform3D(Basis(Vector3.RIGHT, -0.28), _v(0, 0.40, 0.095))); CityWords.write(m, "WET", Vector3.ZERO, 0.12, 0.2, 0.008); m.pop(); m.mat(&"plaster", K.MUSTARD).far(_v(0, 0.34, 0), _v(0.32, 0.66, 0.2)); m.solid(_v(0, 0.34, 0), _v(0.34, 0.68, 0.36)); m.done(&"wet", &"wood", 3.0, 1e6, INF, {bounce = 0.4})

# ---- paint on the floor: only to look at

static func paint() -> void:
	var white := Color(0.78, 0.77, 0.72)
	# three places side by side, 7 m wide and 4.6 m deep, open towards +z
	var m := _n(); m.mat(&"plaster", white)
	for i in 4: m.quad(_v(-3.36 + i * 2.24 - 0.06, 0.008, -2.3), _v(-3.36 + i * 2.24 + 0.06, 0.008, -2.3), _v(-3.36 + i * 2.24 + 0.06, 0.008, 2.3), _v(-3.36 + i * 2.24 - 0.06, 0.008, 2.3))
	m.quad(_v(-3.42, 0.008, -2.36), _v(3.42, 0.008, -2.36), _v(3.42, 0.008, -2.24), _v(-3.42, 0.008, -2.24)); m.done(&"floor_places", &"plaster", 1.0, 1.0, INF, {ghost = true, casts = false})
	# an arrow that points towards +z
	m = _n(); m.mat(&"plaster", white).quad(_v(-0.13, 0.008, -1.5), _v(0.13, 0.008, -1.5), _v(0.13, 0.008, 0.5), _v(-0.13, 0.008, 0.5)).tri(_v(-0.55, 0.008, 0.45), _v(0.55, 0.008, 0.45), _v(0, 0.008, 1.6)); m.done(&"floor_arrow", &"plaster", 1.0, 1.0, INF, {ghost = true, casts = false})
	# the number of the deck in a ring
	for n in [1, 2, 3, 4]:
		m = _n(); m.mat(&"plaster", W).lathe(PackedVector2Array([Vector2(1.72, 0.008), Vector2(1.52, 0.008)]), 28); m.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), _v(0, 0.002, 0))); CityWords.write(m, str(n), Vector3.ZERO, 1.9, 0.2, 0.006); m.pop(); m.done(StringName("floor_%d" % n), &"plaster", 1.0, 1.0, INF, {ghost = true, casts = false})
