shader_type spatial;
// Window glass: the room behind it, a little darker, and over that a mirror: the evening sky where it
// stands open, the house across the street where not. From inside it is nearly clear. A little dust.
render_mode world_vertex_coords, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://destruction/moving.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
varying flat float v_glow;
varying float v_sun;

void vertex() {
	MOVING_PIECE;
	v_glow = UV2.y * piece_lit;
}

void fragment() {
	vec3 flat_n = NORMAL;
	float f = pow(1.0 - clamp(abs(dot(normalize(VIEW), NORMAL)), 0.0, 1.0), 5.0);
	vec2 along = vec2(rest_pos.x + rest_pos.z, rest_pos.y);
	float dust = texture(t_grime, along * 0.09).r * 0.6 + texture(t_grime, vec2(along.x * 0.3, along.y * 0.04)).g * 0.4;
	dust = smoothstep(0.42, 1.0, dust);
	// panes are never quite flat: each bends the sky a little
	vec3 cell = floor(rest_pos / vec3(1.75, 2.3, 1.75));
	vec3 h = fract(sin(vec3(dot(cell, vec3(12.9, 78.2, 37.7)), dot(cell, vec3(39.3, 11.1, 83.1)), dot(cell, vec3(73.1, 52.2, 9.7)))) * 43758.5) - 0.5;
	NORMAL = normalize(NORMAL + h * 0.035);
	float cover = 0.05 + 0.22 * dust;                     // of the dust
	ALBEDO = vec3(0.42, 0.37, 0.30) * cover;
	ALPHA = clamp(0.16 + cover * 0.8 + 0.72 * f, 0.0, 0.97);     // how much of what lies behind is lost
	ROUGHNESS = 0.03 + 0.10 * dust;
	METALLIC = 0.0;
	SPECULAR = 0.95;
	EMISSION = COLOR.rgb * v_glow;
	LOOK_MIRROR_N(flat_n);
	vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - LIGHT_CORNER + mat3(INV_VIEW_MATRIX) * flat_n * 0.6;
	vec4 air = light_face(p, 6.0);
	v_sun = mix(0.6, clamp(air.g / max(air.a, 0.05), 0.0, 1.0), light_here(p));
}

// The sun in the pane: a blaze where it is mirrored straight at you, and the dust it lights. Its shadow
// comes from the light volume, soft and cheap.
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION * v_sun;
	DIFFUSE_LIGHT += lit * nl / PI;
	float a = 0.0016 + ROUGHNESS * 0.02;
	float d = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float k = d * d * (a - 1.0) + 1.0;
	SPECULAR_LIGHT += lit * min(a / (PI * k * k), 40.0) * nl * 0.16 * SPECULAR_AMOUNT;
}
