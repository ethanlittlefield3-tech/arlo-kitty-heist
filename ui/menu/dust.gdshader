shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// The cloud when the title wall gives way: a short glare from the blow, then stone dust that rolls out and thins.
uniform vec2 view = vec2(1920.0, 1080.0);
uniform vec2 hit = vec2(960.0, 700.0);
uniform vec2 sun = vec2(1400.0, 230.0);
uniform float burst = 0.0;
uniform float flashes = 1.0;                               // the player may turn the glare down

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 spot(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Round heads with creases between them, as a dust cloud's front has.
float heads(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float d = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 c = o + spot(i + o) - f;
			d = min(d, dot(c, c));
		}
	}
	return 1.0 - d;
}

// Billows: roll out from the blow and turn over as they go.
float billow(vec2 rel, float u) {
	vec2 p = rel / (1.0 + u * 2.0);
	p += (vec2(soft(p * 7.0 + vec2(3.0, 0.9 * u)), soft(p * 7.0 + vec2(8.0, -0.8 * u))) - 0.5) * 0.05;
	p += (vec2(soft(p * 26.0 + 5.0), soft(p * 26.0 + 9.0)) - 0.5) * 0.016;
	float fine = exp(-u * 3.5);                                           // it goes soft as it thins
	float n = heads(p * 4.6 + 2.0) * 0.56 + heads(p * 10.3 + vec2(5.0, u)) * 0.26;
	return n + mix(0.10, heads(p * 23.0 + vec2(1.0, 2.0 * u)) * 0.12, fine) + mix(0.04, heads(p * 49.0) * 0.06, fine);
}

void fragment() {
	vec2 px = UV * view;
	vec2 rel = (px - hit) / view.y;
	float r = length(rel);
	float u = max(burst, 0.0);
	float n = billow(rel, u);
	float n2 = billow(rel + normalize(sun - px + 0.01) * 0.030, u);     // higher towards the sun: in shade
	float reach = 0.10 + 1.15 * (1.0 - exp(-u * 5.0));                   // it leaves fast and the air stops it
	float front = smoothstep(0.0, 0.34, reach - r + 0.75 * (n - 0.62));
	float life = smoothstep(0.0, 0.06, u) * exp(-max(u - 0.16, 0.0) * 3.0);
	float core = exp(-r * r * 5.0) * exp(-u * 3.0);
	float a = clamp(front * life * (0.55 + 0.75 * smoothstep(0.35, 0.85, n) + 0.9 * core), 0.0, 0.97);
	float lit = clamp(0.50 + mix(0.7, 2.8, exp(-u * 3.0)) * (n - n2) + 0.4 * (n - 0.62) - 0.14 * r, 0.0, 1.0);
	vec3 col = mix(vec3(0.17, 0.165, 0.165), vec3(0.86, 0.74, 0.60), lit);
	float flash = exp(-u * 34.0) * exp(-r * 5.5) * flashes;
	COLOR = vec4(col * a + vec3(1.0, 0.86, 0.66) * flash, a);
}
