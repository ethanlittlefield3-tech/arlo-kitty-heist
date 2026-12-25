shader_type spatial;
// The front of a slam's wave: dust, thick at the street, torn at the top.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float fade = 1.0;
uniform vec3 dust : source_color = vec3(0.82, 0.66, 0.50);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying float high;

void vertex() {
	high = VERTEX.y + 0.5;
	VERTEX.y = high;
	VERTEX.xz *= 1.0 - 0.06 * high;
}

void fragment() {
	float n = noise(vec2(UV.x * 90.0, high * 2.0 - TIME * 3.0)) * 0.6 + noise(vec2(UV.x * 230.0, high * 5.0 - TIME * 5.0)) * 0.4;
	float a = smoothstep(0.0, 0.35, n + 0.45 - high) * (1.0 - high);
	ALBEDO = dust;
	ALPHA = clamp(a * fade * 1.3, 0.0, 0.9);
}
