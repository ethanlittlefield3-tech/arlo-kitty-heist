shader_type sky;
// Golden hour over the water: haze along the horizon, high streaks of cloud, low heaps lit from the
// side. Nothing moves, so the engine draws its reflections once.

uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_from = vec3(-0.80, 0.37, 0.47);
uniform float glare = 1.0;

float soft(vec2 p) {
	return textureLod(t_grime, p, 0.0).r * 0.56 + textureLod(t_grime, p * 2.63 + 0.31, 0.0).r * 0.27 + textureLod(t_grime, p * 6.1 + 0.7, 0.0).r * 0.11 + textureLod(t_grime, p * 5.3, 0.0).b * 0.06;
}

void sky() {
	vec3 sun = normalize(sun_from);
	vec3 d = EYEDIR;
	float y = d.y;
	float h = max(y, 0.0);
	float s = clamp(dot(d, sun), 0.0, 1.0);
	float side = clamp(dot(normalize(d.xz + vec2(1e-5)), normalize(sun.xz)) * 0.5 + 0.5, 0.0, 1.0);

	vec3 top = vec3(0.085, 0.165, 0.340);
	vec3 mid = vec3(0.300, 0.400, 0.520);
	vec3 warm = vec3(1.180, 0.640, 0.310);
	vec3 rose = vec3(0.560, 0.440, 0.440);
	vec3 c = mix(top, mid, exp(-h * 3.4));
	vec3 band = mix(rose, warm, pow(side, 2.6));
	c = mix(c, band, exp(-h * mix(11.0, 5.5, side)) * 0.94);
	c += vec3(1.0, 0.56, 0.26) * (pow(s, 5.0) * 0.16 + pow(s, 28.0) * 0.38);

	// high thin streaks
	vec2 p = d.xz / (h + 0.16);
	vec2 q = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	float f = soft(q * vec2(0.045, 0.15) + 0.13);
	float g = soft(q * vec2(0.09, 0.21) + 0.57);
	float thin = smoothstep(0.47, 0.80, f * 0.72 + g * 0.30) * smoothstep(0.03, 0.26, y);
	vec3 lit = mix(vec3(0.62, 0.53, 0.55), vec3(1.55, 0.96, 0.56), pow(side, 1.6) * (0.45 + 0.55 * s));
	c = mix(c, lit, thin * 0.62);

	// heaps low over the horizon, lit on the side of the sun, dusky below
	float az = atan(d.z, d.x) / TAU;
	float az_sun = atan(sun.z, sun.x) / TAU;
	vec2 w = vec2(az * 3.0, y * 1.55);
	float body = soft(w + 0.21) + 0.30 * soft(vec2(az * 9.0, y * 4.6) + 0.5) - 0.15;
	float rise = smoothstep(0.02, 0.07, y) * (1.0 - smoothstep(0.10, 0.34, y));
	float heap = smoothstep(0.47, 0.68, body * (0.55 + 0.62 * rise));
	float to_sun = sign(fract(az_sun - az + 0.5) - 0.5);
	float body2 = soft(w + 0.21 + vec2(to_sun * 0.012, 0.016)) + 0.30 * soft(vec2(az * 9.0, y * 4.6) + 0.5 + vec2(to_sun * 0.036, 0.045)) - 0.15;
	float edge = clamp((body - body2) * 6.0 + 0.42, 0.0, 1.0);
	vec3 dusk = mix(vec3(0.255, 0.265, 0.345), vec3(0.62, 0.40, 0.30), pow(side, 2.0));
	vec3 gold = mix(vec3(0.88, 0.66, 0.56), vec3(1.75, 1.05, 0.58), pow(side, 1.5));
	vec3 hc = mix(dusk, gold, edge * edge);
	hc = mix(hc, band, 0.45 * exp(-h * 9.0));
	c = mix(c, hc, heap * 0.90 * smoothstep(0.015, 0.06, y));

	// under the horizon: haze over what lies there
	c = mix(c, band * vec3(0.60, 0.62, 0.68), 1.0 - smoothstep(-0.10, 0.0, y));

	float disc = smoothstep(0.99965, 0.99985, dot(d, sun));
	c += vec3(1.0, 0.80, 0.55) * disc * 22.0 * glare * (1.0 - heap * 0.8);
	c += vec3(1.0, 0.66, 0.36) * pow(s, 420.0) * 1.6 * glare;
	COLOR = c;
}
