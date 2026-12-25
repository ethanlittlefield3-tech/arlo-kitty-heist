class_name CitySky extends Node3D
## Sun, sky, haze and light shafts. The shadow side is lit by the sky and stays cool; the sun does
## the warming. The haze begins behind the force field, so the block itself keeps its shadows.

var sun: DirectionalLight3D
var env: Environment

func _ready() -> void:
	name = &"Sky"
	sun = DirectionalLight3D.new(); sun.name = &"Sun"; sun.add_to_group(&"sun")
	sun.look_at_from_position(Vector3.ZERO, -CityLayout.SUN_FROM, Vector3.UP)
	sun.light_color = Color(1.0, 0.72, 0.44); sun.light_energy = 4.2
	# Soft sun shadows (an angular distance over 0) lose every shadow whose caster is far away: at this
	# low sun that is most of them. Plain filtered ones are right, clean and cheaper.
	sun.light_angular_distance = 0.0
	sun.light_volumetric_fog_energy = 3.0  # the shafts: the open air is made thinner for it (below)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 300.0; sun.directional_shadow_split_1 = 0.05; sun.directional_shadow_split_2 = 0.15; sun.directional_shadow_split_3 = 0.42
	sun.shadow_bias = 0.05; sun.shadow_normal_bias = 1.4; sun.shadow_blur = 1.0; sun.directional_shadow_blend_splits = false
	add_child(sun)
	env = Environment.new()
	var sm := ShaderMaterial.new(); sm.shader = load("res://city/shaders/sky.gdshader")
	sm.set_shader_parameter(&"t_sky", load("res://city/sky/evening.exr")); sm.set_shader_parameter(&"sun_from", CityLayout.SUN_FROM); sm.set_shader_parameter(&"glare", 0.55)
	var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_256; env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(0.49, 0.60, 0.82); env.ambient_light_sky_contribution = 0.36; env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.05
	env.glow_enabled = true; env.glow_hdr_threshold = 1.6; env.glow_intensity = 0.30; env.glow_strength = 1.0; env.glow_bloom = 0.01
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_density = 0.94
	env.fog_depth_begin = 95.0; env.fog_depth_end = 1500.0; env.fog_depth_curve = 0.72
	env.fog_light_color = Color(0.80, 0.60, 0.48); env.fog_light_energy = 0.9; env.fog_sun_scatter = 0.08; env.fog_aerial_perspective = 0.75; env.fog_sky_affect = 0.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new(); we.environment = env; we.camera_attributes = _eye(); add_child(we)
	LightVolume.begin()
	get_viewport().use_debanding = true        # dark smooth walls showed the steps of 8 bits
	_best()

func _exit_tree() -> void:
	LightVolume.rest()

## Eyes that get used to the dark. In the open and in a lit room the picture is always the same: there
## the average is over DAY. A dark room gets up to DARK times as bright, within a second or so.
const DAY := 0.22
const DARK := 2.4

func _eye() -> CameraAttributesPractical:
	var eye := CameraAttributesPractical.new()
	eye.auto_exposure_enabled = true; eye.auto_exposure_speed = 1.6
	eye.auto_exposure_scale = DAY; eye.auto_exposure_max_sensitivity = DAY * 800.0; eye.auto_exposure_min_sensitivity = DAY / DARK * 800.0
	return eye

## Everything at its best. What a weaker card cannot afford is taken out again by `Quality`
## (core/quality.gd): shadow size and filter, SSIL, reflections, light shafts.
func _best() -> void:
	env.ssao_enabled = true; env.ssao_radius = 1.8; env.ssao_intensity = 2.2; env.ssao_power = 1.5; env.ssao_light_affect = 0.12; env.ssao_ao_channel_affect = 0.4
	env.ssil_enabled = false; env.ssil_radius = 6.0; env.ssil_intensity = 0.9
	env.ssr_enabled = true; env.ssr_max_steps = 48; env.ssr_fade_in = 0.1; env.ssr_fade_out = 1.6
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0005; env.volumetric_fog_albedo = Color(0.95, 0.88, 0.80); env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_anisotropy = 0.3; env.volumetric_fog_length = 170.0; env.volumetric_fog_detail_spread = 1.6; env.volumetric_fog_ambient_inject = 0.0; env.volumetric_fog_sky_affect = 0.25
	env.volumetric_fog_temporal_reprojection_enabled = true
	# dust in the air of closed places, for the sun's shafts: it goes with the haze on a lower level
	var air := FogVolume.new(); air.name = &"DustyAir"; air.shape = RenderingServer.FOG_VOLUME_SHAPE_WORLD
	var am := ShaderMaterial.new(); am.shader = load("res://look/dusty_air.gdshader"); air.material = am
	add_child(air)
