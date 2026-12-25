class_name CityMats extends RefCounted
## The city's shared materials. Nearly everything is `solid()`: one shader, one texture array,
## and each corner of a mesh says which surface it is made of (CityMesher.LAYER).

static var _m := {}

static func solid() -> ShaderMaterial: return _mat(&"solid", "res://city/shaders/solid.gdshader")
static func glass() -> ShaderMaterial: return _mat(&"glass", "res://city/shaders/glass.gdshader")
static func leaves() -> ShaderMaterial: return _mat(&"leaves", "res://city/shaders/leaves.gdshader")

static func _mat(key: StringName, path: String) -> ShaderMaterial:
	if not _m.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		for p in [["t_alb", "arch_alb.webp"], ["t_nrm", "arch_nrm.webp"], ["t_orm", "arch_orm.webp"], ["t_grime", "grime.png"], ["t_cracks", "cracks.png"], ["t_kind", "ground_kind.png"]]:
			m.set_shader_parameter(p[0], load("res://city/textures/" + p[1]))
		m.resource_name = key
		_m[key] = m
	return _m[key]
