shader_type spatial;
// Leaves on cards (city/street/leaves.png). The normals point away from the middle of the crown, so
// a tree is lit like one round thing and not like a heap of cards. COLOR.a: 0 deep inside .. 1 outside.
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://destruction/moving.gdshaderinc"
#include "res://city/life/wind.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	MOVING_PIECE;
	float up = smoothstep(0.6, 5.0, rest_pos.y - NODE_POSITION_WORLD.y);
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + rest_pos.x * 0.03);
	VERTEX.x += (sin(TIME * 1.3 + rest_pos.x * 0.7 + rest_pos.z * 0.5) + 0.5 * sin(TIME * 2.9 + rest_pos.z * 1.3 + rest_pos.y)) * 0.05 * up * gust;
	VERTEX += shaken(VERTEX) * (0.25 + 0.75 * up);
	VERTEX.y += sin(TIME * 5.3 + rest_pos.x * 3.1 + rest_pos.z * 4.7) * 0.018 * up * gust;      // the cards flutter
}

void fragment() {
	vec4 t = texture(leaves, UV);
	float far = clamp(textureQueryLod(leaves, UV).x / 5.0, 0.0, 1.0);        // smaller pictures lose their holes and points
	if (t.a < mix(0.5, 0.24, far)) discard;
	ALBEDO = t.rgb * COLOR.rgb * mix(0.30, 1.0, COLOR.a);
	BACKLIGHT = COLOR.rgb * (0.55 * COLOR.a);
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	LOOK_LIGHT;
}
