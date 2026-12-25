shader_type spatial;
render_mode unshaded, shadows_disabled;
// Light that boils in a glass ball: bright veins that wander over a deeper glow.

uniform vec3 light : source_color = vec3(0.435, 0.953, 1.0);
instance uniform float beat = 0.0;

varying vec3 at;

void vertex() {
	at = NORMAL;
}

void fragment() {
	float t = TIME;
	float a = sin(at.x * 4.1 + t * 2.3 + 1.7 * sin(at.y * 3.3 - t * 1.9));
	float b = sin(at.z * 4.7 - t * 2.9 + 1.9 * sin(at.x * 2.9 + t * 1.3));
	float vein = 1.0 - smoothstep(0.0, 0.42, abs(a * b));
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float e = mix(0.34, 1.9, vein * vein) * (0.55 + 1.1 * beat);
	ALBEDO = light * e * mix(1.6, 0.7, face) + vec3(1.0) * vein * vein * face * (0.15 + 0.5 * beat);
}
