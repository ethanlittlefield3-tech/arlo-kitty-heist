class_name LookPaint
extends RefCounted
## A StandardMaterial3D cannot stand in the light volume: a dark room would leave it as bright as the
## street. This makes one that looks the same and can.
##
##   LookPaint.like(m)          the same color, pictures, shine, metal and glow, in the light of the place.
##                              One and the same for one and the same `m`.
##   LookPaint.near(m)          for what the pilot holds before the eye: drawn a little nearer than it is.
##   LookPaint.glow(m, c, e)    how one made here glows from now on.
##
## Takes: albedo color and picture, vertex color, one ORM picture (corners red, rough green, metal
## blue), roughness, metallic, specular, emission. Anything else (see-through, a normal map, two
## sides) it does not know, and gives back what it got.

const NEARER := 0.42

static var _made := {}

static func like(m: Material) -> Material:
	return _of(m, "res://look/paint.gdshader")

static func near(m: Material, nearer := NEARER) -> Material:
	var out := _of(m, "res://look/paint_near.gdshader")
	if out is ShaderMaterial:
		(out as ShaderMaterial).set_shader_parameter(&"nearer", nearer)
	return out

## Drawn nearer than it is (what the pilot holds before the eye), or where it really stands.
static func set_near(m: Material, on: bool, nearer := NEARER) -> void:
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter(&"nearer", nearer if on else 1.0)
	elif m is BaseMaterial3D:
		(m as BaseMaterial3D).use_z_clip_scale = on

static func is_near(m: Material) -> bool:
	if m is ShaderMaterial:
		var v: Variant = (m as ShaderMaterial).get_shader_parameter(&"nearer")
		return v != null and float(v) < 1.0
	return m is BaseMaterial3D and (m as BaseMaterial3D).use_z_clip_scale

static func glow(m: Material, tint: Color, energy: float) -> void:
	if m is ShaderMaterial:
		m.set_shader_parameter(&"glow", tint)
		m.set_shader_parameter(&"glow_energy", energy)
	elif m is StandardMaterial3D:
		m.emission = tint
		m.emission_energy_multiplier = energy

## Why it cannot be made, or "".
static func why_not(m: Material) -> String:
	var s := m as StandardMaterial3D
	if s == null:
		return "not a StandardMaterial3D"
	if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return "see-through"
	if s.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return "unshaded"
	if s.cull_mode != BaseMaterial3D.CULL_BACK:
		return "two sides"
	if s.normal_enabled or s.uv1_triplanar or s.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or s.uv1_scale != Vector3.ONE:
		return "a normal map, or a picture laid on in its own way"
	var orm := _orm(s)
	for t: Texture2D in [s.roughness_texture, s.metallic_texture, s.ao_texture if s.ao_enabled else null]:
		if t != null and t != orm:
			return "more than one picture for corners, roughness and metal"
	return ""

static func _of(m: Material, file: String) -> Material:
	var key := [m, file]
	if _made.has(key):
		return _made[key]
	var out := m
	if why_not(m) == "":
		var s := m as StandardMaterial3D
		var n := ShaderMaterial.new()
		n.resource_name = s.resource_name
		n.shader = load(file)
		n.set_shader_parameter(&"color", s.albedo_color)
		n.set_shader_parameter(&"by_vertex", 1.0 if s.vertex_color_use_as_albedo else 0.0)
		n.set_shader_parameter(&"rough", s.roughness)
		n.set_shader_parameter(&"metal", s.metallic)
		n.set_shader_parameter(&"shine", s.metallic_specular)
		n.set_shader_parameter(&"corners", s.ao_light_affect if s.ao_enabled else 0.0)
		if s.albedo_texture:
			n.set_shader_parameter(&"t_color", s.albedo_texture)
		if _orm(s):
			n.set_shader_parameter(&"t_orm", _orm(s))
		if s.emission_enabled:
			glow(n, s.emission, s.emission_energy_multiplier)
			if s.emission_texture:
				n.set_shader_parameter(&"t_glow", s.emission_texture)
		out = n
	_made[key] = out
	return out

static func _orm(s: StandardMaterial3D) -> Texture2D:
	if s.roughness_texture:
		return s.roughness_texture
	return s.metallic_texture if s.metallic_texture else (s.ao_texture if s.ao_enabled else null)
