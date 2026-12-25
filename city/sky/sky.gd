class_name CitySky extends Node3D
## Sun, sky, haze.

var sun: DirectionalLight3D
var env: Environment

func _ready() -> void:
	name = &"Sky"
	sun = DirectionalLight3D.new(); sun.name = &"Sun"; sun.add_to_group(&"sun")
	sun.look_at_from_position(Vector3.ZERO, -CityLayout.SUN_FROM, Vector3.UP)
	sun.light_color = Color(1.0, 0.74, 0.47); sun.light_energy = 3.2; sun.light_angular_distance = 0.6
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 260.0; sun.directional_shadow_split_1 = 0.06; sun.directional_shadow_split_2 = 0.18; sun.directional_shadow_split_3 = 0.45
	sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.6; sun.shadow_blur = 1.2; sun.directional_shadow_blend_splits = false
	add_child(sun)
	env = Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.24, 0.36, 0.58); sm.sky_horizon_color = Color(0.98, 0.70, 0.46); sm.sky_curve = 0.12
	sm.ground_horizon_color = Color(0.72, 0.52, 0.40); sm.ground_bottom_color = Color(0.26, 0.22, 0.22); sm.sun_angle_max = 25.0; sm.sun_curve = 0.08
	var sky := Sky.new(); sky.sky_material = sm; env.sky = sky
	env.background_mode = Environment.BG_SKY; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.0
	env.ssao_enabled = true; env.ssao_radius = 1.6; env.ssao_intensity = 1.8
	env.glow_enabled = true; env.glow_hdr_threshold = 1.1; env.glow_intensity = 0.5; env.glow_bloom = 0.02
	env.fog_enabled = true; env.fog_light_color = Color(0.95, 0.68, 0.46); env.fog_density = 0.0016; env.fog_sun_scatter = 0.25; env.fog_aerial_perspective = 0.4; env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
