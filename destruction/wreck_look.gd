class_name WreckLook
## What broken pieces look like inside, and the material for anything that has none of its own.
## The city's mesh builder keeps its surfaces in one texture array; when it is there, cut faces
## use its layers, so a broken wall and the building it came from match.

const MESHER := "res://city/kit/mesher.gd"

## Inside of each stuff: which layer of the city's textures, and a tint over it.
const INSIDE := {
	&"concrete": [&"rubble", Color(0.80, 0.77, 0.72)],
	&"brick": [&"rubble_brick", Color(0.72, 0.42, 0.33)],
	&"steel": [&"steel", Color(0.55, 0.55, 0.57)],
	&"wood": [&"wood", Color(0.78, 0.62, 0.44)],
	&"plaster": [&"plaster", Color(0.93, 0.91, 0.87)],
	&"glass": [&"rubble", Color(0.85, 0.9, 0.9)],
	&"dirt": [&"rubble", Color(0.45, 0.36, 0.28)],
}

static var _layers := {}
static var _looked := false

static func layer(name: StringName) -> float:
	if not _looked:
		_looked = true
		if ResourceLoader.exists(MESHER):
			var s := load(MESHER) as GDScript
			var c: Dictionary = s.get_script_constant_map()
			_layers = c.get("LAYER", {})
	if _layers.has(name):
		return float(_layers[name])
	return float(_layers.get(&"rubble", 0.0))

static func inside(stuff: StringName) -> Dictionary:
	var e: Array = INSIDE.get(stuff, INSIDE[&"concrete"])
	return {"layer": layer(e[0]), "color": e[1]}

static func rod() -> Dictionary:
	return {"layer": layer(&"steel"), "color": Color(0.34, 0.22, 0.16, 0.0)}

static var _plain := {}

## A material that can move and break, made from any other one.
static func movable(m: Material) -> Material:
	if m is ShaderMaterial:
		return m
	if _plain.has(m):
		return _plain[m]
	var out := ShaderMaterial.new()
	var clear := false
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		clear = b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and b.albedo_color.a < 0.99
		out.set_shader_parameter(&"albedo", b.albedo_color)
		out.set_shader_parameter(&"roughness", b.roughness)
		out.set_shader_parameter(&"metallic", b.metallic)
		if b.albedo_texture:
			out.set_shader_parameter(&"tex_albedo", b.albedo_texture)
		if b.emission_enabled:
			out.set_shader_parameter(&"emission", Vector3(b.emission.r, b.emission.g, b.emission.b) * b.emission_energy_multiplier)
	out.shader = load("res://destruction/shaders/plain_clear.gdshader" if clear else "res://destruction/shaders/plain.gdshader")
	_plain[m] = out
	return out
