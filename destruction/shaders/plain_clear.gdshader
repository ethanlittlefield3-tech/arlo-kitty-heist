// Glass for a piece that has no material of its own.
shader_type spatial;
render_mode world_vertex_coords, cull_back, depth_draw_never;

#include "res://destruction/moving.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.6, 0.75, 0.8, 0.35);
uniform sampler2D tex_albedo : source_color, hint_default_white;
uniform float roughness = 0.1;
uniform float metallic = 0.0;
uniform vec3 emission = vec3(0.0);

void vertex() {
	MOVING_PIECE
}

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ALPHA = albedo.a;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = emission;
	LOOK_LIGHT;
}
