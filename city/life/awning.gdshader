shader_type spatial;
// Striped canvas over shops and stalls. UV.y: how free it is to move, 0 where it is tied down.
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://city/life/wind.gdshaderinc"
#include "res://city/life/dents.gdshaderinc"
#include "res://look/light.gdshaderinc"
varying vec3 tone;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 2.1 + w.x * 0.9 + w.z * 0.8;
	vec3 go = vec3(0.0, dented(w) + 0.025 * (sin(t) + 0.6 * sin(t * 2.3 + w.x)), 0.0) + shaken(w) * 0.8;
	VERTEX += (go * mat3(MODEL_MATRIX)) * UV.y;
	tone = COLOR.rgb;
}

void fragment() {
	vec3 n = NORMAL;
	if (!FRONT_FACING) n = -n;
	NORMAL = n;
	ALBEDO = tone;
	ROUGHNESS = 0.95;
	BACKLIGHT = tone * 0.55;                      // the sun comes through
	LOOK_LIGHT;
}
