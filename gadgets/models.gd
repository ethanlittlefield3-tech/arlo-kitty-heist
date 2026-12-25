class_name GadgetModels
## What the gadgets look like, made once and shared: the exo's off-white and orange on dark steel.

const WHITE := Color(0.84, 0.82, 0.77)
const ORANGE := Color(0.93, 0.33, 0.05)
const STEEL := Color(0.13, 0.135, 0.15)
const PULL := Color(0.36, 0.78, 1.0)
const PUSH := Color(1.0, 0.45, 0.12)

static var _made := {}


static func paint(tint: Color, rough := 0.46, metal := 0.0) -> StandardMaterial3D:
	var key := "p%s%s%s" % [tint, rough, metal]
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = rough
		m.metallic = metal
		m.clearcoat_enabled = metal < 0.1
		m.clearcoat = 0.25
		m.clearcoat_roughness = 0.35
		_made[key] = m
	return _made[key]


static func steel() -> StandardMaterial3D:
	return paint(STEEL, 0.38, 0.85)


static func lamp(tint: Color, bright := 5.0) -> StandardMaterial3D:
	var key := "l%s%s" % [tint, bright]
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint * 0.3
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = bright
		_made[key] = m
	return _made[key]


static func _instance(called: StringName, make: Callable) -> MeshInstance3D:
	if not _made.has(called):
		_made[called] = make.call()
	var m := MeshInstance3D.new()
	m.mesh = _made[called]
	return m


## The end of a tether: a dart that bites with three claws. It points along -Z, into the thing.
static func clamp_end() -> Node3D:
	return _instance(&"clamp", func() -> ArrayMesh:
		var s := GadgetShaper.new()
		var lie := GadgetShaper.lie()
		# Along +Z, out of the surface: spike, collar, body, eye for the cable.
		s.turn(steel(), [Vector2(0.0, -0.05), Vector2(0.035, 0.03), Vector2(0.05, 0.05), Vector2(0.05, 0.1)], 12, lie)
		s.turn(paint(WHITE), [Vector2(0.05, 0.09), Vector2(0.105, 0.09), Vector2(0.12, 0.105), Vector2(0.12, 0.2), Vector2(0.1, 0.23), Vector2(0.06, 0.23)], 18, lie)
		s.turn(paint(ORANGE), [Vector2(0.121, 0.13), Vector2(0.132, 0.137), Vector2(0.132, 0.163), Vector2(0.121, 0.17)], 18, lie)
		s.turn(steel(), [Vector2(0.05, 0.22), Vector2(0.05, 0.27), Vector2(0.034, 0.31), Vector2(0.0, 0.31)], 12, lie)
		for i in 3:
			var turn := Basis(Vector3.BACK, TAU * i / 3.0)
			s.block(paint(ORANGE), Vector3(0.05, 0.15, 0.045), Transform3D(turn * Basis(Vector3.RIGHT, -0.62), turn * Vector3(0.0, 0.15, 0.085)), 0.01)
			s.block(steel(), Vector3(0.036, 0.04, 0.12), Transform3D(turn * Basis(Vector3.RIGHT, 0.25), turn * Vector3(0.0, 0.205, 0.02)), 0.008, 0.7)
		return s.done())


## The gravity puck: a flat drum with three vanes on a ring that spins round a bright core.
static func puck() -> Node3D:
	var root := Node3D.new()
	var body := _instance(&"puck", func() -> ArrayMesh:
		var s := GadgetShaper.new()
		s.turn(steel(), [Vector2(0.0, -0.06), Vector2(0.2, -0.06), Vector2(0.25, -0.02), Vector2(0.25, 0.02), Vector2(0.17, 0.05), Vector2(0.17, 0.02), Vector2(0.0, 0.02)], 28)
		for i in 3:
			var turn := Basis(Vector3.UP, TAU * i / 3.0)
			s.block(steel(), Vector3(0.05, 0.035, 0.12), Transform3D(turn, turn * Vector3(0, -0.045, 0.27)), 0.008, 0.8)
		return s.done())
	root.add_child(body)
	var spin := _instance(&"puck_spin", func() -> ArrayMesh:
		var s := GadgetShaper.new()
		s.turn(paint(WHITE), [Vector2(0.18, 0.03), Vector2(0.262, 0.03), Vector2(0.29, 0.05), Vector2(0.29, 0.085), Vector2(0.262, 0.105), Vector2(0.2, 0.105), Vector2(0.18, 0.09), Vector2(0.18, 0.03)], 28)
		for i in 3:
			var turn := Basis(Vector3.UP, TAU * i / 3.0 + 0.5)
			s.block(paint(ORANGE), Vector3(0.11, 0.05, 0.06), Transform3D(turn * Basis(Vector3.UP, 0.5), turn * Vector3(0, 0.075, 0.29)), 0.012)
		return s.done())
	spin.name = "Spin"
	root.add_child(spin)
	var lamp_ := _instance(&"puck_lamp", func() -> ArrayMesh:
		var s := GadgetShaper.new()
		s.turn(lamp(PULL, 7.0), [Vector2(0.155, 0.0), Vector2(0.155, 0.045), Vector2(0.12, 0.085), Vector2(0.05, 0.1), Vector2(0.0, 0.1)], 20)
		return s.done())
	lamp_.name = "Lamp"
	lamp_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lamp_)
	return root


## The resonator: a tuning fork as long as a forearm on a claw foot. It points along -Z into the
## thing; the two tines are nodes of their own, so that they can swing.
static func fork() -> Node3D:
	var root := Node3D.new()
	root.add_child(_instance(&"fork", func() -> ArrayMesh:
		var s := GadgetShaper.new()
		var lie := GadgetShaper.lie()
		s.turn(steel(), [Vector2(0.0, -0.08), Vector2(0.03, 0.02), Vector2(0.05, 0.05), Vector2(0.05, 0.1)], 12, lie)
		s.turn(paint(WHITE), [Vector2(0.05, 0.08), Vector2(0.11, 0.08), Vector2(0.125, 0.095), Vector2(0.125, 0.2), Vector2(0.1, 0.225), Vector2(0.05, 0.225)], 20, lie)
		s.turn(steel(), [Vector2(0.05, 0.22), Vector2(0.05, 0.3)], 12, lie)
		# The bridge the tines grow out of.
		s.block(steel(), Vector3(0.24, 0.075, 0.07), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.33)), 0.014)
		for i in 3:
			var turn := Basis(Vector3.BACK, TAU * i / 3.0 + 0.5)
			s.block(paint(ORANGE), Vector3(0.05, 0.14, 0.04), Transform3D(turn * Basis(Vector3.RIGHT, -0.62), turn * Vector3(0.0, 0.15, 0.08)), 0.01)
			s.block(steel(), Vector3(0.034, 0.04, 0.12), Transform3D(turn * Basis(Vector3.RIGHT, 0.25), turn * Vector3(0.0, 0.2, 0.015)), 0.008, 0.7)
		return s.done()))
	for side: float in [-1.0, 1.0]:
		var tine := _instance(&"fork_tine", func() -> ArrayMesh:
			var s := GadgetShaper.new()
			s.block(steel(), Vector3(0.05, 0.07, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.27)), 0.012)
			s.block(paint(ORANGE), Vector3(0.062, 0.082, 0.07), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.45)), 0.012)
			return s.done())
		tine.name = "TineL" if side < 0.0 else "TineR"
		tine.position = Vector3(side * 0.092, 0, 0.33)
		root.add_child(tine)
	var ring := _instance(&"fork_lamp", func() -> ArrayMesh:
		var s := GadgetShaper.new()
		s.turn(lamp(PUSH, 6.0), [Vector2(0.126, 0.13), Vector2(0.136, 0.135), Vector2(0.136, 0.16), Vector2(0.126, 0.165)], 24, GadgetShaper.lie())
		return s.done())
	ring.name = "Lamp"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	return root
