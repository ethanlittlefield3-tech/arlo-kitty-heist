shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;
// A drop of glowing steel, smeared along its way: a hot thread with a soft shine round it.

#include "res://fx/bank.gdshaderinc"
varying flat vec3 tone;
varying flat float kind;       // 0 whole, 1 it splutters
varying flat float own;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[1].xyz;
	float width = MODEL_MATRIX[0].x;
	vec3 to_eye = CAMERA_POSITION_WORLD - mid;
	float dist = length(to_eye);
	// Never thinner than three pixels with its shine, or nobody sees it by day: a little fainter instead.
	float pixel = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(width, pixel * 1.7);
	float faint = sqrt(width / wide);
	float len = max(length(along), wide * 1.6);
	along = along / max(length(along), 0.0001) * len;
	vec3 side = cross(along, to_eye);
	side = side / max(length(side), 0.0001) * wide;         // seen exactly end on it is nothing, never an impossible number
	VERTEX = mid + side * (UV.x - 0.5) * 2.0 + along * (0.5 - UV.y);
	float hot = INSTANCE_CUSTOM.x;
	tone = mix(vec3(1.0, 0.16, 0.03), mix(vec3(1.0, 0.42, 0.09), vec3(1.0, 0.74, 0.38), smoothstep(0.55, 1.0, hot)), smoothstep(0.05, 0.6, hot));
	tone = mix(tone, vec3(1.0), COLOR.a) * COLOR.rgb * INSTANCE_CUSTOM.y * faint;
	if (banks > 0) {
		tone *= 0.15 + 0.85 * exp(-0.6 * bank_all(CAMERA_POSITION_WORLD, -to_eye / max(dist, 0.001), dist));    // light finds its way through dust
	}
	kind = step(2.5, INSTANCE_CUSTOM.z) * (1.0 - COLOR.a);
	own = float(INSTANCE_ID) * 0.37;
}

void fragment() {
	float u = (UV.x - 0.5) * 2.0;
	float line = exp(-u * u * 16.0) + 0.10 * exp(-u * u * 3.5) * (1.0 - u * u);
	// The very last pixel can lie a hair past the end. The root of less than nothing is no number, and the glow
	// makes a white ball with a black heart of it.
	float tail = smoothstep(0.0, 0.05, UV.y) * pow(max(1.0 - UV.y, 0.0), 1.3);
	tail *= mix(1.0, 0.25 + 0.75 * step(0.45, fract(UV.y * 3.3 + own)), kind);
	ALBEDO = tone * line * tail;
}
