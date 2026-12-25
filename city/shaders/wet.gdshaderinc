// What the ground and the roofs went through before the evening: where the rain still stands, where it is
// still damp, where the trucks left their mud. One picture of the whole block (city/make/wet.py).
// The shader that includes this has t_grime.

uniform sampler2D t_kind : filter_linear_mipmap, repeat_disable;
uniform float wet : hint_range(0.0, 1.0) = 1.0;

// at: a place in the block as it was built. low: how deep the surface itself lies there, about -0.1 .. 0.1.
// Gives x: standing water, y: damp, z: mud and dust.
vec3 wet_here(vec3 at, vec2 dx, vec2 dy, float low) {
	vec2 on = at.xz / 260.0 + 0.5;
	vec4 k = textureGrad(t_kind, on, dx / 260.0, dy / 260.0);
	float got = 1.0 - smoothstep(0.7, 1.4, abs(at.y - k.a * 80.0));            // only the topmost thing got wet
	got *= step(max(abs(on.x - 0.5), abs(on.y - 0.5)), 0.498);
	float deep = k.g + low;
	return vec3(smoothstep(0.47, 0.54, deep) * wet, max(smoothstep(0.30, 0.47, deep), k.r * 0.85) * wet, k.b) * got;
}

// Mud darkens what it lies on, dust pales it.
vec3 wet_color(vec3 alb, vec3 w, float blot) {
	vec3 soil = mix(vec3(0.27, 0.215, 0.155), vec3(0.105, 0.075, 0.048), w.y) * (0.75 + 0.5 * blot);
	alb = mix(alb, soil, clamp(w.z * 1.15 - 0.12, 0.0, 0.88));
	return alb * (1.0 - 0.50 * w.y) * (1.0 - 0.45 * w.x);
}

// The slope of the little waves the evening wind makes on a puddle; far away they are too small to see.
vec2 wet_waves(vec2 p, float off) {
	float gust = 0.25 + 1.5 * textureLod(t_grime, p * 0.017 + TIME * vec2(0.011, 0.006), 2.0).r;
	vec2 w = vec2(0.80, 0.60) * cos(dot(p, vec2(0.80, 0.60)) * 11.0 + TIME * 3.3)
		+ vec2(-0.45, 0.89) * cos(dot(p, vec2(-0.45, 0.89)) * 17.0 + TIME * 4.1)
		+ vec2(0.97, -0.24) * cos(dot(p, vec2(0.97, -0.24)) * 26.0 + TIME * 5.1) * 0.7;
	return w * 0.0035 * gust / (1.0 + off * 0.05);
}
