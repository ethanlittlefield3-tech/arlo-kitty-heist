shader_type spatial;
// Pigeons that peck about until something frightens them, and gulls that never come down.
// The whole flight is worked out here from one number a bird: when it took off.
render_mode cull_disabled, diffuse_burley, specular_disabled, world_vertex_coords;

uniform float now = 0.0;
uniform vec3 centre = vec3(0.0, 18.0, 0.0);      // what they circle round
uniform float reach = 18.0;                      // how wide
uniform float away = 26.0;                       // seconds in the air
uniform float turn_speed = 0.42;

varying vec3 tone;

vec3 wheel(float t, float s) {
	float a = t * turn_speed * (0.85 + 0.3 * s) + s * 6.283 * 3.0;
	float r = reach * (0.55 + 0.6 * s);
	return centre + vec3(cos(a) * r, 2.5 * sin(t * 0.37 + s * 20.0) + (s - 0.5) * 7.0, sin(a) * r * 0.8);
}

vec3 path(vec3 home, float t0, float s, float t) {
	if (t0 < 0.0) return wheel(t, s);
	float u = t - t0;
	if (u <= 0.0 || u >= away) return home;
	float up = smoothstep(0.0, 3.2, u) * (1.0 - smoothstep(away - 5.0, away, u));
	vec3 burst = vec3(cos(s * 40.0), 0.0, sin(s * 40.0)) * 5.0 * smoothstep(0.0, 1.2, u) * (1.0 - up);
	return mix(home, wheel(t, s), up) + burst + vec3(0.0, 2.2 * smoothstep(0.0, 0.9, u) * (1.0 - up), 0.0);
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.y;
	float t0 = INSTANCE_CUSTOM.x;
	float size = INSTANCE_CUSTOM.z;
	vec3 here = path(home, t0, s, now);
	vec3 next = path(home, t0, s, now + 0.06);
	bool flies = distance(here, home) > 0.05 || t0 < 0.0;
	vec3 v = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	float wing = UV2.x;                              // 0 body, 1 at the tip
	vec3 fwd;
	if (flies) {
		fwd = normalize(next - here + vec3(0.0001, 0.0, 0.0));
		float glide = t0 < 0.0 ? smoothstep(-0.2, 0.5, sin(now * 0.6 + s * 30.0)) : 0.0;
		float beat = sin(now * (t0 < 0.0 ? 11.0 : 26.0) + s * 50.0) * (1.0 - glide * 0.9);
		v.y += abs(v.x) * beat * 0.9 * step(0.01, wing) + wing * 0.03;
		v.x *= 1.0 - 0.15 * abs(beat) * wing;
	} else {
		fwd = vec3(cos(s * 60.0 + floor(now * 0.25 + s * 9.0) * 2.1), 0.0, sin(s * 60.0 + floor(now * 0.25 + s * 9.0) * 2.1));
		v.x *= mix(1.0, 0.24, step(0.01, wing));     // wings folded
		v.z += wing * 0.10;
		float peck = smoothstep(0.55, 1.0, sin(now * 5.0 + s * 40.0)) * step(0.5, fract(now * 0.17 + s * 7.0));
		v.y += -v.z * peck * 0.55 + 0.08;
	}
	vec3 z = -fwd;
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	vec3 y = cross(z, x);
	VERTEX = here + (x * v.x + y * v.y + z * v.z) * size;
	NORMAL = normalize(x * NORMAL.x + y * NORMAL.y + z * NORMAL.z);
	tone = COLOR.rgb;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.9;
}
