shader_type spatial;
// Tree crowns: clumps with a ragged edge, light coming through from behind.
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_disabled;
#include "res://destruction/moving.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform sampler2DArray t_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;

void vertex() {
	MOVING_PIECE;
	float w = sin(TIME * 1.3 + rest_pos.x * 0.7 + rest_pos.z * 0.5) + 0.5 * sin(TIME * 2.9 + rest_pos.z * 1.3 + rest_pos.y);
	VERTEX.x += w * 0.035 * smoothstep(1.5, 5.0, rest_pos.y);
}

void fragment() {
	vec3 a = abs(normalize(rest_normal));
	vec2 uv = a.y > a.x && a.y > a.z ? rest_pos.xz : (a.x > a.z ? rest_pos.zy : rest_pos.xy);
	vec3 c = texture(t_alb, vec3(uv, 18.0)).rgb;
	float hole = texture(t_grime, uv * 0.9).b;
	float edge = 1.0 - abs(dot(normalize(VIEW), normalize(NORMAL)));
	if (hole + 0.55 - edge * 0.95 < 0.32) discard;
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 0.8;
	BACKLIGHT = COLOR.rgb * 0.45;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	LOOK_LIGHT;
}
