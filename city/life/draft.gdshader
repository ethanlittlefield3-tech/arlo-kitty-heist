shader_type spatial;
// Rising air, made to be seen: steam at the foot, thin streaks all the way up, and leaves that go
// round and round. All of it is worked out from the time, in one draw call. No surface, so it takes
// the light of the air it is in.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://look/light.gdshaderinc"
uniform float high = 14.0;
uniform float wide = 2.4;
uniform float speed = 15.0;
varying flat vec3 light;
varying flat float kind;
varying float fade;
varying flat float seed;
varying flat float warm;                          // near the vent the light under it colors the steam

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	kind = r.w; seed = r.x; warm = 0.0;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 at; vec2 size; float turn = 0.0, k;
	if (kind < 0.25) {                                       // steam
		k = fract(r.z + TIME * 0.24);
		float a = r.x * 6.283 + TIME * 0.3;
		at = vec3(cos(a) * wide * 0.5 * r.y, 0.3 + k * min(high * 0.6, 9.0), sin(a) * wide * 0.5 * r.y);
		size = vec2(mix(1.3, 3.8, k)); turn = r.x * 6.283 + TIME * (r.y - 0.5) * 0.7;
		warm = pow(1.0 - k, 4.0) * 0.5;
		fade = smoothstep(0.0, 0.12, k) * pow(1.0 - k, 1.3) * 0.40;
	} else if (kind < 0.75) {                                // streaks
		k = fract(r.z + TIME * speed * mix(0.7, 1.1, r.x) / (high * 1.05));
		float a = r.x * 40.0;
		at = vec3(cos(a) * wide * r.y, k * high * 1.05, sin(a) * wide * r.y);
		size = vec2(0.028, mix(1.0, 2.6, fract(r.x * 7.0)));
		fade = smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.72, 1.0, k)) * 0.42;
	} else {                                                 // leaves and paper
		k = fract(r.z + TIME * mix(0.35, 0.6, r.x) * speed / 15.0 * 5.0 / high);
		float a = r.x * 40.0 + k * high * mix(0.5, 0.9, r.y);
		float out_ = wide * mix(0.25, 0.9, r.y) * (1.0 + 0.5 * smoothstep(0.85, 1.0, k));
		at = vec3(cos(a) * out_, 0.3 + k * high, sin(a) * out_);
		size = vec2(0.13, 0.17) * mix(0.8, 1.5, fract(r.x * 13.0)) * smoothstep(0.0, 0.04, k) * (1.0 - smoothstep(0.93, 1.0, k));
		size.x *= abs(sin(TIME * mix(3.0, 6.0, r.y) + r.x * 30.0)) * 0.8 + 0.2; turn = TIME * mix(1.5, 4.0, r.y) + r.x * 9.0;
		fade = 1.0;
	}
	vec3 look = cam - at;
	vec3 up = kind > 0.25 && kind < 0.75 ? vec3(0.0, 1.0, 0.0) : normalize(vec3(0.0, 1.0, 0.0) - normalize(look) * normalize(look).y + vec3(0.0001));
	vec3 side = normalize(cross(up, look));
	fade *= smoothstep(0.6, 2.2, length(look));              // nothing right in front of the eye
	if (kind > 0.25 && kind < 0.75) size.x = max(size.x, length(look) * 0.0016);
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (VERTEX.xy * size);
	VERTEX = at + side * q.x + up * q.y;
	light = look_air((MODEL_MATRIX * vec4(at, 1.0)).xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (kind < 0.25) {
		float d = length(p) + (noise(p * 2.2 + seed * 50.0 + TIME * 0.25) - 0.5) * 0.55;
		ALBEDO = light * 1.2 + vec3(1.0, 0.34, 0.08) * warm; ALPHA = fade * (1.0 - smoothstep(0.15, 0.95, d));
	} else if (kind < 0.75) {
		ALBEDO = light * 1.35 + vec3(0.05); ALPHA = fade * (1.0 - p.y * p.y) * (1.0 - abs(p.x) * 0.5);
	} else {
		ALBEDO = light * (seed > 0.72 ? vec3(0.75, 0.73, 0.66) : mix(vec3(0.62, 0.30, 0.06), vec3(0.42, 0.15, 0.04), fract(seed * 17.0)));
		ALPHA = seed > 0.72 ? 1.0 : 1.0 - smoothstep(0.8, 0.95, length(vec2(p.x * 1.25, p.y)));
	}
}
