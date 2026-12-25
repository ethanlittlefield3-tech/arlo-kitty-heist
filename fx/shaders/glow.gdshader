shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;     // 4 x 2: four flashes, a ring, a disc, a thick ring, a star
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#include "res://fx/bank.gdshaderinc"
varying flat vec3 tone;
varying flat vec2 cell;
varying flat float soft;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 n = MODEL_MATRIX[1].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - mid);
	bool faces_eye = dot(n, n) < 0.25;
	n = faces_eye ? to_eye : normalize(n);
	vec3 r = normalize(cross(abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), n));
	vec3 u = cross(n, r);
	float c = cos(INSTANCE_CUSTOM.y);
	float s = sin(INSTANCE_CUSTOM.y);
	vec2 q = UV - 0.5;
	VERTEX = mid + ((r * c + u * s) * q.x + (u * c - r * s) * q.y) * size;
	tone = COLOR.rgb * INSTANCE_CUSTOM.z;
	if (banks > 0) {
		tone *= 0.15 + 0.85 * exp(-0.6 * bank_all(CAMERA_POSITION_WORLD, -to_eye, distance(CAMERA_POSITION_WORLD, mid)));    // light finds its way through dust
	}
	cell = vec2(mod(INSTANCE_CUSTOM.x, 4.0), floor(INSTANCE_CUSTOM.x / 4.0)) * vec2(0.25, 0.5);
	soft = faces_eye ? size * 0.12 : 0.03;
}

void fragment() {
	vec4 s = texture(shapes, cell + clamp(UV, 0.01, 0.99) * vec2(0.25, 0.5));
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float d = clamp((VERTEX.z - behind.z / behind.w) / soft, 0.0, 1.0);
	ALBEDO = s.rgb * s.a * tone * d;
}
