// The look of a piece that has no material of its own: a flat colour with a little grain.
shader_type spatial;
render_mode world_vertex_coords, cull_back;

#include "res://destruction/moving.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex_albedo : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform vec3 emission = vec3(0.0);

void vertex() {
	MOVING_PIECE
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float g = noise3(rest_pos * 3.0) * 0.6 + noise3(rest_pos * 14.0) * 0.4;
	vec3 c = albedo.rgb * COLOR.rgb * texture(tex_albedo, UV).rgb;
	ALBEDO = c * mix(0.86, 1.08, g) * mix(1.0, 0.72, clamp(piece_crack, 0.0, 1.0) * step(0.55, g));
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = emission;
	LOOK_LIGHT;
}
