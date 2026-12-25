shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// One flash of current. INSTANCE_CUSTOM: a number of its own, when it began, half its width in
// metres, how far its joints jump off the straight line.

uniform float now = 0.0;
uniform float life = 0.22;
uniform float joints = 9.0;

const float STEP = 0.045;   // seconds between two jumps
const float GLOW = 7.0;     // the blue light round it is that much wider

varying float fade;

float wild(float a, float b) {
	return fract(sin(a * 127.1 + b * 311.7) * 43758.5453) * 2.0 - 1.0;
}

void vertex() {
	float age = now - INSTANCE_CUSTOM.y;
	// It flickers: dark for a quarter of the time.
	float on = step(age, life) * step(fract(age / 0.09), 0.72);
	fade = 1.0 - clamp(age / life, 0.0, 1.0) * 0.6;
	float joint = floor(VERTEX.z * joints + 0.5);
	float jump = floor(age / STEP) + INSTANCE_CUSTOM.x * 91.0;
	float far = sin(VERTEX.z * PI) * INSTANCE_CUSTOM.w;
	vec2 off = vec2(wild(joint + 1.0, jump), wild(joint + 21.0, jump + 7.0)) * far;
	VERTEX = vec3(VERTEX.xy * INSTANCE_CUSTOM.z * GLOW * fade + off, VERTEX.z) * on;
}

void fragment() {
	float d = abs(UV.x);
	float line = 1.0 - smoothstep(0.7 / GLOW, 1.3 / GLOW, d);
	ALBEDO = vec3(0.16, 0.42, 1.0) * 0.75 * fade * (1.0 - d) + vec3(4.8, 8.1, 10.0) * line;
	FOG = vec4(0.0);
}
