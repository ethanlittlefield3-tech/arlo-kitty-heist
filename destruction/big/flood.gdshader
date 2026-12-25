shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"
// The wave of a burst tank: a wheel of 48 spokes, each as long as the water gets that way. A
// broken front that rolls over itself, streaks of foam running down its face, a sheet of brown
// water behind it, and a wet street in the end.

uniform float reach[48];
uniform float front = 0.0;      // how far the edge has come, 0..1
uniform float age = 0.0;        // 1 = the wave has run out
uniform float wet = 1.0;        // 1 wet street .. 0 dry

varying float along;            // 0 middle .. 1 the edge
varying vec3 spot;
varying float round_way;        // m along the edge
varying float tall;             // how high the crest is here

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

// Lumps along the edge: the same on both sides of the seam at spoke 48.
float lumps(vec2 d, float size) { return noise(d * size + vec2(31.0, 17.0) + age * 1.7); }

float crest_of(vec2 d) {
	float live = 1.0 - smoothstep(0.55, 1.25, age);
	return (0.55 + 1.1 * lumps(d, 5.0) + 0.5 * lumps(d, 17.0)) * (1.35 - 0.85 * front) * live;
}

float high(float u, vec2 d, vec2 at) {
	float live = 1.0 - smoothstep(0.55, 1.25, age);
	float k = clamp((u - 0.92) / 0.08, 0.0, 1.0);
	float face = sqrt(1.0 - k * k);                                // round like a roll of water
	float hump = smoothstep(0.45, 0.90, u);
	float chop = noise(at * 0.8 - TIME * 1.4) * 0.34 + noise(at * 2.4 + TIME * 2.2) * 0.17;
	chop += (noise(at * 1.9 - TIME * 3.0) - 0.4) * 0.75 * smoothstep(0.7, 0.93, u);
	return face * (hump * crest_of(d) + (0.12 + chop) * live + 0.015);
}

void vertex() {
	vec2 d = VERTEX.xz;
	float r = way(UV.y);
	float u = UV.x;
	float tongue = 1.0 + (lumps(d, 9.0) - 0.5) * 0.16 + (lumps(d, 26.0) - 0.5) * 0.07;
	float far = r * front * tongue;
	vec2 at = d * u * far;
	float h = high(u, d, at);
	// The top of the front leans over its foot.
	float over = smoothstep(0.90, 0.95, u) * (1.0 - smoothstep(0.95, 1.0, u)) * h * 0.35;
	VERTEX = vec3(at.x + d.x * over, h, at.y + d.y * over);
	float e = 0.02;
	float h2 = high(min(u + e, 1.0), d, d * min(u + e, 1.0) * far);
	float h1 = high(max(u - e, 0.0), d, d * max(u - e, 0.0) * far);
	float slope = (h2 - h1) / max(2.0 * e * far, 0.05);
	NORMAL = normalize(vec3(-d.x * slope, 1.0, -d.y * slope));
	along = u;
	spot = VERTEX;
	round_way = UV.y / 48.0 * 6.2832 * far;
	tall = max(crest_of(d), 0.05);
}

void fragment() {
	float live = 1.0 - smoothstep(0.5, 1.2, age);
	float up = clamp(spot.y / tall, 0.0, 1.0);
	float face = smoothstep(0.92, 0.95, along);
	// Foam: the front is a white tumbling roll, torn open here and there; behind it the foam
	// breaks into patches, then into thin webs on brown water.
	vec2 roll = vec2(round_way, along * 24.0 * (0.4 + front) - spot.y * 0.8);
	float lump = noise(roll * 1.1 + vec2(0.0, TIME * 2.6)) * 0.45 + noise(roll * 2.9 + vec2(TIME * 0.6, TIME * 4.2)) * 0.33 + noise(roll * 7.5 + vec2(0.0, TIME * 6.0)) * 0.22;
	float drift = noise(spot.xz * 1.6 - TIME * 0.7) * 0.6 + noise(spot.xz * 5.0 + TIME) * 0.4;
	float web = 1.0 - abs(noise(spot.xz * 1.1 + vec2(TIME * 0.35, -TIME * 0.25)) - 0.5) * 2.0;
	float web2 = 1.0 - abs(noise(spot.xz * 2.7 - vec2(TIME * 0.5, TIME * 0.2)) - 0.5) * 2.0;
	float white = smoothstep(0.70, 0.90, along);                    // how near the front
	float foam = smoothstep(0.62 - white * 0.40, 0.80 - white * 0.26, mix(drift, lump, white));
	foam = max(foam, smoothstep(0.84, 0.98, max(web, web2)) * 0.75);
	foam = clamp(foam * smoothstep(0.0, 0.35, along + 0.1), 0.0, 1.0) * live;
	float film = smoothstep(1.0, 0.9, along) * wet * (0.6 + 0.4 * smoothstep(0.25, 0.5, noise(spot.xz * 0.35)));
	vec3 water = mix(vec3(0.055, 0.075, 0.070), vec3(0.09, 0.15, 0.145), white);
	// Close by, foam is bubbles and holes and not snow.
	float fizz = noise(roll * 19.0 + vec2(0.0, TIME * 3.0)) * 0.55 + noise(spot.xz * 27.0 + spot.y * 9.0) * 0.45;
	foam *= 1.0 - 0.75 * smoothstep(0.50, 0.30, fizz) * smoothstep(0.75, 0.35, lump);
	ALBEDO = mix(water, vec3(0.52, 0.56, 0.55) + 0.22 * lump + 0.20 * fizz, foam);
	// The sun through the thin top of the wave.
	BACKLIGHT = vec3(0.05, 0.06, 0.055) * up * live * face;
	ROUGHNESS = mix(0.06, 0.85, foam);
	SPECULAR = mix(0.6, 0.2, foam);
	float e = 0.35;
	vec2 g = vec2(noise(spot.xz * 3.0 + TIME) - noise((spot.xz + vec2(e, 0.0)) * 3.0 + TIME), noise(spot.xz * 3.0 + TIME) - noise((spot.xz + vec2(0.0, e)) * 3.0 + TIME));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(g.x, (lump - 0.5) * face, g.y, 0.0)).xyz * 0.9 * live);
	float torn = step(along + (lump - 0.5) * 0.045, 0.985);
	ALPHA = mix(film * 0.42, torn * mix(0.86, 1.0, foam), live);
	LOOK_LIGHT;
}
