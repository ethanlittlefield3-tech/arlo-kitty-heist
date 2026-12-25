class_name InsideOffice extends RefCounted
## Things of the Meridian Tower: offices, lobby, meeting rooms, the server floor, the gym.

const K := preload("res://city/inside/tints.gd")

static func _n() -> InsideMaker: return InsideMaker.new()
static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _t(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

static func make() -> void:
	bits(); desks(); storage(); lounge(); machines(); lobby(); gym()

# ---- what things break into. Small, light, gone after a while

static func bits() -> void:
	var m := _n(); m.mat(&"wood", K.OAK).box(Vector3.ZERO, _v(0.9, 0.05, 0.42), 0.0).solid(Vector3.ZERO, _v(0.9, 0.06, 0.42)); m.done(&"bit_board", &"wood", 9.0, 1e6, INF, {is_bit = true})
	m = _n(); m.mat(&"metal", K.WHITE).box(Vector3.ZERO, _v(0.85, 0.05, 0.5), 0.0).solid(Vector3.ZERO, _v(0.85, 0.06, 0.5)); m.done(&"bit_panel", &"metal", 10.0, 1e6, INF, {is_bit = true})
	m = _n(); m.mat(&"steel", K.GREY).box(Vector3.ZERO, _v(0.07, 0.7, 0.07), 0.0).solid(Vector3.ZERO, _v(0.08, 0.7, 0.08)); m.done(&"bit_leg", &"metal", 4.0, 1e6, INF, {is_bit = true})
	m = _n(); m.mat(&"carpet", K.WHITE).box(Vector3.ZERO, _v(0.66, 0.2, 0.6), 0.06).solid(Vector3.ZERO, _v(0.62, 0.18, 0.56)); m.done(&"bit_cushion", &"wood", 5.0, 1e6, INF, {is_bit = true, bounce = 0.2})
	m = _n(); m.glass(Color(0.62, 0.74, 0.74)).tri(_v(-0.3, 0, 0.2), _v(0.32, 0, 0.12), _v(-0.05, 0, -0.3)); m.tri(_v(-0.05, -0.01, -0.3), _v(0.32, -0.01, 0.12), _v(-0.3, -0.01, 0.2)); m.solid(Vector3.ZERO, _v(0.5, 0.04, 0.4)); m.done(&"bit_shard", &"glass", 3.0, 1e6, INF, {is_bit = true})
	m = _n(); m.mat(&"plaster", Color(0.94, 0.92, 0.86)).box(Vector3.ZERO, _v(0.30, 0.02, 0.42), 0.0).box(_v(0.02, 0.022, 0.03), _v(0.29, 0.02, 0.4), 0.0).solid(Vector3.ZERO, _v(0.30, 0.05, 0.42)); m.done(&"bit_paper", &"plaster", 2.0, 1e6, INF, {is_bit = true, grip = 0.4})
	m = _n(); m.mat(&"stone", Color(1.1, 0.72, 0.52)).box(_v(0, 0, 0), _v(0.34, 0.07, 0.3), 0.0).solid(Vector3.ZERO, _v(0.34, 0.08, 0.3)); m.done(&"bit_pot", &"concrete", 6.0, 1e6, INF, {is_bit = true})
	m = _n(); m.mat(&"plaster", Color(0.85, 0.30, 0.12)).tube(_v(0, -0.09, 0), _v(0, 0.09, 0), 0.05, 0.05, 7).can(Vector3.ZERO, 0.05, 0.18); m.done(&"bit_tin", &"metal", 1.5, 1e6, INF, {is_bit = true, bounce = 0.35})

# ---- desks and what is on them

static func desks() -> void:
	# a desk: thick top, a panel at each end, a block of drawers
	for q in [[&"desk", &"wood", K.OAK], [&"desk_white", &"plaster", K.WHITE]]:
		var m := _n(); m.mat(q[1], q[2]).box(_v(0, 0.80, 0), _v(1.8, 0.06, 0.86), 0.02).far(_v(0, 0.80, 0), _v(1.8, 0.08, 0.86))
		m.mat(&"metal", K.GREY)
		for x in [-0.84, 0.84]: m.box(_v(x, 0.385, 0), _v(0.05, 0.77, 0.74), 0.0)
		m.box(_v(0, 0.52, -0.30), _v(1.62, 0.42, 0.03), 0.0).far(_v(0, 0.42, -0.1), _v(1.6, 0.7, 0.5))
		m.mat(&"metal", K.CREAM).box(_v(0.58, 0.42, 0.03), _v(0.42, 0.62, 0.66), 0.0); m.mat(&"metal", K.SOOT)
		for y in [0.29, 0.48, 0.67]: m.box(_v(0.58, y, 0.365), _v(0.16, 0.025, 0.02), 0.0)
		m.solid(_v(0, 0.80, 0), _v(1.8, 0.06, 0.86)).solid(_v(-0.84, 0.385, 0), _v(0.06, 0.77, 0.74)).solid(_v(0.62, 0.385, 0), _v(0.5, 0.77, 0.74))
		m.done(q[0], &"wood", 48.0, 14.0, 9.0, {top = 0.83, bits = [[&"bit_board", _t(-0.45, 0.8, 0)], [&"bit_board", _t(0.45, 0.8, 0)], [&"bit_panel", _t(-0.8, 0.4, 0, PI / 2)], [&"bit_panel", _t(0.6, 0.4, 0.1)], [&"bit_paper", _t(0.2, 0.9, 0.1)], [&"bit_paper", _t(-0.3, 0.92, 0.0)]]})
	# a long table for many
	var m := _n(); m.mat(&"wood", K.WALNUT).box(_v(0, 0.80, 0), _v(3.8, 0.09, 1.35), 0.03).far(_v(0, 0.78, 0), _v(3.8, 0.12, 1.35)); m.mat(&"metal", K.SOOT)
	for x in [-1.25, 1.25]: m.box(_v(x, 0.40, 0), _v(0.12, 0.74, 0.9), 0.0).box(_v(x, 0.03, 0), _v(0.5, 0.06, 1.1), 0.0).far(_v(x, 0.4, 0), _v(0.2, 0.74, 0.9))
	m.solid(_v(0, 0.80, 0), _v(3.8, 0.09, 1.35)).solid(_v(-1.25, 0.38, 0), _v(0.3, 0.75, 1.0)).solid(_v(1.25, 0.38, 0), _v(0.3, 0.75, 1.0))
	m.done(&"table_long", &"wood", 135.0, 26.0, 9.0, {top = 0.845, bits = [[&"bit_board", _t(-1.4, 0.8, 0.3)], [&"bit_board", _t(-0.5, 0.8, -0.3)], [&"bit_board", _t(0.5, 0.8, 0.3)], [&"bit_board", _t(1.4, 0.8, -0.3)], [&"bit_leg", _t(-1.2, 0.4, 0)], [&"bit_leg", _t(1.2, 0.4, 0)]]})
	# an office chair
	m = _n(); m.mat(&"metal", K.SOOT)
	for i in 5: var a := TAU * i / 5; m.bar(_v(0, 0.13, 0), _v(cos(a) * 0.34, 0.07, sin(a) * 0.34), 0.06, 0.05)
	m.tube(_v(0, 0.1, 0), _v(0, 0.48, 0), 0.04, 0.04, 6, false); m.mat(&"carpet", Color(1, 1, 1)).box(_v(0, 0.53, 0.02), _v(0.58, 0.12, 0.56), 0.04).far(_v(0, 0.5, 0.02), _v(0.56, 0.16, 0.54))
	m.push(Transform3D(Basis(Vector3.RIGHT, -0.14), _v(0, 0.93, -0.27))); m.box(Vector3.ZERO, _v(0.54, 0.66, 0.09), 0.035).far(Vector3.ZERO, _v(0.54, 0.66, 0.09)); m.pop()
	m.mat(&"metal", K.SOOT).box(_v(-0.33, 0.72, 0.0), _v(0.05, 0.04, 0.34), 0.0).box(_v(0.33, 0.72, 0.0), _v(0.05, 0.04, 0.34), 0.0).box(_v(-0.33, 0.62, -0.08), _v(0.04, 0.2, 0.05), 0.0).box(_v(0.33, 0.62, -0.08), _v(0.04, 0.2, 0.05), 0.0)
	m.solid(_v(0, 0.30, 0), _v(0.56, 0.6, 0.56)).solid(_v(0, 0.93, -0.27), _v(0.54, 0.66, 0.10))
	m.done(&"chair", &"metal", 16.0, 9.0, 11.0, {grip = 0.35, bits = [[&"bit_cushion", _t(0, 0.55, 0)], [&"bit_leg", _t(0, 0.3, 0)], [&"bit_leg", _t(0.1, 0.2, 0.1, 1.0)]]})
	# a chair that stacks
	m = _n(); m.mat(&"metal", K.GREY).legs(0.5, 0.5, 0.46, 0.035); m.mat(&"plaster", Color(1, 1, 1)).box(_v(0, 0.48, 0), _v(0.52, 0.05, 0.52), 0.02).far(_v(0, 0.46, 0), _v(0.5, 0.08, 0.5))
	m.push(Transform3D(Basis(Vector3.RIGHT, -0.12), _v(0, 0.80, -0.27))); m.box(Vector3.ZERO, _v(0.5, 0.42, 0.045), 0.015).far(Vector3.ZERO, _v(0.5, 0.42, 0.05)); m.pop()
	m.mat(&"metal", K.GREY).box(_v(-0.22, 0.62, -0.25), _v(0.035, 0.3, 0.035), 0.0).box(_v(0.22, 0.62, -0.25), _v(0.035, 0.3, 0.035), 0.0); m.solid(_v(0, 0.25, 0), _v(0.52, 0.5, 0.52)).solid(_v(0, 0.78, -0.27), _v(0.5, 0.5, 0.07))
	m.done(&"seat", &"plaster", 9.0, 7.0, 11.0, {bits = [[&"bit_panel", _t(0, 0.5, 0)], [&"bit_leg", _t(0.2, 0.3, 0.2)]]})
	# a screen, with a keyboard in front of it
	m = _n(); m.mat(&"metal", K.INK).box(_v(0, 0.36, -0.12), _v(0.74, 0.46, 0.045), 0.0).box(_v(0, 0.08, -0.14), _v(0.07, 0.16, 0.05), 0.0).box(_v(0, 0.012, -0.12), _v(0.32, 0.024, 0.22), 0.0).box(_v(0, 0.015, 0.2), _v(0.46, 0.03, 0.15), 0.0)
	m.mat(&"plaster", Color(0.16, 0.42, 0.56), 1.3).quad(_v(-0.34, 0.56, -0.096), _v(0.34, 0.56, -0.096), _v(0.34, 0.16, -0.096), _v(-0.34, 0.16, -0.096)); m.mat(&"plaster", Color(0.85, 0.92, 0.95), 1.5)
	for i in 4: var w: float = [0.40, 0.52, 0.28, 0.46][i]; m.quad(_v(-0.29, 0.51 - i * 0.075, -0.094), _v(-0.29 + w, 0.51 - i * 0.075, -0.094), _v(-0.29 + w, 0.48 - i * 0.075, -0.094), _v(-0.29, 0.48 - i * 0.075, -0.094))
	m.solid(_v(0, 0.30, -0.12), _v(0.74, 0.60, 0.12)); m.done(&"screen", &"glass", 7.0, 3.0, 5.0, {hold = InsideKind.TOP, act = &"spark", bits = [[&"bit_shard", _t(0, 0.35, 0)], [&"bit_panel", _t(0, 0.2, 0)]]})
	# a desk lamp, lit
	m = _n(); m.mat(&"metal", K.SOOT).tube(_v(0, 0, 0), _v(0, 0.03, 0), 0.11, 0.11, 10).bar(_v(0, 0.02, 0), _v(-0.06, 0.34, 0), 0.025).bar(_v(-0.06, 0.34, 0), _v(0.16, 0.50, 0), 0.025).tube(_v(0.16, 0.53, 0), _v(0.22, 0.42, 0), 0.05, 0.11, 10, false)
	m.mat(&"plaster", Color(1.0, 0.80, 0.50), 5.0).tube(_v(0.205, 0.448, 0), _v(0.215, 0.430, 0), 0.085, 0.09, 10); m.solid(_v(0.04, 0.27, 0), _v(0.3, 0.54, 0.16)); m.done(&"lamp_desk", &"metal", 2.5, 3.0, 5.0, {hold = InsideKind.TOP, bits = [[&"bit_leg", _t(0, 0.3, 0)]]})
	# a stack of paper trays, a mug
	m = _n(); m.mat(&"metal", K.SOOT).box(_v(0, 0.02, 0), _v(0.36, 0.03, 0.28), 0.0).box(_v(0, 0.14, 0), _v(0.36, 0.02, 0.28), 0.0).box(_v(-0.17, 0.08, 0), _v(0.02, 0.16, 0.28), 0.0).box(_v(0.17, 0.08, 0), _v(0.02, 0.16, 0.28), 0.0); m.mat(&"plaster", K.WHITE).box(_v(0, 0.055, 0.01), _v(0.30, 0.05, 0.25), 0.0).box(_v(0, 0.18, 0), _v(0.30, 0.06, 0.25), 0.0); m.mat(&"plaster", K.ORANGE).tube(_v(0.30, 0, 0.05), _v(0.30, 0.10, 0.05), 0.04, 0.045, 8)
	m.solid(_v(0, 0.1, 0), _v(0.36, 0.2, 0.28)); m.done(&"trays", &"plaster", 4.0, 2.0, 4.0, {hold = InsideKind.TOP, bits = [[&"bit_paper", _t(0, 0.1, 0)], [&"bit_paper", _t(0.05, 0.16, 0, 0.6)]]})
	# a screen between two desks, cloth on a frame
	m = _n(); m.mat(&"carpet", Color(1, 1, 1)).box(_v(0, 0.74, 0), _v(1.78, 1.30, 0.06), 0.02).far(_v(0, 0.74, 0), _v(1.78, 1.3, 0.06)); m.mat(&"metal", K.GREY).box(_v(0, 1.42, 0), _v(1.82, 0.05, 0.09), 0.0).box(_v(-0.89, 0.72, 0), _v(0.05, 1.44, 0.09), 0.0).box(_v(0.89, 0.72, 0), _v(0.05, 1.44, 0.09), 0.0).box(_v(-0.7, 0.02, 0), _v(0.08, 0.04, 0.5), 0.0).box(_v(0.7, 0.02, 0), _v(0.08, 0.04, 0.5), 0.0)
	m.solid(_v(0, 0.73, 0), _v(1.8, 1.42, 0.09)).solid(_v(0, 0.02, 0), _v(1.5, 0.04, 0.5)); m.done(&"divider", &"wood", 21.0, 9.0, 9.0, {bits = [[&"bit_cushion", _t(-0.4, 0.7, 0)], [&"bit_panel", _t(0.4, 0.7, 0)], [&"bit_leg", _t(0.8, 0.7, 0)]]})
	# a glass board on wheels, written on
	m = _n(); m.mat(&"plaster", K.WHITE, 0.15).box(_v(0, 1.25, 0), _v(2.0, 1.25, 0.05), 0.0).far(_v(0, 1.25, 0), _v(2.0, 1.25, 0.05)); m.mat(&"metal", K.GREY)
	for x in [-0.98, 0.98]: m.box(_v(x, 1.0, 0), _v(0.06, 1.9, 0.07), 0.0).box(_v(x, 0.05, 0), _v(0.07, 0.07, 0.75), 0.0)
	m.box(_v(0, 0.60, 0.05), _v(1.9, 0.03, 0.1), 0.0)
	for q in [[K.TEAL, -0.7, 1.65, 0.8], [K.TEAL, -0.7, 1.50, 0.5], [K.RED, -0.7, 1.32, 0.95], [K.INK, 0.25, 1.62, 0.5], [K.INK, 0.25, 1.05, 0.6], [K.RED, -0.6, 0.98, 0.6]]: m.mat(&"plaster", q[0]).quad(_v(q[1], q[2], 0.027), _v(q[1] + q[3], q[2] + 0.02, 0.027), _v(q[1] + q[3], q[2] - 0.01, 0.027), _v(q[1], q[2] - 0.03, 0.027))
	m.solid(_v(0, 1.0, 0), _v(2.0, 1.9, 0.08)).solid(_v(0, 0.05, 0), _v(2.0, 0.08, 0.75)); m.done(&"board", &"metal", 34.0, 9.0, 8.0, {bits = [[&"bit_panel", _t(-0.5, 1.3, 0)], [&"bit_panel", _t(0.5, 1.2, 0)], [&"bit_leg", _t(0.9, 0.8, 0)]]})

# ---- to put things away in

static func storage() -> void:
	# a steel filing cabinet: small, heavy, square. A good thing to throw
	var m := _n(); m.mat(&"metal", Color(1, 1, 1)).lump(_v(0, 0.70, 0), _v(0.52, 1.40, 0.66), 0.015); m.mat(&"metal", K.SOOT)
	for i in 4: m.box(_v(0, 0.36 + i * 0.335, 0.332), _v(0.50, 0.012, 0.012), 0.0).box(_v(0, 0.27 + i * 0.335, 0.345), _v(0.16, 0.03, 0.03), 0.0)
	m.mat(&"plaster", K.WHITE)
	for i in 4: m.box(_v(-0.12, 0.31 + i * 0.335, 0.334), _v(0.12, 0.05, 0.01), 0.0)
	m.done(&"cabinet", &"metal", 62.0, 40.0, 16.0, {bits = [[&"bit_panel", _t(0, 0.4, 0.3)], [&"bit_panel", _t(0, 0.9, 0.3)], [&"bit_panel", _t(0, 1.2, -0.3)], [&"bit_paper", _t(0, 0.7, 0)], [&"bit_paper", _t(0.1, 0.9, 0)], [&"bit_paper", _t(0, 1.1, 0.1)]]})
	# open shelves full of binders
	m = _n(); m.mat(&"metal", K.GREY)
	for x in [-0.72, 0.72]: m.box(_v(x, 1.15, 0), _v(0.05, 2.3, 0.42), 0.0)
	for i in 6: m.box(_v(0, 0.06 + i * 0.445, 0), _v(1.44, 0.035, 0.42), 0.0)
	m.box(_v(0, 1.15, -0.20), _v(1.44, 2.3, 0.02), 0.0); var tone := [K.RED, K.CREAM, K.NAVY, K.MUSTARD, K.TEAL, K.CREAM, K.GREY, K.ORANGE]; var r := RandomNumberGenerator.new(); r.seed = 11
	for i in 5:
		var x := -0.68
		while x < 0.52:
			var w := r.randf_range(0.14, 0.34); var h := r.randf_range(0.28, 0.36)
			m.mat(&"plaster", tone[r.randi() % tone.size()]).box(_v(x + w / 2, 0.08 + i * 0.445 + h / 2, 0.02), _v(w - 0.012, h, 0.30), 0.0); x += w + (0.12 if r.randf() < 0.2 else 0.0)
	m.mat(&"plaster", Color(0.45, 0.30, 0.22)).far(_v(0, 1.15, 0), _v(1.48, 2.28, 0.38)); m.solid(_v(0, 1.15, 0), _v(1.49, 2.3, 0.42))
	m.done(&"shelf", &"metal", 98.0, 24.0, 9.0, {bits = [[&"bit_panel", _t(-0.4, 0.5, 0)], [&"bit_panel", _t(0.4, 1.0, 0)], [&"bit_leg", _t(-0.7, 1.2, 0)], [&"bit_leg", _t(0.7, 1.4, 0)], [&"bit_paper", _t(-0.3, 1.0, 0.1)], [&"bit_paper", _t(0.3, 1.5, 0.1)], [&"bit_paper", _t(0.0, 1.9, 0.1)], [&"bit_paper", _t(0.2, 0.6, 0.1)]]})
	# a stack of archive boxes
	m = _n(); r.seed = 5
	for i in 4:
		m.push(_t(r.randf_range(-0.03, 0.03), 0.16 + i * 0.32, r.randf_range(-0.03, 0.03), r.randf_range(-0.12, 0.12))); m.mat(&"plaster", Color(0.62, 0.45, 0.28) * r.randf_range(0.85, 1.1)).box(Vector3.ZERO, _v(0.62, 0.31, 0.46), 0.0); m.mat(&"plaster", K.WHITE).box(_v(0, 0.02, 0.232), _v(0.24, 0.12, 0.005), 0.0); m.pop()
	m.mat(&"plaster", Color(0.62, 0.45, 0.28)).far(_v(0, 0.64, 0), _v(0.62, 1.28, 0.46)); m.solid(_v(0, 0.64, 0), _v(0.62, 1.28, 0.46)); m.done(&"boxes", &"wood", 44.0, 6.0, 5.0, {bits = [[&"box", _t(0, 0.16, 0)], [&"box", _t(0.02, 0.5, 0, 0.1)], [&"box", _t(0, 0.84, 0, -0.1)], [&"box", _t(0, 1.16, 0)]]})
	m = _n(); m.mat(&"plaster", Color(0.62, 0.45, 0.28)).box(Vector3.ZERO, _v(0.62, 0.31, 0.46), 0.0).solid(Vector3.ZERO, _v(0.62, 0.31, 0.46)); m.mat(&"plaster", K.WHITE).box(_v(0, 0.02, 0.232), _v(0.24, 0.12, 0.005), 0.0); m.far(Vector3.ZERO, _v(0.62, 0.31, 0.46)); m.done(&"box", &"wood", 11.0, 1e6, INF, {grip = 0.8})
	# a steel locker
	m = _n(); m.mat(&"metal", Color(1, 1, 1)).lump(_v(0, 1.05, 0), _v(1.2, 2.1, 0.56), 0.02); m.mat(&"metal", K.SOOT)
	for x in [-0.2, 0.2]: m.box(_v(x, 1.05, 0.283), _v(0.014, 2.0, 0.01), 0.0)
	for x in [-0.4, 0.0, 0.4]:
		m.box(_v(x + 0.13, 1.05, 0.29), _v(0.03, 0.14, 0.03), 0.0)
		for y in [1.75, 1.82, 1.89]: m.box(_v(x, y, 0.284), _v(0.2, 0.018, 0.01), 0.0)
	m.done(&"locker", &"metal", 104.0, 45.0, 17.0, {bits = [[&"bit_panel", _t(-0.4, 0.7, 0.3)], [&"bit_panel", _t(0, 1.2, 0.3)], [&"bit_panel", _t(0.4, 0.8, 0.3)], [&"bit_panel", _t(0, 1.8, 0)], [&"bit_leg", _t(0.5, 1.0, 0)]]})
	# the safe
	m = _n(); m.mat(&"metal", Color(0.16, 0.19, 0.20)).lump(_v(0, 0.62, 0), _v(1.0, 1.24, 0.95), 0.05); m.mat(&"metal", Color(0.24, 0.28, 0.29)).box(_v(0, 0.64, 0.49), _v(0.80, 1.0, 0.06), 0.02); m.mat(&"steel", K.MUSTARD).tube(_v(0.02, 0.70, 0.51), _v(0.02, 0.70, 0.58), 0.15, 0.13, 14).tube(_v(-0.24, 0.70, 0.51), _v(-0.24, 0.70, 0.57), 0.05, 0.05, 10)
	for i in 3: var a := TAU * i / 3; m.bar(_v(0.02, 0.70, 0.60), _v(0.02 + cos(a) * 0.24, 0.70 + sin(a) * 0.24, 0.60), 0.035)
	m.done(&"safe", &"metal", 880.0, 1e6, INF)

# ---- to sit in

static func lounge() -> void:
	for q in [[&"sofa", 2.3, 78.0], [&"armchair", 1.05, 38.0]]:
		var w: float = q[1]; var m := _n(); m.mat(&"carpet", Color(1, 1, 1)); var iw := w - 0.36
		m.box(_v(0, 0.24, 0), _v(w, 0.30, 0.94), 0.05).box(_v(0, 0.62, -0.38), _v(iw + 0.1, 0.62, 0.24), 0.07)
		for x in [-1.0, 1.0]: m.box(_v(x * (w - 0.18) / 2, 0.44, 0.02), _v(0.2, 0.52, 0.92), 0.06)
		var n := 2 if w > 2.0 else 1
		for i in n: m.box(_v(-iw / 2 + iw * (i + 0.5) / n, 0.44, 0.08), _v(iw / n - 0.02, 0.18, 0.72), 0.05)
		m.far(_v(0, 0.28, 0), _v(w, 0.5, 0.94)).far(_v(0, 0.66, -0.38), _v(w, 0.52, 0.24)); m.mat(&"metal", K.SOOT)
		for x in [-1.0, 1.0]: for z in [-0.36, 0.36]: m.box(_v(x * (w / 2 - 0.12), 0.05, z), _v(0.05, 0.1, 0.05), 0.0)
		m.solid(_v(0, 0.29, 0.02), _v(w, 0.5, 0.94)).solid(_v(0, 0.68, -0.38), _v(w, 0.52, 0.24))
		var b := [[&"bit_cushion", _t(-0.3, 0.5, 0.1)], [&"bit_cushion", _t(0.3, 0.7, -0.2)], [&"bit_board", _t(0, 0.3, 0)]]
		if n == 2: b.append_array([[&"bit_cushion", _t(-0.8, 0.5, 0)], [&"bit_cushion", _t(0.8, 0.5, 0)], [&"bit_board", _t(0.7, 0.3, 0)]])
		m.done(q[0], &"wood", q[2], 18.0, 12.0, {bounce = 0.12, bits = b})
	# a low table
	var m := _n(); m.mat(&"wood", K.WALNUT).box(_v(0, 0.40, 0), _v(1.3, 0.07, 0.7), 0.02).far(_v(0, 0.36, 0), _v(1.3, 0.14, 0.7)); m.mat(&"metal", K.SOOT).legs(1.2, 0.6, 0.38, 0.05); m.mat(&"plaster", K.CREAM).box(_v(-0.3, 0.445, 0.05), _v(0.3, 0.02, 0.22), 0.0); m.mat(&"plaster", K.RED).box(_v(-0.26, 0.465, 0.04), _v(0.28, 0.02, 0.2), 0.0)
	m.solid(_v(0, 0.22, 0), _v(1.3, 0.43, 0.7)); m.done(&"table_low", &"wood", 26.0, 10.0, 9.0, {top = 0.435, bits = [[&"bit_board", _t(-0.3, 0.4, 0)], [&"bit_board", _t(0.3, 0.4, 0)], [&"bit_leg", _t(0.5, 0.2, 0.2)]]})
	# a round table on one foot
	m = _n(); m.mat(&"plaster", K.WHITE).tube(_v(0, 0.76, 0), _v(0, 0.81, 0), 0.48, 0.48, 16).far(_v(0, 0.77, 0), _v(0.84, 0.08, 0.84)); m.mat(&"metal", K.SOOT).tube(_v(0, 0.03, 0), _v(0, 0.76, 0), 0.045, 0.045, 8, false).tube(_v(0, 0, 0), _v(0, 0.04, 0), 0.30, 0.27, 14)
	m.can(_v(0, 0.78, 0), 0.48, 0.06).can(_v(0, 0.38, 0), 0.16, 0.74); m.done(&"table_round", &"metal", 24.0, 10.0, 10.0, {top = 0.81, bits = [[&"bit_board", _t(0, 0.8, 0)], [&"bit_leg", _t(0, 0.4, 0)]]})
	# plants
	for q in [[&"plant", 1.0, 30.0], [&"palm", 1.75, 62.0]]:
		m = _n(); var s: float = q[1]; var r := RandomNumberGenerator.new(); r.seed = int(s * 10); m.mat(&"stone", Color(1.15, 0.80, 0.60) if s < 1.5 else K.CREAM).tube(_v(0, 0, 0), _v(0, 0.52, 0), 0.24 + s * 0.05, 0.30 + s * 0.06, 12).far(_v(0, 0.26, 0), _v(0.5, 0.52, 0.5)); m.mat(&"dirt").tube(_v(0, 0.5, 0), _v(0, 0.525, 0), 0.26 + s * 0.05, 0.26 + s * 0.05, 12)
		m.mat(&"wood", K.WALNUT, 0.0, true).tube(_v(0, 0.5, 0), _v(0.03, 0.5 + s * 0.6, 0.02), 0.045, 0.03, 5, false); m.mat(&"plaster", Color(0.10, 0.23, 0.075))
		var n := 9 if s < 1.5 else 13
		for i in n:
			var a := TAU * i / n * 2.4; var up := 0.5 + s * (0.25 + 0.55 * i / n); var ln := s * r.randf_range(0.42, 0.62); var d := _v(cos(a), 0, sin(a)); var side := _v(-sin(a), 0, cos(a)) * 0.15 * s; var mid := d * ln * 0.55 + Vector3.UP * (up + ln * 0.42); var tip := d * ln + Vector3.UP * (up + ln * 0.22); var foot := Vector3.UP * up
			m._col = Color(0.10, 0.23, 0.075) * r.randf_range(0.7, 1.5); m._col.a = 0.0
			m.tri(foot, mid - side, mid + side); m.tri(mid - side, tip, mid + side); m.tri(foot, mid + side, mid - side); m.tri(mid + side, tip, mid - side)
		m._col = Color(0.12, 0.25, 0.09); m.far(_v(0, 0.55 + s * 0.6, 0), _v(s * 0.8, s * 0.75, s * 0.8)); m.can(_v(0, 0.27, 0), 0.30 + s * 0.05, 0.54).can(_v(0, 0.55 + s * 0.45, 0), 0.10, s * 0.9)
		m.done(q[0], &"concrete", q[2], 8.0, 6.0, {act = &"dirt", bits = [[&"bit_pot", _t(0.1, 0.2, 0.1)], [&"bit_pot", _t(-0.1, 0.3, 0)], [&"bit_pot", _t(0, 0.4, -0.1, 1.0)]]})
	# a floor lamp, lit
	m = _n(); m.mat(&"metal", K.SOOT).tube(_v(0, 0, 0), _v(0, 0.04, 0), 0.19, 0.19, 12).tube(_v(0, 0.04, 0), _v(0, 1.62, 0), 0.02, 0.02, 6, false); m.mat(&"plaster", Color(1.0, 0.72, 0.42), 2.6).tube(_v(0, 1.52, 0), _v(0, 1.92, 0), 0.27, 0.20, 14, false).far(_v(0, 1.72, 0), _v(0.4, 0.4, 0.4))
	m.can(_v(0, 0.03, 0), 0.19, 0.06).can(_v(0, 0.95, 0), 0.04, 1.8).can(_v(0, 1.72, 0), 0.24, 0.4); m.done(&"lamp", &"metal", 8.0, 5.0, 7.0, {act = &"spark", bits = [[&"bit_leg", _t(0, 0.5, 0)], [&"bit_leg", _t(0, 1.2, 0)]]})
	for q in [[&"rug", 3.4, 2.4], [&"rug_small", 1.9, 1.3]]:
		m = _n(); m.mat(&"carpet", Color(1, 1, 1)).box(_v(0, 0.008, 0), _v(q[1], 0.016, q[2]), 0.0); m._col = Color(0.55, 0.5, 0.45); m._col.a = 0.0; m.box(_v(0, 0.010, 0), _v(q[1] * 0.86, 0.016, q[2] * 0.80), 0.0); m._col = Color(1, 1, 1, 0); m.box(_v(0, 0.012, 0), _v(q[1] * 0.80, 0.016, q[2] * 0.72), 0.0)
		m.done(q[0], &"wood", 5.0, 1e6, INF, {ghost = true})

# ---- machines

static func machines() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 3
	# a copier
	var m := _n(); m.mat(&"metal", K.CREAM).lump(_v(0, 0.52, 0), _v(1.15, 1.04, 0.72), 0.03); m.mat(&"metal", K.GREY).box(_v(0, 1.13, -0.03), _v(1.05, 0.16, 0.62), 0.03).far(_v(0, 1.12, -0.03), _v(1.05, 0.16, 0.62)); m.mat(&"metal", K.INK).box(_v(0, 0.80, 0.362), _v(1.0, 0.1, 0.02), 0.0).box(_v(0.36, 1.08, 0.33), _v(0.34, 0.03, 0.18), 0.0); m.mat(&"plaster", Color(0.3, 0.75, 0.9), 2.0).box(_v(0.36, 1.10, 0.33), _v(0.2, 0.01, 0.12), 0.0); m.mat(&"metal", K.GREY)
	for y in [0.22, 0.42, 0.62]: m.box(_v(0, y, 0.362), _v(1.0, 0.012, 0.012), 0.0).box(_v(0, y + 0.13, 0.37), _v(0.3, 0.03, 0.02), 0.0)
	m.mat(&"plaster", K.WHITE).box(_v(-0.70, 0.82, 0.05), _v(0.3, 0.03, 0.4), 0.0)
	m.done(&"copier", &"metal", 145.0, 45.0, 15.0, {act = &"spark", top = 1.2, bits = [[&"bit_panel", _t(-0.3, 0.5, 0.3)], [&"bit_panel", _t(0.3, 0.8, 0.3)], [&"bit_panel", _t(0, 1.1, 0)], [&"bit_paper", _t(0, 0.8, 0)], [&"bit_paper", _t(0.2, 0.9, 0)], [&"bit_paper", _t(-0.2, 1.0, 0)]]})
	# a rack of servers: heavy, and it bites when it breaks
	m = _n(); m.mat(&"metal", K.INK).lump(_v(0, 1.12, 0), _v(0.80, 2.24, 1.05), 0.02); m.mat(&"metal", K.SOOT)
	for i in 12: m.box(_v(0, 0.22 + i * 0.165, 0.53), _v(0.70, 0.135, 0.03), 0.0)
	for i in 34: m.mat(&"plaster", [Color(0.15, 1.0, 0.45), Color(0.2, 0.7, 1.0), Color(1.0, 0.55, 0.1)][r.randi() % 3], 5.0); var y := 0.22 + (i % 12) * 0.165; var x := -0.31 + r.randi() % 11 * 0.058; m.quad(_v(x, y + 0.028, 0.547), _v(x + 0.034, y + 0.028, 0.547), _v(x + 0.034, y, 0.547), _v(x, y, 0.547))
	m.shine(0.8, Color(0.2, 0.75, 1.0), _v(0, 1.1, 0.6), _v(0.7, 1.9, 0.05)); m.done(&"rack", &"metal", 460.0, 60.0, 9.0, {act = &"arc", reach = 6.5, bits = [[&"bit_panel", _t(0, 0.4, 0.4)], [&"bit_panel", _t(0, 0.9, 0.3)], [&"bit_panel", _t(0, 1.5, 0.2)], [&"bit_panel", _t(0.3, 1.9, 0)], [&"bit_leg", _t(-0.3, 1.2, 0.3)]]})
	# a machine full of cans
	for q in [[&"vending", K.RED, Color(1.0, 0.50, 0.32)], [&"vending_blue", K.NAVY, Color(0.45, 0.75, 1.0)]]:
		m = _n(); m.mat(&"metal", q[1]).lump(_v(0, 1.02, 0), _v(1.10, 2.04, 0.88), 0.04); m.mat(&"plaster", q[2], 1.6).box(_v(-0.14, 1.20, 0.442), _v(0.72, 1.40, 0.02), 0.0); m.mat(&"metal", K.INK).box(_v(0.38, 1.25, 0.445), _v(0.22, 0.7, 0.03), 0.0).box(_v(-0.1, 0.26, 0.445), _v(0.7, 0.22, 0.03), 0.0); m.mat(&"plaster", Color(0.6, 1.0, 0.7), 3.0).box(_v(0.38, 1.48, 0.462), _v(0.14, 0.05, 0.005), 0.0)
		for i in 5: for j in 5: m.mat(&"plaster", [K.WHITE, K.MUSTARD, K.TEAL, K.RED, K.NAVY][(i * 2 + j) % 5], 0.5).box(_v(-0.41 + j * 0.135, 0.68 + i * 0.27, 0.455), _v(0.085, 0.17, 0.02), 0.0)
		m.done(q[0], &"metal", 310.0, 55.0, 14.0, {act = &"cans", bits = [[&"bit_panel", _t(0, 1.2, 0.4)], [&"bit_panel", _t(0.2, 0.6, 0.4)], [&"bit_shard", _t(-0.1, 1.4, 0.45)], [&"bit_shard", _t(-0.2, 0.9, 0.45)]]})
	# a water cooler
	m = _n(); m.mat(&"metal", K.WHITE).box(_v(0, 0.50, 0), _v(0.36, 1.0, 0.36), 0.02).far(_v(0, 0.5, 0), _v(0.36, 1.0, 0.36)); m.mat(&"metal", K.INK).box(_v(0, 0.72, 0.182), _v(0.22, 0.2, 0.01), 0.0); m.mat(&"plaster", Color(0.10, 0.42, 0.62), 0.25).tube(_v(0, 1.0, 0), _v(0, 1.08, 0), 0.07, 0.15, 12, false).tube(_v(0, 1.08, 0), _v(0, 1.42, 0), 0.155, 0.155, 12).far(_v(0, 1.24, 0), _v(0.28, 0.42, 0.28))
	m.solid(_v(0, 0.5, 0), _v(0.36, 1.0, 0.36)).can(_v(0, 1.23, 0), 0.155, 0.4); m.done(&"cooler", &"metal", 32.0, 8.0, 7.0, {act = &"water", bits = [[&"bit_panel", _t(0, 0.5, 0)], [&"bit_shard", _t(0, 1.2, 0)]]})
	# a fire extinguisher: hit it and it takes off
	m = _n(); m.mat(&"metal", K.RED).tube(_v(0, 0.02, 0), _v(0, 0.56, 0), 0.105, 0.105, 12, true).tube(_v(0, 0.56, 0), _v(0, 0.66, 0), 0.105, 0.04, 12, false); m.mat(&"metal", K.INK).box(_v(0, 0.71, 0.02), _v(0.05, 0.1, 0.16), 0.0).bar(_v(0, 0.68, 0.09), _v(0, 0.34, 0.14), 0.03); m.mat(&"plaster", K.CREAM).tube(_v(0, 0.28, 0), _v(0, 0.40, 0), 0.107, 0.107, 12, false)
	m.can(_v(0, 0.34, 0), 0.11, 0.68); m.done(&"extinguisher", &"metal", 13.0, 5.0, 12.0, {act = &"jet"})

# ---- the lobby

static func lobby() -> void:
	# the front desk: stone, with the name on it
	var m := _n(); m.mat(&"stone", K.WHITE).lump(_v(0, 0.56, 0.18), _v(4.4, 1.12, 0.5), 0.04); m.mat(&"wood", K.WALNUT).box(_v(0, 0.80, -0.32), _v(4.2, 0.06, 0.6), 0.0).box(_v(0, 1.14, 0.2), _v(4.5, 0.06, 0.62), 0.02).far(_v(0, 0.6, -0.3), _v(4.2, 0.5, 0.6)); m.mat(&"steel", K.MUSTARD); CityWords.write(m, "MERIDIAN", _v(0, 0.62, 0.43), 0.42, 0.19, 0.03)
	m.solid(_v(0, 0.80, -0.32), _v(4.2, 0.06, 0.6)); m.mat(&"plaster", Color(1.0, 0.78, 0.45), 2.5).box(_v(0, 0.06, 0.435), _v(4.2, 0.03, 0.01), 0.0)
	m.done(&"reception", &"concrete", 740.0, 90.0, 11.0, {top = 1.17, bits = [[&"bit_board", _t(-1.4, 1.1, 0)], [&"bit_board", _t(0, 1.1, 0)], [&"bit_board", _t(1.4, 1.1, 0)], [&"stone_block", _t(-1.5, 0.5, 0.2)], [&"stone_block", _t(-0.5, 0.5, 0.2)], [&"stone_block", _t(0.5, 0.5, 0.2)], [&"stone_block", _t(1.5, 0.5, 0.2)]]})
	m = _n(); m.mat(&"stone", K.WHITE).lump(Vector3.ZERO, _v(0.95, 0.9, 0.46), 0.04); m.done(&"stone_block", &"concrete", 165.0, 1e6, INF, {})
	# gates to the lifts
	m = _n(); m.mat(&"steel", Color(1.5, 1.5, 1.5)).lump(_v(0, 0.52, 0), _v(0.30, 1.04, 1.5), 0.03); m.glass(Color(0.6, 0.75, 0.75)).box(_v(0.42, 0.62, 0.1), _v(0.5, 0.72, 0.02), 0.0); m.mat(&"plaster", Color(0.2, 1.0, 0.5), 3.0).box(_v(0, 1.05, 0.5), _v(0.14, 0.012, 0.22), 0.0)
	m.done(&"gate", &"metal", 92.0, 28.0, 11.0, {bits = [[&"bit_panel", _t(0, 0.6, 0.4)], [&"bit_panel", _t(0, 0.6, -0.4)], [&"bit_shard", _t(0.4, 0.6, 0)]]})
	# a big bronze ring standing on its block: the lobby's sculpture, and a hammer
	m = _n(); m.mat(&"stone", K.CREAM).lump(_v(0, 0.35, 0), _v(1.7, 0.7, 1.1), 0.05); m.mat(&"metal", Color(0.50, 0.24, 0.07)); var n := 18; var big := 1.35; var o := _v(0, 0.7 + big + 0.12, 0)
	for i in n:
		var a := TAU * i / n; var t := 0.17 + 0.09 * sin(a * 1.0 + 0.6)
		m.push(Transform3D(Basis(Vector3.BACK, a), o)); m.box(_v(big, 0, 0), _v(t * 2, big * TAU / n * 1.12, 0.46), 0.05); m.pop()
		if i % 3 == 0: m.push(Transform3D(Basis(Vector3.BACK, a), o)); m.solid(_v(big, 0, 0), _v(0.34, big * TAU / 6 * 0.96, 0.46)); m.far(_v(big, 0, 0), _v(0.34, big * TAU / 6 * 0.98, 0.46)); m.pop()
	m.done(&"ring", &"metal", 1650.0, 1e6, INF)
	# rings of light that hang in the hall
	m = _n(); m.mat(&"metal", K.SOOT); var rr := 1.6
	for k in 2:
		var y := -1.5 - k * 0.75; var q := rr * (1.0 - 0.38 * k)
		m.mat(&"metal", K.INK).lathe(PackedVector2Array([Vector2(q - 0.09, y + 0.16), Vector2(q - 0.09, y), Vector2(q + 0.09, y), Vector2(q + 0.09, y + 0.16), Vector2(q - 0.09, y + 0.16)]), 24)
		m.mat(&"plaster", Color(1.0, 0.80, 0.52), 4.0).lathe(PackedVector2Array([Vector2(q - 0.075, y - 0.004), Vector2(q + 0.075, y - 0.004)]), 24); m.lathe(PackedVector2Array([Vector2(q + 0.075, y - 0.004), Vector2(q - 0.075, y - 0.004)]), 24)
		m.can(_v(0, y + 0.08, 0), q + 0.1, 0.2)        # a disc: a hook through the middle holds as well
	m.mat(&"steel", K.GREY)
	for i in 3: var a := TAU * i / 3; m.bar(_v(0, 0, 0), _v(cos(a) * rr, -1.36, sin(a) * rr), 0.02).bar(_v(cos(a) * rr, -1.4, sin(a) * rr), _v(cos(a) * rr * 0.62, -2.1, sin(a) * rr * 0.62), 0.02)
	m.mat(&"plaster", Color(1.0, 0.80, 0.52), 1.0).far(_v(0, -1.45, 0), _v(3.2, 0.1, 3.2)); m.shine(16.0, Color(1.0, 0.80, 0.52), _v(0, -1.7, 0), _v(2.6, 0.5, 2.6))
	m.done(&"rings", &"metal", 260.0, 60.0, 9.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_leg", _t(1.4, -1.4, 0)], [&"bit_leg", _t(-1.4, -1.4, 0)], [&"bit_leg", _t(0, -1.4, 1.4)], [&"bit_leg", _t(0, -1.4, -1.4)], [&"bit_shard", _t(0.8, -2.0, 0)], [&"bit_shard", _t(-0.8, -2.0, 0)]]})
	# a lamp under the ceiling of a room
	m = _n(); m.mat(&"steel", K.GREY).bar(Vector3.ZERO, _v(0, -0.85, 0), 0.02); m.mat(&"metal", Color(1, 1, 1)).lathe(PackedVector2Array([Vector2(0.09, -0.93), Vector2(0.33, -1.15), Vector2(0.34, -1.14), Vector2(0.10, -0.90), Vector2(0.05, -0.82)]), 14); m.mat(&"plaster", Color(1.0, 0.80, 0.50), 5.0).tube(_v(0, -0.98, 0), _v(0, -1.10, 0), 0.09, 0.14, 10)
	m.can(_v(0, -1.02, 0), 0.30, 0.28); m.done(&"pendant", &"metal", 7.0, 3.0, 6.0, {hold = InsideKind.CEILING, act = &"spark", bits = [[&"bit_shard", _t(0, -1.0, 0)]]})
	# a television on the wall
	m = _n(); m.mat(&"metal", K.INK).box(_v(0, 0, 0.06), _v(2.3, 1.34, 0.10), 0.02).far(_v(0, 0, 0.06), _v(2.3, 1.34, 0.1)); m.mat(&"plaster", Color(0.10, 0.22, 0.34), 1.2).quad(_v(-1.1, 0.62, 0.112), _v(1.1, 0.62, 0.112), _v(1.1, -0.62, 0.112), _v(-1.1, -0.62, 0.112)).far(_v(0, 0, 0.10), _v(2.2, 1.24, 0.05)); m.mat(&"plaster", Color(1.0, 0.55, 0.22), 1.8)
	for i in 7: var h: float = [0.3, 0.5, 0.42, 0.7, 0.62, 0.85, 0.95][i]; m.quad(_v(-0.95 + i * 0.27, -0.45 + h, 0.114), _v(-0.78 + i * 0.27, -0.45 + h, 0.114), _v(-0.78 + i * 0.27, -0.45, 0.114), _v(-0.95 + i * 0.27, -0.45, 0.114))
	m.solid(_v(0, 0, 0.06), _v(2.3, 1.34, 0.12)); m.done(&"tv_wall", &"glass", 38.0, 8.0, 6.0, {hold = InsideKind.WALL, act = &"spark", bits = [[&"bit_shard", _t(-0.6, 0, 0.1)], [&"bit_shard", _t(0.6, 0.2, 0.1)], [&"bit_shard", _t(0, -0.3, 0.1)], [&"bit_panel", _t(0, 0, 0)]]})
	# pictures
	for q in [[&"picture_a", K.ORANGE, K.NAVY], [&"picture_b", K.TEAL, K.MUSTARD], [&"picture_c", K.CREAM, K.RED]]:
		m = _n(); m.mat(&"wood", K.WALNUT).box(_v(0, 0, 0.025), _v(1.25, 0.95, 0.05), 0.0); m.mat(&"plaster", q[1]).quad(_v(-0.56, 0.41, 0.052), _v(0.56, 0.41, 0.052), _v(0.56, -0.41, 0.052), _v(-0.56, -0.41, 0.052)); m.mat(&"plaster", q[2]).tube(_v(0.12, 0.04, 0.052), _v(0.12, 0.04, 0.056), 0.24, 0.24, 18).quad(_v(-0.56, -0.12, 0.058), _v(0.56, -0.24, 0.058), _v(0.56, -0.41, 0.058), _v(-0.56, -0.41, 0.058))
		m.solid(_v(0, 0, 0.03), _v(1.25, 0.95, 0.06)); m.done(q[0], &"wood", 6.0, 4.0, 6.0, {hold = InsideKind.WALL, bits = [[&"bit_board", _t(0, 0, 0)], [&"bit_shard", _t(0.2, 0, 0.05)]]})

# ---- the gym under the roof

static func gym() -> void:
	var m := _n(); m.mat(&"metal", K.INK).box(_v(0, 0.12, 0.1), _v(0.9, 0.2, 1.9), 0.03).far(_v(0, 0.12, 0.1), _v(0.9, 0.2, 1.9)); m.mat(&"metal", K.INK * 0.6).box(_v(0, 0.225, 0.12), _v(0.62, 0.02, 1.7), 0.0); m.mat(&"steel", Color(1.3, 1.3, 1.3))
	for x in [-0.42, 0.42]: m.bar(_v(x, 0.2, -0.75), _v(x, 1.25, -0.85), 0.07).bar(_v(x, 1.0, -0.82), _v(x, 1.0, -0.1), 0.05)
	m.mat(&"metal", K.INK).box(_v(0, 1.35, -0.86), _v(0.86, 0.4, 0.09), 0.02); m.mat(&"plaster", Color(0.03, 0.10, 0.12), 1.0).box(_v(0, 1.38, -0.812), _v(0.5, 0.22, 0.005), 0.0); m.mat(&"plaster", Color(0.10, 1.0, 0.45), 2.0)
	for i in 7: var y: float = [1.36, 1.40, 1.44, 1.42, 1.46, 1.38, 1.35][i]; m.quad(_v(-0.21 + i * 0.062, y, -0.808), _v(-0.17 + i * 0.062, y, -0.808), _v(-0.17 + i * 0.062, 1.30, -0.808), _v(-0.21 + i * 0.062, 1.30, -0.808))
	m.solid(_v(0, 0.12, 0.1), _v(0.9, 0.24, 1.9)).solid(_v(0, 0.85, -0.84), _v(0.9, 1.4, 0.14))
	m.done(&"treadmill", &"metal", 128.0, 40.0, 14.0, {act = &"spark", bits = [[&"bit_panel", _t(0, 0.2, 0.3)], [&"bit_panel", _t(0, 0.2, -0.4)], [&"bit_leg", _t(0.4, 0.8, -0.8)], [&"bit_leg", _t(-0.4, 0.8, -0.8)]]})
	# a barbell with its discs: thrown, it is a javelin of 140 kilos
	m = _n(); m.mat(&"steel", Color(1.6, 1.6, 1.6)).tube(_v(-1.1, 0.24, 0), _v(1.1, 0.24, 0), 0.025, 0.025, 8); m.mat(&"metal", K.INK)
	for s in [-1.0, 1.0]: m.tube(_v(s * 0.74, 0.24, 0), _v(s * 0.86, 0.24, 0), 0.24, 0.24, 18); m.mat(&"metal", K.RED).tube(_v(s * 0.87, 0.24, 0), _v(s * 0.94, 0.24, 0), 0.19, 0.19, 16); m.mat(&"metal", K.INK).can(_v(s * 0.84, 0.24, 0), 0.24, 0.20, Basis(Vector3.BACK, PI / 2))
	m.solid(_v(0, 0.24, 0), _v(2.2, 0.05, 0.05)); m.done(&"barbell", &"metal", 140.0, 1e6, INF, {grip = 0.5})
	m = _n(); m.mat(&"metal", K.INK).box(_v(0, 0.5, -0.05), _v(2.0, 0.08, 0.5), 0.0).box(_v(0, 0.9, -0.18), _v(2.0, 0.08, 0.4), 0.0)
	for x in [-0.95, 0.95]: m.box(_v(x, 0.5, -0.1), _v(0.08, 1.0, 0.6), 0.0)
	for i in 6: for y in [0.60, 1.0]: m.mat(&"metal", [K.RED, K.MUSTARD, K.TEAL][i % 3]).tube(_v(-0.78 + i * 0.31, y, -0.24 + (0.0 if y > 0.8 else 0.12)), _v(-0.78 + i * 0.31, y, -0.08 + (0.0 if y > 0.8 else 0.12)), 0.09, 0.09, 8)
	m.mat(&"metal", K.SOOT).far(_v(0, 0.55, -0.1), _v(2.0, 1.1, 0.5)); m.solid(_v(0, 0.55, -0.1), _v(2.0, 1.1, 0.55)); m.done(&"weights", &"metal", 240.0, 60.0, 14.0, {bits = [[&"kettle", _t(-0.6, 0.7, 0.1)], [&"kettle", _t(0, 0.7, 0.1)], [&"kettle", _t(0.6, 0.7, 0.1)], [&"kettle", _t(-0.3, 1.1, 0)], [&"kettle", _t(0.3, 1.1, 0)], [&"bit_leg", _t(0.9, 0.5, 0)], [&"bit_panel", _t(0, 0.9, 0)]]})
	m = _n(); m.mat(&"metal", K.INK).lathe(PackedVector2Array([Vector2(0.0, -0.13), Vector2(0.09, -0.13), Vector2(0.16, -0.04), Vector2(0.14, 0.08), Vector2(0.05, 0.13), Vector2(0.0, 0.13)]), 12, 0.0, TAU, 80.0).box(_v(0, 0.21, 0), _v(0.2, 0.035, 0.035), 0.0).box(_v(-0.09, 0.15, 0), _v(0.035, 0.14, 0.035), 0.0).box(_v(0.09, 0.15, 0), _v(0.035, 0.14, 0.035), 0.0)
	m.ball(Vector3.ZERO, 0.15); m.done(&"kettle", &"metal", 32.0, 1e6, INF, {bounce = 0.1})
	# a punch bag on its chain
	m = _n(); m.mat(&"steel", K.GREY).bar(Vector3.ZERO, _v(0, -1.9, 0), 0.03); m.mat(&"carpet", K.RED).tube(_v(0, -1.9, 0), _v(0, -3.1, 0), 0.24, 0.24, 14).far(_v(0, -2.5, 0), _v(0.44, 1.2, 0.44)); m.mat(&"metal", K.INK).tube(_v(0, -2.0, 0), _v(0, -2.12, 0), 0.245, 0.245, 14, false)
	m.can(_v(0, -2.5, 0), 0.24, 1.2); m.done(&"bag", &"wood", 75.0, 90.0, INF, {hold = InsideKind.CEILING, bounce = 0.3, cling = 45.0})
