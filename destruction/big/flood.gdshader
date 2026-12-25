shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
// The wave of a burst tank: a wheel of 48 spokes, each as long as the water gets that way.

uniform float reach[48];
uniform float front = 0.0;      // how far the edge has come, 0..1
uniform float age = 0.0;        // 1 = the wave has run out
uniform float wet = 1.0;        // 1 wet street .. 0 dry

varying float crest;
varying float along;
varying vec3 spot;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float way(float s) {
	int a = int(floor(s)) % 48;
	int b = (a + 1) % 48;
	return mix(reach[a], reach[b], fract(s));
}

float high(float u, float r, vec2 at) {
	float live = 1.0 - smoothstep(0.55, 1.25, age);
	float edge = smoothstep(1.0, 0.955, u);                        // a steep face in front
	float hump = edge * (0.25 + 1.5 * smoothstep(0.55, 0.95, u));
	float chop = noise(at * 0.9 - TIME * 1.5) * 0.5 + noise(at * 2.3 + TIME * 2.0) * 0.22;
	float h = hump * (1.5 - 0.9 * front) + chop * edge * 0.7;
	return h * live + 0.015 * edge;
}

void vertex() {
	float r = way(UV.y);
	float u = UV.x;
	vec2 d = VERTEX.xz;
	float ragged = 1.0 + 0.06 * (noise(vec2(UV.y * 1.3, floor(front * 14.0) * 0.1)) - 0.5);
	float dist = u * r * front * ragged;
	vec2 at = d * dist;
	float h = high(u, r, at);
	float h2 = high(min(u + 0.03, 1.0), r, d * dist * 1.03);
	VERTEX = vec3(at.x, h, at.y);
	float slope = (h2 - h) / max(0.03 * r * front, 0.05);
	NORMAL = normalize(vec3(-d.x * slope, 1.0, -d.y * slope));
	crest = smoothstep(0.82, 0.94, u);
	along = u;
	spot = VERTEX;
}

void fragment() {
	float live = 1.0 - smoothstep(0.5, 1.2, age);
	float n = noise(spot.xz * 2.2 - TIME) * 0.6 + noise(spot.xz * 6.0 + TIME * 1.5) * 0.4;
	float foam = clamp(crest * 1.2 + smoothstep(0.55, 0.8, n) * 0.7, 0.0, 1.0) * live;
	float film = smoothstep(1.0, 0.9, along) * wet * (0.6 + 0.4 * smoothstep(0.25, 0.5, noise(spot.xz * 0.35)));
	ALBEDO = mix(vec3(0.035, 0.075, 0.08), vec3(0.78, 0.84, 0.84), foam);
	ROUGHNESS = mix(0.05, 0.75, foam);
	SPECULAR = 0.6;
	ALPHA = mix(film * 0.42, smoothstep(1.0, 0.992, along) * mix(0.72, 0.95, foam), live);
}
