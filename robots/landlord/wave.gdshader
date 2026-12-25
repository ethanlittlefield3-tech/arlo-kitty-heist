shader_type spatial;
// The front of a slam's wave: a ring of soft balls of dust that swell as they run out. Each one is
// a flat card turned to the eye and lit like a ball, and gives way softly where it meets a wall.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap;

instance uniform float radius = 2.0;
instance uniform float high = 1.0;
instance uniform float fade = 1.0;
uniform vec3 dust : source_color = vec3(0.60, 0.53, 0.46);
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec4 own;
varying float size;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	own = INSTANCE_CUSTOM;                       // which way, how far behind, its own number, size
	float a = own.x * TAU;
	float r = max(radius - own.y * 5.0, 0.5);
	size = high * (0.55 + 0.6 * own.w) * (1.0 + own.y * 0.5) * (0.7 + 0.3 * smoothstep(2.0, 14.0, radius));
	vec3 mid = vec3(cos(a) * r, size * (0.35 + 0.45 * own.y), sin(a) * r);
	vec4 eye = MODELVIEW_MATRIX * vec4(mid, 1.0);
	// Rolls forward as it runs.
	float t = own.z * TAU + radius * 0.10 * (own.z > 0.5 ? 1.0 : -1.0);
	vec2 v = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * VERTEX.xy;
	eye.xy += VERTEX.xy * vec2(1.25, 0.9) * size;
	UV = v * 0.5 + 0.5;
	UV2 = VERTEX.xy;
	POSITION = PROJECTION_MATRIX * eye;
	VERTEX = eye.xyz;
}

void fragment() {
	vec2 c = UV2;
	float far_ = dot(c, c);
	float n = noise(UV * 3.0 + own.z * 40.0) * 0.55 + noise(UV * 7.0 + own.z * 90.0 + radius * 0.05) * 0.3 + noise(UV * 15.0 + own.z * 17.0) * 0.15;
	float a = smoothstep(1.0, 0.15, far_ + (n - 0.5) * 1.1);
	float d = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	NORMAL = normalize(vec3(c + (n - 0.5) * 0.8, sqrt(max(1.0 - far_, 0.04))));
	ALBEDO = dust * (0.7 + 0.5 * n);
	ROUGHNESS = 1.0;
	ALPHA = a * fade * (0.62 - 0.3 * own.y) * smoothstep(0.0, 1.0 + size * 0.5, gap) * smoothstep(0.6, 3.0 + size * 1.6, -VERTEX.z);
}
