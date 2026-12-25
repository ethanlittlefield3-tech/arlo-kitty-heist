shader_type spatial;
// Steam out of a support's shoe: soft cards that rise, swell and thin out by the clock alone.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap;

instance uniform float much = 0.5;
uniform vec3 white : source_color = vec3(0.86, 0.85, 0.83);
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec3 own;
varying flat float old;
varying float size;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	own = INSTANCE_CUSTOM.xyz;
	old = fract(TIME * (0.45 + 0.35 * much) + own.x);
	size = (0.16 + 0.75 * old) * (0.55 + 0.45 * much);
	float a = own.y * TAU;
	// Out of the slots at its sides first, then up.
	float out_ = 0.42 + (0.25 + 0.9 * own.z) * (1.0 - exp(-old * 3.0));
	vec3 mid = vec3(cos(a) * out_, 0.25 + old * (0.8 + 1.9 * much), sin(a) * out_);
	vec4 eye = MODELVIEW_MATRIX * vec4(mid, 1.0);
	eye.xy += VERTEX.xy * size;
	UV = VERTEX.xy;
	POSITION = PROJECTION_MATRIX * eye;
	VERTEX = eye.xyz;
}

void fragment() {
	float r = dot(UV, UV);
	float n = noise(UV * 1.6 + vec2(own.y * 40.0, -TIME * 0.6)) * 0.6 + noise(UV * 4.0 + vec2(own.z * 70.0, -TIME)) * 0.4;
	float a = smoothstep(1.0, 0.1, r + (n - 0.4) * 1.1);
	float d = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	NORMAL = normalize(vec3(UV + (n - 0.5) * 0.6, sqrt(max(1.0 - r, 0.05))));
	ALBEDO = white * (0.75 + 0.4 * n);
	ROUGHNESS = 1.0;
	ALPHA = a * 0.8 * (0.3 + 0.7 * much) * smoothstep(0.0, 0.12, old) * pow(1.0 - old, 1.4)
			* smoothstep(0.0, 0.5, VERTEX.z - behind.z / behind.w) * smoothstep(0.3, 1.6, -VERTEX.z);
}
