shader_type spatial;
// Banners and flags in the wind. UV.y runs from the hem that is tied (0) to the free one (1).
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://city/life/wind.gdshaderinc"
#include "res://look/light.gdshaderinc"
uniform float gust = 0.22;
varying vec3 tone;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.7 + w.x * 0.21 + w.z * 0.17;
	float free = UV.y * UV.y;
	float a = sin(t + UV.y * 5.0 + UV.x * 1.3) + 0.5 * sin(t * 2.3 + UV.y * 9.0 - UV.x * 2.0);
	VERTEX.z += a * gust * free + 0.35 * gust * free;
	VERTEX.x += 0.25 * gust * free * sin(t * 0.7);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * shaken((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * free * 1.6;
	NORMAL = normalize(vec3(0.0, 0.35 * cos(t + UV.y * 5.0) * free, 1.0));
	tone = COLOR.rgb;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = tone;
	ROUGHNESS = 0.95;
	BACKLIGHT = tone * 0.35;
	LOOK_LIGHT;
}
