shader_type spatial;
// A safety net of rope: UV2 in metres across it, UV.y how free it is to move. What a cord covers of a
// pixel is worked out, so from afar it is an even veil and never flickers.
render_mode cull_disabled, diffuse_burley, specular_disabled, depth_draw_never, shadows_disabled;
#include "res://city/life/wind.gdshaderinc"
#include "res://city/life/dents.gdshaderinc"
#include "res://look/light.gdshaderinc"
const float CELL = 0.25;
const float CORD = 0.028;
varying vec3 tone;
varying vec2 at;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 go = vec3(0.0, dented(w) + 0.02 * sin(TIME * 1.7 + w.x * 0.7 + w.z * 0.6), 0.0) + shaken(w) * 0.7;
	VERTEX += (go * mat3(MODEL_MATRIX)) * UV.y;
	tone = COLOR.rgb; at = UV2;
}

float cords(float x) {
	float px = max(fwidth(x), 0.0005), d = abs(fract(x / CELL) - 0.5) * CELL;       // metres to the cord
	float wide = max(px, CORD * 0.5);
	return clamp((wide - d) / px + 0.5, 0.0, 1.0) * min(CORD * 0.5 / wide, 1.0);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float a = cords(at.x), b = cords(at.y);
	ALBEDO = tone;
	ALPHA = clamp(a + b - a * b, 0.0, 1.0);
	ROUGHNESS = 0.9;
	BACKLIGHT = tone * 0.6;
	LOOK_LIGHT;
}
