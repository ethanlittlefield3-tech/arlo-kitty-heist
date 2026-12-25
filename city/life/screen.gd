class_name CityScreen extends RefCounted
## Big light screens on the houses: a frame, a wall of lamps, a walk along the foot to stand on. Hooked
## and hit like any other part; two and a half tonnes when it comes down.

static var _m: ShaderMaterial

static func mat() -> ShaderMaterial:
	if _m == null: _m = ShaderMaterial.new(); _m.shader = preload("res://city/life/screen.gdshader"); _m.set_shader_parameter(&"pictures", preload("res://city/life/screens.png")); _m.resource_name = &"screen"
	return _m

## `w` wide and half as high, its middle at the origin, looking along +z. `out`: how far the wall is behind it.
static func piece(w: float, out := 0.9) -> StringName:
	var id := StringName("sc_%d_%d" % [roundi(w * 10), roundi(out * 100)])
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := w * 0.5; var x := w / 2 + 0.16; var y := h / 2 + 0.16
	m.mat(&"metal", Color(0.055, 0.058, 0.066)).block(Vector3(0, 0, -0.18), Vector3(w + 0.1, h + 0.1, 0.30), 0.0)
	for s in [-1.0, 1.0]: m.box(Vector3(s * x, 0, -0.10), Vector3(0.32, h + 0.64, 0.56), 0.04).box(Vector3(0, s * y, -0.10), Vector3(w + 0.64, 0.32, 0.56), 0.04)
	m.mat(&"metal", CityKit.DIM)
	for i in 4: m.box(Vector3((i - 1.5) * w / 4.0, 0, -0.42), Vector3(0.16, h, 0.18), 0.0)
	for i in 2:
		for s in [-1.0, 1.0]: m.bar(Vector3(s * w * 0.32, (i - 0.5) * h * 0.7, -0.4), Vector3(s * w * 0.32, (i - 0.5) * h * 0.7, -out - 0.1), 0.18)
	m.mat(&"tread", CityKit.COOL).box(Vector3(0, -y - 0.22, 0.42), Vector3(w + 0.4, 0.07, 0.9), 0.0); m.mat(&"metal", CityKit.SAFETY).box(Vector3(0, -y - 0.22, 0.88), Vector3(w + 0.4, 0.14, 0.05), 0.0)
	m.mat(&"plaster", Color(0.95, 0.10, 0.05), 3.0)
	for s in [-1.0, 1.0]: m.box(Vector3(s * x, y + 0.24, -0.1), Vector3(0.14, 0.14, 0.14), 0.0)
	m.use(&"screen"); m._layer = 0.0; m._glow = 0.0; m._col = Color.WHITE; var q := -1
	for c in [[-1, 1, 0, 0], [1, 1, 1, 0], [1, -1, 1, 1], [-1, -1, 0, 1]]:
		var v := m.vert(Vector3(c[0] * w / 2, c[1] * h / 2, 0.0), Vector3.BACK, Vector2(c[2], c[3])); if q < 0: q = v
	m.b.i.append_array([q, q + 1, q + 2, q, q + 2, q + 3]); m.lamps.append([Vector3(0, 0, 0.1), Vector3(w, h, 0.1), Color(0.75, 0.42, 0.26), 2, 1.1])
	m.solid(Vector3(0, 0, -0.1), Vector3(w + 0.64, h + 0.64, 0.56)).solid(Vector3(0, -y - 0.22, 0.42), Vector3(w + 0.4, 0.12, 0.9))
	return CityKit.put(m.piece(id, &"steel", 28.0 * w * h, 55.0, Vector3i(roundi(w / 1.7), roundi(h / 1.7), 1)))

## The same on two masts, for a roof: stands on y = 0.
static func stand(w: float) -> StringName:
	var id := StringName("sc_stand_%d" % roundi(w * 10))
	if CityKit.has(id): return id
	var m := CityMesher.new(); var h := w * 0.5 + 1.6; m.mat(&"metal", CityStreet.POLE)
	for s in [-1.0, 1.0]: m.block(Vector3(s * w * 0.32, h / 2, -0.55), Vector3(0.34, h, 0.34), 0.0); m.bar(Vector3(s * w * 0.32, 0.1, -3.0), Vector3(s * w * 0.32, h - 0.4, -0.7), 0.18); m.box(Vector3(s * w * 0.32, 0.04, -1.6), Vector3(0.7, 0.08, 3.6), 0.0)
	return CityKit.put(m.piece(id, &"steel", 700.0, 80.0, Vector3i(2, 4, 1)))
