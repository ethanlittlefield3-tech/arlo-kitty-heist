shader_type spatial;
// The Balloonist's one eye: a warm iris behind dark glass. It narrows and turns red while the hand holds a bomb,
// blinks, and goes out with its owner. Drawn on the Pupil of models/balloonist.glb, which faces -Z.
render_mode unshaded, shadows_disabled;

uniform float anger = 0.0;   // 0 looking .. 1 aiming
uniform float lid = 0.0;     // 0 open .. 1 shut
uniform float lit = 1.0;     // 0 out

const float SIZE = 0.26;

varying vec3 v_at;

void vertex() {
	v_at = VERTEX / SIZE;
}

void fragment() {
	vec2 p = v_at.xy;
	float r = length(p);
	float a = atan(p.y, p.x);
	float hole = mix(0.36, 0.17, anger);
	float iris = smoothstep(hole, hole + 0.05, r) * (1.0 - smoothstep(0.80, 0.90, r));
	float streaks = 0.72 + 0.28 * sin(a * 19.0 + 2.0 * sin(a * 4.0 + r * 5.0));
	vec3 warm = mix(vec3(1.0, 0.62, 0.24), vec3(1.0, 0.80, 0.48), smoothstep(0.3, 0.8, r));
	vec3 c = mix(warm * 1.5, vec3(1.0, 0.045, 0.012) * 7.0, anger) * iris * streaks;
	// The rim of the glass, and the sky in it.
	c += vec3(0.05, 0.055, 0.06) * smoothstep(0.88, 0.95, r);
	c += vec3(0.55, 0.60, 0.66) * smoothstep(0.17, 0.10, distance(p, vec2(-0.36, 0.42)));
	float shut = step(1.0 - lid, abs(p.y + 0.04));
	ALBEDO = mix(c * lit + vec3(0.004), vec3(0.020, 0.022, 0.026), shut);
}
