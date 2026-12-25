class_name CityWind extends RefCounted
## What a bang does to leaves, grass and cloth: a wave runs out from it and shakes what it meets.
## Every shader that includes wind.gdshaderinc joins with `join(material)`.

static var _all: Array[ShaderMaterial] = []
static var _reach := 0.0
static var _age := 99.0

static func join(m: ShaderMaterial) -> ShaderMaterial:
	if m not in _all: _all.append(m)
	m.set_shader_parameter(&"blast_age", 99.0)
	return m

## A bang at `at` that is felt `reach` metres away. A small one never cuts a big one short.
static func blow(at: Vector3, reach: float) -> void:
	if _age < 0.6 and reach <= _reach: return
	_reach = reach; _age = 0.0
	for m in _all: m.set_shader_parameter(&"blast", Vector4(at.x, at.y, at.z, reach)); m.set_shader_parameter(&"blast_age", 0.0)

static func tick(dt: float) -> void:
	if _age > 4.0: return
	_age += dt
	for m in _all: m.set_shader_parameter(&"blast_age", _age)
