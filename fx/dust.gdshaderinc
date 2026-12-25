// The coat of dust that stays where something big came down (fx/dust_map.gd). LOOK_LIGHT puts it on, so every
// material that takes its light from there gets dusty by itself: streets, cars, rubble, trees, robots.
//
// a: how much of it lies there. g: how high the cloud stood, of 80 metres; above that nothing is dusty.
global uniform sampler2D dust_map : hint_default_transparent, filter_linear, repeat_disable;

const vec3 DUST_TONE = vec3(0.40, 0.375, 0.335);

float dust_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float dust_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dust_hash(i), dust_hash(i + vec2(1.0, 0.0)), f.x), mix(dust_hash(i + vec2(0.0, 1.0)), dust_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much of what is seen at p, on a surface that looks along n (both in the world), is dust.
float dust_lies(vec3 p, vec3 n) {
	vec4 d = textureLod(dust_map, p.xz / 256.0 + 0.5, 0.0);
	if (d.a < 0.01) return 0.0;
	float grain = 0.62 * dust_noise(p.xz * 0.8 + p.y * 0.6) + 0.38 * dust_noise(p.xz * 5.3 + p.y * 4.1);
	float up = smoothstep(0.10, 0.75, n.y) + 0.16 * (1.0 - abs(n.y));          // a little of it sticks to walls
	float high = 1.0 - smoothstep(d.g * 80.0 - 2.5, d.g * 80.0 + 1.5, p.y);
	return 0.88 * smoothstep(grain * 0.75, grain * 0.75 + 0.42, d.a * up) * high;
}
