shader_type sky;
// Golden hour: a photographed evening sky (city/make/sky.py) turned so that its glow stands where the
// game's sun does, with the disc of the sun put back in. Nothing moves, so the engine draws its
// reflections once.

uniform sampler2D t_sky : filter_linear_mipmap, repeat_enable, source_color;
uniform vec3 sun_from = vec3(-0.80, 0.37, 0.47);
uniform float strength = 0.57;
uniform float glare = 1.0;
uniform vec3 tone = vec3(1.0);

void sky() {
	vec3 sun = normalize(sun_from);
	vec3 d = EYEDIR;
	vec2 f = normalize(sun.xz);
	float u = 0.5 + atan(dot(d.xz, vec2(-f.y, f.x)), dot(d.xz, f)) / TAU;
	float v = 1.0 - asin(clamp(d.y, 0.0, 1.0)) * 2.0 / PI;
	float lod = AT_CUBEMAP_PASS ? 2.0 : 0.0;
	vec3 c = textureLod(t_sky, vec2(u, clamp(v, 0.001, 0.993)), lod).rgb;

	// haze along the horizon, and under it: the same sky, seen through more and more air
	vec3 far = textureLod(t_sky, vec2(u, 0.93), 6.5).rgb;
	c = mix(c, far, 0.65 * exp(-max(d.y, 0.0) * 22.0));
	c = mix(c, far * vec3(0.62, 0.62, 0.66), 1.0 - smoothstep(-0.10, 0.0, d.y));
	c *= strength * tone;

	float s = clamp(dot(d, sun), 0.0, 1.0);
	c += vec3(1.0, 0.80, 0.55) * smoothstep(0.99965, 0.99985, s) * 22.0 * glare;
	c += vec3(1.0, 0.66, 0.36) * (pow(s, 420.0) * 1.6 + pow(s, 40.0) * 0.35) * glare;
	COLOR = c;
}
