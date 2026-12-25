// The wave of a bang (CityWind): it runs out at 45 m a second and shakes the leaves, blades and
// cloth it meets. `blast`: where it was, and how far it reaches.
uniform vec4 blast = vec4(0.0, -1000.0, 0.0, 1.0);
uniform float blast_age = 99.0;

// How far something light at `p` is pushed, in metres.
vec3 shaken(vec3 p) {
	vec3 d = p - blast.xyz; float far = length(d);
	float t = blast_age - far / 45.0;
	float power = max(0.0, 1.0 - far / blast.w) * step(0.0, t) * exp(-1.9 * max(t, 0.0));
	return d / max(far, 0.5) * power * (0.55 * exp(-3.0 * max(t, 0.0)) + 0.30 * sin(t * 17.0 + p.x * 1.7 + p.z * 1.3));
}
