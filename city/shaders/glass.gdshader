shader_type spatial;
// Window glass: a clear pane with the evening sky in it, a little dust, a warm edge.
render_mode world_vertex_coords, blend_mix, depth_draw_never, cull_disabled, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
#include "res://destruction/moving.gdshaderinc"

uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
varying flat float v_glow;

void vertex() {
	MOVING_PIECE;
	v_glow = UV2.y;
}

void fragment() {
	float f = pow(1.0 - clamp(abs(dot(normalize(VIEW), NORMAL)), 0.0, 1.0), 4.0);
	vec2 along = vec2(rest_pos.x + rest_pos.z, rest_pos.y);
	float dust = texture(t_grime, along * 0.09).r * 0.6 + texture(t_grime, vec2(along.x * 0.3, along.y * 0.04)).g * 0.4;
	// panes are never quite flat: each bends the sky a little
	vec3 cell = floor(rest_pos / vec3(1.75, 2.3, 1.75));
	vec3 h = fract(sin(vec3(dot(cell, vec3(12.9, 78.2, 37.7)), dot(cell, vec3(39.3, 11.1, 83.1)), dot(cell, vec3(73.1, 52.2, 9.7)))) * 43758.5) - 0.5;
	NORMAL = normalize(NORMAL + h * 0.035);
	ALBEDO = COLOR.rgb * 0.10 + vec3(0.42, 0.36, 0.28) * smoothstep(0.45, 1.0, dust) * 0.16;
	ROUGHNESS = 0.04 + 0.10 * smoothstep(0.4, 1.0, dust);
	METALLIC = 0.0;
	SPECULAR = 0.9;
	EMISSION = COLOR.rgb * v_glow;
	ALPHA = clamp(0.30 + 0.12 * smoothstep(0.35, 1.0, dust) + 0.62 * f, 0.0, 0.96);
}
