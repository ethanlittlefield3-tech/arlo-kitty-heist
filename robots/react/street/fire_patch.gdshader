shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Burning fuel: a black puddle that glows at its edge, and flames that stand in it and turn to
// whoever looks.

uniform float strong = 1.0;     // 1 burns well, 0 is out
uniform float wide = 1.8;       // metres to its edge
uniform float seed = 0.0;

varying float flame;
varying float own;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 19.0) * 0.15; }

void vertex() {
	flame = COLOR.r;
	own = UV2.x + seed;
	VERTEX.xz *= wide;
	if (flame > 0.5) {
		vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 to = CAMERA_POSITION_WORLD - foot;
		vec3 right = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001));
		float tall = UV2.y * (0.8 + 0.42 * wide) * mix(0.25, 1.0, strong) * (0.82 + 0.3 * noise(vec2(own, TIME * 3.0)));
		float lean = (noise(vec2(own * 3.0, TIME * 1.7)) - 0.5) * 0.7;
		VERTEX += (right * UV.x * (0.34 + 0.12 * wide) + right * lean * UV.y * tall * 0.5) + vec3(0.0, UV.y * tall, 0.0);
	}
}

void fragment() {
	vec3 col;
	float a;
	if (flame > 0.5) {
		float y = UV.y;
		float t = TIME * 1.5 + own * 11.0;
		// Tongues: the higher up, the more the air eats out of it.
		float eat = cloud(vec2(UV.x * 1.5 + own, y * 1.7 - t * 1.25)) * 0.85 + noise(vec2(UV.x * 4.0 + own, y * 4.0 - t * 3.0)) * 0.2;
		float body = 1.0 - abs(UV.x + (noise(vec2(own, y * 2.0 - t * 1.6)) - 0.5) * 0.7 * y) * mix(1.05, 2.3, y * y);
		float heat = body * mix(1.25, 0.62, y) - eat * mix(0.35, 1.1, y);
		heat *= smoothstep(0.0, 0.08, y) * 0.5 + 0.5;
		a = smoothstep(0.06, 0.3, heat) * strong;
		col = mix(vec3(0.75, 0.09, 0.01), vec3(1.0, 0.36, 0.04), smoothstep(0.08, 0.4, heat));
		col = mix(col, vec3(1.0, 0.80, 0.34), smoothstep(0.38, 0.8, heat)) * mix(1.6, 3.4, smoothstep(0.1, 0.8, heat));
		// Thin at its tips and see-through at its foot, where the fuel burns blue.
		a *= mix(0.9, 0.6, y);
	} else {
		float d = length(UV);
		float edge = d + (cloud(UV * 2.6 + seed) - 0.5) * 0.55;
		float wet = 1.0 - smoothstep(0.82, 0.95, edge);
		float glow = (1.0 - smoothstep(0.0, 1.0, abs(edge - 0.55) * 2.6)) * (0.55 + 0.45 * noise(UV * 5.0 + TIME * 1.2));
		col = mix(vec3(0.012, 0.011, 0.010), vec3(1.0, 0.33, 0.05) * 1.7, glow * strong * 0.75);
		a = wet * mix(0.55, 0.85, strong) * smoothstep(0.0, 0.08, strong);
	}
	// Flames add most of their light to what is behind them, the puddle covers it.
	ALBEDO = col * a;
	ALPHA = a * (flame > 0.5 ? 0.62 : 1.0);
}
