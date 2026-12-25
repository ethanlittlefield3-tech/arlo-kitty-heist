shader_type spatial;
// The blades under a vent: they turn, and against the warm light below them they are black.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"

void vertex() {
	float a = TIME * 5.5, c = cos(a), s = sin(a);
	VERTEX.xz = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xz;
	NORMAL.xz = mat2(vec2(c, s), vec2(-s, c)) * NORMAL.xz;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = vec3(0.05, 0.05, 0.055);
	METALLIC = 0.6;
	ROUGHNESS = 0.45;
	LOOK_LIGHT;
}
