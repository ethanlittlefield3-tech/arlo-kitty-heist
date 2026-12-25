shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_back, fog_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"
// The windows of a car, a surface of their own (`BigShape.car_mesh`): dark tinted glass with the
// seats and the street behind it. Once it burnt out or lies
// flat there is no glass left; `big.gdshader` knows that too.

instance uniform float scorch : instance_index(1) = 0.0;
instance uniform float seed : instance_index(4) = 0.0;
instance uniform vec4 press : instance_index(6) = vec4(0.0);
instance uniform float dusty : instance_index(8) = 0.0;

varying vec3 own;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	own = VERTEX;
	if (scorch > 0.7 || dot(press.xyz, press.xyz) > 0.5) {
		VERTEX = vec3(0.0);
	} else {
		// Pressed a little round: a flat pane would mirror one single spot of the sky.
		NORMAL = normalize(NORMAL + vec3(clamp(VERTEX.x * 0.22, -0.3, 0.3), 0.0, clamp(VERTEX.z * 0.10, -0.3, 0.3)));
	}
}

// White cracks where it took a blow: the borders between random cells.
float cracks(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec3 c = vec3(0.0, float(x), float(y));
			vec3 q = i + c;
			float d = distance(f.yz, c.yz + vec2(hash(vec3(1.7, q.yz)), hash(vec3(5.3, q.yz))));
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return smoothstep(0.10, 0.02, b - a);
}

void fragment() {
	vec3 p = own + seed * 17.0;
	float broad = noise(p * 1.7);
	// (The cut edge of a pane has 1 from the start: that is no crack.)
	float hurt = COLOR.a < 0.95 ? smoothstep(0.1, 0.65, COLOR.a) : 0.0;
	// How much of what is behind it stays away, and what colour the glass has of its own.
	float cover = 0.24;
	vec3 col = vec3(0.004, 0.007, 0.007);
	float rough = 0.03 + 0.03 * broad;
	// A breath of dust, thicker towards the lower edge.
	float dust = 0.01 + 0.035 * broad;
	cover = mix(cover, 1.0, dust);
	col += vec3(0.36, 0.30, 0.24) * dust;
	if (hurt > 0.02) {
		float white = max(cracks(p * 9.0), cracks(p * 26.0) * 0.6) * smoothstep(0.02, 0.4, hurt);
		float milk = clamp(white * 0.85 + hurt * 0.25, 0.0, 1.0);
		col = mix(col, vec3(0.72, 0.76, 0.78) * milk, milk);
		cover = mix(cover, 1.0, milk);
		rough = mix(rough, 0.6, white);
	}
	float soot = smoothstep(0.0, 0.5, scorch) * 0.8;
	col *= 1.0 - soot;
	cover = mix(cover, 1.0, soot);
	if (dusty > 0.01) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		float lies = mix(0.35, 1.0, smoothstep(0.0, 0.75, up)) * dusty;
		lies = smoothstep(0.0, 0.55, lies * (0.75 + 0.5 * broad) - 0.22 * noise(p * 9.0) * (1.0 - dusty * 0.6)) * 0.88;
		col = mix(col, vec3(0.40, 0.375, 0.345) * lies, lies);
		cover = mix(cover, 1.0, lies);
		rough = mix(rough, 0.95, lies);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.8 * (1.0 - rough);
	// What it mirrors at a flat angle hides what is behind it.
	ALPHA = mix(cover, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0) * 0.9);
	LOOK_MIRROR_N(NORMAL);
}
